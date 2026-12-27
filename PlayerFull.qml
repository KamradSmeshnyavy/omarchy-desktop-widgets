import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// Полноэкранный плеер (кнопка вида плеера act(4), IPC widgets toggleFullPlayer) — раскладка NowPlaying из Bruteon
// (Darkkal44/Bruteon, GPL-3.0, applets/NowPlaying.qml) в облике вида плеера райса (skin из PlayerHost): фон — размытая
// обложка под вуалью цвета фона (у пиксельных видов — обложка крупными пикселями), слева обложка в рамке вида, трек,
// полоса из 24 столбиков визуализатора (клик / протяжка — перемотка), время и три кнопки; справа — текст песни
// (LyricsLines), колонка съезжает к центру, если текста нет. Клавиши: Esc — закрыть, Space — пауза, ← / → — трек,
// L — спрятать / показать текст. У Bruteon вместо него открывается его собственный NowPlaying (Widgets.openFullPlayer).
Scope {
  id: root
  required property var host
  required property var card
  readonly property bool open: host.playerFull && card.style !== "guardian"   // у Guardian свой экран — GdInspect.qml
  readonly property var player: host.trackPlayer
  readonly property var lyrics: host.lyrics
  readonly property color themeFg: host.foreground
  readonly property color themeBg: host.background
  readonly property var sk: card.skin || ({ font: "monospace", body: "monospace", upper: false, ink: themeFg,
    dim: Qt.rgba(themeFg.r, themeFg.g, themeFg.b, 0.55), bg: themeBg, panel: themeBg, line: Qt.rgba(themeFg.r, themeFg.g, themeFg.b, 0.2),
    accent: host.accent, onAccent: themeBg, radius: 14, border: 1, shadow: 0, shadowColor: "#000000", pixel: false, size: 1,
    glyphs: ["\u{F04AE}", "\u{F03E4}", "\u{F040A}", "\u{F04AD}"] })
  property bool hideLyrics: false

  property real prog: open ? 1 : 0
  Behavior on prog { NumberAnimation { duration: root.open ? 420 : 260; easing.type: Easing.OutCubic } }

  function close() { host.playerFull = false }
  function a(c, k) { return Qt.rgba(c.r, c.g, c.b, k) }
  function cased(t) { return sk.upper ? String(t).toUpperCase() : t }
  function fmt(x) { x = Math.max(0, Math.floor(x || 0)); return Math.floor(x / 60) + ":" + ("0" + (x % 60)).slice(-2) }
  function outBack(t) { var c1 = 1.5; return 1 + (c1 + 1) * Math.pow(t - 1, 3) + c1 * Math.pow(t - 1, 2) }

  // кнопка в облике вида: плашка с рамкой и жёсткой тенью (подъём при наведении), основная — заливка акцентом
  component Btn: Item {
    id: b
    property var s: null   // вложенный компонент не видит id root — облик передаётся снаружи
    property string label
    property bool primary: false
    property real size: 60
    signal hit
    width: size; height: size
    readonly property real sh: b.s.shadow > 0 ? Math.min(b.s.shadow, 4) : 0
    readonly property real lift: sh > 0 ? (bt.pressed ? 0 : bh.hovered ? -2 : 0) : 0
    readonly property real rr: Math.min(b.s.radius, size / 2)
    Rectangle { visible: b.sh > 0; x: b.sh; y: b.sh; width: b.size; height: b.size; radius: b.rr; color: b.s.shadowColor; antialiasing: !b.s.pixel }
    Rectangle {
      x: b.lift; y: b.lift; width: b.size; height: b.size; radius: b.rr; antialiasing: !b.s.pixel
      color: b.primary ? b.s.accent : bh.hovered ? Qt.tint(b.s.panel, Qt.rgba(b.s.ink.r, b.s.ink.g, b.s.ink.b, 0.14)) : b.s.panel
      border.width: b.s.border; border.color: b.s.line
      Behavior on color { ColorAnimation { duration: 120 } }
      Text {
        anchors.centerIn: parent
        text: b.label
        color: b.primary ? b.s.onAccent : b.s.ink
        font.family: b.s.font
        font.pixelSize: Math.round(b.size * (b.label.length > 2 ? 0.26 : 0.42) * (b.s.pixel ? 0.7 : 1))
        renderType: b.s.pixel ? Text.NativeRendering : Text.QtRendering
      }
    }
    HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: bt; onTapped: b.hit() }
  }

  PanelWindow {
    id: win
    screen: root.host.focusedScreen
    visible: root.prog > 0.001
    focusable: root.open
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "omarchy-player-full"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // позиция MPRIS сама не идёт — дёргаем, пока экран открыт
    Timer { interval: 500; repeat: true; running: win.visible && !!root.player; onTriggered: if (root.player) root.player.positionChanged() }

    FocusScope {
      id: scope
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.close()
      Keys.onSpacePressed: if (root.player) root.player.togglePlaying()
      Keys.onLeftPressed: if (root.player) root.player.previous()
      Keys.onRightPressed: if (root.player) root.player.next()
      Keys.onPressed: function(e) { if (e.key === Qt.Key_L) { root.hideLyrics = !root.hideLyrics; e.accepted = true } }
      Connections {
        target: root
        function onOpenChanged() { if (root.open) scope.forceActiveFocus() }
      }

      // фон
      Item {
        anchors.fill: parent
        opacity: root.prog
        Rectangle { anchors.fill: parent; color: root.sk.bg }
        Image {
          id: bgImg
          anchors.fill: parent
          source: root.player ? String(root.player.trackArtUrl || "") : ""
          sourceSize: root.sk.pixel ? Qt.size(24, 24) : Qt.size(256, 256)
          fillMode: Image.PreserveAspectCrop
          smooth: !root.sk.pixel
          asynchronous: true
          visible: root.sk.pixel && status === Image.Ready
          opacity: 0.35
        }
        MultiEffect {
          anchors.fill: bgImg
          source: bgImg
          visible: !root.sk.pixel && bgImg.status === Image.Ready
          blurEnabled: true; blur: 1; blurMax: 64
          opacity: 0.8
        }
        Rectangle {
          anchors.fill: parent
          gradient: Gradient {
            GradientStop { position: 0.0; color: root.a(root.sk.bg, 0.55) }
            GradientStop { position: 1.0; color: root.a(root.sk.bg, 0.88) }
          }
        }
        MouseArea { anchors.fill: parent; onClicked: scope.forceActiveFocus() }
      }

      Item {
        id: stage
        anchors.fill: parent
        opacity: Math.min(1, root.prog * 1.6)
        scale: 0.97 + 0.03 * root.prog
        readonly property real sw: width
        readonly property real sh: height
        readonly property real colW: Math.max(300, Math.min(sw * 0.3, sh * 0.4, 440))
        readonly property real lyrW: Math.max(300, Math.min(sw * 0.4, 620))
        readonly property real gap: Math.max(40, Math.min(sw * 0.06, 96))
        readonly property bool showLyrics: !root.hideLyrics && root.lyrics.state !== "idle"
        property real leftX: showLyrics ? (sw - (colW + gap + lyrW)) / 2 : (sw - colW) / 2
        Behavior on leftX { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

        Row {
          anchors.right: parent.right; anchors.rightMargin: 28; y: 22
          spacing: 12
          Btn { s: root.sk; size: 38; label: root.sk.pixel ? "T" : "\u{F0757}"; primary: !root.hideLyrics; onHit: root.hideLyrics = !root.hideLyrics }
          Btn { s: root.sk; size: 38; label: root.sk.pixel ? "X" : "\u{F0156}"; onHit: root.close() }
        }

        Column {
          x: stage.leftX
          width: stage.colW
          anchors.verticalCenter: parent.verticalCenter

          // обложка
          Item {
            id: artBox
            width: stage.colW; height: stage.colW
            scale: 0.9 + 0.1 * root.outBack(root.prog)
            readonly property real sh: root.sk.shadow > 0 ? root.sk.shadow + 2 : 0
            readonly property real rr: Math.min(22, root.sk.radius * 1.5)
            Rectangle { visible: artBox.sh > 0; x: artBox.sh; y: artBox.sh; width: parent.width; height: parent.height; radius: artBox.rr; color: root.sk.shadowColor; antialiasing: !root.sk.pixel }
            Rectangle {
              id: artFace
              anchors.fill: parent; radius: artBox.rr; color: root.sk.panel; antialiasing: !root.sk.pixel
              Image {
                id: art
                anchors.fill: parent
                anchors.margins: Math.max(0, root.sk.border)
                source: root.player ? String(root.player.trackArtUrl || "") : ""
                sourceSize: root.sk.pixel ? Qt.size(48, 48) : Qt.size(768, 768)
                fillMode: Image.PreserveAspectCrop
                smooth: !root.sk.pixel
                asynchronous: true
                visible: false
                layer.enabled: true
              }
              Rectangle { id: artMask; anchors.fill: art; radius: Math.max(0, artBox.rr - root.sk.border); visible: false; layer.enabled: true; antialiasing: !root.sk.pixel }
              MultiEffect { anchors.fill: art; source: art; visible: art.status === Image.Ready; maskEnabled: true; maskSource: artMask; maskThresholdMin: 0.5; maskSpreadAtMin: root.sk.pixel ? 0 : 1 }
              Text { anchors.centerIn: parent; visible: art.status !== Image.Ready; text: "\u{F075A}"; color: root.sk.ink; opacity: 0.6; font.pixelSize: 64 }
              Rectangle { anchors.fill: parent; radius: artBox.rr; color: "transparent"; border.width: root.sk.border > 0 ? root.sk.border + 1 : 0; border.color: root.sk.line; antialiasing: !root.sk.pixel }
            }
          }

          Item { width: 1; height: 24 }

          Text {
            width: parent.width
            text: root.cased(root.player && root.player.trackTitle ? root.player.trackTitle : "ничего не играет")
            font.family: root.sk.font
            font.bold: !root.sk.pixel
            font.pixelSize: Math.round(Math.max(20, Math.min(30, stage.sh * 0.036)) * root.sk.size * (root.sk.pixel ? 0.75 : 1))
            color: root.sk.ink
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
          }
          Item { width: 1; height: 6 }
          Text {
            width: parent.width
            text: root.cased(root.player && root.player.trackArtist ? root.player.trackArtist : "")
            font.family: root.sk.body
            font.pixelSize: Math.round(Math.max(13, Math.min(18, stage.sh * 0.024)) * root.sk.size)
            color: root.sk.dim
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
          }

          Item { width: 1; height: 28 }

          // полоса: столбики визуализатора, проигранные — чернилами; клик / протяжка — перемотка
          Item {
            id: seek
            width: parent.width; height: 38
            property bool dragging: false
            property real dragRatio: 0
            readonly property real len: root.player && root.player.length > 0 ? root.player.length : 0
            readonly property real ratio: dragging ? dragRatio : len > 0 ? Math.max(0, Math.min(1, root.player.position / len)) : 0
            Row {
              anchors.fill: parent
              spacing: 4
              Repeater {
                model: 24
                Item {
                  required property int index
                  width: (seek.width - 23 * 4) / 24; height: seek.height
                  Rectangle {
                    width: parent.width
                    height: {
                      var l = root.host.levels || []
                      var v = l.length ? Math.max(0, Math.min(1, Number(l[Math.floor(parent.index * l.length / 24)] || 0))) : 0
                      return Math.max(width, 5 + 33 * Math.pow(v, 0.7))
                    }
                    radius: root.sk.pixel ? 0 : width / 2
                    antialiasing: !root.sk.pixel
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property bool done: parent.index / 24 <= seek.ratio
                    color: done ? root.sk.accent : root.sk.line
                    opacity: done ? 1 : (seekArea.containsMouse ? 0.85 : 0.65)
                  }
                }
              }
            }
            MouseArea {
              id: seekArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              function ratioAt(m) { return Math.max(0, Math.min(1, m.x / seek.width)) }
              onPressed: function(m) { seek.dragging = true; seek.dragRatio = ratioAt(m) }
              onPositionChanged: function(m) { if (pressed) seek.dragRatio = ratioAt(m) }
              onReleased: function(m) { if (seek.len > 0) root.lyrics.seek(seek.dragRatio * seek.len); seek.dragging = false }
              onCanceled: seek.dragging = false
            }
          }
          Item {
            width: parent.width; height: 22
            Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: root.fmt(seek.dragging ? seek.dragRatio * seek.len : (root.player ? root.player.position : 0)); font.family: root.sk.font; font.pixelSize: Math.round(13 * root.sk.size * (root.sk.pixel ? 0.8 : 1)); color: root.sk.dim }
            Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: root.fmt(seek.len); font.family: root.sk.font; font.pixelSize: Math.round(13 * root.sk.size * (root.sk.pixel ? 0.8 : 1)); color: root.sk.dim }
          }

          Item { width: 1; height: 20 }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 16
            Btn { s: root.sk; label: root.sk.glyphs[0]; onHit: if (root.player) root.player.previous() }
            Btn { s: root.sk; label: root.player && root.player.isPlaying ? root.sk.glyphs[1] : root.sk.glyphs[2]; primary: true; onHit: if (root.player) root.player.togglePlaying() }
            Btn { s: root.sk; label: root.sk.glyphs[3]; onHit: if (root.player) root.player.next() }
          }
        }

        LyricsLines {
          x: stage.leftX + stage.colW + stage.gap
          width: stage.lyrW
          height: stage.sh * 0.74
          anchors.verticalCenter: parent.verticalCenter
          lyrics: root.lyrics
          skin: root.sk
          fontSize: Math.round(Math.max(22, Math.min(34, stage.sh * 0.044)) * root.sk.size * (root.sk.pixel ? 0.8 : 1))
          lineGap: 20
          opacity: stage.showLyrics ? 1 : 0
          visible: opacity > 0.01
          Behavior on opacity { NumberAnimation { duration: 320 } }
        }
      }
    }
  }
}
