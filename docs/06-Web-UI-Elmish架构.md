# 第 6 章：Web UI：Elmish 架构

> 本章精读 `web/main/` 下的 UI 文件，理解 Rabbita 的 **Elmish（MVU）单向数据流**。

## 学习目标

- 掌握 Elmish 架构：`Model`（状态）→ `view`（渲染）→ `Msg`（事件）→ `update`（更新）→ 新 `Model`
- 看懂 `Msg` / `Model` 的定义与用法
- 理解「消息 → 状态更新 → 自动持久化」的完整链路
- 认识 `using` 包级共享声明

## 6.1 Elmish 是什么

Rabbita 采用类似 Elm / Redux 的单向数据流：

```mermaid
flowchart LR
    M[Model 状态] -->|view 渲染| H[Html 界面]
    H -->|用户操作触发| M2[Msg 消息]
    M2 -->|update 处理| M3[新 Model]
    M3 --> M
```

- **Model**：唯一的不可变状态（一个 struct）。
- **view(model, emit)**：纯函数，根据状态生成界面。
- **Msg**：描述「发生了什么」的枚举。
- **update(model, msg, emit)**：纯函数，旧状态 + 消息 → 新状态（+ 命令）。

好处：所有状态变化都集中在一个函数里，逻辑清晰、可测试、可调试。

入口在 `main.mbt`：

```moonbit
#cfg(target="js")
fn main {
  @rabbita.elmish(model=initial_model(), view~, update~).mount("app")
}
```

## 6.2 Msg：所有可能的事件

`types.mbt` 里的 `Msg` 枚举，列举了应用的全部用户动作：

```moonbit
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
```

- `SetXxx(String)`：表单输入（字符串是输入框的原始文本）。
- `SetDayIn(day, s)`：设置第 day 天的上班时间。
- `OpenPicker(day, is_out)` / `PickTime(day, is_out, t)`：时间选择弹窗。
- `SelectDay`：点击日历某天。
- `PrevMonth` / `NextMonth`：翻月。
- `ToggleSalary` / `ToggleRate`：显示/隐藏薪资、工价（隐私眼睛）。

## 6.3 Model：完整状态

```moonbit
struct Model {
  loaded : Bool            // 模板是否加载成功
  year : Int
  month : Int
  name : String
  project : String
  subject : String
  rate : Int
  deduction : Int
  rest : Double
  days : Array[@lib.DayData]   // 31 天的输入
  status : String          // toast 提示文字
  open_picker : TimePicker?    // 正在打开的弹窗（None = 关闭）
  selected_day : Int       // 日历选中的日
  show_salary : Bool       // 是否显示薪资
  show_rate : Bool         // 是否显示工价
} derive(Eq)
```

外加两个辅助类型：

```moonbit
struct TimePicker { day : Int; is_out : Bool } derive(Eq)

enum ShiftType { Day; Night }
```

> `open_picker : TimePicker?` 用 `Option` 表示「有没有打开弹窗」——`None` 关闭、`Some(...)` 打开。这是表达「可有可无状态」的典型写法。

## 6.4 prelude：包级共享的 using

`prelude.mbt` 是新手容易懵的点：

```moonbit
using @rabbita {type Cmd, type Emit, type Html, none}
using @html {button, div, input, label, nothing, p, span, strong}
```

- `using` 是 MoonBit 的**包级作用域**声明：整个包只需要（也只能）声明一次。
- 声明后，包内其它文件就能直接写 `div(...)`、`button(...)`、`span(...)`，不用每个文件都 `@html.div(...)`。
- 所以**其它 UI 文件里不要再重复写 `using`**，否则报错。

## 6.5 view：纯函数渲染

`view.mbt` 是视图根：

```moonbit
fn view(model : Model, emit : Emit[Msg]) -> Html {
  div(class="app") <| [
    topbar(emit),
    if model.loaded {
      editor_section(emit, model)
    } else {
      hint_section()
    },
    status_toast(model),
    time_picker_popup(emit, model),
  ]
}
```

