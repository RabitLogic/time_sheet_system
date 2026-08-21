# 第 4 章：模板解析 parse.mbt

## 学习目标

- 理解 SheetJS `sheet_to_json(ws, { header: 1 })` 输出的数据结构
- 掌握 `parse_template_rows` 把二维数组还原成 `SheetData` 的流程
- 学会「容错取值」模式：默认值、可选、安全解析

## 4.1 背景：SheetJS 行数据长什么样

`bridge.js` / `default-template.js` 里存的模板数据，是 SheetJS 解析 xlsx 后得到的**二维数组 JSON**：

```json
[
  ["外包人员考勤表", null, null, null, null, null],   // 第 0 行：标题
  ["项目名称", "项目X", null, null, null, null],        // 第 1 行：项目名称
  ["主体名称", "主体Y", null, null, null, null],        // 第 2 行：主体名称
  ["工价", "100/H", null, "姓名", "李四", null],        // 第 3 行：工价 | 姓名
  ["扣款", 50, null, "实发", null, null],               // 第 4 行：扣款 | 实发
  ["序号", "日期", "上班时间", "下班时间", "工时", "价格"], // 第 5 行：表头
  [1, 46235, 0.3333, 0.9583, 13, 1300],                // 第 6 行起：数据行
  ...
]
```

模板行布局（0 起始索引）：

```
0: 标题      1: 项目名称    2: 主体名称
3: 工价|姓名  4: 扣款|实发   5: 表头
6..: 数据行（序号, 日期, 上班, 下班, 工时, 价格）
```

## 4.2 入口函数

```moonbit
pub fn parse_template_rows(rows_json : String) -> Result[SheetData, String] {
  let json = @json.parse(rows_json) catch {
    _ => return Err("不是有效的 JSON 行数据")
  }
  match json {
    Array(rows) => parse_rows(rows)
    _ => Err("模板数据格式不正确：应为二维数组")
  }
}
```

- 输入是一个 **JSON 字符串**，输出是 `Result[SheetData, String]`——`Ok(数据)` 或 `Err(错误信息)`。
- `@json.parse` 失败用 `catch` 捕获并返回 `Err`，**不抛异常**。
- 顶层必须是 `Array`，否则报格式错误。

## 4.3 逐字段解析

```moonbit
fn parse_rows(rows : Array[Json]) -> Result[SheetData, String] {
  let title = cell_str(rows, 0, 0, "外包人员考勤表")
  let project = cell_str(rows, 1, 1, "")
  let subject = cell_str(rows, 2, 1, "")
  let rate = parse_rate(cell_str(rows, 3, 1, "100/H"))
  let name = cell_str(rows, 3, 4, "员工")
  let deduction = cell_int(rows, 4, 1, 0)

  let days : Array[DayData] = []
  for day in 1..<=31 {
    let row = day + 5   // 0 起始：数据行从 6 开始
    let cin = cell_time(rows, row, 2)
    let cout = cell_time(rows, row, 3)
    match (cin, cout) {
      (Some(cin), Some(cout)) =>
        days.push({ day, clock_in: fmt_hhmm(cin), clock_out: fmt_hhmm(cout) })
      _ => days.push({ day, clock_in: "", clock_out: "" })
    }
  }
  ignore(title)
  Ok({ name, project, subject, rate, deduction, days })
}
```

- 固定位置取值：`cell_str(rows, 行, 列, 默认值)`。
- **日期固定解析 1~31 天**（模板固定 31 行），读取每行第 2、3 列（上班/下班）。
- 两个时间都有效才记为一天；否则记为 `clock_in:"" / clock_out:""`（空串 = 未上班）。
- `{ name, project, ... }` 是结构体字面量的字段简写（当变量名与字段名一致时）。

## 4.4 容错取值工具（重点模式）

```moonbit
fn cell(rows : Array[Json], row : Int, col : Int) -> Json? {
  match rows.get(row) {
    Some(Array(arr)) => arr.get(col)
    _ => None
  }
}

fn cell_str(rows, row, col, fallback : String) -> String {
  match cell(rows, row, col) {
    Some(String(s)) => s
    Some(Number(n, ..)) => num_str(n)
    _ => fallback
  }
}

fn cell_int(rows, row, col, fallback : Int) -> Int {
  match cell(rows, row, col) {
    Some(Number(n, ..)) => n.round().to_int()
    Some(String(s)) => parse_int_safe(s).unwrap_or(fallback)
    _ => fallback
  }
}

fn cell_time(rows, row, col) -> Int? {
  match cell(rows, row, col) {
    Some(Number(n, ..)) =>
      if n > 0.0 && n <= 1.0 { Some((n * 1440.0).round().to_int()) }
      else { None }
    _ => None
  }
}
```

这套小工具非常值得背下来：

- `cell` 先判断「行存在且是数组」，再取列，越界返回 `None`——**任何单元格都可能缺失**，绝不裸索引。
- `cell_str`：字符串直接用；数字转成字符串；其它（null/缺失）用默认值。
- `cell_int`：数字取整；字符串安全解析；否则默认值。
- `cell_time`：Excel 时间小数（0~1 之间）换算成分钟，`n * 1440` 后取整。超过 1（比如日期序列号）直接 `None`——这样就不会把日期误当时间。

## 4.5 工价解析

模板里工价是 `"100/H"`、`"100元/时"` 这种带后缀的字符串：

```moonbit
fn parse_rate(s : String) -> Int {
  let mut acc : String = ""
  for ch in s {
    if ch >= '0' && ch <= '9' {
      acc = acc + ch.to_string()
    } else if ch == '.' {
      break
    } else if acc.length() > 0 {
      break
    }
  }
  if acc.length() == 0 { 100 } else { parse_int_safe(acc).unwrap_or(100) }
}
```

逐字符扫描，只收数字，遇到非数字就停（跳过前面的“元”字）。解析不出来就用默认 100。

## 4.6 数字转字符串的细节

```moonbit
fn num_str(n : Double) -> String {
  if n == n.floor() {
    "\{n.to_int64()}"   // 整数去掉小数点：50.0 → "50"
  } else {
    "\{n}"
  }
}
```

避免把 `50.0` 转成 `"50.0"`——模板里一般写 `50`。

## 4.7 测试：roundtrip 往返验证

`time_sheet_system_test.mbt` 里的 `parse template rows roundtrip` 测试，构造一份与模板结构一致的行数据 JSON，解析后断言每个字段都正确还原（姓名、项目、主体、工价、扣款、31 天、第 1 天 08:00-23:00、第 2 天为空）。这种「构造输入 → 断言输出」的测试是解析层最有效的保障。

## 小结

- 模板解析 = 固定布局二维数组 + 逐字段容错取值。
- 三件套：`cell_str`（文本）/ `cell_int`（整数）/ `cell_time`（时间小数）。
- 永远给默认值，永远用 Option 处理缺失，让解析对「脏数据」健壮。

## 练习

1. 如果模板把工价写成了 `"100.5/H"`（带小数），`parse_rate` 会返回什么？为什么？（提示：遇到 `.` 就 break）
2. 假设模板少了一行（只有 30 行数据），`parse_rows` 会崩吗？为什么？
3. 给 `cell_time` 加一个测试：传入 `0.5`（12:00）应返回 `Some(720)`。
