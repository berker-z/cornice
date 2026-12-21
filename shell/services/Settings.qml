pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Cornice's own settings, per machine: $XDG_STATE_HOME/cornice/settings.json.
// Written from the settings window, never from Nix. Unknown keys are kept so
// older and newer cornice versions can share the file. Edits to the file on
// disk are picked up live.
//
// Keys so far:
//   tray.hidden     ids of tray items that go to the overflow instead of the bar
//   tray.attention  hidden items return to the bar while they need attention
Singleton {
    id: settings

    property var data: ({})
    property bool loaded: false

    // The section the settings window shows; kept between openings.
    property string section: "tray"

    function open(mon, name) {
        if (name)
            section = name;
        Panels.openPopover(mon, "settings", 0);
    }

    readonly property var trayHidden: (data.tray && Array.isArray(data.tray.hidden)) ? data.tray.hidden : []
    readonly property bool trayAttention: !(data.tray && data.tray.attention === false)

    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/cornice/settings.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var d = JSON.parse(text());
                settings.data = (d && typeof d === "object") ? d : {};
            } catch (e) {
                settings.data = {};
            }
            settings.loaded = true;
        }
        onLoadFailed: settings.loaded = true
    }

    function set(section, key, value) {
        var d = Object.assign({}, data);
        d[section] = Object.assign({}, d[section] || {});
        d[section][key] = value;
        data = d;
        file.setText(JSON.stringify(d, null, 2) + "\n");
    }

    // ---- tray ---------------------------------------------------------------

    // Items are told apart by their StatusNotifierItem id; a few apps leave it
    // empty, so the title stands in for those.
    function trayKey(item) {
        return item ? String(item.id || item.title || "") : "";
    }

    function isTrayHidden(key) {
        return trayHidden.indexOf(key) !== -1;
    }

    function setTrayHidden(key, hidden) {
        if (key.length === 0)
            return;
        var list = trayHidden.filter(function(k) { return k !== key; });
        if (hidden)
            list.push(key);
        set("tray", "hidden", list);
    }

    function setTrayAttention(on) {
        set("tray", "attention", on);
    }
}
