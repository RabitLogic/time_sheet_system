///|
/// view：MoUI 声明式 UI（对应 Rabbita 版的 info/calendar/daydetail/summary）。
/// 布局：标题栏 → 信息栏 → 日历 → 当日详情 → 汇总。

///|
using @views {
  button,
  column,
  container,
  divider,
  empty,
  form_field,
  grid,
  presence_dot,
  row,
  scroll_view,
  text,
  text_field,
}

///|
pub fn view(model : Model) -> @moui.View[Msg] {
  container(
    scroll_view(
      column(
        [
          topbar(),
          info_section(model),
          calendar_section(model),
          day_detail_card(model),
          legend_section(),
          summary_card(model),
        ],
        spacing=14,
      ),
    ),
    padding=24,
    background=c_bg(),
  )
}

///|
/// 顶部栏：应用标题（对齐 Electron 顶部细条）。
fn topbar() -> @moui.View[Msg] {
  row(
    [text("外包人员工时记录").title().foreground(c_text())],
    align=@style.CrossAlign::Center,
  )
}

///|
/// 月份导航箭头（ghost 风格：白底 + 描边，on_tap 确保语义命中与日历一致）。
fn arrow_btn(label : String, msg : Msg) -> @moui.View[Msg] {
  container(
    text(label).foreground(c_muted()),
    padding=8,
    corner_radius=8.0,
    background=c_card(),
    border=Some(border_style()),
  ).on_tap(msg)
}

///|
/// 信息栏：姓名/项目/主体/工价/休息/扣款/年份/月份。
fn info_section(model : Model) -> @moui.View[Msg] {
  grid(
    [
      field("姓名", model.name, s => SetName(s), 150.0),
      field("项目", model.project, s => SetProject(s), 150.0),
      field("主体", model.subject, s => SetSubject(s), 220.0),
      field("工价(元/H)", "\{model.rate}", s => SetRate(s), 120.0),
      field("休息(时)", fmt_rest(model.rest), s => SetRest(s), 100.0),
      field("年份", "\{model.year}", s => SetYear(s), 100.0),
      field("月份", "\{model.month}", s => SetMonth(s), 100.0),
    ],
    columns=4,
    row_spacing=10,
    column_spacing=14,
  )
}

///|
/// 带标签的单输入字段。
fn field(
  label_text : String,
  value : String,
  mk : (String) -> Msg,
  width : Double,
) -> @moui.View[Msg] {
  form_field(
    label=label_text,
    child=text_field(value, on_input=mk, width~),
    width=width + 30.0,
  )
}

///|
/// 日历：月份导航 + 7 列网格（周一开头），今天/选中/有数据高亮。
fn calendar_section(model : Model) -> @moui.View[Msg] {
  column(
    [
      row(
        [
          arrow_btn("◀", PrevMonth),
          text("\{model.year}年\{model.month}月").title().foreground(c_text()),
          arrow_btn("▶", NextMonth),
        ],
        spacing=10,
        align=@style.CrossAlign::Center,
      ),
      calendar_grid(model),
    ],
    spacing=10,
  )
}

///|
fn calendar_grid(model : Model) -> @moui.View[Msg] {
  let cells : Array[@moui.View[Msg]] = []
  let weekday_heads = ["一", "二", "三", "四", "五", "六", "日"]
  for i in 0..<7 {
    let is_weekend = i == 5 || i == 6
    let label = text(weekday_heads[i], align=@core.TextAlign::TextCenter)
      .caption()
      .foreground(if is_weekend { c_weekend() } else { c_muted() })
    cells.push(container(label, width=64.0, height=28.0))
  }
  let offset = (@lib.weekday(model.year, model.month, 1) + 6) % 7
  for _ in 0..<offset {
    cells.push(container(empty(), width=64.0, height=48.0))
  }
  for d in 1..<=@lib.days_in_month(model.year, model.month) {
    cells.push(day_cell(model, d))
  }
  grid(cells, columns=7, row_spacing=6, column_spacing=6)
}

///|
fn day_cell(model : Model, d : Int) -> @moui.View[Msg] {
  let data = day_data(model, d)
  let has_data = data.clock_in != "" || data.clock_out != ""
  let is_sel = d == model.selected_day
  let is_today = model.today.0 == model.year &&
    model.today.1 == model.month &&
    model.today.2 == d
  let wd = @lib.weekday(model.year, model.month, d)
  let is_weekend = wd == 0 || wd == 6
  // 底色：选中 > 今天 > 周末 > 普通白（对齐 Electron 的 .cal-cell / .selected / .today）
  let bg = if is_sel {
    c_primary_light()
  } else if is_today {
    c_today_light()
  } else if is_weekend {
    @core.Color::rgba(r=0.99, g=0.98, b=0.97)
  } else {
    c_card()
  }
  // 描边：选中用主色，其余用统一浅灰
  let bd = if is_sel { border_color(c_primary()) } else { border_style() }
  // 数字：今天 > 有数据 > 周末 > 普通
  let day_label = if is_today {
    text("\{d}").foreground(c_primary())
  } else if has_data {
    text("\{d}").foreground(c_primary_dark())
  } else if is_weekend {
    text("\{d}").foreground(c_weekend())
  } else {
    text("\{d}").foreground(c_text())
  }
  container(
    column(
      [
        day_label,
        if has_data {
          presence_dot(@presence_dot.PresenceStatus::Available, size=6.0)
        } else {
          container(empty(), width=6.0, height=6.0)
        },
      ],
      align=@style.CrossAlign::Center,
      spacing=2,
    ),
    width=64.0,
    height=48.0,
    background=bg,
    corner_radius=8.0,
    border=Some(bd),
  ).on_tap(SelectDay(d))
}

