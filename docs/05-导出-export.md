# 第 5 章：导出 export.mbt

## 学习目标

- 理解导出 JSON 载荷的结构：`sheets[].{aoa, merges, cols, zmap}`
- 掌握如何用二维数组（aoa）+ 合并单元格 + 列宽 + 数字格式还原模板布局
- 看懂数据行如何把「时间字符串」变成 Excel 的日期序列号/时间小数

## 5.1 导出载荷长什么样

`build_export_json` 的输出，是交给 SheetJS 的「半成品」：

```json
{
  "sheets": [
    {
      "name": "王旭",
      "aoa": [ [ ...二维数组... ] ],
      "merges": [ { "s": {"r":0,"c":0}, "e": {"r":0,"c":5} }, ... ],
      "cols": [ {"wch": 11}, ... ],
      "zmap": { "B7": "yyyy/m/d", "C7": "h:mm", ... }
    }
  ]
}
```

JS 端（`bridge.js`）收到后：

1. `XLSX.utils.aoa_to_sheet(aoa)` 生成工作表
2. 写入 `!merges`（合并单元格）、`!cols`（列宽）
3. 给每个单元格写 `.z`（数字格式）
4. 套用模板样式（边框/对齐/加粗）
5. `book_append_sheet` + `writeFile` 落地

## 5.2 主入口

```moonbit
pub fn build_export_json(wb : ExportWorkbook) -> String {
  let sheets : Array[Json] = []
  for sheet in wb.sheets {
    sheets.push(build_sheet_json(wb, sheet))
  }
  Json::object(Map::from_array([("sheets", Json::array(sheets))])).stringify()
}
```

遍历 `wb.sheets`（每个员工一张表），逐个转 JSON，包进 `{"sheets": [...]}`，最后 `stringify()` 序列化。

## 5.3 单张表的布局（aoa）

`build_sheet_json` 里按模板固定行号构造内容：

```moonbit
// 第 0 行：标题（合并 A1:F1）
aoa.push(cells([str("外包人员考勤表"), nullv(), nullv(), nullv(), nullv(), nullv()]))
// 第 1 行：项目名称
aoa.push(cells([str("项目名称"), str(sheet.project), ...]))
// 第 2 行：主体名称
aoa.push(cells([str("主体名称"), str(sheet.subject), ...]))
// 第 3 行：工价 | 姓名
aoa.push(cells([str("工价"), str("\{sheet.rate}/H"), nullv(), str("姓名"), str(sheet.name), nullv()]))
// 第 4 行：扣款 | 实发
aoa.push(cells([str("扣款"), num(sheet.deduction.to_double()), nullv(), str("实发"), num(net), nullv()]))
// 第 5 行：表头
aoa.push(cells([str("序号"), str("日期"), str("上班时间"), str("下班时间"), str("工时"), str("价格")]))
// 第 6 行起：每天一行
for day in 1..<=days_count {
  aoa.push(day_row_json(wb, sheet, day, rest))
}
```

这里定义了若干小工具：`str`（字符串）、`num`（数字）、`nullv`（null 空单元格）、`cells`（包成数组）。

## 5.4 数据行的关键换算

```moonbit
fn day_row_json(wb, sheet, day, rest) -> Json {
  let index = num(day.to_double())
  match sheet.record(day) {
    Some(d) =>
      match (parse_hhmm(d.clock_in), parse_hhmm(d.clock_out)) {
        (Some(cin), Some(cout)) => {
          let serial = excel_serial(wb.year, wb.month, day)   // 日期序列号
          let hours = work_hours(cin, cout, rest)             // 工时
          let price = day_price(cin, cout, sheet.rate, rest)  // 价格
          cells([
            index,
            num(serial.to_double(), repr="\{serial}"),  // B 列：日期
            num(time_fraction(cin)),                     // C 列：上班时间小数
            num(time_fraction(cout)),                    // D 列：下班时间小数
            num(hours),                                  // E 列：工时
            num(price),                                  // F 列：价格
          ])
        }
        _ => cells([index, nullv(), nullv(), nullv(), nullv(), nullv()])
      }
    None => cells([index, nullv(), nullv(), nullv(), nullv(), nullv()])
  }
}
```

**这行的换算逻辑要理解透彻**：

