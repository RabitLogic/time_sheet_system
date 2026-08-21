///|
/// view：MoUI 声明式 UI（对应 Rabbita 版的 info/calendar/daydetail/summary）。
/// 布局：标题栏 → 信息栏 → 日历 → 当日详情 → 汇总。

///|
using @views {
  badge,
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
  scroll_view(
    column(
      [
        header(model),
        divider(),
        info_section(model),
        divider(),
        calendar_section(model),
        day_detail_card(model),
        summary_card(model),
      ],
      spacing=14,
    ),
  )
}

///|
/// 标题 + 月份导航。
fn header(model : Model) -> @moui.View[Msg] {
  row(
    [
      text("外包人员工时记录").title(),
      row(
        [
          arrow_btn("◀", PrevMonth),
          text("\{model.year}年\{model.month}月").title(),
          arrow_btn("▶", NextMonth),
        ],
        spacing=10,
        align=@style.CrossAlign::Center,
      ),
    ],
    justify=@style.MainAlign::Between,
    align=@style.CrossAlign::Center,
  )
}

///|
/// 月份导航箭头（用 on_tap 而非 button on_click，确保语义命中与日历一致）。
fn arrow_btn(label : String, msg : Msg) -> @moui.View[Msg] {
  container(
    text(label),
    padding=8,
    corner_radius=6,
    background=@core.Color::rgba(r=0.92, g=0.94, b=0.97),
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
      field("扣款(元)", "\{model.deduction}", s => SetDeduction(s), 110.0),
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
/// 日历：7 列网格（周一开头），今天/选中/有数据高亮。
fn calendar_section(model : Model) -> @moui.View[Msg] {
  column([text("日历").title(), calendar_grid(model)], spacing=10)
}

///|
fn calendar_grid(model : Model) -> @moui.View[Msg] {
  let cells : Array[@moui.View[Msg]] = []
  let weekday_heads = ["一", "二", "三", "四", "五", "六", "日"]
  for i in 0..<7 {
    let is_weekend = i == 5 || i == 6
    let head_bg = if is_weekend {
      @core.Color::rgba(r=0.97, g=0.93, b=0.90)
    } else {
      @core.Color::rgba(r=0.92, g=0.94, b=0.97)
    }
    let label = if is_weekend {
      text(weekday_heads[i], align=@core.TextAlign::TextCenter).foreground(
        @core.Color::rgba(r=0.85, g=0.25, b=0.25),
      )
    } else {
      text(weekday_heads[i], align=@core.TextAlign::TextCenter)
    }
    cells.push(
      container(
        label,
        width=64.0,
        height=32.0,
        background=head_bg,
        corner_radius=6.0,
      ),
    )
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
  let bg = if is_sel {
    @core.Color::rgba(r=0.80, g=0.88, b=1.0)
  } else if is_today {
    @core.Color::rgba(r=1.0, g=0.92, b=0.75)
  } else if is_weekend {
    @core.Color::rgba(r=0.99, g=0.96, b=0.94)
  } else {
    @core.Color::rgba(r=1.0, g=1.0, b=1.0)
  }
  let day_label = if is_weekend && !is_sel && !is_today {
    text("\{d}").foreground(@core.Color::rgba(r=0.85, g=0.25, b=0.25))
  } else {
    text("\{d}")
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
  ).on_tap(SelectDay(d))
}

///|
/// 白/夜班徽章（无完整上下班时为空）。
fn shift_badge(model : Model, day : Int) -> @moui.View[Msg] {
  match shift_of(model, day) {
    Some(Day) => badge("白班", tone=@style.BadgeTone::Success)
    Some(Night) => badge("夜班", tone=@style.BadgeTone::Accent)
    None => empty()
  }
}

///|
/// 选中日期详情：上下班输入、工时/价格、清除。
fn day_detail_card(model : Model) -> @moui.View[Msg] {
  let day = model.selected_day
  let d = day_data(model, day)
  let (hours, price) = day_stats(model, day)
  container(
    column(
      [
        row(
          [
            text("\{model.year}-\{pad2(model.month)}-\{pad2(day)}").title(),
            shift_badge(model, day),
          ],
          spacing=10,
          align=@style.CrossAlign::Center,
        ),
        row(
          [
            field("上班时间", d.clock_in, s => SetDayIn(day, s), 120.0),
            field("下班时间", d.clock_out, s => SetDayOut(day, s), 120.0),
            button("复制上一天", on_click=CopyPrevDay(day)),
            button("🗑 清除当天", on_click=ClearDay(day)),
          ],
          spacing=12,
          align=@style.CrossAlign::End,
        ),
        row(
          [
            text("工时：\{fmt_num(hours)} 小时"),
            text("价格：\{fmt_num(price)} 元"),
          ],
          spacing=24,
        ),
      ],
      spacing=10,
    ),
    padding=16,
    corner_radius=12,
    background=@core.Color::rgba(r=0.98, g=0.99, b=1.0),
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
  container(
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
            stat_item("应发", "\{fmt_num(s.total_price)} 元"),
            stat_item("扣款", "\{fmt_num(model.deduction.to_double())} 元"),
            stat_item("实发", "\{fmt_num(net)} 元", highlight=true),
          ],
          justify=@style.MainAlign::Between,
        ),
        row(
          [
            text("日均工时：\{avg} h").caption(),
            text(model.subject).caption(),
          ],
          justify=@style.MainAlign::Between,
        ),
      ],
      spacing=10,
    ),
    padding=16,
    corner_radius=12,
    background=@core.Color::rgba(r=0.98, g=0.99, b=1.0),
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
    text(value).title().foreground(@core.Color::rgba(r=0.0, g=0.55, b=0.25))
  } else {
    text(value).title()
  }
  column(
    [text(label_text).caption(), value_view],
    align=@style.CrossAlign::Center,
    spacing=2,
  )
}
