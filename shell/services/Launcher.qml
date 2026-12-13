pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs

// Everything the launcher searches and does. Three kinds of result:
//   app     – .desktop entries; if the app already has a window, Enter
//             switches to it instead of starting a second copy
//   window  – open windows, for apps with more than one (browser windows…)
//   command – cornice's own actions (DnD, power profile, headphones, theme,
//             lock/suspend/…) plus a calculator for "= 2*3" style input
// Scoring is a small fuzzy matcher (exact > prefix > word start > initials >
// substring > subsequence) plus a frecency boost from launch history, which
// is kept in $XDG_STATE_HOME/cornice/launcher.json.
Singleton {
    id: launcher

    readonly property int maxResults: 40

    // ---- history (frecency) -------------------------------------------------

    property var history: ({})

    FileView {
        id: historyFile
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/cornice/launcher.json"
        printErrors: false
        onLoaded: {
            try {
                var h = JSON.parse(text());
                launcher.history = (h && typeof h === "object") ? h : {};
            } catch (e) {
                launcher.history = {};
            }
        }
    }

    function remember(key) {
        var h = Object.assign({}, history);
        var e = h[key] || { count: 0, last: 0 };
        h[key] = { count: e.count + 1, last: Date.now() };
        history = h;
        historyFile.setText(JSON.stringify(h));
    }

    function frecency(key) {
        var e = history[key];
        if (!e)
            return 0;
        var days = (Date.now() - e.last) / 86400000;
        var recency = days < 1 ? 60 : days < 7 ? 30 : days < 30 ? 10 : 0;
        return Math.min(140, 45 * Math.log(1 + e.count)) + recency;
    }

    // ---- matching -----------------------------------------------------------

    // Returns { score, hits } where hits are matched character indices in
    // `text`, or null. `q` is already lower-case and trimmed. `strict` (for
    // keywords and descriptions) allows only word/substring matches; the
    // looser initials and subsequence matching are for names, where they
    // help ("vsc", "lbrw") instead of dragging in noise.
    function match(q, text, strict) {
        if (!text)
            return null;
        var t = String(text);
        var l = t.toLowerCase();
        if (q.length === 0)
            return { score: 0, hits: [] };

        function range(from, n) {
            var r = [];
            for (var i = 0; i < n; i++)
                r.push(from + i);
            return r;
        }

        if (l === q)
            return { score: 1000, hits: range(0, q.length) };
        if (l.indexOf(q) === 0)
            return { score: 900 - Math.min(100, l.length - q.length), hits: range(0, q.length) };

        // Start of a later word ("code" in "Visual Studio Code").
        var re = /[\s\-_.\/]+/g;
        var m;
        while ((m = re.exec(l)) !== null) {
            var at = m.index + m[0].length;
            if (l.substr(at, q.length) === q)
                return { score: 760 - at, hits: range(at, q.length) };
        }

        var sub = l.indexOf(q);
        if (strict)
            return sub > 0 && q.length >= 3 ? { score: 520 - Math.min(100, sub), hits: range(sub, q.length) } : null;

        // Initials ("vsc" → Visual Studio Code).
        var starts = [0];
        var re2 = /[\s\-_.\/]+(.)/g;
        while ((m = re2.exec(l)) !== null)
            starts.push(m.index + m[0].length - 1);
        if (q.length >= 2 && q.length <= starts.length) {
            var ok = true;
            for (var k = 0; k < q.length; k++)
                if (l[starts[k]] !== q[k]) { ok = false; break; }
            if (ok)
                return { score: 700, hits: starts.slice(0, q.length) };
        }

        if (sub > 0)
            return { score: 600 - Math.min(100, sub), hits: range(sub, q.length) };

        // Subsequence: every query char in order, rewarding runs. The first
        // char has to start a word, so "fire" finds Firefox, not LibreOffice.
        if (q.length < 2)
            return null;
        var first = -1;
        for (var s0 = 0; s0 < starts.length; s0++)
            if (l[starts[s0]] === q[0]) { first = starts[s0]; break; }
        if (first < 0)
            return null;
        var hits = [first];
        var pos = first + 1;
        var score = 400;
        for (var i = 1; i < q.length; i++) {
            var found = l.indexOf(q[i], pos);
            if (found < 0)
                return null;
            var gap = found - hits[hits.length - 1] - 1;
            score -= gap === 0 ? 0 : Math.min(30, 4 + gap * 2);
            hits.push(found);
            pos = found + 1;
        }
        return score > 150 ? { score: score, hits: hits } : null;
    }

    // Best match over [text, weight, strict] fields; hits only for field 0.
    function best(q, fields) {
        var top = null;
        for (var i = 0; i < fields.length; i++) {
            var f = fields[i];
            if (!f[0])
                continue;
            var r = match(q, f[0], f[2] === true);
            if (!r)
                continue;
            var s = r.score * f[1];
            if (!top || s > top.score)
                top = { score: s, hits: i === 0 ? r.hits : [] };
        }
        return top;
    }

    // ---- sources ------------------------------------------------------------

    readonly property var apps: (DesktopEntries.applications.values || []).filter(function(e) {
        return e && !e.noDisplay;
    })

    readonly property var windows: (Hyprland.toplevels.values || []).filter(function(t) {
        return t && t.lastIpcObject && t.lastIpcObject.class;
    })

    function classOf(t) {
        return String((t.lastIpcObject && t.lastIpcObject.class) || "");
    }

    // Windows grouped by the desktop entry that owns them (Quickshell's own
    // class → entry heuristic), most recently focused first.
    function windowGroups() {
        var groups = {};
        var list = windows.slice().sort(function(a, b) {
            var fa = (a.lastIpcObject && a.lastIpcObject.focusHistoryID !== undefined) ? a.lastIpcObject.focusHistoryID : 1e9;
            var fb = (b.lastIpcObject && b.lastIpcObject.focusHistoryID !== undefined) ? b.lastIpcObject.focusHistoryID : 1e9;
            return fa - fb;
        });
        for (var i = 0; i < list.length; i++) {
            var owner = DesktopEntries.heuristicLookup(classOf(list[i]));
            var id = owner ? String(owner.id) : "class:" + classOf(list[i]);
            (groups[id] = groups[id] || []).push(list[i]);
        }
        return groups;
    }

    function iconFor(t) {
        var e = DesktopEntries.heuristicLookup(classOf(t));
        return e ? String(e.icon || "") : classOf(t).toLowerCase();
    }

    function workspaceOf(t) {
        return t.workspace ? String(t.workspace.name) : "";
    }

    function focusWindow(t) {
        if (t && t.wayland)
            t.wayland.activate();
    }

    function shell(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    // Built per search so state text ("On"/"Off") and availability are live.
    function commands() {
        var c = [];
        function add(key, title, subtitle, glyph, keywords, run, opts) {
            c.push(Object.assign({ key: "cmd:" + key, title: title, subtitle: subtitle, glyph: glyph, keywords: keywords, run: run }, opts || {}));
        }

        add("dnd", "Do Not Disturb", Status.dnd ? "On · turn off" : "Off · turn on", Status.dnd ? "󰂛" : "󰂚", "dnd notifications silence quiet focus", function() { Status.toggleDnd(); });
        add("awake", "Keep Awake", Status.keepAwake ? "On · turn off" : "Off · turn on", "󰅶", "caffeine inhibit idle sleep screen", function() { Status.toggleKeepAwake(); });
        Status.exitNodes.forEach(function(n) {
            if (!n.online && !n.active)
                return;
            add("exit:" + n.id, n.active ? "Stop Exit Node " + n.name : "Use Exit Node " + n.name,
                n.active ? "Tailscale · routing all traffic through it" : "Tailscale · route all traffic through " + n.name,
                "󰦝", "vpn tailscale exit node route " + n.name, function() { Status.useExitNode(n.active ? null : n); });
        });
        add("wifi", "Wi-Fi", Wifi.enabled ? "On · turn off" : "Off · turn on", Wifi.icon, "wifi wireless network internet", function() { Wifi.toggle(); });
        if (Bt.adapter)
            add("bt", "Bluetooth", Bt.powered ? "On · turn off" : "Off · turn on", Bt.powered ? "󰂯" : "󰂲", "bluetooth bt", function() { Bt.toggle(); });
        var audioDevs = Bt.audioDevices;
        for (var i = 0; i < audioDevs.length; i++) {
            (function(d) {
                add("bt-audio:" + d.address, (d.connected ? "Disconnect " : "Connect ") + Bt.name(d),
                    d.connected ? "Bluetooth audio · connected" : "Bluetooth audio · connect and switch output",
                    "󰋋", "headphones headset speaker bluetooth audio connect " + Bt.name(d),
                    function() { if (d.connected) d.disconnect(); else Bt.useForAudio(d); });
            })(audioDevs[i]);
        }
        add("mute", Audio.muted ? "Unmute" : "Mute", "Output · " + Audio.sinkName, Audio.muted ? "󰕾" : "󰝟", "mute unmute sound volume audio silence", function() { Audio.toggleMute(); });

        if (PowerProfile.present) {
            [["quiet", "Quiet", "󰌪"], ["balanced", "Balanced", "󰾅"], ["performance", "Turbo", "󰓅"]].forEach(function(p) {
                var current = PowerProfile.profile === p[0];
                add("profile:" + p[0], "Power Profile: " + p[1], current ? "Current profile" : "Switch power profile", p[2], "power profile performance fan " + p[0] + " " + p[1], function() { PowerProfile.set(p[0]); }, { current: current });
            });
        }

        Theme.options.forEach(function(o) {
            var current = Theme.name === o.id;
            add("theme:" + o.id, "Theme: " + o.label, current ? "Current theme" : "Switch the shell theme", "󰏘", "theme colors colours palette appearance " + o.label, function() { Theme.set(o.id); }, { current: current });
        });

        add("clipboard", "Clipboard History", "Search copied text and images", "󰅌", "clipboard paste history copy", function(mon) { launcher.openSurface(mon, "clipboard"); });
        add("calendar", "Calendar", "Open the calendar", "󰃭", "calendar date month", function(mon) { launcher.openSurface(mon, "calendar"); });
        add("sidebar", "Control Center", "Toggles, sliders, notifications", "󰒓", "control center sidebar settings quick", function(mon) { Panels.toggleSidebar(mon); });

        add("lock", "Lock Screen", "Lock this session", "󰌾", "lock screen hyprlock", function() { launcher.shell("hyprlock"); });
        add("suspend", "Suspend", "Sleep the machine", "󰒲", "suspend sleep", function() { launcher.shell("systemctl suspend"); });
        add("logout", "Log Out", "End this session", "󰗽", "logout log out exit session", function() { launcher.shell("loginctl kill-session \"$XDG_SESSION_ID\""); });
        add("reboot", "Reboot", "Restart the machine", "󰜉", "reboot restart", function() { launcher.shell("systemctl reboot"); }, { danger: true });
        add("poweroff", "Shut Down", "Power off the machine", "⏻", "shutdown shut down power off poweroff", function() { launcher.shell("systemctl poweroff"); }, { danger: true });
        return c;
    }

    function openSurface(mon, name) {
        // Panels.closeAll() runs after an action; reopen on the next tick.
        Qt.callLater(function() { Panels.openPopover(mon, name, launcher.anchorFor(mon, name)); });
    }

    function anchorFor(mon, name) {
        var screens = Quickshell.screens;
        for (var i = 0; i < screens.length; i++)
            if (screens[i].name === mon)
                return name === "calendar" ? screens[i].width / 2 : screens[i].width - Math.round(120 * Theme.s);
        return 0;
    }

    // ---- calculator ---------------------------------------------------------

    function calc(q) {
        var expr = q.replace(/^=\s*/, "");
        if (!/^[\d\s+\-*/().,%^x×÷]+$/.test(expr) || !/\d/.test(expr))
            return null;
        if (q[0] !== "=" && !/[+\-*/%^x×÷]/.test(expr.replace(/^\s*-/, "")))
            return null;
        var js = expr.replace(/,/g, ".").replace(/[x×]/g, "*").replace(/÷/g, "/").replace(/\^/g, "**");
        try {
            var v = Function("\"use strict\"; return (" + js + ");")();
            if (typeof v !== "number" || !isFinite(v))
                return null;
            var text = Math.abs(v) >= 1e15 || (Math.abs(v) < 1e-6 && v !== 0) ? v.toExponential(6) : String(Math.round(v * 1e10) / 1e10);
            return text;
        } catch (e) {
            return null;
        }
    }

    // ---- search -------------------------------------------------------------

    function search(raw) {
        var q = String(raw || "").trim().toLowerCase();
        var out = [];

        var value = q.length > 0 ? calc(q) : null;
        if (value !== null) {
            out.push({ kind: "calc", key: "calc", title: "= " + value, subtitle: "Copy result to clipboard", glyph: "󰃬", hits: [], score: 1e6, section: "Calculator",
                run: function() { Quickshell.execDetached(["wl-copy", value]); } });
        }

        var groups = windowGroups();

        // Apps (and whether each already has a window).
        for (var i = 0; i < apps.length; i++) {
            var e = apps[i];
            var r = q.length === 0 ? { score: 0, hits: [] } : best(q, [
                [e.name, 1.0],
                [e.genericName, 0.7, true],
                [(e.keywords || []).join(" "), 0.65, true],
                [String(e.id || "").replace(/\.desktop$/, "").split(".").pop(), 0.6],
                [e.comment, 0.35, true]
            ]);
            if (!r)
                continue;
            var wins = groups[String(e.id)] || [];
            var key = "app:" + e.id;
            var fr = frecency(key);
            out.push({
                kind: "app",
                key: key,
                entry: e,
                windows: wins,
                title: String(e.name || e.id),
                subtitle: wins.length > 0 ? "Running" + (workspaceOf(wins[0]) ? " · workspace " + workspaceOf(wins[0]) : "") : String(e.genericName || e.comment || ""),
                icon: String(e.icon || ""),
                hits: r.hits,
                score: r.score + fr + (wins.length > 0 && q.length > 0 ? 20 : 0),
                recent: fr,
                section: wins.length > 0 ? "Open Windows" : "Applications"
            });
        }

        // Windows: only where an app has several, or nothing matched an app.
        for (var w = 0; w < windows.length; w++) {
            var t = windows[w];
            var cls = classOf(t);
            var owner = DesktopEntries.heuristicLookup(cls);
            var siblings = (groups[owner ? String(owner.id) : "class:" + cls] || []).length;
            if (owner && siblings < 2)
                continue;
            var rw = q.length === 0 ? (siblings >= 2 ? { score: 0, hits: [] } : null) : best(q, [[t.title, 0.95, true], [cls, 0.8], [owner ? owner.name : "", 0.8]]);
            if (!rw)
                continue;
            out.push({
                kind: "window",
                key: "win:" + t.address,
                toplevel: t,
                title: String(t.title || cls),
                subtitle: (owner ? owner.name : cls) + (workspaceOf(t) ? " · workspace " + workspaceOf(t) : ""),
                icon: iconFor(t),
                hits: rw.hits,
                score: rw.score - 5,
                section: "Open Windows"
            });
        }

        // Commands only when asked for; an empty launcher is for apps.
        if (q.length > 0) {
            var cmds = commands();
            for (var c = 0; c < cmds.length; c++) {
                var cmd = cmds[c];
                var rc = best(q, [[cmd.title, 1.0], [cmd.keywords, 0.75, true]]);
                if (!rc)
                    continue;
                out.push(Object.assign({}, cmd, {
                    kind: "command",
                    hits: rc.hits,
                    score: rc.score * 0.97 + frecency(cmd.key) - (cmd.current ? 40 : 0) - (cmd.danger ? 60 : 0),
                    section: "Commands"
                }));
            }
        }

        if (q.length === 0) {
            // Open windows first, then most used, then A–Z.
            out.sort(function(a, b) {
                var oa = a.section === "Open Windows" ? 0 : 1;
                var ob = b.section === "Open Windows" ? 0 : 1;
                if (oa !== ob) return oa - ob;
                if ((b.recent || 0) !== (a.recent || 0)) return (b.recent || 0) - (a.recent || 0);
                return a.title.localeCompare(b.title);
            });
            out.forEach(function(o) {
                if (o.section !== "Open Windows")
                    o.section = (o.recent || 0) > 0 ? "Frequently Used" : "Applications";
            });
        } else {
            out.sort(function(a, b) {
                if (b.score !== a.score) return b.score - a.score;
                return a.title.localeCompare(b.title);
            });
        }
        return q.length === 0 ? out : out.slice(0, maxResults);
    }

    // What Enter would do, for the hint on the selected row.
    function verb(item) {
        if (!item)
            return "";
        if (item.kind === "app")
            return item.windows.length > 0 ? "Switch to" : "Open";
        if (item.kind === "window")
            return "Switch to";
        if (item.kind === "calc")
            return "Copy";
        return "Run";
    }

    // Run a result. `alt` launches a new instance even when one is running.
    function activate(item, mon, alt) {
        if (!item)
            return;
        Panels.closeAll();
        if (item.kind === "app") {
            remember(item.key);
            if (item.windows.length > 0 && !alt)
                focusWindow(item.windows[0]);
            else
                item.entry.execute();
        } else if (item.kind === "window") {
            focusWindow(item.toplevel);
        } else {
            if (item.kind === "command")
                remember(item.key);
            item.run(mon);
        }
    }
}
