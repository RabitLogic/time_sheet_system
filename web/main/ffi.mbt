///|
/// 与前端 SheetJS 层（bridge.js）之间的 JS FFI 桥。
/// MoonBit 只负责 UI 与数据；xlsx 的解析/生成全部由 SheetJS 完成。

///|
/// 读取内置默认模板（index.html 加载的 default-template.js，同步返回行数据 JSON）
extern "js" fn get_default_template() -> String =
  #| () => { return globalThis.__tss_DEFAULT_TEMPLATE || "" }

///|
/// 返回今天的日期字符串（YYYY-MM-DD），用于日历高亮「今天」。
extern "js" fn get_today() -> String =
  #| () => { const d = new Date(); const p = n => String(n).padStart(2, '0'); return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate()) }

///|
/// 交给 bridge.js 用 SheetJS 生成并下载 xlsx
extern "js" fn export_xlsx(payload : String, filename : String) -> Unit =
  #| (payload, filename) => { if (globalThis.__tss_export) { globalThis.__tss_export(payload, filename) } }

///|
/// 读取某年某月已保存的数据（localStorage），没有则返回空字符串。
extern "js" fn load_month(year : Int, month : Int) -> String =
  #| (year, month) => {
  #|   try { return globalThis.localStorage.getItem("tss_month_" + year + "_" + month) || "" }
  #|   catch (e) { return "" }
  #| }

///|
/// 将某年某月的数据持久化到 localStorage（浏览器 / Electron / Android WebView 通用）。
extern "js" fn save_month(year : Int, month : Int, json : String) -> Unit =
  #| (year, month, json) => {
  #|   try { globalThis.localStorage.setItem("tss_month_" + year + "_" + month, json) } catch (e) { }
  #| }

///|
/// 水印打卡：优先实时相机预览（支持前后摄像头切换），失败回退文件选择。
/// kind 为 "上班"/"下班"。完成后回调 on_done(JSON)，用户取消或失败则回调 on_cancel。
extern "js" fn take_checkin(
  subject : String,
  note : String,
  kind : String,
  on_done : (String) -> Unit,
  on_cancel : () -> Unit,
) -> Unit =
  #| (subject, note, kind, onDone, onCancel) => {
  #|   try {
  #|     if (globalThis.__tss_takeCheckin) {
  #|       globalThis.__tss_takeCheckin(subject, note, kind, onDone, onCancel)
  #|     } else {
  #|       onCancel()
  #|     }
  #|   } catch (e) {
  #|     onCancel()
  #|   }
  #| }

///|
/// 关闭打卡弹窗时停止内嵌相机流，避免后台继续占用摄像头。
extern "js" fn stop_checkin_camera() -> Unit =
  #| () => {
  #|   try {
  #|     if (globalThis.__tss_stopCamera) {
  #|       globalThis.__tss_stopCamera()
  #|     }
  #|   } catch (e) { }
  #| }

///|
/// 保存/下载一张带水印的打卡照片（浏览器下载 / Electron 另存为 / 原生分享面板）。
extern "js" fn save_checkin_photo(data_url : String, filename : String) -> Unit =
  #| (dataUrl, filename) => {
  #|   try {
  #|     if (globalThis.__tss_saveCheckinPhoto) {
  #|       globalThis.__tss_saveCheckinPhoto(dataUrl, filename)
  #|     }
  #|   } catch (e) { }
  #| }

///|
/// 保存到手机相册（原生 App 用 @capacitor-community/media，非原生退化为下载）。
/// 完成/失败回调 on_done(是否成功)。
extern "js" fn save_checkin_to_gallery(
  data_url : String,
  filename : String,
  on_done : (Bool) -> Unit,
) -> Unit =
  #| (dataUrl, filename, onDone) => {
  #|   try {
  #|     if (globalThis.__tss_saveToGallery) {
  #|       globalThis.__tss_saveToGallery(dataUrl, filename, onDone)
  #|     } else {
  #|       onDone(false)
  #|     }
  #|   } catch (e) {
  #|     onDone(false)
  #|   }
  #| }

///|
/// 分享打卡照片到微信等（原生 App 用系统分享面板，非原生退化为下载）。
/// 完成/失败回调 on_done(是否成功)。
extern "js" fn share_checkin_photo(
  data_url : String,
  filename : String,
  on_done : (Bool) -> Unit,
) -> Unit =
  #| (dataUrl, filename, onDone) => {
  #|   try {
  #|     if (globalThis.__tss_shareCheckinPhoto) {
  #|       globalThis.__tss_shareCheckinPhoto(dataUrl, filename, onDone)
  #|     } else {
  #|       onDone(false)
  #|     }
  #|   } catch (e) {
  #|     onDone(false)
  #|   }
  #| }

///|
/// 读取上次输入的打卡位置备注（localStorage），用于下次打卡预填。
extern "js" fn load_checkin_note() -> String =
  #| () => { try { return globalThis.localStorage.getItem("tss_checkin_note") || "" } catch (e) { return "" } }

///|
/// 保存打卡位置备注（记录上次输入，下次打卡自动预填）。
extern "js" fn save_checkin_note(note : String) -> Unit =
  #| (note) => { try { globalThis.localStorage.setItem("tss_checkin_note", note) } catch (e) { } }

///|
/// 读取主题偏好（localStorage，深色返回 true）。
extern "js" fn load_theme() -> Bool =
  #| () => { try { return globalThis.localStorage.getItem("tss_theme") === "1" } catch (e) { return false } }

///|
/// 保存主题偏好。
extern "js" fn save_theme(dark : Bool) -> Unit =
  #| (dark) => { try { globalThis.localStorage.setItem("tss_theme", dark ? "1" : "0") } catch (e) { } }

///|
/// 应用主题：在 <html> 上设置 data-theme，驱动 SCSS 变量切换（亮/暗）。
extern "js" fn apply_theme(dark : Bool) -> Unit =
  #| (dark) => { try { document.documentElement.setAttribute("data-theme", dark ? "dark" : "light") } catch (e) { } }

///|
/// 读取某年某月已保存的打卡记录（localStorage，JSON 数组，无记录返回 "[]"）。
extern "js" fn load_checkins(year : Int, month : Int) -> String =
  #| (year, month) => {
  #|   try { return globalThis.__tss_loadCheckins(year, month) } catch (e) { return "[]" }
  #| }

///|
/// 将某年某月的打卡记录持久化到 localStorage（含照片 base64）。
extern "js" fn save_checkins(year : Int, month : Int, json : String) -> Unit =
  #| (year, month, json) => {
  #|   try { globalThis.__tss_saveCheckins(year, month, json) } catch (e) { }
  #| }
