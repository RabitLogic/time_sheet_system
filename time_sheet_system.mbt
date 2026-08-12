///|
/// 外包人员工时记录系统 —— 纯数据模型与计算逻辑（不依赖浏览器）。
/// 供 Rabbita Web 前端使用，并提供黑盒测试。

///|
/// 一天的工作记录。`clock_in` / `clock_out` 为自午夜起的分钟数。
pub(all) struct DayRecord {
  day : Int
  clock_in : Int
  clock_out : Int
} derive(Eq, Debug)

///|
/// 一名外包人员的月度考勤数据。
pub(all) struct Employee {
  name : String
  project : String
  subject : String
  rate : Int
  deduction : Int
  records : Array[DayRecord]
} derive(Eq)

///|
/// 一张月度工时表（一个员工一张）。
pub(all) struct TimeSheet {
  year : Int
  month : Int
  title : String
  rest_hours : Double
  employees : Array[Employee]
} derive(Eq)

///|
/// 解析模板得到的一日输入（时间以 "HH:MM" 字符串表示，空串表示未上班）。
pub(all) struct DayData {
  day : Int
  clock_in : String
  clock_out : String
} derive(Eq, Debug)

///|
/// 一张导出用工作表。
pub(all) struct SheetData {
  name : String
  project : String
  subject : String
  rate : Int
  deduction : Int
  days : Array[DayData]
} derive(Eq)

///|
/// 待导出的完整工作簿。`rest_hours` 为每日休息时间（小时），默认 2。
pub(all) struct ExportWorkbook {
  title : String
  year : Int
  month : Int
  rest_hours : Double
  sheets : Array[SheetData]
} derive(Eq)

///|
/// 一个月有多少天。
pub fn days_in_month(year : Int, month : Int) -> Int {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 30
  }
}

///|
/// 返回某日是星期几（周日=0，周一=1 … 周六=6）。
pub fn weekday(year : Int, month : Int, day : Int) -> Int {
  (days_from_civil(year, month, day) + 4) % 7
}

///|
fn is_leap_year(year : Int) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// 将公历日期转换为 Excel 日期序列号（1900 系统）。
/// 1970-01-01 对应 25569。
pub fn excel_serial(year : Int, month : Int, day : Int) -> Int {
  days_from_civil(year, month, day) + 25569
}

///|
/// 从公历日期计算自 1970-01-01 起的天数（Howard Hinnant 算法）。
fn days_from_civil(y : Int, m : Int, d : Int) -> Int {
  let y = if m <= 2 { y - 1 } else { y }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = if m > 2 { m - 3 } else { m + 9 }
  let doy = (153 * mp + 2) / 5 + d - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// 分钟数转换为一天的小数（Excel 时间）。
pub fn time_fraction(minutes : Int) -> Double {
  minutes.to_double() / 1440.0
}

///|
/// 解析 "HH:MM"（或 "H:MM"）为分钟数，无法解析返回 None。
pub fn parse_hhmm(s : String) -> Int? {
  let parts = s.split(":").to_array()
  guard parts.length() == 2 else { return None }
  let hour = parse_int_safe(parts[0].to_owned())
  let minute = parse_int_safe(parts[1].to_owned())
  guard hour is Some(h) && minute is Some(m) else { return None }
  guard h >= 0 && h <= 23 && m >= 0 && m <= 59 else { return None }
  Some(h * 60 + m)
}

///|
/// 分钟数格式化为 "HH:MM"。
pub fn fmt_hhmm(minutes : Int) -> String {
  let h = (minutes / 60).to_string().pad_start(2, '0')
  let m = (minutes % 60).to_string().pad_start(2, '0')
  "\{h}:\{m}"
}

///|
/// 安全解析整数（@string.parse_int 会抛异常）。
pub fn parse_int_safe(s : String) -> Int? {
  Some(@string.parse_int(s.trim())) catch {
    _ => None
  }
}

///|
/// 解析休息时间（小时）：支持 "2"、"2.5"、"1.75h" 等写法，解析失败返回 None。
pub fn parse_rest_hours(s : String) -> Double? {
  let t = s.trim().to_owned()
  if t.length() == 0 {
    return None
  }
  let t = if t.has_suffix("h") || t.has_suffix("H") {
    t[:t.length() - 1].to_owned()
  } else {
    t
  }
  let mut int_part = 0.0
  let mut frac_acc = 0.0
  let mut frac_digits = 0
  let mut in_frac = false
  let mut has_digit = false
  for ch in t {
    if ch >= '0' && ch <= '9' {
      has_digit = true
      if in_frac {
        frac_acc = frac_acc * 10.0 + (ch.to_int() - 48).to_double()
        frac_digits = frac_digits + 1
      } else {
        int_part = int_part * 10.0 + (ch.to_int() - 48).to_double()
      }
    } else if ch == '.' {
      if in_frac {
        return None
      }
      in_frac = true
    } else {
      return None
    }
  }
  if has_digit {
    Some(int_part + frac_acc / pow10(frac_digits))
  } else {
    None
  }
}

///|
fn pow10(n : Int) -> Double {
  let mut acc = 1.0
  for _ in 0..<n {
    acc = acc * 10.0
  }
  acc
}

///|
/// 计算某天的工时（小时）：(下班-上班)/60 - 休息时间。
/// 支持白/夜班：下班时间早于上班时间时视为夜班跨天，自动加 24 小时。
pub fn work_hours(
  clock_in : Int,
  clock_out : Int,
  rest_hours : Double,
) -> Double {
  let mut span = (clock_out - clock_in).to_double() / 60.0
  if span < 0.0 {
    span = span + 24.0
  }
  let result = span - rest_hours
  if result < 0.0 {
    0.0
  } else {
    result
  }
}

///|
/// 计算某天的工价。
pub fn day_price(
  clock_in : Int,
  clock_out : Int,
  rate : Int,
  rest_hours : Double,
) -> Double {
  work_hours(clock_in, clock_out, rest_hours) * rate.to_double()
}

///|
/// 员工某天是否有记录。
pub fn Employee::record(self : Employee, day : Int) -> DayRecord? {
  for r in self.records {
    if r.day == day {
      return Some(r)
    }
  }
  None
}

///|
/// 员工当月总工时。
pub fn Employee::total_hours(self : Employee, rest_hours : Double) -> Double {
  let mut acc = 0.0
  for r in self.records {
    acc = acc + work_hours(r.clock_in, r.clock_out, rest_hours)
  }
  acc
}

///|
/// 员工当月总工价。
pub fn Employee::total_price(self : Employee, rest_hours : Double) -> Double {
  let mut acc = 0.0
  for r in self.records {
    acc = acc + day_price(r.clock_in, r.clock_out, self.rate, rest_hours)
  }
  acc
}

///|
/// 实发金额 = 总工价 - 扣款。
pub fn Employee::net_pay(self : Employee, rest_hours : Double) -> Double {
  let total = self.total_price(rest_hours)
  let result = total - self.deduction.to_double()
  if result < 0.0 {
    0.0
  } else {
    result
  }
}
