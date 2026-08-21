# web_moui — 使用 MoUI 重构工时系统的原型

> 目标：验证能否用 **MoUI**（`wzzc-dev/moui`，MoonBit 官方生态的声明式 GUI 框架，
> Model/Msg/update/view，canvas 渲染）重构本工时系统。**不动现有生产 App**（`web/main`
> 仍为 Rabbita + Vite + DOM），本目录为**增量实验包**。

## 与 Rabbita 版的差异

| 维度 | 生产版 `web/main` | 本原型 `web_moui` |
|------|-------------------|-------------------|
| UI 框架 | Rabbita（Elmish，DOM） | MoUI（声明式 widget，canvas） |
| 目标 | js（Vite + @rabbita/vite） | wasm-gc（Web + WebGPU）、native（Skia） |
| 计算逻辑 | `@lib`（根包） | **同一个 `@lib`，完全复用** |
| 测试 | 需浏览器 | 无头运行时 `draw_commands()` 即可断言渲染 |
| 持久化/导出/相机 | localStorage + SheetJS + Capacitor/Electron | 暂未接入（见下文） |

## 结构

```
web_moui/
  app/          # 共享应用包：Model/Msg/update/view/program（平台中立）
    types.mbt   # Model、Msg
    update.mbt  # update 纯函数（复用 @lib 计算）+ 初始模型
    format.mbt  # 格式化 / 日数据读取辅助
    view.mbt    # MoUI 声明式 UI：标题栏/信息栏/日历/当日详情/汇总
    program.mbt # Program::simple
    app_test.mbt # 纯逻辑测试 + 无头运行时渲染断言
  web_wasm/     # Web 入口（wasm-gc + WebGPU 画布）
    main.mbt / index.html / moon.pkg
  native_skia/  # Linux 桌面入口（Skia 光栅化）
    main.mbt / moon.pkg
```

## 构建与运行

```sh
# 1) 测试共享应用包（纯逻辑 + 无头渲染断言，无需浏览器）
moon test web_moui/app --target native

# 2) Web（需要支持 WebGPU + wasm-gc 的浏览器，如新版 Chrome/Edge）
moon build web_moui/web_wasm --target wasm-gc
python3 -m http.server 8080 --bind 127.0.0.1   # 从仓库根目录起静态服务
# 打开 http://127.0.0.1:8080/web_moui/web_wasm/index.html

# 3) Linux 桌面（需要 Skia 原生预编译，moui_skia_renderer 会自动构建）
moon build web_moui/native_skia --target native
moon run  web_moui/native_skia --target native
```

## 已实现（核心编辑器）

- 信息栏：姓名/项目/主体/工价/休息/扣款/年份/月份 输入
- 日历：7 列网格（周一开头）、选中高亮、有数据圆点、翻月（跨年）
- 当日详情：上下班输入、工时/价格实时计算、清除当天
- 汇总行：总价格 / 扣款 / 实发
- 复用 `@lib`：`parse_hhmm` / `work_hours` / `day_price` / `weekday` /
  `days_in_month` / `parse_int_safe` / `parse_rest_hours`

## 尚未接入（后续方向）

- 月度持久化（localStorage，需在 web 入口 host imports 中提供 `moui_timesheet`
  模块，或经 MoUI services/Effect 封装）
- 模板/导入导出（SheetJS 属 JS 生态，MoUI 的 wasm-gc 路径需 FFI 桥）
- 水印打卡（相机/相册/分享依赖浏览器媒体 API 与原生插件，与 canvas 渲染体系不同）
- 响应式布局（MoUI 有 `responsive_grid`/断点，可按需接入）

## 备注

- MoUI 的 Web 路径是 **wasm-gc + WebGPU**（无 JS-target 回退）；桌面是 native + Skia。
  这与现有 `js + Vite + DOM` 栈完全不同，因此**只能作为并行原型**，不能 1:1 替换
  生产 App 而不丢失 SheetJS/Capacitor/Electron/相机等集成。
- 无头测试是 MoUI 相对 DOM 框架的一大优势：`@runtime.new_program_with_dimensions`
  + `draw_commands()` 可脱离浏览器断言渲染输出（见 `app_test.mbt`）。
