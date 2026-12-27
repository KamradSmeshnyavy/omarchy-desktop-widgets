import QtQuick

// Линейка меню Guardian: тонкая линия с коротким утолщением посередине.
Item {
  id: r
  required property var pal
  property color ink: pal.fg
  implicitHeight: 3
  Rectangle { y: 1; width: parent.width; height: 1; color: r.pal.alpha(r.ink, 0.26) }
  Rectangle { x: Math.round((parent.width - width) / 2); width: 26; height: 3; color: r.pal.alpha(r.ink, 0.55) }
}
