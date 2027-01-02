import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "ThemeModes.js" as ThemeModes
import "../wallpaper/Wallpaper.js" as Wallpaper

// Owner of light and dark theme modes. Each mode keeps a theme and background. The
// mode changes by hand, or automatically by schedule or power source, and the mode's
// preset is applied through Omarchy like any other theme switch, so the wallpaper
// owner sees it as one. It receives data and finite ports, never the Service object.
Item {
  id: root

  property var savedPreferences: ({})
  property bool configLoaded: false
  // Shared with the wallpaper owner: the theme list and what Omarchy shows now.
  property var themes: []
  property bool themesLoading: false
  property string currentTheme: ""
  property string currentBackground: ""
  property bool wallpaperBusy: false
  property var loadThemes: null
  property var publishPreferences: null
  property var savePreferences: null

  readonly property var preferences: ThemeModes.settings(savedPreferences)
  readonly property bool onBattery: UPower.onBattery === true
  readonly property string status: ThemeModes.status(preferences, onBattery)
  readonly property bool busy: switcher.running
  property string notice: ""
  property bool noticeError: false
  // A mode whose preset should be applied once the theme list is loaded and the
  // wallpaper owner is idle.
  property string pendingMode: ""
  // Set while Omarchy's theme has not been read back after this owner's own switch,
  // so the next decision never compares against the theme from before it.
  property bool awaitingRead: false
  // UPower may report mains power until D-Bus connects, so the first automatic
  // evaluation waits briefly after the config loads.
  property bool settled: false
  readonly property string homeDir: Quickshell.env("HOME") || ""

  function update(patch) {
    var next = ThemeModes.settings(Object.assign({}, preferences, patch))
    publishPreferences(next)
    savePreferences()
    clearNotice()
    return next
  }

  function setMode(mode) {
    if (mode !== "light" && mode !== "dark") return "invalid"
    // Choosing a mode by hand stops automatic switching, as in the bar shortcut.
    update({ mode: mode, automatic: false })
    requestApply(mode)
    return "ok"
  }
  function toggleMode() { return setMode(ThemeModes.other(preferences.mode)) }

  function setAutomatic(value) {
    update({ automatic: value === true })
    if (value === true) evaluate(true)
    return "ok"
  }
  function setSource(value) {
    if (value !== "schedule" && value !== "battery") return "invalid"
    update({ source: value })
    evaluate(true)
    return "ok"
  }
  function setStart(mode, value) {
    var key = mode === "light" ? "lightStart" : mode === "dark" ? "darkStart" : ""
    var normalized = ThemeModes.time(value, "")
    if (!key || !normalized) return "invalid"
    var patch = {}
    patch[key] = normalized
    update(patch)
    evaluate(true)
    return "ok"
  }

  // A preset applies at once when it belongs to the mode in use.
  function setTheme(mode, name) {
    var theme = Wallpaper.themeEntry(themes, ThemeModes.themeName(name))
    if (!theme || (mode !== "light" && mode !== "dark")) return "invalid"
    var patch = {}
    patch[mode + "Theme"] = theme.name
    patch[mode + "Background"] = theme["default"] || ""
    update(patch)
    if (preferences.mode === mode) requestApply(mode)
    return "ok"
  }
  function setBackground(mode, path) {
    var name = ThemeModes.themeFor(preferences, mode)
    var background = Wallpaper.themeBackground(Wallpaper.themeEntry(themes, name), path)
    if (!background) return "invalid"
    var patch = {}
    patch[mode + "Background"] = background.path
    update(patch)
    if (preferences.mode === mode) requestApply(mode)
    return "ok"
  }

  // Saves what Omarchy shows now as a preset. Nothing is applied: for the mode in use
  // it is already on screen, and the other preset waits for the next switch.
  function useCurrent(mode) {
    if (mode !== "light" && mode !== "dark") return "invalid"
    // During a switch the theme last read may be the one being left.
    if (switcher.running || awaitingRead || pendingMode || wallpaperBusy) {
      showNotice("Wait for the theme change to finish, then try again.")
      return "busy"
    }
    var capture = ThemeModes.captured(themes, currentTheme, currentBackground)
    if (!capture) return "invalid"
    var patch = {}
    patch[mode + "Theme"] = capture.theme
    patch[mode + "Background"] = capture.background
    update(patch)
    showNotice("Saved " + Wallpaper.themeEntry(themes, capture.theme).label + " as the " + mode + " preset.")
    return "ok"
  }

  function showNotice(message, error) {
    notice = message; noticeError = error === true
    if (message) noticeTimer.restart()
  }
  function clearNotice() { notice = ""; noticeError = false; noticeTimer.stop() }

  function evaluate(force) {
    if (!configLoaded || !settled || !preferences.automatic) return
    var desired = ThemeModes.automaticMode(preferences, onBattery, new Date())
    if (desired === preferences.mode && !force) return
    if (desired !== preferences.mode) update({ mode: desired })
    requestApply(desired)
  }

  function requestApply(mode) {
    pendingMode = mode
    if (!themes.length) {
      if (loadThemes && !themesLoading) loadThemes()
      return
    }
    Qt.callLater(applyPending)
  }

  function applyPending() {
    if (!pendingMode || switcher.running || awaitingRead) return
    // Until Omarchy's current theme is read, every preset would look like a change.
    if (wallpaperBusy || !currentTheme) { retry.restart(); return }
    if (!themes.length) return
    var mode = pendingMode
    pendingMode = ""
    var plan = ThemeModes.plan(preferences, mode, themes, currentTheme, currentBackground)
    var command = plan.kind === "theme"
      ? Wallpaper.themeCommand(plan.theme.name, plan.background, homeDir + "/.local/state/omarchy/theme-backgrounds")
      : plan.kind === "background" ? Wallpaper.backgroundCommand(plan.background) : null
    if (!ThemeModes.themeFor(preferences, mode)) { showNotice("Choose a " + mode + " theme first."); return }
    if (!plan.theme) { showNotice("The " + mode + " theme is no longer installed.", true); return }
    if (!command) { clearNotice(); return }
    notice = "Switching to " + plan.theme.label + "…"; noticeError = false; noticeTimer.stop()
    switcher.command = command
    switcher.running = true
  }

  onThemesChanged: if (pendingMode) Qt.callLater(applyPending)
  onConfigLoadedChanged: if (configLoaded) startup.restart()
  onCurrentThemeChanged: themeRead()
  onCurrentBackgroundChanged: themeRead()
  function themeRead() {
    if (!awaitingRead) return
    awaitingRead = false
    readTimeout.stop()
    if (pendingMode) Qt.callLater(applyPending)
  }
  onPreferencesChanged: arm()
  onOnBatteryChanged: if (preferences.source === "battery") evaluate(false)

  function arm() {
    schedule.stop()
    if (!configLoaded || !preferences.automatic) return
    schedule.interval = ThemeModes.nextCheck(preferences, new Date())
    schedule.start()
  }

  // Wakes just past the next switch instead of polling, with a check at least every
  // 15 minutes so a switch missed during sleep lands soon after resume.
  Timer { id: schedule; onTriggered: { root.evaluate(false); root.arm() } }
  Timer { id: retry; interval: 1000; onTriggered: root.applyPending() }
  Timer { id: startup; interval: 2000; onTriggered: { root.settled = true; root.evaluate(false); root.arm() } }
  Timer { id: noticeTimer; interval: 5000; onTriggered: root.clearNotice() }
  // Omarchy names the new theme before its command returns; a missing report still
  // frees the queue.
  Timer { id: readTimeout; interval: 5000; onTriggered: { root.awaitingRead = true; root.themeRead() } }

  Process {
    id: switcher
    onExited: function(code) {
      if (code !== 0) {
        root.showNotice("Omarchy could not switch the theme.", true)
        if (root.pendingMode) Qt.callLater(root.applyPending)
        return
      }
      root.clearNotice()
      root.awaitingRead = true
      readTimeout.restart()
    }
  }
}
