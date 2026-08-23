///|
/// 消息、模型与枚举类型定义。

///|
enum Msg {
  Export
  SetName(String)
  SetProject(String)
  SetSubject(String)
  SetRate(String)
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
  ToggleTheme
  ClearStatus
  OpenCheckin
  CloseCheckin
  TakeCheckin
  CheckinResult(String)
  CheckinCancel
  SelectCheckin(Int)
  DeleteCheckin(Int)
  SaveCheckinPhoto
  SaveCheckinToGallery
  ShareCheckinPhoto
  CheckinSavedToGallery(Bool)
  CheckinShared(Bool)
  SetCheckinNote(String)
  EditCheckin(Int)
  SetEditDate(String)
  SetEditTime(String)
  SetEditAddr(String)
  SaveCheckinEdit
  CancelCheckinEdit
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
  dark : Bool
  checkins : Array[Checkin]
  show_checkin : Bool
  show_cam : Bool
  selected_checkin : Int
  checkin_note : String
  edit_checkin : Bool
  edit_date : String
  edit_time : String
  edit_addr : String
} derive(Eq)

///|
/// 正在打开的时间选择弹窗（哪一天、上班还是下班）。
struct TimePicker {
  day : Int
  is_out : Bool
} derive(Eq)

///|
/// 白班 / 夜班（下班早于上班视为夜班跨天）。
enum ShiftType {
  Day
  Night
}

///|
/// 一条水印打卡记录：带时间/位置水印的照片 + 拍摄时的定位信息。
struct Checkin {
  date : String // 打卡日期 YYYY-MM-DD
  time : String // 打卡时间 YYYY-MM-DD HH:MM:SS
  lat : String // 纬度（未知为空）
  lng : String // 经度（未知为空）
  addr : String // 反地理编码地址（尽力而为，可能为空）
  photo : String // 已加水的 JPEG dataURL
} derive(Eq)
