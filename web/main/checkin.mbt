///|
/// 水印打卡：拍照（本机相机）+ 定位 + 时间水印。
/// 包含打卡弹窗视图、拍照/保存/删除动作，以及打卡记录的持久化。

///|
/// 打卡弹窗：预览当前照片、位置备注、拍照/保存按钮、本月记录列表。
/// 相机作为居中卡片由 JS 注入，避免打断 Rabbit 的视频/位置交互。
fn checkin_modal(emit : Emit[Msg], model : Model) -> Html {
  if model.show_checkin {
    div(class="checkin-root") <| [
      div(class="checkin-overlay", on_click=emit(CloseCheckin), nothing),
      div(class="checkin-panel") <| [
        // 相机插槽固定为面板首个节点（不随 show_cam 重建），
        // 否则重渲染会移除 JS 已挂入的相机卡片，导致「点击拍照没有相机界面」。
        div(class="checkin-cam-slot", nothing),
        if model.show_cam {
          // 拍照中：只显示相机（JS 挂入插槽，含独立标题/关闭），避免弹窗内容堆叠
          nothing
        } else {
          div(class="checkin-body") <| [
            checkin_head(emit),
            checkin_preview(model),
            checkin_note_field(emit, model),
            checkin_actions(emit, model),
            checkin_edit(emit, model),
            checkin_list(emit, model),
          ]
        },
      ],
    ]
  } else {
    nothing
  }
}

///|
fn checkin_head(emit : Emit[Msg]) -> Html {
  div(class="checkin-head") <| [
    strong("📷 水印打卡"),
    button(class="checkin-close", on_click=emit(CloseCheckin), "✕"),
  ]
}

///|
/// 打卡角标：统一为「打卡」。
fn kind_badge() -> Html {
  span(class="badge day", "打卡")
}

///|
/// 预览选中的打卡照片（水印已烧录在图片里）及时间/位置信息。
fn checkin_preview(model : Model) -> Html {
  if model.checkins.length() > 0 {
    let c = model.checkins[safe_idx(
        model.checkins.length(),
        model.selected_checkin,
      )]
    div(class="checkin-preview") <| [
      img(class="checkin-photo", src=c.photo, alt=c.time, loading="lazy"),
      div(class="checkin-meta") <| [
        div(class="checkin-meta-line") <| [
          kind_badge(),
          strong(c.time),
        ],
        span(checkin_loc_text(c)),
      ],
    ]
  } else {
    div(class="checkin-empty") <| [
      span(class="checkin-empty-icon", "📷"),
      p(
        "还没有打卡记录。点击下方「拍照打卡」调用本机相机，照片会自动加上时间与位置水印。",
      ),
    ]
  }
}

///|
/// 位置备注：定位失败或需要补充说明时，作为水印位置文字。
fn checkin_note_field(emit : Emit[Msg], model : Model) -> Html {
  div(class="checkin-note") <| [
    span(class="checkin-note-label", "位置备注"),
    input(
      class="checkin-note-input",
      value=model.checkin_note,
      placeholder="定位失败时作为水印位置，如：3 号车间",
      on_input=emit.map(s => SetCheckinNote(s)),
    ),
  ]
}

///|
fn checkin_actions(emit : Emit[Msg], model : Model) -> Html {
  let has = model.checkins.length() > 0
  div(class="checkin-actions") <| [
    button(class="btn checkin-take", on_click=emit(TakeCheckin), "📷 打卡"),
    div(class="checkin-actions-row") <| [
      button(
        class="btn checkin-sub",
        on_click=emit(SaveCheckinPhoto),
        disabled=!has,
        "💾 下载",
      ),
      button(
        class="btn checkin-sub",
        on_click=emit(SaveCheckinToGallery),
        disabled=!has,
        "📥 存相册",
      ),
      button(
        class="btn checkin-sub",
        on_click=emit(ShareCheckinPhoto),
        disabled=!has,
        "📤 分享",
      ),
    ],
  ]
}

