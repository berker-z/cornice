import QtQuick
import qs
import qs.services
import qs.components

// Tray icons in the bar, then a chevron that opens the items hidden in
// Settings (see TrayItems for the split).
Row {
    id: tray

    required property string monitor

    anchors.verticalCenter: parent.verticalCenter
    spacing: Math.round(2 * Theme.s)
    visible: TrayItems.all.length > 0

    Repeater {
        model: TrayItems.inBar

        TrayIcon {
            required property var modelData
            item: modelData
            monitor: tray.monitor
        }
    }

    Button {
        id: chevron
        visible: TrayItems.overflow.length > 0
        anchors.verticalCenter: parent.verticalCenter
        icon: "󰅀"
        flat: true
        iconSize: Math.round(13 * Theme.s)
        size: Math.round(24 * Theme.s)
        active: Panels.popover === "trayoverflow" && Panels.monitor === tray.monitor
        onClicked: {
            var p = chevron.mapToItem(null, chevron.width / 2, 0);
            Panels.togglePopover(tray.monitor, "trayoverflow", p.x);
        }
    }
}
