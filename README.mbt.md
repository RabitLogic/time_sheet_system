# RabitLogic/time_sheet_system

外包人员工时记录系统：**MoonBit（Rabbita）Web 前端 + 前端生态 SheetJS（`xlsx-js-style`）解析/生成 Excel**。

参照《科沐恒外包人员工时.xlsx》模板，实现：导入模板 → 逐日填写上下班时间 → 自动计算工时/价格 → 导出 Excel。

**特性**：钉钉风格日历录入（点日期 → 下方填写当天工时）、白班/夜班自动识别（跨天计算）、休息时间可配置（默认 2 小时）、内置默认模板启动即同步载入、导出样式严格遵循模板（细黑边框 / 居中 / 价格加粗）、自定义时间选择面板（可一键清除）、移动端自适应、可选打包为 Electron 桌面应用。

## 架构

```
time_sheet_system/
├── time_sheet_system.mbt   # 纯数据模型与计算（不依赖浏览器）
├── parse.mbt               # 解析 SheetJS sheet_to_json 行数据 → SheetData
├── export.mbt              # 生成 SheetJS 导出的 JSON 载荷（aoa/merges/cols/zmap）
├── time_sheet_system_test.mbt  # 黑盒测试
├── web/
│   ├── main/               # Rabbita Web 应用（MoonBit）
│   │   ├── main.mbt        #   UI 与状态（Model / Msg / update / view）
│   │   └── ffi.mbt         #   extern "js"：与 bridge.js 的桥
│   ├── bridge.js           # SheetJS 层：xlsx 解析 / 导出（样式遵循模板）（全局 __tss_* 供 MoonBit 调用）
│   ├── index.html          # 页面 + 隐藏文件选择框 + 默认模板脚本
│   ├── vite.config.js      # @rabbita/vite 插件（base 相对路径，适配 Electron）
│   ├── package.json        # vite / @rabbita/vite / xlsx-js-style / electron 脚本
│   ├── electron/           # Electron 主进程 + 预加载（导出另存为对话框）
│   ├── scripts/gen-default-template.js  # 由 xlsx 重新生成内置默认模板
│   └── public/
│       ├── styles.css      # 样式（含移动端自适应）
│       ├── default-template.js  # 内置默认模板数据（启动同步载入）
│       └── template.xlsx   # 模板备份
└── 科沐恒外包人员工时.xlsx  # 参考模板
```

**分工**：MoonBit 只负责 UI 与数据/计算；Excel 的解析与生成全部由 SheetJS 在前端完成，二者通过 `globalThis.__tss_*` 桥接。

## 开发

```bash
cd web
npm install        # 首次
npm run dev        # 启动开发服务器（http://localhost:5173）
```

生产构建：

```bash
cd web
npm run build      # 产物在 web/dist/
npm run preview
```

## 使用流程

1. 打开页面即自动载入内置默认模板《科沐恒外包人员工时.xlsx》；也可点击「📥 导入模板」手动选择其它文件。
2. 以**日历**形式呈现（钉钉打卡风格）：点 ◀/▶ 切换月份，点击任意日期，即可在下方填写该日的上下班时间：
   - 有记录的日期显示蓝色圆点，今天与选中日高亮
   - 支持白班 / 夜班：下班早于上班自动识别为夜班跨天（如 20:00-04:00），跨天自动加 24 小时
   - 工时 =（下班 − 上班）− 休息时间；休息时间默认 2 小时，可在「休息(时)」中修改
   - 价格 = 工时 × 工价
3. 可编辑姓名、项目、主体、工价、扣款、休息时间、年月。
4. 点击「📤 导出 Excel」，下载按模板布局生成的 xlsx，表格样式严格遵循模板：
   - 全部单元格细黑边框
   - 内容水平垂直居中（「项目/主体名称」标签左对齐）
   - 数据区价格列加粗
5. 时间输入：可直接输入，或点时钟按钮 🕒 弹出美观的常用时间选择面板（可一键「清除时间」）；点遮罩或 ✕ 关闭。
6. 移动端：窄屏下日历与详情面板自适应。
7. 若修改了《科沐恒外包人员工时.xlsx》，可运行 `node web/scripts/gen-default-template.js` 重新生成内置默认模板。


## 打包为 Electron 桌面应用

1. 安装依赖（含 electron / electron-builder）：
   ```bash
   cd web
   npm install
   ```
2. 本地运行桌面版：
   ```bash
   cd web
   npm run electron       # 或 npm run electron:dev（先 build 再启动）
   ```
3. 打包安装包（win：NSIS / mac：dmg / linux：AppImage），产物在 `web/release/`：
   ```bash
   cd web
   npm run dist
   # 或仅生成未打包目录：npm run dist:dir
   ```

说明：主进程 `web/electron/main.cjs` 加载 `dist/index.html`；导出 Excel 时会弹出系统「另存为」对话框（`web/electron/preload.cjs` 通过 contextBridge 桥接）。

## 打包为 Android APK（Capacitor）

前置：安装 **Android Studio**（含 Android SDK、JDK 17+）。无需公网服务器，APK 直接装进手机，离线可用。

```bash
cd web
npm install
npm run android          # vite build → cap sync → ./gradlew assembleDebug
```

- 产物：`web/android/app/build/outputs/apk/debug/app-debug.apk`，传到手机安装即可。
- 或先用 Android Studio 打开 `web/android`：`npm run android:studio`（build + `cap open android`），点 ▶ 运行到真机/模拟器。
- 导出 Excel：Android 内会写入缓存后用**系统分享面板**保存/分享（`@capacitor/filesystem` + `@capacitor/share`）。
- 改完代码后只需 `npm run android`（自动重新 build + sync）。
- iOS 同理：`npx cap add ios && npm run cap:sync`（需 macOS + Xcode）。

## 测试

```bash
moon test          # 10 个用例：日期序列号 / 星期 / HH:MM 解析 / 工时（含夜班跨天）计算 / 休息时间解析 / 模板解析 / 导出 JSON
```

## 模板结构（`科沐恒外包人员工时.xlsx`）

- 第 1 行：标题「外包人员考勤表」（合并 A1:F1）
- 第 2–5 行：项目名称 / 主体名称 / 工价·姓名 / 扣款·实发
- 第 6 行：表头（序号、日期、上班时间、下班时间、工时、价格）
- 第 7–37 行：每月 1–31 日，日期为 Excel 序列号，时间为小数，工时/价格自动计算