- `<|` 是函数式管道符，`div(...) <| [ ... ]` 等价于 `div(class="app", [...])`——把数组「喂」给 div 的最后一个参数。
- 顶部是 `topbar`（标题 + 导出按钮）；主体是 `editor_section`；底部是 toast 与时间选择弹窗。

`editor_section` 组合出主编辑区：

```moonbit
fn editor_section(emit, model) -> Html {
  let today = parse_today(get_today())   // 通过 FFI 拿今天日期
  div(class="editor") <| [
    info_bar(emit, model),      // 信息栏：姓名/项目/工价…
    calendar_section(emit, model, today),  // 日历
    day_detail(emit, model),    // 选中日期详情
    shift_legend(),             // 白/夜班图例
    summary_line(emit, model),  // 汇总行
  ]
}
```

> `get_today()` 是 `ffi.mbt` 里的 `extern "js"`，返回今天的 `YYYY-MM-DD`，用于日历高亮「今天」。

## 6.6 事件绑定：emit

任何用户交互都要转化成 `Msg`。看 `daydetail.mbt` 的时间输入框：

```moonbit
fn time_field(emit, label_text, value, mk, open) -> Html {
  div(class="day-field") <| [
    span(class="day-field-label", "\{label_text}"),
    div(class="time-control") <| [
      input(class="time", value~, placeholder="HH:MM", on_input=emit.map(mk)),
      button(class="time-pick", on_click=emit(open), "🕒"),
    ],
  ]
}
```

- `on_input=emit.map(mk)`：输入时把 `mk`（一个 `String -> Msg` 的构造器，如 `s => SetDayIn(day, s)`）包进 `emit`，于是输入框的每次输入都变成一条 `Msg`。
- `on_click=emit(open)`：点击时发出 `Msg`。
- 界面**只发消息、不改状态**，状态更新统一由 `update` 完成——这是单向数据流的核心。

## 6.7 update：一切状态变化的家

`update.mbt` 用一个大 `match` 把消息映射到新状态：

```moonbit
fn update(model : Model, msg : Msg, emit : Emit[Msg]) -> (Model, Cmd) {
  let (m, cmd) = match msg {
    Export => export_action(model)
    SetName(s) => ({ ..model, name: s }, none)
    SetRate(s) =>
      ({ ..model, rate: @lib.parse_int_safe(s).unwrap_or(model.rate) }, none)
    SetRest(s) =>
      ({ ..model, rest: @lib.parse_rest_hours(s).unwrap_or(model.rest) }, none)
    SetYear(s) =>
      navigate_to(model, @lib.parse_int_safe(s).unwrap_or(model.year), model.month)
    ...
    SetDayIn(day, s) =>
      ({ ..model, days: set_day(model.days, day, s, false) }, none)
    ...
    PrevMonth =>
      if model.month == 1 {
        navigate_to(model, model.year - 1, 12)
      } else {
        navigate_to(model, model.year, model.month - 1)
      }
    ...
  }
  ...
}
```

- `{ ..model, name: s }` 是**结构体更新语法**：基于旧 model，只改 `name`，其余字段保持不变。
- `SetRate` 输入的是字符串，用 `@lib.parse_int_safe` 解析，失败就保留原值——**输入永远不破坏状态**。
- 年份/月份/翻月走 `navigate_to`（先保存当前月，再载入目标月，见第 6.9 节）。
- 返回 `(Model, Cmd)`：新状态 + 副作用命令（如延迟、导出）。

`update` 尾部还有两件自动做的事：

```moonbit
  // 数据变更后自动持久化当前月份
  match msg {
    SetName(_) | SetProject(_) | SetSubject(_) | SetRate(_) | SetRest(_)
    | SetDayIn(_, _) | SetDayOut(_, _) | PickTime(_, _, _) | ClearDay(_) =>
      save_current(m)
    _ => ()
  }
  // 状态提示（toast）3 秒后自动消失
  if model.status != m.status && m.status != "" {
    let delayed = @cmd.delay(emit(ClearStatus), 3000)
    (m, @cmd.batch([cmd, delayed]))
  } else {
    (m, cmd)
  }
```

