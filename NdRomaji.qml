import QtQuick
import Quickshell.Io

// Ромадзи к строкам текста песни (nodes/romaji.py): lines — как в Lyrics, out — чтения по номеру строки или пусто.
Item {
  id: root
  property bool wanted: true
  property var lines: []
  property var out: []
  visible: false
  onLinesChanged: ask()
  onWantedChanged: ask()
  readonly property bool some: out.length > 0
  function at(i) { return out.length > i && i >= 0 ? out[i] : "" }
  function ask() {
    out = []; proc.running = false
    if (wanted && lines.some(l => /[\u3040-\u30ff]/.test(l.text))) Qt.callLater(() => { proc.running = true })
  }
  Process {
    id: proc
    command: [String(Qt.resolvedUrl("nodes/romaji.py")).replace("file://", "")]
    stdinEnabled: true
    onStarted: { write(JSON.stringify(root.lines.map(l => l.text)) + "\n"); stdinEnabled = false }
    onRunningChanged: if (!running) stdinEnabled = true
    stdout: StdioCollector { onStreamFinished: { try { var o = JSON.parse(text); if (o.length === root.lines.length) root.out = o } catch (e) {} } }
  }
}
