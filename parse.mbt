///|
/// 解析前端 SheetJS `sheet_to_json(ws, { header: 1 })` 返回的行数据（JSON 字符串），
/// 还原为本模板结构（标题块 + 序号/日期/上班/下班/工时/价格 数据表）。
///
/// 行布局（与 `科沐恒外包人员工时.xlsx` 模板一致，0 起始索引）：
///   0: 标题         1: 项目名称       2: 主体名称
///   3: 工价 | 姓名   4: 扣款 | 实发    5: 表头
///   6..: 数据行（序号, 日期, 上班, 下班, 工时, 价格）

///|
pub fn parse_template_rows(rows_json : String) -> Result[SheetData, String] {
  let json = @json.parse(rows_json) catch {
    _ => return Err("不是有效的 JSON 行数据")
  }
  match json {
    Array(rows) => parse_rows(rows)
    _ => Err("模板数据格式不正确：应为二维数组")
  }
}

///|
fn parse_rows(rows : Array[Json]) -> Result[SheetData, String] {
  let title = cell_str(rows, 0, 0, "外包人员考勤表")
  let project = cell_str(rows, 1, 1, "")
  let subject = cell_str(rows, 2, 1, "")
  let rate = parse_rate(cell_str(rows, 3, 1, "100/H"))
  let name = cell_str(rows, 3, 4, "员工")
  let deduction = cell_int(rows, 4, 1, 0)
  let days : Array[DayData] = []
  for day in 1..<=31 {
    let row = day + 5 // 0 起始：数据行从 6 开始
    let cin = cell_time(rows, row, 2)
    let cout = cell_time(rows, row, 3)
    match (cin, cout) {
      (Some(cin), Some(cout)) =>
        days.push({ day, clock_in: fmt_hhmm(cin), clock_out: fmt_hhmm(cout) })
      _ => days.push({ day, clock_in: "", clock_out: "" })
    }
  }
  ignore(title)
  Ok({ name, project, subject, rate, deduction, days })
}

///|
fn cell(rows : Array[Json], row : Int, col : Int) -> Json? {
  match rows.get(row) {
    Some(Array(arr)) => arr.get(col)
    _ => None
  }
}

///|
fn cell_str(
  rows : Array[Json],
  row : Int,
  col : Int,
  fallback : String,
) -> String {
  match cell(rows, row, col) {
    Some(String(s)) => s
    Some(Number(n, ..)) => num_str(n)
    _ => fallback
  }
}

///|
fn cell_int(rows : Array[Json], row : Int, col : Int, fallback : Int) -> Int {
  match cell(rows, row, col) {
    Some(Number(n, ..)) => n.round().to_int()
    Some(String(s)) => parse_int_safe(s).unwrap_or(fallback)
    _ => fallback
  }
}

///|
/// 读取时间单元格（Excel 时间小数），转换为分钟数。
fn cell_time(rows : Array[Json], row : Int, col : Int) -> Int? {
  match cell(rows, row, col) {
    Some(Number(n, ..)) =>
      if n > 0.0 && n <= 1.0 {
        Some((n * 1440.0).round().to_int())
      } else {
        None
      }
    _ => None
  }
}

///|
fn parse_rate(s : String) -> Int {
  // 如 "100/H"、"100"、"100元/时"
  let mut acc : String = ""
  for ch in s {
    if ch >= '0' && ch <= '9' {
      acc = acc + ch.to_string()
    } else if ch == '.' {
      break
    } else if acc.length() > 0 {
      break
    }
  }
  if acc.length() == 0 {
    100
  } else {
    parse_int_safe(acc).unwrap_or(100)
  }
}

///|
fn num_str(n : Double) -> String {
  if n == n.floor() {
    "\{n.to_int64()}"
  } else {
    "\{n}"
  }
}
