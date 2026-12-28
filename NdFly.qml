import QtQuick

// Меню сбоку от панели центра Nodes: значок трея (NdMusic), Wi-Fi и Bluetooth (NdSystem). Выезжает из-под панели, как сами
// панели из-под часов, линия к нему вырастает следом; низ — вровень с низом панели. Пока меню уезжает, строки остаются прежними.
// Панель даёт строки, рамку и клавиши ведёт центр (NdCross: parts[…].fly), здесь — порядок строк и их вид.
//   rows: [{ id, t, val, go, … }] — sep | head | still (не выбирается) | on (квадратик) | off (недоступна) | more (есть вложенное) |
//         sub (с отступом) | open / shut (стрелка вправо — раскрыть, влево — свернуть) | secret (поле пароля: go(текст), cancel)
Item {
  id: fly
  required property var cross
  required property string part          // music | system
  readonly property var pal: cross.pal
  readonly property var s: cross.sides[part]
  property bool open: false
  property var rows: []
  property string title: ""
  property string home: ""              // куда вернуть рамку, закрывшись
  property real mark: 0                 // откуда выходит линия, в координатах панели
  property int wide: 299
  property int level: 0                 // глубина вложенного меню: смена — строки сдвигаются
  property var up: null                 // функция «на уровень выше»; true — поднялись, закрывать рано
  signal shut()

  // ── строки: снимок, который живёт до конца выезда ──
  property var kept: []
  property string name_: ""
  property real mark_: 0
  property int lead: 0
  property bool fresh: false            // открылись — рамка на первую строку, как только строки придут
  property int last: 0
  onRowsChanged: take()
  onOpenChanged: { if (open) { lead = 0; last = 0; fresh = true } else if (word.activeFocus) cross.keysBack(); take() }
  onTitleChanged: take()
  onMarkChanged: take()
  onLevelChanged: { lead = 0; last = 0; fresh = true; turn.from = level > was ? 1 : -1; was = level; turn.restart(); take() }
  property int was: 0
  property real slide: 0
  NumberAnimation { id: turn; target: fly; property: "slide"; to: 0; duration: 200; easing.type: Easing.OutCubic }
  function can(r) { return !!r && !r.sep && !r.head && !r.still && !r.off }
  function take() {
    if (!open) return
    kept = rows; name_ = title; mark_ = mark
    if (lead > 0 && lead >= kept.length) lead = 0
    var i = at()
    if (i >= 0) { last = i; show(i); return }
    if (!fresh && (cross.byMouse || cross.focusId.indexOf("menu:") !== 0)) return
    // строка исчезла (сеть пропала из эфира) — на соседнюю
    for (var d = 0; d < kept.length; d++) {
      var j = can(kept[last + d]) ? last + d : can(kept[last - d]) ? last - d : -1
      if (j >= 0) { fresh = false; put(j); return }
    }
  }
  function at() { var id = cross.focusId; return id.indexOf("menu:") === 0 ? kept.findIndex(r => r.id === id.slice(5) && can(r)) : -1 }
  function put(i) { last = i; show(i); cross.focusId = "menu:" + kept[i].id }
  function seek(id) { var i = kept.findIndex(r => r.id === id); if (i >= 0 && can(kept[i])) { cross.byMouse = false; put(i) } }

  // ── место: сколько строк видно, где они ──
  readonly property real room: 442
  function tall(r) { return r.sep ? 9 : r.head ? 28 : 34 }
  readonly property int many: { var h = 0, n = 0; while (lead + n < kept.length && h + tall(kept[lead + n]) <= room) h += tall(kept[lead + n++]); return n }
  readonly property var tops: { var out = [], y = 40; for (var i = 0; i < many; i++) { out.push(y); y += tall(kept[lead + i]) } return out }
  readonly property real h: many ? tops[many - 1] + tall(kept[lead + many - 1]) + 4 : 80
  readonly property real topY: Math.max(-cross.roomTop(part), s.h - h)
  function show(i) {
    if (i < lead) lead = i
    else for (var n = 0; i >= lead + many && n < 60; n++) lead++
  }
  function scroll(d) { var n = lead - d; if (n >= 0 && (d > 0 || lead + many < kept.length)) lead = n }

  // ── клавиши и мышь ──
  function back() { if (up && up()) return; shut(); cross.focusId = home }
  function key(dir) {
    var i = at(), r = i >= 0 ? kept[i] : null
    if (dir === "left") { if (r && r.shut) r.shut(); else back(); return }
    if (dir === "right") { if (r && r.open && !r.shut) r.open(); return }
    var step = dir === "down" ? 1 : -1
    for (var j = i < 0 ? last : i + step; j >= 0 && j < kept.length; j += step) if (can(kept[j])) { put(j); return }
    if (step < 0) lead = 0                 // выше только заголовок — показать и его
  }
  readonly property var cells: {
    var out = []
    if (!open) return out
    for (var n = 0; n < many; n++) {
      let r = kept[lead + n]
      if (!can(r)) continue
      out.push({ id: "menu:" + r.id, x: 420 + 26 + 8, y: topY + tops[n] + 1, w: wide - 16, h: 33, pad: 4, act: () => { if (r.secret) word.forceActiveFocus(); else if (r.go) r.go() }, alt: () => fly.back(), wheel: d => fly.scroll(d) })
    }
    return out
  }
  function over(x, y) { return x >= 446 && x <= 446 + wide && y >= topY && y <= topY + h }

  // ── вид ──
  z: -1
  property real r: open ? 1 : 0
  Behavior on r { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
  Rectangle {
    readonly property real grow: Math.max(0, fly.r * 2 - 1)
    x: fly.cross.u(420); y: fly.cross.u(Math.max(fly.topY + 14, Math.min(fly.topY + fly.h - 14, fly.mark_))) - 1; width: fly.cross.u(26) * grow; height: 2
    color: fly.pal.accent; visible: grow > 0
  }
  Item {
    id: plate
    x: fly.pal.snap(fly.cross.u(446) - fly.cross.u(Math.min(170, fly.wide * 0.45)) * (1 - fly.r)); y: fly.cross.u(fly.topY)
    width: fly.cross.u(fly.wide); height: fly.cross.u(fly.h)
    opacity: Math.min(1, fly.r * 1.25); visible: fly.r > 0.004
    Behavior on y { enabled: fly.r > 0.9; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on height { enabled: fly.r > 0.9; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    NdBox { anchors.fill: parent; pal: fly.pal; arm: fly.cross.u(17); thick: 1 }
    NdT { cross: fly.cross; px: 16; cy: 20; size: 12.5; w: fly.wide - 110; font.weight: Font.Medium; font.capitalization: Font.AllUppercase; text: fly.name_ }
    NdT { cross: fly.cross; edge: fly.wide - 16; cy: 20; size: 10; color: fly.pal.sub; text: fly.pal.tr("Esc back", "Esc назад") }
    Rectangle { x: 1; y: fly.cross.u(37); width: parent.width - 2; height: 1; color: fly.pal.line }
    Item {
      anchors.fill: parent; anchors.margins: 2
      clip: true
      Item {
        id: list
        x: fly.slide * fly.cross.u(56) - 2; y: -2; width: plate.width; height: plate.height
        opacity: 1 - Math.abs(fly.slide) * 0.85
        Repeater {
          model: fly.many
          Item {
            id: row
            required property int index
            readonly property var d: fly.kept[fly.lead + index] || ({})
            readonly property bool on: fly.open && fly.cross.focusId === "menu:" + d.id
            readonly property bool plain: !d.sep && !d.head
            readonly property color ink: on ? fly.pal.inv : d.off || d.still ? (d.off ? fly.pal.faint : fly.pal.sub) : fly.pal.ink
            readonly property real start: d.sub ? 28 : 12
            x: fly.cross.u(8); width: fly.cross.u(fly.wide - 16); y: fly.cross.u(fly.tops[index] || 40); height: fly.cross.u(fly.tall(d))
            Rectangle { visible: row.on; anchors.fill: parent; anchors.topMargin: 1; color: fly.pal.ink }
            Rectangle { visible: !row.on && !row.d.head; x: fly.cross.u(6); width: parent.width - 2 * x; height: 1; y: parent.height - 1; color: row.d.sep ? fly.pal.faint : fly.pal.line; opacity: 0.8 }
            NdT { visible: !!row.d.head; cross: fly.cross; px: 12; cy: 17; size: 11; gap: 1.6; color: fly.pal.sub; w: fly.wide - 40; text: String(row.d.t || "").toUpperCase() }
            NdT { id: say; visible: row.plain; cross: fly.cross; px: row.start; cy: 17; size: row.d.still ? 12.5 : 13.5; color: row.ink; text: String(row.d.t || "")
              w: fly.wide - 16 - row.start - 14 - (row.d.more ? 14 : 0) - (row.d.on !== undefined && !row.d.val ? 16 : 0) - (num.visible ? num.width / fly.cross.k + 10 : 0) }
            NdT { id: num; visible: row.plain && !!row.d.val; cross: fly.cross; edge: fly.wide - 16 - 12 - (row.d.more ? 14 : 0) - (row.d.on ? 16 : 0); cy: 17; size: 11.5; w: 190; text: String(row.d.val || ""); color: row.on ? fly.pal.mix(fly.pal.ink, fly.pal.inv, 0.6) : fly.pal.sub }
            Rectangle { visible: row.plain && !!row.d.on; x: fly.cross.u(fly.wide - 16 - 12 - 8 - (row.d.more ? 14 : 0)); y: fly.cross.u(13); width: fly.cross.u(8); height: width; color: fly.pal.accent }
            NdT { visible: row.plain && !!row.d.more; cross: fly.cross; edge: fly.wide - 16 - 12; cy: 17; size: 13; text: "›"; rotation: row.d.shut ? 90 : 0; color: row.on ? fly.pal.inv : fly.pal.sub }
          }
        }
        // пароль — одно поле на всё меню: список сетей пересобирается, а набранное остаётся
        Item {
          id: lock
          readonly property int n: fly.kept.findIndex(r => r.secret)
          readonly property var d: n >= 0 ? fly.kept[n] : null
          visible: d !== null && n >= fly.lead && n < fly.lead + fly.many
          x: fly.cross.u(8); y: fly.cross.u((fly.tops[n - fly.lead] || 40) + 1); width: fly.cross.u(fly.wide - 16); height: fly.cross.u(33)
          onDChanged: if (!d) { word.text = ""; if (word.activeFocus) fly.cross.keysBack() }
          Rectangle { anchors.fill: parent; color: fly.pal.box }
          NdT { cross: fly.cross; px: 28; cy: 17; size: 13.5; text: lock.d ? lock.d.t : "" }
          Rectangle { x: fly.cross.u(110); y: fly.cross.u(4); width: parent.width - x - fly.cross.u(8); height: fly.cross.u(25); color: "transparent"; border { width: 1; color: word.activeFocus ? fly.pal.accent : fly.pal.line } }
          TextInput {
            id: word
            readonly property bool wanted: fly.open && lock.d !== null && fly.cross.focusId === "menu:" + lock.d.id
            onWantedChanged: if (wanted) forceActiveFocus(); else if (activeFocus) fly.cross.keysBack()
            x: fly.cross.u(118); width: parent.width - x - fly.cross.u(16); anchors.verticalCenter: parent.verticalCenter
            clip: true; echoMode: TextInput.Password; passwordCharacter: "■"; color: fly.pal.ink; selectionColor: fly.pal.accent
            font { family: fly.pal.font; pixelSize: fly.cross.fs(13) }
            Keys.onPressed: e => {
              if (e.key === Qt.Key_Escape) { lock.d.cancel(); e.accepted = true }
              else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (text !== "") lock.d.go(text); e.accepted = true }
              else if (e.key === Qt.Key_Up || e.key === Qt.Key_Down) { fly.key(e.key === Qt.Key_Up ? "up" : "down"); e.accepted = true }
            }
          }
        }
      }
    }
    Rectangle {   // список длиннее меню
      visible: fly.many < fly.kept.length
      readonly property real all: plate.height - fly.cross.u(48)
      x: parent.width - fly.cross.u(4); width: 2; color: fly.pal.faint
      y: fly.cross.u(42) + all * fly.lead / Math.max(1, fly.kept.length); height: all * fly.many / Math.max(1, fly.kept.length)
    }
  }
}