///|
/// 本月打卡记录列表（新记录在前），点击缩略图选中、垃圾桶删除。
fn checkin_list(emit : Emit[Msg], model : Model) -> Html {
  if model.checkins.length() == 0 {
    nothing
  } else {
    let items : Array[Html] = []
    for i in 0..<model.checkins.length() {
      items.push(checkin_item(emit, model, i))
    }
    div(class="checkin-list", items)
  }
}

///|
fn checkin_item(emit : Emit[Msg], model : Model, i : Int) -> Html {
  let c = model.checkins[i]
  let cls = if i == safe_idx(model.checkins.length(), model.selected_checkin) {
    "checkin-item selected"
  } else {
    "checkin-item"
  }
  div(class=cls) <| [
    div(class="checkin-thumb", on_click=emit(SelectCheckin(i))) <| [
      img(class="checkin-thumb-img", src=c.photo, alt=c.time, loading="lazy"),
    ],
    div(class="checkin-item-info") <| [
      div(class="checkin-item-line") <| [
        kind_badge(),
        strong(c.time),
      ],
      span(checkin_loc_text(c)),
    ],
    div(class="checkin-item-actions") <| [
      button(class="checkin-edit-btn", on_click=emit(EditCheckin(i)), "✏️"),
      button(class="checkin-del", on_click=emit(DeleteCheckin(i)), "🗑"),
    ],
  ]
}

///|
/// 打卡位置显示文字：显示位置名称；无名称时显示"位置未知"（不展示经纬度）。
fn checkin_loc_text(c : Checkin) -> String {
  if c.addr != "" {
    c.addr
  } else {
    "位置未知"
  }
}

///|
/// 编辑打卡时间/地点（日期 + 时间 + 位置名称），保存后更新记录。
fn checkin_edit(emit : Emit[Msg], model : Model) -> Html {
  if model.edit_checkin {
    div(class="checkin-edit") <| [
      div(class="checkin-edit-title") <| [
        strong("✏️ 编辑打卡"),
        button(class="checkin-close", on_click=emit(CancelCheckinEdit), "✕"),
      ],
      div(class="checkin-field") <| [
        span(class="checkin-note-label", "日期"),
        input(
          class="checkin-note-input",
          value=model.edit_date,
          placeholder="YYYY-MM-DD",
          on_input=emit.map(s => SetEditDate(s)),
        ),
      ],
      div(class="checkin-field") <| [
        span(class="checkin-note-label", "时间"),
        input(
          class="checkin-note-input",
          value=model.edit_time,
          placeholder="HH:MM:SS",
          on_input=emit.map(s => SetEditTime(s)),
        ),
      ],
      div(class="checkin-field") <| [
        span(class="checkin-note-label", "位置"),
        input(
          class="checkin-note-input",
          value=model.edit_addr,
          placeholder="位置名称",
          on_input=emit.map(s => SetEditAddr(s)),
        ),
      ],
      div(class="checkin-actions-row") <| [
        button(
          class="btn checkin-sub",
          on_click=emit(CancelCheckinEdit),
          "取消",
        ),
        button(
          class="btn checkin-sub",
          on_click=emit(SaveCheckinEdit),
          "保存",
        ),
      ],
    ]
  } else {
    nothing
  }
}

///|
/// 开始编辑第 i 条打卡记录（预填当前时间/地点到编辑框）。
fn edit_checkin_action(model : Model, i : Int) -> (Model, Cmd) {
  if model.checkins.length() == 0 {
    return ({ ..model, edit_checkin: false }, none)
  }
  let idx = safe_idx(model.checkins.length(), i)
  let c = model.checkins[idx]
  (
    {
      ..model,
      selected_checkin: idx,
      edit_checkin: true,
      edit_date: c.date,
      edit_time: if c.time.length() >= 19 {
        c.time[11:19].to_owned()
      } else {
        c.time
      },
      edit_addr: c.addr,
    },
    none,
  )
}

