// 前端 SheetJS 桥接层：负责 xlsx 的导出，暴露全局函数供 MoonBit 调用。
// MoonBit（Rabbita）只负责 UI 与数据；Excel 文件生成由 SheetJS 完成。
// 使用 xlsx-js-style（SheetJS 的分支）：支持导出单元格样式（黑色边框线）。
import * as XLSX from 'xlsx-js-style'
// Capacitor 原生（Android/iOS）导出：写入缓存后用系统分享面板保存/分享
import { Capacitor } from '@capacitor/core'
import { Filesystem, Directory } from '@capacitor/filesystem'
import { Share } from '@capacitor/share'
import { Media } from '@capacitor-community/media'

// 导出表格样式严格遵循模板《科沐恒外包人员工时.xlsx》：
// 全部单元格细黑边框；内容水平垂直居中（A2/A3「项目/主体名称」标签左对齐）；
// 数据区价格列（F）加粗。
const applyTemplateStyle = (ws) => {
  if (!ws['!ref']) return
  const range = XLSX.utils.decode_range(ws['!ref'])
  const thin = { style: 'thin', color: { rgb: 'FF000000' } }
  for (let r = range.s.r; r <= range.e.r; r++) {
    for (let c = range.s.c; c <= range.e.c; c++) {
      const addr = XLSX.utils.encode_cell({ r, c })
      // 空单元格也补上，保证整表有完整网格线
      const cell = ws[addr] || (ws[addr] = { t: 's', v: '' })
      cell.s = cell.s || {}
      cell.s.border = { top: thin, bottom: thin, left: thin, right: thin }
      // 模板中 A2/A3（项目名称/主体名称 标签）为左对齐，其余内容居中
      const leftAligned = (r === 1 || r === 2) && c === 0
      cell.s.alignment = leftAligned
        ? { vertical: 'center' }
        : { horizontal: 'center', vertical: 'center' }
      // 模板中数据区价格列（F 列）加粗
      if (c === 5 && r >= 6) cell.s.font = { bold: true }
    }
  }
}

// 供 MoonBit 调用：用 SheetJS 生成并下载 xlsx
globalThis.__tss_export = (payloadJson, filename) => {
  const payload = JSON.parse(payloadJson)
  const wb = XLSX.utils.book_new()
  for (const sheet of payload.sheets) {
    const ws = XLSX.utils.aoa_to_sheet(sheet.aoa)
    if (sheet.merges && sheet.merges.length) {
      ws['!merges'] = sheet.merges
    }
    if (sheet.cols && sheet.cols.length) {
      ws['!cols'] = sheet.cols
    }
    if (sheet.zmap) {
      for (const [addr, fmt] of Object.entries(sheet.zmap)) {
        if (ws[addr]) ws[addr].z = fmt
      }
    }
    applyTemplateStyle(ws)
    // 未填姓名时给工作表一个默认标签名，避免空字符串报错
    XLSX.utils.book_append_sheet(wb, ws, sheet.name || '工时表')
  }
  // 原生 App（Capacitor）：写入缓存 → 系统分享面板（可存到文件/发送）
  if (Capacitor.isNativePlatform()) {
    const base64 = XLSX.write(wb, { type: 'base64', bookType: 'xlsx' })
    Filesystem.writeFile({
      path: filename,
      data: base64,
      directory: Directory.Cache,
    }).then((result) => {
      Share.share({
        title: filename,
        files: [result.uri],
        dialogTitle: '保存或分享工时表',
      })
    })
    return
  }
  // Electron 环境：通过主进程弹出「另存为」对话框保存；普通浏览器：直接下载
  if (window.tssSave && typeof window.tssSave.saveXlsx === 'function') {
    const buf = XLSX.write(wb, { type: 'array', bookType: 'xlsx' })
    window.tssSave.saveXlsx(filename, buf)
  } else {
    XLSX.writeFile(wb, filename)
  }
}

// ===== 水印打卡：调用本机相机拍照 → 获取定位/时间 → 绘制水印 =====
// 暴露给 MoonBit 侧（web/main/ffi.mbt）：
//   __tss_takeCheckin(subject, note, onDone, onCancel)  拍照 + 定位 + 水印
//   __tss_saveCheckinPhoto(dataUrl, filename)           保存/分享带水印照片
//   __tss_loadCheckins / __tss_saveCheckins             打卡记录持久化(localStorage)

