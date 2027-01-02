<!-- summary: Light and dark presets, manual and automatic switching by schedule or power source, how a preset is applied, IPC. -->
<!-- code: lib/thememodes/** -->
# Theme modes

Theme modes keep two presets, **Light** and **Dark**, each an Omarchy theme and one of
its still backgrounds. One mode is in use. It changes by hand, or automatically by
schedule or by power source. The owner is `ThemeModesController`; the policy is
`ThemeModes.js`. It replaces the separate `esemczak.theme-modes` plugin.

## Controls

- The Theme Modes tab is the last tab, so the earlier tab indices stay as they were.
- The left side shows both presets on the dot grid, with the mode in use bordered in the
  accent color. Clicking the other preset switches to it.
- The rows are Mode (Light, Dark), Switching (Manual, By schedule, By power source),
  Light from and Dark from (half-hour steps, enabled only By schedule), Status, and a
  Theme and a Background button for each preset.
- Theme and Background open Station's theme carousel over the canvas, the same one the
  Wallpaper tab uses (see [Wallpaper](wallpaper.md#theme-and-background-choosers)). A
  background is offered only for the preset's theme. Choosing a theme resets its
  background to the theme's default.
- Use current theme, under each preview, saves the theme and background Omarchy shows now
  as that preset. It applies nothing and leaves the mode and automatic switching alone.
  A background the theme does not list, such as a custom image or a video, is saved as
  none, so Omarchy chooses at the next switch. The button is disabled while the preset
  already holds what is shown, the theme list is loading, or a switch is running.
- Every choice saves at once. There is no Apply: a change to the preset in use applies
  at once, and a change to the other preset waits for the next switch.

## Switching

- Choosing a mode by hand, from the tab or IPC, turns automatic switching off.
- By schedule: light from the light time until the dark time, dark otherwise. A light
  time after the dark time spans midnight. Equal times leave the mode alone.
- By power source: dark on battery, light on power, following UPower events.
- The schedule wakes one second past the next switch instead of polling, and checks at
  least every 15 minutes, because a timer's clock stops while the machine sleeps.
- Turning automatic switching on, or changing its source or times, applies the mode the
  rules ask for at once.

## Applying a preset

- The command is the wallpaper owner's: a new theme records the chosen background in
  `~/.local/state/omarchy/theme-backgrounds/<theme>` and runs `omarchy theme set
  <theme>`; a background for the current theme runs `omarchy theme bg set`. Values are
  positional arguments of a fixed script. Nothing runs when Omarchy already shows the
  preset.
- The wallpaper owner sees the switch as any Omarchy theme change, so Follow, profiles
  and theme intros behave as they do for Omarchy's own theme menu.
- The theme list is the wallpaper owner's. A switch waits for the list to load, for
  Omarchy's current theme to be read, and for a wallpaper Apply or import to finish.
  After its own switch it waits until the new theme is read back (at most 5 seconds)
  before deciding a queued one, so it never compares against the old theme.
- At startup the first automatic evaluation waits 2 seconds, because UPower can report
  mains power until it connects.
- Notices clear after 5 seconds or on the next change.
- A preset whose theme is no longer installed is not applied, and the tab says so. A
  saved background the theme no longer offers falls back to Omarchy's own choice.
- Video backgrounds are not offered, as in the Wallpaper tab.

## Storage and IPC

- `config.themeModes` in `~/.config/omarchy/station/config.json`: `mode`, `automatic`,
  `source` (`schedule` or `battery`), `lightStart`, `darkStart`, `lightTheme`,
  `darkTheme`, `lightBackground`, `darkBackground`. Each field is checked on load; an
  empty theme means not chosen.
- `omarchy-shell yakumy.station setThemeMode light|dark`, `toggleThemeMode`,
  `followAutomaticTheme`. Bind these to keys for the old bar shortcuts.