- **改数据 → 自动存 localStorage**：凡是「数据类」消息，update 后立刻 `save_current(m)`。
- **toast 自动消失**：状态文字变化时，发出一个 3 秒后触发 `ClearStatus` 的延迟命令。

## 6.8 更新 days 的辅助函数

```moonbit
fn set_day(days, day, value, is_out) -> Array[@lib.DayData] {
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

fn clear_day(days, day) -> Array[@lib.DayData] {
  days.map(d => {
    if d.day == day { { day: d.day, clock_in: "", clock_out: "" } } else { d }
  })
}
```

用 `map` 返回**新数组**而不是原地改，保持不可变风格。

## 6.9 月度持久化：navigate_to / save_current / load_month_data

`persist.mbt` 负责把每个月的数据存成 JSON 写进 localStorage（键 `tss_month_<年>_<月>`）：

```moonbit
fn save_current(model : Model) -> Unit {
  if model.loaded {
    save_month(model.year, model.month, model_to_json(model))
  }
}

fn load_month_data(model : Model, year : Int, month : Int) -> Model {
  let saved = load_month(year, month)
  match json_to_model(saved) {
    Some((name, project, subject, rate, deduction, rest, days)) =>
      { ..model, year, month, name, project, subject, rate, deduction, rest, days }
    None => { ..model, year, month, days: empty_days() }
  }
}

fn navigate_to(model : Model, year : Int, month : Int) -> (Model, Cmd) {
  save_current(model)                    // 1. 先保存当前月
  let m = load_month_data(model, year, month)  // 2. 载入目标月
  ({ ..m, year, month, selected_day: 1 }, none)
}
```

- `model_to_json`：只序列化「有记录的日子」+ 各配置字段。
- `json_to_model`：解析失败返回 `None`（比如从来没存过），此时用空的 31 天。
- `navigate_to` 的「先存后取」保证了切月不丢数据。

> `save_month` / `load_month` 是 `ffi.mbt` 里的 `extern "js"`，直接操作 `globalThis.localStorage`。

## 6.10 导出动作

`actions.mbt`：

```moonbit
fn export_action(model : Model) -> (Model, Cmd) {
  let sheet : @lib.SheetData = { name, project, subject, rate, deduction, days: model.days }
  let wb : @lib.ExportWorkbook = { title: "外包人员考勤表", year, month, rest_hours: model.rest, sheets: [sheet] }
  let payload = @lib.build_export_json(wb)
  let filename = "\{model.year}年\{model.month}月外包人员工时.xlsx"
  let cmd = @cmd.custom_cmd(_ => export_xlsx(payload, filename))
  ({ ..model, status: "已导出：\{filename}" }, cmd)
}
```

- 把 `Model` 转成纯逻辑层的 `SheetData` / `ExportWorkbook`。
- `@cmd.custom_cmd(_ => export_xlsx(...))`：副作用命令，调用 FFI 交给 JS 端真正导出。
- 同时更新 `status` 显示 toast。

## 小结

- Elmish 单向数据流：`Model → view → Msg → update → 新 Model`。
- 界面只 `emit(Msg)`，一切状态变更集中在 `update`。
- `{ ..model, field: v }` 是优雅的不可变更新。
- 数据变更自动持久化；切月「先存后取」。
- 隐私：`show_salary` / `show_rate` 控制金额是否显示。

## 练习

1. 给 `Msg` 加一个 `ResetMonth`，在 `update` 里实现「清空当月所有记录」（提示：`days = empty_days()`，并触发 `save_current`）。
2. 在 `view.mbt` 的 `topbar` 里加一个按钮发 `ResetMonth`。
3. 读 `persist.mbt` 的 `model_to_json`，说出为什么它只存有记录的日子而不是全部 31 天。
