import QtQuick
import qs
import qs.services

// One tray item: its icon, left click activates, middle click is the
// secondary action, right click (or any click on menu-only items) opens its
// menu. Used in the bar and in the tray overflow.
Rectangle {
    id: slot

    required property var item
    required property string monitor

    signal used()

    width: Math.round(24 * Theme.s)
    height: Math.round(24 * Theme.s)
    radius: Math.round(6 * Theme.s)
    color: area.containsMouse || (Panels.trayMenu !== null && Panels.trayMenu === slot.item.menu) ? Theme.hover : "transparent"
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    Image {
        id: icon
        anchors.centerIn: parent
        width: Math.round(15 * Theme.s)
        height: width
        source: slot.item.icon || ""
        sourceSize.width: 32
        sourceSize.height: 32
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
        visible: status === Image.Ready
    }

    Text {
        anchors.centerIn: parent
        visible: !icon.visible
        text: "•"
        color: Theme.accent
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        function openMenu() {
            if (!slot.item.hasMenu)
                return;
            var p = slot.mapToItem(null, slot.width / 2, 0);
            Panels.openTrayMenu(slot.monitor, slot.item.menu, p.x, slot.item);
        }

        onClicked: function(mouse) {
            var item = slot.item;
            if (mouse.button === Qt.RightButton || item.onlyMenu) {
                openMenu();
                return;
            }
            if (mouse.button === Qt.MiddleButton)
                item.secondaryActivate();
            else
                item.activate();
            slot.used();
        }
        onWheel: function(w) { slot.item.scroll(w.angleDelta.y, false); }
    }
}
