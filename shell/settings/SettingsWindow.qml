import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.components

// Cornice settings: sections on the left, the chosen one on the right.
// Everything here is per machine and lives in settings.json (see Settings).
Rectangle {
    id: win

    property real maxHeight: 0

    readonly property var sections: [
        { key: "tray", title: "Tray", icon: "󰀻" }
    ]

    implicitWidth: Math.round(720 * Theme.s)
    implicitHeight: Math.min(maxHeight > 0 ? maxHeight : 1e9, Math.round(480 * Theme.s))
    radius: Theme.popoverRadius
    color: Theme.surface
    border.width: 1
    border.color: Theme.border
    clip: true

    // Swallow clicks so they never reach the click-outside layer below.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: function(w) { w.accepted = true; }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ---- section list ---------------------------------------------------
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: Math.round(180 * Theme.s)
            color: Theme.shell
            radius: Theme.popoverRadius

            // Square off the right edge where it meets the content pane.
            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                width: parent.radius
                color: parent.color
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.pad
                spacing: Math.round(2 * Theme.s)

                Text {
                    Layout.bottomMargin: Math.round(8 * Theme.s)
                    text: "Settings"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontLarge
                    font.weight: Font.DemiBold
                }

                Repeater {
                    model: win.sections

                    ListRow {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Math.round(34 * Theme.s)
                        icon: modelData.icon
                        title: modelData.title
                        selected: Settings.section === modelData.key
                        onClicked: Settings.section = modelData.key
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }

        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            color: Theme.border
        }

        // ---- section content ------------------------------------------------
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: Theme.pad
            contentHeight: page.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Loader {
                id: page
                width: parent.width
                sourceComponent: Settings.section === "tray" ? trayPage : null
            }
        }
    }

    Component {
        id: trayPage
        TraySettings {}
    }

    Button {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Math.round(8 * Theme.s)
        icon: "󰅖"
        flat: true
        onClicked: Panels.closeAll()
    }
}
