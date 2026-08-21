# 第 7 章：FFI 桥接与 SheetJS

## 学习目标

- 理解 MoonBit 与 JavaScript 之间通过 `extern "js"` 互调的机制
- 掌握 `ffi.mbt` 里 5 个桥函数的作用
- 读懂 `bridge.js`：SheetJS 如何解析/导出 xlsx，并还原模板样式
- 了解三种运行环境（浏览器 / Electron / Android）下的导出差异

## 7.1 为什么需要桥

MoonBit 编译到 JS 后，可以直接调用 JS 生态。但 MoonBit 侧不熟悉 `xlsx` 库、`localStorage` 等 DOM/JS API，于是把这些「能力」通过 `extern "js"` 暴露成普通 MoonBit 函数。UI 层只调这些函数，完全不知道 JS 细节。

`web/main/ffi.mbt` 是整座桥：

```moonbit
/// 读取内置默认模板（index.html 加载的 default-template.js，同步返回行数据 JSON）
extern "js" fn get_default_template() -> String =
  #| () => { return globalThis.__tss_DEFAULT_TEMPLATE || "" }

/// 返回今天的日期字符串（YYYY-MM-DD）
extern "js" fn get_today() -> String =
  #| () => { const d = new Date(); const p = n => String(n).padStart(2, '0'); return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate()) }

/// 交给 bridge.js 用 SheetJS 生成并下载 xlsx
extern "js" fn export_xlsx(payload : String, filename : String) -> Unit =
  #| (payload, filename) => { if (globalThis.__tss_export) { globalThis.__tss_export(payload, filename) } }

/// 读取某年某月已保存的数据（localStorage），没有则返回空字符串
extern "js" fn load_month(year : Int, month : Int) -> String =
  #| (year, month) => {
  #|   try { return globalThis.localStorage.getItem("tss_month_" + year + "_" + month) || "" }
  #|   catch (e) { return "" }
  #| }

/// 将某年某月的数据持久化到 localStorage
extern "js" fn save_month(year : Int, month : Int, json : String) -> Unit =
  #| (year, month, json) => {
  #|   try { globalThis.localStorage.setItem("tss_month_" + year + "_" + month, json) } catch (e) { }
  #| }
```

## 7.2 语法要点

- `extern "js" fn name(args) -> Ret = #| ... |`：`#|` 和 `|` 之间是内联的 JS 代码。
- **参数映射**：MoonBit 的 `Int` → JS 的 number，`String` → JS 的 string，直接对应。
- **⚠️ 大坑（项目踩过）**：`extern "js" fn f() -> String = #| () => { ... }` 编译成**没有 return 的块体**，会返回 `undefined`！所以**凡是返回值的 FFI 必须写 `return`**：

```moonbit
// ❌ 错误：没有 return，返回 undefined
extern "js" fn get_today() -> String = #| () => { "2026-08-13" }

// ✅ 正确：显式 return
extern "js" fn get_today() -> String = #| () => { return "2026-08-13" }
```

## 7.3 桥的另外一端：bridge.js

`web/bridge.js` 是 SheetJS 层，它**暴露全局函数给 MoonBit 调用**，并自己 import 需要的库：

```js
import * as XLSX from 'xlsx-js-style'   // ★ 关键：用 xlsx-js-style 而非原生 xlsx
import { Capacitor } from '@capacitor/core'
import { Filesystem, Directory } from '@capacitor/filesystem'
import { Share } from '@capacitor/share'
```

> **为什么必须用 `xlsx-js-style`？** 官方 `xlsx`（Community Edition）在 `write` 时会**剥掉单元格样式**（边框、对齐、加粗全部丢失）。`xlsx-js-style` 是保留样式的分支，导出才能还原模板外观。

## 7.4 导出主函数

```js
globalThis.__tss_export = (payloadJson, filename) => {
  const payload = JSON.parse(payloadJson)
  const wb = XLSX.utils.book_new()
  for (const sheet of payload.sheets) {
    const ws = XLSX.utils.aoa_to_sheet(sheet.aoa)   // 二维数组 → 工作表
    if (sheet.merges && sheet.merges.length) ws['!merges'] = sheet.merges
    if (sheet.cols && sheet.cols.length) ws['!cols'] = sheet.cols
    if (sheet.zmap) {
      for (const [addr, fmt] of Object.entries(sheet.zmap)) {
        if (ws[addr]) ws[addr].z = fmt   // 写数字格式
      }
    }
    applyTemplateStyle(ws)               // ★ 套用模板样式
    XLSX.utils.book_append_sheet(wb, ws, sheet.name || '工时表')
  }

  // 三种环境三种落地方式：
  if (Capacitor.isNativePlatform()) {
    // ① Android/iOS：写缓存 → 系统分享面板
    const base64 = XLSX.write(wb, { type: 'base64', bookType: 'xlsx' })
    Filesystem.writeFile({ path: filename, data: base64, directory: Directory.Cache })
      .then((result) => Share.share({ title: filename, files: [result.uri], dialogTitle: '保存或分享工时表' }))
    return
  }
  if (window.tssSave && typeof window.tssSave.saveXlsx === 'function') {
    // ② Electron：主进程弹「另存为」对话框
    const buf = XLSX.write(wb, { type: 'array', bookType: 'xlsx' })
    window.tssSave.saveXlsx(filename, buf)
  } else {
    // ③ 普通浏览器：直接下载
    XLSX.writeFile(wb, filename)
  }
}
```

