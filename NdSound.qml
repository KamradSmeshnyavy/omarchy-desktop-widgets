import QtQuick
import Quickshell.Io

// Спектр для музыкальных частей Nodes (режим узлов, Spotify Story): своя cava на вывод звука, работает, пока wanted.
//   levels — bars уровней 0…1; beat — вспышка в такт, 1 в миг удара и быстро гаснет; hits — сколько ударов было;
//   peaks (если caps) — пики: взлетают вместе со столбцом, чуть висят и падают.
Item {
  id: root
  property bool wanted: false
  property int bars: 36
  property var levels: []
  property real beat: 0
  property int hits: 0
  property bool caps: false
  property var peaks: []
  property var hang: []
  property real slow: 0        // привычный прирост низов за кадр: удар — скачок заметно больше него
  property real last: 0
  visible: false
  Process {
    running: root.wanted
    command: ["bash", "-c", "exec cava -p <(printf '%s' \"$1\")", "omarchy-nodes-cava",
      ["[general]", "bars = " + root.bars, "framerate = 30", "sleep_timer = 2", "[input]", "method = pipewire", "source = auto",
       "[output]", "method = raw", "raw_target = /dev/stdout", "data_format = ascii", "ascii_max_range = 100", "bar_delimiter = 59", "frame_delimiter = 10",
       "channels = mono", "[smoothing]", "noise_reduction = 30", ""].join("\n")]
    onRunningChanged: if (!running) { root.levels = []; root.peaks = []; root.hang = []; root.beat = 0; root.slow = 0 }
    stdout: SplitParser {
      property string was: ""
      onRead: data => {
        if (data === was && root.beat < 0.02 && !root.peaks.some(p => p > 0)) return     // тишина: одинаковые кадры ничего не перерисовывают
        was = data
        var out = data.split(";").filter(x => x !== "").map(x => Number(x) / 100), n = Math.max(2, Math.round(out.length / 5)), rise = 0
        for (var i = 0; i < n; i++) rise += Math.max(0, (out[i] || 0) - (root.levels[i] || 0))
        rise /= n
        var now = Date.now(), hit = rise > 0.05 && rise > root.slow * 1.5 + 0.02 && now - root.last > 220
        root.slow += (rise - root.slow) * 0.08
        if (hit) { root.last = now; root.hits++; root.beat = 1 } else root.beat = root.beat < 0.03 ? 0 : root.beat * 0.8
        root.levels = out
        if (!root.caps) return
        var hang = [], peaks = out.map((v, j) => {
          var p = root.peaks[j] || 0, w = root.hang[j] || 0
          if (v >= p) { hang.push(6); return v }
          hang.push(w - 1)
          return w > 0 ? p : Math.max(v, p - 0.012 * Math.min(4, 1 - w * 0.4), 0)
        })
        root.hang = hang; root.peaks = peaks
      }
    }
  }
}