const tssPad2 = (n) => String(n).padStart(2, '0')
const tssFormatDate = (d) =>
  d.getFullYear() + '-' + tssPad2(d.getMonth() + 1) + '-' + tssPad2(d.getDate())
const tssFormatTime = (d) =>
  tssPad2(d.getHours()) + ':' + tssPad2(d.getMinutes()) + ':' + tssPad2(d.getSeconds())

// 获取定位（限时，失败返回空坐标）。先高精度，超时后用低精度快速兜底，加快出结果。
function tssGetLocation(timeout = 8000) {
  return new Promise((resolve) => {
    const fail = () => resolve({ lat: '', lng: '', ok: false })
    if (!navigator.geolocation) {
      fail()
      return
    }
    let done = false
    const finish = (r) => {
      if (!done) {
        done = true
        resolve(r)
      }
    }
    const ok = (pos) =>
      finish({
        lat: pos.coords.latitude.toFixed(6),
        lng: pos.coords.longitude.toFixed(6),
        acc: pos.coords.accuracy || 0,
        ok: true,
      })
    const ask = (high) => {
      try {
        navigator.geolocation.getCurrentPosition(
          ok,
          () => finish({ lat: '', lng: '', ok: false }),
          {
            enableHighAccuracy: high,
            timeout: high ? Math.min(timeout, 6000) : 3000,
            maximumAge: 60000,
          },
        )
      } catch (e) {
        finish({ lat: '', lng: '', ok: false })
      }
    }
    ask(true)
    // 高精度 6s 未回 → 用低精度（通常更快拿到缓存定位）兜底一次
    setTimeout(() => {
      if (!done) ask(false)
    }, 6500)
    // 兜底：超时强制返回
    setTimeout(() => finish({ lat: '', lng: '', ok: false }), timeout + 1000)
  })
}

// 从 Nominatim 响应中提炼简短的地址名称（用于水印，避免超长完整地址）。
// 优先 POI/道路/区/市，回退 display_name。
function tssShortAddress(data) {
  const a = (data && data.address) || {}
  const g = (k) => a[k] || ''
  const parts = []
  const poi = g('poi') || g('amenity') || g('shop') || g('tourism') || g('building')
  if (poi) parts.push(poi)
  const road = g('road') ? g('road') + (g('house_number') ? g('house_number') : '') : ''
  if (road) parts.push(road)
  if (g('suburb')) parts.push(g('suburb'))
  if (g('city_district')) parts.push(g('city_district'))
  if (g('city') || g('town') || g('county')) {
    parts.push(g('city') || g('town') || g('county'))
  }
  if (parts.length) return parts.join('，')
  return data && data.display_name ? data.display_name : ''
}

// 反地理编码（尽力而为，失败返回空字符串）。使用 OpenStreetMap Nominatim，无需 Key。
// 附带合规 User-Agent（Nominatim 策略要求），zoom 越大越精确（街道级）。
async function tssReverseGeocode(lat, lng, zoom = 18) {
  if (!lat || !lng) return ''
  try {
    const ctl = new AbortController()
    const timer = setTimeout(() => ctl.abort(), 6000)
    const url =
      'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=' +
      lat +
      '&lon=' +
      lng +
      '&accept-language=zh-CN&zoom=' +
      zoom +
      '&addressdetails=1'
    const res = await fetch(url, {
      signal: ctl.signal,
      headers: {
        'Accept': 'application/json',
        'User-Agent': 'TimeSheet-Outsource/1.0 (外包人员工时记录 by RabitLogic)',
      },
    })
    clearTimeout(timer)
    if (!res.ok) return ''
    const data = await res.json()
    return tssShortAddress(data)
  } catch (e) {
    return ''
  }
}

