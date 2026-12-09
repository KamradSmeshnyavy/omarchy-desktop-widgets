import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Меню Super+M райса Mono — его KDE Control Station (облик с видео agridyne/dotfiles-dt на r/unixporn; код свой):
// тёмная панель 300 px под ползунками бара у правого края, без затемнения экрана. Сверху — карточка «имя /
// user@host» и отдельная кнопка питания; плитки Wi-Fi и Bluetooth (круг значка — светлый, когда включено, подпись —
// сеть / состояние), карточка экрана с ползунком яркости; четыре плитки «Не беспокоить / Не засыпать / Ночник /
// Тёмная тема»; карточка «Volume» с ползунком и стрелкой к выбору выхода; плеер (нота, трек, исполнитель, ⏮ ⏯ ⏭).
// Плитки Wi-Fi / Bluetooth и стрелка громкости открывают раздел списком (SectionBody) в той же панели, Esc — назад.
// Клавиатура — KeyNav (стрелки / Tab / Enter, ←/→ на ползунках).
MenuBase {
  id: m
  body: sbody
  readonly property string mono: "JetBrainsMono Nerd Font"
  readonly property color ink: "#ececed"
  readonly property color dimInk: Qt.rgba(0.93, 0.93, 0.94, 0.55)
  readonly property color card: "#1c1c1e"
  readonly property color line: "#38383a"

  property string userName: Quickshell.env("USER") || ""
  property string hostName: ""
  FileView { path: "/etc/hostname"; onLoaded: m.hostName = text().trim() }
  property string display: "Display"
  Process {
    running: m.open
    command: ["sh", "-c", "hyprctl monitors -j | python3 -c \"import json,sys; m=json.load(sys.stdin); print((m[0].get('description') or m[0].get('name') or 'Display') if m else 'Display')\""]
    stdout: StdioCollector { onStreamFinished: m.display = text.trim() || "Display" }
  }
  readonly property var player: {
    var l = Mpris.players.values
    for (var i = 0; i < l.length; i++) if (l[i].isPlaying) return l[i]
    return l.length ? l[0] : null
  }

  function keys(e) {
    if (m.page === "" && e.key === Qt.Key_Q) { m.close(); return true }
    return false
  }

  // карточка с рамкой
  component Card: Rectangle {
    color: m.card; radius: 10
    border.width: 1; border.color: m.line
  }
  // плитка: круг со значком (светлый — включено), подпись под ним
  component Tile: Item {
    id: t
    property string glyph: ""
    property string label: ""
    property bool lit: false
    property bool ring: true
    signal hit()
    width: 64; height: 58
    Card { anchors.fill: parent; color: th.hovered ? "#252527" : m.card }
    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter; y: 6
      width: 32; height: 32; radius: 16
      color: t.lit ? "#d2d2d4" : t.ring ? "#3a3a3c" : "transparent"
      Text { anchors.centerIn: parent; text: t.glyph; color: t.lit ? "#141416" : m.ink; font.family: m.mono; font.pixelSize: 16 }
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter; y: 41
      width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
      text: t.label; color: m.ink; font.family: m.mono; font.pixelSize: 9
    }
    HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
    MouseArea { anchors.fill: parent; onClicked: t.hit() }
  }
  // ползунок: светлая дорожка, белая ручка; ←/→ — шаг
  component Slider: Item {
    id: sl
    property real value: 0
    signal moved(real v)
    readonly property bool kbdNav: true
    function kbdPress() {}
    function kbdAdjust(d) { sl.moved(Math.max(0, Math.min(1, sl.value + d * 0.05))) }
    height: 16
    Rectangle { anchors.fill: parent; radius: 8; color: "#3a3a3c" }
    Rectangle { width: Math.max(16, parent.width * Math.min(1, sl.value)); height: parent.height; radius: 8; color: "#c9c9cb" }
    Rectangle { x: Math.max(0, parent.width * Math.min(1, sl.value) - 16); width: 16; height: 16; radius: 8; color: "#ffffff" }
    MouseArea {
      anchors.fill: parent
      onPressed: function(e) { sl.moved(Math.max(0, Math.min(1, e.x / width))) }
      onPositionChanged: function(e) { if (pressed) sl.moved(Math.max(0, Math.min(1, e.x / width))) }
      onWheel: function(w) { sl.kbdAdjust(w.angleDelta.y > 0 ? 1 : -1) }
    }
  }

  Rectangle {
    id: panel
    anchors.right: parent.right; anchors.rightMargin: 6
    y: 34 - (1 - m.k) * 8
    opacity: m.k
    width: 300
    height: (m.page === "" ? main.implicitHeight : 380) + 20
    radius: 8
    color: Qt.rgba(0.118, 0.118, 0.125, 0.97)
    border.width: 1; border.color: m.line
    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    MouseArea { anchors.fill: parent }

    Column {
      id: main
      visible: m.page === ""
      x: 10; y: 10; width: parent.width - 20
      spacing: 8

      // пользователь и питание
      Row {
        spacing: 8
        Card {
          width: main.width - 50; height: 42
          // аватар: ~/.face, без него — кадр с девушкой в VR-шлеме (как у него), круглой маской
          Item {
            id: pic
            x: 8; anchors.verticalCenter: parent.verticalCenter
            width: 28; height: 28
            visible: false
            layer.enabled: true
            Image { id: face; anchors.fill: parent; source: "file://" + Quickshell.env("HOME") + "/.face"; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
            Image {
              anchors.fill: parent; visible: face.status !== Image.Ready
              source: "file://" + Quickshell.env("HOME") + "/.config/omarchy/themes/mono-dark/backgrounds/0r-still.jpg"
              sourceClipRect: Qt.rect(1170, 380, 900, 900)
              fillMode: Image.PreserveAspectCrop
            }
          }
          Rectangle { id: picMask; anchors.fill: pic; radius: 14; visible: false; layer.enabled: true }
          MultiEffect { anchors.fill: pic; source: pic; maskEnabled: true; maskSource: picMask }
          Column {
            x: 44; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 52
            Text { width: parent.width; elide: Text.ElideRight; text: m.userName.charAt(0).toUpperCase() + m.userName.slice(1); color: m.ink; font.family: m.mono; font.pixelSize: 11; font.bold: true }
            Text { width: parent.width; elide: Text.ElideRight; text: m.userName + "@" + m.hostName; color: m.dimInk; font.family: m.mono; font.pixelSize: 10 }
          }
        }
        Card {
          width: 42; height: 42
          color: ph.hovered ? "#252527" : m.card
          Text { anchors.centerIn: parent; text: String.fromCodePoint(0xf0425); color: m.ink; font.family: m.mono; font.pixelSize: 17 }
          HoverHandler { id: ph; cursorShape: Qt.PointingHandCursor }
          MouseArea { anchors.fill: parent; onClicked: { m.close(); m.host.powerOpen = true } }
        }
      }

      // Wi-Fi, Bluetooth, экран
      Row {
        spacing: 8
        Tile {
          glyph: String.fromCodePoint(0xf05a9)
          lit: !!m.st && m.st.wifi
          label: m.st && m.st.wifi ? (m.st.ssid || "Wi-Fi") : "Off"
          onHit: m.page = "wifi"
        }
        Tile {
          glyph: String.fromCodePoint(0xf00af)
          lit: !!m.st && m.st.bt
          label: m.st && m.st.bt ? "On" : "Not Connected"
          onHit: m.page = "bt"
        }
        Card {
          width: main.width - 2 * 64 - 16; height: 58
          Text { x: 10; y: 8; width: parent.width - 20; elide: Text.ElideRight; text: m.display; color: m.ink; font.family: m.mono; font.pixelSize: 11 }
          Text { x: 10; y: 33; text: String.fromCodePoint(0xf00e0); color: m.ink; font.family: m.mono; font.pixelSize: 13 }
          Slider {
            x: 30; y: 33; width: parent.width - 40
            value: m.st ? Math.max(0, m.st.bright) : 0
            onMoved: function(v) { if (m.st) m.st.setBright(v) }
          }
        }
      }

      // четыре плитки
      Row {
        spacing: 8
        Tile { glyph: String.fromCodePoint(0xf009a); label: "Do Not Disturb"; lit: !!m.st && m.st.dnd; onHit: m.st.toggleDnd() }
        Tile { glyph: String.fromCodePoint(0xf0176); label: "Stay Awake"; lit: !!m.st && m.st.caffeine; ring: false; onHit: m.st.toggleCaffeine() }
        Tile { glyph: String.fromCodePoint(0xf0335); label: "Night Light"; lit: !!m.st && m.st.night; ring: false; onHit: m.st.toggleNight() }
        Tile {
          glyph: String.fromCodePoint(0xf0594); label: "Dark Theme"; lit: true
          onHit: { m.close(); m.run(["omarchy-shell", "shell", "summon", "kamradsmeshnyavy.image-picker", "{\"source\":\"themes\"}"]) }
        }
      }

      // громкость
      Card {
        width: main.width; height: 62
        Text { x: 12; y: 9; text: "Volume"; color: m.ink; font.family: m.mono; font.pixelSize: 11 }
        Text {
          x: 12; y: 35
          text: String.fromCodePoint(m.st && m.st.muted ? 0xf075f : 0xf057e)
          color: m.ink; font.family: m.mono; font.pixelSize: 14
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (m.md && m.md.defaultSink && m.md.defaultSink.audio) m.md.defaultSink.audio.muted = !m.md.defaultSink.audio.muted }
        }
        Slider {
          x: 34; y: 35; width: parent.width - 66
          value: m.st ? m.st.vol : 0
          onMoved: function(v) { if (m.st) m.st.setVol(v) }
        }
        Text {
          anchors.right: parent.right; anchors.rightMargin: 12; y: 34
          text: "▸"; color: m.ink; font.family: m.mono; font.pixelSize: 14
          MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: m.page = "audio" }
        }
      }

      // плеер
      Card {
        width: main.width; height: 56
        Text { x: 14; anchors.verticalCenter: parent.verticalCenter; text: String.fromCodePoint(0xf0f74); color: m.ink; font.family: m.mono; font.pixelSize: 26 }
        Column {
          x: 52; anchors.verticalCenter: parent.verticalCenter
          width: parent.width - 52 - 96
          Text { width: parent.width; elide: Text.ElideRight; text: m.player ? String(m.player.trackTitle || m.player.identity || "") : "No media playing"; color: m.ink; font.family: m.mono; font.pixelSize: 11 }
          Text { width: parent.width; elide: Text.ElideRight; text: m.player ? String(m.player.trackArtist || "") : ""; color: m.dimInk; font.family: m.mono; font.pixelSize: 10 }
        }
        Row {
          anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
          spacing: 4
          Repeater {
            model: [[0xf04ae, 0], [0, 1], [0xf04ad, 2]]
            Item {
              required property var modelData
              width: 28; height: 28
              Text {
                anchors.centerIn: parent
                text: String.fromCodePoint(modelData[1] === 1 ? (m.player && m.player.isPlaying ? 0xf03e4 : 0xf040a) : modelData[0])
                color: modelData[1] === 1 ? m.ink : m.dimInk; font.family: m.mono; font.pixelSize: 15
              }
              MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: { if (!m.player) return; if (modelData[1] === 0) m.player.previous(); else if (modelData[1] === 1) m.player.togglePlaying(); else m.player.next() }
              }
            }
          }
        }
      }
    }

    // раздел: заголовок с «назад» и список
    Item {
      visible: m.page !== ""
      x: 10; y: 10; width: parent.width - 20; height: 380
      Row {
        spacing: 8
        Text {
          text: "‹"; color: m.ink; font.family: m.mono; font.pixelSize: 18
          MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: m.page = "" }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; text: ({ wifi: "Wi-Fi", bt: "Bluetooth", audio: "Audio" })[m.page] || ""; color: m.ink; font.family: m.mono; font.pixelSize: 12; font.bold: true }
      }
      SectionBody {
        id: sbody
        y: 30; width: parent.width; height: parent.height - 30
        md: m.md; page: m.page
        ink: m.ink; litFill: "#d2d2d4"; litInk: "#141416"; radius: 8; font: m.mono; size: 11; rowH: 30
        textOn: ""; textOff: ""; bar: "fill"
        field: "#2a2a2c"
      }
    }
  }
}