执行顺序：JSON.parse → `aoa_to_sheet` → 写 `!merges` / `!cols` / `.z` → 套样式 → 追加到工作簿 → 按环境落盘。

## 7.5 样式还原：applyTemplateStyle

```js
const applyTemplateStyle = (ws) => {
  if (!ws['!ref']) return
  const range = XLSX.utils.decode_range(ws['!ref'])
  const thin = { style: 'thin', color: { rgb: 'FF000000' } }   // 细黑边框
  for (let r = range.s.r; r <= range.e.r; r++) {
    for (let c = range.s.c; c <= range.e.c; c++) {
      const addr = XLSX.utils.encode_cell({ r, c })
      // 空单元格也补上，保证整表有完整网格线
      const cell = ws[addr] || (ws[addr] = { t: 's', v: '' })
      cell.s = cell.s || {}
      cell.s.border = { top: thin, bottom: thin, left: thin, right: thin }
      // 模板中 A2/A3（项目名称/主体名称 标签）为左对齐，其余内容居中
      const leftAligned = (r === 1 || r === 2) && c === 0
      cell.s.alignment = leftAligned
        ? { vertical: 'center' }
        : { horizontal: 'center', vertical: 'center' }
      // 数据区价格列（F 列）加粗
      if (c === 5 && r >= 6) cell.s.font = { bold: true }
    }
  }
}
```

逐格处理：

1. **边框**：每个单元格（含空单元格）加四边细黑边框 → 整表网格线完整。
2. **对齐**：除了 A2/A3 两个标签左对齐，其余全部水平垂直居中。
3. **加粗**：F 列（价格）第 6 行起加粗。
4. 用 `ws[addr] || (ws[addr] = {...})` 补空单元格，保证整表有边框。

> `!ref` 是 SheetJS 工作表的「数据范围」元数据；`decode_range` / `encode_cell` 负责地址与行列的互转。

## 7.6 模板的输入侧

模板数据（`public/default-template.js`）由 `scripts/gen-default-template.js` 生成：

```js
const wb = XLSX.readFile(src)                       // 读《科沐恒外包人员工时.xlsx》
const ws = wb.Sheets[wb.SheetNames[0]]
const rows = XLSX.utils.sheet_to_json(ws, { header: 1 })  // → 二维数组
globalThis.__tss_DEFAULT_TEMPLATE = JSON.stringify(rows)
```

`sheet_to_json(ws, { header: 1 })` 输出的二维数组，正是 `parse.mbt` 的 `parse_template_rows` 期待的输入格式——**解析和生成共用同一套行布局约定**。

> 如果改了模板 xlsx，运行 `node web/scripts/gen-default-template.js` 重新生成内置默认模板。

## 7.7 Electron 的「另存为」

- 主进程 `web/electron/main.cjs`：`ipcMain.handle('tss:save-xlsx', ...)` 弹出系统保存对话框，把渲染进程传来的 buffer 写入文件。
- 预加载 `web/electron/preload.cjs`：用 `contextBridge.exposeInMainWorld('tssSave', { saveXlsx })` 安全暴露给渲染进程（`contextIsolation: true`，不开 `nodeIntegration`）。
- 所以 bridge.js 里 `window.tssSave` 存在时走 IPC，否则走浏览器下载。

## 小结

- `extern "js"` 让 MoonBit 调用 JS：**返回值的函数必须显式 `return`**。
- 桥函数是极薄的一层：读模板 / 取今天 / 导出 / localStorage 读写。
- SheetJS 用 `xlsx-js-style` 保证样式不被剥离。
- 导出三环境分流：Android（分享面板）/ Electron（另存为）/ 浏览器（下载）。

## 练习

1. 在 `ffi.mbt` 新增一个 `extern "js" fn get_year() -> Int` 返回当前年份，并在某个 view 里用上它（记得写 `return`）。
2. 阅读 `bridge.js`，如果把 `import * as XLSX from 'xlsx-js-style'` 改回 `'xlsx'`，导出的表格会发生什么？为什么？
3. 打开浏览器 DevTools，在控制台输入 `Object.keys(globalThis).filter(k => k.startsWith('__tss'))`，看看实际暴露了哪些全局函数。
