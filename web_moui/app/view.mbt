///|
/// view：MoUI 声明式 UI（对应 Rabbita 版的 info/calendar/daydetail/summary）。
/// 布局：标题栏 → 信息栏 → 日历 → 当日详情 → 汇总。

///|
using @views {
  button,
  column,
  container,
  dialog_host,
  divider,
  empty,
  form_field,
  grid,
  overlay,
  presence_dot,
  row,
  scroll_view,
  text,
  text_field,
  toast,
}

///|
/// 自适应视图入口：从 ViewEnvironment 读取窗口逻辑宽度，驱动响应式布局。
pub fn view_with_env(
  model : Model,
  env : @core.ViewEnvironment,
) -> @moui.View[Msg] {
  let width = env.viewport_size().width
  let height = env.viewport_size().height
  view(model, width, height)
}

///|
/// view：MoUI 声明式 UI（对应 Rabbita 版的 info/calendar/daydetail/summary）。
/// width 为窗口逻辑宽度，用于让卡片/日历格随窗口拉伸（对齐 Electron 流式布局）。
pub fn view(model : Model, width : Double, height : Double) -> @moui.View[Msg] {
  let content_w = (width - 48.0).max(0.0)
  let content_h = (height - 48.0).max(0.0)
  let main = container(
    scroll_view(
      column(
        [
          topbar(),
          info_section(model),
          calendar_section(model, content_w),
          day_detail_card(model, content_w),
          legend_section(content_w),
          summary_card(model, content_w),
        ],
        spacing=14,
      ),
      width=content_w,
      height=content_h,
      shows_indicator=true,
    ),
    padding=24,
    background=c_bg(),
  )
  let with_picker = match model.open_picker {
    Some(_) =>
      dialog_host(main, dialog=Some(time_picker_popup(model)), presented=true)
    None => main
  }
  match model.toast {
    Some(msg) =>
      overlay(
        with_picker,
        container(
          column(
            [toast(msg).on_tap(DismissToast)],
            justify=@style.MainAlign::End,
            align=@style.CrossAlign::Center,
          ),
          width~,
          height~,
          padding=16,
        ),
      )
    None => with_picker
  }
}

