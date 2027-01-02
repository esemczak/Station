// Numeric indices remain the service/IPC compatibility surface. Feature code
// names tabs here so inserting a tab cannot retarget picker or restore actions.
// A hidden tab keeps its index, but the rail, Tab key and saved tab skip it. Bar is hidden
// because this fork is a widget on Omarchy's bar (docs/fork.md).
var TABS = [
  { id: "displays", label: "Displays" },
  { id: "workspaces", label: "Workspaces" },
  { id: "bar", label: "Bar", hidden: true },
  { id: "windows", label: "Windows" },
  { id: "color", label: "Color Match" },
  { id: "wallpaper", label: "Wallpaper" },
  { id: "keybindings", label: "Keybindings" },
  { id: "settings", label: "Settings" },
  { id: "thememodes", label: "Theme Modes" }
]
function index(id) {
  for (var i = 0; i < TABS.length; i++) if (TABS[i].id === id) return i
  return -1
}
function labels() { return TABS.map(function(tab) { return tab.label }) }
function hidden(value) { return !!TABS[value] && TABS[value].hidden === true }
function validIndex(value) { return Number.isInteger(value) && value >= 0 && value < TABS.length && !hidden(value) }
function next(value, direction) {
  if (!validIndex(value)) return index("displays")
  do value = (value + (direction > 0 ? 1 : TABS.length - 1)) % TABS.length
  while (hidden(value))
  return value
}
if (typeof module !== "undefined") module.exports = { index: index, labels: labels, hidden: hidden, validIndex: validIndex, next: next }