// 获取当前定位附近的命名地点（厂区/办公楼/商铺等），供用户自主选择。
// 使用 OpenStreetMap Overpass API（多镜像回退），查询 around 范围内的带 name 节点/路径。
async function tssNearbyPlaces(lat, lng, radius = 1200) {
  if (!lat || !lng) return []
  const q =
    '[out:json][timeout:5];(' +
    'node["name"](around:' + radius + ',' + lat + ',' + lng + ');' +
    'way["name"](around:' + radius + ',' + lat + ',' + lng + ');' +
    ');out center 60;'
  const mirrors = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ]
  for (const base of mirrors) {
    try {
      const ctl = new AbortController()
      const timer = setTimeout(() => ctl.abort(), 5000)
      const res = await fetch(base, {
        method: 'POST',
        body: 'data=' + encodeURIComponent(q),
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        signal: ctl.signal,
      })
      clearTimeout(timer)
      if (!res.ok) continue
      const data = await res.json()
      const names = []
      for (const el of data.elements || []) {
        const n = el.tags && el.tags.name
        if (n && !names.includes(n)) names.push(n)
      }
      return names.slice(0, 8)
    } catch (e) {
      /* 尝试下一个镜像 */
    }
  }
  return []
}

// 基础位置候选：街道级地址 + 市/区级地址 + 位置备注 + GPS 坐标兜底，快速返回用于立即渲染。
// 返回 { lat, lng, names }，names 至少含一个可选项。
async function tssGetLocBase(note) {
  const loc = await tssGetLocation()
  const names = []
  if (loc.ok && loc.lat && loc.lng) {
    const [street, area] = await Promise.all([
      tssReverseGeocode(loc.lat, loc.lng, 18),
      tssReverseGeocode(loc.lat, loc.lng, 12),
    ])
    if (street) names.push(street)
    if (area && area !== street) names.push(area)
    // 反地理编码失败（如 OSM 在部分地区不可达）时，用坐标兜底，避免只剩「位置未知」
    if (names.length === 0) {
      const la = Number(loc.lat).toFixed(4)
      const lo = Number(loc.lng).toFixed(4)
      names.push('北纬' + la + '° 东经' + lo + '°（GPS）')
    }
  }
  if (note && !names.includes(note)) names.push(note)
  if (names.length === 0) names.push('位置未知')
  return { lat: loc.lat || '', lng: loc.lng || '', names }
}

// 综合位置候选：基础候选 + 当前定位附近的地点（供无显式位置的兜底路径使用）。
async function tssGetLocCandidates(note) {
  const base = await tssGetLocBase(note)
  if (base.lat && base.lng) {
    const nearby = await tssNearbyPlaces(base.lat, base.lng)
    for (const n of nearby) {
      if (!base.names.includes(n)) base.names.push(n)
    }
  }
  return base
}

// 解码图片（优先 createImageBitmap 以自动矫正 EXIF 方向）
async function tssDecodeImage(file) {
  if (typeof createImageBitmap === 'function') {
    try {
      return await createImageBitmap(file, { imageOrientation: 'from-image' })
    } catch (e) {
      /* 回退到 dataURL + Image */
    }
  }
  // 回退：读成 dataURL 再用 Image 解码（兼容 blob URL 受限的环境）
  const dataUrl = await new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.onload = () => resolve(reader.result)
    reader.onerror = () => reject(new Error('read fail'))
    reader.readAsDataURL(file)
  })
  return await new Promise((resolve, reject) => {
    const img = new Image()
    img.onload = () => resolve(img)
    img.onerror = () => reject(new Error('decode fail'))
    img.src = dataUrl
  })
}

// 在图片上绘制水印（底部时间/位置/主体 + 左上角「打卡」角标）
function tssDrawWatermark(img, opts) {
  const MAX = 1600 // 压缩到最长边 1600，控制体积便于本地存储
  const scale = Math.min(1, MAX / Math.max(img.width, img.height))
  const w = Math.round(img.width * scale)
  const h = Math.round(img.height * scale)
  const canvas = document.createElement('canvas')
  canvas.width = w
  canvas.height = h
  const ctx = canvas.getContext('2d')
  ctx.drawImage(img, 0, 0, w, h)

  const pad = Math.max(14, Math.round(w * 0.02))
  const fontPx = Math.max(18, Math.round(w / 34))
  const lineH = Math.round(fontPx * 1.5)
  // 水印只留『时间』『位置名称』，不再叠加公司/主体名。
  const lines = [opts.time, opts.loc]
  const barH = lines.length * lineH + pad * 2

  // 底部渐变遮罩
  const grad = ctx.createLinearGradient(0, h - barH, 0, h)
  grad.addColorStop(0, 'rgba(0,0,0,0)')
  grad.addColorStop(1, 'rgba(0,0,0,0.6)')
  ctx.fillStyle = grad
  ctx.fillRect(0, h - barH, w, barH)

  ctx.textBaseline = 'middle'
  ctx.font = 'bold ' + fontPx + 'px "PingFang SC","Microsoft YaHei",sans-serif'
  ctx.fillStyle = '#ffffff'
  let y = h - barH + pad + lineH / 2
  for (const line of lines) {
    ctx.fillText(line, pad, y)
    y += lineH
  }

  // 左上角红色角标：上班/下班/打卡
  const tag = opts.badge || '打卡'
  const tagFont = Math.round(fontPx * 0.8)
  ctx.font = 'bold ' + tagFont + 'px sans-serif'
  const tw = ctx.measureText(tag).width + pad
  const th = Math.round(tagFont * 1.6)
  ctx.fillStyle = 'rgba(220,38,38,0.88)'
  ctx.beginPath()
  if (typeof ctx.roundRect === 'function') {
    ctx.roundRect(0, 0, tw, th, [0, 0, 0, 8])
  } else {
    ctx.rect(0, 0, tw, th)
  }
  ctx.fill()
  ctx.fillStyle = '#ffffff'
  ctx.fillText(tag, pad / 2, th / 2)
  return canvas
}

