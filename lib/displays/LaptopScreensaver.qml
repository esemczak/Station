import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "Screensaver.js" as Screensaver
import "." as Displays

// Owner of the laptop screensaver. It covers the laptop panel and dims its
// backlight while the pointer and keyboard focus have been on an external display
// for 15 seconds. It receives data only and never sees the Service object.
Item {
  id: root

  property var preferences: ({})
  property bool panelOpen: false
  property string pluginDir: ""

  readonly property var settings: Screensaver.settings(preferences)
  property var cursorPosition: null
  property bool showing: false
  property string weatherText: ""
  property double weatherAttemptedAt: 0
  readonly property string targetName: Screensaver.target(settings.enabled, Quickshell.screens)
  readonly property var targetScreen: {
    for (var i = 0; i < Quickshell.screens.length; i++)
      if (Quickshell.screens[i].name === targetName) return Quickshell.screens[i]
    return null
  }
  readonly property string focusedName: Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name || "") : ""
  readonly property bool mayShow: Screensaver.mayShow(targetScreen, cursorPosition, focusedName, panelOpen)

  function dismiss() {
    showing = false
    returnTimer.stop()
    // A pointer-enter event arrives sooner than the next cursor poll.
    cursorPosition = null
    refreshCursor()
  }

  function refreshCursor() {
    if (targetScreen && !cursorProcess.running) cursorProcess.running = true
  }

  function refreshWeather() {
    if (!showing || weatherProcess.running || Date.now() - weatherAttemptedAt < 900000) return
    weatherAttemptedAt = Date.now()
    weatherProcess.running = true
  }

  // The guard script dims, then restores the exact previous value when its stdin
  // closes, even if the shell dies. Never kill it here: a fast show and hide could
  // lose the saved value.
  function syncBrightness() {
    if (showing) {
      if (!brightnessProcess.running && pluginDir) {
        brightnessProcess.command = ["bash", pluginDir + "/lib/displays/ScreensaverBrightness.sh",
          String(settings.brightness)]
        brightnessProcess.stdinEnabled = true
        brightnessProcess.running = true
      }
    } else if (brightnessProcess.running) {
      brightnessProcess.stdinEnabled = false
    }
  }

  onShowingChanged: {
    if (showing) refreshWeather()
    syncBrightness()
  }

  property int appliedBrightness: settings.brightness
  onAppliedBrightnessChanged: {
    if (brightnessProcess.running && brightnessProcess.stdinEnabled)
      brightnessProcess.write("level:" + String(appliedBrightness) + "\n")
  }

  onTargetScreenChanged: {
    showing = false
    cursorPosition = null
    returnTimer.stop()
    refreshCursor()
  }

  onMayShowChanged: {
    showing = false
    if (mayShow) returnTimer.restart()
    else returnTimer.stop()
  }

  Timer {
    id: returnTimer
    interval: Screensaver.DELAY_MS
    onTriggered: if (root.mayShow) root.showing = true
  }

  // Focus alone does not say where the pointer is when focus does not follow the
  // mouse. Poll only while a laptop and an external display are both present.
  Timer {
    interval: 750
    repeat: true
    running: root.targetScreen !== null
    onTriggered: root.refreshCursor()
  }

  Timer {
    interval: 900000
    repeat: true
    running: root.showing
    onTriggered: root.refreshWeather()
  }

  Process {
    id: brightnessProcess
    stdout: StdioCollector { waitForEnd: true }
    onExited: function(code) {
      // A new overlay may have appeared while the previous guard restored.
      // Failed dimming does not retry in a loop; the overlay still works.
      if (root.showing && code === 0) Qt.callLater(root.syncBrightness)
    }
  }

  Process {
    id: cursorProcess
    command: ["hyprctl", "cursorpos", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.cursorPosition = Screensaver.cursor(text)
    }
    onExited: function(code) { if (code !== 0) root.cursorPosition = null }
  }

  // Omarchy's own weather command and location, so Station has no network client.
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/settings/weather.json"
    watchChanges: true
    printErrors: false
    onFileChanged: {
      reload()
      root.weatherText = ""
      root.weatherAttemptedAt = 0
      weatherProcess.running = false
      Qt.callLater(root.refreshWeather)
    }
  }

  Process {
    id: weatherProcess
    command: ["omarchy", "weather", "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.weatherText = Screensaver.weather(text)
    }
    onExited: function(code) { if (code !== 0) root.weatherText = "" }
  }

  Displays.ScreensaverOverlay {
    weatherText: root.weatherText
    screen: root.targetScreen
    visible: root.showing && root.targetScreen !== null
    onDismissed: root.dismiss()
  }
}
