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
test "copy prev day fills times from nearest earlier day with data" {
  let m1 = update(
    update(Model::new(), SetDayIn(3, "08:00")),
    SetDayOut(3, "17:00"),
  )
  let m2 = update(m1, CopyPrevDay(10))
  let d10 = day_data(m2, 10)
  assert_eq(d10.clock_in, "08:00")
  assert_eq(d10.clock_out, "17:00")
  // 无前置数据时保持不变
  let m3 = update(Model::new(), CopyPrevDay(5))
  assert_eq(day_data(m3, 5).clock_in, "")
  // 复制后可直接计算工时/价格
  let (h, p) = day_stats(m2, 10)
  assert_eq(h, 7.0)
  assert_eq(p, 700.0)
}

///|
test "privacy masking toggles rate and salary" {
  let m = update(Model::new(), ToggleSalary)
  assert_eq(m.show_salary, true)
  assert_eq(masked_fmt(true, 800.0), "800")
  assert_eq(masked_fmt(false, 800.0), "••••")
  assert_eq(masked_int(true, 100), "100")
  assert_eq(masked_int(false, 100), "••••")
  let m2 = update(update(m, ToggleRate), ToggleSalary)
  assert_eq(m2.show_rate, true)
  assert_eq(m2.show_salary, false)
}

///|
test "time options cover whole and half hours" {
  let opts = time_options()
  assert_eq(opts.length(), 48)
  assert_true(opts.contains("00:00"))
  assert_true(opts.contains("08:30"))
  assert_true(opts.contains("12:30"))
  assert_true(opts.contains("18:30"))
  assert_true(opts.contains("23:30"))
  assert_true(opts.contains("23:00"))
}

///|
test "picker target locates field value or defaults" {
  let m = update(
    update(Model::new(), OpenPicker(5, false)),
    PickTime(5, false, "08:30"),
  )
  assert_eq(picker_target_minutes(m, { day: 5, is_out: false }), 510)
  // 空字段且无当前时间（native get_now 为空）→ 默认：上班 08:00、下班 18:00
  assert_eq(picker_target_minutes(Model::new(), { day: 5, is_out: false }), 480)
  assert_eq(picker_target_minutes(Model::new(), { day: 5, is_out: true }), 1080)
}

///|
test "time picker opens, picks and clears" {
  let m1 = update(Model::new(), OpenPicker(5, true))
  assert_eq(m1.open_picker, Some({ day: 5, is_out: true }))
  let m2 = update(m1, PickTime(5, true, "18:00"))
  assert_eq(m2.open_picker, None)
  assert_eq(day_data(m2, 5).clock_out, "18:00")
  let m3 = update(m2, OpenPicker(5, false))
  let m4 = update(m3, PickTime(5, false, ""))
  assert_eq(m4.open_picker, None)
  assert_eq(day_data(m4, 5).clock_in, "")
  assert_eq(update(m4, ClosePicker).open_picker, None)
}

///|
test "month stats aggregate worked days, hours, price and shifts" {
  let m1 = update(
    update(Model::new(), SetDayIn(5, "08:00")),
    SetDayOut(5, "18:00"),
  )
  let m2 = update(update(m1, SetDayIn(6, "20:00")), SetDayOut(6, "04:00"))
  let s = month_stats(m2)
  assert_eq(s.worked_days, 2)
  assert_eq(s.day_shift, 1)
  assert_eq(s.night_shift, 1)
  // 08:00-18:00（休 2h）= 8h；20:00-04:00（跨天，休 2h）= 6h；100 元/h
  assert_eq(s.total_hours, 14.0)
  assert_eq(s.total_price, 1400.0)
  // 无出勤时全为 0
  let empty = month_stats(Model::new())
  assert_eq(empty.worked_days, 0)
  assert_eq(empty.total_hours, 0.0)
  assert_eq(empty.total_price, 0.0)
}