///|
/// 保存打卡时间/地点编辑：更新选中记录的时间与地点并持久化。
fn save_checkin_edit_action(model : Model) -> (Model, Cmd) {
  if model.checkins.length() == 0 {
    return ({ ..model, edit_checkin: false }, none)
  }
  let i = safe_idx(model.checkins.length(), model.selected_checkin)
  let c = model.checkins[i]
  let new_date = if model.edit_date != "" { model.edit_date } else { c.date }
  let new_time = if model.edit_time.length() >= 5 {
    new_date + " " + model.edit_time
  } else {
    c.time
  }
  let checkins : Array[Checkin] = []
  for idx in 0..<model.checkins.length() {
    if idx == i {
      checkins.push({
        date: new_date,
        time: new_time,
        lat: c.lat,
        lng: c.lng,
        addr: model.edit_addr,
        photo: c.photo,
      })
    } else {
      checkins.push(model.checkins[idx])
    }
  }
  save_checkins(model.year, model.month, checkins_to_json(checkins))
  (
    {
      ..model,
      checkins,
      edit_checkin: false,
      status: "已更新打卡时间/地点",
    },
    none,
  )
}

///|
/// 防越界的选中下标。
fn safe_idx(len : Int, i : Int) -> Int {
  if len <= 0 {
    0
  } else if i < 0 {
    0
  } else if i >= len {
    len - 1
  } else {
    i
  }
}

///|
/// 拍照打卡动作：调用 JS 桥打开相机（前后摄像头可切换），完成后把结果送回 Elmish 更新循环。
fn take_checkin_action(model : Model, emit : Emit[Msg]) -> (Model, Cmd) {
  let cmd = @cmd.custom_cmd(scheduler => {
    take_checkin(
      model.subject,
      model.checkin_note,
      "打卡",
      payload => scheduler.add(emit(CheckinResult(payload))),
      () => scheduler.add(emit(CheckinCancel)),
    )
  })
  // 不改变 status（避免 3 秒 toast 定时器触发重渲染）；拍照中只显示相机
  ({ ..model, show_cam: true }, cmd)
}

///|
/// 收到相机回调：解析 JSON，插入记录（新记录在前）并持久化。
fn add_checkin(model : Model, json : String) -> (Model, Cmd) {
  match parse_checkin(json) {
    Some(c) => {
      let checkins : Array[Checkin] = [c]
      for old in model.checkins {
        checkins.push(old)
      }
      let selected_day = checkin_selected_day(model, c)
      save_checkins(model.year, model.month, checkins_to_json(checkins))
      save_current(model)
      (
        {
          ..model,
          checkins,
          selected_day,
          selected_checkin: 0,
          show_checkin: true,
          show_cam: false,
          status: "打卡成功",
        },
        none,
      )
    }
    None => ({ ..model, status: "打卡失败，请重试" }, none)
  }
}

///|
/// 若打卡日期属于当前显示的月份，返回该日用于高亮；否则保持原选中日。
fn checkin_selected_day(model : Model, c : Checkin) -> Int {
  let parts = c.date.split("-").to_array()
  if parts.length() != 3 {
    return model.selected_day
  }
  let y = @lib.parse_int_safe(parts[0].to_owned()).unwrap_or(0)
  let m = @lib.parse_int_safe(parts[1].to_owned()).unwrap_or(0)
  let d = @lib.parse_int_safe(parts[2].to_owned()).unwrap_or(0)
  if y == model.year && m == model.month && d >= 1 && d <= 31 {
    d
  } else {
    model.selected_day
  }
}

///|
fn delete_checkin_action(model : Model, i : Int) -> (Model, Cmd) {
  let checkins : Array[Checkin] = []
  for idx in 0..<model.checkins.length() {
    if idx != i {
      checkins.push(model.checkins[idx])
    }
  }
  save_checkins(model.year, model.month, checkins_to_json(checkins))
  (
    { ..model, checkins, selected_checkin: 0, status: "已删除打卡记录" },
    none,
  )
}

///|
/// 保存当前选中的水印照片（浏览器下载 / Electron 另存为 / 原生分享面板）。
fn save_checkin_photo_action(model : Model) -> (Model, Cmd) {
  if model.checkins.length() == 0 {
    return ({ ..model, status: "暂无打卡照片可保存" }, none)
  }
  let c = model.checkins[safe_idx(
      model.checkins.length(),
      model.selected_checkin,
    )]
  let filename = "打卡_" + sanitize_stamp(c.time) + ".jpg"
  let cmd = @cmd.custom_cmd(_ => save_checkin_photo(c.photo, filename))
  ({ ..model, status: "正在保存照片…" }, cmd)
}

