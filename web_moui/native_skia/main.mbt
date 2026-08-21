///|
/// Linux 原生（Skia 光栅化）入口：共享 app 包 + Skia 渲染器 + Linux 后端窗口。
/// 需要 Skia 原生预编译（moui_skia_renderer 的 build.js 会下载/构建）。
/// 构建：moon build web_moui/native_skia --target native

///|
fn main {
  let runtime = @runtime.new_program_with_dimensions(
    program=@app.program(),
    width=960.0,
    height=720.0,
  )
  @runtime.run_app("外包人员工时记录（MoUI 原型）", runtime)
  .render_all(
    @render_skia.from_env(platform=@render_skia.NativeGpuPlatform::Linux),
  )
  .backend(@linux_backend.entry())
  .run()
}
