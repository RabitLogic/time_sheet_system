// 前端 SheetJS 桥接层：负责 xlsx 的解析与导出，暴露全局函数供 MoonBit 调用。
// MoonBit（Rabbita）只负责 UI 与数据；Excel 文件读写全部由 SheetJS 完成。
// 使用 xlsx-js-style（SheetJS 的分支）：支持导出单元格样式（黑色边框线）。
import * as XLSX from 'xlsx-js-style'
// Capacitor 原生（Android/iOS）导出：写入缓存后用系统分享面板保存/分享
import { Capacitor } from '@capacitor/core'
import { Filesystem, Directory } from '@capacitor/filesystem'
import { Share } from '@capacitor/share'

// 隐藏的文件选择框（index.html 中定义）
const fileInput = document.getElementById('ts-file')

fileInput.addEventListener('change', () => {
  const file = fileInput.files && fileInput.files[0]
  if (!file) return
  const reader = new FileReader()
  reader.onload = (e) => {
    try {
      const wb = XLSX.read(new Uint8Array(e.target.result), { type: 'array' })
      const ws = wb.Sheets[wb.SheetNames[0]]
      // 行数组：[[标题块...], [表头...], [数据行...], ...]
      const rows = XLSX.utils.sheet_to_json(ws, { header: 1 })
      if (globalThis.__tss_on_parsed) {
        globalThis.__tss_on_parsed(JSON.stringify(rows))
      }
    } catch (err) {
      if (globalThis.__tss_on_parsed) {
        globalThis.__tss_on_parsed('')
      }
    } finally {
      fileInput.value = ''
    }
  }
  reader.readAsArrayBuffer(file)
})

// 供 MoonBit 调用：触发文件选择
globalThis.__tss_pick_file = () => {
  fileInput.click()
}

// 导出表格样式严格遵循模板《科沐恒外包人员工时.xlsx》：
// 全部单元格细黑边框；内容水平垂直居中（A2/A3「项目/主体名称」标签左对齐）；
// 数据区价格列（F）加粗。
const applyTemplateStyle = (ws) => {
  if (!ws['!ref']) return
  const range = XLSX.utils.decode_range(ws['!ref'])
  const thin = { style: 'thin', color: { rgb: 'FF000000' } }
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
      // 模板中数据区价格列（F 列）加粗
      if (c === 5 && r >= 6) cell.s.font = { bold: true }
    }
  }
}

// 供 MoonBit 调用：用 SheetJS 生成并下载 xlsx
globalThis.__tss_export = (payloadJson, filename) => {
  const payload = JSON.parse(payloadJson)
  const wb = XLSX.utils.book_new()
  for (const sheet of payload.sheets) {
    const ws = XLSX.utils.aoa_to_sheet(sheet.aoa)
    if (sheet.merges && sheet.merges.length) {
      ws['!merges'] = sheet.merges
    }
    if (sheet.cols && sheet.cols.length) {
      ws['!cols'] = sheet.cols
    }
    if (sheet.zmap) {
      for (const [addr, fmt] of Object.entries(sheet.zmap)) {
        if (ws[addr]) ws[addr].z = fmt
      }
    }
    applyTemplateStyle(ws)
    // 未填姓名时给工作表一个默认标签名，避免空字符串报错
    XLSX.utils.book_append_sheet(wb, ws, sheet.name || '工时表')
  }
  // 原生 App（Capacitor）：写入缓存 → 系统分享面板（可存到文件/发送）
  if (Capacitor.isNativePlatform()) {
    const base64 = XLSX.write(wb, { type: 'base64', bookType: 'xlsx' })
    Filesystem.writeFile({
      path: filename,
      data: base64,
      directory: Directory.Cache,
    }).then((result) => {
      Share.share({
        title: filename,
        files: [result.uri],
        dialogTitle: '保存或分享工时表',
      })
    })
    return
  }
  // Electron 环境：通过主进程弹出「另存为」对话框保存；普通浏览器：直接下载
  if (window.tssSave && typeof window.tssSave.saveXlsx === 'function') {
    const buf = XLSX.write(wb, { type: 'array', bookType: 'xlsx' })
    window.tssSave.saveXlsx(filename, buf)
  } else {
    XLSX.writeFile(wb, filename)
  }
}
