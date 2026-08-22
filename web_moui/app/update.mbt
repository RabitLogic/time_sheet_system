///|
/// update：纯函数，消息 → 新模型。计算全部委托给 @lib。

///|
pub fn update(model : Model, msg : Msg) -> Model {
  match msg {
    SetName(s) => { ..model, name: s }
    SetProject(s) => { ..model, project: s }
    SetSubject(s) => { ..model, subject: s }
    SetRate(s) =>
      { ..model, rate: @lib.parse_int_safe(s).unwrap_or(model.rate) }
    SetRest(s) =>
      { ..model, rest: @lib.parse_rest_hours(s).unwrap_or(model.rest) }
    SetDeduction(s) =>
      { ..model, deduction: @lib.parse_int_safe(s).unwrap_or(model.deduction) }
    SetYear(s) =>
      navigate_to(
        model,
        clamp_range(@lib.parse_int_safe(s).unwrap_or(model.year), 2000, 2100),
        model.month,
      )
    SetMonth(s) =>
      navigate_to(
        model,
        model.year,
        clamp_range(@lib.parse_int_safe(s).unwrap_or(model.month), 1, 12),
      )
    SetDayIn(day, s) => { ..model, days: set_day(model.days, day, s, false) }
    SetDayOut(day, s) => { ..model, days: set_day(model.days, day, s, true) }
    SelectDay(day) => { ..model, selected_day: day }
    PrevMonth => prev_month(model)
    NextMonth => next_month(model)
    ClearDay(day) => { ..model, days: clear_day(model.days, day) }
    CopyPrevDay(day) => { ..model, days: copy_prev_day(model.days, day) }
    ToggleRate => { ..model, show_rate: !model.show_rate }
    ToggleSalary => { ..model, show_salary: !model.show_salary }
    OpenPicker(day, is_out) => { ..model, open_picker: Some({ day, is_out }) }
    ClosePicker => { ..model, open_picker: None }
    PickTime(day, is_out, t) =>
      { ..model, days: set_day(model.days, day, t, is_out), open_picker: None }
    ShowToast(msg) => { ..model, toast: Some(msg) }
    DismissToast => { ..model, toast: None }
    OpenCheckin =>
      {
        ..model,
        show_checkin: true,
        checkin_note: "",
        selected_checkin: 0,
        checkin_kind: auto_checkin_kind(model),
        locations: split_locations(camera_locations_host()),
        selected_loc: 0,
        // 打开打卡即自动开启摄像头，预览框直接显示实时画面
        camera: parse_camera_state(camera_request_host(false)),
      }
    CloseCheckin =>
      {
        ..model,
        show_checkin: false,
        camera: parse_camera_state(camera_stop_with_status()),
      }
    SetCheckinKind(kind) => { ..model, checkin_kind: kind }
    SetCheckinNote(s) => { ..model, checkin_note: s }
    SelectLoc(i) =>
      if i >= 0 && i < model.locations.length() {
        { ..model, selected_loc: i }
      } else {
        model
      }
    TakeCheckin => take_checkin(model)
    DeleteCheckin(i) => { ..model, checkins: delete_checkin(model.checkins, i) }
    SelectCheckin(i) => { ..model, selected_checkin: i }
    RequestCamera =>
      { ..model, camera: parse_camera_state(camera_request_host(false)) }
    StopCamera =>
      {
        ..model,
        camera: match camera_stop_with_status() {
          "active" => Idle
          s => parse_camera_state(s)
        },
      }
    FlipCamera => { ..model, camera: parse_camera_state(camera_flip_host()) }
    CapturePhoto => capture_photo_step(model)
    CameraCaptured(dataURL) =>
      {
        ..model,
        camera: if dataURL != "" {
          Active
        } else {
          parse_camera_state(camera_status_host())
        },
      }
    CameraFailed(msg) => { ..model, camera: Error, toast: Some(msg) }
    ClearPhoto => { ..model, camera: Active }
  }
}

///|
/// 带副作用的更新（供 Program 使用）：
/// - 翻月/切年月：保存旧月数据，并载入新月数据（wasm 下同步读 localStorage）；
/// - 数据变更：保存当前月；
/// - 其余消息：无副作用。
pub fn update_with_effect(
  model : Model,
  msg : Msg,
) -> (Model, @moui.Effect[Msg]) {
  let nav = is_navigation(msg)
  let m = if nav {
    load_month_data(update(model, msg))
  } else {
    update(model, msg)
  }
  let eff = if nav {
    @moui.Effect::run(key="save-old-month", run=_emit => {
      save_month_host(model.year, model.month, model_to_json(model))
    })
  } else if should_save(msg) {
    @moui.Effect::run(key="save-month", run=_emit => {
      save_month_host(m.year, m.month, model_to_json(m))
    })
  } else {
    @moui.Effect::none()
  }
  (m, eff)
}

