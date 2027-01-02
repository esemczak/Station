// Light and dark theme modes: a theme and background for each mode, chosen by hand
// or switched automatically by schedule or power source. Pure policy, no QML.
// Theme names and background paths are checked here and again against the theme
// list before anything reaches an Omarchy command.

// A timer's clock stops while the machine sleeps, so one wait until the next switch
// could fire hours late after a resume. Capping the wait keeps a missed switch at
// most this far behind.
var MAX_SCHEDULE_WAIT_MS = 15 * 60 * 1000

function themeName(value) {
  return typeof value === "string" && value.length > 0 && value.length <= 128 && value[0] !== "." && value[0] !== "-"
    && value === value.toLowerCase() && !/[\/<>\s\x00-\x1f\x7f]/.test(value) ? value : ""
}

function backgroundPath(value) {
  return typeof value === "string" && value.length <= 4096 && value[0] === "/" && !/[\x00-\x1f\x7f]/.test(value)
    && value.split("/").indexOf("..") === -1 ? value : ""
}

function time(value, fallback) {
  var match = typeof value === "string" ? value.trim().match(/^(\d{1,2}):(\d{2})$/) : null
  if (!match) return fallback
  var hour = Number(match[1]), minute = Number(match[2])
  if (hour > 23 || minute > 59) return fallback
  return (hour < 10 ? "0" : "") + hour + ":" + (minute < 10 ? "0" : "") + minute
}

function minutes(value) {
  var parts = value.split(":")
  return Number(parts[0]) * 60 + Number(parts[1])
}

// The saved preferences, with every field checked. An empty theme means "not chosen".
function settings(value) {
  var source = value && typeof value === "object" && !Array.isArray(value) ? value : {}
  return {
    mode: source.mode === "light" ? "light" : "dark",
    automatic: source.automatic === true,
    source: source.source === "battery" ? "battery" : "schedule",
    lightStart: time(source.lightStart, "07:00"),
    darkStart: time(source.darkStart, "19:00"),
    lightTheme: themeName(source.lightTheme),
    darkTheme: themeName(source.darkTheme),
    lightBackground: backgroundPath(source.lightBackground),
    darkBackground: backgroundPath(source.darkBackground)
  }
}

function other(mode) { return mode === "light" ? "dark" : "light" }
function themeFor(prefs, mode) { return mode === "light" ? prefs.lightTheme : prefs.darkTheme }
function backgroundFor(prefs, mode) { return mode === "light" ? prefs.lightBackground : prefs.darkBackground }

// The mode the automatic rules ask for now. Equal schedule times leave the mode alone.
function automaticMode(prefs, onBattery, date) {
  if (prefs.source === "battery") return onBattery ? "dark" : "light"
  var now = date instanceof Date ? date : new Date()
  var current = now.getHours() * 60 + now.getMinutes()
  var light = minutes(prefs.lightStart), dark = minutes(prefs.darkStart)
  if (light === dark) return prefs.mode
  if (light < dark) return current >= light && current < dark ? "light" : "dark"
  return current >= light || current < dark ? "light" : "dark"
}

// Milliseconds until the automatic rules should next be checked: just past the next
// scheduled switch, never longer than the cap. Battery follows UPower events, so it
// needs only the fallback check.
function nextCheck(prefs, date) {
  if (!prefs.automatic || prefs.source !== "schedule") return MAX_SCHEDULE_WAIT_MS
  var now = date instanceof Date ? date : new Date()
  var starts = [minutes(prefs.lightStart), minutes(prefs.darkStart)]
  if (starts[0] === starts[1]) return MAX_SCHEDULE_WAIT_MS
  var best = MAX_SCHEDULE_WAIT_MS
  starts.forEach(function(start) {
    // A local date, so a daylight-saving change is counted.
    var next = new Date(now.getFullYear(), now.getMonth(), now.getDate(), Math.floor(start / 60), start % 60, 0, 0)
    if (next.getTime() <= now.getTime()) next.setDate(next.getDate() + 1)
    best = Math.min(best, next.getTime() - now.getTime() + 1000)
  })
  return Math.max(1000, best)
}

// Omarchy reports its live background resolved, which for a bundled background is the
// copy in the current theme folder. Within one theme the file name identifies it.
function sameBackground(background, current) {
  if (!current) return false
  if (current === background.omarchy || current === background.path) return true
  return current.split("/").pop() === String(background.file || background.path.split("/").pop())
}

// What to run so Omarchy shows the mode's preset, given the theme list and what is
// current. Returns { kind: "none" | "theme" | "background", theme, background }.
// A background that the theme no longer offers falls back to Omarchy's own choice.
function plan(prefs, mode, themes, currentTheme, currentBackground) {
  var name = themeFor(prefs, mode)
  var theme = name ? (themes || []).find(function(entry) { return entry.name === name }) || null : null
  if (!theme) return { kind: "none", theme: null, background: null }
  var wanted = backgroundFor(prefs, mode)
  var background = wanted ? theme.backgrounds.find(function(item) { return item.path === wanted }) || null : null
  if (theme.name !== currentTheme) return { kind: "theme", theme: theme, background: background }
  if (background && !sameBackground(background, currentBackground)) return { kind: "background", theme: theme, background: background }
  return { kind: "none", theme: theme, background: background }
}

// What Omarchy shows now, as a preset: { theme, background }, or null when the theme is
// not in the list. Only an exact listed path counts, so a custom image or a video saves
// no background and leaves the choice to Omarchy.
function captured(themes, currentTheme, currentBackground) {
  var theme = currentTheme ? (themes || []).find(function(entry) { return entry.name === currentTheme }) || null : null
  if (!theme) return null
  var background = currentBackground ? theme.backgrounds.find(function(item) {
    return item.omarchy === currentBackground || item.path === currentBackground
  }) || null : null
  return { theme: theme.name, background: background ? background.path : "" }
}
function holds(prefs, mode, capture) {
  return !!capture && themeFor(prefs, mode) === capture.theme && backgroundFor(prefs, mode) === capture.background
}

function status(prefs, onBattery) {
  if (!prefs.automatic) return "Manual"
  if (prefs.source === "battery") return onBattery ? "Automatic · on battery" : "Automatic · on power"
  return "Automatic · light from " + prefs.lightStart + ", dark from " + prefs.darkStart
}

if (typeof module !== "undefined") module.exports = {
  MAX_SCHEDULE_WAIT_MS: MAX_SCHEDULE_WAIT_MS, themeName: themeName, backgroundPath: backgroundPath, time: time,
  settings: settings, other: other, themeFor: themeFor, backgroundFor: backgroundFor,
  automaticMode: automaticMode, sameBackground: sameBackground, nextCheck: nextCheck, plan: plan, captured: captured, holds: holds, status: status
}
