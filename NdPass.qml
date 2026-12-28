import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Окно пароля sudo райса Nodes (по видео u/Sturdy_Individual, код свой). Его просит scripts/bin/omarchy-askpass, когда sudo
// запущен через omarchy-sudo: IPC `widgets sudo <json>` → { sock, prompt, title, pid }. Пароль уходит только в сокет, который
// askpass создал в своём каталоге (0700), и нигде не хранится; проверяет его сам sudo через PAM. Askpass умер (Ctrl+C в
// терминале) — сокет закрылся, и окно тоже; не ответили мы — askpass спросит в терминале.
// Начали заново для того же sudo — значит, прошлый пароль не подошёл.
// Датчик отпечатка sudo спрашивает раньше пароля: пока он ждёт палец, окно просит omarchy-askpass --watch —
// { sock, finger: true, title, pid, tries, wait } — и шлёт в сокет need | on | off | miss | again | ok | pass | bye. Пароль
// в это время можно набрать заранее: он подождёт здесь, пока sudo о нём не спросит (раньше PAM его не примет).
Scope {
  id: root
  required property var host
  readonly property bool on: host.rice === "nodes" && host.flag("ndSudo")
  property var job: null           // { sock, prompt, title, pid }
  property var eye: null           // датчик: { sock, title, pid, tries, wait }
  readonly property var what: job || eye
  readonly property bool sensing: eye !== null && job === null
  property string phase: ""        // need — ждёт палец, on — палец на датчике, ok — принят, pass — датчик закончил, sudo берётся за пароль
  property string note: ""         // miss — не узнан, again — приложить ещё раз
  property int misses: 0
  property int left: 0             // секунд до конца попытки
  property var held: null          // пароль, набранный раньше, чем о нём спросили
  property int quitPid: 0          // окно закрыли при датчике: и пароль для этого sudo не спрашиваем
  property bool open: false
  property bool sent: false
  property bool wrong: false
  property int lastPid: 0
  property real lastAt: 0
  onOnChanged: if (!on && open) cancel()

  function ask(raw) {
    if (!on) return "off"
    var j
    try { j = JSON.parse(raw) } catch (e) { return "bad" }
    if (!j || !j.sock) return "bad"
    var again = Number(j.pid) > 0 && Number(j.pid) === lastPid && Date.now() - lastAt < 60000
    if (j.finger) {
      if (what) return "busy"
      wrong = again; sent = false; held = null; misses = 0; note = ""; quitPid = 0
      eye = j; need(); open = true
      return "ok"
    }
    if (quitPid > 0 && quitPid === Number(j.pid)) { quitPid = 0; return "no" }
    if (open && sensing && Number(eye.pid) === Number(j.pid)) { phase = "pass"; job = j; return "ok" }
    if (open || what) return "busy"
    held = null; phase = ""; note = ""
    wrong = again
    sent = false
    job = j
    open = true
    return "ok"
  }
  function reply(text) {
    if (link.item) { link.item.write(text + "\n"); link.item.flush() }
  }
  function need() { phase = "need"; left = Math.max(0, Number(eye.wait) || 0) }
  function heard(word) {
    if (!sensing) return
    if (word === "need") need()
    else if (word === "on") { phase = "on"; note = "" }
    else if (word === "off") { if (phase === "on") phase = "need" }
    else if (word === "miss" || word === "again") { note = ""; note = word; if (word === "miss") misses++; phase = "need" }
    else if (word === "ok") { phase = "ok"; note = ""; held = null; closing.restart() }
    else if (word === "pass") { phase = "pass"; late.restart() }
    else if (word === "bye") open = false
  }
  Timer { interval: 1000; repeat: true; running: root.sensing && root.left > 0 && (root.phase === "need" || root.phase === "on"); onTriggered: root.left-- }
  Timer { id: late; interval: 2500; onTriggered: if (root.sensing) root.open = false }   // sudo так и не спросил пароль
  function deliver() { if (job && held !== null) submit(held) }   // после connected: в самом обработчике link.item ещё пуст
  function submit(password) {
    if (sent || !open || phase === "ok") return
    if (!job || !link.item || !link.item.connected) { held = password; return }
    held = null
    sent = true
    lastPid = Number(job.pid) || 0; lastAt = Date.now()
    reply("P" + password)
    closing.restart()
  }
  function cancel() {
    if (!open) return
    if (!sent && job) { reply("C"); lastPid = 0 }
    else if (sensing && phase !== "ok") quitPid = Number(eye.pid) || 0
    held = null
    open = false
  }
  Timer { id: closing; interval: 620; onTriggered: root.open = false }

  LazyLoader {
    id: link
    active: root.job !== null
    Socket {
      path: root.job ? root.job.sock : ""
      connected: true
      property bool met: false
      onConnectedChanged: { if (connected) { met = true; Qt.callLater(root.deliver) } else if (met && !root.sent) root.open = false }
      onError: if (!root.sent) root.open = false
    }
  }

  LazyLoader {
    active: root.eye !== null
    Socket {
      path: root.eye ? root.eye.sock : ""
      connected: root.eye !== null && root.open
      parser: SplitParser { onRead: line => root.heard(line.trim()) }
      property bool met: false
      onConnectedChanged: { if (connected) met = true; else if (met && root.sensing && root.phase !== "ok") late.restart() }
      onError: if (root.sensing && root.phase !== "ok") late.restart()
    }
  }

  readonly property string veilCall: "if NodesBridge then NodesBridge.veil(" + open + ", 'pass') end"
  onOpenChanged: Quickshell.execDetached(["hyprctl", "eval", veilCall])

  LazyLoader {
    active: root.what !== null
    PanelWindow {
      id: win
      screen: root.host.focusedScreen || Quickshell.screens[0]
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "omarchy-nodes-pass"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

      NdPal { id: pl }
      readonly property var pal: pl
      readonly property real k: pl.scale(width || 1440, height || 900)
      function u(v) { return v * k }
      function fs(v) { return Math.max(11, v * k) }

      property real t: 0                 // окно целиком
      property real eye: root.sensing ? 1 : 0   // строка датчика: уходит, когда sudo берётся за пароль
      Behavior on eye { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
      readonly property real low: 74 * eye      // насколько она сдвигает всё ниже себя
      property real line: 0              // рамка дорисовывается от уголков, поле темнеет, полоса пустеет
      Component.onCompleted: { t = 1; line = 1; input.forceActiveFocus() }
      Connections { target: root; function onOpenChanged() { if (!root.open) win.t = 0 } }
      Behavior on t { NumberAnimation { duration: root.open ? 150 : 180; easing.type: Easing.OutCubic; onRunningChanged: if (!running && !root.open) { root.job = null; root.eye = null } } }
      Behavior on line { NumberAnimation { duration: 620; easing.type: Easing.OutCubic } }

      Rectangle {
        anchors.fill: parent
        readonly property real a: Math.max(0.05, Math.min(1, Number(root.host.value("ndDim")) / 100))
        color: pl.alpha(pl.dim, Math.max(a, 0.7)); opacity: win.t
      }
      Canvas {
        anchors.fill: parent
        opacity: win.t
        readonly property real step: Math.round(96 * win.k)
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
          var g = getContext("2d"); g.reset(); g.fillStyle = pl.alpha(pl.faint, 0.55)
          for (var x = Math.round(width / 2) % step; x < width; x += step) for (var y = 0; y < height; y += step) { g.fillRect(x - 3, y, 7, 1); g.fillRect(x, y - 3, 1, 7) }
        }
      }
      MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onPressed: input.forceActiveFocus() }

      Item {
        id: card
        readonly property bool live: area.containsMouse
        readonly property real nx: live ? area.mouseX / win.width * 2 - 1 : 0
        readonly property real ny: live ? area.mouseY / win.height * 2 - 1 : 0
        readonly property real tilt: Number(root.host.value("ndTilt")) || 0
        readonly property real drift: (Number(root.host.value("ndDrift")) || 0) * win.k * 0.4
        property real rx: ny * tilt
        property real ry: -nx * tilt
        property real sx: pl.snap(-nx * drift)
        property real sy: pl.snap(-ny * drift)
        property real push: 0
        Behavior on rx { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on ry { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on sx { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on sy { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        width: Math.round(win.u(520)); height: Math.round(win.u(270 + win.low))
        x: Math.round((win.width - width) / 2) + sx + push; y: Math.round((win.height - height) / 2) + sy + win.u(14) * (1 - win.t)
        opacity: win.t
        scale: 0.955 + 0.045 * win.t
        transform: [
          Rotation { origin.x: card.width / 2; origin.y: card.height / 2; axis { x: 1; y: 0; z: 0 } angle: card.rx },
          Rotation { origin.x: card.width / 2; origin.y: card.height / 2; axis { x: 0; y: 1; z: 0 } angle: card.ry }
        ]
        SequentialAnimation {
          id: shake
          running: root.wrong
          PauseAnimation { duration: 90 }
          NumberAnimation { target: card; property: "push"; to: -9; duration: 45 }
          NumberAnimation { target: card; property: "push"; to: 8; duration: 65 }
          NumberAnimation { target: card; property: "push"; to: -4; duration: 60 }
          NumberAnimation { target: card; property: "push"; to: 0; duration: 55 }
        }

        Connections { target: root; function onMissesChanged() { if (root.misses > 0) shake.restart() } }

        Rectangle { anchors.fill: parent; color: pl.box }
        // косые полосы сверху
        Canvas {
          width: parent.width; height: Math.round(win.u(12))
          readonly property color ink: root.wrong ? pl.alert : pl.mix(pl.box, pl.ink, 0.22)
          onInkChanged: requestPaint()
          onWidthChanged: requestPaint()
          onPaint: {
            var g = getContext("2d"), p = win.u(36), b = win.u(14); g.reset(); g.fillStyle = ink
            for (var x = -p * 0.6; x < width + p; x += p) { g.beginPath(); g.moveTo(x + height, 0); g.lineTo(x + height + b, 0); g.lineTo(x + b, height); g.lineTo(x, height); g.closePath(); g.fill() }
          }
        }
        // рамка: от уголков к серединам сторон
        Repeater {
          model: 4
          Item {
            required property int index
            readonly property bool far: index % 2 === 1
            readonly property bool low: index > 1
            readonly property real lx: Math.ceil(card.width / 2 * win.line)
            readonly property real ly: Math.ceil(card.height / 2 * win.line)
            readonly property real arm: Math.round(win.u(16))
            anchors.fill: parent
            Rectangle { width: lx; height: 1; x: far ? card.width - width : 0; y: low ? card.height - 1 : 0; color: pl.sub }
            Rectangle { height: ly; width: 1; y: low ? card.height - height : 0; x: far ? card.width - 1 : 0; color: pl.sub }
            Rectangle { width: arm; height: 1.5; x: far ? card.width - width : 0; y: low ? card.height - height : 0; color: pl.ink }
            Rectangle { height: arm; width: 1.5; y: low ? card.height - height : 0; x: far ? card.width - width : 0; color: pl.ink }
          }
        }

        NdT { cross: win; px: 28; cy: 37; size: 11.5; gap: 1.4; color: root.wrong ? pl.alert : pl.sub
              text: root.wrong ? pl.tr("WRONG PASSWORD, TRY AGAIN", "НЕВЕРНЫЙ ПАРОЛЬ, ЕЩЁ РАЗ") : pl.tr("AUTHORIZATION REQUIRED", "НУЖНО ПОДТВЕРЖДЕНИЕ") }
        NdT { cross: win; px: 28; cy: 61; size: 18; w: 464; text: root.what ? String(root.what.title || "sudo") : "" }
        Rectangle { x: win.u(28); y: Math.round(win.u(90)); width: win.u(464); height: 1; color: pl.line }

        // ── датчик ──
        Item {
          id: eyeRow
          y: win.u(90); width: parent.width; height: win.u(74); visible: win.eye > 0.01; opacity: win.eye
          NdPrint { x: Math.round(win.u(28)); y: Math.round(win.u(12)); pal: pl; step: pl.snap(win.u(4.6)); mode: root.phase === "ok" ? "ok" : root.note !== "" ? "miss" : root.phase; live: root.open && root.sensing }
          NdT { cross: win; px: 100; cy: 30; size: 16; w: 392; color: root.note !== "" && root.phase !== "ok" ? pl.alert : pl.ink
                text: root.phase === "ok" ? pl.tr("Fingerprint accepted", "Отпечаток принят") : root.phase === "pass" ? pl.tr("The sensor is done", "Датчик закончил")
                  : root.note === "miss" ? pl.tr("Not recognised, touch again", "Не узнан, приложите ещё раз") : root.note === "again" ? pl.tr("Lift the finger and touch again", "Уберите палец и приложите снова")
                  : root.phase === "on" ? pl.tr("Reading", "Читаю") : pl.tr("Touch the fingerprint sensor", "Приложите палец к датчику") }
          NdT { cross: win; px: 100; cy: 53; size: 12.5; w: 392; color: pl.sub; visible: root.phase === "need" || root.phase === "on"
                readonly property int all: root.eye ? Number(root.eye.tries) || 0 : 0
                text: [all > 0 ? pl.tr("attempt ", "попытка ") + Math.min(all, root.misses + 1) + pl.tr(" of ", " из ") + all : "", root.left > 0 ? root.left + pl.tr(" s", " с") : ""].filter(x => x).join("  ·  ") }
        }
        NdT { cross: win; px: 28; cy: 110 + win.low; size: 12.5; w: 464; color: pl.sub
              text: root.job ? String(root.job.prompt || "") : root.held !== null ? pl.tr("The password goes in once the sensor is done", "Пароль уйдёт, как только закончит датчик") : pl.tr("or the password, sudo takes it after the sensor", "или пароль: sudo возьмёт его после датчика") }

        Rectangle {
          id: field
          x: Math.round(win.u(28)); y: Math.round(win.u(128 + win.low)); width: Math.round(win.u(464)); height: Math.round(win.u(54))
          readonly property bool done: root.sent || root.phase === "ok"
          property real fill: done ? 1 : 0
          Behavior on fill { NumberAnimation { duration: 90 } }
          color: pl.mix(pl.mix(pl.mix(pl.box, pl.ink, 0.055), pl.ink, 0.3 * (1 - win.line)), pl.ink, fill)
          border { width: 1; color: root.wrong && !root.sent ? pl.alert : pl.sub }
          TextInput {
            id: input
            anchors.fill: parent
            opacity: 0
            echoMode: TextInput.Password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            readOnly: field.done || !root.open || root.held !== null
            onAccepted: { var p = text; dots = Math.min(p.length, 24); root.submit(p); text = "" }
            property int dots: 0
            Keys.onPressed: e => {
              if (e.key === Qt.Key_Escape) { if (root.held !== null && !root.sent) root.held = null; else root.cancel(); e.accepted = true }
              else if ((e.modifiers & Qt.ControlModifier) && (e.key === Qt.Key_U || e.key === Qt.Key_Backspace)) { text = ""; e.accepted = true }
            }
          }
          readonly property int count: root.sent || root.held !== null ? input.dots : input.text.length
          readonly property real pitch: Math.min(19, 420 / Math.max(1, count))
          Repeater {
            model: field.count
            Rectangle {
              required property int index
              readonly property real s: Math.max(2, win.u(Math.min(10, field.pitch * 0.6)))
              x: win.u(18 + index * field.pitch); y: Math.round(field.height / 2 - s / 2); width: s; height: s
              color: pl.mix(pl.ink, pl.box, field.fill)
            }
          }
          NdT { cross: win; px: 25; cy: 27; size: 14; color: pl.faint; visible: field.count === 0 && !field.done; text: pl.tr("password", "пароль") }
          Rectangle {
            x: win.u(18 + field.count * field.pitch); anchors.verticalCenter: parent.verticalCenter; width: 2; height: win.u(22); color: pl.ink
            visible: !field.done && root.held === null && beat.on
            Timer { id: beat; property bool on: true; interval: 530; repeat: true; running: root.open && !field.done; onTriggered: on = !on }
          }
        }

        NdT { cross: win; px: 28; cy: 206 + win.low; size: 12.5; color: field.done ? pl.ink : pl.sub; gap: field.done ? 1.4 : 0
              text: root.phase === "ok" ? pl.tr("ACCEPTED", "ПРИНЯТО") : root.sent ? pl.tr("AUTHORIZING", "ПРОВЕРЯЮ") : root.held !== null ? pl.tr("Esc change the password", "Esc — изменить пароль")
                : pl.tr("Enter confirm    Esc cancel", "Enter — подтвердить    Esc — отмена") }
        Rectangle {
          x: field.x; y: Math.round(win.u(231 + win.low)); width: field.width; height: Math.round(win.u(3)); color: pl.line
          Rectangle {
            height: parent.height; color: pl.ink
            property real go: 0
            NumberAnimation on go { running: field.done; from: 0; to: 1; duration: 560; easing.type: Easing.InOutQuad }
            width: parent.width * (field.done ? go : 1 - win.line)
          }
        }
      }
    }
  }
}
