import QtQuick
import QtQuick.Layouts

// The compact default-device menu: outputs for the speaker, inputs for the
// microphone. The current default leads the list and names its state rather
// than taking a click; selecting another device dismisses the menu.
DesktopPopup {
    id: popup

    property bool sinks: true
    readonly property var devices: sinks ? Audio.outputs : Audio.inputs
    readonly property var ordered: {
        const current = popup.devices.filter(device => device.active);
        return current.concat(popup.devices.filter(device => !device.active));
    }

    widthKey: "audioDevices"
    compact: true
    gap: Tokens.spacing.small / 2

    PopupAction {
        visible: popup.devices.length === 0
        enabled: false
        text: "No devices available"
    }

    Repeater {
        model: popup.ordered

        ListRow {
            id: row
            required property var modelData

            text: row.modelData.label
            connected: row.modelData.active
            enabled: !row.modelData.unavailable
            stateLabel: "Default"
            onTriggered: {
                Audio.setDefault(row.modelData.node, popup.sinks);
                Desktop.closeAll();
            }

            Tip {
                target: row
                text: row.modelData.label
                hovered: hover.hovered
            }
            HoverHandler {
                id: hover
            }
        }
    }
}
