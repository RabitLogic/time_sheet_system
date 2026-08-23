///|
/// 初始状态：同步载入内置默认模板《科沐恒外包人员工时.xlsx》，再合并本月已保存数据。

///|
fn initial_model() -> Model {
  let base = {
    loaded: false,
    year: 2026,
    month: 8,
    name: "",
    project: "",
    subject: "上海电气（昂华自动化有限公司）",
    rate: 100,
    deduction: 0,
    rest: 2.0,
    days: empty_days(),
    status: "",
    open_picker: None,
    selected_day: 1,
    show_salary: false,
    show_rate: false,
    dark: load_theme(),
    checkins: [],
    show_checkin: false,
    show_cam: false,
    selected_checkin: 0,
    checkin_note: load_checkin_note(),
    edit_checkin: false,
    edit_date: "",
    edit_time: "",
    edit_addr: "",
  }
  let model = match @lib.parse_template_rows(get_default_template()) {
    Ok(sheet) =>
      {
        ..base,
        loaded: true,
        // 只取模板格式（主体/工价/扣款等），不导入示例数据与个人隐私
        name: "",
        project: sheet.project,
        subject: sheet.subject,
        rate: sheet.rate,
        deduction: sheet.deduction,
        days: empty_days(),
        status: "",
        selected_day: 1,
      }
    Err(_) => base
  }
  // 载入本月已保存的数据（若有），实现每月工时/金额持久化；同时载入本月打卡记录
  let m = load_month_data(model, model.year, model.month)
  let m2 = { ..m, checkins: load_checkins_model(m.year, m.month) }
  apply_theme(m2.dark)
  m2
}

///|
fn empty_days() -> Array[@lib.DayData] {
  let days : Array[@lib.DayData] = []
  for day in 1..<=31 {
    days.push({ day, clock_in: "", clock_out: "" })
  }
  days
}
