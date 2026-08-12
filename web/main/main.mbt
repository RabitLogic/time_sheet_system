///|
/// 外包人员工时记录 Web 应用入口（Rabbita + SheetJS）。
/// UI 与数据分布在同包内多个文件中：
///   types / init / update / actions / persist / view / info /
///   calendar / daydetail / picker / summary / format / ffi

///|
#cfg(target="js")
fn main {
  @rabbita.elmish(model=initial_model(), view~, update~).mount("app")
}
