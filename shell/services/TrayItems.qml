pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// Tray items split into what the bar shows and what goes behind the
// overflow chevron, following Settings. A hidden item comes back to the bar
// while it needs attention, if Settings says so.
Singleton {
    id: tray

    // SystemTrayItem.status: 0 Passive, 1 Active, 2 NeedsAttention. Spelled
    // as a number because cornice's own Status singleton shadows the enum.
    readonly property int needsAttention: 2

    // Spotify is left out entirely: the media popover already covers it.
    readonly property var all: (SystemTray.items.values || []).filter(function(item) {
        if (!item)
            return false;
        var ident = [item.id || "", item.title || "", item.tooltipTitle || ""].join(" ").toLowerCase();
        return ident.indexOf("spotify") === -1;
    })
    readonly property var inBar: all.filter(function(item) { return !tray.inOverflow(item); })
    readonly property var overflow: all.filter(function(item) { return tray.inOverflow(item); })

    function inOverflow(item) {
        if (!Settings.isTrayHidden(Settings.trayKey(item)))
            return false;
        return !(Settings.trayAttention && item.status === needsAttention);
    }
}
