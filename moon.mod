// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "RabitLogic/time_sheet_system"

version = "0.1.0"

readme = "README.mbt.md"

repository = ""

license = "Apache-2.0"

keywords = [ ]

preferred_target = "js"

description = "外包人员工时记录系统 - 基于 MoonBit + Rabbita 的 Web 应用，借助前端生态解析与生成 Excel。"

import {
  "moonbit-community/rabbita@0.14.2",
  "wzzc-dev/moui@0.1.9",
  "wzzc-dev/moui_web_renderer@0.1.9",
  "wzzc-dev/moui_skia_renderer@0.1.9",
}