///|
/// 顶部栏：应用标题 + 打卡/导出按钮（对齐 Electron 顶部细条）。
fn topbar() -> @moui.View[Msg] {
  row(
    [
      text("外包人员工时记录").title().foreground(c_text()),
      row(
        [
          button(
            "📷 打卡",
            on_click=ShowToast("打卡功能暂未在 MoUI 原型实现"),
          ),
          button(
            "📤 导出",
            on_click=ShowToast("导出功能暂未在 MoUI 原型实现"),
          ),
        ],
        spacing=8,
        align=@style.CrossAlign::Center,
      ),
    ],
    justify=@style.MainAlign::Between,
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
      rate_field(model),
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
/// 工价字段：隐私遮罩 + 眼睛切换（对齐 Electron 的 工价 eye）。
fn rate_field(model : Model) -> @moui.View[Msg] {
  let shown = model.show_rate || model.show_salary
  row(
    [
      field(
        "工价(元/H)",
        masked_int(shown, model.rate),
        s => SetRate(s),
        120.0,
      ),
      eye_btn(ToggleRate, shown),
    ],
    spacing=4,
    align=@style.CrossAlign::End,
  )
}

///|
/// 眼睛切换按钮：显示时 🙈，隐藏时 👁。
fn eye_btn(msg : Msg, shown : Bool) -> @moui.View[Msg] {
  button(if shown { "🙈" } else { "👁" }, on_click=msg)
}

///|
/// 时间输入字段：输入框 + 🕒 快捷选择按钮。
fn time_field(
  label_text : String,
  value : String,
  mk : (String) -> Msg,
  open : Msg,
) -> @moui.View[Msg] {
  row(
    [field(label_text, value, mk, 120.0), button("🕒", on_click=open)],
    spacing=4,
    align=@style.CrossAlign::End,
  )
}

///|
/// 日历：月份导航 + 7 列网格（周一开头），今天/选中/有数据高亮。
fn calendar_section(model : Model, content_w : Double) -> @moui.View[Msg] {
  let cell_w = ((content_w - 36.0) / 7.0).max(44.0)
  column(
    [
      row(
        [
          arrow_btn("◀", PrevMonth),
          text("\{model.year}年\{model.month}月")
          .font(f_nav())
          .foreground(c_text()),
          arrow_btn("▶", NextMonth),
        ],
        spacing=10,
        align=@style.CrossAlign::Center,
      ),
      calendar_grid(model, cell_w),
    ],
    spacing=10,
  )
}

///|
fn calendar_grid(model : Model, cell_w : Double) -> @moui.View[Msg] {
  let cells : Array[@moui.View[Msg]] = []
  let weekday_heads = ["一", "二", "三", "四", "五", "六", "日"]
  for i in 0..<7 {
    let is_weekend = i == 5 || i == 6
    let label = text(weekday_heads[i], align=@core.TextAlign::TextCenter)
      .caption()
      .foreground(if is_weekend { c_weekend() } else { c_muted() })
    cells.push(container(label, width=cell_w, height=28.0))
  }
  let offset = (@lib.weekday(model.year, model.month, 1) + 6) % 7
  for _ in 0..<offset {
    cells.push(container(empty(), width=cell_w, height=48.0))
  }
  for d in 1..<=@lib.days_in_month(model.year, model.month) {
    cells.push(day_cell(model, d, cell_w))
  }
  grid(cells, columns=7, row_spacing=6, column_spacing=6)
}

///|
fn day_cell(model : Model, d : Int, cell_w : Double) -> @moui.View[Msg] {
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
    width=cell_w,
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
fn day_detail_card(model : Model, content_w : Double) -> @moui.View[Msg] {
  let day = model.selected_day
  let d = day_data(model, day)
  let (hours, price) = day_stats(model, day)
  let has_data = d.clock_in != "" || d.clock_out != ""
  card(
    column(
      [
        row(
          [
            text("\{model.year}-\{pad2(model.month)}-\{pad2(day)}").font(
              f_head(),
            ),
            shift_badge(model, day),
            text(if has_data { "已记录" } else { "未记录" })
            .caption()
            .foreground(c_muted()),
          ],
          spacing=10,
          align=@style.CrossAlign::Center,
        ),
        row(
          [
            time_field(
              "上班时间",
              d.clock_in,
              s => SetDayIn(day, s),
              OpenPicker(day, false),
            ),
            time_field(
              "下班时间",
              d.clock_out,
              s => SetDayOut(day, s),
              OpenPicker(day, true),
            ),
          ],
          spacing=20,
        ),
        row(
          [
            text("工时：\{masked_fmt(model.show_salary, hours)} 小时").foreground(
              c_text(),
            ),
            text("价格：\{masked_fmt(model.show_salary, price)} 元").foreground(
              c_text(),
            ),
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
    width=content_w,
  )
}

///|
/// 白班/夜班图例（对齐 Electron 的 legend）。
fn legend_section(content_w : Double) -> @moui.View[Msg] {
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
      justify=@style.MainAlign::Between,
      align=@style.CrossAlign::Center,
    ),
    background=c_card_slate(),
    width=content_w,
  )
}

///|
/// 月度汇总卡片：出勤/工时/白夜班 + 总价格/扣款/实发 + 日均（金额可隐私遮罩）。
fn summary_card(model : Model, content_w : Double) -> @moui.View[Msg] {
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
        text("月度汇总").font(f_head()).foreground(c_text()),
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
            stat_item(
              "总价格",
              masked_fmt(model.show_salary, s.total_price) + " 元",
            ),
            deduction_field(model),
            stat_item(
              "实发",
              masked_fmt(model.show_salary, net) + " 元",
              highlight=true,
            ),
          ],
          justify=@style.MainAlign::Between,
        ),
        row(
          [
            text("日均工时：\{avg} h").caption().foreground(c_muted()),
            text(model.subject).caption().foreground(c_muted()),
            button(
              if model.show_salary {
                "🙈 隐藏"
              } else {
                "👁 显示"
              },
              on_click=ToggleSalary,
            ),
          ],
          justify=@style.MainAlign::Between,
        ),
      ],
      spacing=10,
    ),
    width=content_w,
  )
}