///|
test "check-in syncs time to calendar day" {
  let m = Model::new()
  let cin : Checkin = {
    kind: CheckinKind::ClockIn,
    date: "2026-08-05",
    time: "08:30",
    note: "",
    photo: "",
  }
  let (days, sel) = sync_checkin_day(m, cin)
  assert_eq(sel, 5)
  assert_eq(days[4].clock_in, "08:30")
  let cout : Checkin = {
    kind: CheckinKind::ClockOut,
    date: "2026-08-05",
    time: "18:30",
    note: "3 号车间",
    photo: "",
  }
  let (days2, _) = sync_checkin_day(m, cout)
  assert_eq(days2[4].clock_out, "18:30")
  // 非当前月份不写入
  let other : Checkin = {
    kind: CheckinKind::ClockIn,
    date: "2026-09-05",
    time: "08:30",
    note: "",
    photo: "",
  }
  let (days3, _) = sync_checkin_day(m, other)
  assert_eq(days3[4].clock_in, "")
}

///|
test "check-in open, kind, take and delete" {
  assert_eq(checkin_kind_label(CheckinKind::ClockIn), "上班")
  assert_eq(checkin_kind_label(CheckinKind::ClockOut), "下班")
  let m = update(
    update(Model::new(), OpenCheckin),
    SetCheckinKind(CheckinKind::ClockOut),
  )
  assert_eq(m.show_checkin, true)
  assert_true(m.checkin_kind == CheckinKind::ClockOut)
  let m2 = update(m, TakeCheckin)
  assert_eq(m2.checkins.length(), 1)
  assert_true(m2.checkins[0].kind == CheckinKind::ClockOut)
  assert_true(m2.toast is Some(_))
  assert_eq(update(m2, DeleteCheckin(0)).checkins.length(), 0)
  assert_eq(update(m2, CloseCheckin).show_checkin, false)
}

///|
test "camera state parsing covers all states" {
  assert_true(parse_camera_state("idle") == Idle)
  assert_true(parse_camera_state("requesting") == Requesting)
  assert_true(parse_camera_state("active") == Active)
  assert_true(parse_camera_state("denied") == Denied)
  assert_true(parse_camera_state("unsupported") == Unsupported)
  assert_true(parse_camera_state("error") == Error)
  assert_true(parse_camera_state("") == Idle)
}

///|
test "camera status labels are descriptive" {
  assert_eq(camera_status_label(Idle), "未启动")
  assert_eq(camera_status_label(Active), "摄像头已开启")
  assert_eq(
    camera_status_label(Denied),
    "权限被拒绝，请在浏览器设置中允许摄像头",
  )
}

///|
test "check-in dialog renders when open" {
  let runtime = @runtime.new_program_with_dimensions(
    program=@moui.Program::new_with_environment(
      init=() => {
        let m = update(Model::new(), OpenCheckin)
        (m, @moui.Effect::none())
      },
      update=update_with_effect,
      view=view_with_env,
    ),
    width=960.0,
    height=720.0,
  )
  let cmds = runtime.draw_commands()
  assert_true(has_text(cmds, "水印打卡"))
  assert_true(has_text(cmds, "位置备注"))
  assert_true(has_text(cmds, "上班"))
  assert_true(has_text(cmds, "下班"))
}

///|
test "time picker dialog renders when open" {
  let runtime = @runtime.new_program_with_dimensions(
    program=@moui.Program::new_with_environment(
      init=() => {
        let m = update(Model::new(), OpenPicker(1, true))
        (m, @moui.Effect::none())
      },
      update=update_with_effect,
      view=view_with_env,
    ),
    width=960.0,
    height=720.0,
  )
  let cmds = runtime.draw_commands()
  assert_true(has_text(cmds, "选择下班时间"))
  assert_true(has_text(cmds, "18:00"))
  assert_true(has_text(cmds, "23:30"))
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
  assert_true(has_text(cmds, "未记录"))
  assert_true(has_text(cmds, "月度汇总"))
  assert_true(has_text(cmds, "总价格"))
  assert_true(has_text(cmds, "实发"))
  assert_true(has_text(cmds, "夜班"))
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
