import QtQuick
import QtQuick.Shapes

// Значки Guardian: гранёные силуэты на поле ±24 — свет слева, тень справа, как у курсора; мотив — ромб. Рисунок свой.
// kind — значок (список — art), level — сколько частей горит (wifi, vol: 0…2), color — цвет.
// Слои: lit — в полный цвет, soft — грань в тени, dim — погасшее, line / dash — линии (горящие и погасшие).
// Одинаковый файл во всех плагинах.
Item {
  id: ic
  property string kind: ""
  property int level: 2
  property color color: "#ffffff"
  property real size: 20
  implicitWidth: size; implicitHeight: size

  function dia(x, y, r) { return "M" + x + " " + (y - r) + "L" + (x + r) + " " + y + "L" + x + " " + (y + r) + "L" + (x - r) + " " + y + "Z" }
  function tone(k) { return Qt.rgba(color.r, color.g, color.b, color.a * k) }

  readonly property var art: {
    var L = level, on = (n, p) => L >= n ? p : "", off = (n, p) => L >= n ? "" : p
    switch (kind) {
      // ── связь ──
      case "wifi": return { lit: dia(0, 14, 8), w: 5.5,
        line: on(1, "M-12.5 3L-5.5 -4H5.5L12.5 3") + on(2, "M-21.5 -5L-10 -16.5H10L21.5 -5"),
        dash: off(1, "M-12.5 3L-5.5 -4H5.5L12.5 3") + off(2, "M-21.5 -5L-10 -16.5H10L21.5 -5") }
      case "wifi-off": return { dim: dia(0, 14, 8), w: 5.5, dash: "M-12.5 3L-5.5 -4H5.5L12.5 3M-21.5 -5L-10 -16.5H10L21.5 -5", line: "M-17 17L17 -17" }
      case "wired": return { lit: "M0 12H-8L-17 3V-19H-10V-10H-5V-19H0Z", soft: "M0 12H8L17 3V-19H10V-10H5V-19H0Z", w: 5.5, line: "M0 11V23" }
      case "bt": return { w: 4.6, line: "M-11 -10.5L10.5 10L0 19V-19L10.5 -10L-11 10.5" }
      case "bt-on": return { w: 4.6, line: "M-11 -10.5L10.5 10L0 19V-19L10.5 -10L-11 10.5", lit: dia(-18, 0, 5) + dia(18, 0, 5) }
      case "bt-off": return { w: 4.6, dash: "M-11 -10.5L10.5 10L0 19V-19L10.5 -10L-11 10.5", line: "M-17 17L17 -17" }
      case "vpn": return { lit: "M0 -23L-19 -15V3L0 23V9L-8 1L0 -7Z", soft: "M0 -23L19 -15V3L0 23V9L8 1L0 -7Z" }
      case "vpn-off": return { w: 4.4, line: "M0 -20L16.5 -13V2L0 19.5L-16.5 2V-13ZM-6 -6L6 6M6 -6L-6 6" }
      case "down": return { lit: "M0 22L-19 3H-6V-20H0Z", soft: "M0 22L19 3H6V-20H0Z" }
      case "up": return { lit: "M0 -22L-19 -3H-6V20H0Z", soft: "M0 -22L19 -3H6V20H0Z" }
      // ── звук ──
      case "vol": return { lit: "M-22 -7H-14L0 -19V0H-22Z", soft: "M-22 7H-14L0 19V0H-22Z", w: 4.6,
        line: on(1, "M6.5 -8L12 0L6.5 8") + on(2, "M13.5 -16L22 0L13.5 16"), dash: off(1, "M6.5 -8L12 0L6.5 8") + off(2, "M13.5 -16L22 0L13.5 16") }
      case "vol-off": return { lit: "M-22 -7H-14L0 -19V0H-22Z", soft: "M-22 7H-14L0 19V0H-22Z", w: 4.6, line: "M7 -7L21 7M21 -7L7 7" }
      case "mic": return { lit: "M0 -23L-8 -17V-2L0 4Z", soft: "M0 -23L8 -17V-2L0 4Z", w: 4.4, line: "M-15 -4V3L0 13L15 3V-4M0 13V23" }
      case "mic-off": return { soft: "M0 -23L-8 -17V-2L0 4L8 -2V-17Z", w: 4.4, dash: "M-15 -4V3L0 13L15 3V-4M0 13V23", line: "M-17 17L17 -17" }
      case "play": return { lit: "M-13 -20L19 0H-13Z", soft: "M-13 20L19 0H-13Z" }
      case "pause": return { lit: "M-15 -19H-4V19H-15Z", soft: "M4 -19H15V19H4Z" }
      case "next": return { lit: "M-19 -17L-1 0H-19ZM-1 -17L17 0H-1ZM16 -17H21V17H16Z", soft: "M-19 17L-1 0H-19ZM-1 17L17 0H-1Z" }
      case "prev": return { lit: "M19 -17L1 0H19ZM1 -17L-17 0H1ZM-16 -17H-21V17H-16Z", soft: "M19 17L1 0H19ZM1 17L-17 0H1Z" }
      // ── сообщения ── энграмма: добыча, которую ещё не открыли
      case "msg": return { lit: "M0 -11L11 7H-11ZM0 -22L-19 -11L0 -11Z", soft: "M0 -22L19 -11H0ZM-19 -11L-11 7L0 -11ZM-11 7H11L0 22Z", dim: "M19 -11L11 7L0 -11ZM-19 -11V11L-11 7ZM19 -11V11L11 7ZM-19 11L0 22L-11 7ZM19 11L0 22L11 7Z" }
      case "msg-off": return { w: 4, dash: "M0 -19.5L17 -9.7V9.7L0 19.5L-17 9.7V-9.7Z", line: "M-9 0H9" }
      case "mail": return { lit: "M-21 -14H21L0 4Z", soft: "M-21 -8V15H21V-8L0 10Z" }
      case "tray": return { lit: dia(0, -12.5, 9.5) + dia(-12.5, 0, 9.5), soft: dia(12.5, 0, 9.5), dim: dia(0, 12.5, 9.5) }
      // ── железо ──
      case "cpu": return { lit: "M-14 -14H0V-7L-7 0L0 7V14H-14Z", soft: "M14 -14H0V-7L7 0L0 7V14H14Z", w: 4, line: "M-7 -22V-14M7 -22V-14M-7 14V22M7 14V22M-22 -7H-14M-22 7H-14M14 -7H22M14 7H22" }
      case "mem": return { lit: "M-22 -13H22V-6L18 -2L22 2V6H-22V2L-18 -2L-22 -6ZM-14 -7V1H-8V-7ZM-3 -7V1H3V-7ZM8 -7V1H14V-7Z", soft: "M-20 9H-12V15H-20ZM-9 9H-2V15H-9ZM2 9H9V15H2ZM12 9H20V15H12Z" }
      case "disk": return { lit: "M-17 -20H17L21 -14L17 -8H-17L-21 -14Z", soft: "M-17 -6H17L21 0L17 6H-17L-21 0Z", dim: "M-17 8H17L21 14L17 20H-17L-21 14Z" }
      case "temp": return { lit: "M0 1L-11 12L0 23Z", soft: "M0 1L11 12L0 23Z", w: 3.8, line: "M-6 5V-16L0 -21.5L6 -16V5", dim: "M-2 -10H2V4H-2Z" }
      case "battery": return { lit: "M6 -23L-15 4H1Z", soft: "M-6 23L15 -4H-1Z" }
      // ── экран и питание ──
      case "bright": return { lit: "M0 -10L-10 0L0 10Z", soft: "M0 -10L10 0L0 10Z", w: 4.4, line: "M0 -23V-15M0 15V23M-23 0H-15M15 0H23M-16 -16L-10.5 -10.5M16 16L10.5 10.5M16 -16L10.5 -10.5M-16 16L-10.5 10.5" }
      case "night": return { lit: "M5 -22L-11 -16L-20 0H-7L-4 -10Z", soft: "M5 22L-11 16L-20 0H-7L-4 10ZM12 -9L16 0L12 9L8 0Z" }
      case "awake": return { lit: dia(0, 0, 7), w: 4.2, line: "M-20.5 0L0 -14.5L20.5 0L0 14.5Z" }
      case "power": return { w: 5.2, line: "M-9 -14L-18 -5V8L-8 18.5H8L18 8V-5L9 -14M0 -23V-2" }
      case "lock": return { lit: "M-17 -4H0V4L-4 8L0 12V21H-11L-17 15Z", soft: "M17 -4H0V4L4 8L0 12V21H11L17 15Z", w: 4.8, line: "M-10 -4V-13L-4 -19.5H4L10 -13V-4" }
      case "logout": return { w: 4.8, line: "M2 -19H-17V19H2M-7 0H18M10 -9L19 0L10 9" }
      case "restart": return { w: 5, line: "M12 -13L5 -18H-6L-17 -7V7L-6 18H6L17 7V1", lit: "M8 -22H22V-8Z" }
      case "gear": return { w: 4, line: "M-22 -14H22M-22 0H22M-22 14H22", lit: dia(-9, -14, 7.5) + dia(9, 0, 7.5) + dia(-4, 14, 7.5) }
      // ── Директор ──
      case "cal": return { lit: "M-19 -17H19V-8H-19Z", soft: "M-19 -4H-9V5H-19ZM-5 -4H5V5H-5ZM9 -4H19V5H9ZM-19 9H-9V18H-19Z", dim: "M-5 9H5V18H-5ZM9 9H19V18H9Z", w: 4.4, line: "M-10 -23V-14M10 -23V-14" }
      case "clock": return { w: 4.4, line: "M-8 -19.5H8L19.5 -8V8L8 19.5H-8L-19.5 8V-8ZM0 -12V1L8 7" }
      case "sun": return { lit: "M0 -11L-8 -8L-11 0L-8 8L0 11Z", soft: "M0 -11L8 -8L11 0L8 8L0 11Z", w: 4.4, line: "M0 -23V-16M0 16V23M-23 0H-16M16 0H23M-16 -16L-12 -12M16 16L12 12M16 -16L12 -12M-16 16L-12 12" }
      case "cloud": return { lit: "M-22 11V3L-13 -5L-6 -14H4V11Z", soft: "M4 -14L12 -5H17L22 1V11H4Z" }
      case "rain": return { lit: "M-22 3V-4L-13 -11L-6 -20H4V3Z", soft: "M4 -20L12 -11H17L22 -5V3H4Z", w: 4.2, line: "M-11 8L-15 19M2 8L-2 19M15 8L11 19" }
      case "snow": return { w: 4.2, line: "M0 -22V22M-19 -11L19 11M19 -11L-19 11", lit: dia(0, 0, 8) }
      case "storm": return { lit: "M-22 3V-4L-13 -11L-6 -20H4V3Z", soft: "M4 -20L12 -11H17L22 -5V3H4Z", bolt: "M4 5L-7 14H0L-4 23L8 12H1Z" }
      case "fog": return { w: 4.6, line: "M-21 -12H12M-12 0H21M-21 12H8" }
      case "shuffle": return { w: 5, line: "M-21 -11H-11L9 11H12M-21 11H-11L-6 5.5M4 -5.5L9 -11H12", lit: "M11 -19L22 -11L11 -3ZM11 3L22 11L11 19Z" }
      case "loop": return { w: 5, line: "M-18 2V-11H9M18 -2V11H-9", lit: "M7 -20L19 -11L7 -2ZM-7 20L-19 11L-7 2Z" }
      case "desk": return { w: 4.4, line: "M-21 -17H21V10H-21ZM-9 19H9M0 10V19", lit: "M-15 -11H-2V4H-15Z", soft: "M2 -11H15V-5H2ZM2 -2H15V4H2Z" }
      case "folder": return { lit: "M-21 -16H-6L-1 -10H21V-5H-21Z", soft: "M-21 -2H21V16H-21Z" }
      case "box": return { lit: "M0 -22L-19 -12L0 -2L19 -12Z", soft: "M-19 -8L-2 1V22L-19 12Z", dim: "M19 -8L2 1V22L19 12Z" }
      case "copies": return { lit: "M-20 -20H8V8H-20Z", soft: "M12 -12H20V20H-12V12H12Z" }
      case "check": return { lit: "M-20 1L-13 -6L-5 2V17Z", soft: "M-5 17V2L14 -17L21 -10Z" }
      case "flag": return { lit: "M-14 -20H2V4H-14Z", soft: "M2 -15H18L12 -4L18 8H2Z", w: 4.6, line: "M-15 -22V23" }
      case "search": return { w: 5, line: "M-6 -20L6 -14V0L-6 6L-18 0V-14ZM4 4L18 18" }
      case "apps": return { lit: "M-19 -19H-3V-3H-19ZM-19 3H-3V19H-19Z", soft: "M3 -19H19V-3H3Z", dim: "M3 3H19V19H3Z" }
      case "music": return { lit: dia(-9, 13, 9) + "M-4 -18L18 -23V-14L-4 -9Z", soft: dia(13, 8, 9), w: 4.4, line: "M-2.2 13V-16M19.8 8V-21" }
    }
    return { lit: dia(0, 0, 12) }   // нет такого — просто ромб
  }

  Item {
    width: 48; height: 48
    anchors.centerIn: parent
    scale: Math.min(ic.width, ic.height) / 48
    Shape {
      x: 24; y: 24
      preferredRendererType: Shape.CurveRenderer
      ShapePath { strokeWidth: -1; fillColor: ic.tone(0.28); PathSvg { path: ic.art.dim || "" } }
      ShapePath { strokeWidth: -1; fillColor: ic.tone(0.58); PathSvg { path: ic.art.soft || "" } }
      ShapePath { strokeWidth: -1; fillColor: ic.color; PathSvg { path: (ic.art.lit || "") + (ic.art.bolt || "") } }
      ShapePath { strokeWidth: ic.art.dash ? ic.art.w : -1; strokeColor: ic.tone(0.3); fillColor: "transparent"; capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin; PathSvg { path: ic.art.dash || "" } }
      ShapePath { strokeWidth: ic.art.line ? ic.art.w : -1; strokeColor: ic.color; fillColor: "transparent"; capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin; PathSvg { path: ic.art.line || "" } }
    }
  }
}
