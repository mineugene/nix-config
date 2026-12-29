import QtQuick
import QtQuick.Layouts

// Common compositor binds, limited to the ones worth reaching for without
// looking them up. Two columns keep the list short enough to read at a glance.
DesktopPopup {
    name: "keybindings"
    side: "center"
    vertical: "center"
    gap: Tokens.spacing.normal

    component KeyRow: RowLayout {
        required property string keys
        required property string action

        Layout.fillWidth: true
        spacing: Tokens.spacing.normal

        PopupText {
            Layout.preferredWidth: Tokens.fontSize * 12
            text: parent.keys
            font.family: Tokens.monoFamily
            elide: Text.ElideRight
        }
        PopupText {
            Layout.fillWidth: true
            text: parent.action
            elide: Text.ElideRight
        }
    }

    PopupTitle {
        text: "Keybindings"
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        spacing: Tokens.spacing.normal

        ColumnLayout {
            Layout.fillWidth: true
            // A group keeps its own height, so the two columns both begin at the
            // top rather than centring against the taller one.
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spacing.small

            PopupSection {
                title: "Windows"
                divider: false
                KeyRow {
                    keys: "Super + F"
                    action: "Toggle fullscreen"
                }
                KeyRow {
                    keys: "Super + Space"
                    action: "Toggle floating"
                }
                KeyRow {
                    keys: "Super + Q"
                    action: "Close popup or window"
                }
                KeyRow {
                    keys: "Super + drag"
                    action: "Move a floating window"
                }
                KeyRow {
                    keys: "Super + right-drag"
                    action: "Resize a window"
                }
            }

            PopupSection {
                title: "Focus and layout"
                KeyRow {
                    keys: "Super + arrows"
                    action: "Focus window in direction"
                }
                KeyRow {
                    keys: "Super + Tab"
                    action: "Focus the previous window"
                }
                KeyRow {
                    keys: "Super + Shift + arrows"
                    action: "Move window through layout"
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spacing.small

            PopupSection {
                title: "Workspaces"
                divider: false
                KeyRow {
                    keys: "Super + 1 … 9"
                    action: "Switch to workspace"
                }
                KeyRow {
                    keys: "Super + Shift + 1 … 9"
                    action: "Move window to workspace"
                }
                KeyRow {
                    keys: "Super + W"
                    action: "Create next workspace"
                }
                KeyRow {
                    keys: "Super + Shift + W"
                    action: "Close workspace"
                }
            }

            PopupSection {
                title: "Applications"
                KeyRow {
                    keys: "Super + Return"
                    action: "Open a terminal"
                }
                KeyRow {
                    keys: "Super + B"
                    action: "Open the browser"
                }
                KeyRow {
                    keys: "Super + D"
                    action: "Application launcher"
                }
                KeyRow {
                    keys: "Super + T"
                    action: "Open top"
                }
                KeyRow {
                    keys: "Super + /"
                    action: "Show keybindings"
                }
                KeyRow {
                    keys: "Super + V"
                    action: "Clipboard history"
                }
                KeyRow {
                    keys: "Super + M"
                    action: "Power menu"
                }
                KeyRow {
                    keys: "Super + L"
                    action: "Lock session"
                }
                KeyRow {
                    keys: "Print"
                    action: "Screenshot a region"
                }
            }
        }
    }
}
