pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

// Bluetooth for the connectivity popover, the sidebar toggle and the sound
// popover's output list. `useForAudio(d)` is the one-click path: power the
// adapter if needed, connect, and make the device's sink the default output
// as soon as PipeWire creates it.
Singleton {
    id: bt

    readonly property var adapter: (typeof Bluetooth !== "undefined" && Bluetooth) ? Bluetooth.defaultAdapter : null
    readonly property bool powered: adapter !== null && adapter.enabled
    readonly property bool scanning: powered && adapter.discovering

    readonly property var all: (typeof Bluetooth !== "undefined" && Bluetooth && Bluetooth.devices) ? Bluetooth.devices.values : []
    readonly property int connectedCount: all.filter(function(d) { return d && d.connected; }).length

    // Connected first, then paired, then named, then the rest; six at most.
    readonly property var devices: {
        var list = all.slice();
        function rank(d) {
            if (!d) return 4;
            if (d.connected) return 0;
            if (d.paired) return 1;
            if ((d.deviceName || d.name || "").length > 0) return 2;
            return 3;
        }
        list.sort(function(a, b) {
            var r = rank(a) - rank(b);
            if (r !== 0) return r;
            return name(a).localeCompare(name(b));
        });
        return list.slice(0, 6);
    }

    // Paired headphones, headsets and speakers: what the sound popover offers.
    readonly property var audioDevices: all.filter(function(d) {
        return d && d.paired && String(d.icon || "").indexOf("audio-") === 0;
    })

    // Address of the device we are connecting for audio, until its sink shows
    // up (then it becomes the default) or the attempt times out.
    property string pendingAudio: ""
    property string pendingConnect: ""

    readonly property var pendingSink: pendingAudio.length > 0 ? sinkFor(pendingAudio) : null

    onPendingSinkChanged: {
        if (pendingSink) {
            Pipewire.preferredDefaultAudioSink = pendingSink;
            pendingAudio = "";
            giveUp.stop();
        }
    }

    // Connecting right after powering the adapter on fails, so wait for it.
    onPoweredChanged: {
        if (powered && pendingConnect.length > 0) {
            var d = byAddress(pendingConnect);
            pendingConnect = "";
            if (d && !d.connected)
                d.connect();
        }
    }

    Timer {
        id: giveUp
        interval: 20000
        onTriggered: {
            bt.pendingAudio = "";
            bt.pendingConnect = "";
        }
    }

    function name(d) {
        return d ? String(d.deviceName || d.name || d.address || "Unknown device") : "";
    }

    function busy(d) {
        return d !== null && d !== undefined && (d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting || d.pairing);
    }

    function batteryPct(d) {
        if (!d || !d.batteryAvailable)
            return -1;
        var b = d.battery <= 1 ? d.battery * 100 : d.battery;
        return b > 0 ? Math.round(b) : -1;
    }

    function status(d) {
        if (!d)
            return "";
        if (d.pairing)
            return "Pairing…";
        if (d.state === BluetoothDeviceState.Connecting)
            return "Connecting…";
        if (d.state === BluetoothDeviceState.Disconnecting)
            return "Disconnecting…";
        var parts = [d.connected ? "Connected" : (d.paired ? "Paired" : "Not paired")];
        var b = batteryPct(d);
        if (d.connected && b >= 0)
            parts.push(b + "%");
        return parts.join(" · ");
    }

    function byAddress(addr) {
        for (var i = 0; i < all.length; i++)
            if (all[i] && all[i].address === addr)
                return all[i];
        return null;
    }

    // BlueZ sinks are named bluez_output.<address>[.<n>].
    function sinkFor(addr) {
        var nodes = Pipewire.nodes.values || [];
        var a = String(addr).toLowerCase();
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n && n.isSink && !n.isStream && String(n.name || "").toLowerCase().indexOf("bluez_output." + a) === 0)
                return n;
        }
        return null;
    }

    function toggle() {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }

    function toggleScan() {
        if (!powered)
            return;
        adapter.discovering = !adapter.discovering;
        if (adapter.discovering)
            scanStop.restart();
        else
            scanStop.stop();
    }

    Timer {
        id: scanStop
        interval: 25000
        onTriggered: if (bt.adapter) bt.adapter.discovering = false
    }

    // The row/button action in the connectivity popover.
    function activate(d) {
        if (!d || busy(d))
            return;
        if (d.connected)
            d.disconnect();
        else if (d.paired)
            d.connect();
        else
            d.pair();
    }

    // The sound popover's action: connect if needed, then route audio to it.
    function useForAudio(d) {
        if (!d || busy(d))
            return;
        var sink = sinkFor(d.address);
        if (d.connected && sink) {
            Pipewire.preferredDefaultAudioSink = sink;
            return;
        }
        pendingAudio = d.address;
        giveUp.restart();
        if (d.connected)
            return;
        if (!powered) {
            pendingConnect = d.address;
            adapter.enabled = true;
        } else {
            d.connect();
        }
    }
}
