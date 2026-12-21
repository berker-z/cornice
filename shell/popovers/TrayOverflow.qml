import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.components

// The tray items hidden from the bar, as a row of icons that work like the
// bar's own. A link at the bottom opens the tray settings.
Popover {
    id: pop

    required property string monitor

    implicitWidth: Math.max(Math.round(180 * Theme.s), icons.implicitWidth + Theme.pad * 2)

    Row {
        id: icons
        Layout.alignment: Qt.AlignHCenter
        spacing: Math.round(2 * Theme.s)

        Repeater {
            model: TrayItems.overflow

            TrayIcon {
                required property var modelData
                item: modelData
                monitor: pop.monitor
                onUsed: Panels.closeAll()
            }
        }
    }

    Button {
        Layout.fillWidth: true
        icon: "󰒓"
        label: "Tray settings"
        flat: true
        labelSize: Theme.fontSmall
        onClicked: Settings.open(pop.monitor, "tray")
    }
}
