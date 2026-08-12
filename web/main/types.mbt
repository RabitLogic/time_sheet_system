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
  ClearStatus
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
/// 白班 / 夜班（下班早于上班视为夜班跨天）。
enum ShiftType {
  Day
  Night
}
