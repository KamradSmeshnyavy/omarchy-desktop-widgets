import QtQuick
import Qt5Compat.GraphicalEffects

// Строки текста песни (Lyrics.qml) — порт LyricsView из Bruteon (Darkkal44/Bruteon, GPL-3.0, bar/LyricsView.qml):
// текущая строка по центру крупно, соседние мельче и бледнее, плавный перескок; клик по строке — перемотка к ней;
// края гаснут градиентом. Простой текст — прокруткой, «текста нет», три точки — пока ищется. Облик — skin вида плеера
// (PlayerBase.mkSkin: body, ink, upper, pixel).
Item {
  id: lv
  required property var lyrics
  required property var skin
  property real fontSize: 15
  property int align: Text.AlignHCenter
  property real lineGap: 8
  readonly property bool synced: lyrics.synced
  readonly property string st: lyrics.state

  property real nowPos: 0
  FrameAnimation {
    running: lv.visible && lv.synced
    onTriggered: lv.nowPos = lv.lyrics.now()
  }
  readonly property int idx: synced ? lyrics.lineAt(nowPos) : -1
  function cased(t) { return lv.skin.upper ? String(t).toUpperCase() : t }

  onVisibleChanged: if (visible) list.snap()

  layer.enabled: true
  layer.smooth: true
  layer.effect: OpacityMask {
    maskSource: Rectangle {
      width: lv.width; height: lv.height
      gradient: Gradient {
        GradientStop { position: 0.0; color: "#00000000" }
        GradientStop { position: 0.2; color: "#ff000000" }
        GradientStop { position: 0.8; color: "#ff000000" }
        GradientStop { position: 1.0; color: "#00000000" }
      }
    }
  }

  ListView {
    id: list
    anchors.fill: parent
    visible: lv.synced
    model: lv.synced ? lv.lyrics.lines : []
    interactive: false
    clip: true
    spacing: lv.lineGap
    currentIndex: Math.max(0, lv.idx)
    highlightRangeMode: ListView.StrictlyEnforceRange
    readonly property real curH: lv.fontSize * 1.5
    preferredHighlightBegin: (height - curH) / 2
    preferredHighlightEnd: (height + curH) / 2
    highlightMoveDuration: jumping ? 0 : 420
    highlightMoveVelocity: -1
    property bool jumping: false
    function snap() {
      jumping = true
      currentIndex = Qt.binding(function() { return Math.max(0, lv.idx) })
      positionViewAtIndex(Math.max(0, lv.idx), ListView.Center)
      jumpTimer.restart()
    }
    Timer { id: jumpTimer; interval: 80; onTriggered: list.jumping = false }
    onCountChanged: snap()
    onModelChanged: snap()
    header: Item { height: 1 }
    footer: Item { height: 1 }

    delegate: Item {
      id: row
      required property var modelData
      required property int index
      width: list.width
      height: lineText.implicitHeight + 2
      readonly property bool cur: index === lv.idx
      readonly property real dist: Math.abs(index - lv.idx)

      Text {
        id: lineText
        width: parent.width
        text: row.modelData.text !== "" ? lv.cased(row.modelData.text) : "♪"
        wrapMode: Text.Wrap
        font.family: lv.skin.body
        font.bold: !lv.skin.pixel
        font.pixelSize: lv.fontSize
        color: row.cur ? lv.skin.ink : lv.skin.dim
        renderType: lv.skin.pixel ? Text.NativeRendering : Text.QtRendering
        transformOrigin: lv.align === Text.AlignLeft ? Item.Left : Item.Center
        horizontalAlignment: lv.align
        scale: row.cur ? 1.0 : 0.82
        opacity: row.cur ? 1.0 : Math.max(0.25, 0.75 - row.dist * 0.12)
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: lv.lyrics.seek(row.modelData.t)
      }
    }
  }

  // простой текст
  Flickable {
    anchors.fill: parent
    visible: !lv.synced && lv.st === "ok"
    contentHeight: plainText.height + 24
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Text {
      id: plainText
      y: 12
      width: parent.width
      text: lv.cased(lv.lyrics.plain)
      wrapMode: Text.Wrap
      font.family: lv.skin.body
      font.pixelSize: Math.max(11, lv.fontSize * 0.75)
      lineHeight: 1.25
      horizontalAlignment: lv.align
      color: lv.skin.ink
      opacity: 0.85
    }
  }

  Text {
    anchors.centerIn: parent
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
    visible: lv.st === "none" || lv.st === "off" || lv.st === "idle"
    text: lv.cased(lv.st === "off" ? "текст выключен (playerLyrics)" : lv.st === "idle" ? "ничего не играет" : "текста нет")
    font.family: lv.skin.body
    font.pixelSize: Math.max(11, lv.fontSize * 0.75)
    color: lv.skin.dim
  }

  Row {
    id: dots
    anchors.centerIn: parent
    spacing: Math.max(6, lv.fontSize * 0.4)
    visible: lv.st === "loading"
    Repeater {
      model: 3
      Rectangle {
        id: dot
        required property int index
        width: Math.max(7, lv.fontSize * 0.5); height: width
        radius: lv.skin.pixel ? 0 : width / 2
        color: lv.skin.ink
        opacity: 0.25
        SequentialAnimation {
          running: dots.visible
          loops: Animation.Infinite
          PauseAnimation { duration: dot.index * 160 }
          NumberAnimation { target: dot; property: "opacity"; to: 0.9; duration: 320; easing.type: Easing.InOutSine }
          NumberAnimation { target: dot; property: "opacity"; to: 0.25; duration: 320; easing.type: Easing.InOutSine }
          PauseAnimation { duration: (2 - dot.index) * 160 }
        }
      }
    }
  }
}