// ===== 打卡照片统一处理：按已选位置名称 → 水印 → 回调 JSON =====
// opts.loc 为对外显示的位置名称（由用户选择）；未提供时回退到位置备注/未知。
async function tssBuildCheckinPayload(img, opts) {
  let lat = opts.lat || ''
  let lng = opts.lng || ''
  let locText = opts.loc || ''
  // 未显式指定位置时，内部取第一个候选（兜底，如文件选择路径）
  if (!locText) {
    const c = await tssGetLocCandidates(opts.note || '')
    lat = c.lat || ''
    lng = c.lng || ''
    locText = c.names[0] || '位置未知'
  }
  const now = new Date()
  const date = tssFormatDate(now)
  const time = date + ' ' + tssFormatTime(now)
  const canvas = tssDrawWatermark(img, {
    time,
    loc: locText,
    badge: opts.badge || '打卡',
  })
  // 异步编码（toBlob 不阻塞主线程），避免拍照瞬间卡顿
  const photo = await new Promise((resolve) => {
    if (typeof canvas.toBlob === 'function') {
      canvas.toBlob(
        (blob) => {
          if (!blob) {
            resolve(canvas.toDataURL('image/jpeg', 0.9))
            return
          }
          const reader = new FileReader()
          reader.onload = () => resolve(reader.result)
          reader.onerror = () => resolve(canvas.toDataURL('image/jpeg', 0.9))
          reader.readAsDataURL(blob)
        },
        'image/jpeg',
        0.9,
      )
    } else {
      resolve(canvas.toDataURL('image/jpeg', 0.9))
    }
  })
  return JSON.stringify({
    photo,
    date,
    time,
    lat,
    lng,
    // 记录对外显示的位置名称（地址/备注/未知），供列表展示
    addr: locText,
  })
}

// ===== 拍照：优先实时相机预览（支持前后摄像头切换），失败回退到文件选择 =====
let tssCamStream = null
let tssCamFacing = 'environment'

function tssCamStop() {
  if (tssCamStream) {
    tssCamStream.getTracks().forEach((t) => t.stop())
    tssCamStream = null
  }
}

async function tssCamStart(facingMode) {
  tssCamStop()
  if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
    throw new Error('getUserMedia unavailable')
  }
  // 移动端/窄屏降低采集分辨率，减少打开摄像头、切换前后摄时的卡顿
  const mobile =
    /Android|iPhone|iPad|iPod/i.test(navigator.userAgent || '') ||
    (window.innerWidth <= 480)
  const w = mobile ? 960 : 1280
  const h = mobile ? 540 : 720
  const stream = await navigator.mediaDevices.getUserMedia({
    video: { facingMode, width: { ideal: w }, height: { ideal: h } },
    audio: false,
  })
  tssCamStream = stream
  return stream
}

