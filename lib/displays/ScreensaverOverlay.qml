pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "Screensaver.js" as Screensaver

// A drifting clock, month calendar and weather that cover the laptop panel. It
// takes no keyboard focus and inhibits nothing, so Omarchy's lock and display
// sleep still run. Any pointer entry or press dismisses it.
PanelWindow {
  id: root

  signal dismissed()
  property date now: new Date()
  property real drift: 0
  property string weatherText: ""
  readonly property var monthDays: Screensaver.calendarDays(now.getFullYear(), now.getMonth(), now.getDate())
  readonly property real cellSize: Math.max(20, Math.min(root.width / 50, root.height / 30, 28))

  color: Commons.Color.popups.background
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "station-laptop-screensaver"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  Timer {
    interval: 1000
    repeat: true
    running: root.visible
    onTriggered: root.now = new Date()
  }

  NumberAnimation on drift {
    from: 0
    to: Math.PI * 2
    duration: 144000
    loops: Animation.Infinite
    running: root.visible
  }

  Row {
    x: (parent.width - width) / 2 + Math.sin(root.drift) * Math.max(0, (parent.width - width) * 0.25)
    y: (parent.height - height) / 2 + Math.cos(root.drift) * Math.max(0, (parent.height - height) * 0.25)
    spacing: Style.space(24)

    Column {
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(8)

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatDateTime(root.now, "MMMM yyyy")
        color: Commons.Color.popups.text
        opacity: 0.75
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      Row {
        spacing: 3
        Repeater {
          model: ["M", "T", "W", "T", "F", "S", "S"]
          Text {
            required property string modelData
            width: root.cellSize
            height: Style.space(18)
            text: modelData
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: Commons.Color.popups.text
            opacity: 0.55
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }
      }

      Grid {
        columns: 7
        spacing: 3
        Repeater {
          model: root.monthDays
          Rectangle {
            required property var modelData
            width: root.cellSize
            height: root.cellSize
            radius: Math.min(width, height) / 2
            color: modelData.today ? Commons.Color.accent : "transparent"

            Text {
              anchors.fill: parent
              text: parent.modelData.day
              horizontalAlignment: Text.AlignHCenter
              verticalAlignment: Text.AlignVCenter
              color: parent.modelData.today ? Commons.Color.popups.background : Commons.Color.popups.text
              opacity: parent.modelData.today || parent.modelData.currentMonth ? 1 : 0.3
              font.family: Style.font.family
              font.pixelSize: Math.max(12, root.cellSize * 0.4)
              font.weight: parent.modelData.today ? Font.DemiBold : Font.Normal
            }
          }
        }
      }
    }

    Column {
      id: timeWeather
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(root.width * 0.43, 560)
      spacing: Style.space(18)

      Text {
        width: parent.width
        text: Qt.formatDateTime(root.now, "HH:mm")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Math.max(64, Math.min(root.width / 8.5, timeWeather.width / 3.1, 172))
        font.weight: Font.Light
      }

      Text {
        width: parent.width
        visible: root.weatherText !== ""
        text: root.weatherText
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: Commons.Color.popups.text
        opacity: 0.75
        font.family: Style.font.family
        font.pixelSize: Math.max(18, Math.min(root.width / 60, 26))
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.AllButtons
    onEntered: root.dismissed()
    onPressed: root.dismissed()
  }
}
