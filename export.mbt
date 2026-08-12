///|
/// 构造用于 SheetJS 导出的 JSON 载荷。
///
/// 载荷结构（JS 端用 XLSX.utils.aoa_to_sheet / book_append_sheet / writeFile 落地）：
/// ```json
/// {
///   "sheets": [
///     {
///       "name": "王旭",
///       "aoa": [ ...二维数组... ],
///       "merges": [ { "s": {"r":0,"c":0}, "e": {"r":0,"c":5} }, ... ],
///       "cols": [ {"wch":11}, ... ],
///       "zmap": { "B7": "yyyy/m/d", ... }
///     }
///   ]
/// }
/// ```

///|
pub fn build_export_json(wb : ExportWorkbook) -> String {
  let sheets : Array[Json] = []
  for sheet in wb.sheets {
    sheets.push(build_sheet_json(wb, sheet))
  }
  Json::object(Map::from_array([("sheets", Json::array(sheets))])).stringify()
}

///|
fn build_sheet_json(wb : ExportWorkbook, sheet : SheetData) -> Json {
  let days_count = days_in_month(wb.year, wb.month)
  let rest = wb.rest_hours
  // aoa 主体
  let aoa : Array[Json] = []
  let total_price = sheet_total_price(sheet, rest)
  let net = total_price - sheet.deduction.to_double()
  aoa.push(
    cells([
      str("外包人员考勤表"),
      nullv(),
      nullv(),
      nullv(),
      nullv(),
      nullv(),
    ]),
  )
  aoa.push(
    cells([
      str("项目名称"),
      str(sheet.project),
      nullv(),
      nullv(),
      nullv(),
      nullv(),
    ]),
  )
  aoa.push(
    cells([
      str("主体名称"),
      str(sheet.subject),
      nullv(),
      nullv(),
      nullv(),
      nullv(),
    ]),
  )
  aoa.push(
    cells([
      str("工价"),
      str("\{sheet.rate}/H"),
      nullv(),
      str("姓名"),
      str(sheet.name),
      nullv(),
    ]),
  )
  aoa.push(
    cells([
      str("扣款"),
      num(sheet.deduction.to_double()),
      nullv(),
      str("实发"),
      num(net),
      nullv(),
    ]),
  )
  aoa.push(
    cells([
      str("序号"),
      str("日期"),
      str("上班时间"),
      str("下班时间"),
      str("工时"),
      str("价格"),
    ]),
  )
  for day in 1..<=days_count {
    aoa.push(day_row_json(wb, sheet, day, rest))
  }
  // merges
  let merges : Array[Json] = [
    merge_json(0, 0, 0, 5),
    merge_json(1, 1, 1, 5),
    merge_json(2, 1, 2, 5),
    merge_json(3, 1, 3, 2),
    merge_json(3, 4, 3, 5),
    merge_json(4, 1, 4, 2),
    merge_json(4, 4, 4, 5),
  ]
  // cols
  let cols : Array[Json] = [
    wch(11.0),
    wch(12.2),
    wch(14.0),
    wch(16.0),
    wch(15.1),
    wch(18.1),
  ]
  // zmap：数据区数字格式（B 日期 / C、D 时间 / E 工时 / F 价格）
  let zmap : Array[(String, String)] = []
  for day in 1..<=days_count {
    let row = day + 6
    if sheet.record(day) is Some(_) {
      zmap.push(("\{col_letter(2)}\{row}", "yyyy/m/d"))
      zmap.push(("\{col_letter(3)}\{row}", "h:mm"))
      zmap.push(("\{col_letter(4)}\{row}", "h:mm"))
      zmap.push(("\{col_letter(5)}\{row}", "0.0"))
      zmap.push(("\{col_letter(6)}\{row}", "#,##0"))
    }
  }
  Json::object(
    Map::from_array([
      ("name", Json::string(sheet.name)),
      ("aoa", Json::array(aoa)),
      ("merges", Json::array(merges)),
      ("cols", Json::array(cols)),
      (
        "zmap",
        Json::object(
          Map::from_iter(zmap.map(kv => (kv.0, Json::string(kv.1))).iter()),
        ),
      ),
    ]),
  )
}

///|
fn sheet_total_price(sheet : SheetData, rest : Double) -> Double {
  let mut acc = 0.0
  for d in sheet.days {
    match parse_hhmm(d.clock_in) {
      Some(cin) =>
        match parse_hhmm(d.clock_out) {
          Some(cout) => acc = acc + day_price(cin, cout, sheet.rate, rest)
          None => ()
        }
      None => ()
    }
  }
  acc
}

///|
fn SheetData::record(self : SheetData, day : Int) -> DayData? {
  for d in self.days {
    if d.day == day {
      return Some(d)
    }
  }
  None
}

///|
fn day_row_json(
  wb : ExportWorkbook,
  sheet : SheetData,
  day : Int,
  rest : Double,
) -> Json {
  let index = num(day.to_double())
  match sheet.record(day) {
    Some(d) =>
      match (parse_hhmm(d.clock_in), parse_hhmm(d.clock_out)) {
        (Some(cin), Some(cout)) => {
          let serial = excel_serial(wb.year, wb.month, day)
          let hours = work_hours(cin, cout, rest)
          let price = day_price(cin, cout, sheet.rate, rest)
          cells([
            index,
            num(serial.to_double(), repr="\{serial}"),
            num(time_fraction(cin)),
            num(time_fraction(cout)),
            num(hours),
            num(price),
          ])
        }
        _ => cells([index, nullv(), nullv(), nullv(), nullv(), nullv()])
      }
    None => cells([index, nullv(), nullv(), nullv(), nullv(), nullv()])
  }
}

///|
fn cells(xs : Array[Json]) -> Json {
  Json::array(xs)
}

///|
fn str(s : String) -> Json {
  Json::string(s)
}

///|
fn nullv() -> Json {
  Json::null()
}

///|
/// 数字 JSON；若给定 repr 则原样输出（用于整数序列号等）。
fn num(n : Double, repr? : String) -> Json {
  match repr {
    Some(r) => Json::number(n, repr=r)
    None => Json::number(n)
  }
}

///|
fn merge_json(r1 : Int, c1 : Int, r2 : Int, c2 : Int) -> Json {
  Json::object(
    Map::from_array([
      (
        "s",
        Json::object(
          Map::from_array([
            ("r", Json::number(r1.to_double(), repr="\{r1}")),
            ("c", Json::number(c1.to_double(), repr="\{c1}")),
          ]),
        ),
      ),
      (
        "e",
        Json::object(
          Map::from_array([
            ("r", Json::number(r2.to_double(), repr="\{r2}")),
            ("c", Json::number(c2.to_double(), repr="\{c2}")),
          ]),
        ),
      ),
    ]),
  )
}

///|
fn wch(w : Double) -> Json {
  Json::object(Map::from_array([("wch", Json::number(w))]))
}

///|
fn col_letter(index : Int) -> String {
  match index {
    1 => "A"
    2 => "B"
    3 => "C"
    4 => "D"
    5 => "E"
    _ => "F"
  }
}
