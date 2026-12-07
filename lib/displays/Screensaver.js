// Laptop screensaver: a drifting clock, calendar and weather on the laptop panel
// while you work on an external display, with the laptop backlight dimmed. Pure
// policy, no QML. The overlay is visual only: no lock, no idle inhibitor.

var INTERNAL_OUTPUT = /^(eDP|LVDS|DSI)-/
var DELAY_MS = 15000

function isInternal(name) { return INTERNAL_OUTPUT.test(String(name || "")) }

// Saved preferences: off by default; brightness is a percentage where 0 means the
// lowest nonzero hardware step.
function settings(value) {
  var source = value && typeof value === "object" && !Array.isArray(value) ? value : {}
  var level = Number(source.brightness)
  return { enabled: source.enabled === true,
    brightness: isFinite(level) ? Math.max(0, Math.min(100, Math.round(level))) : 0 }
}

// The laptop output to cover, or "" unless an enabled laptop and an enabled external
// display are both present.
function target(enabled, screens) {
  if (!enabled || !screens || typeof screens === "string" || typeof screens.length !== "number") return ""
  var laptop = "", external = false
  for (var i = 0; i < screens.length; i++) {
    var screen = screens[i]
    if (!screen || !screen.name || screen.disabled === true) continue
    if (isInternal(screen.name)) { if (!laptop) laptop = String(screen.name) }
    else external = true
  }
  return external ? laptop : ""
}

// Both the pointer and keyboard focus must be away from the laptop, and Station's
// panel closed. Screen geometry and cursorpos are both logical compositor coordinates.
function mayShow(screen, point, focusedOutput, panelOpen) {
  if (!screen || !point || !focusedOutput || panelOpen || focusedOutput === screen.name) return false
  return !(point.x >= screen.x && point.x < screen.x + screen.width
    && point.y >= screen.y && point.y < screen.y + screen.height)
}

function cursor(text) {
  try {
    var point = JSON.parse(String(text || ""))
    if (point && typeof point === "object" && typeof point.x === "number" && isFinite(point.x)
        && typeof point.y === "number" && isFinite(point.y)) return { x: point.x, y: point.y }
  } catch (error) {}
  return null
}

// `omarchy weather status` prints one line; anything long or unavailable is hidden.
function weather(text) {
  var raw = String(text || "")
  if (raw.length > 4096) return ""
  var status = raw.replace(/[\x00-\x1f\x7f]/g, " ").trim().replace(/\s+/g, " ")
  return status === "Weather unavailable" ? "" : status.slice(0, 180)
}

// Six Monday-first weeks around the month, today marked.
function calendarDays(year, month, today) {
  var offset = (new Date(year, month, 1, 12).getDay() + 6) % 7
  var days = []
  for (var i = 0; i < 42; i++) {
    // Each date built locally, so a daylight-saving change cannot shift a cell.
    var date = new Date(year, month, 1 - offset + i, 12)
    var current = date.getFullYear() === year && date.getMonth() === month
    days.push({ day: date.getDate(), currentMonth: current, today: current && date.getDate() === today })
  }
  return days
}

if (typeof module !== "undefined") module.exports = {
  DELAY_MS: DELAY_MS, isInternal: isInternal, settings: settings, target: target, mayShow: mayShow,
  cursor: cursor, weather: weather, calendarDays: calendarDays
}
