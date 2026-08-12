///|
/// 与前端 SheetJS 层（bridge.js）之间的 JS FFI 桥。
/// MoonBit 只负责 UI 与数据；xlsx 的解析/生成全部由 SheetJS 完成。

///|
/// 触发隐藏的文件选择框（bridge.js 中实现）
extern "js" fn trigger_file_pick() -> Unit =
  #| () => { if (globalThis.__tss_pick_file) { globalThis.__tss_pick_file() } }

///|
/// 读取内置默认模板（index.html 加载的 default-template.js，同步返回行数据 JSON）
extern "js" fn get_default_template() -> String =
  #| () => { return globalThis.__tss_DEFAULT_TEMPLATE || "" }

///|
/// 返回今天的日期字符串（YYYY-MM-DD），用于日历高亮「今天」。
extern "js" fn get_today() -> String =
  #| () => { const d = new Date(); const p = n => String(n).padStart(2, '0'); return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate()) }

///|
/// 注册“解析完成”回调：bridge.js 解析 xlsx 后把行数据 JSON 回调给 MoonBit
extern "js" fn register_parsed_callback(cb : (String) -> Unit) -> Unit =
  #| (cb) => { globalThis.__tss_on_parsed = (json) => cb(json) }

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
