///|
/// 自定义时间选择弹窗：点击遮罩关闭，点时间选中并关闭，可一键清除。

///|
fn time_picker_popup(emit : Emit[Msg], model : Model) -> Html {
  match model.open_picker {
    Some(p) =>
      div(class="picker-root") <| [
        div(class="picker-overlay", on_click=emit(ClosePicker), nothing),
        div(class="picker-panel") <| [
          div(class="picker-head") <| [
            strong(
              if p.is_out {
                "选择下班时间"
              } else {
                "选择上班时间"
              },
            ),
            button(class="picker-close", on_click=emit(ClosePicker), "✕"),
          ],
          div(class="picker-grid") <| time_options().map(t => {
            button(
              class="picker-time",
              on_click=emit(PickTime(p.day, p.is_out, t)),
              t,
            )
          }),
          button(
            class="picker-clear",
            on_click=emit(PickTime(p.day, p.is_out, "")),
            "🗑 清除时间",
          ),
        ],
      ]
    None => nothing
  }
}

///|
/// 常用上下班时间（白班/夜班常见时间点）。
fn time_options() -> Array[String] {
  [
    "00:00", "01:00", "02:00", "03:00", "04:00", "05:00", "06:00", "07:00", "07:30",
    "08:00", "08:30", "09:00", "10:00", "11:00", "12:00", "13:00", "14:00", "15:00",
    "16:00", "17:00", "17:30", "18:00", "19:00", "20:00", "20:30", "21:00", "22:00",
    "23:00",
  ]
}
