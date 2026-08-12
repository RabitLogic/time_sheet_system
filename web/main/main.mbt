///|
/// 外包人员工时记录 Web 应用（Rabbita + SheetJS）。
/// MoonBit 负责 UI 与数据；xlsx 的解析/生成由前端 SheetJS（bridge.js）完成。

///|
using @rabbita {type Cmd, type Emit, type Html, none}

///|
using @html {button, div, h1, input, label, nothing, p, span, strong}

///|
enum Msg {
  PickTemplate
  TemplateLoaded(String)
  Export
  SetName(String)
  SetProject(String)
  SetSubject(String)
  SetRate(String)
  SetDeduction(String)
  SetRest(String)
  SetYear(String)
  SetMonth(String)
  SetDayIn(Int, String)
  SetDayOut(Int, String)
  OpenPicker(Int, Bool)
  ClosePicker
  PickTime(Int, Bool, String)
  SelectDay(Int)
  PrevMonth
  NextMonth
  ClearDay(Int)
  ToggleSalary
  ToggleRate
}

///|
struct Model {
  loaded : Bool
  year : Int
  month : Int
  name : String
  project : String
  subject : String
  rate : Int
  deduction : Int
  rest : Double
  days : Array[@lib.DayData]
  status : String
  open_picker : TimePicker?
  selected_day : Int
  show_salary : Bool
  show_rate : Bool
} derive(Eq)

///|
/// 正在打开的时间选择弹窗（哪一天、上班还是下班）。
struct TimePicker {
  day : Int
  is_out : Bool
} derive(Eq)

///|
/// 初始状态：同步载入内置默认模板《科沐恒外包人员工时.xlsx》（无则保持未导入）。
fn initial_model() -> Model {
  let base = {
    loaded: false,
    year: 2026,
    month: 8,
    name: "",
    project: "",
    subject: "上海电气（昂华自动化有限公司）",
    rate: 100,
    deduction: 0,
    rest: 2.0,
    days: empty_days(),
    status: "",
    open_picker: None,
    selected_day: 1,
    show_salary: false,
    show_rate: false,
  }
  match @lib.parse_template_rows(get_default_template()) {
    Ok(sheet) =>
      {
        ..base,
        loaded: true,
        // 只取模板格式（主体/工价/扣款等），不导入示例数据与个人隐私
        name: "",
        project: sheet.project,
        subject: sheet.subject,
        rate: sheet.rate,
        deduction: sheet.deduction,
        days: empty_days(),
        status: "已载入默认模板（仅格式）",
        selected_day: 1,
      }
    Err(_) => base
  }
}

///|
fn empty_days() -> Array[@lib.DayData] {
  let days : Array[@lib.DayData] = []
  for day in 1..<=31 {
    days.push({ day, clock_in: "", clock_out: "" })
  }
  days
}

