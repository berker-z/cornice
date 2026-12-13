import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs
import qs.services
import qs.components

// Where sound goes. Every PipeWire output is a row (click = make it the
// default), and paired Bluetooth headphones/speakers that are not connected
// get a row too: one click connects them and switches the output over.
ColumnLayout {
    id: outs

    spacing: Math.round(2 * Theme.s)

    readonly property var sinks: (Pipewire.nodes.values || []).filter(function(n) {
        return n && n.isSink && !n.isStream && n.audio !== null;
    })

    // Paired audio devices that have no sink yet (off, or still connecting).
    readonly property var offline: Bt.audioDevices.filter(function(d) {
        return Bt.sinkFor(d.address) === null;
    })

    function sinkLabel(n) {
        return String(n.description || n.nickname || n.name || "Output");
    }

    function btFor(n) {
        var name = String(n.name || "");
        if (name.indexOf("bluez_output.") !== 0)
            return null;
        var list = Bt.all;
        for (var i = 0; i < list.length; i++)
            if (list[i] && name.toLowerCase().indexOf("bluez_output." + String(list[i].address).toLowerCase()) === 0)
                return list[i];
        return null;
    }

    Text {
        Layout.fillWidth: true
        Layout.bottomMargin: Math.round(2 * Theme.s)
        text: "Output"
        color: Theme.fgMuted
        font.family: Theme.font
        font.pixelSize: Theme.fontSmall
    }

    Repeater {
        model: outs.sinks

        ListRow {
            id: sinkRow

            required property var modelData
            readonly property var dev: outs.btFor(modelData)

            Layout.fillWidth: true
            icon: dev ? "󰋋" : "󰓃"
            title: dev ? Bt.name(dev) : outs.sinkLabel(modelData)
            subtitle: dev ? Bt.status(dev) : ""
            selected: Pipewire.defaultAudioSink === modelData
            onClicked: Pipewire.preferredDefaultAudioSink = sinkRow.modelData

            Button {
                visible: sinkRow.dev !== null
                anchors.verticalCenter: parent.verticalCenter
                size: Math.round(26 * Theme.s)
                labelSize: Theme.fontSmall
                enabled: sinkRow.dev !== null && !Bt.busy(sinkRow.dev)
                label: "Disconnect"
                onClicked: if (sinkRow.dev) sinkRow.dev.disconnect()
            }
        }
    }

    Repeater {
        model: outs.offline

        ListRow {
            id: btRow

            required property var modelData
            readonly property bool busy: Bt.busy(modelData) || Bt.pendingAudio === modelData.address

            Layout.fillWidth: true
            icon: "󰋋"
            title: Bt.name(modelData)
            subtitle: busy ? "Connecting…" : !Bt.powered ? "Bluetooth off" : "Not connected"
            onClicked: Bt.useForAudio(btRow.modelData)

            Button {
                anchors.verticalCenter: parent.verticalCenter
                size: Math.round(26 * Theme.s)
                labelSize: Theme.fontSmall
                enabled: !btRow.busy
                active: !btRow.busy
                label: btRow.busy ? "…" : "Connect"
                onClicked: Bt.useForAudio(btRow.modelData)
            }
        }
    }
}
