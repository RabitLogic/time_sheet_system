///|
/// MoUI 原型测试：纯 update 逻辑 + 无头运行时渲染断言。
/// 这是 MoUI 相对 DOM 框架的一大优势：UI 可脱离浏览器做无头测试。

///|
test "empty days covers 31 days" {
  let days = empty_days()
  assert_eq(days.length(), 31)
  assert_eq(days[0].day, 1)
  assert_eq(days[30].day, 31)
}

///|
test "update sets clock-in/out and computes hours & price" {
  let m1 = update(Model::new(), SelectDay(5))
  let m2 = update(m1, SetDayIn(5, "08:00"))
  let m3 = update(m2, SetDayOut(5, "18:00"))
  assert_eq(m3.selected_day, 5)
  let (hours, price) = day_stats(m3, 5)
  assert_eq(hours, 8.0)
  assert_eq(price, 800.0)
  // 清除后归零
  let m4 = update(m3, ClearDay(5))
  let (h2, p2) = day_stats(m4, 5)
  assert_eq(h2, 0.0)
  assert_eq(p2, 0.0)
}

///|
test "update handles rate, deduction and month navigation" {
  let m = update(
    update(update(Model::new(), SetRate("120")), SetDeduction("50")),
    SetMonth("9"),
  )
  assert_eq(m.rate, 120)
  assert_eq(m.deduction, 50)
  assert_eq(m.month, 9)
  assert_eq(update(m, PrevMonth).month, 8)
  // 12 月往后翻跨年
  let end = update(update(Model::new(), SetMonth("12")), NextMonth)
  assert_eq(end.month, 1)
  assert_eq(end.year, 2027)
}

///|
test "shift badge detects day and night shifts" {
  let day = update(
    update(Model::new(), SetDayIn(5, "08:00")),
    SetDayOut(5, "18:00"),
  )
  debug_inspect(shift_of(day, 5), content="Some(Day)")
  let night = update(
    update(Model::new(), SetDayIn(5, "20:00")),
    SetDayOut(5, "04:00"),
  )
  debug_inspect(shift_of(night, 5), content="Some(Night)")
  debug_inspect(shift_of(Model::new(), 6), content="None")
}

///|
test "runtime renders app chrome" {
  let runtime = @runtime.new_program_with_dimensions(
    program=program(),
    width=900.0,
    height=720.0,
  )
  let cmds = runtime.draw_commands()
  assert_true(has_text(cmds, "外包人员工时记录"))
  assert_true(has_text(cmds, "2026年8月"))
  assert_true(has_text(cmds, "日历"))
  assert_true(has_text(cmds, "总价格"))
}

///|
/// 从绘制命令中抽取文本（用于无头渲染断言）。
fn has_text(commands : Array[@core.DrawCommand], s : String) -> Bool {
  let mut found = false
  for cmd in commands {
    match cmd {
      @core.DrawText(run) => if run.text.contains(s) { found = true }
      _ => ()
    }
  }
  found
}
