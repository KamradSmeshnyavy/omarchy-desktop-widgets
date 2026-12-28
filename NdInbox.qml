import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Центр Nodes, вправо: уведомления по программам — те, что на экране, и история Omarchy (она хранит десять последних).
// Enter — к окну программы, стрелка вправо — раскрыть группу, «Очистить» спрашивает второй раз.
Item {
  id: root
  required property var cross
  readonly property var pal: cross.pal
  property var notes: []
  property string wide: ""       // раскрытая программа
  property bool sure: false
  property int lead: 0
  Process {
    id: read
    command: ["sh", "-c", "cd \"$HOME/.local/state/omarchy/notifications\" 2>/dev/null || exit 0; for f in [0-9]*-*.json history/*.json; do [ -e \"$f\" ] && jq -c '{app, summary, body, timestamp}' \"$f\" 2>/dev/null; done; :"]
    stdout: StdioCollector {
      onStreamFinished: {
        var out = []
        text.split("\n").forEach(l => { if (l) try { out.push(JSON.parse(l)) } catch (e) {} })
        out.sort((a, b) => Number(b.timestamp) - Number(a.timestamp))
        if (JSON.stringify(out) !== JSON.stringify(root.notes)) root.notes = out
      }
    }
  }
  Timer { interval: 2500; repeat: true; triggeredOnStart: true; running: root.cross.open; onTriggered: if (!read.running) read.running = true }
  function plain(s) { return String(s || "").replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]+>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/&amp;/g, "&").trim() }
  // [{ app, n, more, body }]: первая карточка группы — самое новое
  readonly property var cards: {
    var by = {}, order = [], out = []
    notes.forEach(n => { var a = String(n.app || "—"); if (!by[a]) { by[a] = []; order.push(a) } by[a].push(n) })
    order.forEach(a => {
      var list = by[a]
      ;(a === wide ? list : list.slice(0, 1)).forEach((n, i) => {
        var body = plain(n.body), lines = body === "" ? 0 : body.length > 52 || body.indexOf("\n") !== -1 ? 2 : 1
        out.push({ app: a, n: n, more: i === 0 && a !== wide ? list.length - 1 : 0, body: body, h: [56, 75, 91][lines] })
      })
    })
    return out
  }
  Connections { target: root.cross; function onOpenChanged() { root.sure = false; if (!root.cross.open) { root.wide = ""; root.lead = 0 } } }
  onCardsChanged: lead = Math.max(0, Math.min(lead, cards.length - 1))
  // карточки, что помещаются, начиная с lead; под ними кнопка
  readonly property var shown: {
    var out = [], y = 56
    for (var i = lead; i < cards.length; i++) {
      if (y + cards[i].h > 366) break
      out.push({ i: i, y: y, c: cards[i] }); y += cards[i].h + 8
    }
    return out
  }
  readonly property real clearY: shown.length ? shown[shown.length - 1].y + shown[shown.length - 1].c.h + 8 : 56
  readonly property string first: shown.length ? "inbox:" + shown[0].i : "inbox:none"
  readonly property var cells: {
    var out = shown.map(s => ({ id: "inbox:" + s.i, x: 18, y: s.y, w: 384, h: s.c.h, pad: 6, act: () => root.jump(s.c.app), alt: () => root.fold(s.c.app), wheel: d => root.roll(-d) }))
    if (cards.length) out.push({ id: "inbox:clear", x: 18, y: clearY, w: 384, h: 34, pad: 5, act: () => root.wipe() })
    else out.push({ id: "inbox:none", x: 18, y: 56, w: 384, h: 75, pad: 6, act: () => {} })
    return out
  }
  function fold(a) { wide = wide === a ? "" : a }
  function roll(d) { lead = Math.max(0, Math.min(cards.length - 1, lead + d)); }
  function key(id, dir) {
    if (id !== "inbox:clear") sure = false
    var i = Number(id.split(":")[1])
    if (isNaN(i)) { if (dir === "up" && id === "inbox:clear" && shown.length) { cross.focusId = "inbox:" + shown[shown.length - 1].i; return true } return false }
    var c = cards[i]
    if (dir === "right" && c) { if (c.more > 0) fold(c.app); return true }
    if (dir === "left" && c && wide === c.app) { wide = ""; var j = cards.findIndex(z => z.app === c.app); if (j < lead) lead = j; cross.focusId = "inbox:" + j; return true }
    if (dir === "down" && i + 1 < cards.length) { while (!shown.some(s => s.i === i + 1)) lead++; cross.focusId = "inbox:" + (i + 1); return true }
    if (dir === "up" && i > 0) { if (i - 1 < lead) lead = i - 1; cross.focusId = "inbox:" + (i - 1); return true }
    return false
  }
  function jump(app) {
    var a = String(app).toLowerCase().replace(/[^a-z0-9а-я]/g, "")
    var w = a === "" ? null : Hyprland.toplevels.values.find(t => {
      var o = t.lastIpcObject || {}, c = String(o.class || (t.wayland ? t.wayland.appId : "") || "").toLowerCase().replace(/[^a-z0-9а-я]/g, "")
      return c !== "" && (c.indexOf(a) !== -1 || a.indexOf(c) !== -1)
    })
    if (!w) return
    cross.close()
    Hyprland.dispatch("hl.dsp.focus({ window = \"address:0x" + String(w.address).replace(/^0x/, "") + "\" })")
  }
  Timer { interval: 4000; running: root.sure; onTriggered: root.sure = false }
  function wipe() {
    if (!sure) { sure = true; return }
    sure = false; notes = []; lead = 0; cross.focusId = "inbox:none"
    Quickshell.execDetached(["sh", "-c", "omarchy-shell notifications dismissAll; sleep 0.3; omarchy-shell notifications clear"])
  }

  NdBox { anchors.fill: parent; pal: root.pal; arm: root.cross.u(17); thick: 2 }
  NdDots { x: root.cross.u(20); y: root.cross.u(17); text: root.pal.tr("INBOX", "ВХОДЯЩИЕ"); pitch: root.pal.snap(2.85 * root.cross.k); dot: Math.max(1.5, root.pal.snap(2.1 * root.cross.k)); advance: root.pal.snap(17 * root.cross.k)
    on: root.cross.within("inbox") ? root.pal.accent : root.pal.ink }
  NdT { cross: root.cross; tech: true; edge: 402; cy: 24; size: 12; gap: 1; text: root.notes.length; color: root.pal.sub }
  Repeater {
    model: root.shown
    Rectangle {
      id: card
      required property var modelData
      readonly property var c: modelData.c
      x: root.cross.u(18); y: root.cross.u(modelData.y); width: root.cross.u(384); height: root.cross.u(c.h)
      color: "transparent"; border { width: 1; color: root.pal.line }
      NdT { cross: root.cross; tech: true; px: 12; cy: 16; size: 12; gap: 2; w: 280; text: String(card.c.app).toUpperCase(); color: root.pal.sub }
      NdT { visible: card.c.more > 0; cross: root.cross; tech: true; edge: 372; cy: 16; size: 12; gap: 1; text: "+ " + card.c.more; color: root.pal.sub }
      NdT { cross: root.cross; px: 12; cy: 37; size: 14.5; w: 360; text: root.plain(card.c.n.summary).replace(/\s+/g, " "); font.weight: Font.Medium }
      Text {
        x: root.cross.u(12); y: root.cross.u(49); width: root.cross.u(360)
        text: card.c.body; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; lineHeight: root.cross.u(16); lineHeightMode: Text.FixedHeight
        color: root.pal.sub; font { family: root.pal.font; pixelSize: root.cross.fs(12) }
      }
    }
  }
  Rectangle {
    visible: root.cards.length > 0
    x: root.cross.u(18); y: root.cross.u(root.clearY); width: root.cross.u(384); height: root.cross.u(34)
    color: root.sure ? root.pal.ink : "transparent"; border { width: 1; color: root.pal.line }
    NdT { cross: root.cross; tech: true; cx: 192; cy: 17; size: 12; gap: 2; color: root.sure ? root.pal.inv : root.pal.sub
      text: root.sure ? root.pal.tr("PRESS AGAIN TO CLEAR", "ЕЩЁ РАЗ — ОЧИСТИТЬ") : root.pal.tr("CLEAR ALL", "ОЧИСТИТЬ ВСЁ") }
  }
  NdT { visible: root.cards.length > 0 && root.lead + root.shown.length < root.cards.length; cross: root.cross; cx: 210; cy: 404; size: 11; color: root.pal.faint; text: root.pal.tr("more below: ", "ниже ещё ") + (root.cards.length - root.lead - root.shown.length) }
  NdT { visible: root.cards.length === 0; cross: root.cross; cx: 210; cy: 93; size: 13; color: root.pal.sub; text: root.pal.tr("No notifications", "Уведомлений нет") }
}
