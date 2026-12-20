pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Git folders watched for drift against their upstream: commits to pull,
// commits not pushed, uncommitted changes. The list is per machine, kept in
// $XDG_STATE_HOME/cornice/repos (one path per line) and edited from the
// popover. Remote and branch come from git's own upstream.
//
// A folder that holds the commit the running NixOS system was built from
// (system.configurationRevision) also reports how far the system is behind.
Singleton {
    id: repos

    // Paths as saved, ~ kept so the file reads the same on every machine.
    property var paths: []
    // [{ path, name, state, branch, upstream, behind, ahead, dirty,
    //    fetched, incoming: [string], systemBehind }]
    // state: ok | missing | notgit | noupstream
    property var entries: []
    property bool checking: false
    property bool loaded: false
    property date lastChecked: new Date(0)
    property string addError: ""

    readonly property int behind: sum("behind")
    readonly property int ahead: sum("ahead")
    readonly property int dirty: entries.filter(function(e) { return e.dirty > 0; }).length
    readonly property int stale: entries.filter(function(e) { return e.state === "ok" && !e.fetched; }).length
    readonly property int systemBehind: sum("systemBehind")
    readonly property bool attention: behind + ahead + dirty + stale + systemBehind > 0

    function sum(key) {
        return entries.reduce(function(n, e) { return n + (e[key] || 0); }, 0);
    }

    function check() {
        if (checking || !loaded)
            return;
        if (paths.length === 0) {
            entries = [];
            return;
        }
        checking = true;
        checker.command = ["bash", script].concat(paths);
        checker.running = true;
    }

    function add(path) {
        var p = String(path).trim().replace(/\/+$/, "");
        addError = "";
        if (p.length === 0)
            return;
        if (paths.indexOf(p) >= 0) {
            addError = "Already watched";
            return;
        }
        validator.candidate = p;
        validator.command = ["bash", "-c", "d=\"$1\"; [[ $d == \"~\"* ]] && d=\"$HOME${d:1}\"; git -C \"$d\" rev-parse --is-inside-work-tree >/dev/null 2>&1", "add", p];
        validator.running = true;
    }

    function remove(path) {
        paths = paths.filter(function(p) { return p !== path; });
        entries = entries.filter(function(e) { return e.path !== path; });
        save();
    }

    // Fast-forward only, and only from a clean tree with nothing unpushed:
    // anything else is a decision for a person, not a button.
    function canPull(e) {
        return e.state === "ok" && e.behind > 0 && e.ahead === 0 && e.dirty === 0;
    }

    function pull(e) {
        if (!canPull(e) || puller.running)
            return;
        puller.command = ["bash", "-c", "d=\"$1\"; [[ $d == \"~\"* ]] && d=\"$HOME${d:1}\"; GIT_TERMINAL_PROMPT=0 git -C \"$d\" merge --ff-only --quiet '@{u}'", "pull", e.path];
        puller.running = true;
    }

    function save() {
        Quickshell.execDetached(["sh", "-c", "d=${XDG_STATE_HOME:-$HOME/.local/state}/cornice; mkdir -p \"$d\"; shift; printf '%s\\n' \"$@\" > \"$d/repos.tmp\" && mv \"$d/repos.tmp\" \"$d/repos\"", "sh", "_"].concat(paths));
    }

    function parse(text) {
        var list = [];
        text.split("\n").forEach(function(line) {
            if (line.length === 0)
                return;
            var f = line.split("\t");
            var path = f[0];
            list.push({
                path: path,
                name: path.replace(/\/+$/, "").split("/").pop() || path,
                state: f[1] || "missing",
                branch: f[2] || "",
                upstream: f[3] || "",
                behind: parseInt(f[4], 10) || 0,
                ahead: parseInt(f[5], 10) || 0,
                dirty: parseInt(f[6], 10) || 0,
                fetched: f[7] === "1",
                systemBehind: parseInt(f[8], 10) || 0,
                incoming: (f[9] || "").split("\x1f").filter(function(s) { return s.length > 0; })
            });
        });
        // Keep the saved order, so rows don't jump between checks.
        list.sort(function(a, b) { return paths.indexOf(a.path) - paths.indexOf(b.path); });
        return list;
    }

    // The check itself, next to this file (see its header for the format).
    readonly property string script: decodeURIComponent(String(Qt.resolvedUrl("repos-check.sh")).replace(/^file:\/\//, ""))

    Process {
        id: loader
        running: true
        command: ["sh", "-c", "cat \"${XDG_STATE_HOME:-$HOME/.local/state}/cornice/repos\" 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                repos.paths = this.text.split("\n").map(function(s) { return s.trim(); }).filter(function(s) { return s.length > 0; });
                repos.loaded = true;
                repos.check();
            }
        }
    }

    Process {
        id: checker
        stdout: StdioCollector {
            onStreamFinished: {
                repos.entries = repos.parse(this.text);
                repos.lastChecked = new Date();
            }
        }
        onExited: repos.checking = false
    }

    Process {
        id: validator
        property string candidate: ""
        onExited: function(code) {
            if (code !== 0) {
                repos.addError = "Not a git repository";
                return;
            }
            repos.paths = repos.paths.concat([candidate]);
            repos.save();
            repos.check();
        }
    }

    Process {
        id: puller
        onExited: repos.check()
    }

    Timer {
        interval: 15 * 60 * 1000
        running: repos.loaded
        repeat: true
        onTriggered: repos.check()
    }
}
