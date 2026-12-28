import QtQuick

// Уголок Nodes в 1 px: справа вверху, low — слева внизу.
Item {
  id: c
  property bool low: false
  property color color: "#e8e8e8"
  Rectangle { width: parent.width; height: 1; y: c.low ? parent.height - 1 : 0; color: c.color }
  Rectangle { width: 1; height: parent.height; x: c.low ? 0 : parent.width - 1; color: c.color }
}
