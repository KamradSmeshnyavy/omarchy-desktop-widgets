import QtQuick

// «Расшифровка» текста HEX: новая строка проступает слева направо через шестнадцатеричные цифры, 30 кадров в секунду.
// Сменилось меньше трети знаков (спиннер в заголовке, счётчик) — сразу новый текст, без эффекта. key — то, чей это текст
// (окно, стол): сменился key — эффект обязателен. Включение — pal.decode. Одинаковый файл в bar/modules и widgets.
Item {
  id: hx
  required property var pal
  property string value: ""
  property var key: null
  property bool shown: true       // панель открылась — проступить заново

  property alias color: label.color
  property alias font: label.font
  property alias elide: label.elide
  property string text: ""
  Text {
    id: label
    anchors.fill: parent
    text: hx.text
    color: hx.pal.fg
    font.family: hx.pal.font; font.pixelSize: hx.pal.size
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
  }
  // ширина — сразу по новому тексту: соседи не дёргаются
  TextMetrics { id: tm; font: label.font; text: hx.value }
  implicitWidth: Math.ceil(tm.advanceWidth)
  implicitHeight: label.implicitHeight

  property string from: ""
  property string to: ""
  property bool must: true
  property int step: 0
  readonly property int steps: 5 + Math.round(Math.min(to.length, 48) / 8)   // 0.16 … 0.36 с
  function near(a, b) {
    var n = Math.max(a.length, b.length), d = 0
    for (var i = 0; i < n; i++) if (a[i] !== b[i]) d++
    return d < n / 3
  }
  function go() {
    if (typeof near !== "function") return   // строку уже разбирают
    if (value === to && !must) return
    var jump = pal.decode === "off" || !visible || !shown || (!must && near(value, to))
    from = must && value === to ? "" : tick.running ? text : to
    to = value; must = false
    if (jump) { tick.stop(); text = to; return }
    step = 0; tick.restart(); draw()
  }
  function draw() { text = pal.scramble(to, step / steps, from) }
  onValueChanged: Qt.callLater(go)
  onKeyChanged: { must = true; Qt.callLater(go) }
  onShownChanged: if (shown) { must = true; Qt.callLater(go) }
  property bool calm: false       // появиться без эффекта (соседние столы, когда список пересоздан)
  Component.onCompleted: { if (calm) { to = text = value; must = false } else go() }
  Timer {
    id: tick
    interval: 33; repeat: true
    onTriggered: { hx.step++; hx.draw(); if (hx.step >= hx.steps) stop() }
  }
}
