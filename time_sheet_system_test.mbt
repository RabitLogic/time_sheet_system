///|
test "days_in_month" {
  assert_eq(@time_sheet_system.days_in_month(2026, 2), 28)
  assert_eq(@time_sheet_system.days_in_month(2024, 2), 29)
  assert_eq(@time_sheet_system.days_in_month(2026, 8), 31)
  assert_eq(@time_sheet_system.days_in_month(2026, 4), 30)
  assert_eq(@time_sheet_system.days_in_month(2026, 12), 31)
}

///|
test "excel_serial" {
  // 1970-01-01 对应 Excel 序列号 25569
  assert_eq(@time_sheet_system.excel_serial(1970, 1, 1), 25569)
  // 2026-08-01 对应 46235（模板数据的校准基准）
  assert_eq(@time_sheet_system.excel_serial(2026, 8, 1), 46235)
  assert_eq(@time_sheet_system.excel_serial(2026, 8, 31), 46265)
}

///|
test "time_fraction" {
  assert_eq(@time_sheet_system.time_fraction(8 * 60), 8.0 / 24.0)
  assert_eq(@time_sheet_system.time_fraction(23 * 60), 23.0 / 24.0)
}

///|
test "weekday" {
  // 1970-01-01 星期四
  assert_eq(@time_sheet_system.weekday(1970, 1, 1), 4)
  // 2026-08-01 星期六
  assert_eq(@time_sheet_system.weekday(2026, 8, 1), 6)
  // 2026-08-12 星期三
  assert_eq(@time_sheet_system.weekday(2026, 8, 12), 3)
  // 2026-08-31 星期一
  assert_eq(@time_sheet_system.weekday(2026, 8, 31), 1)
}

///|
test "parse and format hhmm" {
  assert_eq(@time_sheet_system.parse_hhmm("08:00"), Some(480))
  assert_eq(@time_sheet_system.parse_hhmm("23:30"), Some(1410))
  assert_eq(@time_sheet_system.parse_hhmm("8:5"), Some(485))
  assert_eq(@time_sheet_system.parse_hhmm(""), None)
  assert_eq(@time_sheet_system.parse_hhmm("bad"), None)
  assert_eq(@time_sheet_system.parse_hhmm("25:00"), None)
  assert_eq(@time_sheet_system.fmt_hhmm(480), "08:00")
  assert_eq(@time_sheet_system.fmt_hhmm(485), "08:05")
}

///|
test "work hours and price" {
  // 白班 08:00 - 23:00，减去 2h 休息 = 13h
  assert_eq(@time_sheet_system.work_hours(480, 1380, 2.0), 13.0)
  // 白班 10:00 - 23:00，减去 2h 休息 = 11h
  assert_eq(@time_sheet_system.work_hours(600, 1380, 2.0), 11.0)
  // 价格 = 工时 × 工价
  assert_eq(@time_sheet_system.day_price(480, 1380, 100, 2.0), 1300.0)
  // 夜班 23:00 - 次日 08:00：跨天 +24h → 9h，减去 2h 休息 = 7h
  assert_eq(@time_sheet_system.work_hours(1380, 480, 2.0), 7.0)
  // 夜班 20:00 - 次日 04:00：8h - 2h = 6h
  assert_eq(@time_sheet_system.work_hours(1200, 240, 2.0), 6.0)
  // 休息时间可配置（1.5h）
  assert_eq(@time_sheet_system.work_hours(480, 1380, 1.5), 13.5)
  // 工作时间不足以覆盖休息时间 → 0
  assert_eq(@time_sheet_system.work_hours(480, 600, 2.0), 0.0)
}

