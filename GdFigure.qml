import QtQuick
import QtQuick.Shapes

// Фигура в центре экрана персонажа Guardian (Super+M): core — гранёное ядро с осколками, emblem — гранёный знак стихии,
// laptop — ноутбук. Своя геометрия на поле ±240; at — сдвиг взгляда −1…1 (слои расходятся за курсором).
Item {
  id: f
  required property var pal
  property string kind: "core"
  property point at: Qt.point(0, 0)
  property real beat: 0             // 0…1 — осколки плывут вокруг ядра
  width: 480; height: 480
  readonly property color base: pal.light ? "#eef0f0" : "#0e1115"
  readonly property color edge: pal.light ? Qt.rgba(0.06, 0.08, 0.1, 0.42) : Qt.rgba(1, 1, 1, 0.5)
  function m(c, k) { return pal.mix(base, c, k / 100) }

  component Poly: ShapePath {
    property string d: ""
    strokeColor: f.edge; strokeWidth: 1; joinStyle: ShapePath.RoundJoin
    PathSvg { path: d }
  }
  component Layer: Item { property real k: 0; x: 240 + f.at.x * k; y: 240 + f.at.y * k }

  // ── ядро ──
  Item {
    anchors.fill: parent; visible: f.kind === "core"
    Layer { k: 26
      Shape { y: 5 * Math.sin(f.beat * 2 * Math.PI); preferredRendererType: Shape.CurveRenderer
        Poly { d: "M-92 -120L-70 -60L-78 40L-104 -20Z"; fillColor: f.m(f.pal.accent, 26) }
        Poly { d: "M80 66L62 70L36 130L52 146Z"; fillColor: f.m(f.pal.accent2, 24) } }
      Shape { y: -5 * Math.sin(f.beat * 2 * Math.PI + 0.9); preferredRendererType: Shape.CurveRenderer
        Poly { d: "M96 -112L76 -56L70 34L108 -26Z"; fillColor: f.m(f.pal.accent, 26) }
        Poly { d: "M-84 74L-62 66L-34 128L-50 150Z"; fillColor: f.m(f.pal.accent2, 24) } }
    }
    Layer { k: 10
      Shape { preferredRendererType: Shape.CurveRenderer
        Poly { d: "M0 -190L-62 -46L-6 -22Z"; fillColor: f.m(f.pal.accent, 58) }
        Poly { d: "M0 -190L-6 -22L66 -52Z"; fillColor: f.m(f.pal.accent, 34) }
        Poly { d: "M-62 -46L-6 -22L-14 70Z"; fillColor: f.m(f.pal.accent2, 44) }
        Poly { d: "M-6 -22L66 -52L52 58Z"; fillColor: f.m(f.pal.accent2, 20) }
        Poly { d: "M-6 -22L-14 70L52 58Z"; fillColor: f.m(f.pal.accent, 30) }
        Poly { d: "M-62 -46L-52 48L-14 70Z"; fillColor: f.m(f.pal.accent, 64) }
        Poly { d: "M-52 48L-14 70L0 210Z"; fillColor: f.m(f.pal.accent2, 40) }
        Poly { d: "M-14 70L52 58L0 210Z"; fillColor: f.m(f.pal.accent, 16) } }
      Rectangle { x: -34; y: -26; width: 60; height: 60; radius: 30; color: f.pal.alpha(f.pal.accent, 0.28) }
      Rectangle { x: -19; y: -11; width: 30; height: 30; radius: 15; color: "#ffffff"; opacity: 0.9 + 0.1 * Math.sin(f.beat * 4 * Math.PI) }
    }
  }
  // ── знак ──
  Item {
    anchors.fill: parent; visible: f.kind === "emblem"
    Layer { k: 8
      Shape { preferredRendererType: Shape.CurveRenderer
        Poly { strokeWidth: -1; d: "M0 -200L-200 0H0Z"; fillColor: f.m(f.pal.accent, 50) }
        Poly { strokeWidth: -1; d: "M0 -200L200 0H0Z"; fillColor: f.m(f.pal.accent, 34) }
        Poly { strokeWidth: -1; d: "M0 200L-200 0H0Z"; fillColor: f.m(f.pal.accent2, 36) }
        Poly { strokeWidth: -1; d: "M0 200L200 0H0Z"; fillColor: f.m(f.pal.accent2, 20) }
        Poly { fillColor: "transparent"; strokeWidth: 2; d: "M0 -200L200 0L0 200L-200 0Z" }
        Poly { fillColor: "transparent"; strokeColor: f.pal.alpha(f.pal.bright, 0.22); d: "M0 -182L182 0L0 182L-182 0Z" }
        Poly { fillColor: "transparent"; strokeWidth: 2; d: "M0 -222L24 -198M0 -222L-24 -198M0 222L24 198M0 222L-24 198M222 0L198 24M222 0L198 -24M-222 0L-198 24M-222 0L-198 -24" } }
    }
    Layer { k: 18; GdMark { x: -75; y: -75; width: 150; height: 150; kind: f.pal.emblem; color: "#ffffff"; hole: f.m(f.pal.accent, 40) } }
  }
  // ── ноутбук ──
  Item {
    anchors.fill: parent; visible: f.kind === "laptop"
    Layer { k: 8
      Shape { preferredRendererType: Shape.CurveRenderer
        Poly { strokeWidth: 2; d: "M-184 -168H184L190 48H-190Z"; fillColor: f.m(f.pal.accent, 24) }
        Poly { d: "M-170 -154H170L175 34H-175Z"; fillColor: f.m(f.pal.accent2, 14) }
        Poly { strokeWidth: -1; d: "M-170 -154H60L-60 34H-175Z"; fillColor: f.pal.alpha(f.m(f.pal.accent, 38), 0.55) }
        Poly { strokeWidth: 2; d: "M-190 52H190L238 184H-238Z"; fillColor: f.m(f.pal.accent, 30) }
        Poly { d: "M-238 184H238V194H-238Z"; fillColor: f.m(f.pal.accent2, 34) }
        Poly { d: "M-52 146H52L56 176H-56Z"; fillColor: f.m(f.pal.accent2, 18) }
        Poly {
          strokeWidth: -1; fillColor: f.pal.alpha(f.pal.bright, 0.34)
          d: {
            var k = ""
            for (var y = 0; y < 5; y++) { var w = 168 + y * 6, yy = 74 + y * 13
              for (var i = 0; i < 13; i++) k += "M" + (-w + i * 2 * w / 13 + 2) + " " + yy + "H" + (-w + (i + 1) * 2 * w / 13 - 2) + "V" + (yy + 9) + "H" + (-w + i * 2 * w / 13 + 2) + "Z" }
            return k
          }
        } }
      Rectangle { x: -5; y: 99; width: 10; height: 10; radius: 5; color: "#e5484d" }
    }
    Layer { k: 18; GdMark { x: -46; y: -106; width: 92; height: 92; kind: f.pal.emblem; color: "#ffffff"; hole: f.m(f.pal.accent, 30) } }
  }
}