///|
/// 常用上下班时间：整点 + 半点（00:00 ~ 23:30，共 48 个）。
pub fn time_options() -> Array[String] {
  let opts : Array[String] = []
  for h in 0..<24 {
    for m in [0, 30] {
      opts.push("\{pad2(h)}:\{pad2(m)}")
    }
  }
  opts
}

///|
/// 时间选择弹窗面板（由 dialog_host 居中 + 半透明遮罩呈现）。
/// 打开时自动滚动定位到当前值/当前时间并高亮（滚动定位）。
fn time_picker_popup(model : Model) -> @moui.View[Msg] {
  match model.open_picker {
    Some(p) => {
      let opts = time_options()
      let target = picker_target_minutes(model, p)
      let idx = target / 30
      let idx = if idx < 0 {
        0
      } else if idx > opts.length() - 1 {
        opts.length() - 1
      } else {
        idx
      }
      let target_row = idx / 6
      let offset_y = (target_row.to_double() * 46.0 - 120.0).max(0.0)
      let req_id = p.day * 2 + (if p.is_out { 1 } else { 0 })
      let cells : Array[@moui.View[Msg]] = []
      for i in 0..<opts.length() {
        let t = opts[i]
        let is_cur = i == idx
        cells.push(
          container(
            text(t, align=@core.TextAlign::TextCenter),
            width=76.0,
            height=38.0,
            corner_radius=6.0,
            background=if is_cur { c_primary_light() } else { c_card() },
            border=Some(
              if is_cur {
                border_color(c_primary())
              } else {
                border_style()
              },
            ),
          ).on_tap(PickTime(p.day, p.is_out, t)),
        )
      }
      container(
        column(
          [
            row(
              [
                text(
                  if p.is_out {
                    "选择下班时间"
                  } else {
                    "选择上班时间"
                  },
                ).title(),
                button("✕", on_click=ClosePicker),
              ],
              justify=@style.MainAlign::Between,
              align=@style.CrossAlign::Center,
            ),
            scroll_view(
              grid(cells, columns=6, row_spacing=8, column_spacing=8),
              height=240.0,
              request=@core.ScrollRequest::new(
                id=req_id,
                offset=@core.Point::new(x=0.0, y=offset_y),
              ),
            ),
            button("🗑 清除时间", on_click=PickTime(p.day, p.is_out, "")),
          ],
          spacing=14,
        ),
        padding=20,
        background=c_card(),
        corner_radius=12.0,
        border=Some(border_style()),
      )
    }
    None => empty()
  }
}

///|
/// 选择器定位目标（分钟）：优先字段当前值，否则当前墙钟时间，再否则按上/下班默认。
pub fn picker_target_minutes(model : Model, p : TimePicker) -> Int {
  let d = day_data(model, p.day)
  let s = if p.is_out { d.clock_out } else { d.clock_in }
  match @lib.parse_hhmm(s) {
    Some(min) => min
    None =>
      match @lib.parse_hhmm(get_now_host()) {
        Some(min) => min
        None => if p.is_out { 18 * 60 } else { 8 * 60 }
      }
  }
}

///|
/// 汇总项：标签 + 数值（highlight 时数值标绿）。
fn stat_item(
  label_text : String,
  value : String,
  highlight? : Bool,
) -> @moui.View[Msg] {
  let value_view = if highlight.unwrap_or(false) {
    text(value).font(f_stat()).foreground(c_day())
  } else {
    text(value).font(f_stat()).foreground(c_text())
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
        masked_int(model.show_salary, model.deduction),
        on_input=s => SetDeduction(s),
        width=64.0,
      ),
    ],
    align=@style.CrossAlign::Center,
    spacing=2,
  )
}