| 列 | 内容 | 类型 |
| -- | ---- | ---- |
| A | 序号（1..31） | 整数 |
| B | `excel_serial(y, m, d)` | Excel 日期序列号 |
| C / D | `time_fraction(分钟)` | Excel 时间小数（0~1） |
| E | `work_hours(...)` | 小时数 |
| F | `day_price(...)` | 金额 |

> `num(serial.to_double(), repr="\{serial}")` 里的 `repr` 指定 JSON 数字的**原始文本表示**，保证序列号输出为整数文本（`46235` 而不是 `46235.0`）。这是 MoonBit `Json::number` 的细节：`Json::number(n, repr=...)`。

## 5.5 合并单元格（merges）

```moonbit
let merges : Array[Json] = [
  merge_json(0, 0, 0, 5),   // 标题合并 A1:F1
  merge_json(1, 1, 1, 5),   // 项目名称值合并 B2:F2
  merge_json(2, 1, 2, 5),   // 主体名称值合并 B3:F3
  merge_json(3, 1, 3, 2),   // 工价值合并 B4:C4
  merge_json(3, 4, 3, 5),   // 姓名值合并 E4:F4
  merge_json(4, 1, 4, 2),   // 扣款值合并 B5:C5
  merge_json(4, 4, 4, 5),   // 实发值合并 E5:F5
]
```

`merge_json(r1,c1,r2,c2)` 生成 `{"s":{r,c},"e":{r,c}}` 的矩形合并描述，和 SheetJS 的 `!merges` 格式一一对应。

## 5.6 列宽（cols）

```moonbit
let cols : Array[Json] = [
  wch(11.0),  // A 序号
  wch(12.2),  // B 日期
  wch(14.0),  // C 上班
  wch(16.0),  // D 下班
  wch(15.1),  // E 工时
  wch(18.1),  // F 价格
]
```

`wch` 即「字符宽度」，让导出表格列宽与模板接近。

## 5.7 数字格式（zmap）

```moonbit
let zmap : Array[(String, String)] = []
for day in 1..<=days_count {
  let row = day + 6
  if sheet.record(day) is Some(_) {
    zmap.push(("\{col_letter(2)}\{row}", "yyyy/m/d"))  // B 列日期格式
    zmap.push(("\{col_letter(3)}\{row}", "h:mm"))       // C 列时间
    zmap.push(("\{col_letter(4)}\{row}", "h:mm"))       // D 列时间
    zmap.push(("\{col_letter(5)}\{row}", "0.0"))        // E 列工时
    zmap.push(("\{col_letter(6)}\{row}", "#,##0"))      // F 列价格
  }
}
```

- 只有**当天有记录**才写格式（避免给空单元格设格式）。
- `col_letter(2)` 返回 `"B"`，组合成单元格地址如 `"B7"`、`"C7"`。
- 数字格式字符串直接是 Excel 语法：`yyyy/m/d`（日期）、`h:mm`（时间）、`0.0`（一位小数）、`#,##0`（千分位整数）。

## 5.8 一张表的完整 JSON 组装

```moonbit
Json::object(
  Map::from_array([
    ("name", Json::string(sheet.name)),
    ("aoa", Json::array(aoa)),
    ("merges", Json::array(merges)),
    ("cols", Json::array(cols)),
    ("zmap", Json::object(Map::from_iter(zmap.map(kv => (kv.0, Json::string(kv.1))).iter()))),
  ]),
)
```

## 5.9 测试要点

`build export json` 测试断言：输出以 `{` 开头、包含 `"sheets"` / `"aoa"` / `"merges"` / `"zmap"` 键、包含员工名 `"张三"`、工价 `"100/H"`、日期序列号 `46235`、金额 `800` 和 `600`。这种「关键 token 检查」虽然不如全量快照严格，但轻量、不易被琐碎变化干扰。

## 小结

- 导出层把 `ExportWorkbook` 变成 SheetJS 能直接消费的 JSON。
- 4 个核心概念：`aoa`（数据）、`merges`（合并）、`cols`（列宽）、`zmap`（格式）。
- 关键换算：日期 → 序列号，时间 → 一天的小数。

## 练习

1. 若要导出时把工价列从 `#,##0` 改成保留两位小数 `#,##0.00`，应该改哪一行？
2. `merge_json(0, 0, 0, 5)` 合并的是哪几个单元格？把 6 个合并描述翻译成 Excel 的 A1:F1 这种写法。
3. 试着把 `col_letter` 改成通用的 A–Z 映射（支持 26 列），想想现有实现为什么只写了 A–F。