// 实时相机：优先内嵌到打卡弹窗的 .checkin-cam-slot 容器（不再单独整页），
// 无容器时回退为全屏覆盖层。顶部标题/关闭，中部取景，底部 翻转/快门/相册。
function tssShowCamera(subject, note, kind, onDone, onCancel) {
  // 相机内容作为独立卡片渲染（不进入 Rabbit 重构的节点树），避免虚拟 DOM 协调冲突。
  // 优先挂进弹窗内的 .checkin-cam-slot；无插槽时回退为全屏居中卡片。
  const card = document.createElement('div')
  card.className = 'tss-cam-embed'
  card.innerHTML =
    '<div class="tss-cam-top">' +
    '<span class="tss-cam-title">📷 打卡</span>' +
    '<button class="tss-cam-close" type="button">✕</button>' +
    '</div>' +
    '<video class="tss-cam-video" autoplay playsinline muted></video>' +
    '<div class="tss-cam-loc"></div>' +
    '<div class="tss-cam-bottom">' +
    '<button class="tss-cam-flip" type="button">🔄<span>翻转</span></button>' +
    '<button class="tss-cam-shutter" type="button" aria-label="拍照"></button>' +
    '<button class="tss-cam-gallery" type="button">🖼<span>相册</span></button>' +
    '</div>'

  const slot = document.querySelector('.checkin-cam-slot')
  let mountEl = card
  if (slot) {
    // 内嵌到打卡弹窗（拍照时相机就显示在弹窗内，不再另开整页）
    slot.appendChild(card)
  } else {
    // 回退：全屏居中卡片
    const wrap = document.createElement('div')
    wrap.className = 'tss-cam-root'
    wrap.appendChild(card)
    document.body.appendChild(wrap)
    mountEl = wrap
  }

  const video = card.querySelector('.tss-cam-video')
  const locBar = card.querySelector('.tss-cam-loc')
  let settled = false
  // 位置选择：当前定位 + 附近地点（列表式选择）
  let selLoc = ''
  let curLat = ''
  let curLng = ''
  let locCands = []
  let locBaseCount = 0 // 基础候选个数（街道/区域/备注），其后为「附近地点」
  const esc = (s) =>
    String(s).replace(/[&<>"']/g, (c) => ({
      '&': '&amp;',
      '<': '&lt;',
      '>': '&gt;',
      '"': '&quot;',
      "'": '&#39;',
    })[c])
  const renderLocBar = () => {
    if (!locBar) return
    const rows = []
    for (let i = 0; i < locCands.length; i++) {
      const n = locCands[i]
      // 基础候选结束、附近地点开始处加分隔标题
      if (i === locBaseCount && locBaseCount > 0 && i < locCands.length) {
        rows.push('<div class="tss-loc-divider">📍 附近地点</div>')
      }
      const isSel = selLoc === n
      rows.push(
        '<button type="button" class="tss-loc-item' +
          (isSel ? ' sel' : '') +
          '" data-i="' +
          i +
          '">' +
          '<span class="tss-loc-item-radio">' +
          (isSel ? '●' : '○') +
          '</span>' +
          '<span class="tss-loc-item-label">' +
          (n === note ? '📝 ' : '📍 ') +
          esc(n) +
          '</span>' +
          '</button>',
      )
    }
    locBar.innerHTML =
      '<div class="tss-loc-head">📍 选择位置' +
      '<button type="button" class="tss-loc-reload" title="重新定位" aria-label="重新定位">↻</button>' +
      '</div>' +
      '<div class="tss-loc-list">' +
      rows.join('') +
      '</div>'
    locBar.querySelectorAll('.tss-loc-item').forEach((b) => {
      b.addEventListener('click', () => {
        selLoc = locCands[Number(b.dataset.i)] || selLoc
        renderLocBar()
      })
    })
    const reload = locBar.querySelector('.tss-loc-reload')
    if (reload) reload.addEventListener('click', loadLoc)
  }
  const loadLoc = () => {
    locCands = []
    locBaseCount = 0
    if (locBar) {
      locBar.innerHTML =
        '<div class="tss-loc-head">📍 选择位置</div>' +
        '<div class="tss-loc-list">' +
        '<div class="tss-loc-loading">⏳ 定位中…</div>' +
        '</div>'
    }
    // 1) 先取基础候选（街道/区域/备注/GPS），立即响应、不阻塞相机
    tssGetLocBase(note).then(({ lat, lng, names }) => {
      locCands = names && names.length ? names : ['位置未知']
      locBaseCount = locCands.length
      selLoc = locCands[0]
      curLat = lat
      curLng = lng
      renderLocBar()
      // 2) 再异步补充「附近的地点」列表，供用户自主选择
      if (lat && lng) {
        tssNearbyPlaces(lat, lng).then((nearby) => {
          if (!nearby.length) return
          for (const n of nearby) {
            if (!locCands.includes(n)) locCands.push(n)
          }
          renderLocBar()
        })
      }
    })
  }
  loadLoc()

  const cleanup = () => {
    tssCamStop()
    if (mountEl && mountEl.parentNode) mountEl.parentNode.removeChild(mountEl)
  }
  const finish = (fn, arg) => {
    if (!settled) {
      settled = true
      cleanup()
      fn(arg)
    }
  }
  const shoot = () => {
    if (!video.videoWidth) return
    const canvas = document.createElement('canvas')
    canvas.width = video.videoWidth
    canvas.height = video.videoHeight
    canvas.getContext('2d').drawImage(video, 0, 0)
    ;(async () => {
      try {
        const payload = await tssBuildCheckinPayload(canvas, {
          note,
          badge: '打卡',
          loc: selLoc || note || '位置未知',
          lat: curLat,
          lng: curLng,
        })
        finish(onDone, payload)
      } catch (e) {
        finish(onCancel)
      }
    })()
  }

  card.querySelector('.tss-cam-close').addEventListener('click', () => finish(onCancel))
  card.querySelector('.tss-cam-shutter').addEventListener('click', shoot)
  // 绑定实时流到 video：非阻塞播放，播放后标记 ready（隐藏「启动中」占位）
  const bindVideo = (stream) => {
    video.srcObject = stream
    video.classList.add('ready')
    video.play().catch(() => {})
  }
  card.querySelector('.tss-cam-flip').addEventListener('click', async () => {
    const next = tssCamFacing === 'environment' ? 'user' : 'environment'
    // 优先用 applyConstraints 平滑切换（不重启流，避免闪黑/卡顿）
    const track = tssCamStream && tssCamStream.getVideoTracks()[0]
    if (track && typeof track.applyConstraints === 'function') {
      try {
        await track.applyConstraints({ facingMode: next })
        tssCamFacing = next
        return
      } catch (e) {
        /* 回退：重启流 */
      }
    }
    tssCamFacing = next
    try {
      const stream = await tssCamStart(tssCamFacing)
      bindVideo(stream)
    } catch (e) {
      // 切失败就留在当前画面
    }
  })
  card.querySelector('.tss-cam-gallery').addEventListener('click', () => {
    cleanup()
    tssPickFile(subject, note, kind, onDone, onCancel)
  })

  tssCamStart(tssCamFacing)
    .then(bindVideo)
    .catch(() => {
      // 相机不可用/权限被拒：回退到文件选择
      if (!settled) {
        cleanup()
        tssPickFile(subject, note, kind, onDone, onCancel)
      }
    })
}

