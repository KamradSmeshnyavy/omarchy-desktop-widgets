.pragma library
// Собрано sheet/rice-schema.py из settings.json Customizer — руками не править.
var SECTIONS = [
    { label: "Frame and bar", controls: [
        {"type": "choice", "key": "cz.bar.position", "label": "Bar edge", "cap": "rice:caelestia", "options": [{"v": "left", "l": "Left", "dflt": true}, {"v": "top", "l": "Top"}, {"v": "right", "l": "Right"}, {"v": "bottom", "l": "Bottom"}]},
        {"type": "toggle", "key": "cz.bar.persistent", "label": "Bar always visible", "cap": "rice:caelestia", "hint": "bar always visible (off — slides out on hover)", "dflt": true},
        {"type": "slider", "key": "cz.appearance.scale.ui", "label": "Size", "cap": "rice:caelestia", "hint": "size of the bar and panels", "min": 0.6, "max": 1.4, "step": 0.05, "unit": "×", "dflt": 0.85},
        {"type": "slider", "key": "cz.border.thickness", "label": "Frame thickness", "cap": "rice:caelestia", "min": 0, "max": 40, "step": 1, "unit": " px", "dflt": 10},
        {"type": "slider", "key": "cz.border.rounding", "label": "Frame rounding", "cap": "rice:caelestia", "min": 0, "max": 60, "step": 1, "unit": " px", "dflt": 25},
        {"type": "slider", "key": "cz.border.smoothing", "label": "Melting into the frame", "cap": "rice:caelestia", "hint": "how far drawers melt into the frame", "min": 0, "max": 60, "step": 2, "unit": " px", "dflt": 20},
        {"type": "toggle", "key": "cz.appearance.transparency.enabled", "label": "Translucent panels", "cap": "rice:caelestia", "dflt": false},
        {"type": "toggle", "key": "cz.glass.enabled", "label": "Glass", "cap": "rice:caelestia", "hint": "glass frame and panels", "dflt": false},
        {"type": "toggle", "key": "cz.liquid.enabled", "label": "Liquid motion", "cap": "rice:caelestia", "hint": "liquid motion (springs and drops)", "dflt": false},
        {"type": "slider", "key": "cz.appearance.animScale", "label": "Animation length", "cap": "rice:caelestia", "min": 0.2, "max": 3, "step": 0.1, "unit": "×", "dflt": 1}
    ] },
    { label: "Bar modules", controls: [
        {"type": "choice", "key": "cz.bar.workspaces.display", "label": "Workspaces", "cap": "rice:caelestia", "options": [{"v": "shapes", "l": "Shapes", "dflt": true}, {"v": "numbers", "l": "Numbers"}]},
        {"type": "slider", "key": "cz.bar.workspaces.shown", "label": "Workspaces shown", "cap": "rice:caelestia", "hint": "number of workspaces shown", "min": 1, "max": 10, "step": 1, "unit": "", "dflt": 5},
        {"type": "toggle", "key": "cz.bar.workspaces.showWindows", "label": "Window icons", "cap": "rice:caelestia", "hint": "window icons on workspaces", "dflt": true},
        {"type": "toggle", "key": "cz.bar.activeWindow.enabled", "label": "Active window title", "cap": "rice:caelestia", "dflt": true},
        {"type": "toggle", "key": "cz.bar.apps.enabled", "label": "Running apps", "cap": "rice:caelestia", "hint": "running apps (taskbar)", "dflt": false},
        {"type": "toggle", "key": "cz.bar.tray.enabled", "label": "Tray", "cap": "rice:caelestia", "dflt": true},
        {"type": "toggle", "key": "cz.bar.clock.enabled", "label": "Clock", "cap": "rice:caelestia", "dflt": true},
        {"type": "toggle", "key": "cz.bar.clock.showDate", "label": "Date under the clock", "cap": "rice:caelestia", "dflt": false},
        {"type": "toggle", "key": "cz.bar.status.audio", "label": "Volume icon", "cap": "rice:caelestia", "dflt": false},
        {"type": "toggle", "key": "cz.bar.status.battery", "label": "Battery icon", "cap": "rice:caelestia", "dflt": true},
        {"type": "toggle", "key": "cz.bar.logo", "label": "Logo button", "cap": "rice:caelestia", "dflt": true},
        {"type": "toggle", "key": "cz.bar.power", "label": "Power button", "cap": "rice:caelestia", "dflt": true}
    ] },
    { label: "Desktop", controls: [
        {"type": "toggle", "key": "cz.background.desktopClock.enabled", "label": "Desktop clock", "cap": "rice:caelestia", "hint": "clock on the desktop", "dflt": false},
        {"type": "toggle", "key": "cz.background.visualiser.enabled", "label": "Music visualiser", "cap": "rice:caelestia", "hint": "music visualiser on the desktop", "dflt": false}
    ] },
    { label: "Star map", controls: [
        {"type": "choice", "key": "w.starmapNav", "label": "Controls", "cap": "rice:space", "hint": "controls it opens with — route (h/l along the workspace route, k/j to the uncharted belt, arrows show where a key leads) · free (WASD flight like the original); F switches", "options": [{"v": "route", "l": "Route", "dflt": true}, {"v": "free", "l": "Free"}]},
        {"type": "toggle", "key": "w.starmapSpin", "label": "Spinning planets", "cap": "rice:space", "hint": "planets spin inside a system (30 steps a second; costs GPU while you look)", "dflt": false}
    ] },
    { label: "Niri mode", controls: [
        {"type": "slider", "key": "w.niriZoom", "label": "Overview scale", "cap": "rice:nodes", "hint": "how small a workspace gets", "min": 0.25, "max": 0.75, "step": 0.05, "unit": "×", "dflt": 0.5},
        {"type": "slider", "key": "cz.windowNiriWidth", "label": "Column width", "cap": "rice:nodes", "hint": "Niri mode (Super+Ctrl+Alt+P): width of a new column", "min": 0.3, "max": 1, "step": 0.05, "unit": "×", "dflt": 0.5},
        {"type": "toggle", "key": "cz.windowNiriFill", "label": "Lone column fills", "cap": "rice:nodes", "hint": "a lone column fills the screen", "dflt": true},
        {"type": "toggle", "key": "cz.windowNiriCenter", "label": "Focus in the middle", "cap": "rice:nodes", "hint": "the focused column always stays in the middle", "dflt": false}
    ] },
    { label: "Guardian", controls: [
        {"type": "choice", "key": "w.gdFigure", "label": "Super+M figure", "cap": "rice:guardian", "hint": "figure in the middle of Super+M — core (faceted core) · emblem (sign of the element) · laptop; the S key there switches it too", "options": [{"v": "core", "l": "Core", "dflt": true}, {"v": "emblem", "l": "Emblem"}, {"v": "laptop", "l": "Laptop"}]},
        {"type": "choice", "key": "w.gdHud", "label": "HUD on the desktop", "cap": "rice:guardian", "hint": "HUD on the desktop — empty (only on an empty workspace) · always (under the windows too) · off. While it is on, the corner widgets are hidden", "options": [{"v": "empty", "l": "Empty", "dflt": true}, {"v": "always", "l": "Always"}, {"v": "off", "l": "Off"}]}
    ] },
    { label: "Desktop and corners", controls: [
        {"type": "toggle", "key": "w.ndClock", "label": "Number and clock", "cap": "rice:nodes", "hint": "big workspace number with the clock on an empty workspace", "dflt": true},
        {"type": "toggle", "key": "w.ndCorners", "label": "Flying corners", "cap": "rice:nodes", "hint": "two thin corners that fly to the window you switch to", "dflt": true},
        {"type": "toggle", "key": "w.ndLone", "label": "Frame a lone window", "cap": "rice:nodes", "hint": "a lone window stands in a frame of empty space", "dflt": true}
    ] },
    { label: "Moving windows", controls: [
        {"type": "toggle", "key": "w.ndLines", "label": "Edge lines and sizes", "cap": "rice:nodes", "hint": "edge lines, coordinates and size while a window is moved or resized", "dflt": true},
        {"type": "toggle", "key": "w.ndCentre", "label": "Centre lines", "cap": "rice:nodes", "hint": "centre lines as well while a window is moved or resized", "dflt": true},
        {"type": "toggle", "key": "w.ndRing", "label": "Square at the pointer", "cap": "rice:nodes", "hint": "a square around the pointer while SUPER is held", "dflt": false},
        {"type": "toggle", "key": "w.ndRingHide", "label": "Hide the pointer", "cap": "rice:nodes", "hint": "hide the pointer itself while the square is shown", "dflt": true},
        {"type": "slider", "key": "w.ndRingSize", "label": "Square size", "cap": "rice:nodes", "hint": "size of the square at the pointer", "min": 30, "max": 160, "step": 2, "unit": " px", "dflt": 68},
        {"type": "slider", "key": "w.ndRingLine", "label": "Square line", "cap": "rice:nodes", "hint": "line thickness of the square at the pointer", "min": 1, "max": 6, "step": 1, "unit": " px", "dflt": 2},
        {"type": "slider", "key": "w.ndRingPop", "label": "Square pop-in", "cap": "rice:nodes", "hint": "how fast the square appears (0 — at once)", "min": 0, "max": 500, "step": 20, "unit": " ms", "dflt": 140},
        {"type": "toggle", "key": "w.ndDodge", "label": "Pinned window dodges", "cap": "rice:nodes", "hint": "a pinned window (Super+O) moves away from the pointer; hold ALT to reach it", "dflt": true}
    ] },
    { label: "Overview", controls: [
        {"type": "slider", "key": "w.ndOverRow", "label": "Workspaces per row", "cap": "rice:nodes", "hint": "workspaces per row in the overview", "min": 4, "max": 8, "step": 1, "unit": "", "dflt": 5},
        {"type": "toggle", "key": "w.ndOverLive", "label": "Live previews", "cap": "rice:nodes", "hint": "live windows in the overview; off — one still picture per window, lighter", "dflt": true}
    ] },
    { label: "Workspace ticks", controls: [
        {"type": "toggle", "key": "w.ndTicks", "label": "Ticks at the edge", "cap": "rice:nodes", "hint": "workspace ticks at the screen edge, scratchpads at the bottom", "dflt": true},
        {"type": "toggle", "key": "w.ndCards", "label": "Notification cards", "cap": "rice:nodes", "hint": "notification cards unfold from the ticks (off: the tick only blinks)", "dflt": true},
        {"type": "slider", "key": "w.ndCardTime", "label": "Card stays for", "cap": "rice:nodes", "hint": "a notification card stays for, seconds", "min": 2, "max": 20, "step": 1, "unit": " s", "dflt": 6}
    ] },
    { label: "Centre", controls: [
        {"type": "slider", "key": "w.ndDim", "label": "Background dim", "cap": "rice:nodes", "hint": "how dark the desktop gets behind the centre", "min": 0, "max": 90, "step": 5, "unit": " %", "dflt": 50},
        {"type": "slider", "key": "w.ndDrift", "label": "Drift from the cursor", "cap": "rice:nodes", "hint": "how far the centre panels slide away from the cursor", "min": 0, "max": 60, "step": 5, "unit": " px", "dflt": 30},
        {"type": "slider", "key": "w.ndTilt", "label": "3D tilt", "cap": "rice:nodes", "hint": "tilt of the centre panels, 0 keeps them flat", "min": 0, "max": 8, "step": 1, "unit": "°", "dflt": 3},
        {"type": "slider", "key": "w.ndBob", "label": "Rows bobbing", "cap": "rice:nodes", "hint": "how much the rows of the launcher and the clipboard bob, 0 keeps them still", "min": 0, "max": 12, "step": 1, "unit": " px", "dflt": 5}
    ] },
    { label: "Tools", controls: [
        {"type": "toggle", "key": "w.ndKeys", "label": "Show keys", "cap": "rice:nodes", "hint": "show the pressed keys at the bottom, typed text only as squares", "dflt": false},
        {"type": "toggle", "key": "w.ndHole", "label": "Black hole for files", "cap": "rice:nodes", "hint": "a corner that holds files: drop them in, drag them out", "dflt": true},
        {"type": "slider", "key": "w.ndHoleSize", "label": "Size of the black hole", "cap": "rice:nodes", "hint": "size of the open corner for files", "min": 60, "max": 160, "step": 10, "unit": " px", "dflt": 90},
        {"type": "toggle", "key": "w.ndHoleWeb", "label": "Pictures from the web", "cap": "rice:nodes", "hint": "pictures dropped from a browser are downloaded", "dflt": true},
        {"type": "slider", "key": "w.ndVolStep", "label": "Window volume step", "cap": "rice:nodes", "hint": "step of the window volume, SUPER+SHIFT+scroll", "min": 1, "max": 10, "step": 1, "unit": " %", "dflt": 3},
        {"type": "text", "key": "w.ndNotes", "label": "Notes folder", "cap": "rice:nodes", "hint": "folder for the notes, an Obsidian vault will do", "dflt": "~/Notes"},
        {"type": "text", "key": "w.ndZones", "label": "World clock cities", "cap": "rice:nodes", "hint": "cities of the world clock on the dashboard, names from the time zone list, up to four", "dflt": "New_York London Dubai Tokyo"},
        {"type": "toggle", "key": "w.ndEdgeVol", "label": "Volume at the left edge", "cap": "rice:nodes", "hint": "scroll at the left edge of the screen to change the volume", "dflt": true},
        {"type": "slider", "key": "w.ndSwipeVol", "label": "Volume swipe", "cap": "rice:nodes", "hint": "volume with SUPER and four fingers up or down — speed (0 — off)", "min": 0, "max": 3, "step": 0.25, "unit": "×", "dflt": 1},
        {"type": "toggle", "key": "w.ndSounds", "label": "Interface sounds", "cap": "rice:nodes", "hint": "ticks when moving through the centre and the settings — needs sounds on and the Nodes sound pack", "dflt": true}
    ] },
    { label: "Timer", controls: [
        {"type": "slider", "key": "w.ndTimer", "label": "Timer starts with", "cap": "rice:nodes", "hint": "the timer starts with this many minutes", "min": 1, "max": 120, "step": 1, "unit": " min", "dflt": 25},
        {"type": "toggle", "key": "w.ndChime", "label": "Timer sound", "cap": "rice:nodes", "hint": "a sound when the time is up", "dflt": true},
        {"type": "slider", "key": "w.ndChimeVol", "label": "Timer volume", "cap": "rice:nodes", "hint": "how loud the timer rings", "min": 5, "max": 100, "step": 5, "unit": " %", "dflt": 70},
        {"type": "slider", "key": "w.ndRingFor", "label": "Timer rings for", "cap": "rice:nodes", "hint": "the timer rings until stopped, at most this long", "min": 5, "max": 300, "step": 5, "unit": " s", "dflt": 60},
        {"type": "slider", "key": "w.ndRipple", "label": "Squares every", "cap": "rice:nodes", "hint": "seconds between the squares of a ringing timer, 0 — none", "min": 0, "max": 5, "step": 0.5, "unit": " s", "dflt": 1.5}
    ] },
    { label: "Node mode", controls: [
        {"type": "text", "key": "w.ndPair", "label": "Exchange rate", "cap": "rice:nodes", "hint": "exchange rate in the node mode, two currency codes", "dflt": "USD RUB"},
        {"type": "slider", "key": "w.ndWaterGoal", "label": "Water a day", "cap": "rice:nodes", "hint": "water a day in the node mode, 0 hides the panel", "min": 0, "max": 5000, "step": 250, "unit": " ml", "dflt": 2000},
        {"type": "slider", "key": "w.ndGlass", "label": "One glass", "cap": "rice:nodes", "hint": "one glass of water", "min": 50, "max": 1000, "step": 50, "unit": " ml", "dflt": 250}
    ] },
    { label: "Music", controls: [
        {"type": "toggle", "key": "w.ndSong", "label": "Song in the corner", "cap": "rice:nodes", "hint": "the song playing now in the bottom left corner of the desktop", "dflt": true},
        {"type": "choice", "key": "w.ndLyricsSide", "label": "Lyrics at", "cap": "rice:nodes", "hint": "edge of the screen for the lyrics (SUPER+Y)", "options": [{"v": "bottom", "l": "Bottom", "dflt": true}, {"v": "top", "l": "Top"}]},
        {"type": "toggle", "key": "w.ndRomaji", "label": "Romaji", "cap": "rice:nodes", "hint": "romaji under Japanese lyrics", "dflt": true},
        {"type": "toggle", "key": "w.ndPlayLyrics", "label": "Player: lyrics", "cap": "rice:nodes", "hint": "the player shows the lyrics below", "dflt": true},
        {"type": "toggle", "key": "w.ndStoryBeat", "label": "Story: beat flashes", "cap": "rice:nodes", "hint": "Spotify Story flashes to the beat", "dflt": true},
        {"type": "toggle", "key": "w.ndStoryLyrics", "label": "Story: lyrics", "cap": "rice:nodes", "hint": "lyrics in Spotify Story in place of the diamond", "dflt": false},
        {"type": "slider", "key": "w.ndStoryLen", "label": "Story: clip length", "cap": "rice:nodes", "hint": "length of the clip Spotify Story records", "min": 5, "max": 60, "step": 5, "unit": " s", "dflt": 15},
        {"type": "text", "key": "w.ndStoryName", "label": "Story: name", "cap": "rice:nodes", "hint": "name after // in Spotify Story, empty is the user name", "dflt": ""}
    ] },
    { label: "Low battery", controls: [
        {"type": "toggle", "key": "w.ndGrey", "label": "Grey screen", "cap": "rice:nodes", "hint": "the screen turns grey on low battery", "dflt": true},
        {"type": "slider", "key": "w.ndGreyAt", "label": "Below", "cap": "rice:nodes", "hint": "low battery means below, %", "min": 5, "max": 50, "step": 1, "unit": " %", "dflt": 15}
    ] },
    { label: "Vitreus", controls: [
        {"type": "toggle", "key": "w.edgeMerge", "label": "Merge cards with the bar", "cap": "rice:vitreus", "hint": "Merge cards with the bar / frame: a card at its edge sits flush and joins it (Vitreus)", "dflt": true},
        {"type": "choice", "key": "w.clockVitreusLayout", "label": "Clock layout", "cap": "rice:vitreus", "hint": "layout — rule (hours over minutes) · pipe (12 | 34) · digital (12:34)", "options": [{"v": "rule", "l": "Rule", "dflt": true}, {"v": "pipe", "l": "Pipe"}, {"v": "digital", "l": "Digital"}]},
        {"type": "slider", "key": "w.clockVitreusSize", "label": "Clock size", "cap": "rice:vitreus", "hint": "size", "min": 0.6, "max": 3, "step": 0.1, "unit": "", "dflt": 1.4}
    ] },
    { label: "Glyph light", controls: [
        {"type": "toggle", "key": "cz.glyphEnabled", "label": "Perimeter lighting", "cap": "rice:glyph", "dflt": false},
        {"type": "toggle", "key": "cz.glyphCriticalRed", "label": "Red on critical alerts", "cap": "rice:glyph", "hint": "signal red on critical alerts", "dflt": true},
        {"type": "toggle", "key": "cz.glyphCharger", "label": "Beams on charger plug-in", "cap": "rice:glyph", "hint": "rising beams on charger plug-in", "dflt": true},
        {"type": "choice", "key": "cz.glyphInsetMode", "label": "Path", "cap": "rice:glyph", "hint": "path around the screen", "options": [{"v": "auto", "l": "Auto", "dflt": true}, {"v": "frame", "l": "Frame"}, {"v": "edge", "l": "Edge"}]},
        {"type": "choice", "key": "cz.glyphColor", "label": "Colour", "cap": "rice:glyph", "hint": "light colour", "options": [{"v": "foreground", "l": "Foreground", "dflt": true}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.glyphCriticalColor", "label": "Critical colour", "cap": "rice:glyph", "options": [{"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent", "dflt": true}]},
        {"type": "slider", "key": "cz.glyphDuration", "label": "Sweep duration", "cap": "rice:glyph", "hint": "sweep duration, ms", "min": 300, "max": 3000, "step": 100, "unit": " ms", "dflt": 1100},
        {"type": "slider", "key": "cz.glyphThickness", "label": "Thickness", "cap": "rice:glyph", "hint": "core thickness", "min": 1, "max": 8, "step": 0.5, "unit": " px", "dflt": 2.5}
    ] },
    { label: "DOT-MATRIX", controls: [
        {"type": "choice", "key": "cz.palette", "label": "Palette", "cap": "rice:dotmatrix", "hint": "palette (theme — omarchy colours, mono — original black & white)", "options": [{"v": "theme", "l": "Theme", "dflt": true}, {"v": "mono", "l": "Mono"}]},
        {"type": "choice", "key": "cz.dotmatrixBg", "label": "Background", "cap": "rice:dotmatrix", "hint": "background (bar, drawers, cards)", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.dotmatrixFg", "label": "Text", "cap": "rice:dotmatrix", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.dotmatrixDim", "label": "Secondary text", "cap": "rice:dotmatrix", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.dotmatrixMuted", "label": "Muted", "cap": "rice:dotmatrix", "hint": "labels and app names", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.dotmatrixLine", "label": "Lines", "cap": "rice:dotmatrix", "hint": "hairlines and card borders", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.dotmatrixSurface", "label": "Raised surfaces", "cap": "rice:dotmatrix", "hint": "raised surfaces (rows, fields)", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.dotmatrixLit", "label": "Lit dots", "cap": "rice:dotmatrix", "hint": "lit LEDs, sliders, active toggles", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.dotmatrixSignal", "label": "Signal", "cap": "rice:dotmatrix", "hint": "signal (accent marks and indicators)", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]},
        {"type": "choice", "key": "cz.dotmatrixDanger", "label": "Danger", "cap": "rice:dotmatrix", "hint": "danger (critical, confirmations)", "options": [{"v": "default", "l": "Default", "dflt": true}, {"v": "foreground", "l": "Foreground"}, {"v": "accent", "l": "Accent"}, {"v": "muted", "l": "Muted"}, {"v": "background", "l": "Background"}, {"v": "urgent", "l": "Urgent"}]}
    ] },
    { label: "Lock, volume, sudo", controls: [
        {"type": "slider", "key": "cz.ndLockTilt", "label": "Lock screen tilt", "cap": "rice:nodes", "hint": "lock screen boxes lean after the cursor, 0 — flat", "min": 0, "max": 15, "step": 1, "unit": "°", "dflt": 8},
        {"type": "slider", "key": "cz.ndLockBack", "label": "Clock returns after", "cap": "rice:nodes", "hint": "seconds without typing before the clock is back", "min": 3, "max": 30, "step": 1, "unit": " s", "dflt": 8},
        {"type": "toggle", "key": "w.ndSudo", "label": "Password window", "cap": "rice:nodes", "hint": "sudo asks for the password in a window, not in the terminal", "dflt": true},
        {"type": "slider", "key": "cz.ndOsdDim", "label": "Window dim under volume", "cap": "rice:nodes", "hint": "how dark the window gets under the volume square, %", "min": 0, "max": 90, "step": 2, "unit": " %", "dflt": 46}
    ] },
    { label: "Tape layout", controls: [
        {"type": "slider", "key": "cz.windowTapeMain", "label": "Main window width", "cap": "rice:nodes", "hint": "width of the main window", "min": 0.3, "max": 0.85, "step": 0.05, "unit": "×", "dflt": 0.6},
        {"type": "slider", "key": "cz.windowTapeSide", "label": "Side window height", "cap": "rice:nodes", "hint": "height of a side window", "min": 0.3, "max": 1, "step": 0.05, "unit": "×", "dflt": 0.85}
    ] }
]
var COLUMNS = [["Frame and bar", "Star map", "Niri mode", "Guardian", "Vitreus", "Glyph light", "DOT-MATRIX"], ["Bar modules", "Desktop and corners"], ["Desktop", "Moving windows", "Overview", "Workspace ticks", "Centre", "Tools", "Timer", "Node mode", "Music", "Low battery", "Lock, volume, sudo", "Tape layout"]]
