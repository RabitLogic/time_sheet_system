///|
/// 视图根：顶部细条、主编辑区、状态 toast。

///|
fn view(model : Model, emit : Emit[Msg]) -> Html {
  div(class="app") <| [
    topbar(emit, model),
    if model.loaded {
      editor_section(emit, model)
    } else {
      hint_section()
    },
    status_toast(model),
    time_picker_popup(emit, model),
    checkin_modal(emit, model),
  ]
}

///|
/// 顶部细条：应用名 + 主题切换 + 水印打卡 + 导出当前月数据。
fn topbar(emit : Emit[Msg], model : Model) -> Html {
  div(class="topbar") <| [
    span(class="app-title", "外包人员工时记录"),
    div(class="topbar-actions") <| [
      button(class="ghost-btn", on_click=emit(OpenCheckin), "📷 打卡"),
      button(class="ghost-btn", on_click=emit(Export), "📤 导出"),
      button(
        class="ghost-btn",
        on_click=emit(ToggleTheme),
        if model.dark {
          "☀️ 浅色"
        } else {
          "🌙 深色"
        },
      ),
    ],
  ]
}

///|
/// 底部居中状态提示（toast），3 秒后自动消失。
fn status_toast(model : Model) -> Html {
  if model.status != "" {
    div(class="toast", model.status)
  } else {
    nothing
  }
}

///|
fn hint_section() -> Html {
  div(class="hint") <| [
    p("默认模板载入失败，请刷新页面重试。"),
    p(
      "工时 =（下班 − 上班）− 休息时间（默认 2 小时）；白/夜班自动识别（下班早于上班视为夜班跨天）；价格 = 工时 × 工价；实发 = 总价格 − 扣款。",
    ),
  ]
}

///|
fn editor_section(emit : Emit[Msg], model : Model) -> Html {
  let today = parse_today(get_today())
  div(class="editor") <| [
    info_bar(emit, model),
    calendar_section(emit, model, today),
    day_detail(emit, model),
    shift_legend(),
    summary_line(emit, model),
  ]
}
