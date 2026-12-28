import QtQuick

// Главный цвет обложки: картинка ужимается до 16×16, берётся самый насыщенный цвет средней яркости. Серая обложка — base.
Canvas {
  id: root
  property string art: ""
  property color base: "#e8752a"
  property bool light: false
  property color tone: base
  width: 16; height: 16; opacity: 0
  property string kept: ""
  function take() {
    if (kept !== "" && kept !== art) unloadImage(kept)
    kept = art
    if (art === "") { tone = base; return }
    if (isImageLoaded(art)) requestPaint(); else loadImage(art)
  }
  onAvailableChanged: if (available) take()
  onArtChanged: if (available) take()
  onImageLoaded: requestPaint()
  onPaint: {
    if (art === "" || !isImageLoaded(art)) return
    var g = getContext("2d"); g.reset(); g.drawImage(art, 0, 0, 16, 16)
    var d = g.getImageData(0, 0, 16, 16).data, bins = {}, best = null
    for (var i = 0; i < d.length; i += 4) {
      var c = Qt.rgba(d[i] / 255, d[i + 1] / 255, d[i + 2] / 255, 1), s = c.hsvSaturation, v = c.hsvValue
      if (s < 0.35 || v < 0.35) continue
      var b = Math.floor(c.hsvHue * 12), o = bins[b] || (bins[b] = { w: 0, r: 0, g: 0, b: 0 }), w = s * s * v
      o.w += w; o.r += c.r * w; o.g += c.g * w; o.b += c.b * w
    }
    for (var k in bins) if (!best || bins[k].w > best.w) best = bins[k]
    if (!best || best.w < 2) { tone = base; return }
    var t = Qt.rgba(best.r / best.w, best.g / best.w, best.b / best.w, 1)
    // на тёмном — ярче, на светлом — темнее: цветом рисуются полосы и столбики
    tone = Qt.hsva(t.hsvHue, Math.min(1, Math.max(0.55, t.hsvSaturation * 1.1)), light ? Math.min(0.72, t.hsvValue) : Math.max(0.78, t.hsvValue), 1)
  }
}
