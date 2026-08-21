///|
/// 月度持久化与今日日期：wasm-gc 走浏览器（host imports），native 为 no-op。
///
/// 字符串无法直接跨 wasm-gc/JS 边界传递，这里采用与 `wzzc-dev/window/web`
/// 相同的流式协议：MoonBit 侧按字符把 String 写入 JS 句柄，或按 id 从 JS
/// 读回 String。所有 host 函数都放在 `moui_timesheet` 模块，由
/// `web_moui/web_wasm/index.html` 在 `bootMouiWasmGcApp` 的 imports 中提供。

///|
#cfg(target="wasm-gc")
#external
priv type WebString

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_begin_create_string() -> WebString = "moui_timesheet" "begin_create_string"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_append_char(handle : WebString, ch : Char) -> Unit = "moui_timesheet" "append_char"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_finish_create_string(handle : WebString) -> WebString = "moui_timesheet" "finish_create_string"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_begin_read_string(id : Int) -> WebString = "moui_timesheet" "begin_read_string"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_read_char(handle : WebString) -> Int = "moui_timesheet" "read_char"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_finish_read_string(handle : WebString) -> Unit = "moui_timesheet" "finish_read_string"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_get_today_id() -> Int = "moui_timesheet" "get_today"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_get_now_id() -> Int = "moui_timesheet" "get_now"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_load_month_id(year : Int, month : Int) -> Int = "moui_timesheet" "load_month"

///|
#cfg(target="wasm-gc")
extern "wasm" fn ts_save_month(
  year : Int,
  month : Int,
  handle : WebString,
) -> Unit = "moui_timesheet" "save_month"

///|
/// 把 MoonBit String 逐字符写入 JS 句柄。
#cfg(target="wasm-gc")
fn to_web_string(s : String) -> WebString {
  let handle = ts_begin_create_string()
  for i in 0..<s.length() {
    ts_append_char(handle, s.code_unit_at(i).unsafe_to_char())
  }
  ts_finish_create_string(handle)
}

///|
/// 从 JS 侧按 id 读回 String。
#cfg(target="wasm-gc")
fn from_web_id(id : Int) -> String {
  let buf = StringBuilder::new()
  let handle = ts_begin_read_string(id)
  while true {
    let ch = ts_read_char(handle)
    if ch == -1 {
      break
    }
    buf.write_char(ch.unsafe_to_char())
  }
  ts_finish_read_string(handle)
  buf.to_string()
}

///|
#cfg(target="wasm-gc")
fn get_today_host() -> String {
  from_web_id(ts_get_today_id())
}

///|
#cfg(target="wasm-gc")
fn get_now_host() -> String {
  from_web_id(ts_get_now_id())
}

///|
#cfg(target="wasm-gc")
fn load_month_host(year : Int, month : Int) -> String {
  from_web_id(ts_load_month_id(year, month))
}

///|
#cfg(target="wasm-gc")
fn save_month_host(year : Int, month : Int, json : String) -> Unit {
  ts_save_month(year, month, to_web_string(json))
}

///|
#cfg(target="native")
fn get_today_host() -> String {
  ""
}

///|
#cfg(target="native")
fn get_now_host() -> String {
  ""
}

///|
#cfg(target="native")
fn load_month_host(_year : Int, _month : Int) -> String {
  ""
}

///|
#cfg(target="native")
fn save_month_host(_year : Int, _month : Int, _json : String) -> Unit {
  ()
}

///|
/// 将月度模型序列化为 JSON 字符串（仅存有数据的日期）。
pub fn model_to_json(model : Model) -> String {
  let days : Array[Json] = []
  for d in model.days {
    if d.clock_in != "" || d.clock_out != "" {
      days.push(
        Json::object(
          Map::from_array([
            ("day", Json::number(d.day.to_double(), repr="\{d.day}")),
            ("clock_in", Json::string(d.clock_in)),
            ("clock_out", Json::string(d.clock_out)),
          ]),
        ),
      )
    }
  }
  Json::object(
    Map::from_array([
      ("name", Json::string(model.name)),
      ("project", Json::string(model.project)),
      ("subject", Json::string(model.subject)),
      ("rate", Json::number(model.rate.to_double(), repr="\{model.rate}")),
      (
        "deduction",
        Json::number(model.deduction.to_double(), repr="\{model.deduction}"),
      ),
      ("rest", Json::number(model.rest)),
      ("days", Json::array(days)),
    ]),
  ).stringify()
}

///|
/// 读取当前年月已保存的数据并合并进模型（无保存数据则原样返回）。
pub fn load_month_data(model : Model) -> Model {
  let saved = load_month_host(model.year, model.month)
  let parsed = @json.parse(saved) catch { _ => return model }
  match parsed {
    Object(map) =>
      {
        ..model,
        name: jstr(map, "name", model.name),
        project: jstr(map, "project", model.project),
        subject: jstr(map, "subject", model.subject),
        rate: jint(map, "rate", model.rate),
        deduction: jint(map, "deduction", model.deduction),
        rest: jdbl(map, "rest", model.rest),
        days: jdays(map.get("days"), model.days),
      }
    _ => model
  }
}

///|
fn jstr(map : Map[String, Json], key : String, fallback : String) -> String {
  match map.get(key) {
    Some(String(s)) => s
    Some(Number(n, ..)) => fmt_num(n)
    _ => fallback
  }
}

///|
fn jint(map : Map[String, Json], key : String, fallback : Int) -> Int {
  match map.get(key) {
    Some(Number(n, ..)) => n.round().to_int()
    Some(String(s)) => @lib.parse_int_safe(s).unwrap_or(fallback)
    _ => fallback
  }
}

///|
fn jdbl(map : Map[String, Json], key : String, fallback : Double) -> Double {
  match map.get(key) {
    Some(Number(n, ..)) => n
    Some(String(s)) => @lib.parse_rest_hours(s).unwrap_or(fallback)
    _ => fallback
  }
}

///|
/// 解析 days 数组并覆盖到基准天数上（先做一份拷贝，避免污染入参）。
fn jdays(json_days : Json?, base : Array[@lib.DayData]) -> Array[@lib.DayData] {
  let days : Array[@lib.DayData] = []
  for d in base {
    days.push(d)
  }
  match json_days {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          Object(m) => {
            let day = jint(m, "day", 0)
            if day >= 1 && day <= 31 {
              days[day - 1] = {
                day,
                clock_in: jstr(m, "clock_in", ""),
                clock_out: jstr(m, "clock_out", ""),
              }
            }
          }
          _ => ()
        }
      }
    _ => ()
  }
  days
}
