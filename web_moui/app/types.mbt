///|
/// MoUI 重构原型：模型与消息。
/// 结构与 Rabbita 版一致，计算复用根包 @lib（平台中立、已有测试）。

///|
/// 月度工时编辑状态。
pub struct Model {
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
  selected_day : Int
  today : (Int, Int, Int)
  show_rate : Bool
  show_salary : Bool
  open_picker : TimePicker?
  toast : String?
  show_checkin : Bool
  checkin_kind : CheckinKind
  checkin_note : String
  locations : Array[String]
  selected_loc : Int
  checkins : Array[Checkin]
  selected_checkin : Int
  camera : CameraState
} derive(Eq)

///|
/// 所有用户动作。
pub(all) enum Msg {
  SetName(String)
  SetProject(String)
  SetSubject(String)
  SetRate(String)
  SetRest(String)
  SetDeduction(String)
  SetYear(String)
  SetMonth(String)
  SetDayIn(Int, String)
  SetDayOut(Int, String)
  SelectDay(Int)
  PrevMonth
  NextMonth
  ClearDay(Int)
  CopyPrevDay(Int)
  ToggleRate
  ToggleSalary
  OpenPicker(Int, Bool)
  ClosePicker
  PickTime(Int, Bool, String)
  ShowToast(String)
  DismissToast
  OpenCheckin
  CloseCheckin
  SetCheckinKind(CheckinKind)
  SetCheckinNote(String)
  SelectLoc(Int)
  TakeCheckin
  DeleteCheckin(Int)
  SelectCheckin(Int)
  /// 请求打开本机摄像头（wasm-gc 侧 host import，启动实时预览）。
  RequestCamera
  /// 关闭摄像头预览（释放 stream）。
  StopCamera
  /// 切换前后摄像头（仅在 Active 时有效）。
  FlipCamera
  /// 触发拍照：JS 侧抓取视频当前帧 → 加水印 → 回调 CameraCaptured(dataURL)。
  CapturePhoto
  /// 摄像头抓拍完成（含水印的 JPEG dataURL）。
  CameraCaptured(String)
  /// 摄像头失败 / 权限拒绝等错误信息。
  CameraFailed(String)
  /// 主动清除当前抓拍的预览图。
  ClearPhoto
}

///|
/// 白班 / 夜班（下班早于上班视为夜班跨天）。
pub(all) enum ShiftType {
  Day
  Night
} derive(Eq, Debug)

///|
/// 打卡类型：上班 / 下班。
pub(all) enum CheckinKind {
  ClockIn
  ClockOut
} derive(Eq, Debug)

///|
/// 摄像头状态：相机权限与实时流的生命周期。
pub(all) enum CameraState {
  Idle
  Requesting
  Active
  Denied
  Unsupported
  Error
} derive(Eq, Debug)

///|
/// 打卡记录：类型 + 日期 + 时间 + 位置备注 + 拍照水印照片（dataURL）。
pub(all) struct Checkin {
  kind : CheckinKind
  date : String
  time : String
  note : String
  photo : String
} derive(Eq, Debug)

///|
/// 月度统计：出勤天数、总工时、总价格、白/夜班天数。
pub(all) struct MonthStats {
  worked_days : Int
  total_hours : Double
  total_price : Double
  day_shift : Int
  night_shift : Int
} derive(Eq, Debug)

///|
/// 时间选择弹窗状态（选中日 + 上/下班）。
pub(all) struct TimePicker {
  day : Int
  is_out : Bool
} derive(Eq, Debug)
