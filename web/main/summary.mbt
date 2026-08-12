///|
/// 汇总行（总价格/扣款/实发 + 隐私眼睛）、白夜班徽章与图例。

///|
fn summary_line(emit : Emit[Msg], model : Model) -> Html {
  let mut total_price = 0.0
  for day in 1..<=@lib.days_in_month(model.year, model.month) {
    let (_, p) = day_stats(model, day)
    total_price = total_price + p
  }
  let net = total_price - model.deduction.to_double()
  div(class="summary") <| [
    strong("总价格：\{masked_fmt(model.show_salary, total_price)} 元"),
    strong(
      "扣款：\{masked_fmt(model.show_salary, model.deduction.to_double())} 元",
    ),
    strong("实发：\{masked_fmt(model.show_salary, net)} 元"),
    button(
      class="eye-btn",
      on_click=emit(ToggleSalary),
      if model.show_salary {
        "🙈 隐藏"
      } else {
        "👁 显示"
      },
    ),
  ]
}

///|
/// 判断某天是白班还是夜班：下班早于上班视为夜班（跨天）。
fn shift_of(model : Model, day : Int) -> ShiftType? {
  let d = day_data(model, day)
  match (@lib.parse_hhmm(d.clock_in), @lib.parse_hhmm(d.clock_out)) {
    (Some(cin), Some(cout)) => if cout < cin { Some(Night) } else { Some(Day) }
    _ => None
  }
}

///|
fn shift_badge(shift : ShiftType?) -> Html {
  match shift {
    Some(Day) => span(class="badge day", "白班")
    Some(Night) => span(class="badge night", "夜班")
    None => nothing
  }
}

///|
fn shift_legend() -> Html {
  div(class="legend") <| [
    span(class="badge day", "白班"),
    span(class="muted", "8:00-18:00 等不跨天"),
    span(class="badge night", "夜班"),
    span(class="muted", "如 20:00-04:00，跨天自动加 24 小时"),
  ]
}
