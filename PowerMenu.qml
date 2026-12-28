import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Меню выключения, выезжающее из правого края / рамки (идея caelestia, написано с нуля).
// Пункты и команды — как в стоковом System-меню Omarchy. Выход, перезагрузка и выключение
// срабатывают со второго нажатия (первое — «ещё раз, чтобы подтвердить», 3 с).
// Клавиши: j/k или ↑↓, Enter, 1–6, Esc; клик мимо закрывает.
PanelWindow {
  id: power

  required property var host

  readonly property int thickness: 104
  readonly property int button: 64
  readonly property int buttonWidth: 84
  readonly property int gap: 10
  // Вид — как у дашборда (host.panelStyle): attached — из края / рамки с вогнутыми углами,
  // floating — карточка с отступом от края и тенью.
  readonly property var style: host.panelStyle
  readonly property bool attached: style.attached
  readonly property int flare: attached ? style.flare : 0
  readonly property int bodyRadius: style.cornerRadius
  readonly property int edgeGap: attached ? 0 : 12
  readonly property int shadowPad: attached ? 0 : 20

  property bool hibernate: false
  property bool suspend: true
  readonly property var items: {
    var out = [
      { id: "lock", icon: "󰌾", label: host.tr("Lock", "Блокировка"), action: "omarchy-system-lock" }
    ]
    if (suspend) out.push({ id: "suspend", icon: "󰒲", label: host.tr("Suspend", "Сон"), action: "systemctl suspend" })
    if (hibernate) out.push({ id: "hibernate", icon: "󰤁", label: host.tr("Hibernate", "Гибернация"), action: "systemctl hibernate" })
    out.push({ id: "logout", icon: "󰍃", label: host.tr("Log out", "Выход"), action: "omarchy-system logout", confirm: true })
    out.push({ id: "reboot", icon: "󰜉", label: host.tr("Reboot", "Перезагрузка"), action: "omarchy-system reboot", confirm: true })
    out.push({ id: "shutdown", icon: "󰐥", label: host.tr("Shut down", "Выключение"), action: "omarchy-system shutdown", confirm: true })
    return out
  }
  readonly property int length: items.length * button + (items.length - 1) * gap + 2 * 18

  property int selected: 0
  property string armed: ""   // id пункта, ждущего подтверждения
  Timer { id: disarm; interval: 3000; onTriggered: power.armed = "" }

  readonly property bool wanted: host.powerOpen && ["glyph", "cassini", "cozytile", "dial", "nodes"].indexOf(String(host.value("powerStyle"))) === -1
  property real progress: drop.active ? drop.d : wanted ? 1 : 0
  Behavior on progress { enabled: !drop.active; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
  // «капля» (style.appear drip): панель вытекает из кнопки питания пружиной, содержимое — после формы
  DripMotion {
    id: drop
    active: power.fromBar && power.style.drip
    open: power.wanted
    motion: power.style.motion
    screenName: power.screen ? String(power.screen.name) : ""
    rippleOrigin: Qt.point(dg.startRect.x + dg.startRect.width / 2, dg.startRect.y + dg.startRect.height / 2)
  }
  readonly property real w: Math.round(thickness * progress)

  // Что доступно: сон можно отключить в Omarchy, гибернация — только если настроена.
  Process {
    id: probe
    command: ["bash", "-c", "omarchy-toggle-enabled suspend-off >/dev/null 2>&1 && echo nosuspend; omarchy-hibernation-available >/dev/null 2>&1 && echo hibernate; true"]
    stdout: StdioCollector {
      onStreamFinished: {
        power.suspend = text.indexOf("nosuspend") === -1
        power.hibernate = text.indexOf("hibernate") !== -1
      }
    }
  }
  Connections {
    target: power.host
    function onPowerOpenChanged() {
      if (!power.host.powerOpen) return
      geo.refresh()
      pull.restore()
      power.selected = 0
      power.armed = ""
      probe.running = true
    }
  }

  function activate(i) {
    if (i < 0 || i >= items.length) return
    selected = i
    var it = items[i]
    if (it.confirm && armed !== it.id) {
      armed = it.id
      disarm.restart()
      return
    }
    armed = ""
    host.powerOpen = false
    Quickshell.execDetached(["bash", "-c", it.action])
  }

  // liquid (Vitreus): растёт из кнопки питания на баре и сливается с ним (DrawerGeom); окно — весь экран
  BarGeom { id: geo }
  readonly property bool fromBar: !attached && (style.material === "liquid" || style.drip) && geo.barLayer.width > 0
  DrawerGeom {
    id: dg
    geo: geo
    bodyWidth: power.thickness
    bodyHeight: power.length
    progress: power.progress
    anchorIds: ["omarchy.power"]
    scrW: power.screen ? power.screen.width : 1440
    scrH: power.screen ? power.screen.height : 900
    drip: drop.active
    sag: drop.sag
    wobble: drop.wobble
    squareness: power.style.squareness
    panelRadius: Math.min(power.bodyRadius, 28)
  }  // за язычок Retro / верхнюю полосу панель отрывают от бара и носят по столу; место запоминается (DrawerPull)
  DeskNeighbour {
    id: deskNb
    screenName: power.screen ? String(power.screen.name) : ""
    active: power.fromBar && power.style.liquid && !power.style.plastic && power.progress > 0.9 && power.docked
    rect: Qt.rect(hit.x, hit.y, hit.width, hit.height)
  }
  DrawerPull {
    id: pull
    dg: dg
    key: "power"
    screenName: power.screen ? String(power.screen.name) : ""
    bodyWidth: power.thickness
    bodyHeight: power.length
  }
  readonly property bool loose: fromBar && pull.loose
  readonly property bool docked: fromBar && !pull.loose


  visible: progress > 0.001
  screen: host.focusedScreen
  anchors { right: true; left: fromBar; top: fromBar; bottom: fromBar }
  exclusionMode: fromBar ? ExclusionMode.Ignore : ExclusionMode.Normal
  exclusiveZone: 0
  implicitWidth: thickness + edgeGap + shadowPad
  implicitHeight: length + 2 * Math.max(flare, shadowPad)
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: "omarchy-power"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: power.own ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  mask: Region { item: pull.pulling ? null : hit; regions: pull.pulling ? [dragAll] : grips.tabItem.visible ? [tabRegion] : [] }
  Region { id: tabRegion; item: grips.tabItem }
  Region { id: dragAll; x: 0; y: 0; width: power.width; height: power.height }

  readonly property bool own: host.powerOpen && ["glyph", "cassini", "cozytile", "dial"].indexOf(String(host.value("powerStyle"))) === -1
  HyprlandFocusGrab {
    active: power.own
    windows: [power]
    onCleared: power.host.powerOpen = false
  }

  readonly property real bodyTop: Math.max(flare, shadowPad)

  Item {
    id: hit
    x: power.loose ? pull.freePos.x : power.fromBar ? dg.morph.x : power.width - power.edgeGap - power.w
    y: power.loose ? pull.freePos.y : power.fromBar ? dg.morph.y : power.bodyTop
    width: power.loose ? power.thickness : power.fromBar ? dg.morph.width : power.w
    height: power.loose ? power.length : power.fromBar ? dg.morph.height : power.length
    Behavior on x { enabled: pull.snapping; NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
    Behavior on y { enabled: pull.snapping; NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
    PullGrip {
      id: grips
      pull: pull
      active: power.fromBar && power.host.powerOpen
      stripHeight: 12
      ink: power.host.foreground
      tabShown: power.style.plastic && power.style.base === "retro"
        && (power.docked ? dg.mergeEdges : pull.mergeEdges).indexOf("top") === -1
    }
  }

  // Контур как у OSD у края: вогнутые углы сверху и снизу переходят в край экрана.
  // floating: карточка с рамкой и тенью.
  StyleCard {
    // Retro у Vitreus на ходу пикселится (DripMotion.pixel, Pixelate.qml)
    layer.enabled: power.style.base === "retro" && drop.active && drop.pixel > 1
    layer.effect: Pixelate { px: drop.pixel }
    visible: !power.attached && power.style.card
    style: power.style
    glassLayer: power.fromBar ? "" : "omarchy-power"
    seed: 7
    decor: power.fromBar
    x: hit.x
    y: hit.y
    width: hit.width
    height: hit.height
    radius: drop.active && power.docked ? dg.dripRadius : Math.min(power.bodyRadius, power.fromBar ? 28 : 999, width / 2, height / 2)
    // из бара: одним куском с ним (перешеек вдоль стороны, крылья у рамки), стекло внутри бара не рисуется
    readonly property rect neck: dg.neckFor(Qt.rect(hit.x, hit.y, hit.width, hit.height))
    glassOrigin: power.fromBar ? Qt.point(hit.x, hit.y) : Qt.point(NaN, NaN)
    glassBleed: power.fromBar ? 2 * dg.fillet + 60 : 0
    glassJoin: pull.stuck && power.fromBar ? Qt.rect(pull.strip.x - hit.x, pull.strip.y - hit.y, pull.strip.width, pull.strip.height)
      : power.docked || (pull.pulling && pull.dist < 170) ? Qt.rect(neck.x - hit.x, neck.y - hit.y, neck.width, neck.height) : Qt.rect(0, 0, 0, 0)
    glassJoinRadius: 2.5
    glassJoinK: pull.stuck ? dg.fillet : power.docked ? dg.neckK : pull.pulling && pull.dist < 170 ? dg.neckK + pull.dist * 0.35 : 0
    glassJoin2: power.docked && dg.wing.width > 0 && dg.wingK > 0.5 ? Qt.rect(dg.wing.x - hit.x, dg.wing.y - hit.y, dg.wing.width, dg.wing.height) : Qt.rect(0, 0, 0, 0)
    glassJoin2K: dg.wingK
    // соседняя стеклянная карточка стола (другое окно) — одним куском с панелью (DeskNeighbour)
    glassJoin3: deskNb.rel(Qt.point(hit.x, hit.y))
    glassJoin3K: deskNb.nb ? 26 : 0
    glassJoin3Radius: deskNb.nb ? deskNb.nb.r : 16
    glassCut3: deskNb.cutRel(Qt.point(hit.x, hit.y))
    glassCut: power.fromBar ? Qt.rect(dg.cut.x - hit.x, dg.cut.y - hit.y, dg.cut.width, dg.cut.height) : Qt.rect(0, 0, 0, 0)
    glassCut2: power.fromBar && pull.stuck ? Qt.rect(pull.cut.x - hit.x, pull.cut.y - hit.y, pull.cut.width, pull.cut.height)
      : power.docked && dg.cut2.width > 0 ? Qt.rect(dg.cut2.x - hit.x, dg.cut2.y - hit.y, dg.cut2.width, dg.cut2.height) : Qt.rect(0, 0, 0, 0)
    mergeFillet: dg.fillet
    mergeEdges: power.fromBar && power.progress > 0.6 ? (power.docked ? dg.mergeEdges : pull.mergeEdges) : []
  }
  Rectangle {
    visible: !power.attached && !power.style.card
    x: hit.x
    y: hit.y
    width: hit.width
    height: hit.height
    radius: Math.min(power.bodyRadius, width / 2)
    color: power.style.color
    border.width: power.style.borderWidth
    border.color: power.style.borderColor
    layer.enabled: power.style.shadowOn
    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: power.style.shadowOpacity; shadowBlur: power.style.shadowBlur }
  }

  Shape {
    visible: power.attached
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      id: outline
      readonly property real ww: power.width
      readonly property real x0: ww - power.w
      readonly property real fx: Math.min(power.flare, power.w)
      readonly property real br: Math.max(0, Math.min(power.bodyRadius, (power.w - fx) / 2))
      readonly property real top: power.flare
      readonly property real bottom: power.height - power.flare

      fillColor: power.style.color
      strokeWidth: -1
      startX: outline.ww
      startY: 0

      PathArc { x: outline.ww - outline.fx; y: outline.top; radiusX: Math.max(0.01, outline.fx); radiusY: power.flare }
      PathLine { x: outline.x0 + outline.br; y: outline.top }
      PathArc { x: outline.x0; y: outline.top + outline.br; radiusX: Math.max(0.01, outline.br); radiusY: Math.max(0.01, outline.br); direction: PathArc.Counterclockwise }
      PathLine { x: outline.x0; y: outline.bottom - outline.br }
      PathArc { x: outline.x0 + outline.br; y: outline.bottom; radiusX: Math.max(0.01, outline.br); radiusY: Math.max(0.01, outline.br); direction: PathArc.Counterclockwise }
      PathLine { x: outline.ww - outline.fx; y: outline.bottom }
      PathArc { x: outline.ww; y: power.height; radiusX: Math.max(0.01, outline.fx); radiusY: power.flare }
      PathLine { x: outline.ww; y: 0 }
    }
  }

  Item {
    id: content
      // Retro у Vitreus на ходу пикселится (DripMotion.pixel, Pixelate.qml)
      layer.enabled: power.style.base === "retro" && drop.active && drop.pixel > 1
      layer.effect: Pixelate { px: drop.pixel }
    x: power.docked ? dg.endRect.x : hit.x
    y: power.docked ? dg.endRect.y : hit.y
    width: power.fromBar ? power.thickness : power.w
    height: power.length
    clip: !power.fromBar
    opacity: drop.active ? drop.reveal : Math.max(0, (power.progress - 0.4) / 0.6)
    transform: Translate { y: drop.active ? (1 - drop.reveal) * 12 : 0 }
    focus: power.host.powerOpen

    Keys.onPressed: event => {
      var t = event.text
      if (event.key === Qt.Key_Escape) power.host.powerOpen = false
      else if (event.key === Qt.Key_Down || t === "j") power.selected = (power.selected + 1) % power.items.length
      else if (event.key === Qt.Key_Up || t === "k") power.selected = (power.selected - 1 + power.items.length) % power.items.length
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) power.activate(power.selected)
      else if (t >= "1" && t <= String(power.items.length)) power.activate(Number(t) - 1)
      else return
      event.accepted = true
    }

    Column {
      x: (power.thickness - power.buttonWidth) / 2
      anchors.verticalCenter: parent.verticalCenter
      spacing: power.gap

      Repeater {
        model: power.items
        delegate: Rectangle {
          id: btn
          required property var modelData
          required property int index
          readonly property bool current: power.selected === index
          readonly property bool armed: power.armed === modelData.id
          readonly property color danger: power.host.resolve("red", "#e05561")

          width: power.buttonWidth
          height: power.button
          radius: 18
          color: armed ? Qt.rgba(danger.r, danger.g, danger.b, 0.85)
            : current || hover.hovered ? Qt.rgba(power.host.accent.r, power.host.accent.g, power.host.accent.b, 0.22)
            : Qt.rgba(power.host.foreground.r, power.host.foreground.g, power.host.foreground.b, 0.05)
          border.width: current ? 2 : 0
          border.color: armed ? danger : power.host.accent
          Behavior on color { ColorAnimation { duration: 140 } }

          Column {
            anchors.centerIn: parent
            spacing: 3
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: btn.modelData.icon
              font.family: power.host.fontFamily
              font.pixelSize: 22
              color: btn.armed ? power.host.background : btn.current ? power.host.accent : power.host.foreground
            }
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              width: power.buttonWidth - 6
              horizontalAlignment: Text.AlignHCenter
              elide: Text.ElideRight
              text: btn.armed ? power.host.tr("again", "ещё раз") : btn.modelData.label
              font.family: power.host.fontFamily
              font.pixelSize: 9
              color: btn.armed ? power.host.background : power.host.foreground
              opacity: btn.armed ? 1 : 0.75
            }
          }

          HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) power.selected = btn.index }
          TapHandler { onTapped: power.activate(btn.index) }
        }
      }
    }
  }
}
