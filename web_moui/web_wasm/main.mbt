///|
/// Web（wasm-gc + WebGPU）入口：加载共享 app 包，构建 AppRuntime 并挂到浏览器画布。
/// 需要支持 WebGPU 与 wasm-gc 的浏览器；无 JS-target 回退（MoUI 官方约束）。

///|
fn main {
  let runtime = @runtime.new_program_with_dimensions(
    program=@app.program(),
    width=960.0,
    height=720.0,
  )
  @runtime.run_app("外包人员工时记录（MoUI 原型）", runtime)
  .render_all(@webgpu_adapter.from_env())
  .backend(@web.entry())
  .run()
}

///|
/// 以下是给浏览器运行时（browser_runtime.js）的导出包装函数。
/// 导出声明只对本产物生效，依赖包的 exports 不会向下游传递，
/// 因此这里必须逐个转发 backend/web 的同名函数。

///|
pub fn web_dispatch_event(
  kind : Int,
  raw_id : Int,
  arg0 : Int,
  arg1 : Int,
  argd : Double,
  text_id : Int,
) -> Unit {
  @web.web_dispatch_event(kind, raw_id, arg0, arg1, argd, text_id)
}

///|
pub fn web_dispatch_pointer_input(
  kind : Int,
  raw_id : Int,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  button : Int,
  clicks : Int,
) -> Int {
  @web.web_dispatch_pointer_input(kind, raw_id, x, y, w, h, button, clicks)
}

///|
pub fn web_dispatch_semantics_action(
  a : Int,
  b : Int,
  c : Int,
  d : Int,
  e : Int,
  f : Int,
) -> Unit {
  @web.web_dispatch_semantics_action(a, b, c, d, e, f)
}

///|
pub fn web_dispatch_route(source_code : Int, text_id : Int) -> Unit {
  @web.web_dispatch_route(source_code, text_id)
}

///|
pub fn web_complete_async_clipboard_read(
  id : Int,
  ok : Bool,
  text_id : Int,
) -> Unit {
  @web.web_complete_async_clipboard_read(id, ok, text_id)
}

///|
pub fn web_complete_async_file_dialog(
  id : Int,
  ok : Bool,
  text_id : Int,
) -> Unit {
  @web.web_complete_async_file_dialog(id, ok, text_id)
}
