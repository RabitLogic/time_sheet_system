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
}

///|
/// 白班 / 夜班（下班早于上班视为夜班跨天）。
pub(all) enum ShiftType {
  Day
  Night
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