///|
/// 保存到手机相册（原生 App 走 @capacitor-community/media，其它环境退化为下载）。
fn save_checkin_to_gallery_action(
  model : Model,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  if model.checkins.length() == 0 {
    return ({ ..model, status: "暂无打卡照片可保存" }, none)
  }
  let c = model.checkins[safe_idx(
      model.checkins.length(),
      model.selected_checkin,
    )]
  let filename = "打卡_" + sanitize_stamp(c.time) + ".jpg"
  let cmd = @cmd.custom_cmd(scheduler => {
    save_checkin_to_gallery(c.photo, filename, ok => {
      scheduler.add(emit(CheckinSavedToGallery(ok)))
    })
  })
  ({ ..model, status: "正在保存到相册…" }, cmd)
}

///|
/// 分享打卡照片到微信等（原生 App 用系统分享面板，其它环境退化为下载）。
fn share_checkin_photo_action(model : Model, emit : Emit[Msg]) -> (Model, Cmd) {
  if model.checkins.length() == 0 {
    return ({ ..model, status: "暂无打卡照片可分享" }, none)
  }
  let c = model.checkins[safe_idx(
      model.checkins.length(),
      model.selected_checkin,
    )]
  let filename = "打卡_" + sanitize_stamp(c.time) + ".jpg"
  let cmd = @cmd.custom_cmd(scheduler => {
    share_checkin_photo(c.photo, filename, ok => {
      scheduler.add(emit(CheckinShared(ok)))
    })
  })
  ({ ..model, status: "正在分享…" }, cmd)
}

///|
/// 把 "YYYY-MM-DD HH:MM:SS" 转成适合做文件名的 "YYYYMMDD_HHMMSS"。
/// 注意：MoonBit 的 String::replace 只替换第一处，文件名含 ":" 在 Windows 不合法，故用切片逐段拼。
fn sanitize_stamp(t : String) -> String {
  if t.length() >= 19 {
    t[0:4].to_owned() +
    t[5:7].to_owned() +
    t[8:10].to_owned() +
    "_" +
    t[11:13].to_owned() +
    t[14:16].to_owned() +
    t[17:19].to_owned()
  } else {
    t
  }
}

///|
/// 将打卡记录序列化为 JSON 数组字符串（含照片 base64）。
fn checkins_to_json(checkins : Array[Checkin]) -> String {
  let arr : Array[Json] = []
  for c in checkins {
    arr.push(
      Json::object(
        Map::from_array([
          ("date", Json::string(c.date)),
          ("time", Json::string(c.time)),
          ("lat", Json::string(c.lat)),
          ("lng", Json::string(c.lng)),
          ("addr", Json::string(c.addr)),
          ("photo", Json::string(c.photo)),
        ]),
      ),
    )
  }
  Json::array(arr).stringify()
}

///|
/// 解析单条打卡结果 JSON；失败返回 None。
fn parse_checkin(json : String) -> Checkin? {
  let parsed = @json.parse(json) catch { _ => return None }
  match parsed {
    Object(map) =>
      Some({
        date: jstr(map, "date", ""),
        time: jstr(map, "time", ""),
        lat: jstr(map, "lat", ""),
        lng: jstr(map, "lng", ""),
        addr: jstr(map, "addr", ""),
        photo: jstr(map, "photo", ""),
      })
    _ => None
  }
}

///|
/// 读取某年某月已保存的打卡记录数组。
fn load_checkins_model(year : Int, month : Int) -> Array[Checkin] {
  let checkins : Array[Checkin] = []
  let parsed = @json.parse(load_checkins(year, month)) catch {
    _ => return checkins
  }
  match parsed {
    Array(arr) =>
      for item in arr {
        match item {
          Object(m) =>
            checkins.push({
              date: jstr(m, "date", ""),
              time: jstr(m, "time", ""),
              lat: jstr(m, "lat", ""),
              lng: jstr(m, "lng", ""),
              addr: jstr(m, "addr", ""),
              photo: jstr(m, "photo", ""),
            })
          _ => ()
        }
      }
    _ => ()
  }
  checkins
}
