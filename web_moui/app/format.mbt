///|
/// 格式化与数据读取辅助（复用 @lib 计算）。

///|
pub fn pad2(n : Int) -> String {
  n.to_string().pad_start(2, '0')
}

///|
pub fn fmt_num(x : Double) -> String {
  if x == x.floor() {
    "\{x.to_int64()}"
  } else {
    "\{x}"
  }
}

///|
pub fn fmt_rest(x : Double) -> String {
  if x == x.floor() {
    "\{x.to_int()}"
  } else {
    "\{x}"
  }
}

///|
/// 数值隐私遮罩：未显示时输出圆点（对齐 Electron 的 masked_fmt）。
pub fn masked_fmt(show : Bool, x : Double) -> String {
  if show {
    fmt_num(x)
  } else {
    "••••"
  }
}

///|
/// 整数隐私遮罩（工价/扣款）。
pub fn masked_int(show : Bool, n : Int) -> String {
  if show {
    "\{n}"
  } else {
    "••••"
  }
}

///|
/// 取某天的数据（无记录返回空）。
pub fn day_data(model : Model, day : Int) -> @lib.DayData {
  for d in model.days {
    if d.day == day {
      return d
    }
  }
  { day, clock_in: "", clock_out: "" }
}

///|
/// 某天的工时与价格。
pub fn day_stats(model : Model, day : Int) -> (Double, Double) {
  let d = day_data(model, day)
  match (@lib.parse_hhmm(d.clock_in), @lib.parse_hhmm(d.clock_out)) {
    (Some(cin), Some(cout)) =>
      (
        @lib.work_hours(cin, cout, model.rest),
        @lib.day_price(cin, cout, model.rate, model.rest),
      )
    _ => (0.0, 0.0)
  }
}

///|
/// 白/夜班：下班早于上班视为夜班（跨天）。
pub fn shift_of(model : Model, day : Int) -> ShiftType? {
  let d = day_data(model, day)
  match (@lib.parse_hhmm(d.clock_in), @lib.parse_hhmm(d.clock_out)) {
    (Some(cin), Some(cout)) => if cout < cin { Some(Night) } else { Some(Day) }
    _ => None
  }
}

///|
/// 解析 "YYYY-MM-DD" 为 (年, 月, 日)；失败返回 (0,0,0)。
pub fn parse_today(s : String) -> (Int, Int, Int) {
  let parts = s.split("-").to_array()
  if parts.length() == 3 {
    let y = @lib.parse_int_safe(parts[0].to_owned()).unwrap_or(0)
    let m = @lib.parse_int_safe(parts[1].to_owned()).unwrap_or(0)
    let d = @lib.parse_int_safe(parts[2].to_owned()).unwrap_or(0)
    (y, m, d)
  } else {
    (0, 0, 0)
  }
}

///|
/// 汇总当月：出勤天数、总工时、总价格、白/夜班天数。
pub fn month_stats(model : Model) -> MonthStats {
  let mut worked = 0
  let mut hours = 0.0
  let mut price = 0.0
  let mut ds = 0
  let mut ns = 0
  for d in 1..<=@lib.days_in_month(model.year, model.month) {
    let dd = day_data(model, d)
    if dd.clock_in != "" || dd.clock_out != "" {
      worked = worked + 1
      let (h, p) = day_stats(model, d)
      hours = hours + h
      price = price + p
      match shift_of(model, d) {
        Some(Day) => ds = ds + 1
        Some(Night) => ns = ns + 1
        None => ()
      }
    }
  }
  {
    worked_days: worked,
    total_hours: hours,
    total_price: price,
    day_shift: ds,
    night_shift: ns,
  }
}