///|
fn update(model : Model, msg : Msg, emit : Emit[Msg]) -> (Model, Cmd) {
  match msg {
    PickTemplate => (model, pick_cmd(emit))
    TemplateLoaded(json) => load_template(model, json)
    Export => export_action(model)
    SetName(s) => ({ ..model, name: s }, none)
    SetProject(s) => ({ ..model, project: s }, none)
    SetSubject(s) => ({ ..model, subject: s }, none)
    SetRate(s) =>
      ({ ..model, rate: @lib.parse_int_safe(s).unwrap_or(model.rate) }, none)
    SetDeduction(s) =>
      (
        {
          ..model,
          deduction: @lib.parse_int_safe(s).unwrap_or(model.deduction),
        },
        none,
      )
    SetRest(s) =>
      ({ ..model, rest: @lib.parse_rest_hours(s).unwrap_or(model.rest) }, none)
    SetYear(s) =>
      ({ ..model, year: @lib.parse_int_safe(s).unwrap_or(model.year) }, none)
    SetMonth(s) =>
      ({ ..model, month: @lib.parse_int_safe(s).unwrap_or(model.month) }, none)
    SetDayIn(day, s) =>
      ({ ..model, days: set_day(model.days, day, s, false) }, none)
    SetDayOut(day, s) =>
      ({ ..model, days: set_day(model.days, day, s, true) }, none)
    OpenPicker(day, is_out) =>
      ({ ..model, open_picker: Some({ day, is_out }) }, none)
    ClosePicker => ({ ..model, open_picker: None }, none)
    PickTime(day, is_out, t) =>
      (
        {
          ..model,
          open_picker: None,
          days: set_day(model.days, day, t, is_out),
        },
        none,
      )
    SelectDay(day) => ({ ..model, selected_day: day }, none)
    PrevMonth =>
      if model.month == 1 {
        ({ ..model, month: 12, year: model.year - 1, selected_day: 1 }, none)
      } else {
        ({ ..model, month: model.month - 1, selected_day: 1 }, none)
      }
    NextMonth =>
      if model.month == 12 {
        ({ ..model, month: 1, year: model.year + 1, selected_day: 1 }, none)
      } else {
        ({ ..model, month: model.month + 1, selected_day: 1 }, none)
      }
    ClearDay(day) => ({ ..model, days: clear_day(model.days, day) }, none)
    ToggleSalary => ({ ..model, show_salary: !model.show_salary }, none)
    ToggleRate => ({ ..model, show_rate: !model.show_rate }, none)
  }
}

///|
fn set_day(
  days : Array[@lib.DayData],
  day : Int,
  value : String,
  is_out : Bool,
) -> Array[@lib.DayData] {
  days.map(d => {
    if d.day == day {
      if is_out {
        { day: d.day, clock_in: d.clock_in, clock_out: value }
      } else {
        { day: d.day, clock_in: value, clock_out: d.clock_out }
      }
    } else {
      d
    }
  })
}

///|
fn pick_cmd(emit : Emit[Msg]) -> Cmd {
  @cmd.custom_cmd(scheduler => {
    register_parsed_callback(json => scheduler.add(emit(TemplateLoaded(json))))
    trigger_file_pick()
  })
}

///|
fn load_template(model : Model, json : String) -> (Model, Cmd) {
  if json == "" {
    return (
      {
        ..model,
        status: "读取文件失败，请确认选择了 .xlsx 模板",
      },
      none,
    )
  }
  match @lib.parse_template_rows(json) {
    Ok(sheet) =>
      (
        {
          ..model,
          loaded: true,
          name: sheet.name,
          project: sheet.project,
          subject: sheet.subject,
          rate: sheet.rate,
          deduction: sheet.deduction,
          days: sheet.days,
          status: "已导入模板",
        },
        none,
      )
    Err(msg) => ({ ..model, status: "解析失败：\{msg}" }, none)
  }
}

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

///|
fn view(model : Model, emit : Emit[Msg]) -> Html {
  div(class="app") <| [
    header_section(emit, model),
    if model.loaded {
      editor_section(emit, model)
    } else {
      hint_section()
    },
    time_picker_popup(emit, model),
  ]
}

///|
fn header_section(emit : Emit[Msg], model : Model) -> Html {
  div(class="header") <| [
    h1("外包人员工时记录"),
    div(class="actions") <| [
      button(
        class="btn primary",
        on_click=emit(PickTemplate),
        "📥 导入模板",
      ),
      button(
        class="btn",
        disabled=!model.loaded,
        on_click=emit(Export),
        "📤 导出 Excel",
      ),
    ],
    if model.status != "" {
      p(class="status", model.status)
    } else {
      nothing
    },
  ]
}

///|
fn hint_section() -> Html {
  div(class="hint") <| [
    p(
      "尚未导入模板。请点击「导入模板」，选择本项目的《科沐恒外包人员工时.xlsx》。",
    ),
    p(
      "工时 =（下班 − 上班）− 休息时间（默认 2 小时）；白/夜班自动识别（下班早于上班视为夜班跨天）；价格 = 工时 × 工价；实发 = 总价格 − 扣款。",
    ),
  ]
}

