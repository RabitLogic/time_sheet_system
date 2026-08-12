///|
/// 状态更新：处理消息、自动持久化、toast 定时消失。

///|
fn update(model : Model, msg : Msg, emit : Emit[Msg]) -> (Model, Cmd) {
  let (m, cmd) = match msg {
    Export => export_action(model)
    SetName(s) => ({ ..model, name: s }, none)
    SetProject(s) => ({ ..model, project: s }, none)
    SetSubject(s) => ({ ..model, subject: s }, none)
    SetRate(s) =>
      ({ ..model, rate: @lib.parse_int_safe(s).unwrap_or(model.rate) }, none)
    SetRest(s) =>
      ({ ..model, rest: @lib.parse_rest_hours(s).unwrap_or(model.rest) }, none)
    SetYear(s) =>
      navigate_to(
        model,
        @lib.parse_int_safe(s).unwrap_or(model.year),
        model.month,
      )
    SetMonth(s) =>
      navigate_to(
        model,
        model.year,
        @lib.parse_int_safe(s).unwrap_or(model.month),
      )
    SetDayIn(day, s) =>
      ({ ..model, days: set_day(model.days, day, s, false) }, none)
    SetDayOut(day, s) =>
      ({ ..model, days: set_day(model.days, day, s, true) }, none)
    OpenPicker(day, is_out) =>
      ({ ..model, open_picker: Some({ day, is_out }) }, none)
    ClosePicker => ({ ..model, open_picker: None }, none)
    PickTime(day, is_out, t) =>
      (
        {
          ..model,
          open_picker: None,
          days: set_day(model.days, day, t, is_out),
        },
        none,
      )
    SelectDay(day) => ({ ..model, selected_day: day }, none)
    PrevMonth =>
      if model.month == 1 {
        navigate_to(model, model.year - 1, 12)
      } else {
        navigate_to(model, model.year, model.month - 1)
      }
    NextMonth =>
      if model.month == 12 {
        navigate_to(model, model.year + 1, 1)
      } else {
        navigate_to(model, model.year, model.month + 1)
      }
    ClearDay(day) => ({ ..model, days: clear_day(model.days, day) }, none)
    ToggleSalary => ({ ..model, show_salary: !model.show_salary }, none)
    ToggleRate => ({ ..model, show_rate: !model.show_rate }, none)
    ClearStatus => ({ ..model, status: "" }, none)
  }
  // 数据变更后自动持久化当前月份（导航类已自行处理读写）
  match msg {
    SetName(_)
    | SetProject(_)
    | SetSubject(_)
    | SetRate(_)
    | SetRest(_)
    | SetDayIn(_, _)
    | SetDayOut(_, _)
    | PickTime(_, _, _)
    | ClearDay(_) => save_current(m)
    _ => ()
  }
  // 状态提示（toast）3 秒后自动消失
  if model.status != m.status && m.status != "" {
    let delayed = @cmd.delay(emit(ClearStatus), 3000)
    (m, @cmd.batch([cmd, delayed]))
  } else {
    (m, cmd)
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
/// 清空某一天的上下班时间。
fn clear_day(days : Array[@lib.DayData], day : Int) -> Array[@lib.DayData] {
  days.map(d => {
    if d.day == day {
      { day: d.day, clock_in: "", clock_out: "" }
    } else {
      d
    }
  })
}
