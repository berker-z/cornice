import QtQuick
import Quickshell.Hyprland
import qs

// Numbered chips. 1–5 are always shown; anything beyond that appears only
// while it exists. Active is filled, occupied is outlined, empty is dim.
// Urgent (a window there asked for attention: a link opened in the browser
// on another workspace, a terminal bell) pulses orange a few times and then
// stays orange until you visit it. Hyprland clears the flag on focus.
Row {
    id: strip

    required property string monitor

    readonly property var monitorObj: {
        var mons = Hyprland.monitors.values || [];
        for (var i = 0; i < mons.length; i++)
            if (mons[i].name === monitor)
                return mons[i];
        return null;
    }
    readonly property int activeId: monitorObj && monitorObj.activeWorkspace ? monitorObj.activeWorkspace.id : -1

    readonly property var entries: {
        var seen = {};
        var urgent = {};
        var out = [];
        var all = Hyprland.workspaces.values || [];
        for (var i = 0; i < all.length; i++) {
            var ws = all[i];
            if (!ws || ws.id <= 0)
                continue;
            seen[ws.id] = ws.toplevels ? ws.toplevels.values.length > 0 : true;
            urgent[ws.id] = ws.urgent === true;
        }
        for (var n = 1; n <= 5; n++)
            out.push({ id: n, occupied: !!seen[n], urgent: !!urgent[n] });
        var extra = Object.keys(seen).map(Number).filter(function(k) { return k > 5; }).sort(function(a, b) { return a - b; });
        for (var e = 0; e < extra.length; e++)
            out.push({ id: extra[e], occupied: true, urgent: !!urgent[extra[e]] });
        return out;
    }

    anchors.verticalCenter: parent.verticalCenter
    spacing: Math.round(3 * Theme.s)

    Repeater {
        model: strip.entries

        Rectangle {
            id: chip

            required property var modelData

            readonly property bool active: modelData.id === strip.activeId
            readonly property bool occupied: modelData.occupied
            readonly property bool urgent: modelData.urgent && !active

            width: Math.round(20 * Theme.s)
            height: Math.round(20 * Theme.s)
            radius: Math.round(5 * Theme.s)
            color: active ? Theme.accent : (area.containsMouse ? Theme.hover : "transparent")
            border.width: !active && occupied ? 1 : 0
            border.color: Theme.alpha(Theme.fgMuted, 0.5)

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }

            // Attention layer: under the number, over the chip's own fill.
            Rectangle {
                id: attention
                anchors.fill: parent
                radius: parent.radius
                color: Theme.orange
                opacity: 0
                visible: opacity > 0

                SequentialAnimation {
                    id: pulse
                    running: chip.urgent
                    loops: 1

                    NumberAnimation { target: attention; property: "opacity"; to: 1; duration: 140 }
                    SequentialAnimation {
                        loops: 3
                        NumberAnimation { target: attention; property: "opacity"; to: 0.3; duration: 320; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: attention; property: "opacity"; to: 1; duration: 320; easing.type: Easing.InOutQuad }
                    }
                    NumberAnimation { target: attention; property: "opacity"; to: 0.85; duration: 200 }
                }
            }

            Connections {
                target: chip
                function onUrgentChanged() {
                    if (!chip.urgent) {
                        pulse.stop();
                        attention.opacity = 0;
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: parent.modelData.id
                color: parent.active || parent.urgent ? Theme.shell : (parent.occupied ? Theme.fg : Theme.alpha(Theme.fgMuted, 0.5))
                font.family: Theme.font
                font.pixelSize: Theme.fontSmall
                font.weight: parent.active ? Font.Bold : Font.DemiBold
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + parent.modelData.id + " })")
            }
        }
    }
}
