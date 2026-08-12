///|
/// 导出动作：将当前月份数据交给 bridge.js 生成 xlsx 并本地保存。

///|
fn export_action(model : Model) -> (Model, Cmd) {
  let sheet : @lib.SheetData = {
    name: model.name,
    project: model.project,
    subject: model.subject,
    rate: model.rate,
    deduction: model.deduction,
    days: model.days,
  }
  let wb : @lib.ExportWorkbook = {
    title: "外包人员考勤表",
    year: model.year,
    month: model.month,
    rest_hours: model.rest,
    sheets: [sheet],
  }
  let payload = @lib.build_export_json(wb)
  let filename = "\{model.year}年\{model.month}月外包人员工时.xlsx"
  let cmd = @cmd.custom_cmd(_ => export_xlsx(payload, filename))
  ({ ..model, status: "已导出：\{filename}" }, cmd)
}
