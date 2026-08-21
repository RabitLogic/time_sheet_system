///|
/// 包内共享的名称绑定。
/// 注意：MoonBit 的 using 为包级作用域，整个包只需（也只能）声明一次，
/// 本文件集中声明后，包内其它文件可直接使用 div/span/button、Emit/Cmd/Html 等。

///|
using @rabbita {type Cmd, type Emit, type Html, none}

///|
using @html {button, div, img, input, label, nothing, p, span, strong}
