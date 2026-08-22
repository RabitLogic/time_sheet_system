///|
/// Electron 风格设计令牌：对齐生产版 web/styles/_variables.scss 的调色板与
/// 圆角/描边，集中取色便于整体调整。所有颜色用 sRGB 分量（0.0~1.0）。
/// 圆角与阴影以 SCSS 常量（$radius=12 / $radius-sm=8 / $radius-lg=14）为基准。

///|
/// 应用底色 #f4f6f9
pub fn c_bg() -> @core.Color {
  @core.Color::rgba(r=0.957, g=0.965, b=0.976)
}

///|
/// 卡片底色 #ffffff
pub fn c_card() -> @core.Color {
  @core.Color::rgba(r=1.0, g=1.0, b=1.0)
}

///|
/// 边框 #e2e6ec
pub fn c_border() -> @core.Color {
  @core.Color::rgba(r=0.886, g=0.902, b=0.925)
}

///|
/// 悬停态边框/底色 lighten(border, 6%) ≈ #eef1f5
pub fn c_hover() -> @core.Color {
  @core.Color::rgba(r=0.934, g=0.945, b=0.961)
}

///|
/// 主色 #2563eb
pub fn c_primary() -> @core.Color {
  @core.Color::rgba(r=0.145, g=0.388, b=0.922)
}

///|
/// 主色深 #1d4ed8（有数据的日期数字）
pub fn c_primary_dark() -> @core.Color {
  @core.Color::rgba(r=0.114, g=0.306, b=0.847)
}

///|
/// 文字色 #1f2937
pub fn c_text() -> @core.Color {
  @core.Color::rgba(r=0.122, g=0.161, b=0.216)
}

///|
/// 弱化文字 #6b7280
pub fn c_muted() -> @core.Color {
  @core.Color::rgba(r=0.42, g=0.447, b=0.502)
}

///|
/// 强调（今天/周末） #f59e0b
pub fn c_accent() -> @core.Color {
  @core.Color::rgba(r=0.961, g=0.62, b=0.043)
}

///|
/// 周末文字红（柔和红，日历周六/周日）
pub fn c_weekend() -> @core.Color {
  @core.Color::rgba(r=0.85, g=0.29, b=0.29)
}

///|
/// 白班绿 #059669
pub fn c_day() -> @core.Color {
  @core.Color::rgba(r=0.02, g=0.588, b=0.412)
}

///|
/// 夜班紫 #7c3aed
pub fn c_night() -> @core.Color {
  @core.Color::rgba(r=0.486, g=0.227, b=0.929)
}

///|
/// 删除色 #b91c1c（Electron .day-clear / .checkin-del）
pub fn c_danger() -> @core.Color {
  @core.Color::rgba(r=0.725, g=0.11, b=0.11)
}

///|
/// 删除浅底 #fef2f2
pub fn c_danger_bg() -> @core.Color {
  @core.Color::rgba(r=0.996, g=0.949, b=0.949)
}

///|
/// 删除描边 #fecaca
pub fn c_danger_bd() -> @core.Color {
  @core.Color::rgba(r=0.996, g=0.792, b=0.792)
}

///|
/// 删除悬停 #fee2e2
pub fn c_danger_hover() -> @core.Color {
  @core.Color::rgba(r=0.996, g=0.886, b=0.886)
}

///|
/// 打卡类型选择器底色 #eef2f7（Electron .checkin-kind）
pub fn c_kind_bar() -> @core.Color {
  @core.Color::rgba(r=0.933, g=0.949, b=0.969)
}

///|
/// Toast 背景 rgba(15,23,42,0.92)
pub fn c_toast_bg() -> @core.Color {
  @core.Color::rgba(r=0.06, g=0.09, b=0.16, a=0.92)
}

///|
/// Modal 背景遮罩 rgba(15,23,42,0.45)
pub fn c_modal_overlay() -> @core.Color {
  @core.Color::rgba(r=0.06, g=0.09, b=0.16, a=0.45)
}

///|
/// 透明色（分段控件未选中项背景等）
pub fn c_transparent() -> @core.Color {
  @core.Color::rgba(r=0.0, g=0.0, b=0.0, a=0.0)
}

///|
/// 卡片浅底（详情卡） #f8fafc
pub fn c_card_slate() -> @core.Color {
  @core.Color::rgba(r=0.973, g=0.98, b=0.988)
}

///|
/// 单元格悬停浅底 lighten(primary, 45%) ≈ #dbe7fe
pub fn c_cell_hover() -> @core.Color {
  @core.Color::rgba(r=0.859, g=0.906, b=0.996)
}

///|
/// 主色浅底（选中日）lighten(#2563eb, 44%) ≈ #d4e0fb
pub fn c_primary_light() -> @core.Color {
  @core.Color::rgba(r=0.831, g=0.878, b=0.984)
}

///|
/// 今天浅底（强调色的极浅调，日历今天单元格背景）
pub fn c_today_light() -> @core.Color {
  @core.Color::rgba(r=1.0, g=0.96, b=0.86)
}

///|
/// 白班徽章背景 #ecfdf5 / 边框 #a7f3d0
pub fn c_day_bg() -> @core.Color {
  @core.Color::rgba(r=0.925, g=0.992, b=0.961)
}

///|
pub fn c_day_bd() -> @core.Color {
  @core.Color::rgba(r=0.654, g=0.953, b=0.816)
}

///|
/// 夜班徽章背景 #f5f3ff / 边框 #ddd6fe
pub fn c_night_bg() -> @core.Color {
  @core.Color::rgba(r=0.961, g=0.953, b=1.0)
}

