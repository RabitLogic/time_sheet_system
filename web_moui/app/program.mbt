///|
/// Program 工厂：连接纯 Model/update/view 到 MoUI 运行时。
/// 平台入口（web_wasm / native_skia）在此之上构造 AppRuntime。

///|
pub fn program() -> @moui.Program[Model, Msg] {
  @moui.Program::new_with_environment(
    init=Model::load_initial,
    update=update_with_effect,
    view=view_with_env,
  )
}

///|
/// 初始模型：读取今日日期（wasm 下经 host import），并载入当前月已保存数据。
pub fn Model::load_initial() -> (Model, @moui.Effect[Msg]) {
  let today = parse_today(get_today_host())
  let base = Model::new()
  let base = if today.0 > 0 {
    { ..base, today, year: today.0, month: today.1 }
  } else {
    { ..base, today, }
  }
  (load_month_data(base), @moui.Effect::none())
}
