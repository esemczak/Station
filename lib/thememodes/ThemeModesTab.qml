import QtQuick
import "../panel" as PanelUi
import "../wallpaper" as WallpaperUi
import "../wallpaper/Wallpaper.js" as Wallpaper
import "ThemeModes.js" as ThemeModes
import qs.Ui as Ui
import qs.Commons
import qs.Commons as Commons

// Light and dark presets, and how the mode switches. Every choice saves at once;
// a preset of the mode in use applies at once through Omarchy.
Column {
  id: root
  required property var tokens
  required property var service
  property bool narrow: false
  readonly property var owner: service ? service.themeModes : null
  readonly property var wallpaper: service ? service.wallpaper : null
  readonly property var prefs: ThemeModes.settings(owner ? owner.preferences : null)
  readonly property var themes: wallpaper ? wallpaper.themes : []
  // What Omarchy shows now, as a preset; null until the theme list and theme are read.
  readonly property var capture: wallpaper ? ThemeModes.captured(themes, wallpaper.themeName, wallpaper.themePath) : null
  readonly property real pad: tokens.regionPadH
  // { mode, kind } while a chooser covers the preview canvas; kind is "theme" or "background".
  property var picker: null
  readonly property var pickerTheme: picker ? Wallpaper.themeEntry(themes, ThemeModes.themeFor(prefs, picker.mode)) : null
  readonly property var pickerItems: {
    if (!picker) return []
    if (picker.kind === "theme") return themes.map(function(theme) {
      return { key: theme.name, image: theme.preview, label: theme.label }
    })
    return pickerTheme ? pickerTheme.backgrounds.map(function(background) {
      return { key: background.path, image: background.path, label: background.file }
    }) : []
  }
  readonly property string pickerCurrent: !picker ? ""
    : picker.kind === "theme" ? ThemeModes.themeFor(prefs, picker.mode)
    : ThemeModes.backgroundFor(prefs, picker.mode) || (pickerTheme ? pickerTheme["default"] : "")
  readonly property var timeOptions: {
    var out = []
    for (var minutes = 0; minutes < 24 * 60; minutes += 30) {
      var h = Math.floor(minutes / 60), m = minutes % 60
      var text = (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m
      out.push({ value: text, label: text })
    }
    return out
  }
  function timeChoices(current) {
    return timeOptions.some(function(option) { return option.value === current })
      ? timeOptions : timeOptions.concat([{ value: current, label: current }])
  }

  function openPicker(mode, kind) {
    if (!service || !wallpaper) return
    if (kind === "background" && !ThemeModes.themeFor(prefs, mode)) return
    wallpaper.loadThemes()
    picker = { mode: mode, kind: kind }
  }
  function closePicker() { picker = null }
  function pick(key) {
    var target = picker
    closePicker()
    if (!target || !service) return
    if (target.kind === "theme") service.setThemeModeTheme(target.mode, key)
    else service.setThemeModeBackground(target.mode, key)
  }
  function themeLabel(name) {
    var theme = Wallpaper.themeEntry(themes, name)
    return theme ? theme.label : name || "Not chosen"
  }
  function fileName(path) { return String(path || "").split("/").pop() }
  function previewFor(mode) {
    var theme = Wallpaper.themeEntry(themes, ThemeModes.themeFor(prefs, mode))
    if (!theme) return ""
    return ThemeModes.backgroundFor(prefs, mode) || theme["default"] || theme.preview || ""
  }
  onVisibleChanged: {
    if (!visible) picker = null
    else if (wallpaper && !themes.length) wallpaper.loadThemes()
  }
  spacing: 0

  component Caption: Text {
    textFormat: Text.PlainText
    color: root.tokens.textDim
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    wrapMode: Text.WordWrap
  }
  component RowTitle: PanelUi.ControlLabel {}
  component RowHint: Caption {
    anchors.left: parent.left; anchors.leftMargin: root.tokens.space2
    anchors.right: parent.right; anchors.rightMargin: root.tokens.space2
    anchors.bottom: parent.bottom; anchors.bottomMargin: root.tokens.space1
    wrapMode: Text.NoWrap
    elide: Text.ElideRight
  }
  component RowDropdown: PanelUi.ControlDropdown {
    showLabel: false
    foreground: root.tokens.textPrimary
  }
  // Six rows leave no room for a title above a field, so each title sits on the left
  // and its field on the right, both centered in the row.
  component InlineTitle: PanelUi.ControlLabel {
    anchors.top: undefined
    anchors.verticalCenter: parent.verticalCenter
    width: parent.width * 0.38 - Style.space(8)
  }
  component FieldSlot: Item {
    x: parent.width * 0.38
    width: parent.width * 0.62
    height: parent.height
  }
  component HalfSlot: Item {
    property bool second: false
    x: second ? parent.width / 2 : 0
    width: parent.width / 2
    height: parent.height
  }
  component PresetRow: Item {
    id: presetRow
    property string mode: "light"
    property bool last: false
    width: parent.width; height: controlFrame.height / 6
    Ui.PanelSeparator { visible: !presetRow.last; anchors.bottom: parent.bottom; width: parent.width; foreground: Commons.Color.popups.text }
    RowTitle { text: presetRow.mode === "light" ? "Light preset" : "Dark preset" }
    FieldSlot {
    HalfSlot {
      PanelUi.ControlButton {
        objectName: presetRow.mode + "ThemeButton"
        text: "Theme…"
        onClicked: root.openPicker(presetRow.mode, "theme")
      }
    }
    HalfSlot {
      second: true
      PanelUi.ControlButton {
        objectName: presetRow.mode + "BackgroundButton"
        text: "Background…"
        enabled: ThemeModes.themeFor(root.prefs, presetRow.mode) !== ""
        onClicked: root.openPicker(presetRow.mode, "background")
      }
    }
    }
    RowHint {
      anchors.right: undefined
      width: parent.width * 0.38 - root.tokens.space2
      text: {
        var name = ThemeModes.themeFor(root.prefs, presetRow.mode)
        if (!name) return "Not chosen"
        var background = ThemeModes.backgroundFor(root.prefs, presetRow.mode)
        return root.themeLabel(name) + (background ? " · " + root.fileName(background) : "")
      }
    }
  }

  PanelUi.FeatureGeometry { id: geometry }

  Item {
    id: columns
    width: parent.width
    height: root.narrow ? geometry.stackedHeight : Style.space(428)

    Column {
      id: left
      width: root.narrow ? columns.width : columns.width * 0.576
      Item {
        width: parent.width; height: geometry.headingHeight
        Ui.PanelSectionHeader {
          anchors.left: parent.left; anchors.leftMargin: root.pad
          anchors.verticalCenter: parent.verticalCenter
          text: !root.picker ? "PRESETS"
            : (root.picker.mode === "light" ? "LIGHT " : "DARK ") + (root.picker.kind === "theme" ? "THEME" : "BACKGROUND")
          foreground: Commons.Color.popups.text
        }
        Caption {
          anchors.right: parent.right; anchors.rightMargin: root.pad
          anchors.verticalCenter: parent.verticalCenter
          text: root.picker ? "← → TO BROWSE" : root.owner ? root.owner.status.toUpperCase() : ""
        }
      }
      Item {
        id: canvas
        x: root.pad; width: parent.width - root.pad * 2
        height: geometry.frameHeight
        PanelUi.DotGrid { anchors.fill: parent }
        Row {
          anchors.centerIn: parent
          spacing: root.tokens.space3
          visible: root.picker === null
          Repeater {
            model: ["light", "dark"]
            Column {
              id: card
              required property string modelData
              readonly property bool active: root.prefs.mode === modelData
              spacing: root.tokens.space2
              Rectangle {
                width: (canvas.width - root.tokens.space3 * 3) / 2
                height: width * 9 / 16
                radius: Style.cornerRadius
                color: Commons.Color.popups.background
                border.width: card.active ? Style.normalBorderWidth * 2 : Style.normalBorderWidth
                border.color: card.active ? Commons.Color.accent : Commons.Color.popups.border
                clip: true
                // Theme backgrounds and previews come from Omarchy's theme folders,
                // the same images the theme carousel shows.
                Image {
                  anchors.fill: parent
                  anchors.margins: parent.border.width
                  readonly property string path: root.previewFor(card.modelData)
                  source: path ? Util.fileUrl(path) : ""
                  visible: path !== ""
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  sourceSize.width: width
                }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  enabled: !!root.service && !card.active
                  onClicked: root.service.setThemeMode(card.modelData)
                }
              }
              Text {
                width: parent.children[0].width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: (card.modelData === "light" ? "Light" : "Dark") + (card.active ? " · in use" : "")
                  + " — " + root.themeLabel(ThemeModes.themeFor(root.prefs, card.modelData))
                color: card.active ? Commons.Color.popups.text : root.tokens.textDim
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Ui.Button {
                objectName: card.modelData + "UseCurrentButton"
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, parent.width)
                height: Style.spacing.controlHeight
                radius: Style.cornerRadius
                bordered: true
                foreground: Commons.Color.popups.text
                text: "Use current theme"
                enabled: !!root.service && !!root.capture && !(root.owner && root.owner.busy)
                  && !ThemeModes.holds(root.prefs, card.modelData, root.capture)
                opacity: enabled ? 1 : root.tokens.disabledOpacity
                onClicked: root.service.setThemeModeFromCurrent(card.modelData)
              }
            }
          }
        }
        Loader {
          anchors.fill: parent
          z: 2
          active: root.picker !== null
          onLoaded: item.forceActiveFocus()
          sourceComponent: WallpaperUi.ThemeCarousel {
            objectName: "themeModesCarousel"
            tokens: root.tokens
            items: root.pickerItems
            current: root.pickerCurrent
            emptyText: root.wallpaper && root.wallpaper.themesLoading ? "Loading themes…"
              : root.picker && root.picker.kind === "theme" ? "No Omarchy themes found" : "This theme has no still backgrounds"
            onPicked: function(key) { root.pick(key) }
            onClosed: root.closePicker()
          }
        }
      }
    }
    Item {
      x: root.narrow ? 0 : left.width
      y: root.narrow ? geometry.headingHeight + geometry.frameHeight : 0
      width: root.narrow ? columns.width : Math.max(1, Style.normalBorderWidth)
      height: root.narrow ? geometry.separatorSlot : Style.space(428)
      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.narrow ? geometry.halfGap - height / 2 : 0
        width: root.narrow ? parent.width : Math.max(1, Style.normalBorderWidth)
        height: root.narrow ? Math.max(1, Style.normalBorderWidth) : parent.height
        color: Commons.Color.popups.text; opacity: 0.12
      }
    }
    Column {
      x: root.narrow ? 0 : left.width + Math.max(1, Style.normalBorderWidth)
      y: root.narrow ? geometry.headingHeight + geometry.frameHeight + geometry.separatorSlot : 0
      width: root.narrow ? columns.width : columns.width - left.width - Math.max(1, Style.normalBorderWidth)
      spacing: 0
      enabled: !!root.service && root.picker === null
      Item { width: parent.width; height: geometry.headingHeight }
      PanelUi.ControlFrame {
        id: controlFrame
        objectName: "featureControlFrame"
        narrow: root.narrow
        height: geometry.frameHeight
        Column {
          anchors.fill: parent
          spacing: 0
          Item {
            width: parent.width; height: controlFrame.height / 6
            InlineTitle { text: "Mode" }
            FieldSlot {
              RowDropdown {
                id: modeDropdown
                objectName: "themeModeDropdown"
                options: [{ value: "light", label: "Light" }, { value: "dark", label: "Dark" }]
                onChanged: function(value) { root.service.setThemeMode(value) }
              }
            }
            Binding { target: modeDropdown; property: "value"; value: root.prefs.mode }
            Ui.PanelSeparator { anchors.bottom: parent.bottom; width: parent.width; foreground: Commons.Color.popups.text }
          }
          Item {
            width: parent.width; height: controlFrame.height / 6
            InlineTitle { text: "Switching" }
            FieldSlot {
            RowDropdown {
              id: switchingDropdown
              objectName: "themeSwitchingDropdown"
              options: [{ value: "manual", label: "Manual" }, { value: "schedule", label: "By schedule" },
                { value: "battery", label: "By power source" }]
              onChanged: function(value) {
                if (value === "manual") root.service.setThemeModeAutomatic(false)
                else { root.service.setThemeModeSource(value); root.service.setThemeModeAutomatic(true) }
              }
            }
            }
            Binding { target: switchingDropdown; property: "value"; value: root.prefs.automatic ? root.prefs.source : "manual" }
            Ui.PanelSeparator { anchors.bottom: parent.bottom; width: parent.width; foreground: Commons.Color.popups.text }
          }
          Item {
            width: parent.width; height: controlFrame.height / 6
            enabled: root.prefs.automatic && root.prefs.source === "schedule"
            opacity: enabled ? 1 : root.tokens.disabledOpacity
            InlineTitle { text: "Light · dark from" }
            FieldSlot {
            HalfSlot {
              RowDropdown {
                id: lightStart
                objectName: "themeLightStart"
                options: root.timeChoices(root.prefs.lightStart)
                onChanged: function(value) { root.service.setThemeModeStart("light", value) }
              }
              Binding { target: lightStart; property: "value"; value: root.prefs.lightStart }
            }
            HalfSlot {
              second: true
              RowDropdown {
                id: darkStart
                objectName: "themeDarkStart"
                options: root.timeChoices(root.prefs.darkStart)
                onChanged: function(value) { root.service.setThemeModeStart("dark", value) }
              }
              Binding { target: darkStart; property: "value"; value: root.prefs.darkStart }
            }
            }
            Ui.PanelSeparator { anchors.bottom: parent.bottom; width: parent.width; foreground: Commons.Color.popups.text }
          }
          Item {
            width: parent.width; height: controlFrame.height / 6
            InlineTitle { text: "Status" }
            Caption {
              x: parent.width * 0.38 + root.tokens.space2
              width: parent.width * 0.62 - root.tokens.space2 * 2
              anchors.verticalCenter: parent.verticalCenter
              wrapMode: Text.NoWrap
              elide: Text.ElideRight
              text: !root.owner ? ""
                : root.prefs.automatic && root.prefs.source === "battery" ? root.owner.status + " · dark on battery, light on power"
                : root.owner.status
            }
            Ui.PanelSeparator { anchors.bottom: parent.bottom; width: parent.width; foreground: Commons.Color.popups.text }
          }
          PresetRow { mode: "light" }
          PresetRow { mode: "dark"; last: true }
        }
      }
    }
  }
  PanelUi.ActionDrawer {
    width: parent.width
    tokens: root.tokens
    narrow: root.narrow
    open: root.picker !== null || !!(root.owner && root.owner.notice)
    message: root.picker ? "Press Enter to select · Esc to go back" : root.owner ? root.owner.notice : ""
    messageColor: !root.picker && root.owner && root.owner.noticeError ? Commons.Color.urgent : root.tokens.textDim
  }
}
