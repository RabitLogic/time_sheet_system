///|
/// view：MoUI 声明式 UI（对应 Rabbita 版的 info/calendar/daydetail/summary）。
/// 布局：标题栏 → 信息栏 → 日历 → 当日详情 → 汇总。

///|
using @views {
  column,
  container,
  divider,
  empty,
  grid,
  icon,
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
/// width 为窗口逻辑宽度，用于让卡片/日历格随窗口拉伸（流式布局）。
/// 移动端（< 600）使用更紧凑的内边距与更窄的栏间距，避免挤压。
pub fn view(model : Model, width : Double, height : Double) -> @moui.View[Msg] {
  let is_mobile = width < 600.0
  let outer_pad = if is_mobile { 12.0 } else { 24.0 }
  let section_gap = if is_mobile { 8.0 } else { 14.0 }
  let content_w = (width - outer_pad * 2.0).max(0.0)
  let content_h = (height - outer_pad * 2.0).max(0.0)
  let main = container(
    scroll_view(
      column(
        [
          topbar(width=content_w),
          info_section(model, content_w),
          calendar_section(model, content_w),
          day_detail_card(model, content_w),
          legend_section(content_w),
          summary_card(model, content_w),
        ],
        spacing=section_gap,
      ),
      width=content_w,
      height=content_h,
      shows_indicator=true,
    ),
    padding=outer_pad,
    background=c_bg(),
  )
  let with_checkin = if model.show_checkin {
    let max_w = if is_mobile { content_w } else { 440.0 }
    centered_modal(main, checkin_popup(model, max_w), width, height)
  } else {
    main
  }
  let with_picker = match model.open_picker {
    Some(_) =>
      centered_modal(
        with_checkin,
        time_picker_popup(
          model,
          max_w=if is_mobile { content_w } else { 360.0 },
        ),
        width,
        height,
      )
    None => with_checkin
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
/// 居中弹层：全屏半透明遮罩 + 居中子元素。
/// （库里的 dialog_host 用 .align(center)，但 AlignModifier 按子元素尺寸定位，
/// 并不会真正居中；这里用全屏 container 居中实现，弹窗垂直水平居中。）
fn centered_modal(
  base : @moui.View[Msg],
  popup : @moui.View[Msg],
  width : Double,
  height : Double,
) -> @moui.View[Msg] {
  overlay(base, container(popup, width~, height~, background=c_modal_overlay()))
}

///|
/// 顶部栏：应用标题 + 打卡/导出按钮（对齐 Electron 顶部细条）。
/// 窄屏（< 480）用简化标题，避免横向溢出；导出按钮始终显示。
fn topbar(width~ : Double) -> @moui.View[Msg] {
  let is_mobile = width < 480.0
  let title_text = if is_mobile {
    "工时记录"
  } else {
    "外包人员工时记录"
  }
  let title_size = if is_mobile { 17.0 } else { 21.0 }
  let actions : Array[@moui.View[Msg]] = []
  actions.push(
    ghost_btn(
      row(
        [
          icon(@style.IconName::Check, size=16.0, color=c_text()),
          text(
            if is_mobile {
              "打卡"
            } else {
              "📷 打卡"
            },
            width=text_width(
              if is_mobile {
                "打卡"
              } else {
                "📷 打卡"
              },
              14.0,
            ),
          ).foreground(c_text()),
        ],
        spacing=6,
        align=@style.CrossAlign::Center,
      ),
      OpenCheckin,
    ),
  )
  actions.push(
    ghost_btn(
      text("📤 导出", width=text_width("📤 导出", 14.0)).foreground(
        c_text(),
      ),
      ShowToast("导出功能暂未在 MoUI 原型实现"),
    ),
  )
  row(
    [
      text(title_text, width=text_width(title_text, title_size))
      .font(@core.FontSpec::new(size=title_size, weight=700))
      .foreground(c_text()),
      row(actions, spacing=8, align=@style.CrossAlign::Center),
    ],
    justify=@style.MainAlign::Between,
    align=@style.CrossAlign::Center,
  )
}

///|
/// 幽灵按钮（对齐 Electron .ghost-btn / .btn-base：白底 + 1px 描边 + 圆角）。
fn ghost_btn(
  content : @moui.View[Msg],
  msg : Msg,
  pad? : Double = 7.0,
) -> @moui.View[Msg] {
  container(
    content,
    padding=pad,
    corner_radius=8.0,
    background=c_card(),
    border=Some(border_style()),
  ).on_tap(msg)
}

///|
/// 危险操作按钮（对齐 Electron .day-clear：白底 + 红描边 + 红字）。
fn danger_btn(
  content : @moui.View[Msg],
  msg : Msg,
  pad? : Double = 7.0,
) -> @moui.View[Msg] {
  container(
    content,
    padding=pad,
    corner_radius=8.0,
    background=c_card(),
    border=Some(border_color(c_danger_bd())),
  ).on_tap(msg)
}

///|
/// 月份导航箭头（矢量 Chevron，幽灵按钮样式）。
fn arrow_btn(name : @style.IconName, msg : Msg) -> @moui.View[Msg] {
  ghost_btn(icon(name, size=18.0, color=c_muted()), msg)
}

///|
/// 信息栏：姓名/项目/主体/工价/休息/扣款/年份/月份。
/// 列数按窗口宽度自适应（4/3/2/1），字段等宽，避免横向溢出（对齐 Electron flex-wrap）。
/// 移动端（< 520）进一步收紧间距与字号。
fn info_section(model : Model, content_w : Double) -> @moui.View[Msg] {
  let is_mobile = content_w < 520.0
  let cols = if content_w >= 780.0 {
    4
  } else if content_w >= 520.0 {
    3
  } else if content_w >= 340.0 {
    2
  } else {
    1
  }
  let gap = if is_mobile { 10.0 } else { 14.0 }
  let cell_w = (content_w - (cols - 1).to_double() * gap) / cols.to_double()
  grid(
    [
      field("姓名", model.name, s => SetName(s), cell_w),
      field("项目", model.project, s => SetProject(s), cell_w),
      field("主体", model.subject, s => SetSubject(s), cell_w),
      rate_field(model, cell_w),
      field("休息(时)", fmt_rest(model.rest), s => SetRest(s), cell_w),
      field("年份", "\{model.year}", s => SetYear(s), cell_w),
      field("月份", "\{model.month}", s => SetMonth(s), cell_w),
    ],
    columns=cols,
    row_spacing=if is_mobile { 8.0 } else { 10.0 },
    column_spacing=gap,
  )
}

///|
/// 带标签的单输入字段（标签在左、输入在右，对齐 Electron .field/.day-field）。
/// width 为字段总宽，输入框占 width - 标签宽 - 间距。
fn field(
  label_text : String,
  value : String,
  mk : (String) -> Msg,
  width : Double,
  placeholder? : String = "",
  label_size? : Double = 13.0,
) -> @moui.View[Msg] {
  let label_w = text_width(label_text, label_size)
  let input_w = (width - label_w - 8.0).max(56.0)
  row(
    [
      text(label_text, width=label_w, align=@core.TextAlign::TextStart)
      .font(@core.FontSpec::new(size=label_size))
      .foreground(c_muted()),
      text_field(value, on_input=mk, width=input_w, placeholder~),
    ],
    spacing=8,
    align=@style.CrossAlign::Center,
  )
}

///|
/// 工价字段：隐私遮罩 + 眼睛切换（对齐 Electron 的 工价 eye）。
fn rate_field(model : Model, total_w : Double) -> @moui.View[Msg] {
  let shown = model.show_rate || model.show_salary
  row(
    [
      field(
        "工价(元/H)",
        masked_int(shown, model.rate),
        s => SetRate(s),
        (total_w - 44.0).max(120.0),
      ),
      eye_btn(ToggleRate, shown),
    ],
    spacing=4,
    align=@style.CrossAlign::Center,
  )
}

///|
/// 眼睛切换按钮：显示时 🙈，隐藏时 👁。
fn eye_btn(msg : Msg, shown : Bool) -> @moui.View[Msg] {
  icon_btn(if shown { "🙈" } else { "👁" }, msg)
}

///|
/// 紧凑图标按钮：幽灵样式（白底 + 描边），替换默认蓝色主按钮观感。
fn icon_btn(label : String, msg : Msg) -> @moui.View[Msg] {
  ghost_btn(
    text(label, width=24.0, height=20.0).foreground(c_muted()),
    msg,
    pad=6.0,
  )
}

///|
/// 时间输入字段：标签 + 输入框 + 🕒 快捷选择按钮，占满一行。
/// total_w 为整行宽；输入框填充剩余空间，🕒 始终在右侧可见。
fn time_field(
  label_text : String,
  value : String,
  mk : (String) -> Msg,
  open : Msg,
  total_w : Double,
) -> @moui.View[Msg] {
  let label_w = text_width(label_text, 14.0)
  let btn_w = 36.0
  let input_w = (total_w - label_w - btn_w - 16.0).max(60.0)
  row(
    [
      text(label_text, width=label_w, align=@core.TextAlign::TextStart)
      .font(@core.FontSpec::new(size=14.0))
      .foreground(c_muted()),
      text_field(value, on_input=mk, width=input_w, placeholder="HH:MM"),
      icon_btn("🕒", open),
    ],
    spacing=8,
    align=@style.CrossAlign::Center,
  )
}

///|
/// 日历：月份导航 + 7 列网格（周一开头），今天/选中/有数据高亮。
fn calendar_section(model : Model, content_w : Double) -> @moui.View[Msg] {
  let cell_w = ((content_w - 36.0) / 7.0).max(32.0)
  column(
    [
      row(
        [
          arrow_btn(@style.IconName::ChevronLeft, PrevMonth),
          text(
            "\{model.year}年\{model.month}月",
            width=text_width("\{model.year}年\{model.month}月", 17.0),
          )
          .font(f_nav())
          .foreground(c_text()),
          arrow_btn(@style.IconName::ChevronRight, NextMonth),
        ],
        spacing=10,
        justify=@style.MainAlign::Between,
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
    let label = text(
        weekday_heads[i],
        width=cell_w,
        align=@core.TextAlign::TextCenter,
      )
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
    text("\{d}", width=cell_w).foreground(c_primary())
  } else if has_data {
    text("\{d}", width=cell_w).foreground(c_primary_dark())
  } else if is_weekend {
    text("\{d}", width=cell_w).foreground(c_weekend())
  } else {
    text("\{d}", width=cell_w).foreground(c_text())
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
/// 移动端：上下班时间改为竖向堆叠；按钮、文行尺寸缩小。
fn day_detail_card(model : Model, content_w : Double) -> @moui.View[Msg] {
  let day = model.selected_day
  let d = day_data(model, day)
  let (hours, price) = day_stats(model, day)
  let has_data = d.clock_in != "" || d.clock_out != ""
  // 上下班时间：移动端各占满一行（标签+输入框+🕒 铺满，🕒 在右侧）；
  // 桌面端并排、宽度适中，避免输入框过宽导致整体比例失调（对齐 Electron .day-fields）。
  let time_field_w = if content_w < 520.0 {
    (content_w - 32.0).max(220.0)
  } else {
    340.0
  }
  let time_inputs = if content_w < 520.0 {
    column(
      [
        time_field(
          "上班时间",
          d.clock_in,
          s => SetDayIn(day, s),
          OpenPicker(day, false),
          time_field_w,
        ),
        time_field(
          "下班时间",
          d.clock_out,
          s => SetDayOut(day, s),
          OpenPicker(day, true),
          time_field_w,
        ),
      ],
      spacing=8,
    )
  } else {
    row(
      [
        time_field(
          "上班时间",
          d.clock_in,
          s => SetDayIn(day, s),
          OpenPicker(day, false),
          time_field_w,
        ),
        time_field(
          "下班时间",
          d.clock_out,
          s => SetDayOut(day, s),
          OpenPicker(day, true),
          time_field_w,
        ),
      ],
      spacing=20,
    )
  }
  // 复制上一天 + 清除当天同一行：移动端左右两端铺满；桌面端靠左间距适中。
  let copy_btn = ghost_btn(
    row(
      [
        icon(@style.IconName::Clipboard, size=16.0, color=c_muted()),
        text("复制上一天", width=text_width("复制上一天", 14.0)).foreground(
          c_muted(),
        ),
      ],
      spacing=6,
      align=@style.CrossAlign::Center,
    ),
    CopyPrevDay(day),
  )
  let clear_btn = danger_btn(
    row(
      [
        icon(@style.IconName::Trash, size=16.0, color=c_danger()),
        text("清除当天", width=text_width("清除当天", 14.0)).foreground(
          c_danger(),
        ),
      ],
      spacing=6,
      align=@style.CrossAlign::Center,
    ),
    ClearDay(day),
  )
  let actions_row = if content_w < 520.0 {
    row(
      [copy_btn, clear_btn],
      justify=@style.MainAlign::Between,
      align=@style.CrossAlign::Center,
    )
  } else {
    row([copy_btn, clear_btn], spacing=12, align=@style.CrossAlign::Center)
  }
  // 工时与价格同一行：移动端左右两端铺满；桌面端靠左间距适中（对齐 Electron .day-stats）。
  let hours_text = text(
      "工时：\{masked_fmt(model.show_salary, hours)} 小时",
      width=text_width(
        "工时：\{masked_fmt(model.show_salary, hours)} 小时",
        15.0,
      ),
    )
    .font(f_stat())
    .foreground(c_primary_dark())
  let price_text = text(
      "价格：\{masked_fmt(model.show_salary, price)} 元",
      width=text_width(
        "价格：\{masked_fmt(model.show_salary, price)} 元",
        15.0,
      ),
    )
    .font(f_stat())
    .foreground(c_primary_dark())
  let stats_row = if content_w < 520.0 {
    row([hours_text, price_text], justify=@style.MainAlign::Between)
  } else {
    row([hours_text, price_text], spacing=24)
  }
  card(
    column(
      [
        row(
          [
            text(
              "\{model.year}-\{pad2(model.month)}-\{pad2(day)}",
              width=text_width(
                "\{model.year}-\{pad2(model.month)}-\{pad2(day)}",
                16.0,
              ),
            ).font(f_head()),
            shift_badge(model, day),
            text(if has_data { "已记录" } else { "未记录" }, width=52.0)
            .caption()
            .foreground(c_muted()),
          ],
          spacing=10,
          align=@style.CrossAlign::Center,
        ),
        time_inputs,
        stats_row,
        actions_row,
      ],
      spacing=10,
    ),
    background=c_card_slate(),
    width=content_w,
  )
}

///|
/// 白班/夜班图例（对齐 Electron 的 legend：徽章 + 说明，纵向堆叠保证不溢出）。
fn legend_section(content_w : Double) -> @moui.View[Msg] {
  card(
    column(
      [
        legend_item(
          pill_badge(
            "白班",
            fg=c_day(),
            bg=@core.Color::rgba(r=0.925, g=0.992, b=0.961),
            bd=@core.Color::rgba(r=0.655, g=0.953, b=0.816),
          ),
          "8:00-18:00 等不跨天",
        ),
        legend_item(
          pill_badge(
            "夜班",
            fg=c_night(),
            bg=@core.Color::rgba(r=0.961, g=0.953, b=1.0),
            bd=@core.Color::rgba(r=0.867, g=0.839, b=0.996),
          ),
          "如 20:00-04:00，跨天自动加 24 小时",
        ),
      ],
      align=@style.CrossAlign::Start,
      spacing=6,
    ),
    background=c_card_slate(),
    width=content_w,
  )
}

///|
fn legend_item(badge : @moui.View[Msg], desc : String) -> @moui.View[Msg] {
  row(
    [
      badge,
      text(desc, width=text_width(desc, 13.0)).caption().foreground(c_muted()),
    ],
    spacing=8,
    align=@style.CrossAlign::Center,
  )
}

///|
/// 月度汇总卡片：出勤/工时/白夜班/日均 + 总价格/扣款/实发（金额可隐私遮罩）。
/// 眼睛按钮放到标题行右侧（对齐 Electron .summary .eye-btn 靠右）；
/// 价格区底部对齐，让扣款输入框与统计数值基线一致；移动端统计/价格区堆叠。
fn summary_card(model : Model, content_w : Double) -> @moui.View[Msg] {
  let s = month_stats(model)
  let net = s.total_price - model.deduction.to_double()
  let avg = if s.worked_days > 0 {
    fmt_num(s.total_hours / s.worked_days.to_double())
  } else {
    "0"
  }
  let is_mobile = content_w < 520.0
  // 统计区：出勤天数 / 总工时 / 白班/夜班 / 日均工时
  let stats_row = if is_mobile {
    column(
      [
        row(
          [
            stat_item("出勤天数", "\{s.worked_days}"),
            stat_item("总工时", "\{fmt_num(s.total_hours)} h"),
          ],
          justify=@style.MainAlign::Between,
        ),
        row(
          [
            stat_item("白班/夜班", "\{s.day_shift} / \{s.night_shift}"),
            stat_item("日均工时", "\{avg} h"),
          ],
          justify=@style.MainAlign::Between,
        ),
      ],
      spacing=10,
    )
  } else {
    row(
      [
        stat_item("出勤天数", "\{s.worked_days}"),
        stat_item("总工时", "\{fmt_num(s.total_hours)} h"),
        stat_item("白班/夜班", "\{s.day_shift} / \{s.night_shift}"),
        stat_item("日均工时", "\{avg} h"),
      ],
      justify=@style.MainAlign::Between,
    )
  }
  // 价格区：总价格 / 扣款（可编辑）/ 实发，标签与金额同一行（对齐 Electron .summary）
  let price_row = if is_mobile {
    column(
      [
        row(
          [
            price_inline(
              "总价格",
              masked_fmt(model.show_salary, s.total_price) + " 元",
              false,
            ),
            deduction_field(model),
          ],
          justify=@style.MainAlign::Between,
          align=@style.CrossAlign::Center,
        ),
        price_inline(
          "实发",
          masked_fmt(model.show_salary, net) + " 元",
          true,
        ),
      ],
      spacing=10,
    )
  } else {
    row(
      [
        price_inline(
          "总价格",
          masked_fmt(model.show_salary, s.total_price) + " 元",
          false,
        ),
        deduction_field(model),
        price_inline(
          "实发",
          masked_fmt(model.show_salary, net) + " 元",
          true,
        ),
      ],
      justify=@style.MainAlign::Between,
      align=@style.CrossAlign::Center,
    )
  }
  // 标题行：月度汇总 + 眼睛按钮靠右（对齐 Electron .summary .eye-btn）
  let header = row(
    [
      text("月度汇总").font(f_head()).foreground(c_text()),
      ghost_btn(
        text(
          if model.show_salary {
            "🙈 隐藏"
          } else {
            "👁 显示"
          },
          width=text_width(
            if model.show_salary {
              "🙈 隐藏"
            } else {
              "👁 显示"
            },
            14.0,
          ),
        ).foreground(c_muted()),
        ToggleSalary,
      ),
    ],
    justify=@style.MainAlign::Between,
    align=@style.CrossAlign::Center,
  )
  card(
    column([header, stats_row, divider(), price_row], spacing=12),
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
/// 时间选择弹窗面板（由 centered_modal 全屏遮罩 + 居中呈现）。
/// 打开时自动滚动定位到当前值/当前时间并高亮（滚动定位）。
/// max_w 控制弹窗总宽；列数与单元格宽度据此调整。
fn time_picker_popup(model : Model, max_w? : Double = 360.0) -> @moui.View[Msg] {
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
      let d = day_data(model, p.day)
      let cur_val = if p.is_out { d.clock_out } else { d.clock_in }
      let cur_label = if cur_val != "" {
        "当前：\{cur_val}"
      } else {
        "未设置时间"
      }
      let columns = if max_w < 360.0 { 4 } else { 6 }
      let cell_w = (max_w - 60.0) / columns.to_double()
      let cells : Array[@moui.View[Msg]] = []
      for i in 0..<opts.length() {
        let t = opts[i]
        let is_cur = i == idx
        cells.push(
          container(
            text(t, align=@core.TextAlign::TextCenter),
            width=cell_w,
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
                ghost_btn(
                  icon(@style.IconName::Close, size=18.0, color=c_muted()),
                  ClosePicker,
                ),
              ],
              justify=@style.MainAlign::Between,
              align=@style.CrossAlign::Center,
            ),
            // 当前值提示：有值显蓝，未设置显灰
            text(cur_label, width=text_width(cur_label, 13.0))
            .caption()
            .foreground(if cur_val != "" { c_primary() } else { c_muted() }),
            scroll_view(
              grid(cells, columns~, row_spacing=8, column_spacing=8),
              height=240.0,
              request=@core.ScrollRequest::new(
                id=req_id,
                offset=@core.Point::new(x=0.0, y=offset_y),
              ),
            ),
            danger_btn(
              row(
                [
                  icon(@style.IconName::Trash, size=16.0, color=c_danger()),
                  text("清除时间", width=text_width("清除时间", 14.0)).foreground(
                    c_danger(),
                  ),
                ],
                spacing=6,
                align=@style.CrossAlign::Center,
              ),
              PickTime(p.day, p.is_out, ""),
            ),
          ],
          spacing=12,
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
/// 打卡弹窗：摄像头预览 + 类型切换 + 拍照按钮 + 当月记录列表（移动端单列、自适应宽度）。
fn checkin_popup(model : Model, w : Double) -> @moui.View[Msg] {
  let inner_w = (w - 40.0).max(220.0)
  let preview_h = (w * 0.55).max(180.0).min(280.0)
  container(
    column(
      [
        row(
          [
            text(
              "📷 水印打卡",
              width=text_width("📷 水印打卡", 16.0),
            )
            .font(f_head())
            .foreground(c_text()),
            ghost_btn(
              icon(@style.IconName::Close, size=18.0, color=c_muted()),
              CloseCheckin,
            ),
          ],
          justify=@style.MainAlign::Between,
          align=@style.CrossAlign::Center,
        ),
        container(
          row(
            [
              kind_btn(model, CheckinKind::ClockIn),
              kind_btn(model, CheckinKind::ClockOut),
            ],
            spacing=4,
          ),
          padding=4,
          corner_radius=8.0,
          background=c_kind_bar(),
        ),
        camera_preview(model, inner_w, preview_h),
        field(
          "位置备注",
          model.checkin_note,
          s => SetCheckinNote(s),
          inner_w,
        ),
        row(
          [
            primary_btn(
              row(
                [
                  icon(
                    @style.IconName::Check,
                    size=16.0,
                    color=@core.Color::rgba(r=1.0, g=1.0, b=1.0),
                  ),
                  text(
                    "📸 拍照打卡",
                    width=text_width("📸 拍照打卡", 14.0),
                  ).foreground(@core.Color::rgba(r=1.0, g=1.0, b=1.0)),
                ],
                spacing=6,
                align=@style.CrossAlign::Center,
              ),
              CapturePhoto,
            ),
            ghost_btn(
              row(
                [
                  icon(@style.IconName::Clipboard, size=16.0, color=c_muted()),
                  text(
                    "🕐 仅记时",
                    width=text_width("🕐 仅记时", 14.0),
                  ).foreground(c_muted()),
                ],
                spacing=6,
                align=@style.CrossAlign::Center,
              ),
              TakeCheckin,
            ),
          ],
          spacing=8,
          align=@style.CrossAlign::Center,
        ),
        checkin_list(model),
      ],
      spacing=12,
      align=@style.CrossAlign::Stretch,
    ),
    width=w,
    padding=20,
    background=c_card(),
    corner_radius=12.0,
    border=Some(border_style()),
  )
}

///|
/// 摄像头预览：Active 时由 <video id="tss-cam-video"> 接管展示；
/// 未开启/被拒时在框内显示"开启摄像头"引导（无需单独按钮行）。
/// 框下方状态行显示状态点 + 文案，Active 时右侧提供"翻转"小按钮。
fn camera_preview(model : Model, w : Double, h : Double) -> @moui.View[Msg] {
  let status = camera_status_label(model.camera)
  let status_color = match model.camera {
    Active => c_day()
    Denied | Error => c_weekend()
    Unsupported => c_accent()
    _ => c_muted()
  }
  let dot_status = match model.camera {
    Active => @presence_dot.PresenceStatus::Available
    Denied | Error => @presence_dot.PresenceStatus::Offline
    _ => @presence_dot.PresenceStatus::Away
  }
  // 摄像头"请求中/已开启"都显示占位画布（供视频覆盖），未开启/被拒才显示 CTA。
  let camera_on = match model.camera {
    Active | Requesting => true
    _ => false
  }
  let box_content = if camera_on {
    // 占位画布：摄像头激活后由 index.html 中的 <video id="tss-cam-video">
    // 浮层覆盖；此处保留语义标签以便 a11y 与自动化测试识别。
    @views.canvas(
      measure=ctx => ctx.constrain(@core.Size::new(width=w, height=h)),
      draw=(ctx, frame) => {
        let rect : @core.RoundedRect = { rect: frame, radius: 12.0 }
        @views.fill_rounded_rect(
          ctx,
          rect,
          @core.Brush::solid(@core.Color::rgba(r=0.07, g=0.09, b=0.16)),
        )
      },
      semantics_label="camera-preview",
    )
  } else {
    column(
      [
        text("📷", width=40.0, height=40.0, align=@core.TextAlign::TextCenter)
        .caption()
        .foreground(c_muted()),
        text(status, width=text_width(status, 13.0))
        .caption()
        .foreground(status_color),
        primary_btn(
          row(
            [
              icon(
                @style.IconName::Check,
                size=16.0,
                color=@core.Color::rgba(r=1.0, g=1.0, b=1.0),
              ),
              text("开启摄像头", width=text_width("开启摄像头", 14.0)).foreground(
                @core.Color::rgba(r=1.0, g=1.0, b=1.0),
              ),
            ],
            spacing=6,
            align=@style.CrossAlign::Center,
          ),
          RequestCamera,
        ),
      ],
      spacing=12,
      align=@style.CrossAlign::Center,
      justify=@style.MainAlign::Center,
    )
  }
  let flip_btn = if camera_on {
    ghost_btn(
      row(
        [
          icon(@style.IconName::ArrowRight, size=14.0, color=c_muted()),
          text("翻转", width=text_width("翻转", 12.0))
          .caption()
          .foreground(c_muted()),
        ],
        spacing=4,
        align=@style.CrossAlign::Center,
      ),
      FlipCamera,
      pad=4,
    )
  } else {
    empty()
  }
  container(
    column(
      [
        container(
          box_content,
          width=w,
          height=h,
          corner_radius=12.0,
          border=Some(border_style()),
        ),
        row(
          [
            row(
              [
                presence_dot(dot_status, size=8.0),
                text(status, width=text_width(status, 13.0))
                .caption()
                .foreground(status_color),
              ],
              spacing=6,
              align=@style.CrossAlign::Center,
            ),
            flip_btn,
          ],
          justify=@style.MainAlign::Between,
          align=@style.CrossAlign::Center,
        ),
      ],
      spacing=6,
      align=@style.CrossAlign::Start,
    ),
    width=w,
  )
}

///|
pub fn camera_status_label(state : CameraState) -> String {
  match state {
    Idle => "未启动"
    Requesting => "正在请求权限…"
    Active => "摄像头已开启"
    Denied => "权限被拒绝，请在浏览器设置中允许摄像头"
    Unsupported =>
      "当前环境不支持摄像头（请使用 HTTPS 或真机访问）"
    Error => "摄像头启动失败"
  }
}

///|
/// 打卡类型切换按钮（选中高亮）。
fn kind_btn(model : Model, kind : CheckinKind) -> @moui.View[Msg] {
  let active = model.checkin_kind == kind
  let label = checkin_kind_label(kind)
  container(
    text(label, width=text_width(label, 14.0)).foreground(
      if active {
        c_primary()
      } else {
        c_muted()
      },
    ),
    padding=8,
    corner_radius=6.0,
    background=if active { c_card() } else { c_transparent() },
  ).on_tap(SetCheckinKind(kind))
}

///|
/// 主按钮（蓝底白字，打卡/主要操作）。
fn primary_btn(content : @moui.View[Msg], msg : Msg) -> @moui.View[Msg] {
  container(content, padding=9, corner_radius=8.0, background=c_primary()).on_tap(
    msg,
  )
}

///|
/// 打卡类型徽章（上班绿 / 下班紫，与白/夜班徽章同色）。
fn checkin_kind_badge(kind : CheckinKind) -> @moui.View[Msg] {
  match kind {
    CheckinKind::ClockIn =>
      pill_badge(
        "上班",
        fg=c_day(),
        bg=@core.Color::rgba(r=0.925, g=0.992, b=0.961),
        bd=@core.Color::rgba(r=0.655, g=0.953, b=0.816),
      )
    CheckinKind::ClockOut =>
      pill_badge(
        "下班",
        fg=c_night(),
        bg=@core.Color::rgba(r=0.961, g=0.953, b=1.0),
        bd=@core.Color::rgba(r=0.867, g=0.839, b=0.996),
      )
  }
}

///|
/// 打卡记录列表（新记录在前）。
fn checkin_list(model : Model) -> @moui.View[Msg] {
  if model.checkins.length() == 0 {
    text(
      "还没有打卡记录。点击「拍照打卡」拍照并记录，或「仅记时」只记时间。",
      width=text_width(
        "还没有打卡记录。点击「拍照打卡」拍照并记录，或「仅记时」只记时间。",
        13.0,
      ),
    )
    .caption()
    .foreground(c_muted())
  } else {
    let items : Array[@moui.View[Msg]] = []
    for i in 0..<model.checkins.length() {
      items.push(checkin_item(model.checkins[i], i))
    }
    column(items, spacing=8)
  }
}

///|
fn checkin_item(c : Checkin, i : Int) -> @moui.View[Msg] {
  let loc = if c.note != "" { c.note } else { "位置未知" }
  let thumb = if c.photo != "" {
    @views.image(
      c.photo,
      width=44.0,
      height=44.0,
      corner_radius=8.0,
      fit=@core.ImageFit::Cover,
    )
  } else {
    container(
      text("📷", width=44.0, height=44.0, align=@core.TextAlign::TextCenter)
      .caption()
      .foreground(c_muted()),
      width=44.0,
      height=44.0,
      corner_radius=8.0,
      background=c_card_slate(),
      border=Some(border_style()),
    )
  }
  row(
    [
      thumb,
      checkin_kind_badge(c.kind),
      column(
        [
          text(
            "\{c.date} \{c.time}",
            width=text_width("\{c.date} \{c.time}", 14.0),
            align=@core.TextAlign::TextStart,
          )
          .font(@core.FontSpec::new(size=14.0))
          .foreground(c_text()),
          text(
            loc,
            width=text_width(loc, 13.0),
            align=@core.TextAlign::TextStart,
          )
          .caption()
          .foreground(c_muted()),
        ],
        align=@style.CrossAlign::Start,
        spacing=2,
      ),
      ghost_btn(
        icon(@style.IconName::Trash, size=16.0, color=c_muted()),
        DeleteCheckin(i),
      ),
    ],
    spacing=10,
    align=@style.CrossAlign::Center,
  )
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
    text(value, width=text_width(value, 16.0))
    .font(f_stat())
    .foreground(c_day())
  } else {
    text(value, width=text_width(value, 16.0))
    .font(f_stat())
    .foreground(c_text())
  }
  column(
    [
      text(label_text, width=text_width(label_text, 13.0))
      .caption()
      .foreground(c_muted()),
      value_view,
    ],
    align=@style.CrossAlign::Center,
    spacing=2,
  )
}

///|
/// 价格区行内项：标签 + 金额同一行（对齐 Electron .summary strong）。
/// highlight 时金额标绿（实发）。
fn price_inline(
  label_text : String,
  value : String,
  highlight : Bool,
) -> @moui.View[Msg] {
  let text_str = "\{label_text}：\{value}"
  text(text_str, width=text_width(text_str, 16.0))
  .font(f_stat())
  .foreground(if highlight { c_day() } else { c_text() })
}

///|
/// 汇总区的扣款编辑项（对齐 Electron 只在汇总区出现扣款；标签与输入框同一行）。
fn deduction_field(model : Model) -> @moui.View[Msg] {
  row(
    [
      text("扣款").caption().foreground(c_muted()),
      text_field(
        masked_int(model.show_salary, model.deduction),
        on_input=s => SetDeduction(s),
        width=64.0,
        height=32.0,
      ),
    ],
    spacing=6,
    align=@style.CrossAlign::Center,
  )
}