///|
fn editor_section(emit : Emit[Msg], model : Model) -> Html {
  let today = parse_today(get_today())
  div(class="editor") <| [
    info_bar(emit, model),
    calendar_section(emit, model, today),
    day_detail(emit, model),
    shift_legend(),
    summary_line(emit, model),
  ]
}

///|
fn calendar_section(
  emit : Emit[Msg],
  model : Model,
  today : (Int, Int, Int),
) -> Html {
  div(class="calendar") <| [
    month_nav(emit, model),
    div(class="cal-grid") <| day_cells(emit, model, today),
  ]
}

///|
fn month_nav(emit : Emit[Msg], model : Model) -> Html {
  div(class="cal-nav") <| [
    button(class="cal-nav-btn", on_click=emit(PrevMonth), "◀"),
    strong(class="cal-nav-title", "\{model.year}年\{model.month}月"),
    button(class="cal-nav-btn", on_click=emit(NextMonth), "▶"),
  ]
}

///|
fn weekday_headers() -> Array[Html] {
  ["一", "二", "三", "四", "五", "六", "日"].map(w => {
    div(class="cal-wd", w)
  })
}

///|
fn day_cells(
  emit : Emit[Msg],
  model : Model,
  today : (Int, Int, Int),
) -> Array[Html] {
  let cells : Array[Html] = weekday_headers()
  let offset = (@lib.weekday(model.year, model.month, 1) + 6) % 7
  for _ in 0..<offset {
    cells.push(div(class="cal-cell empty", nothing))
  }
  for day in 1..<=@lib.days_in_month(model.year, model.month) {
    cells.push(day_cell(emit, model, day, today))
  }
  cells
}

///|
fn day_cell(
  emit : Emit[Msg],
  model : Model,
  day : Int,
  today : (Int, Int, Int),
) -> Html {
  let d = day_data(model, day)
  let has_data = d.clock_in != "" || d.clock_out != ""
  let mut cls = "cal-cell"
  if day == model.selected_day {
    cls = cls + " selected"
  }
  if has_data {
    cls = cls + " has-data"
  }
  if today.0 == model.year && today.1 == model.month && today.2 == day {
    cls = cls + " today"
  }
  div(class=cls, on_click=emit(SelectDay(day))) <| [
    span(class="cal-day", "\{day}"),
    if has_data {
      span(class="cal-dot", nothing)
    } else {
      nothing
    },
  ]
}

///|
fn day_detail(emit : Emit[Msg], model : Model) -> Html {
  let day = model.selected_day
  let d = day_data(model, day)
  let (hours, price) = day_stats(model, day)
  let recorded = d.clock_in != "" || d.clock_out != ""
  div(class="day-detail") <| [
    div(class="day-head") <| [
      strong("\{model.year}-\{pad2(model.month)}-\{pad2(day)}"),
      shift_badge(shift_of(model, day)),
      if recorded {
        span(class="day-hint", "已记录")
      } else {
        span(class="day-hint", "未记录")
      },
    ],
    div(class="day-fields") <| [
      time_field(
        emit,
        "上班时间",
        d.clock_in,
        s => SetDayIn(day, s),
        OpenPicker(day, false),
      ),
      time_field(
        emit,
        "下班时间",
        d.clock_out,
        s => SetDayOut(day, s),
        OpenPicker(day, true),
      ),
    ],
    div(class="day-stats") <| [
      span("工时：\{masked_fmt(model.show_salary, hours)} 小时"),
      span("价格：\{masked_fmt(model.show_salary, price)} 元"),
    ],
    button(
      class="btn day-clear",
      on_click=emit(ClearDay(day)),
      "🗑 清除当天",
    ),
  ]
}

