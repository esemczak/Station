"""Render the Theme Modes tab over its real controller and capture the current theme.

Uses real host tokens in an isolated window. A stub `omarchy` first on PATH keeps
the live theme untouched, and the run fails if the controller calls it. Pass a directory
to retain screenshots.
"""
from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile

repo = Path(__file__).resolve().parents[2]
output = Path(sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp(prefix="station-theme-modes-tab-render-"))
output.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(prefix="station-theme-modes-tab-probe-") as directory:
    root = Path(directory)
    for name in ("Commons", "Ui"):
        (root / name).symlink_to(Path("/usr/share/omarchy/shell") / name, target_is_directory=True)
    shutil.copytree(repo / "lib", root / "Station")
    (root / "fixture.svg").write_text('<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080"><rect width="1920" height="1080" fill="gray"/></svg>')
    stub = root / "bin" / "omarchy"
    stub.parent.mkdir()
    stub.write_text('#!/bin/sh\necho "$@" >> "%s"\n' % (root / "calls"))
    stub.chmod(0o755)
    qml = r'''import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "Station/thememodes" as ThemeModesUi
ShellRoot {
  id: shell
  property var saved: ({ mode: "dark", automatic: true, source: "schedule", lightStart: "00:00", darkStart: "00:00",
    lightTheme: "white", lightBackground: "IMAGE", darkTheme: "nord", darkBackground: "IMAGE" })
  property int saves: 0
  QtObject {
    id: wallpaper
    property string themeName: "nord"
    property string themePath: "/state/nord.svg"
    property bool themesLoading: false
    property var themes: ["nord", "white"].map(function(name) {
      return { name: name, label: name === "nord" ? "Nord" : "White", preview: "IMAGE", default: "IMAGE",
        backgrounds: [{ path: "IMAGE", file: "fixture.svg", omarchy: "/state/" + name + ".svg" }] }
    })
    function loadThemes() { return true }
  }
  ThemeModesUi.ThemeModesController {
    id: controller
    savedPreferences: shell.saved
    configLoaded: true
    themes: wallpaper.themes
    currentTheme: wallpaper.themeName
    currentBackground: wallpaper.themePath
    publishPreferences: function(value) { shell.saved = value }
    savePreferences: function() { shell.saves++ }
  }
  QtObject {
    id: port
    readonly property var themeModes: controller
    readonly property var wallpaper: shell.wallpaperOwner
    function setThemeModeFromCurrent(mode) { return controller.useCurrent(mode) }
  }
  readonly property var wallpaperOwner: wallpaper
  QtObject {
    id: tokens
    property real regionPadH: Style.space(24)
    property real space1: Style.space(4)
    property real space2: Style.space(8)
    property real space3: Style.space(12)
    property real space4: Style.space(16)
    property real disabledOpacity: 0.4
    property color textPrimary: Commons.Color.popups.text
    property color textDim: Qt.darker(Commons.Color.popups.text, 1.4)
  }
  FloatingWindow {
    implicitWidth: Style.space(996)
    implicitHeight: tab.implicitHeight
    visible: true
    color: Commons.Color.popups.background
    Rectangle {
      id: frame
      anchors.fill: parent
      color: Commons.Color.popups.background
      ThemeModesUi.ThemeModesTab { id: tab; width: Style.space(996); tokens: tokens; service: port }
    }
  }
  function find(node, name) {
    if (node.objectName === name) return node
    var children = node.children || []
    for (var i = 0; i < children.length; i++) {
      var result = find(children[i], name)
      if (result) return result
    }
    return null
  }
  Timer {
    id: check
    property int phase: 0
    interval: 500; running: true; repeat: true
    function fail(reason) { console.log("THEME_MODES_TAB_FAILED " + reason); stop(); Qt.quit() }
    onTriggered: {
      var light = find(tab, "lightUseCurrentButton"), dark = find(tab, "darkUseCurrentButton")
      if (!light || !dark) { fail("missing buttons"); return }
      if (phase === 0) {
        if (dark.enabled) { fail("dark already holds the current theme"); return }
        if (!light.enabled) { fail("light can take the current theme"); return }
        var card = light.parent, row = card.parent
        if (light.width > card.width || row.y < 0 || row.y + row.height > row.parent.height) { fail("button overflow"); return }
        stop()
        frame.grabToImage(function(result) {
          result.saveToFile("OUTPUT/before.png")
          light.clicked()
          check.phase = 1; check.start()
        })
      } else if (phase === 1) {
        if (shell.saved.lightTheme !== "nord" || shell.saved.lightBackground !== "IMAGE") { fail("light capture"); return }
        if (shell.saved.mode !== "dark" || shell.saved.automatic !== true || shell.saves !== 1) { fail("capture changed switching"); return }
        if (light.enabled) { fail("captured preset still offers the button"); return }
        if (find(tab, "actionDrawerMessage").text !== "Saved Nord as the light preset.") { fail("notice"); return }
        // A custom image belongs to no theme: the theme is saved alone.
        wallpaper.themeName = "white"; wallpaper.themePath = "/home/u/Pictures/fixture.svg"
        phase = 2
      } else if (phase === 2) {
        if (!dark.enabled || !light.enabled) { fail("a new theme enables both"); return }
        dark.clicked()
        if (shell.saved.darkTheme !== "white" || shell.saved.darkBackground !== "") { fail("custom background capture"); return }
        controller.pendingMode = "dark"
        if (controller.useCurrent("light") !== "busy" || shell.saved.lightTheme !== "nord") { fail("capture during a switch"); return }
        controller.pendingMode = ""
        if (controller.useCurrent("other") !== "invalid") { fail("unknown mode"); return }
        wallpaper.themes = []
        phase = 3
      } else if (phase === 3) {
        if (light.enabled || dark.enabled || controller.useCurrent("light") !== "invalid") { fail("capture without a theme list"); return }
        phase = 4
        stop()
        frame.grabToImage(function(result) { result.saveToFile("OUTPUT/after.png"); check.start() })
      } else {
        console.log("THEME_MODES_TAB_OK")
        stop(); Qt.quit()
      }
    }
  }
}
'''.replace("IMAGE", str(root / "fixture.svg")).replace("OUTPUT", str(output))
    (root / "shell.qml").write_text(qml)
    result = subprocess.run(["quickshell", "--no-color", "-p", str(root)],
                            env=dict(os.environ, QT_QPA_PLATFORM="wayland",
                                     PATH=str(stub.parent) + ":" + os.environ["PATH"]), text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
    print(result.stdout)
    print(output)
    if (root / "calls").exists():
        raise SystemExit("capturing ran omarchy " + (root / "calls").read_text())
    if "THEME_MODES_TAB_OK" not in result.stdout or any(token in result.stdout for token in
            ("ERROR", "ReferenceError", "TypeError", "Binding loop", "Unable to assign", "grabToImage:", "THEME_MODES_TAB_FAILED")):
        raise SystemExit(1)