///|
pub fn c_night_bd() -> @core.Color {
  @core.Color::rgba(r=0.867, g=0.839, b=0.996)
}

///|
/// 时间选择器悬停底 e2e8f0（Electron .time-pick）
pub fn c_pick_hover() -> @core.Color {
  @core.Color::rgba(r=0.886, g=0.91, b=0.941)
}

///|
/// 圆角常量（对齐 $radius=12 / $radius-sm=8 / $radius-lg=14）
pub fn radius() -> Double {
  12.0
}

///|
pub fn radius_sm() -> Double {
  8.0
}

///|
pub fn radius_lg() -> Double {
  14.0
}

///|
/// 按字号估算单行文本宽度（CJK ≈ size，ASCII ≈ 0.55*size，加 8px 内边距）。
/// 给 text 一个贴合内容的宽度，避免默认 160px 撑破横向布局。
pub fn text_width(s : String, size : Double) -> Double {
  let mut w = 0.0
  for c in s {
    if c >= '\u{4E00}' && c <= '\u{9FFF}' {
      w += size
    } else {
      w += size * 0.55
    }
  }
  w + 8.0
}

///|
/// 统一 1px 描边（#e2e6ec）。
pub fn border_style() -> @core.BorderStyle {
  @core.BorderStyle::new(brush=@core.Brush::solid(c_border()), width=1.0)
}

///|
/// 指定颜色的描边。
pub fn border_color(color : @core.Color) -> @core.BorderStyle {
  @core.BorderStyle::new(brush=@core.Brush::solid(color), width=1.0)
}

///|
/// 卡片占位符：底色 + 1px 描边 + 12px 圆角 + 内边距（Electron %card）。
/// width > 0 时填满该宽度（响应式）。内部内容显式撑开为内宽，
/// 避免 MoUI 容器把较窄的子元素水平居中（对齐 Electron 卡片内容从左铺满）。
pub fn card(
  child : @moui.View[Msg],
  background? : @core.Color,
  padding? : Double,
  width? : Double,
  corner_radius? : Double,
) -> @moui.View[Msg] {
  let bg = background.unwrap_or(c_card())
  let pad = padding.unwrap_or(16.0)
  let w = width.unwrap_or(0.0)
  let r = corner_radius.unwrap_or(radius())
  let inner = if w > 0.0 {
    child.frame(width=(w - pad * 2.0).max(0.0))
  } else {
    child
  }
  let base = container(
    inner,
    padding=pad,
    background=bg,
    corner_radius=r,
    border=Some(border_style()),
  )
  if w > 0.0 {
    base.frame(width=w)
  } else {
    base
  }
}

///|
/// 卡片阴影（Electron %card 用 box-shadow）：
/// 0 1px 3px rgba(16, 24, 40, 0.06), 0 1px 2px rgba(16, 24, 40, 0.04)
pub fn card_shadow() -> @core.ShadowSpec? {
  // MoUI 的 container 不支持 box-shadow；这里返回 None 让 view 层选择是否需要外框。
  // （Electron 的阴影非常浅，省略后视觉差异极小。）
  None
}

///|
/// 自定义药丸徽章：文字色 + 浅底 + 同色系描边（Electron .badge）。
/// padding 1×8 ≈ 水平 8px、垂直 1px（外加 1.6 行高 ≈ 高度 22px）。
pub fn pill_badge(
  label : String,
  fg~ : @core.Color,
  bg~ : @core.Color,
  bd~ : @core.Color,
) -> @moui.View[Msg] {
  container(
    text(label, width=text_width(label, 12.0), height=22.0)
    .caption()
    .foreground(fg),
    padding=2.5,
    corner_radius=999.0,
    background=bg,
    border=Some(border_color(bd)),
  )
}

///|
/// 字体规格常量（对齐 SCSS 中各处 size/weight）。
/// 应用标题 21px / 700
pub fn f_title() -> @core.FontSpec {
  @core.FontSpec::new(size=21.0, weight=700)
}

///|
/// 日历导航标题 17px（Electron .cal-nav-title）。
pub fn f_nav() -> @core.FontSpec {
  @core.FontSpec::new(size=17.0)
}

///|
/// 区块/详情标题 16px 加粗（Electron .day-head）。
pub fn f_head() -> @core.FontSpec {
  @core.FontSpec::new(size=16.0, weight=600)
}

///|
/// 汇总数值 15px 加粗（Electron .summary font-size: 15 / strong）。
pub fn f_stat() -> @core.FontSpec {
  @core.FontSpec::new(size=15.0, weight=600)
}

///|
/// 字段标签 13px muted（Electron .field-label）。
pub fn f_label() -> @core.FontSpec {
  @core.FontSpec::new(size=13.0)
}

///|
/// 字段输入 14px（Electron .field-input）。
pub fn f_input() -> @core.FontSpec {
  @core.FontSpec::new(size=14.0)
}

///|
/// 时间输入 14px 等宽数字（Electron .time）。
pub fn f_time() -> @core.FontSpec {
  @core.FontSpec::new(size=14.0)
}

///|
/// 日历日期 14px（Electron .cal-day）。
pub fn f_cal_day() -> @core.FontSpec {
  @core.FontSpec::new(size=14.0)
}

///|
/// 星期表头 12px（Electron .cal-wd）。
pub fn f_cal_wd() -> @core.FontSpec {
  @core.FontSpec::new(size=12.0)
}

///|
/// 图例/小字 13px（Electron .legend）。
pub fn f_legend() -> @core.FontSpec {
  @core.FontSpec::new(size=13.0)
}