///|
fn time_field(
  emit : Emit[Msg],
  label_text : String,
  value : String,
  mk : (String) -> Msg,
  open : Msg,
) -> Html {
  div(class="day-field") <| [
    span(class="day-field-label", "\{label_text}"),
    div(class="time-control") <| [
      input(class="time", value~, placeholder="HH:MM", on_input=emit.map(mk)),
      button(class="time-pick", on_click=emit(open), "🕒"),
    ],
  ]
}

///|
fn info_bar(emit : Emit[Msg], model : Model) -> Html {
  div(class="info") <| [
    field(emit, "姓名", model.name, s => SetName(s), false, true, None),
    field(emit, "项目", model.project, s => SetProject(s), false, true, None),
    field(emit, "主体", model.subject, s => SetSubject(s), false, true, None),
    field(
      emit,
      "工价(元/H)",
      "\{model.rate}",
      s => SetRate(s),
      true,
      model.show_rate || model.show_salary,
      Some(ToggleRate),
    ),
    field(
      emit,
      "休息(时)",
      fmt_rest(model.rest),
      s => SetRest(s),
      false,
      true,
      None,
    ),
    field(emit, "年份", "\{model.year}", s => SetYear(s), false, true, None),
    field(emit, "月份", "\{model.month}", s => SetMonth(s), false, true, None),
  ]
}

///|
fn field(
  emit : Emit[Msg],
  label_text : String,
  value : String,
  mk : (String) -> Msg,
  privacy : Bool,
  shown : Bool,
  eye : Msg?,
) -> Html {
  let input_cls = if privacy && !shown {
    "field-input masked"
  } else {
    "field-input"
  }
  label(class="field") <| [
    span(class="field-label", "\{label_text}"),
    input(class=input_cls, value~, on_input=emit.map(mk)),
    match eye {
      Some(msg) =>
        button(
          class="field-eye",
          on_click=emit(msg),
          if shown {
            "🙈"
          } else {
            "👁"
          },
        )
      None => nothing
    },
  ]
}

///|
fn day_data(model : Model, day : Int) -> @lib.DayData {
  for d in model.days {
    if d.day == day {
      return d
    }
  }
  { day, clock_in: "", clock_out: "" }
}

///|
fn day_stats(model : Model, day : Int) -> (Double, Double) {
  let d = day_data(model, day)
  match (@lib.parse_hhmm(d.clock_in), @lib.parse_hhmm(d.clock_out)) {
    (Some(cin), Some(cout)) => {
      let hours = @lib.work_hours(cin, cout, model.rest)
      (hours, @lib.day_price(cin, cout, model.rate, model.rest))
    }
    _ => (0.0, 0.0)
  }
}

///|
fn summary_line(emit : Emit[Msg], model : Model) -> Html {
  let mut total_price = 0.0
  for day in 1..<=@lib.days_in_month(model.year, model.month) {
    let (_, p) = day_stats(model, day)
    total_price = total_price + p
  }
  let net = total_price - model.deduction.to_double()
  div(class="summary") <| [
    strong("总价格：\{masked_fmt(model.show_salary, total_price)} 元"),
    strong(
      "扣款：\{masked_fmt(model.show_salary, model.deduction.to_double())} 元",
    ),
    strong("实发：\{masked_fmt(model.show_salary, net)} 元"),
    button(
      class="eye-btn",
      on_click=emit(ToggleSalary),
      if model.show_salary {
        "🙈 隐藏"
      } else {
        "👁 显示"
      },
    ),
  ]
}

///|
/// 常用上下班时间（白班/夜班常见时间点）。
fn time_options() -> Array[String] {
  [
    "00:00", "01:00", "02:00", "03:00", "04:00", "05:00", "06:00", "07:00", "07:30",
    "08:00", "08:30", "09:00", "10:00", "11:00", "12:00", "13:00", "14:00", "15:00",
    "16:00", "17:00", "17:30", "18:00", "19:00", "20:00", "20:30", "21:00", "22:00",
    "23:00",
  ]
}