///|
/// 白/夜班徽章（无完整上下班时为空）。
fn shift_badge(model : Model, day : Int) -> @moui.View[Msg] {
  match shift_of(model, day) {
    Some(Day) =>
      pill_badge(
        "白班",
        fg=c_day(),
        bg=@core.Color::rgba(r=0.925, g=0.992, b=0.961),
        bd=@core.Color::rgba(r=0.655, g=0.953, b=0.816),
      )
    Some(Night) =>
      pill_badge(
        "夜班",
        fg=c_night(),
        bg=@core.Color::rgba(r=0.961, g=0.953, b=1.0),
        bd=@core.Color::rgba(r=0.867, g=0.839, b=0.996),
      )
    None => empty()
  }
}

///|
/// 选中日期详情：日期+状态、上下班输入、工时/价格、操作按钮（对齐 Electron）。
fn day_detail_card(model : Model) -> @moui.View[Msg] {
  let day = model.selected_day
  let d = day_data(model, day)
  let (hours, price) = day_stats(model, day)
  let has_data = d.clock_in != "" || d.clock_out != ""
  let status = if has_data {
    shift_badge(model, day)
  } else {
    text("未记录").caption().foreground(c_muted())
  }
  card(
    column(
      [
        row(
          [
            text("\{model.year}-\{pad2(model.month)}-\{pad2(day)}").title(),
            status,
          ],
          spacing=10,
          align=@style.CrossAlign::Center,
        ),
        row(
          [
            field("上班时间", d.clock_in, s => SetDayIn(day, s), 120.0),
            field("下班时间", d.clock_out, s => SetDayOut(day, s), 120.0),
          ],
          spacing=20,
        ),
        row(
          [
            text("工时：\{fmt_num(hours)} 小时").foreground(c_text()),
            text("价格：\{fmt_num(price)} 元").foreground(c_text()),
          ],
          spacing=24,
        ),
        row(
          [
            button("复制上一天", on_click=CopyPrevDay(day)),
            button("🗑 清除当天", on_click=ClearDay(day)),
          ],
          spacing=12,
        ),
      ],
      spacing=10,
    ),
    background=c_card_slate(),
  )
}

///|
/// 白班/夜班图例（对齐 Electron 的 legend）。
fn legend_section() -> @moui.View[Msg] {
  card(
    row(
      [
        column(
          [
            pill_badge(
              "白班",
              fg=c_day(),
              bg=@core.Color::rgba(r=0.925, g=0.992, b=0.961),
              bd=@core.Color::rgba(r=0.655, g=0.953, b=0.816),
            ),
            text("8:00-18:00 等不跨天").caption().foreground(c_muted()),
          ],
          align=@style.CrossAlign::Start,
          spacing=4,
        ),
        column(
          [
            pill_badge(
              "夜班",
              fg=c_night(),
              bg=@core.Color::rgba(r=0.961, g=0.953, b=1.0),
              bd=@core.Color::rgba(r=0.867, g=0.839, b=0.996),
            ),
            text("如 20:00-04:00，跨天自动加 24 小时")
            .caption()
            .foreground(c_muted()),
          ],
          align=@style.CrossAlign::Start,
          spacing=4,
        ),
      ],
      spacing=32,
    ),
    background=c_card_slate(),
  )
}

///|
/// 月度汇总卡片：出勤/工时/白夜班 + 应发/扣款/实发 + 日均。
fn summary_card(model : Model) -> @moui.View[Msg] {
  let s = month_stats(model)
  let net = s.total_price - model.deduction.to_double()
  let avg = if s.worked_days > 0 {
    fmt_num(s.total_hours / s.worked_days.to_double())
  } else {
    "0"
  }
  card(
    column(
      [
        text("月度汇总").title(),
        row(
          [
            stat_item("出勤天数", "\{s.worked_days}"),
            stat_item("总工时", "\{fmt_num(s.total_hours)} h"),
            stat_item("白班/夜班", "\{s.day_shift} / \{s.night_shift}"),
          ],
          justify=@style.MainAlign::Between,
        ),
        divider(),
        row(
          [
            stat_item("总价格", "\{fmt_num(s.total_price)} 元"),
            deduction_field(model),
            stat_item("实发", "\{fmt_num(net)} 元", highlight=true),
          ],
          justify=@style.MainAlign::Between,
        ),
        row(
          [
            text("日均工时：\{avg} h").caption().foreground(c_muted()),
            text(model.subject).caption().foreground(c_muted()),
          ],
          justify=@style.MainAlign::Between,
        ),
      ],
      spacing=10,
    ),
  )
}

///|
/// 汇总项：标签 + 数值（highlight 时数值标绿）。
fn stat_item(
  label_text : String,
  value : String,
  highlight? : Bool,
) -> @moui.View[Msg] {
  let value_view = if highlight.unwrap_or(false) {
    text(value).title().foreground(c_day())
  } else {
    text(value).title().foreground(c_text())
  }
  column(
    [text(label_text).caption().foreground(c_muted()), value_view],
    align=@style.CrossAlign::Center,
    spacing=2,
  )
}

///|
/// 汇总区的扣款编辑项（对齐 Electron 只在汇总区出现扣款）。
fn deduction_field(model : Model) -> @moui.View[Msg] {
  column(
    [
      text("扣款").caption().foreground(c_muted()),
      text_field(
        "\{model.deduction}",
        on_input=s => SetDeduction(s),
        width=64.0,
      ),
    ],
    align=@style.CrossAlign::Center,
    spacing=2,
  )
}