///|
fn is_navigation(msg : Msg) -> Bool {
  match msg {
    SetYear(_) | SetMonth(_) | PrevMonth | NextMonth => true
    _ => false
  }
}

///|
fn should_save(msg : Msg) -> Bool {
  match msg {
    SetName(_)
    | SetProject(_)
    | SetSubject(_)
    | SetRate(_)
    | SetRest(_)
    | SetDeduction(_)
    | SetDayIn(_, _)
    | SetDayOut(_, _)
    | ClearDay(_)
    | CopyPrevDay(_)
    | PickTime(_, _, _)
    | TakeCheckin
    | DeleteCheckin(_) => true
    _ => false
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
/// 把最近一个有数据的日期（早于 day）的上下班时间复制到 day。
fn copy_prev_day(days : Array[@lib.DayData], day : Int) -> Array[@lib.DayData] {
  let mut src : @lib.DayData? = None
  for d in days {
    if d.day < day && (d.clock_in != "" || d.clock_out != "") {
      src = Some(d)
    }
  }
  match src {
    Some(s) =>
      days.map(d => {
        if d.day == day {
          { day: d.day, clock_in: s.clock_in, clock_out: s.clock_out }
        } else {
          d
        }
      })
    None => days
  }
}

///|
/// 打卡：记录当前日期时间 + 类型 + 备注，并把时间同步到日历当天上/下班。
fn take_checkin(model : Model) -> Model {
  record_checkin(
    model,
    "",
    "\{checkin_kind_label(auto_checkin_kind(model))}打卡成功，已记录时间",
  )
}

///|
/// 拍照打卡（快门）：抓拍当前画面（加水印）并保存到本地，不记录打卡。
/// 直接调用抓拍（JS 侧按真实摄像头状态判断是否就绪），
/// 成功 → 保存图片到本地并提示；失败 → 提示稍候。
fn capture_photo_step(model : Model) -> Model {
  let dataURL = camera_capture_host(watermark_text(model))
  if dataURL != "" {
    camera_save_host(dataURL)
    {
      ..model,
      camera: Active,
      locations: split_locations(camera_locations_host()),
      toast: Some("照片已保存到本地"),
    }
  } else {
    { ..model, toast: Some("摄像头未就绪，请稍候再试") }
  }
}

///|
/// 通用打卡记录：写入打卡（photo 可为空）、同步日历上/下班、清空备注。
fn record_checkin(model : Model, photo : String, toast : String) -> Model {
  let kind = auto_checkin_kind(model)
  let c = {
    kind,
    date: get_today_host(),
    time: get_now_host(),
    note: model.checkin_note,
    photo,
  }
  let checkins : Array[Checkin] = [c]
  for old in model.checkins {
    checkins.push(old)
  }
  let (days, selected_day) = sync_checkin_day(model, c)
  {
    ..model,
    checkins,
    days,
    selected_day,
    selected_checkin: 0,
    checkin_note: "",
    toast: Some(toast),
  }
}

///|
/// 自动判定打卡类型：当天尚未打卡（上班时间为空）→ 上班；否则 → 下班。
/// （已移除手动选择上班/下班，打开打卡即单键快门。）
fn auto_checkin_kind(model : Model) -> CheckinKind {
  let d = day_data(model, model.selected_day)
  if d.clock_in == "" {
    CheckinKind::ClockIn
  } else {
    CheckinKind::ClockOut
  }
}

///|
/// 关闭摄像头时同步把最新状态拉回模型，避免旧状态残留。
fn camera_stop_with_status() -> String {
  camera_stop_host()
  camera_status_host()
}

///|
/// 依据 JS 侧返回的状态字符串映射到 CameraState 枚举。
pub fn parse_camera_state(s : String) -> CameraState {
  match s {
    "requesting" => Requesting
    "active" => Active
    "denied" => Denied
    "unsupported" => Unsupported
    "error" => Error
    _ => Idle
  }
}

///|
/// 构造水印文字：打卡类型 + 生效位置（位置备注优先，否则选中定位） + 打卡时间。
fn watermark_text(model : Model) -> String {
  let kind = checkin_kind_label(auto_checkin_kind(model))
  let loc = effective_location(model)
  let date = get_today_host()
  let time = get_now_host()
  "\{kind} | \{loc} | \{date} \{time}"
}

///|
/// 生效位置：位置备注非空优先，否则用选中的定位候选，再否则"位置未知"。
fn effective_location(model : Model) -> String {
  if model.checkin_note != "" {
    model.checkin_note
  } else if model.selected_loc >= 0 &&
    model.selected_loc < model.locations.length() {
    model.locations[model.selected_loc]
  } else {
    "位置未知"
  }
}

///|
/// 把 JS 返回的候选定位（换行分隔）拆分为非空列表。
fn split_locations(s : String) -> Array[String] {
  let out : Array[String] = []
  for raw in s.split("\n").to_array() {
    let p = raw.to_owned()
    if p != "" {
      out.push(p)
    }
  }
  out
}

///|
/// 把打卡时间同步到日历当天：上班 → 上班时间，下班 → 下班时间。
/// 仅当打卡日期属于当前显示月份才同步，返回 (新 days, 选中日)。
pub fn sync_checkin_day(
  model : Model,
  c : Checkin,
) -> (Array[@lib.DayData], Int) {
  let parts = c.date.split("-").to_array()
  if parts.length() != 3 {
    return (model.days, model.selected_day)
  }
  let y = @lib.parse_int_safe(parts[0].to_owned()).unwrap_or(0)
  let m = @lib.parse_int_safe(parts[1].to_owned()).unwrap_or(0)
  let d = @lib.parse_int_safe(parts[2].to_owned()).unwrap_or(0)
  if y != model.year || m != model.month || d < 1 || d > 31 {
    return (model.days, model.selected_day)
  }
  let days = set_checkin_time(
    model.days,
    d,
    c.time,
    c.kind == CheckinKind::ClockOut,
  )
  (days, d)
}

///|
/// 把打卡时间写入某天的上班或下班时间。
fn set_checkin_time(
  days : Array[@lib.DayData],
  day : Int,
  value : String,
  is_out : Bool,
) -> Array[@lib.DayData] {
  days.map(dd => {
    if dd.day == day {
      if is_out {
        { day: dd.day, clock_in: dd.clock_in, clock_out: value }
      } else {
        { day: dd.day, clock_in: value, clock_out: dd.clock_out }
      }
    } else {
      dd
    }
  })
}

///|
fn delete_checkin(checkins : Array[Checkin], i : Int) -> Array[Checkin] {
  let out : Array[Checkin] = []
  for idx in 0..<checkins.length() {
    if idx != i {
      out.push(checkins[idx])
    }
  }
  out
}

///|
/// 打卡类型显示名。
pub fn checkin_kind_label(kind : CheckinKind) -> String {
  match kind {
    CheckinKind::ClockIn => "上班"
    CheckinKind::ClockOut => "下班"
  }
}

///|
fn prev_month(model : Model) -> Model {
  if model.month == 1 {
    navigate_to(model, model.year - 1, 12)
  } else {
    navigate_to(model, model.year, model.month - 1)
  }
}

///|
fn next_month(model : Model) -> Model {
  if model.month == 12 {
    navigate_to(model, model.year + 1, 1)
  } else {
    navigate_to(model, model.year, model.month + 1)
  }
}

///|
/// 切到指定年月：重置天数与选中日（纯逻辑，载入由 update_with_effect 处理）。
fn navigate_to(model : Model, year : Int, month : Int) -> Model {
  { ..model, year, month, days: empty_days(), selected_day: 1 }
}

///|
/// 生成 1~31 天的空记录。
pub fn empty_days() -> Array[@lib.DayData] {
  let days : Array[@lib.DayData] = []
  for d in 1..<=31 {
    days.push({ day: d, clock_in: "", clock_out: "" })
  }
  days
}

///|
fn clamp_range(x : Int, lo : Int, hi : Int) -> Int {
  if x < lo {
    lo
  } else if x > hi {
    hi
  } else {
    x
  }
}

///|
/// 初始模型（原型：固定默认年月；持久化/模板读取作为后续接入）。
pub fn Model::new() -> Model {
  {
    loaded: true,
    year: 2026,
    month: 8,
    name: "",
    project: "",
    subject: "上海电气（昂华自动化有限公司）",
    rate: 100,
    deduction: 0,
    rest: 2.0,
    days: empty_days(),
    selected_day: 1,
    today: (0, 0, 0),
    show_rate: false,
    show_salary: false,
    open_picker: None,
    toast: None,
    show_checkin: false,
    checkin_kind: CheckinKind::ClockIn,
    checkin_note: "",
    locations: [],
    selected_loc: 0,
    checkins: [],
    selected_checkin: 0,
    camera: Idle,
  }
}
