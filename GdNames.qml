import QtQuick
import Quickshell
import Quickshell.Io

// Имена столов Guardian: заданное вручную (обзор, F → ~/.config/omarchy/guardian-names.json: {"2": "Код"}), иначе — чем занят
// стол: Сеть, Код, Терминал…; пустой — Орбита. Одинаковый файл в kamradsmeshnyavy.{bar/modules, widgets}.
QtObject {
  id: names
  required property var pal
  property var own: ({})
  property FileView file: FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/guardian-names.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { try { names.own = JSON.parse(text()) || {} } catch (e) { names.own = {} } }
  }
  function rename(id, text) {
    var o = Object.assign({}, own), t = String(text).trim().slice(0, 18)
    if (t === "") delete o[id]; else o[id] = t
    own = o
    file.setText(JSON.stringify(o, null, 2) + "\n")
  }

  readonly property var terminals: ["kitty", "ghostty", "alacritty", "foot", "wezterm"]
  readonly property var kinds: [
    [/firefox|helium|chrom|zen|brave|vivaldi|qutebrowser|librewolf/, "Web", "Сеть"], [/^code|codium|zed|jetbrains|idea|pycharm|webstorm|neovide|cursor/, "Code", "Код"],
    [/telegram|discord|vesktop|signal|slack|element|whatsapp|teams/, "Chat", "Чат"], [/thunderbird|geary|mail/, "Mail", "Почта"],
    [/spotify|feishin|music|tidal|amberol/, "Music", "Музыка"], [/nautilus|thunar|dolphin|nemo|pcmanfm/, "Files", "Файлы"],
    [/mpv|vlc|celluloid|obs/, "Video", "Видео"], [/imv|loupe|gimp|inkscape|krita|figma/, "Images", "Графика"], [/obsidian|logseq|notion/, "Notes", "Заметки"],
    [/steam|lutris|heroic|gamescope|^game/, "Games", "Игры"], [/libreoffice|zathura|evince|papers|okular/, "Documents", "Документы"]]
  function appClass(t) { return String((t && t.wayland && t.wayland.appId) || (t && t.lastIpcObject && t.lastIpcObject.class) || "") }
  function brief(cls) {
    var p = cls.toLowerCase().split(".").filter(x => x !== "desktop")   // org.telegram.desktop → telegram
    return String(p.pop() || "").replace(/-(browser|desktop|bin|stable)$/, "")
  }
  // чем занято окно
  function doing(t) {
    if (!t) return pal.tr("Orbit", "Орбита")
    var app = brief(appClass(t))
    if (terminals.indexOf(app) !== -1) {
      // в терминале — программа из его заголовка («nvim main.py»)
      return /^(n?vim|hx|helix|lazygit)(\s|$)/.test(String(t.title || "")) ? pal.tr("Code", "Код")
        : /^(yazi|lf|ranger)(\s|$|:)/i.test(String(t.title || "")) ? pal.tr("Files", "Файлы") : pal.tr("Terminal", "Терминал")
    }
    var hit = kinds.find(k => k[0].test(app))
    return hit ? pal.tr(hit[1], hit[2]) : app === "" ? "?" : app.length > 12 ? app.slice(0, 11) + "…" : app
  }
  // значок GdIcon по занятию — когда у программы нет своего
  function glyph(t) {
    return ({ "Сеть": "wifi", "Код": "gear", "Чат": "msg", "Почта": "mail", "Музыка": "music", "Файлы": "folder", "Видео": "play", "Графика": "copies", "Заметки": "check", "Игры": "flag", "Документы": "copies" })[
      (kinds.find(k => k[1] === doing(t) || k[2] === doing(t)) || [])[2]] || "apps"
  }
  function of(id, t) { return own[id] || doing(t) }
}
