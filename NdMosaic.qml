import QtQuick

// Обложка мозаикой 20×16, как в Spotify Story: столбцы загораются по спектру, удар — вспышка (shaders/ndmosaic.frag); два угла
// вокруг светятся в такт. Без обложки — та же сетка одним спектром. Общая для Story (NdStory) и плеера (NdPlay).
// u — перевод пикселей видео в точки, место — 480×384; sound — NdSound, tone — цвет обложки (NdTone).
Item {
  id: m
  required property var win               // { u, pal }
  required property var sound
  property string art: ""
  property color tone: win.pal.accent
  property color back: win.pal.win
  property real beat: 0
  property real calm: 0                   // 1 — обложка целиком в цвете, без такта
  property real come: 1                   // 0…1 — слетается при появлении
  readonly property var levels: sound ? sound.levels : []
  readonly property var peaks: sound ? sound.peaks : []
  readonly property bool there: cover.status === Image.Ready
  width: win.u(480); height: win.u(384)

  Image { id: cover; visible: false; source: m.art; sourceSize { width: 320; height: 320 } fillMode: Image.PreserveAspectCrop; asynchronous: true; width: 80; height: 64 }
  ShaderEffectSource { id: small; visible: false; sourceItem: cover; width: 80; height: 64; textureSize: Qt.size(80, 64); smooth: false }
  ShaderEffect {
    visible: m.there
    anchors.fill: parent
    readonly property var source: small
    readonly property real fill: 16 / 24
    readonly property real come: m.come
    readonly property real beat: m.beat
    readonly property real dim: m.win.pal.light ? 0.3 : 0.34
    readonly property color back: m.back
    readonly property color cap: m.win.pal.mix(m.back, m.win.pal.ink, 0.86)
    function lv(i, peaks) { var L = peaks ? m.peaks : m.levels, calm = m.calm, f = j => { var v = Math.pow(Math.min(1, (L[j] || 0) * 1.15), 0.8); return peaks ? (calm > 0 ? 0 : v) : Math.max(v * (1 - calm), calm) }; return Qt.vector4d(f(i), f(i + 1), f(i + 2), f(i + 3)) }
    readonly property vector4d l0: lv(0)
    readonly property vector4d l1: lv(4)
    readonly property vector4d l2: lv(8)
    readonly property vector4d l3: lv(12)
    readonly property vector4d l4: lv(16)
    readonly property vector4d p0: lv(0, true)
    readonly property vector4d p1: lv(4, true)
    readonly property vector4d p2: lv(8, true)
    readonly property vector4d p3: lv(12, true)
    readonly property vector4d p4: lv(16, true)
    fragmentShader: Qt.resolvedUrl("shaders/ndmosaic.frag.qsb")
  }
  Grid {
    visible: !m.there; columns: 20; spacing: m.win.u(8); opacity: m.come
    Repeater { model: 320; Rectangle { required property int index; width: m.win.u(16); height: width; color: 16 - Math.floor(index / 20) <= Math.round((m.levels[index % 20] || 0) * 16) ? m.tone : m.win.pal.line } }
  }
  component Arm: Rectangle { color: m.tone; opacity: (0.3 + 0.7 * m.beat) * m.come }
  Arm { x: m.win.u(424); y: m.win.u(-9); width: m.win.u(60); height: Math.max(1, m.win.u(1.6)) }
  Arm { x: m.win.u(484) - width; y: m.win.u(-9); width: Math.max(1, m.win.u(1.6)); height: m.win.u(57) }
  Arm { x: m.win.u(-13); y: m.win.u(392) - height; width: m.win.u(60); height: Math.max(1, m.win.u(1.6)) }
  Arm { x: m.win.u(-13); y: m.win.u(335); width: Math.max(1, m.win.u(1.6)); height: m.win.u(57) }
}
