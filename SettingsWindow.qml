import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Ui
import "Capture.js" as Capture

PanelWindow {
  id: root

  property var service: null
  property bool opened: false
  visible: opened
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  anchors {
    left: true
    right: true
    top: true
    bottom: true
  }
  WlrLayershell.namespace: "fazuh-screenlogs-settings"
  WlrLayershell.layer: WlrLayer.Overlay
  // OnDemand, not the menu's Exclusive: a settings window must not steal the
  // keyboard from the rest of the desktop while it is open.
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

  readonly property color text: Color.popups.text
  readonly property color dim: Qt.darker(Color.popups.text, 1.45)
  readonly property string fontFamily: Style.font.family

  // The directory is a draft while typing; it commits on Enter and re-seeds
  // from the config whenever the window opens, so a service write can't
  // clobber text mid-edit.
  property string dirDraft: ""

  // Which input may edit right now, "" for none. Qt reads the entire clipboard
  // into every editable TextInput on each clipboard change, with no size cap
  // (qquicktextinput.cpp q_canPasteChanged, qwaylanddataoffer.cpp readData), in
  // this shell's process. Inputs therefore stay read-only until focused, so an
  // idle settings window never receives clipboard data.
  property string editTarget: ""

  readonly property bool activeHoursOn: root.service
    ? root.service.config.activeFrom !== "" && root.service.config.activeTo !== ""
      && root.service.config.activeFrom !== root.service.config.activeTo
    : false

  readonly property var screens: root.opened && root.service
    ? root.service.screenNames() : []

  // One shape for the small grey lines under a control: what the setting
  // currently reads, or a note about how it behaves.
  component Caption: Text {
    Layout.fillWidth: true
    textFormat: Text.PlainText
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    wrapMode: Text.WordWrap
  }

  // NumberField's contentItem is an editable TextInput, so it follows the same
  // clipboard rule as the text fields below.
  component GatedNumberField: NumberField {
    id: gated

    property string editKey: ""

    field.editable: root.editTarget === gated.editKey

    Connections {
      target: gated.field
      function onActiveFocusChanged() {
        root.noteFocus(gated.editKey, gated.field.activeFocus)
      }
    }
  }

  // Steppers instead of a typed HH:MM field: one less text input, and no
  // invalid clock to reject.
  component ClockRow: ColumnLayout {
    id: clock

    property string label: ""
    property string editKey: ""
    property int hour: 0
    property int minute: 0
    property bool usable: root.service !== null

    signal picked(int hour, int minute)

    spacing: Style.space(6)

    Caption { text: clock.label }

    RowLayout {
      spacing: Style.space(8)

      GatedNumberField {
        editKey: clock.editKey + "Hour"
        label: "hour"
        from: 0
        to: 23
        stepSize: 1
        value: clock.hour
        foreground: root.text
        accent: Color.accent
        fontFamily: root.fontFamily
        enabled: clock.usable
        onModified: function(value) { clock.picked(value, clock.minute) }
      }

      GatedNumberField {
        editKey: clock.editKey + "Minute"
        label: "minute"
        from: 0
        to: 59
        stepSize: 5
        value: clock.minute
        foreground: root.text
        accent: Color.accent
        fontFamily: root.fontFamily
        enabled: clock.usable
        onModified: function(value) { clock.picked(clock.hour, value) }
      }
    }
  }

  onOpenedChanged: {
    root.editTarget = ""
    if (opened && root.service) {
      root.dirDraft = root.service.config.dir
      // Typing breaks the text binding, so re-seeding the draft alone leaves
      // the last typed value visible after a close and reopen.
      dirField.text = root.dirDraft
    }
    // Qt restores focus to the last focused text input when the window is
    // shown again. Without this, that field keeps focus but never emits
    // activeFocusChanged, so a click cannot open its gate.
    if (opened) card.forceActiveFocus()
  }

  function noteFocus(key, focused) {
    if (focused) root.editTarget = key
    else if (root.editTarget === key) root.editTarget = ""
  }

  function close() { root.opened = false }

  Shortcut {
    sequences: ["Esc"]
    enabled: root.opened
    onActivated: root.close()
  }

  Rectangle {
    anchors.fill: parent
    color: Color.menu.scrim
    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }
  }

  Rectangle {
    id: card

    width: Math.min(Style.space(560), root.width - Style.space(32))
    height: Math.min(root.height - Style.space(48),
      headerRow.implicitHeight + Style.space(28) + settings.implicitHeight + 2)
    anchors.centerIn: parent
    color: Color.popups.background
    radius: Style.cornerRadius
    border.color: Color.popups.border
    border.width: Style.normalBorderWidth

    // Swallows clicks on card padding so the scrim underneath can't close
    // the window when the user clicks inside the card but off a control.
    MouseArea { anchors.fill: parent }

    ColumnLayout {
      id: contentCol
      anchors.fill: parent
      anchors.margins: Style.space(14)
      spacing: Style.space(12)

      RowLayout {
        id: headerRow
        Layout.fillWidth: true
        spacing: Style.space(10)

        Text {
          textFormat: Text.PlainText
          text: "Screenlogs settings"
          color: root.text
          font.family: root.fontFamily
          font.pixelSize: Style.font.title
          font.bold: true
        }

        Item { Layout.fillWidth: true }

        Button {
          iconText: "✕"
          text: ""
          bordered: true
          focusable: true
          foreground: root.text
          accent: Color.accent
          fontFamily: root.fontFamily
          onClicked: root.close()
        }
      }

      Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: settings.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
          id: settings
          width: parent.width
          spacing: Style.space(10)

          PanelSectionHeader {
            Layout.fillWidth: true
            text: "SCHEDULE"
            foreground: root.text
            fontFamily: root.fontFamily
          }

          GatedNumberField {
            Layout.fillWidth: true
            editKey: "periodSec"
            label: "Every (seconds)"
            from: Capture.PERIOD_MIN
            to: Capture.PERIOD_MAX
            stepSize: 5
            value: root.service ? root.service.config.periodSec : Capture.DEFAULTS.periodSec
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onModified: function(value) {
              if (root.service) root.service.saveConfig({ periodSec: value })
            }
          }

          Toggle {
            Layout.fillWidth: true
            label: "Pause while the screen is locked"
            checked: root.service ? root.service.config.pauseWhenLocked : Capture.DEFAULTS.pauseWhenLocked
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onClicked: if (root.service)
              root.service.saveConfig({ pauseWhenLocked: !root.service.config.pauseWhenLocked })
          }

          Toggle {
            Layout.fillWidth: true
            label: "Limit to active hours"
            checked: root.activeHoursOn
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onClicked: {
              if (!root.service) return
              if (root.activeHoursOn) {
                root.service.saveConfig({ activeFrom: "", activeTo: "" })
                return
              }
              var from = root.service.config.activeFrom || "08:00"
              var to = root.service.config.activeTo || "17:00"
              if (from === to) {
                from = "08:00"
                to = "17:00"
              }
              root.service.saveConfig({ activeFrom: from, activeTo: to })
            }
          }

          ClockRow {
            Layout.fillWidth: true
            visible: root.activeHoursOn
            label: "Active from"
            editKey: "activeFrom"
            hour: Capture.clockHour(root.service ? root.service.config.activeFrom : "", 8)
            minute: Capture.clockMinute(root.service ? root.service.config.activeFrom : "", 0)
            onPicked: function(hour, minute) {
              if (!root.service) return
              root.service.saveConfig({ activeFrom: Capture.formatClock(hour, minute) })
            }
          }

          ClockRow {
            Layout.fillWidth: true
            visible: root.activeHoursOn
            label: "Active to"
            editKey: "activeTo"
            hour: Capture.clockHour(root.service ? root.service.config.activeTo : "", 17)
            minute: Capture.clockMinute(root.service ? root.service.config.activeTo : "", 0)
            onPicked: function(hour, minute) {
              if (!root.service) return
              root.service.saveConfig({ activeTo: Capture.formatClock(hour, minute) })
            }
          }

          Caption {
            text: "Blank or equal bounds mean always active. Start later than the end wraps past midnight."
          }

          GatedNumberField {
            Layout.fillWidth: true
            editKey: "idleMinutes"
            label: "Pause after idle (minutes)"
            from: 0
            to: Capture.IDLE_MINUTES_MAX
            stepSize: 5
            value: root.service ? root.service.config.idleMinutes : Capture.DEFAULTS.idleMinutes
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onModified: function(value) {
              if (root.service) root.service.saveConfig({ idleMinutes: value })
            }
          }

          PanelSeparator { Layout.fillWidth: true; foreground: root.text }

          PanelSectionHeader {
            Layout.fillWidth: true
            text: "CAPTURE"
            foreground: root.text
            fontFamily: root.fontFamily
          }

          Caption {
            visible: root.screens.length === 0
            text: "No screens detected."
          }

          Repeater {
            model: root.screens

            delegate: Toggle {
              required property var modelData
              Layout.fillWidth: true
              label: modelData
              description: root.service && root.service.isMonitorSelected(modelData)
                ? "Captured" : "Skipped"
              checked: root.service ? root.service.isMonitorSelected(modelData) : false
              foreground: root.text
              accent: Color.accent
              fontFamily: root.fontFamily
              enabled: root.service !== null
              onClicked: if (root.service) root.service.toggleMonitor(modelData)
            }
          }

          Toggle {
            Layout.fillWidth: true
            label: "Save as JPEG"
            checked: root.service ? root.service.config.format === "jpeg" : false
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onClicked: if (root.service)
              root.service.saveConfig({
                format: root.service.config.format === "jpeg" ? "png" : "jpeg"
              })
          }

          GatedNumberField {
            Layout.fillWidth: true
            visible: root.service && root.service.config.format === "jpeg"
            editKey: "jpegQuality"
            label: "JPEG quality"
            from: Capture.JPEG_QUALITY_MIN
            to: Capture.JPEG_QUALITY_MAX
            stepSize: 5
            value: root.service ? root.service.config.jpegQuality : Capture.DEFAULTS.jpegQuality
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onModified: function(value) {
              if (root.service) root.service.saveConfig({ jpegQuality: value })
            }
          }

          Caption {
            text: "Save directory"
          }
          TextField {
            id: dirField
            Layout.fillWidth: true
            placeholderText: Capture.DEFAULTS.dir
            text: root.dirDraft
            maximumLength: 1024
            // Read-only until focused; see editTarget.
            readOnly: root.editTarget !== "dir"
            onActiveFocusChanged: root.noteFocus("dir", activeFocus)
            foreground: root.text
            accent: Color.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            enabled: root.service !== null
            onAccepted: {
              if (root.service) root.service.saveDir(text)
              focus = false
            }
            Keys.onPressed: function(event) {
              if (event.key === Qt.Key_Escape) {
                text = root.dirDraft
                focus = false
                event.accepted = true
              }
            }
          }

          Caption {
            visible: root.service !== null && root.service.dirNotice !== ""
            text: root.service ? root.service.dirNotice : ""
            color: Color.urgent
          }

          Button {
            Layout.fillWidth: true
            visible: root.service !== null && root.service.dirRealPath !== ""
            iconText: "→"
            text: root.service
              ? "Use " + Capture.collapseHome(root.service.dirRealPath, root.service.home)
              : ""
            bordered: true
            focusable: true
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            onClicked: {
              if (!root.service) return
              root.service.useRealDir()
              root.dirDraft = root.service.config.dir
            }
          }

          PanelSeparator { Layout.fillWidth: true; foreground: root.text }

          PanelSectionHeader {
            Layout.fillWidth: true
            text: "RETENTION"
            foreground: root.text
            fontFamily: root.fontFamily
          }

          GatedNumberField {
            Layout.fillWidth: true
            editKey: "keep"
            label: "Keep recent screenshots"
            from: 0
            to: Capture.KEEP_MAX
            stepSize: 25
            value: root.service ? root.service.config.keep : Capture.DEFAULTS.keep
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onModified: function(value) {
              if (root.service) root.service.saveConfig({ keep: value })
            }
          }

          Caption {
            text: root.service ? Capture.countUsage(root.service.fileCount) : ""
          }

          GatedNumberField {
            Layout.fillWidth: true
            editKey: "keepHours"
            label: "Keep screenshots newer than (hours)"
            from: 0
            to: Capture.KEEP_HOURS_MAX
            stepSize: 1
            value: root.service ? root.service.config.keepHours : Capture.DEFAULTS.keepHours
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onModified: function(value) {
              if (root.service) root.service.saveConfig({ keepHours: value })
            }
          }

          Caption {
            text: root.service
              ? Capture.ageUsage(root.service.oldestSec, root.service.nowMs) : ""
          }

          GatedNumberField {
            Layout.fillWidth: true
            editKey: "maxDiskMb"
            label: "Directory budget (MB)"
            from: 0
            to: Capture.DISK_MB_MAX
            stepSize: 100
            value: root.service ? root.service.config.maxDiskMb : Capture.DEFAULTS.maxDiskMb
            foreground: root.text
            accent: Color.accent
            fontFamily: root.fontFamily
            enabled: root.service !== null
            onModified: function(value) {
              if (root.service) root.service.saveConfig({ maxDiskMb: value })
            }
          }

          Caption {
            // Same over-budget test budgetUsage words it with, so the two
            // cannot disagree about whether the budget is met.
            color: root.service && root.service.config.maxDiskMb > 0
              && root.service.dirMb > root.service.config.maxDiskMb
              ? Color.urgent : root.dim
            text: root.service
              ? Capture.budgetUsage(root.service.dirMb, root.service.config.maxDiskMb) : ""
          }

          Caption {
            text: "0 turns a limit off."
          }
        }
      }
    }
  }
}
