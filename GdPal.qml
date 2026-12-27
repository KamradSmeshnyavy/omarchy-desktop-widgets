import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

// Палитра райса Guardian (omarchy-rices/guardian): роли стихии, цвета редкости и эмблема из guardian.json текущей темы.
// Без него (тема другого райса) — то же из цветов темы, чтобы модули не ломались.
// Одинаковый файл в kamradsmeshnyavy.{bar/modules, …} — правку переносить во все.
QtObject {
  id: pal
  property var t: ({})
  property FileView file: FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/guardian.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { pal.tries = 0; try { pal.t = JSON.parse(text()) || {} } catch (e) { pal.t = {} } }
    onLoadFailed: { pal.t = ({}); if (pal.tries < 6) { pal.tries++; pal.again.restart() } }
  }
  // Смена темы подменяет её каталог целиком: файла миг нет, и слежение за ним теряется — несколько повторов и
  // перечитывание, когда сменились цвета темы.
  property int tries: 0
  property Timer again: Timer { interval: 400; onTriggered: pal.file.reload() }
  property Connections themed: Connections {
    target: Commons.Color
    function onBackgroundChanged() { pal.tries = 0; pal.again.restart() }
    function onAccentChanged() { pal.tries = 0; pal.again.restart() }
  }
  readonly property bool ok: !!t.roles
  readonly property string emblem: String(t.emblem || "neutral")
  readonly property string title: String(t.title || "Guardian")
  function c(key, fallback) { return ok && t.roles[key] ? t.roles[key] : fallback }
  function mix(a, b, k) { return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1) }
  function alpha(col, a) { return Qt.rgba(col.r, col.g, col.b, a) }
  function lum(c) { function f(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) } return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b) }

  readonly property color bg: c("bg", Commons.Color.background)
  readonly property color panel: c("panel", mix(Commons.Color.background, Commons.Color.foreground, 0.06))
  readonly property color line: c("line", mix(Commons.Color.background, Commons.Color.foreground, 0.2))
  readonly property color dim: c("dim", mix(Commons.Color.background, Commons.Color.foreground, 0.55))
  readonly property color fg: c("fg", Commons.Color.foreground)
  readonly property color bright: c("bright", Commons.Color.foreground)
  readonly property color accent: c("accent", Commons.Color.accent)
  readonly property color accent2: c("accent2", Commons.Color.accent)
  readonly property color alert: c("alert", Commons.Color.urgent)
  readonly property color gold: c("warn", Commons.Color.urgent)
  readonly property color okay: c("ok", Commons.Color.accent)
  readonly property color night: "#101216"   // во что уходит цвет шапок
  readonly property bool light: lum(bg) > 0.4
  // знак и надписи поверх цвета стихии
  readonly property color onAccent: lum(accent) > 0.22 ? (light ? "#0d1013" : bg) : "#ffffff"

  // Редкость = важность: common, uncommon, rare, legendary, exotic. top / bottom — заливка, border — кант плитки.
  readonly property var rarities: ({ common: ["#b9b6af", "#5b5e60", "#3a3d40"], uncommon: ["#8fae95", "#3f7d4e", "#234a2d"], rare: ["#9db4cf", "#5e86b6", "#34547c"],
    legendary: ["#b7a3c4", "#6a4183", "#3b214b"], exotic: ["#e6cf6a", "#cfae35", "#7c6312"] })
  function rarity(name) {
    var r = t.rarity && t.rarity[name], d = rarities[name] || rarities.common
    return { border: r ? r.border : d[0], top: r ? r.top : d[1], bottom: r ? r.bottom : d[2] }
  }

  // Язык подписей — как в Customizer ("lang" в customizer.json), иначе локаль системы
  property string lang: ""
  property FileView langFile: FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/customizer.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { try { pal.lang = String(JSON.parse(text()).lang || "") } catch (e) { pal.lang = "" } }
  }
  readonly property var locale: lang === "" ? Qt.locale() : Qt.locale(lang === "ru" ? "ru_RU" : lang)
  readonly property bool ru: locale.name.indexOf("ru") === 0
  function tr(en, rus) { return ru ? rus : en }

  readonly property var families: Qt.fontFamilies()
  function pick(list) { return list.find(f => families.indexOf(f) !== -1) || "sans-serif" }
  readonly property string font: pick(["Inter", "Inter Variable", "Geist", "Noto Sans"])
  readonly property string display: pick(["Forum", "Noto Serif"])
  readonly property string icons: pick(["JetBrainsMono Nerd Font", "Symbols Nerd Font", "Maple Mono NF CN"])
}
