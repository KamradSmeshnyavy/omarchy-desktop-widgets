import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import ".." as W
import qs.Commons as Commons



// Из glyph-rice (GPL-3.0). скриншот: экран замирает (grim в файл, кадр под оверлеем) и гаснет; область — белая рамка 1px с точками по углам
// и размером Doto, у курсора лупа — пиксели точками в круге и цвет. Режимы — чипы в пилюле снизу.
// Выстрел: рамка вспыхивает белым (запись — красным), снимок уже в буфере и в папке, карточка в углу; клик — правка (Editor)
Scope {
    id: root

    readonly property var modes: ["region", "window", "screen", "record"]
    readonly property var delays: [0, 3, 13]
    readonly property string run: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string shimDir: String(Qt.resolvedUrl("../scripts/shot-region")).replace(/^file:\/\//, "")
    property bool flip: false

    property int mode: 0
    property int delay: 0
    property string frozen: ""
    property var scr: null
    // логических пикселей на пиксель макета — как у Stage на этом экране
    readonly property real s: scr ? Math.min(scr.width / 1920, scr.height / 1080) : 1
    // всё ниже — в пикселях макета (Stage); логические = × root.s, кадра — × k
    property var wins: []       // окна текущего ws: { x, y, w, h }
    property rect drag: Qt.rect(0, 0, 0, 0) // w = 0 — ничего не выбрано
    property real mx: 0
    property real my: 0
    readonly property var hover: wins.find(w => mx >= w.x && mx < w.x + w.w && my >= w.y && my < w.y + w.h) ?? null
    readonly property rect sel: mode === 2 ? Qt.rect(0, 0, stage.width, stage.height)
        : mode === 1 ? (hover ? Qt.rect(hover.x, hover.y, hover.w, hover.h) : Qt.rect(0, 0, 0, 0))
        : drag
    readonly property real k: frozenImg.sourceSize.width / Math.max(1, stage.width)

    // последний выстрел: для вспышки и карточки
    property string shot: ""
    property string shotWhat: ""
    property string shotDims: ""
    property rect shotRect
    property bool shotRec: false

    function open() {
        if (aim.visible) return;
        const mon = Hyprland.focusedMonitor;
        scr = Quickshell.screens.find(s => s.name === mon?.name) ?? Quickshell.screens[0];
        Hyprland.refreshToplevels();
        picker.unloadImage(frozenImg.source); // холст держит кадр в памяти, пока не выгрузим
        // ppm без сжатия — grim 90 мс против 450 у png. Два имени по очереди вместо удаления старых: кэш картинок
        // различает их по пути, а rm по пути из переменной здесь не делаем
        flip = !flip;
        freeze.next = `${run}/omarchy-shot-frozen-${flip ? "a" : "b"}.ppm`;
        freeze.exec(["grim", "-t", "ppm", "-o", scr.name, freeze.next]);
    }
    function close() { aim.shown = false; }

    function fire() {
        const r = sel.width > 2 && sel.height > 2 ? sel : Qt.rect(0, 0, stage.width, stage.height);
        const full = r.width === stage.width && r.height === stage.height;
        const s = root.s, w = Math.round(r.width * s), h = Math.round(r.height * s);
        const x = Math.round(scr.x + r.x * s), y = Math.round(scr.y + r.y * s);
        shotRect = r;
        shotRec = mode === 3;
        shotWhat = `${modes[mode]} · ${Qt.formatTime(new Date(), "hh:mm")}`;
        shotDims = `${w}×${h}`;
        // оверлей гаснет сразу, без анимации: запись и снимок с таймером идут с живого экрана
        aim.snap = true;
        aim.shown = false;
        if (shotRec) {
            // запись — стоковой omarchy-capture-screenrecording (её останавливают Quick, Alt+Print и она же):
            // область отдаёт шим scripts/shot-region, звук и камера — из quick.json (настройки записи в Quick)
            Quickshell.execDetached({ command: ["sh", "-c", 'sleep "$1"; c="$HOME/.config/omarchy/quick.json"; a=$(jq -r ".recAudio // 0" "$c" 2>/dev/null || echo 0)\n'
                + 'set --; [ "$a" = 1 ] || [ "$a" = 3 ] && set -- "$@" --with-desktop-audio; [ "$a" = 2 ] || [ "$a" = 3 ] && set -- "$@" --with-microphone-audio\n'
                + '[ "$(jq -r ".recWebcam // false" "$c" 2>/dev/null)" = true ] && set -- "$@" --with-webcam\n'
                + 'if [ "$FULL" = 1 ]; then exec omarchy-capture-screenrecording --fullscreen "$@"; fi\n'
                + 'PATH="$SHIM:$PATH" SHOT_REGION="$REGION" exec omarchy-capture-screenrecording "$@"',
                "sh", String(delay)], environment: { FULL: full ? "1" : "0", REGION: `${x},${y} ${w}x${h}`, SHIM: root.shimDir } });
            return fx.restart();
        }
        // без таймера режем замёрзший кадр — что видел, то и снял; с таймером снимаем живой экран
        // vips, в отличие от magick, падает на рамке за краем кадра на пиксель — дробный масштаб, поэтому зажимаем
        const cx = Math.round(r.x * k), cy = Math.round(r.y * k);
        const crop = `${cx} ${cy} ${Math.min(Math.round(r.width * k), frozenImg.sourceSize.width - cx)} ${Math.min(Math.round(r.height * k), frozenImg.sourceSize.height - cy)}`;
        take.exec(["sh", "-c", `d="\${OMARCHY_SCREENSHOT_DIR:-$(xdg-user-dir PICTURES)/Screenshots}"; mkdir -p "$d"; f="$d/shot-$(date +%F_%H-%M-%S).png"
            if [ "$1" = 0 ]; then vips crop "$4" "$f[compression=1]" $2 2>/dev/null; else sleep "$1"; grim -g "$3" "$f"; fi \
                && wl-copy -t image/png < "$f" && printf '%s' "$f"`,
            "sh", String(delay), crop, `${x},${y} ${w}x${h}`, frozen]);
    }

    Process {
        id: freeze
        property string next
        stdout: StdioCollector {
            onStreamFinished: {}
        }
        onExited: code => {
            if (code !== 0) return;
            {
                root.frozen = freeze.next; // только теперь: файл дописан
                root.mode = 0;
                root.drag = Qt.rect(0, 0, 0, 0);
                const s = root.s;
                root.wins = Hyprland.toplevels.values
                    .filter(t => t.workspace?.id === Hyprland.focusedMonitor?.activeWorkspace?.id && t.lastIpcObject?.size)
                    .sort((a, b) => (b.lastIpcObject.floating ?? false) - (a.lastIpcObject.floating ?? false)) // плавающие сверху
                    .map(t => ({ x: (t.lastIpcObject.at[0] - root.scr.x) / s, y: (t.lastIpcObject.at[1] - root.scr.y) / s,
                                 w: t.lastIpcObject.size[0] / s, h: t.lastIpcObject.size[1] / s }));
                aim.snap = false;
                aim.shown = true;
                stage.forceActiveFocus();
            }
        }
    }
    Process {
        id: take
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text) return;
                root.shot = text;
                fx.restart();
            }
        }
    }

    ShotEditor { id: editor }

    // ============ прицел ============
    PanelWindow {
        id: aim

        // t: 0 → 1 за GTheme.t. Открывается кадр сразу (он и так совпадает с экраном), гаснет целиком; snap — без анимации
        property bool shown: false
        property bool snap: false
        property real t: shown ? 1 : 0
        Behavior on t { enabled: !aim.snap; NumberAnimation { duration: GTheme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: GTheme.glide } }

        screen: root.scr
        visible: t > 0
        anchors { left: true; right: true; top: true; bottom: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "glyph-shot"

        Stage {
            id: stage
            opacity: aim.shown ? 1 : aim.t
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) root.close();
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.fire();
                else if (e.key === Qt.Key_Space) root.mode = 1;
                else if (e.key === Qt.Key_Tab) root.mode = (root.mode + 1) % 4;
                else if (e.key === Qt.Key_Backtab) root.mode = (root.mode + 3) % 4;
                else if (e.key === Qt.Key_T) root.delay = (root.delay + 1) % 3;
                else return;
                e.accepted = true;
            }

            Image {
                id: frozenImg
                anchors.fill: parent
                cache: false
                source: root.frozen ? "file://" + root.frozen : "" // кэш общий с лупой и пипеткой: кадр декодится раз, не трижды
            }

            // всё вне рамки гаснет; пока рамки нет — гаснет слегка
            Item {
                id: dim
                anchors.fill: parent
                opacity: aim.t
                readonly property color shade: GTheme.fade(GTheme.bg, root.sel.width > 0 ? 0.74 : 0.35)
                readonly property real rx: root.sel.width > 0 ? root.sel.x : 0
                readonly property real ry: root.sel.width > 0 ? root.sel.y : 0
                readonly property real rw: root.sel.width > 0 ? root.sel.width : 0
                readonly property real rh: root.sel.width > 0 ? root.sel.height : 0
                Rectangle { width: dim.width; height: dim.ry; color: dim.shade }
                Rectangle { y: dim.ry + dim.rh; width: dim.width; height: dim.height - y; color: dim.shade }
                Rectangle { y: dim.ry; width: dim.rx; height: dim.rh; color: dim.shade }
                Rectangle { x: dim.rx + dim.rw; y: dim.ry; width: dim.width - x; height: dim.rh; color: dim.shade }
            }

            // перекрестье — пунктир точками через весь экран
            Dots { y: Math.round(root.my) - 4; width: parent.width; height: 8; opacity: 0.5 * aim.t }
            Dots { x: Math.round(root.mx) - 4; width: 8; height: parent.height; opacity: 0.5 * aim.t }

            // рамка: 1px White, трети точками, точки по углам; сверху режим и размер
            Item {
                id: vf
                visible: root.sel.width > 0
                opacity: aim.t
                x: root.sel.x
                y: root.sel.y
                width: root.sel.width
                height: root.sel.height

                Rectangle { visible: !GTheme.nd; anchors.fill: parent; color: "transparent"; border { width: 1; color: GTheme.fg } }
                // Nodes: стороны рамки продолжены до краёв экрана, на их концах — координаты, по углам — уголки
                Item {
                    visible: GTheme.nd
                    anchors.fill: parent
                    component Ray: Rectangle { color: GTheme.fg; opacity: 0.28 }
                    Ray { y: -vf.y; width: 1; height: stage.height }
                    Ray { x: vf.width - 1; y: -vf.y; width: 1; height: stage.height }
                    Ray { x: -vf.x; width: stage.width; height: 1 }
                    Ray { x: -vf.x; y: vf.height - 1; width: stage.width; height: 1 }
                    Lb { x: 8; y: 10 - vf.y; px: 11; text: "x " + Math.round(vf.x * root.s) }
                    Lb { x: 10 - vf.x; y: 6; px: 11; text: "y " + Math.round(vf.y * root.s) }
                    W.NdBox { anchors.fill: parent; color: "transparent"; pal: GTheme.nb; arm: Math.min(30, vf.width / 3, vf.height / 3); thick: 3 }
                }
                Repeater {
                    model: GTheme.nd ? 0 : 2
                    Item {
                        required property int index
                        anchors.fill: parent
                        Dots { x: parent.width * (index + 1) / 3 - 4; width: 8; height: parent.height; opacity: 0.3 }
                        Dots { y: parent.height * (index + 1) / 3 - 4; width: parent.width; height: 8; opacity: 0.3 }
                    }
                }
                Repeater {
                    model: GTheme.nd ? 0 : 4
                    Rectangle {
                        required property int index
                        x: (index % 2 ? vf.width : 0) - 6
                        y: (index > 1 ? vf.height : 0) - 6
                        width: 12
                        height: 12
                        radius: 6
                        color: GTheme.fg
                    }
                }

                // над рамкой; у верхнего края — внутри
                Item {
                    y: vf.y > 70 ? -height - 18 : 18
                    width: parent.width
                    height: dims.height
                    Row {
                        x: 2
                        anchors.bottom: parent.bottom
                        spacing: 10
                        // запись — красная точка: единственное «живое» на экране
                        Rectangle { visible: root.mode === 3; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: GTheme.accent }
                        Lb { text: root.modes[root.mode]; color: GTheme.fg }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 2
                        spacing: 14
                        Lb { anchors.bottom: parent.bottom; text: `${Math.round(root.sel.width * root.k)}×${Math.round(root.sel.height * root.k)} px` }
                        Num { id: dims; text: `${Math.round(root.sel.width * root.s)}×${Math.round(root.sel.height * root.s)}` }
                    }
                }
            }

            // лупа: пиксели под курсором ×12, каждый — точка (Dm с шагом в пиксель), снизу координаты и цвет
            Item {
                id: loupe
                readonly property int px: Math.floor(root.mx * root.k)
                readonly property int py: Math.floor(root.my * root.k)
                readonly property int zoom: 12
                opacity: aim.t
                x: root.mx + 24 + width > stage.width ? root.mx - 24 - width : root.mx + 24
                y: root.my + 24 + height > stage.height ? root.my - 24 - height : root.my + 24
                width: 180
                height: 240

                // цвет пикселя: читаем из 1×1 холста, он прячется под лупой
                Canvas {
                    id: picker
                    property string hex: "#000000"
                    x: 90
                    y: 90
                    width: 1
                    height: 1
                    onImageLoaded: requestPaint()
                    onPaint: {
                        const g = getContext("2d"), src = frozenImg.source.toString();
                        if (!isImageLoaded(src)) return loadImage(src);
                        g.drawImage(src, loupe.px, loupe.py, 1, 1, 0, 0, 1, 1);
                        const d = g.getImageData(0, 0, 1, 1).data;
                        hex = "#" + [d[0], d[1], d[2]].map(v => v.toString(16).padStart(2, "0")).join("").toUpperCase();
                    }
                    Connections { target: loupe; function onPxChanged() { picker.requestPaint(); } function onPyChanged() { picker.requestPaint(); } }
                }

                Rectangle { x: 6; y: 6; width: 168; height: 168; radius: GTheme.nd ? 0 : 84; color: GTheme.bg }
                // 13 × 13 пикселей; сетка точек совпадает с пикселями: центр — середина 7-й клетки
                Item {
                    x: 12
                    y: 12
                    width: 13 * loupe.zoom
                    height: 13 * loupe.zoom
                    layer.enabled: !GTheme.nd   // у Nodes пиксели квадратные, как есть
                    clip: true
                    layer.effect: Dm { step: loupe.zoom; circle: !GTheme.nd }
                    Image {
                        source: frozenImg.source
                        cache: false
                        smooth: false
                        width: frozenImg.sourceSize.width * loupe.zoom
                        height: frozenImg.sourceSize.height * loupe.zoom
                        x: (6 - loupe.px) * loupe.zoom
                        y: (6 - loupe.py) * loupe.zoom
                    }
                }
                Rectangle { x: 80; y: 80; width: 20; height: 20; radius: GTheme.nd ? 0 : 10; color: "transparent"; border { width: 1.5; color: GTheme.nd ? Commons.Color.accent : GTheme.fg } }
                W.NdBox { visible: GTheme.nd; x: 4; y: 4; width: 172; height: 172; color: "transparent"; pal: GTheme.nb; arm: 14 }
                Ring { visible: !GTheme.nd; width: 180; height: 180; n: 48; dot: 3 }

                ShotPill {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                    height: 44
                    pad: GTheme.nd ? 10 : 18
                    spacing: GTheme.nd ? 8 : 12
                    Num { anchors.verticalCenter: parent.verticalCenter; text: `${Math.round(root.mx * root.s)} · ${Math.round(root.my * root.s)}`; font.pixelSize: GTheme.nd ? 18 : 26 }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: GTheme.nd ? 0 : 6; color: picker.hex; border { width: 1; color: GTheme.s3 } }
                    Lb { anchors.verticalCenter: parent.verticalCenter; text: picker.hex; px: 11 }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.CrossCursor
                property point from
                onPositionChanged: e => {
                    root.mx = e.x;
                    root.my = e.y;
                    if (pressed && (root.mode === 0 || root.mode === 3))
                        root.drag = Qt.rect(Math.min(from.x, e.x), Math.min(from.y, e.y), Math.abs(e.x - from.x), Math.abs(e.y - from.y));
                }
                onPressed: e => {
                    if (root.mode === 1 || root.mode === 2) return root.fire(); // окно или экран — снимаем по клику
                    from = Qt.point(e.x, e.y);
                    root.drag = Qt.rect(e.x, e.y, 0, 0);
                }
            }

            // режимы и таймер — чипы в пилюле, под ней клавиши; доезжают снизу
            Column {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 44 - 24 * (1 - aim.t) }
                opacity: aim.t
                spacing: 12
                ShotPill {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    Repeater {
                        model: root.modes
                        ShotChip {
                            required property string modelData
                            required property int index
                            text: modelData
                            on: index === root.mode
                            onClicked: root.mode = index
                        }
                    }
                    Item { width: 18; height: 36; Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: GTheme.nd ? 0 : 2; color: GTheme.mute } }
                    ShotChip {
                        text: root.delay ? `${root.delays[root.delay]}s` : "timer"
                        on: root.delay > 0
                        onClicked: root.delay = (root.delay + 1) % 3
                    }
                }
                ShotPill {
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 36
                    pad: 22
                    spacing: 28
                    Repeater {
                        model: ["drag select", "space window", "tab mode", "t timer", "↵ capture", "esc cancel"]
                        Lb { required property string modelData; text: modelData; px: 10 }
                    }
                }
            }
        }
    }

    // ============ выстрел: рамка вспыхивает, снимок въезжает карточкой в правый нижний угол ============
    PanelWindow {
        id: fired
        screen: root.scr
        visible: false
        anchors { left: true; right: true; top: true; bottom: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region { item: root.shotRec ? null : card } // мимо карточки клики проходят насквозь
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "glyph-shot"

        Stage {
            id: fstage

            // вспышка: снятая область светится белым и гаснет. Запись — красная рамка снаружи, без заливки и свечения:
            // рекордер стартует, пока она гаснет, в кадр попасть не должна. ponytail: у записи всего экрана рамка за краем — не видна
            Rectangle {
                id: flash
                readonly property real o: root.shotRec ? 4 : 0
                x: root.shotRect.x - o
                y: root.shotRect.y - o
                width: root.shotRect.width + o * 2
                height: root.shotRect.height + o * 2
                color: root.shotRec ? "transparent" : GTheme.fade(GTheme.fg, 0.12)
                border { width: 2; color: root.shotRec ? GTheme.accent : GTheme.fg }
                layer.enabled: fired.visible && !root.shotRec && !GTheme.nd
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: GTheme.glow
                    shadowBlur: 0.7
                    blurMax: 20
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
            }

            // Nodes: от снятой области к карточке тянется линия с квадратом на конце
            Item {
                visible: GTheme.nd && !root.shotRec
                opacity: card.t
                readonly property real ax: root.shotRect.x + root.shotRect.width / 2
                readonly property real ay: Math.min(root.shotRect.y + root.shotRect.height, fstage.height)
                readonly property real by: Math.max(card.y + card.height / 2, 0)
                Rectangle { x: parent.ax; y: Math.min(parent.ay, parent.by); width: 1; height: Math.abs(parent.by - parent.ay) * card.t; color: GTheme.fg; opacity: 0.6 }
                Rectangle { x: Math.min(parent.ax, card.x); y: parent.by; width: Math.max(0, card.x - parent.ax) * card.t; height: 1; color: GTheme.fg; opacity: 0.6 }
                Rectangle { visible: card.x > parent.ax; x: card.x - 4; y: parent.by - 4; width: 9; height: 9; color: Commons.Color.accent }
            }

            // карточка: Surface, скругление 40, снимок со скруглением 24 — концентрично
            Rectangle {
                id: card
                property real t: 0
                visible: !root.shotRec
                x: fstage.width - 28 - width + 48 * (1 - t)
                y: fstage.height - 28 - height
                opacity: t
                width: 360
                height: col.height + 32
                radius: GTheme.nd ? 0 : 40
                color: GTheme.s1
                border { width: 1; color: GTheme.s2 }
                W.NdBox { visible: GTheme.nd; anchors.fill: parent; pal: GTheme.nb; arm: 18 }

                Column {
                    id: col
                    x: 16
                    y: 16
                    width: parent.width - 32
                    spacing: 16
                    Item {
                        width: parent.width
                        height: 184
                        layer.enabled: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: thumbMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                        Rectangle { anchors.fill: parent; color: GTheme.s2 }
                        Image {
                            anchors.fill: parent
                            source: root.shot ? "file://" + root.shot : ""
                            sourceSize: Qt.size(328, 184)
                            fillMode: Image.PreserveAspectCrop
                            cache: false // после правки тот же путь — перечитать
                        }
                    }
                    Item {
                        width: parent.width
                        height: cdims.height
                        Num { id: cdims; x: 8; text: root.shotDims; font.pixelSize: 30 }
                        Lb { anchors { right: parent.right; rightMargin: 8; bottom: parent.bottom } text: root.shotWhat; px: 11 }
                    }
                    Lb { x: 8; text: "copied · click to edit"; px: 10; color: GTheme.mute }
                }
                Rectangle { id: thumbMask; width: 328; height: 184; radius: GTheme.nd ? 0 : 24; visible: false; layer.enabled: true }

                TapHandler { onTapped: { fx.stop(); fired.visible = false; editor.open(root.shot, root.scr); } }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }

        // вспышка гаснет за 0.9 с, карточка доезжает справа, висит пару секунд и уходит тем же путём
        SequentialAnimation {
            id: fx
            PropertyAction { target: fired; property: "visible"; value: true }
            ParallelAnimation {
                NumberAnimation { target: flash; property: "opacity"; from: 1; to: 0; duration: 900; easing.type: Easing.OutQuad }
                NumberAnimation { target: card; property: "t"; from: 0; to: 1; duration: GTheme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: GTheme.glide }
            }
            PauseAnimation { duration: 2200 }
            NumberAnimation { target: card; property: "t"; to: 0; duration: GTheme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: GTheme.glide }
            PropertyAction { target: fired; property: "visible"; value: false }
        }
    }

    // пунктир: ряд или столбец точек шагом 8 — линия толщиной 8 даёт ровно один ряд
    component Dots: Image {
        fillMode: Image.Tile
        horizontalAlignment: Image.AlignLeft
        verticalAlignment: Image.AlignTop
        Rectangle { visible: GTheme.nd; x: parent.width > parent.height ? 0 : 4; y: parent.width > parent.height ? 4 : 0; width: parent.width > parent.height ? parent.width : 1; height: parent.width > parent.height ? 1 : parent.height; color: GTheme.fg; opacity: 0.6 }
        source: GTheme.nd ? "" : "data:image/svg+xml," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"><circle cx="4" cy="4" r="1.2" fill="#${GTheme.hexOf(GTheme.fg)}"/></svg>`)
    }
}