///|
test "parse template rows roundtrip" {
  let r0 = Json::array([
    Json::string("外包人员考勤表"),
    Json::null(),
    Json::null(),
    Json::null(),
    Json::null(),
    Json::null(),
  ])
  let r1 = Json::array([
    Json::string("项目名称"),
    Json::string("项目X"),
    Json::null(),
    Json::null(),
    Json::null(),
    Json::null(),
  ])
  let r2 = Json::array([
    Json::string("主体名称"),
    Json::string("主体Y"),
    Json::null(),
    Json::null(),
    Json::null(),
    Json::null(),
  ])
  let r3 = Json::array([
    Json::string("工价"),
    Json::string("100/H"),
    Json::null(),
    Json::string("姓名"),
    Json::string("李四"),
    Json::null(),
  ])
  let r4 = Json::array([
    Json::string("扣款"),
    Json::number(50.0),
    Json::null(),
    Json::string("实发"),
    Json::null(),
    Json::null(),
  ])
  let r5 = Json::array([
    Json::string("序号"),
    Json::string("日期"),
    Json::string("上班时间"),
    Json::string("下班时间"),
    Json::string("工时"),
    Json::string("价格"),
  ])
  // 第 1 天：08:00-23:00（0.3333... / 0.9583...）
  let d1 = Json::array([
    Json::number(1.0),
    Json::number(46235.0),
    Json::number(0.3333333333333333),
    Json::number(0.9583333333333334),
    Json::number(13.0),
    Json::number(1300.0),
  ])
  let rows : Array[Json] = [r0, r1, r2, r3, r4, r5, d1]
  let json = Json::array(rows).stringify()
  match @time_sheet_system.parse_template_rows(json) {
    Ok(sheet) => {
      assert_eq(sheet.name, "李四")
      assert_eq(sheet.project, "项目X")
      assert_eq(sheet.subject, "主体Y")
      assert_eq(sheet.rate, 100)
      assert_eq(sheet.deduction, 50)
      assert_eq(sheet.days.length(), 31)
      assert_eq(sheet.days[0].clock_in, "08:00")
      assert_eq(sheet.days[0].clock_out, "23:00")
      assert_eq(sheet.days[1].clock_in, "")
    }
    Err(msg) => abort("parse failed: \{msg}")
  }
}

///|
test "build export json" {
  let days : Array[@time_sheet_system.DayData] = [
    { day: 1, clock_in: "08:00", clock_out: "18:00" },
    { day: 2, clock_in: "09:00", clock_out: "17:00" },
  ]
  let sheet : @time_sheet_system.SheetData = {
    name: "张三",
    project: "项目A",
    subject: "主体B",
    rate: 100,
    deduction: 30,
    days,
  }
  let wb : @time_sheet_system.ExportWorkbook = {
    title: "外包人员考勤表",
    year: 2026,
    month: 8,
    rest_hours: 2.0,
    sheets: [sheet],
  }
  let json = @time_sheet_system.build_export_json(wb)
  assert_true(json.has_prefix("{"))
  assert_true(json.contains("\"sheets\""))
  assert_true(json.contains("\"aoa\""))
  assert_true(json.contains("\"merges\""))
  assert_true(json.contains("\"zmap\""))
  assert_true(json.contains("\"张三\""))
  assert_true(json.contains("\"100/H\""))
  // 2026-08-01 序列号
  assert_true(json.contains("46235"))
  // 08:00-18:00 → 工时 8h，价格 800
  assert_true(json.contains("800"))
  // 09:00-17:00 → 工时 6h
  assert_true(json.contains("600"))
}

///|
test "employee totals" {
  let emp : @time_sheet_system.Employee = {
    name: "王旭",
    project: "",
    subject: "上海电气（昂华自动化有限公司）",
    rate: 100,
    deduction: 200,
    records: [
      { day: 1, clock_in: 480, clock_out: 1380 },
      { day: 2, clock_in: 480, clock_out: 1380 },
    ],
  }
  // 每天 13h，两天 26h
  assert_eq(emp.total_hours(2.0), 26.0)
  // 总价 2600，扣款 200 → 实发 2400
  assert_eq(emp.total_price(2.0), 2600.0)
  assert_eq(emp.net_pay(2.0), 2400.0)
}
