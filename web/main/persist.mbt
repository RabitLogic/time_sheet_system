///|
/// 月度数据持久化：JSON 序列化 / 解析 + localStorage 读写（按 年/月）。

///|
fn model_to_json(model : Model) -> String {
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
/// 解析 localStorage 里保存的月度数据；失败返回 None。
/// 返回 (姓名, 项目, 主体, 工价, 扣款, 休息, 日期记录)。
fn json_to_model(
  json : String,
) -> (String, String, String, Int, Int, Double, Array[@lib.DayData])? {
  let parsed = @json.parse(json) catch { _ => return None }
  match parsed {
    Object(map) =>
      Some(
        (
          jstr(map, "name", ""),
          jstr(map, "project", ""),
          jstr(map, "subject", ""),
          jint(map, "rate", 100),
          jint(map, "deduction", 0),
          jdbl(map, "rest", 2.0),
          jdays(map.get("days")),
        ),
      )
    _ => None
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
fn jdays(json_days : Json?) -> Array[@lib.DayData] {
  let days = empty_days()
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
            } else {
              ()
            }
          }
          _ => ()
        }
      }
    _ => ()
  }
  days
}

///|
/// 持久化当前月份（若已加载模板）。
fn save_current(model : Model) -> Unit {
  if model.loaded {
    save_month(model.year, model.month, model_to_json(model))
  }
}

///|
/// 载入指定年月的已保存数据；无记录时保持模板格式、清空日期。
fn load_month_data(model : Model, year : Int, month : Int) -> Model {
  let saved = load_month(year, month)
  match json_to_model(saved) {
    Some((name, project, subject, rate, deduction, rest, days)) =>
      {
        ..model,
        year,
        month,
        name,
        project,
        subject,
        rate,
        deduction,
        rest,
        days,
      }
    None => { ..model, year, month, days: empty_days() }
  }
}

///|
/// 切换月份：先保存当前月，再载入目标月（含打卡记录）。
fn navigate_to(model : Model, year : Int, month : Int) -> (Model, Cmd) {
  save_current(model)
  save_checkins(model.year, model.month, checkins_to_json(model.checkins))
  let m = load_month_data(model, year, month)
  (
    {
      ..m,
      year,
      month,
      selected_day: 1,
      checkins: load_checkins_model(year, month),
      selected_checkin: 0,
    },
    none,
  )
}
