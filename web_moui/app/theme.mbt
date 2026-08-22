///|
/// Electron 风格设计令牌：对齐生产版 web/styles/_variables.scss 的调色板与
/// 圆角/描边，集中取色便于整体调整。所有颜色用 sRGB 分量（0.0~1.0）。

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
/// 周末文字红（柔和红）
pub fn c_weekend() -> @core.Color {
  @core.Color::rgba(r=0.85, g=0.29, b=0.29)
}

///|
/// 主色浅底（选中日）lighten(#2563eb, 44%)
pub fn c_primary_light() -> @core.Color {
  @core.Color::rgba(r=0.522, g=0.659, b=0.957)
}

///|
/// 今天浅底（强调色的极浅调）
pub fn c_today_light() -> @core.Color {
  @core.Color::rgba(r=1.0, g=0.96, b=0.86)
}

///|
/// 卡片浅底（详情卡） #f8fafc
pub fn c_card_slate() -> @core.Color {
  @core.Color::rgba(r=0.973, g=0.98, b=0.988)
}

///|
/// 日历导航标题 17px（对齐 Electron .cal-nav-title）。
pub fn f_nav() -> @core.FontSpec {
  @core.FontSpec::new(size=17.0, weight=600)
}

///|
/// 区块/详情标题 16px 加粗（对齐 Electron .day-head）。
pub fn f_head() -> @core.FontSpec {
  @core.FontSpec::new(size=16.0, weight=600)
}

///|
/// 汇总数值 16px 加粗（对齐 Electron 汇总 strong）。
pub fn f_stat() -> @core.FontSpec {
  @core.FontSpec::new(size=16.0, weight=600)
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
/// 白卡片容器：底色 + 1px 描边 + 12px 圆角 + 内边距（对齐 Electron 的 %card）。
/// width > 0 时卡片填满该宽度（响应式）。
pub fn card(
  child : @moui.View[Msg],
  background? : @core.Color,
  padding? : Double,
  width? : Double,
) -> @moui.View[Msg] {
  let bg = background.unwrap_or(c_card())
  let pad = padding.unwrap_or(16.0)
  let w = width.unwrap_or(0.0)
  let base = container(
    child,
    padding=pad,
    background=bg,
    corner_radius=12.0,
    border=Some(border_style()),
  )
  if w > 0.0 {
    base.frame(width=w)
  } else {
    base
  }
}

///|
/// 自定义药丸徽章：文字色 + 浅底 + 同色系描边（对齐 Electron 的 .badge）。
pub fn pill_badge(
  label : String,
  fg~ : @core.Color,
  bg~ : @core.Color,
  bd~ : @core.Color,
) -> @moui.View[Msg] {
  container(
    text(label, width=text_width(label, 13.0), height=20.0)
    .caption()
    .foreground(fg),
    padding=3,
    corner_radius=999.0,
    background=bg,
    border=Some(border_color(bd)),
  )
}
