import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "sheet" as S

// Центр Nodes, влево: микшер — экран, звук программ, микрофон, громкость. Столбик из 22 делений и движок.
// Стрелки вверх / вниз и колесо — на 5 %, мышью — тянуть, Enter — без звука. Программ больше трёх — столбцы листаются.
// Tab — к кнопкам под столбцами и обратно, к тому же столбцу; у кнопок «вверх» — тоже обратно.
Item {
  id: root
  required property var cross
  readonly property var pal: cross.pal
  readonly property var st: cross.st
  // звенья обработки звука (filter-chain) имени программы не имеют: их громкость трогать незачем
  readonly property var streams: Pipewire.nodes.values.filter(n => n && n.isStream && n.isSink && n.audio && n.ready && (n.properties || {})["application.name"] && !brief(n))
  // звуки интерфейса живут долю секунды: столбец появлялся бы и пропадал на каждое нажатие, а соседи — прыгали
  function brief(n) { return n.name === "omarchy-sound" || /^(notification|event)$/i.test(String((n.properties || {})["media.role"] || "")) }
  PwObjectTracker { objects: Pipewire.nodes.values.filter(n => n && n.isStream && n.isSink && n.audio && n.name !== "omarchy-sound") }
  property int lead: 0
  readonly property int fit: 3
  onStreamsChanged: lead = Math.max(0, Math.min(lead, streams.length - fit))
  function named(n) {
    var p = n.properties || {}
    return String(p["application.name"] || n.description || n.nickname || n.name || "?")
  }
  // [{ id, name, v (0…1), white, mute, node }]
  readonly property var rows: {
    var out = []
    if (st.bright >= 0) out.push({ id: "mixer:screen", name: pal.tr("Screen", "Экран"), v: st.bright, white: true, mute: false, node: null })
    streams.slice(lead, lead + fit).forEach((n, i) => out.push({ id: "mixer:app" + (lead + i), name: named(n), v: n.audio.volume, white: false, mute: n.audio.muted, node: n }))
    if (st.source) out.push({ id: "mixer:mic", name: pal.tr("Mic", "Мик"), v: st.micVol, white: true, mute: st.micMuted, node: st.source })
    out.push({ id: "mixer:volume", name: pal.tr("Volume", "Звук"), v: st.vol, white: true, mute: st.muted, node: st.sink })
    return out
  }
  readonly property string first: "mixer:volume"
  readonly property real start: (420 - (rows.length * 64 - 18)) / 2   // край первого движка: у шести столбцов — 27, как на видео
  function apply(r, v) {
    v = Math.max(0, Math.min(1, v))
    if (r.id === "mixer:screen") st.setBright(v)
    else if (r.node && r.node.audio) { r.node.audio.muted = false; r.node.audio.volume = v }
  }
  function nudge(id, d) { var r = rows.find(z => z.id === id); if (r) apply(r, Math.round((r.v + d * 0.05) * 100) / 100) }
  function mute(r) { if (r.node && r.node.audio) r.node.audio.muted = !r.node.audio.muted }
  function key(id, dir) {
    if (id.indexOf("mixer:chip") === 0) {
      if (dir === "up") cross.focusId = lastRow
      return dir === "up" || dir === "down"
    }
    if (dir === "up" || dir === "down") { nudge(id, dir === "up" ? 1 : -1); return true }
    var m = /^mixer:app(\d+)$/.exec(id), n = m ? Number(m[1]) : -1
    if (dir === "right" && n >= 0 && n === lead + fit - 1 && n < streams.length - 1) { lead++; cross.focusId = "mixer:app" + (n + 1); return true }
    if (dir === "left" && n > 0 && n === lead) { lead--; cross.focusId = "mixer:app" + (n - 1); return true }
    return false
  }

  // Tab: столбцы ↔ кнопки, каждый раз туда, откуда ушли
  property string lastRow: first
  property string lastChip: "mixer:chip-more"
  readonly property string spot: cross.focusId
  onSpotChanged: if (spot.indexOf("mixer:chip") === 0) lastChip = spot; else if (spot.indexOf("mixer:") === 0) lastRow = spot
  function tab() { cross.focusId = spot.indexOf("mixer:chip") === 0 ? (rows.some(r => r.id === lastRow) ? lastRow : first) : lastChip }

  // ── кнопки снизу: выход, вход, подробнее ──
  // по кругу, но только из подключённых: неподключённые наушники PipeWire запомнит, а звук оставит где был. Других нет — говорим об этом
  readonly property var sys: S.SysShared
  Binding { target: root.sys; property: "listening"; value: root.cross.open }
  property string alone: ""
  Timer { id: said; interval: 1600; onTriggered: root.alone = "" }
  function turn(id, list, cur, set) {
    sys.readAudio()
    if (list.length < 2) { alone = id; said.restart(); return }
    set(list[(list.indexOf(cur) + 1) % list.length])
  }
  function chipText(id, word, n) { return alone === id ? pal.tr("NO OTHER DEVICE", "ДРУГИХ НЕТ") : word + "  " + sys.nameOf(n) }
  readonly property var chips: [
    { id: "mixer:chip-more", t: pal.tr("ADVANCED", "ПОДРОБНО"), act: () => cross.more("sound") },
    { id: "mixer:chip-out", t: chipText("out", pal.tr("OUT", "ВЫХОД"), st.sink), act: () => turn("out", sys.pickable(), st.sink, n => sys.useOut(n)) },
    { id: "mixer:chip-in", t: chipText("in", pal.tr("IN", "ВХОД"), st.source), act: () => turn("in", sys.ins, st.source, n => sys.useIn(n)) }
  ]
  readonly property var cells: {
    var out = rows.map((r, i) => ({ id: r.id, x: start + i * 64 - 5, y: 50, w: 57, h: 250, pad: 0, act: (px, py) => { if (px !== undefined && py > 52 && py < 300) return; root.mute(r) }, alt: () => root.mute(r),
      wheel: d => root.nudge(r.id, d), pull: py => { var n = root.rows.find(z => z.id === r.id); if (n) root.apply(n, Math.round((1 - (py - 58) / 240) * 100) / 100) } }))
    chips.forEach((c, i) => out.push({ id: c.id, x: 18 + i * 130, y: 368, w: 124, h: 27, pad: 3, act: c.act }))
    return out
  }

  NdBox { anchors.fill: parent; pal: root.pal; arm: root.cross.u(17); thick: 2 }
  NdDots { x: root.cross.u(17); y: root.cross.u(17); text: root.pal.tr("MIXER", "МИКШЕР"); pitch: root.pal.snap(2.85 * root.cross.k); dot: Math.max(1.5, root.pal.snap(2.1 * root.cross.k)); advance: root.pal.snap(17 * root.cross.k)
    on: root.cross.within("mixer") ? root.pal.accent : root.pal.ink }
  NdT { cross: root.cross; tech: true; edge: 402; cy: 24; size: 12; gap: 1; w: 230; text: root.sys.nameOf(root.st.sink).toUpperCase(); color: root.pal.sub }
  Repeater {
    model: root.rows.length
    Item {
      id: ch
      required property int index
      readonly property var r: root.rows[index] || ({ v: 0, name: "", id: "", white: false, mute: false })
      readonly property bool on: root.cross.focusId === r.id
      readonly property int knob: 21 - Math.round(Math.max(0, Math.min(1, r.v)) * 21)   // деление движка, сверху
      x: root.cross.u(root.start + index * 64)
      Repeater {
        model: 22
        Rectangle {
          required property int index
          readonly property bool lit: index >= ch.knob
          x: root.cross.u(8); width: root.cross.u(30); y: root.cross.u(56 + index * 11); height: root.cross.u(8)
          color: !lit ? root.pal.cell : ch.r.mute ? root.pal.line : ch.r.white ? root.pal.ink : root.pal.seg
          opacity: lit && ch.r.white ? 0.92 : 1
        }
      }
      Rectangle { width: root.cross.u(46); height: root.cross.u(8); y: root.cross.u(56 + ch.knob * 11); color: ch.on ? root.pal.accent : ch.r.mute ? root.pal.sub : root.pal.ink }
      NdT { cross: root.cross; tech: true; cx: 23; cy: 311; size: 13; gap: 1; text: ch.r.mute ? root.pal.tr("OFF", "ВЫКЛ") : Math.round(ch.r.v * 100); color: ch.on ? root.pal.accent : ch.r.mute ? root.pal.sub : root.pal.ink }
      NdT { cross: root.cross; cx: 23; cy: 331; size: 12; w: 60; text: ch.r.name; color: ch.on ? root.pal.ink : root.pal.sub }
    }
  }
  NdT { visible: root.cross.within("mixer"); cross: root.cross; edge: 402; cy: 353; size: 10.5; color: root.pal.faint; text: root.pal.tr("Tab — buttons", "Tab — кнопки") }
  // ширина одна у всех: надпись меняется («Других нет»), а рамка и соседи — на месте
  Repeater {
    model: 3
    Rectangle {
      id: chip
      required property int index
      readonly property var d: root.chips[index]
      x: root.cross.u(18 + index * 130); y: root.cross.u(368); width: root.cross.u(124); height: root.cross.u(27)
      color: "transparent"; border { width: 1; color: root.pal.line }
      Text { anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - root.cross.u(10)); elide: Text.ElideRight; text: chip.d.t.toUpperCase(); textFormat: Text.PlainText; color: root.cross.focusId === chip.d.id ? root.pal.ink : root.pal.sub
        font { family: /[А-Яа-яЁё]/.test(text) ? root.pal.font : root.pal.tech; pixelSize: root.cross.fs(11.5); letterSpacing: root.cross.u(0.6) } }
    }
  }
}
