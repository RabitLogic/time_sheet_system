///|
/// 选中日期详情：上下班时间输入、工时/价格统计与清除。

///|
fn day_detail(emit : Emit[Msg], model : Model) -> Html {
  let day = model.selected_day
  let d = day_data(model, day)
  let (hours, price) = day_stats(model, day)
  let recorded = d.clock_in != "" || d.clock_out != ""
  div(class="day-detail") <| [
    div(class="day-head") <| [
      strong("\{model.year}-\{pad2(model.month)}-\{pad2(day)}"),
      shift_badge(shift_of(model, day)),
      if recorded {
        span(class="day-hint", "已记录")
      } else {
        span(class="day-hint", "未记录")
      },
    ],
    div(class="day-fields") <| [
      time_field(
        emit,
        "上班时间",
        d.clock_in,
        s => SetDayIn(day, s),
        OpenPicker(day, false),
      ),
      time_field(
        emit,
        "下班时间",
        d.clock_out,
        s => SetDayOut(day, s),
        OpenPicker(day, true),
      ),
    ],
    div(class="day-stats") <| [
      span("工时：\{masked_fmt(model.show_salary, hours)} 小时"),
      span("价格：\{masked_fmt(model.show_salary, price)} 元"),
    ],
    button(
      class="btn day-clear",
      on_click=emit(ClearDay(day)),
      "🗑 清除当天",
    ),
  ]
}

///|
fn time_field(
  emit : Emit[Msg],
  label_text : String,
  value : String,
  mk : (String) -> Msg,
  open : Msg,
) -> Html {
  div(class="day-field") <| [
    span(class="day-field-label", "\{label_text}"),
    div(class="time-control") <| [
      input(class="time", value~, placeholder="HH:MM", on_input=emit.map(mk)),
      button(class="time-pick", on_click=emit(open), "🕒"),
    ],
  ]
}

///|
fn day_data(model : Model, day : Int) -> @lib.DayData {
  for d in model.days {
    if d.day == day {
      return d
    }
  }
  { day, clock_in: "", clock_out: "" }
}

///|
fn day_stats(model : Model, day : Int) -> (Double, Double) {
  let d = day_data(model, day)
  match (@lib.parse_hhmm(d.clock_in), @lib.parse_hhmm(d.clock_out)) {
    (Some(cin), Some(cout)) => {
      let hours = @lib.work_hours(cin, cout, model.rest)
      (hours, @lib.day_price(cin, cout, model.rate, model.rest))
    }
    _ => (0.0, 0.0)
  }
}
