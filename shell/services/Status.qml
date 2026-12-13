pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The three toggles that live outside any Quickshell service: mako's DND
// mode, the Tailscale exit node, and the idle inhibitor. Polled once here;
// every surface binds to the same values.
//
// Exit nodes are discovered, not configured: whatever `tailscale status`
// offers as an exit node shows up, by its machine name. No Tailscale (or not
// logged in) simply means an empty list, and the exit-node UI hides.
Singleton {
    id: status

    property bool dnd: false
    property bool keepAwake: false

    // [{ id, name, ip, online, active }], sorted by name.
    property var exitNodes: []
    property bool exitBusy: false
    property string lastExitNode: ""
    readonly property var exitNode: exitNodes.find(function(n) { return n.active; }) || null
    readonly property bool vpn: exitNode !== null

    function refresh() {
        if (!dndProc.running)
            dndProc.running = true;
        if (!tsProc.running)
            tsProc.running = true;
    }

    function toggleDnd() {
        dnd = !dnd;
        Quickshell.execDetached(["sh", "-c", dnd ? "makoctl mode -a dnd" : "makoctl mode -r dnd"]);
        settle.restart();
    }

    // Route through `node` (one of exitNodes), or straight out with null.
    function useExitNode(node) {
        if (exitBusy)
            return;
        exitBusy = true;
        exitSet.command = node
            ? ["tailscale", "set", "--exit-node=" + node.ip, "--exit-node-allow-lan-access=false"]
            : ["tailscale", "set", "--exit-node="];
        exitSet.running = true;
    }

    // The quick toggle (bar, sidebar): off if on, else the last one used,
    // else the first that is online.
    function toggleExitNode() {
        if (exitNode) {
            useExitNode(null);
            return;
        }
        var pick = exitNodes.find(function(n) { return n.id === lastExitNode && n.online; })
            || exitNodes.find(function(n) { return n.online; })
            || null;
        if (pick)
            useExitNode(pick);
    }

    function parseTailscale(text) {
        var d;
        try {
            d = JSON.parse(text);
        } catch (e) {
            return [];
        }
        if (!d || d.BackendState !== "Running" || !d.Peer)
            return [];
        var list = [];
        Object.keys(d.Peer).forEach(function(k) {
            var p = d.Peer[k];
            if (!p || !p.ExitNodeOption)
                return;
            var dns = String(p.DNSName || "").split(".")[0];
            list.push({
                id: String(p.ID || k),
                name: dns || String(p.HostName || "exit node"),
                ip: (p.TailscaleIPs || [])[0] || "",
                online: p.Online === true,
                active: p.ExitNode === true
            });
        });
        list.sort(function(a, b) { return a.name.localeCompare(b.name); });
        return list;
    }

    function toggleKeepAwake() {
        keepAwake = !keepAwake;
    }

    // shell.qml holds a Wayland idle-inhibit; this adds a logind inhibitor
    // too, which hypridle honours (ignore_dbus_inhibit = false) and which
    // `systemd-inhibit --list` shows, so the state is checkable.
    Process {
        running: status.keepAwake
        command: ["systemd-inhibit", "--what=idle", "--who=cornice", "--why=Keep awake toggled on the bar", "--mode=block", "sleep", "infinity"]
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: status.refresh()
    }

    Timer {
        id: settle
        interval: 400
        onTriggered: status.refresh()
    }

    Process {
        id: dndProc
        command: ["sh", "-c", "makoctl mode 2>/dev/null | grep -qx dnd && printf 1 || printf 0"]
        stdout: StdioCollector {
            onStreamFinished: status.dnd = this.text.trim() === "1"
        }
    }

    Process {
        id: tsProc
        command: ["sh", "-c", "tailscale status --json 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                var list = status.parseTailscale(this.text);
                var active = list.find(function(n) { return n.active; });
                if (active)
                    status.lastExitNode = active.id;
                status.exitNodes = list;
            }
        }
    }

    Process {
        id: exitSet
        onExited: {
            status.exitBusy = false;
            status.refresh();
        }
    }
}