// 停止相机流并移除相机卡片（供关闭打卡弹窗时释放摄像头）
globalThis.__tss_stopCamera = () => {
  try {
    tssCamStop()
  } catch (e) {}
  const r = document.querySelector('.tss-cam-root')
  if (r && r.parentNode) r.parentNode.removeChild(r)
  const s = document.querySelector('.checkin-cam-slot')
  if (s) s.innerHTML = ''
}

// 文件选择兜底（移动端 capture=environment 仍会唤起本机相机）
function tssPickFile(subject, note, kind, onDone, onCancel) {
  try {
    const input = document.createElement('input')
    input.type = 'file'
    input.accept = 'image/*'
    input.capture = 'environment'
    input.style.display = 'none'
    document.body.appendChild(input)
    let settled = false
    const finish = (fn, arg) => {
      if (!settled) {
        settled = true
        try {
          document.body.removeChild(input)
        } catch (e) {}
        fn(arg)
      }
    }
    input.addEventListener('change', () => {
      const file = input.files && input.files[0]
      if (!file) {
        finish(onCancel)
        return
      }
      ;(async () => {
        try {
          const img = await tssDecodeImage(file)
          const payload = await tssBuildCheckinPayload(img, {
            subject,
            note,
            badge: '打卡',
          })
          finish(onDone, payload)
        } catch (e) {
          finish(onCancel)
        }
      })()
    })
    input.addEventListener('cancel', () => finish(onCancel))
    input.click()
  } catch (e) {
    onCancel()
  }
}

