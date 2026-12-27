import QtQuick
import QtQuick.Shapes

// Знак стихии Guardian: своя геометрия на поле ±24, та же, что в rices/guardian/walls.py (EMBLEMS).
// kind — эмблема (GdPal.emblem), color — цвет, hole — цвет выреза (под знаком). Одинаковый файл во всех плагинах.
Item {
  id: mark
  property string kind: "neutral"
  property color color: "#ffffff"
  property color hole: "#000000"
  implicitWidth: 24; implicitHeight: 24

  function ring(r) { return "M" + -r + " 0A" + r + " " + r + " 0 1 0 " + r + " 0A" + r + " " + r + " 0 1 0 " + -r + " 0Z" }
  // [линии, толщина, заливка, вырез]
  readonly property var art: ({
    neutral: [ring(15), 5, ring(4.5), ""],
    solar: ["", 0, "M0 -22C5 -12 15 -8 15 5A15 15 0 0 1 -15 5C-15 -3 -9 -7 -8 -13C-3 -10 0 -14 0 -22Z", "M-6 7A6 6 0 1 0 6 7A6 6 0 1 0 -6 7Z"],
    arc: ["", 0, "M4 -23L-14 4H-3L-6 23L14 -6H3Z", ""],
    "void": ["M14 -13A19 19 0 1 0 19 3", 5, ring(6.5), ""],
    stasis: ["", 0, "M-3 -22L-15 -2L-9 16L-1 4ZM5 -15L2 8L8 21L16 0Z", ""],
    strand: ["M-17 -12C-3 -22 3 -2 17 -12M-17 1C-3 -9 3 11 17 1M-17 14C-3 4 3 24 17 14", 4.5, "", ""],
    prismatic: ["M0 -21L19 12H-19Z", 4, "M0 -6L7 6H-7Z", ""],
    light: ["M0 -20V20M-20 0H20M-13 -13L13 13M13 -13L-13 13", 4, "", ""]
  })[kind] || [ring(15), 5, ring(4.5), ""]

  Item {
    width: 48; height: 48
    anchors.centerIn: parent
    scale: Math.min(mark.width, mark.height) / 48
    Shape {
      x: 24; y: 24
      preferredRendererType: Shape.CurveRenderer
      ShapePath { strokeWidth: -1; fillColor: mark.color; PathSvg { path: mark.art[2] } }
      ShapePath { strokeWidth: -1; fillColor: mark.hole; PathSvg { path: mark.art[3] } }
      ShapePath { strokeWidth: mark.art[1] || -1; strokeColor: mark.color; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; PathSvg { path: mark.art[0] } }
    }
  }
}
