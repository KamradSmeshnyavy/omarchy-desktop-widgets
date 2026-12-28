import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Дашборд у верхнего края (идея caelestia, написано с нуля). Вид — BarStyle (host.panelStyle):
//   attached — «вытекает» из-под сплошного бара / рамки: вогнутые углы сверху переходят в полосу;
//   floating — отдельная скруглённая карточка с отступом, рамкой и тенью (прозрачный или
//              «островной» бар — тогда затёкам не к чему прилипать).
// Анимация (dashAnimation): grow — растёт по высоте, slide — выезжает сверху, fade — проявляется,
// liquid — «вытекает» из бара: узкая капля растягивается в ширину и высоту с пружинным перелётом (Vitreus).
// Блоки включаются ключами dashMedia / dashCalendar / dashWeather / dashStats. Esc или клик мимо — закрыть.
PanelWindow {
  id: dash

  required property var host
  readonly property var style: host.panelStyle
  readonly property bool attached: style.attached

  // Блоки и ширина: колонка справа (погода + графики) — один блок, если есть хоть одно из двух.
  readonly property bool showMedia: host.value("dashMedia") !== false
  readonly property bool showCalendar: host.value("dashCalendar") !== false
  readonly property bool showWeather: host.value("dashWeather") !== false
  readonly property bool showStats: host.value("dashStats") !== false
  readonly property bool showSide: showWeather || showStats
  readonly property int pad: 20
  readonly property int gap: 16
  // vitreus — стеклянные плитки по образцу Vitreus (DashGlass.qml), pencils — плитки с карандашами (DashVitreus.qml);
  // обе всплывают «из воды» (rise), экран слегка темнеет
  readonly property string dstyle: String(host.value("dashStyle"))
  readonly property bool glassTiles: dstyle === "vitreus"
  readonly property bool pencils: dstyle === "pencils"
  // rumda — плотная карточка Rumda (DashRumda.qml)
  readonly property bool rumda: dstyle === "rumda"
  // surface — колонка Hub из surface-dots (DashSurface.qml)
  readonly property bool surface: dstyle === "surface"
  // bruteon — сетка карточек необрутализма (DashBrute.qml)
  readonly property bool brute: dstyle === "bruteon"
  // unit3 — меню паузы NieR (DashNier.qml)
  readonly property bool nier: dstyle === "unit3"
  // yami, Cozytile, Glyph — свои доски (DashYami, DashCozy, DashGlyph)
  readonly property bool yamiDash: dstyle === "yami"
  readonly property bool cozyDash: dstyle === "cozytile"
  readonly property bool glyphDash: dstyle === "glyph"
  // space — визор HUD Space (DashSpace.qml)
  readonly property bool spaceDash: dstyle === "space" || dstyle === "crt" || dstyle === "modern" || dstyle === "quest" || dstyle === "room" || dstyle === "handheld" || dstyle === "fantasy" || dstyle === "angelos" || dstyle === "mono" || dstyle === "wired" || dstyle === "hex" || dstyle === "guardian" || dstyle === "nodes"  // crt — тоже своим окном (DashCrt.qml)
  // «из воды» с волнами и затемнением — только у Vitreus и Rumda; surface и bruteon просто всплывают
  readonly property bool plainRise: surface || brute || nier || yamiDash || cozyDash || glyphDash || spaceDash
  readonly property bool vit: glassTiles || pencils || rumda || surface || brute || nier || yamiDash || cozyDash || glyphDash || spaceDash
  readonly property int contentWidth: {
    if (glassTiles) return 1205
    if (rumda) return 660
    if (surface) return 520
    if (brute) return 820
    if (nier || spaceDash) return 860
    if (yamiDash) return 780
    if (cozyDash || glyphDash) return 720
    if (pencils) return 64 + 12 + 4 * 200 + 3 * 12
    var w = [], n = 0
    if (showMedia) w.push(360)
    if (showCalendar) w.push(250)
    if (showSide) w.push(238)
    for (var i = 0; i < w.length; i++) n += w[i]
    return Math.max(250, n + Math.max(0, w.length - 1) * gap)
  }
  readonly property int bodyWidth: contentWidth + 2 * pad
  readonly property int bodyHeight: spaceDash ? 540 + 16 + 24 : nier ? 500 + 16 + 24 : yamiDash ? 430 + 16 + 24 : cozyDash ? 440 + 16 + 24 : glyphDash ? 420 + 16 + 24 : brute ? 490 + 16 + 24 : surface ? surfHub.implicitHeight + 16 + 24 : rumda ? 410 + 16 + 36 : glassTiles ? 540 + 16 + 36 : pencils ? 2 * 168 + 12 + 16 + 36 : 300
  readonly property int flare: attached ? style.flare : 0
  readonly property int margin: attached ? 0 : 10       // отступ плавающей карточки от бара
  readonly property int shadowPad: attached ? 0 : 24
  readonly property string animation: String(host.value("dashAnimation"))
  readonly property int duration: Math.max(60, host.num("dashDuration"))

  property real progress: drop.active ? drop.d : !host.dotmatrixDash && host.dashboardOpen ? 1 : 0
  readonly property bool liquid: animation === "liquid"
  // «капля» (style.appear drip, DripMotion): раскрытие — пружина, содержимое — после формы, по бару — рябь
  readonly property bool dripOn: style.drip && !spaceDash && geo.barLayer.width > 0
  DripMotion {
    id: drop
    active: dash.dripOn
    open: !dash.host.dotmatrixDash && dash.host.dashboardOpen
    motion: dash.style.motion
    screenName: dash.screen ? String(dash.screen.name) : ""
    rippleOrigin: Qt.point(dg.startRect.x + dg.startRect.width / 2, dg.startRect.y + dg.startRect.height / 2)
  }
  // liquid открывается с перелётом (OutBack), закрывается без него — иначе капля «проваливается» в бар.
  Behavior on progress {
    enabled: !drop.active
    NumberAnimation {
      duration: dash.liquid ? Math.round(dash.duration * 1.25) : dash.duration
      easing.type: dash.liquid && dash.host.dashboardOpen ? Easing.OutBack : Easing.OutCubic
      easing.overshoot: 1.3
    }
  }
  // grow — высота растёт; slide — сдвиг сверху; fade — только прозрачность (+ лёгкий масштаб);
  // liquid — высота догоняет ширину: сначала капля под баром, потом лист.
  // liquid (Vitreus): окно — вся полоса сверху поверх бара (Ignore), панель начинается прямо на пилюле бара
  // (BarGeom) и растягивается в карточку: ширина ведёт, высота догоняет, скругление — от пилюли к карточке.
  BarGeom { id: geo }
  onVisibleChanged: if (visible) geo.refresh()
  Connections {
    target: dash.host
    function onDashboardOpenChanged() {
      if (dash.host.dashboardOpen) { geo.refresh(); wave.stop(); pull.restore() }
      else if (dash.fromBar && !dash.dripOn) waveDelay.restart()
    }
  }
  // Волна: панель втянулась — по пилюле бара расходятся два световых кольца (у Vitreus бар качается).
  Timer { id: waveDelay; interval: Math.round(dash.duration * 0.7); onTriggered: if (!dash.host.dashboardOpen) wave.restart() }
  property real wv: 0
  NumberAnimation { id: wave; target: dash; property: "wv"; from: 0; to: 1; duration: 620; easing.type: Easing.OutCubic }
  // Бар у любого края: панель встаёт рядом с ним (сверху / снизу — по центру, слева / справа — по середине высоты),
  // перешеек выходит из внутренней кромки пилюли. Окно — весь экран (Ignore), клики — только по панели (mask).
  readonly property bool fromBar: (liquid || dripOn) && geo.barLayer.width > 0
  readonly property string edge: geo.edge
  readonly property bool sideBar: dg.sideBar
  readonly property real scrW: screen ? screen.width : width
  readonly property real scrH: screen ? screen.height : height
  readonly property real m: Math.max(0, progress)
  // откуда и куда растёт: против часов на баре, у бара во всю длину — вплотную и одним куском с ним (DrawerGeom)
  DrawerGeom {
    id: dg
    geo: geo
    bodyWidth: dash.bodyWidth
    bodyHeight: dash.bodyHeight
    progress: dash.progress
    anchorIds: ["vit-clock", "surf-clock", "omarchy.clock", "glyph-clock", "dot-clock"]
    scrW: dash.scrW
    scrH: dash.scrH
    drip: dash.dripOn
    sag: drop.sag
    wobble: drop.wobble
    squareness: dash.style.squareness
    panelRadius: dash.panelRadius
  }
  readonly property real sideX: (width - w) / 2
  readonly property rect startRect: dg.startRect
  readonly property rect endRect: dg.endRect
  readonly property rect morph: dg.morph
  readonly property rect neckBase: dg.neckFor(Qt.rect(hit.x, hit.y, hit.width, hit.height))
  // скругление панели — не пилюля, даже если бар полностью круглый (glyph-pill: radius 99)
  readonly property real panelRadius: Math.min(style.cornerRadius, 28)
  readonly property real morphRadius: dripOn ? dg.dripRadius : geo.radius + (panelRadius - geo.radius) * Math.min(1, m * 2)
  readonly property real h: animation === "grow" ? Math.round(bodyHeight * progress)
    : liquid ? Math.round(bodyHeight * Math.max(0, Math.min(1.04, progress * progress))) : bodyHeight
  readonly property real w: liquid ? Math.round(bodyWidth * Math.max(0.18, Math.min(1.02, 0.18 + 0.82 * Math.sqrt(Math.max(0, progress))))) : bodyWidth
  readonly property real slide: animation === "slide" ? (1 - progress) * -(bodyHeight + margin) : 0
  readonly property real fadeOpacity: animation === "grow" || liquid ? Math.min(1, progress * 3) : progress

  // space — на весь экран, своим окном (DashSpaceFull.qml)
  visible: !host.dotmatrixDash && !spaceDash && (progress > 0.001 || wave.running)
  screen: host.focusedScreen
  // у нижнего бара Hub surface поднимается снизу
  readonly property bool surfBottom: surface && !fromBar && geo.edge === "bottom"
  anchors.top: !surfBottom
  anchors.left: fromBar
  anchors.right: fromBar || surface
  anchors.bottom: fromBar || surfBottom
  // Hub surface — окно у правого края, под кнопкой часов (как у surface-dots), а не по центру
  margins.right: !fromBar && surface && dg.hasButton
    ? Math.max(0, Math.round(scrW - (dg.button.x + dg.button.width / 2) - implicitWidth / 2)) : 0
  exclusionMode: fromBar ? ExclusionMode.Ignore : ExclusionMode.Normal
  exclusiveZone: 0
  implicitWidth: bodyWidth + 2 * Math.max(flare, shadowPad)
  implicitHeight: bodyHeight + margin + shadowPad
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: "omarchy-dashboard"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: !host.dotmatrixDash && !spaceDash && host.dashboardOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  mask: Region { item: dash.cardDrag || dash.pulling ? null : hit; regions: dash.cardDrag || dash.pulling ? [dragAll] : grips.tabItem.visible ? [tabRegion] : [] }
  Region { id: tabRegion; item: grips.tabItem }
  Region { id: dragAll; x: 0; y: 0; width: dash.width; height: dash.height }
  // Плеер берут мышью и вытягивают из дашборда (как у Vitreus): отпустил за его краем — плеер остаётся на столе
  // поверх окон в этой точке, внутри — возвращается на место. Пока тянут, окно — до низа экрана (fromBar).
  property bool cardDrag: false
  // Отрыв от бара (как Desk у Vitreus): тянут за верхнюю полосу — перешеек тянется и рвётся, панель остаётся там, где
  // отпустили (detached: не закрывается кликом мимо, Esc — закрыть); отпустили у бара — прилипает обратно.
  // Место запоминается (DrawerPull): следующее открытие — там же; у кромки рамки / бара панель прилипает и сливается.
  DeskNeighbour {
    id: deskNb
    screenName: dash.screen ? String(dash.screen.name) : ""
    active: dash.fromBar && dash.style.liquid && !dash.style.plastic && dash.m > 0.9 && !dash.loose
    rect: Qt.rect(hit.x, hit.y, hit.width, hit.height)
  }
  DrawerPull {
    id: pull
    dg: dg
    key: "dashboard"
    screenName: dash.screen ? String(dash.screen.name) : ""
    bodyWidth: dash.bodyWidth
    bodyHeight: dash.bodyHeight
  }
  readonly property bool detached: pull.detached
  readonly property bool pulling: pull.pulling
  readonly property point freePos: pull.freePos
  readonly property bool snapping: pull.snapping
  readonly property bool loose: fromBar && (detached || pulling)
  readonly property real pullDist: loose ? pull.dist : 0
  // перешеек: держится, пока панель рядом, тянется и рвётся у 170 px
  readonly property real neckK: !fromBar ? 0 : !loose ? dg.neckK : pulling && pullDist < 170 ? dg.neckK + pullDist * 0.35 : 0

  HyprlandFocusGrab {
    active: !dash.host.dotmatrixDash && !dash.spaceDash && dash.host.dashboardOpen && !dash.detached
    windows: [dash]
    onCleared: dash.host.dashboardOpen = false
  }

  // «из воды»: плитки всплывают по очереди (rise), экран слегка темнеет, по кромке у бара бежит волна
  property real rise: 0
  SequentialAnimation {
    id: riseAnim
    PauseAnimation { duration: Math.round(dash.duration * 0.45) }
    NumberAnimation { target: dash; property: "rise"; from: 0; to: 1; duration: 1100; easing.type: Easing.Linear }
  }
  Connections {
    target: dash.host
    function onDashboardOpenChanged() { if (dash.host.dashboardOpen && dash.vit) riseAnim.restart(); else { riseAnim.stop(); dash.rise = 0 } }
  }
  Rectangle {
    visible: dash.vit && !dash.plainRise && dash.fromBar
    anchors.fill: parent
    color: "black"
    opacity: 0.18 * Math.min(1, Math.max(0, dash.progress))
  }
  property real wavePhase: 0
  NumberAnimation on wavePhase { from: 0; to: 1; duration: 1400; loops: Animation.Infinite; running: dash.vit && !dash.plainRise && dash.visible && dash.rise < 1 }

  Repeater {
    model: dash.fromBar && wave.running ? 2 : 0
    Rectangle {
      required property int index
      readonly property real k: Math.max(0, Math.min(1, dash.wv * 1.25 - index * 0.25))
      readonly property real ax: dash.sideBar ? 4 : 18
      readonly property real ay: dash.sideBar ? 18 : 4
      x: dash.startRect.x - ax * k * (index + 1)
      y: dash.startRect.y - ay * k * (index + 1)
      width: dash.startRect.width + 2 * ax * k * (index + 1)
      height: dash.startRect.height + 2 * ay * k * (index + 1)
      radius: height / 2
      color: "transparent"
      border.width: 1.5
      border.color: Qt.rgba(1, 1, 1, 0.55 * (1 - k))
    }
  }

  // Всё содержимое — в «листе», который сдвигается при slide.
  Item {
    id: sheet
      // Retro у Vitreus на ходу пикселится (DripMotion.pixel, Pixelate.qml)
      layer.enabled: dash.style.base === "retro" && drop.active && drop.pixel > 1
      layer.effect: Pixelate { px: drop.pixel }
    width: dash.width
    height: dash.height
    y: dash.slide
    opacity: dash.fadeOpacity
    scale: dash.animation === "fade" ? 0.97 + 0.03 * dash.progress : 1
    transformOrigin: Item.Top

    Item {
      id: hit
      x: dash.loose ? dash.freePos.x : dash.fromBar ? dash.morph.x : dash.sideX
      y: dash.loose ? dash.freePos.y : dash.fromBar ? dash.morph.y : dash.margin
      width: dash.loose ? dash.bodyWidth : dash.fromBar ? dash.morph.width : dash.w
      height: dash.loose ? dash.bodyHeight : dash.fromBar ? dash.morph.height : dash.h
      Behavior on x { enabled: dash.snapping; NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
      Behavior on y { enabled: dash.snapping; NumberAnimation { duration: 320; easing.type: Easing.OutBack } }

      // ручки отрыва: верхняя полоса и красный язычок Retro (его рисует StyleCard)
      PullGrip {
        id: grips
        pull: pull
        active: dash.fromBar && dash.host.dashboardOpen
        stripHeight: 18
        ink: dash.host.foreground
        tabShown: dash.style.plastic && dash.style.base === "retro" && (dash.loose || dg.mergeEdges.indexOf("top") === -1)
          && pull.mergeEdges.indexOf("top") === -1
      }
    }

    // attached: контур с вогнутыми углами сверху.
    Shape {
      visible: dash.attached
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        id: outline
        // Пока дашборд ниже радиуса, вогнутый угол сплющен по высоте (эллипс), а нижние
        // углы берут только оставшуюся высоту — контур не ломается при любой высоте.
        readonly property real fy: Math.min(dash.flare, dash.h)
        readonly property real br: Math.max(0, Math.min(dash.style.cornerRadius, (dash.h - fy) / 2))
        readonly property real left: hit.x
        readonly property real right: hit.x + hit.width

        fillColor: dash.style.color
        strokeWidth: -1
        startX: outline.left - dash.flare
        startY: 0

        PathLine { x: outline.right + dash.flare; y: 0 }
        PathArc { x: outline.right; y: outline.fy; radiusX: Math.max(0.01, dash.flare); radiusY: Math.max(0.01, outline.fy); direction: PathArc.Counterclockwise }
        PathLine { x: outline.right; y: dash.h - outline.br }
        PathArc { x: outline.right - outline.br; y: dash.h; radiusX: Math.max(0.01, outline.br); radiusY: Math.max(0.01, outline.br) }
        PathLine { x: outline.left + outline.br; y: dash.h }
        PathArc { x: outline.left; y: dash.h - outline.br; radiusX: Math.max(0.01, outline.br); radiusY: Math.max(0.01, outline.br) }
        PathLine { x: outline.left; y: outline.fy }
        PathArc { x: outline.left - dash.flare; y: 0; radiusX: Math.max(0.01, dash.flare); radiusY: Math.max(0.01, outline.fy); direction: PathArc.Counterclockwise }
      }
    }

    // floating: карточка с рамкой и тенью.
    // Материал стиля (бумага, неоморфизм, брутализм, кант, неон) — StyleCard вместо карточки.
    StyleCard {
      visible: !dash.attached && dash.style.card
      style: dash.style
      seed: 3
      glassLayer: "omarchy-dashboard"
      decor: true
      glassOrigin: dash.fromBar ? Qt.point(hit.x, hit.y) : Qt.point(NaN, NaN)
      // перешеек к пилюле бара: панель стекает из бара одним куском стекла (Vitreus)
      glassBleed: pull.stuck ? 2 * dg.fillet + 60 : dash.fromBar && dash.neckK > 0 ? Math.max(Math.max(dash.neckBase.x - hit.x - hit.width, hit.x - dash.neckBase.x - dash.neckBase.width),
                                                             Math.max(dash.neckBase.y - hit.y - hit.height, hit.y - dash.neckBase.y - dash.neckBase.height), 0) + 40 + dg.fillet + 6 : 0
      // опора — тонкая полоска у нижней кромки пилюли: перешеек выходит из края бара, не закрывая его содержимое
      glassJoin: dash.fromBar && pull.stuck ? Qt.rect(pull.strip.x - hit.x, pull.strip.y - hit.y, pull.strip.width, pull.strip.height)
        : dash.fromBar && dash.neckK > 0 ? Qt.rect(dash.neckBase.x - hit.x, dash.neckBase.y - hit.y, dash.neckBase.width, dash.neckBase.height) : Qt.rect(0, 0, 0, 0)
      glassJoinRadius: 2.5
      glassJoinK: pull.stuck ? dg.fillet : dash.neckK
      // у рамки — ещё и крыло в её кромку; стекло внутри бара и рамки не рисуется (там своё)
      readonly property bool docked: dash.fromBar && !dash.loose
      glassJoin2: docked && dg.wing.width > 0 && dg.wingK > 0.5 ? Qt.rect(dg.wing.x - hit.x, dg.wing.y - hit.y, dg.wing.width, dg.wing.height) : Qt.rect(0, 0, 0, 0)
      glassJoin2K: dg.wingK
      // соседняя стеклянная карточка стола (другое окно) — одним куском с панелью (DeskNeighbour)
      glassJoin3: deskNb.rel(Qt.point(hit.x, hit.y))
      glassJoin3K: deskNb.nb ? 26 : 0
      glassJoin3Radius: deskNb.nb ? deskNb.nb.r : 16
      glassCut3: deskNb.cutRel(Qt.point(hit.x, hit.y))
      glassCut: dash.fromBar ? Qt.rect(dg.cut.x - hit.x, dg.cut.y - hit.y, dg.cut.width, dg.cut.height) : Qt.rect(0, 0, 0, 0)
      glassCut2: dash.fromBar && pull.stuck ? Qt.rect(pull.cut.x - hit.x, pull.cut.y - hit.y, pull.cut.width, pull.cut.height)
        : docked && dg.cut2.width > 0 ? Qt.rect(dg.cut2.x - hit.x, dg.cut2.y - hit.y, dg.cut2.width, dg.cut2.height) : Qt.rect(0, 0, 0, 0)
      mergeFillet: dg.fillet
      mergeEdges: docked && dash.m > 0.6 ? dg.mergeEdges : dash.fromBar && dash.m > 0.6 ? pull.mergeEdges : []
      x: hit.x
      y: hit.y
      width: hit.width
      height: hit.height
      radius: dash.fromBar ? Math.min(dash.morphRadius, height / 2) : Math.min(dash.style.cornerRadius, height / 2)
    }
    Rectangle {
      visible: !dash.attached && !dash.style.card
      x: hit.x
      y: hit.y
      width: hit.width
      height: hit.height
      radius: Math.min(dash.style.cornerRadius, height / 2)
      color: dash.style.color
      border.width: dash.style.borderWidth
      border.color: dash.style.borderColor
      layer.enabled: dash.style.shadowOn
      layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "#000000"
        shadowOpacity: dash.style.shadowOpacity
        shadowBlur: dash.style.shadowBlur
        shadowVerticalOffset: 4 * dash.style.lift
      }
    }

    // волна вдоль кромки у бара, пока плитки всплывают («из воды»): два гребня, бегут вдоль кромки и стихают
    Repeater {
      model: dash.vit && !dash.plainRise && dash.fromBar && dash.rise < 1 ? 2 : 0
      Shape {
        id: crest
        required property int index
        readonly property bool side: dash.edge === "left" || dash.edge === "right"
        readonly property real amp: (5 - crest.index * 2) * (1 - dash.rise)
        readonly property real inset: 6 + crest.index * 7
        anchors.fill: parent
        opacity: 0.55 - crest.index * 0.2
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeColor: dash.host.accent; strokeWidth: 2 - crest.index * 0.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap
          PathPolyline {
            path: {
              var pts = [], n = 48, r = Qt.rect(hit.x, hit.y, hit.width, hit.height)
              var L = crest.side ? r.height : r.width
              for (var i = 0; i <= n; i++) {
                var a = i / n * L
                var off = crest.amp * Math.sin(2 * Math.PI * (a / 70 - dash.wavePhase - crest.index * 0.3)) * Math.sin(Math.PI * i / n)
                if (dash.edge === "left") pts.push(Qt.point(r.x + crest.inset + off, r.y + a))
                else if (dash.edge === "right") pts.push(Qt.point(r.x + r.width - crest.inset + off, r.y + a))
                else if (dash.edge === "bottom") pts.push(Qt.point(r.x + a, r.y + r.height - crest.inset + off))
                else pts.push(Qt.point(r.x + a, r.y + crest.inset + off))
              }
              return pts
            }
          }
        }
      }
    }
    Item {
      id: content
      x: dash.loose ? hit.x : dash.fromBar ? dash.endRect.x : dash.sideX + (dash.w - dash.bodyWidth) / 2
      y: dash.loose ? hit.y : dash.fromBar ? dash.endRect.y + (dash.edge === "top" ? 14 : dash.edge === "bottom" ? -14 : 0) * (1 - Math.min(1, dash.dripOn ? drop.reveal : dash.m)) + (dash.dripOn ? drop.sag * (dash.edge === "bottom" ? -0.5 : dash.edge === "top" ? 0.5 : 0) : 0) : hit.y
      width: dash.bodyWidth
      height: dash.fromBar ? dash.bodyHeight : dash.h
      clip: !dash.fromBar
      opacity: dash.dripOn ? drop.reveal : dash.animation === "grow" || dash.liquid ? Math.max(0, (Math.min(1, dash.progress) - (dash.liquid ? 0.55 : 0.35)) / (dash.liquid ? 0.45 : 0.65)) : 1
      focus: dash.host.dashboardOpen
      Keys.onEscapePressed: dash.host.dashboardOpen = false
      // клавиатура: стрелки / hjkl / Tab — по кнопкам, Enter — нажать (KeyNav)
      Keys.onPressed: function(e) { if (keyNav.handle(e)) e.accepted = true }
      KeyNav { id: keyNav; anchors.fill: parent; z: 999; scope: parent; active: dash.host.dashboardOpen; ring: dash.nier ? "#6e2a2a" : dash.host.accent }

      DashYami { visible: dash.yamiDash; x: dash.pad; y: 16; host: dash.host; rise: dash.rise }
      DashCozy { visible: dash.cozyDash; x: dash.pad; y: 16; host: dash.host; rise: dash.rise }
      DashGlyph { visible: dash.glyphDash; x: dash.pad; y: 16; host: dash.host; rise: dash.rise }
      DashSpace { visible: dash.spaceDash; x: dash.pad; y: 16; host: dash.host; rise: dash.rise }
      DashNier {
        visible: dash.nier
        x: dash.pad
        y: 16
        host: dash.host
        rise: dash.rise
      }
      DashBrute {
        visible: dash.brute
        x: dash.pad
        y: 16
        host: dash.host
        rise: dash.rise
      }
      DashSurface {
        id: surfHub
        visible: dash.surface
        x: dash.pad
        y: 16
        host: dash.host
        rise: dash.rise
      }
      DashRumda {
        visible: dash.rumda
        x: dash.pad
        y: 16
        host: dash.host
        rise: dash.rise
      }
      DashGlass {
        visible: dash.glassTiles
        x: dash.pad
        y: 16
        host: dash.host
        rise: dash.rise
      }
      DashVitreus {
        visible: dash.pencils
        x: dash.pad
        y: 16
        host: dash.host
        rise: dash.rise
        edge: dash.edge
      }
      Row {
        visible: !dash.vit
        x: dash.pad
        y: 16
        height: dash.bodyHeight - 36
        spacing: dash.gap

        DashMedia {
          id: dm
          visible: dash.showMedia; host: dash.host; width: 360; height: parent.height
          z: dash.cardDrag ? 10 : 0
          // Вынос плеера (как у Vitreus): карточка тянется за курсором на пружине 415/24 («как капля»), приподнимается,
          // а оторвавшись больше чем на 16 px — получает своё стекло; отпустили за панелью — остаётся там на столе
          // (Widgets.detachAt), панель втягивается в бар; внутри — пружиной возвращается на место.
          readonly property bool vitDrag: dm.vit && dash.style.liquid
          property real lift: dmDrag.active ? 1 : 0
          Behavior on lift { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
          property bool torn: false
          property bool dropped: false
          opacity: dropped ? 0 : 1
          Spring { id: fx; stiffness: 415; damping: 24; motion: dash.style.motion }
          Spring { id: fy; stiffness: 415; damping: 24; motion: dash.style.motion }
          transform: [
            Translate { id: dmT; x: dm.vitDrag ? fx.value : dmT.dx; y: dm.vitDrag ? fy.value : dmT.dy; property real dx: 0; property real dy: 0 },
            Scale { origin.x: dm.width / 2; origin.y: dm.vit ? 74 : dm.height / 2; xScale: 1 + 0.04 * dm.lift; yScale: 1 + 0.04 * dm.lift }
          ]
          // своё стекло оторванной карточки
          LiquidGlass {
            visible: dm.vitDrag && dm.torn
            z: -1
            x: (dm.width - 288) / 2; y: 0
            width: 288; height: 148
            radius: 18
            tintColor: dash.host.background
            opacity: dm.torn ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
          }
          DragHandler {
            id: dmDrag
            target: null
            enabled: dash.fromBar
            dragThreshold: 10
            onActiveChanged: {
              if (active) { dash.cardDrag = true; dm.dropped = false; dm.torn = false; return }
              var c = dm.mapToItem(null, dm.width / 2 + 0, (dm.vit ? 74 : dm.height / 2) + 0)
              var out = c.y > hit.y + hit.height + 30 || c.y < hit.y - 30 || c.x < hit.x - 30 || c.x > hit.x + hit.width + 30
              if (out && dash.screen) {
                dash.host.detachAt("media", String(dash.screen.name), c.x / dash.screen.width, c.y / dash.screen.height)
                // карточка уже на столе ровно здесь — эта прячется сразу, без отскока, и встаёт на место, когда панель закроется
                dm.dropped = true
                resetLater.restart()
              } else {
                fx.target = 0; fy.target = 0
                back.restart()
              }
              dm.torn = false
              dash.cardDrag = false
            }
            onTranslationChanged: {
              if (!active) return
              dmT.dx = translation.x; dmT.dy = translation.y
              fx.target = translation.x; fy.target = translation.y
              if (Math.sqrt(translation.x * translation.x + translation.y * translation.y) > 16) dm.torn = true
            }
          }
          Timer { id: resetLater; interval: 900; onTriggered: { fx.snap(0); fy.snap(0); dmT.dx = 0; dmT.dy = 0; dm.dropped = false } }
          ParallelAnimation {
            id: back
            NumberAnimation { target: dmT; property: "dx"; to: 0; duration: 260; easing.type: Easing.OutBack }
            NumberAnimation { target: dmT; property: "dy"; to: 0; duration: 260; easing.type: Easing.OutBack }
          }
        }
        DashCalendar { visible: dash.showCalendar; host: dash.host; width: 250; height: parent.height }
        Column {
          visible: dash.showSide
          width: 238
          height: parent.height
          spacing: 12
          DashWeather { visible: dash.showWeather; host: dash.host; width: parent.width; height: dash.showStats ? 116 : parent.height }
          DashStats { visible: dash.showStats; host: dash.host; width: parent.width; height: dash.showWeather ? parent.height - 128 : parent.height }
        }
      }
    }
  }
}
