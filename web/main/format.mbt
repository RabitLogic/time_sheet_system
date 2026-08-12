///|
/// 格式化与解析辅助函数。

///|
fn pad2(n : Int) -> String {
  n.to_string().pad_start(2, '0')
}

///|
fn fmt_num(x : Double) -> String {
  if x == x.floor() {
    "\{x.to_int64()}"
  } else {
    "\{x}"
  }
}

///|
/// 数值隐私遮罩：未显示时输出圆点，避免旁窥工资/工时。
fn masked_fmt(show : Bool, x : Double) -> String {
  if show {
    fmt_num(x)
  } else {
    "••••"
  }
}

///|
/// 格式化休息时间（整数小时去掉小数点）。
fn fmt_rest(x : Double) -> String {
  if x == x.floor() {
    "\{x.to_int()}"
  } else {
    "\{x}"
  }
}

///|
/// 解析 "YYYY-MM-DD" 为 (年, 月, 日)。
fn parse_today(s : String) -> (Int, Int, Int) {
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
