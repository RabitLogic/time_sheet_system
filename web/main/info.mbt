///|
/// 信息栏：姓名/项目/主体/工价/休息/年份/月份 输入字段。

///|
fn info_bar(emit : Emit[Msg], model : Model) -> Html {
  div(class="info") <| [
    field(emit, "姓名", model.name, s => SetName(s), false, true, None),
    field(emit, "项目", model.project, s => SetProject(s), false, true, None),
    field(emit, "主体", model.subject, s => SetSubject(s), false, true, None),
    field(
      emit,
      "工价(元/H)",
      "\{model.rate}",
      s => SetRate(s),
      true,
      model.show_rate || model.show_salary,
      Some(ToggleRate),
    ),
    field(
      emit,
      "休息(时)",
      fmt_rest(model.rest),
      s => SetRest(s),
      false,
      true,
      None,
    ),
    field(emit, "年份", "\{model.year}", s => SetYear(s), false, true, None),
    field(emit, "月份", "\{model.month}", s => SetMonth(s), false, true, None),
  ]
}

///|
fn field(
  emit : Emit[Msg],
  label_text : String,
  value : String,
  mk : (String) -> Msg,
  privacy : Bool,
  shown : Bool,
  eye : Msg?,
) -> Html {
  let input_cls = if privacy && !shown {
    "field-input masked"
  } else {
    "field-input"
  }
  label(class="field") <| [
    span(class="field-label", "\{label_text}"),
    input(class=input_cls, value~, on_input=emit.map(mk)),
    match eye {
      Some(msg) =>
        button(
          class="field-eye",
          on_click=emit(msg),
          if shown {
            "🙈"
          } else {
            "👁"
          },
        )
      None => nothing
    },
  ]
}