///|
/// 自定义时间选择弹窗：点击遮罩关闭，点时间选中并关闭，可一键清除。
fn time_picker_popup(emit : Emit[Msg], model : Model) -> Html {
  match model.open_picker {
    Some(p) =>
      div(class="picker-root") <| [
        div(class="picker-overlay", on_click=emit(ClosePicker), nothing),
        div(class="picker-panel") <| [
          div(class="picker-head") <| [
            strong(
              if p.is_out {
                "选择下班时间"
              } else {
                "选择上班时间"
              },
            ),
            button(class="picker-close", on_click=emit(ClosePicker), "✕"),
          ],
          div(class="picker-grid") <| time_options().map(t => {
            button(
              class="picker-time",
              on_click=emit(PickTime(p.day, p.is_out, t)),
              t,
            )
          }),
          button(
            class="picker-clear",
            on_click=emit(PickTime(p.day, p.is_out, "")),
            "🗑 清除时间",
          ),
        ],
      ]
    None => nothing
  }
}

///|
fn pad2(n : Int) -> String {
  n.to_string().pad_start(2, '0')
}

///|
fn fmt_num(x : Double) -> String {
  if x == x.floor() {
    "\{x.to_int64()}"
  } else {
    "\{x}"
  }
}

///|
/// 数值隐私遮罩：未显示时输出圆点，避免旁窥工资/工时。
fn masked_fmt(show : Bool, x : Double) -> String {
  if show {
    fmt_num(x)
  } else {
    "••••"
  }
}

///|
/// 格式化休息时间（整数小时去掉小数点）。
fn fmt_rest(x : Double) -> String {
  if x == x.floor() {
    "\{x.to_int()}"
  } else {
    "\{x}"
  }
}

///|
/// 清空某一天的上下班时间。
fn clear_day(days : Array[@lib.DayData], day : Int) -> Array[@lib.DayData] {
  days.map(d => {
    if d.day == day {
      { day: d.day, clock_in: "", clock_out: "" }
    } else {
      d
    }
  })
}

///|
/// 解析 "YYYY-MM-DD" 为 (年, 月, 日)。
fn parse_today(s : String) -> (Int, Int, Int) {
  let parts = s.split("-").to_array()
  if parts.length() == 3 {
    let y = @lib.parse_int_safe(parts[0].to_owned()).unwrap_or(0)
    let m = @lib.parse_int_safe(parts[1].to_owned()).unwrap_or(0)
    let d = @lib.parse_int_safe(parts[2].to_owned()).unwrap_or(0)
    (y, m, d)
  } else {
    (0, 0, 0)
  }
}

///|
/// 判断某天是白班还是夜班：下班早于上班视为夜班（跨天）。
fn shift_of(model : Model, day : Int) -> ShiftType? {
  let d = day_data(model, day)
  match (@lib.parse_hhmm(d.clock_in), @lib.parse_hhmm(d.clock_out)) {
    (Some(cin), Some(cout)) => if cout < cin { Some(Night) } else { Some(Day) }
    _ => None
  }
}

///|
fn shift_badge(shift : ShiftType?) -> Html {
  match shift {
    Some(Day) => span(class="badge day", "白班")
    Some(Night) => span(class="badge night", "夜班")
    None => nothing
  }
}

///|
fn shift_legend() -> Html {
  div(class="legend") <| [
    span(class="badge day", "白班"),
    span(class="muted", "8:00-18:00 等不跨天"),
    span(class="badge night", "夜班"),
    span(class="muted", "如 20:00-04:00，跨天自动加 24 小时"),
  ]
}

///|
/// 白班 / 夜班（下班早于上班视为夜班跨天）。
enum ShiftType {
  Day
  Night
}

///|
#cfg(target="js")
fn main {
  @rabbita.elmish(model=initial_model(), view~, update~).mount("app")
}
