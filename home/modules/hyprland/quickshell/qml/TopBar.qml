import QtQuick
import Quickshell
import Quickshell.Wayland

Variants {
    // A mapped layer surface does not survive its output disappearing in
    // Quickshell; a fresh panel per screen keeps the bar recoverable.
    model: Desktop.screen ? [ Desktop.screen ] : []

    delegate: PanelWindow {
        id: bar
        required property var modelData
        screen: modelData
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Tokens.barHeight
        // Tiled windows meet the bar directly, so the bar reserves only its height.
        exclusiveZone: Tokens.barHeight
        color: Tokens.c.barBackground
        WlrLayershell.namespace: "shell-bar"

        // Empty canvas dismisses an open popup. It sits beneath the controls, so a
        // click on a control opens its popup instead of reaching this area.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: Desktop.closeAll()
        }

        // Controls sit above the canvas and take its hover, so the pointer hands
        // itself to the collapse in a passive handler that stays out of their way.
        HoverHandler {
            id: pointer

            onHoveredChanged: Bar.hovered = hovered
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: Tokens.spacing.small
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.spacing.small

            ModMenu {
                icon: "\u{F44E}"
                popup: "menu"
                tip: "Open desktop menu"
            }
            ModWorkspaces {}
            ModWindow {}
        }

        ModClock {
            anchors.centerIn: parent
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: Tokens.spacing.small
            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.spacing.small

            // The ring meters are the one cluster a quiet bar hides rather than
            // mutes: they report readings, not state, and their helper polls.
            Slot {
                open: Bar.shown

                ModHardware {}
            }
            // The status controls take an island's inner gap so they still read as
            // one cluster; the gaps at the cluster's edges stay at the bar's step.
            Row {
                spacing: Tokens.spacing.small / 4

                ModWifi {}
                ModBluetooth {}
                ModEthernet {}
                ModAudio {
                    sinks: true
                }
                ModAudio {
                    sinks: false
                }
                ModBattery {}
            }
            ModNotifications {}
            ModMenu {
                icon: "\u{F007}"
                popup: "profile"
                tip: Tokens.username + " · power menu"
            }
        }
    }
}
