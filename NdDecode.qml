import QtQuick

// Строка, которая «расшифровывается»: новая надпись проступает слева направо, впереди бегут случайные знаки.
// say — что написать; ms — за сколько; again() — проиграть ещё раз.
NdT {
  id: d
  property string say: ""
  property int ms: 420
  property int wait: 0
  property int step: 0
  readonly property int steps: Math.max(1, Math.round(ms / 35))
  readonly property string noise: "#/<>+=*%[]{}01:."
  onSayChanged: again()
  Component.onCompleted: again()
  function again() { step = -Math.round(wait / 35); if (visible || opacity === 0) run.restart(); else step = steps }
  Timer { id: run; interval: 35; repeat: true; onTriggered: { d.step++; if (d.step >= d.steps) stop() } }
  text: {
    if (step >= steps) return say
    if (step <= 0) return ""
    var n = Math.floor(say.length * step / steps), out = say.slice(0, n)
    for (var i = n; i < Math.min(say.length, n + 4); i++) out += say[i] === " " ? " " : noise[Math.floor(Math.random() * noise.length)]
    return out
  }
}