// 打卡入口：kind 为 '上班'/'下班'
globalThis.__tss_takeCheckin = (subject, note, kind, onDone, onCancel) => {
  if (
    typeof navigator !== 'undefined' &&
    navigator.mediaDevices &&
    navigator.mediaDevices.getUserMedia
  ) {
    try {
      tssShowCamera(subject, note, kind, onDone, onCancel)
      return
    } catch (e) {
      /* 回退 */
    }
  }
  tssPickFile(subject, note, kind, onDone, onCancel)
}

// 浏览器/Electron 通用下载
function tssDownload(dataUrl, filename) {
  if (window.tssSave && typeof window.tssSave.saveFile === 'function') {
    // Electron：主进程「另存为」对话框
    const buf = atob(dataUrl.split(',')[1] || '')
    const bytes = new Uint8Array(buf.length)
    for (let i = 0; i < buf.length; i++) bytes[i] = buf.charCodeAt(i)
    window.tssSave.saveFile(filename, bytes)
    return
  }
  // 普通浏览器：直接下载
  const a = document.createElement('a')
  a.href = dataUrl
  a.download = filename
  document.body.appendChild(a)
  a.click()
  document.body.removeChild(a)
}

// 保存/下载带水印的打卡照片
globalThis.__tss_saveCheckinPhoto = (dataUrl, filename) => {
  tssDownload(dataUrl, filename)
}

// ===== 保存到手机相册（原生 App，@capacitor-community/media）=====
let tssAlbumId = null
async function tssEnsureAlbum() {
  if (tssAlbumId) return tssAlbumId
  const albumName = '打卡照片'
  let albums = (await Media.getAlbums()).albums || []
  let album = albums.find((a) => a.name === albumName)
  if (!album) {
    await Media.createAlbum({ name: albumName })
    albums = (await Media.getAlbums()).albums || []
    album = albums.find((a) => a.name === albumName)
  }
  tssAlbumId = album ? album.identifier : null
  return tssAlbumId
}

globalThis.__tss_saveToGallery = (dataUrl, filename, onDone) => {
  if (Capacitor.isNativePlatform()) {
    ;(async () => {
      try {
        const id = await tssEnsureAlbum()
        if (!id) {
          onDone(false)
          return
        }
        const fileBase = filename.replace(/\.(jpe?g|png|gif|webp)$/i, '')
        await Media.savePhoto({
          path: dataUrl,
          albumIdentifier: id,
          fileName: fileBase,
        })
        onDone(true)
      } catch (e) {
        onDone(false)
      }
    })()
    return
  }
  // 非原生：退化为下载
  tssDownload(dataUrl, filename)
  onDone(true)
}

// 分享到微信等（原生 App 用系统分享面板；浏览器/Electron 下载）
globalThis.__tss_shareCheckinPhoto = (dataUrl, filename, onDone) => {
  if (Capacitor.isNativePlatform()) {
    const base64 = dataUrl.split(',')[1] || dataUrl
    Filesystem.writeFile({
      path: filename,
      data: base64,
      directory: Directory.Cache,
    })
      .then((result) =>
        Share.share({
          title: filename,
          files: [result.uri],
          dialogTitle: '分享打卡照片',
        }),
      )
      .then(() => onDone(true))
      .catch(() => onDone(false))
    return
  }
  tssDownload(dataUrl, filename)
  onDone(true)
}

// 打卡记录持久化（按 年/月 存 localStorage，与月度工时数据分开，避免照片撑爆月度 JSON）
globalThis.__tss_loadCheckins = (year, month) => {
  try {
    return (
      globalThis.localStorage.getItem('tss_checkins_' + year + '_' + month) || '[]'
    )
  } catch (e) {
    return '[]'
  }
}

globalThis.__tss_saveCheckins = (year, month, json) => {
  try {
    globalThis.localStorage.setItem('tss_checkins_' + year + '_' + month, json)
  } catch (e) {
    // 超出配额时仅保留不含照片的元数据，尽力保存
    try {
      const arr = JSON.parse(json)
      const slim = arr.map((c) => ({ ...c, photo: '' }))
      globalThis.localStorage.setItem(
        'tss_checkins_' + year + '_' + month,
        JSON.stringify(slim),
      )
    } catch (e2) {}
  }
}
