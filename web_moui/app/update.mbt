///|
/// update：纯函数，消息 → 新模型。计算全部委托给 @lib。

///|
pub fn update(model : Model, msg : Msg) -> Model {
  match msg {
    SetName(s) => { ..model, name: s }
    SetProject(s) => { ..model, project: s }
    SetSubject(s) => { ..model, subject: s }
    SetRate(s) =>
      { ..model, rate: @lib.parse_int_safe(s).unwrap_or(model.rate) }
    SetRest(s) =>
      { ..model, rest: @lib.parse_rest_hours(s).unwrap_or(model.rest) }
    SetDeduction(s) =>
      { ..model, deduction: @lib.parse_int_safe(s).unwrap_or(model.deduction) }
    SetYear(s) =>
      navigate_to(
        model,
        clamp_range(@lib.parse_int_safe(s).unwrap_or(model.year), 2000, 2100),
        model.month,
      )
    SetMonth(s) =>
      navigate_to(
        model,
        model.year,
        clamp_range(@lib.parse_int_safe(s).unwrap_or(model.month), 1, 12),
      )
    SetDayIn(day, s) => { ..model, days: set_day(model.days, day, s, false) }
    SetDayOut(day, s) => { ..model, days: set_day(model.days, day, s, true) }
    SelectDay(day) => { ..model, selected_day: day }
    PrevMonth => prev_month(model)
    NextMonth => next_month(model)
    ClearDay(day) => { ..model, days: clear_day(model.days, day) }
    CopyPrevDay(day) => { ..model, days: copy_prev_day(model.days, day) }
    ToggleRate => { ..model, show_rate: !model.show_rate }
    ToggleSalary => { ..model, show_salary: !model.show_salary }
    OpenPicker(day, is_out) => { ..model, open_picker: Some({ day, is_out }) }
    ClosePicker => { ..model, open_picker: None }
    PickTime(day, is_out, t) =>
      { ..model, days: set_day(model.days, day, t, is_out), open_picker: None }
    ShowToast(msg) => { ..model, toast: Some(msg) }
    DismissToast => { ..model, toast: None }
  }
}

///|
/// 带副作用的更新（供 Program 使用）：
/// - 翻月/切年月：保存旧月数据，并载入新月数据（wasm 下同步读 localStorage）；
/// - 数据变更：保存当前月；
/// - 其余消息：无副作用。
pub fn update_with_effect(
  model : Model,
  msg : Msg,
) -> (Model, @moui.Effect[Msg]) {
  let nav = is_navigation(msg)
  let m = if nav {
    load_month_data(update(model, msg))
  } else {
    update(model, msg)
  }
  let eff = if nav {
    @moui.Effect::run(key="save-old-month", run=_emit => {
      save_month_host(model.year, model.month, model_to_json(model))
    })
  } else if should_save(msg) {
    @moui.Effect::run(key="save-month", run=_emit => {
      save_month_host(m.year, m.month, model_to_json(m))
    })
  } else {
    @moui.Effect::none()
  }
  (m, eff)
}

///|
fn is_navigation(msg : Msg) -> Bool {
  match msg {
    SetYear(_) | SetMonth(_) | PrevMonth | NextMonth => true
    _ => false
  }
}

///|
fn should_save(msg : Msg) -> Bool {
  match msg {
    SetName(_)
    | SetProject(_)
    | SetSubject(_)
    | SetRate(_)
    | SetRest(_)
    | SetDeduction(_)
    | SetDayIn(_, _)
    | SetDayOut(_, _)
    | ClearDay(_)
    | CopyPrevDay(_)
    | PickTime(_, _, _) => true
    _ => false
  }
}

///|
fn set_day(
  days : Array[@lib.DayData],
  day : Int,
  value : String,
  is_out : Bool,
) -> Array[@lib.DayData] {
  days.map(d => {
    if d.day == day {
      if is_out {
        { day: d.day, clock_in: d.clock_in, clock_out: value }
      } else {
        { day: d.day, clock_in: value, clock_out: d.clock_out }
      }
    } else {
      d
    }
  })
}

///|
fn clear_day(days : Array[@lib.DayData], day : Int) -> Array[@lib.DayData] {
  days.map(d => {
    if d.day == day {
      { day: d.day, clock_in: "", clock_out: "" }
    } else {
      d
    }
  })
}

///|
/// 把最近一个有数据的日期（早于 day）的上下班时间复制到 day。
fn copy_prev_day(days : Array[@lib.DayData], day : Int) -> Array[@lib.DayData] {
  let mut src : @lib.DayData? = None
  for d in days {
    if d.day < day && (d.clock_in != "" || d.clock_out != "") {
      src = Some(d)
    }
  }
  match src {
    Some(s) =>
      days.map(d => {
        if d.day == day {
          { day: d.day, clock_in: s.clock_in, clock_out: s.clock_out }
        } else {
          d
        }
      })
    None => days
  }
}

///|
fn prev_month(model : Model) -> Model {
  if model.month == 1 {
    navigate_to(model, model.year - 1, 12)
  } else {
    navigate_to(model, model.year, model.month - 1)
  }
}

///|
fn next_month(model : Model) -> Model {
  if model.month == 12 {
    navigate_to(model, model.year + 1, 1)
  } else {
    navigate_to(model, model.year, model.month + 1)
  }
}

///|
/// 切到指定年月：重置天数与选中日（纯逻辑，载入由 update_with_effect 处理）。
fn navigate_to(model : Model, year : Int, month : Int) -> Model {
  { ..model, year, month, days: empty_days(), selected_day: 1 }
}

///|
/// 生成 1~31 天的空记录。
pub fn empty_days() -> Array[@lib.DayData] {
  let days : Array[@lib.DayData] = []
  for d in 1..<=31 {
    days.push({ day: d, clock_in: "", clock_out: "" })
  }
  days
}

///|
fn clamp_range(x : Int, lo : Int, hi : Int) -> Int {
  if x < lo {
    lo
  } else if x > hi {
    hi
  } else {
    x
  }
}

///|
/// 初始模型（原型：固定默认年月；持久化/模板读取作为后续接入）。
pub fn Model::new() -> Model {
  {
    loaded: true,
    year: 2026,
    month: 8,
    name: "",
    project: "",
    subject: "上海电气（昂华自动化有限公司）",
    rate: 100,
    deduction: 0,
    rest: 2.0,
    days: empty_days(),
    selected_day: 1,
    today: (0, 0, 0),
    show_rate: false,
    show_salary: false,
    open_picker: None,
    toast: None,
  }
}
