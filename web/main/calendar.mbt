///|
/// 日历视图：月份导航 + 7 列日期网格（含今天/选中/有数据高亮）。

///|
fn calendar_section(
  emit : Emit[Msg],
  model : Model,
  today : (Int, Int, Int),
) -> Html {
  div(class="calendar") <| [
    month_nav(emit, model),
    div(class="cal-grid") <| day_cells(emit, model, today),
  ]
}

///|
fn month_nav(emit : Emit[Msg], model : Model) -> Html {
  div(class="cal-nav") <| [
    button(class="cal-nav-btn", on_click=emit(PrevMonth), "◀"),
    strong(class="cal-nav-title", "\{model.year}年\{model.month}月"),
    button(class="cal-nav-btn", on_click=emit(NextMonth), "▶"),
  ]
}

///|
fn weekday_headers() -> Array[Html] {
  ["一", "二", "三", "四", "五", "六", "日"].map(w => {
    div(class="cal-wd", w)
  })
}

///|
fn day_cells(
  emit : Emit[Msg],
  model : Model,
  today : (Int, Int, Int),
) -> Array[Html] {
  let cells : Array[Html] = weekday_headers()
  let offset = (@lib.weekday(model.year, model.month, 1) + 6) % 7
  for _ in 0..<offset {
    cells.push(div(class="cal-cell empty", nothing))
  }
  for day in 1..<=@lib.days_in_month(model.year, model.month) {
    cells.push(day_cell(emit, model, day, today))
  }
  cells
}

///|
fn day_cell(
  emit : Emit[Msg],
  model : Model,
  day : Int,
  today : (Int, Int, Int),
) -> Html {
  let d = day_data(model, day)
  let has_data = d.clock_in != "" || d.clock_out != ""
  let mut cls = "cal-cell"
  if day == model.selected_day {
    cls = cls + " selected"
  }
  if has_data {
    cls = cls + " has-data"
  }
  if today.0 == model.year && today.1 == model.month && today.2 == day {
    cls = cls + " today"
  }
  div(class=cls, on_click=emit(SelectDay(day))) <| [
    span(class="cal-day", "\{day}"),
    if has_data {
      span(class="cal-dot", nothing)
    } else {
      nothing
    },
  ]
}
