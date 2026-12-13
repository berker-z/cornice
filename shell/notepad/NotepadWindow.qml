import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.components

// A Notepad-style plain-text editor: tabs, scratch notes that save
// themselves, real files saved with Ctrl+S, find/replace, go to line, and a
// font of your choosing. No Markdown, no syntax colours, on purpose.
//
// Two kinds of tab:
//   note  – no file of its own; its text lives in notes/<id>.txt and is
//           written ~half a second after you stop typing. Closing one keeps
//           it in "recently closed" (Ctrl+Shift+T brings it back).
//   file  – a real file. Saved on Ctrl+S (whether to autosave real files is
//           an open decision); the tab shows • while it has unsaved changes.
//
// Everything lives in $XDG_DATA_HOME/cornice/notepad: session.json (tabs,
// cursors, scroll, font) and notes/. The window hides when closed, so the
// process keeps its state and comes back instantly.
FloatingWindow {
    id: win

    title: "Notepad"
    color: Theme.shell
    visible: false
    implicitWidth: Math.round(900 * Theme.s)
    implicitHeight: Math.round(640 * Theme.s)

    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/cornice/notepad"
    readonly property string notesDir: dataDir + "/notes"
    readonly property int maxClosed: 20

    property string fontFamily: Theme.font
    property int fontSize: 15
    property bool wrap: true
    property int current: 0
    property var closedNotes: []      // [{ tid, title }], newest first
    property bool ready: false

    // One row per tab. Per-tab editor state lives in the delegate.
    ListModel {
        id: tabs
        onDataChanged: win.tabsVersion++
        onCountChanged: win.tabsVersion++
    }
    property int tabsVersion: 0

    // Repeater.itemAt() isn't reactive by itself; this counter makes the
    // current page re-resolve when editors are created or destroyed.
    property int pagesVersion: 0
    readonly property var currentPage: { pagesVersion; return pages.itemAt(current); }

    // ---- showing and hiding -------------------------------------------------

    function present() {
        Theme.reload();
        visible = true;
        focusEditor();
    }

    function toggle() {
        if (visible)
            visible = false;
        else
            present();
    }

    onClosed: {
        saveAll();
        visible = false;
    }

    onVisibleChanged: if (!visible) saveAll()

    function focusEditor() {
        Qt.callLater(function() {
            var p = pages.itemAt(win.current);
            if (p)
                p.focusText();
        });
    }

    // ---- tabs ---------------------------------------------------------------

    function newId() {
        return Date.now().toString(36) + Math.floor(Math.random() * 1e6).toString(36);
    }

    function addTab(kind, path, tid, select) {
        tabs.append({ tid: tid || newId(), kind: kind, path: path || "", title: "", dirty: false, cursor: 0, scrollY: 0 });
        if (select !== false) {
            current = tabs.count - 1;
            focusEditor();
        }
        scheduleSession();
        return tabs.count - 1;
    }

    function newNote() {
        addTab("note");
    }

    function indexOfPath(path) {
        for (var i = 0; i < tabs.count; i++)
            if (tabs.get(i).kind === "file" && tabs.get(i).path === path)
                return i;
        return -1;
    }

    function openPath(path) {
        if (!path)
            return present();
        var i = indexOfPath(path);
        if (i < 0)
            i = addTab("file", path);
        current = i;
        present();
    }

    // Asks before dropping unsaved changes to a file; notes never ask.
    function requestClose(i) {
        if (i < 0 || i >= tabs.count)
            return;
        var t = tabs.get(i);
        if (t.kind === "file" && t.dirty) {
            confirm.index = i;
            return;
        }
        closeTab(i);
    }

    function closeTab(i) {
        var t = tabs.get(i);
        var page = pages.itemAt(i);
        if (t.kind === "note" && page) {
            page.flush();
            if (page.content().trim().length > 0) {
                var list = closedNotes.slice();
                list.unshift({ tid: t.tid, title: page.label() });
                while (list.length > maxClosed) {
                    var gone = list.pop();
                    Quickshell.execDetached(["rm", "-f", notesDir + "/" + gone.tid + ".txt"]);
                }
                closedNotes = list;
            } else {
                Quickshell.execDetached(["rm", "-f", notesDir + "/" + t.tid + ".txt"]);
            }
        }
        tabs.remove(i);
        confirm.index = -1;
        if (tabs.count === 0)
            newNote();
        current = Math.min(current >= i ? Math.max(0, current - 1) : current, tabs.count - 1);
        scheduleSession();
        focusEditor();
    }

    function reopenClosed() {
        if (closedNotes.length === 0)
            return;
        var list = closedNotes.slice();
        var n = list.shift();
        closedNotes = list;
        addTab("note", "", n.tid);
    }

    function cycle(delta) {
        if (tabs.count > 0) {
            current = (current + delta + tabs.count) % tabs.count;
            focusEditor();
        }
    }

    // ---- files: open / save as through a native picker ------------------------

    function pickOpen() {
        picker.mode = "open";
        picker.command = ["zenity", "--file-selection", "--title=Open"];
        picker.running = true;
    }

    function saveCurrent(as) {
        var t = tabs.get(current);
        var page = pages.itemAt(current);
        if (!t || !page)
            return;
        if (t.kind === "file" && !as) {
            page.writeFile();
            return;
        }
        picker.mode = "save";
        var name = t.kind === "file" ? t.path : (page.label().replace(/[\/\\:*?"<>|]/g, "").trim() || "Untitled") + ".txt";
        picker.command = ["zenity", "--file-selection", "--save", "--confirm-overwrite", "--title=Save as", "--filename=" + name];
        picker.running = true;
    }

    Process {
        id: picker
        property string mode: "open"
        stdout: StdioCollector {
            onStreamFinished: {
                var path = this.text.trim();
                if (!path)
                    return win.focusEditor();
                if (picker.mode === "open") {
                    win.openPath(path);
                    return;
                }
                // Save as: a note becomes a file tab; a file tab moves.
                var page = pages.itemAt(win.current);
                var t = tabs.get(win.current);
                var text = page.content();
                var oldNote = t.kind === "note" ? t.tid : "";
                tabs.setProperty(win.current, "kind", "file");
                tabs.setProperty(win.current, "path", path);
                Qt.callLater(function() {
                    var p = pages.itemAt(win.current);
                    p.setContent(text);
                    p.writeFile();
                    if (oldNote)
                        Quickshell.execDetached(["rm", "-f", win.notesDir + "/" + oldNote + ".txt"]);
                    win.scheduleSession();
                    win.focusEditor();
                });
            }
        }
    }

    // ---- session ------------------------------------------------------------

    function saveAll() {
        for (var i = 0; i < tabs.count; i++) {
            var p = pages.itemAt(i);
            if (p) {
                p.flush();
                p.remember();
            }
        }
        writeSession();
    }

    function scheduleSession() {
        if (ready)
            sessionTimer.restart();
    }

    function writeSession() {
        if (!ready)
            return;
        var list = [];
        for (var i = 0; i < tabs.count; i++) {
            var t = tabs.get(i);
            list.push({ tid: t.tid, kind: t.kind, path: t.path, cursor: t.cursor, scrollY: t.scrollY });
        }
        sessionFile.setText(JSON.stringify({
            version: 1,
            tabs: list,
            current: current,
            font: { family: fontFamily, size: fontSize, wrap: wrap },
            closed: closedNotes
        }, null, 1));
    }

    Timer {
        id: sessionTimer
        interval: 800
        onTriggered: win.writeSession()
    }

    FileView {
        id: sessionFile
        path: win.dataDir + "/session.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", notesDir]);
        var s = null;
        try {
            s = JSON.parse(sessionFile.text());
        } catch (e) {
            s = null;
        }
        if (s && s.tabs) {
            if (s.font) {
                fontFamily = s.font.family || Theme.font;
                fontSize = s.font.size || 15;
                wrap = s.font.wrap !== false;
            }
            closedNotes = s.closed || [];
            for (var i = 0; i < s.tabs.length; i++) {
                var t = s.tabs[i];
                tabs.append({ tid: t.tid, kind: t.kind, path: t.path || "", title: "", dirty: false, cursor: t.cursor || 0, scrollY: t.scrollY || 0 });
            }
            current = Math.max(0, Math.min(s.current || 0, tabs.count - 1));
        }
        if (tabs.count === 0)
            tabs.append({ tid: newId(), kind: "note", path: "", title: "", dirty: false, cursor: 0, scrollY: 0 });
        ready = true;
    }

    onFontFamilyChanged: scheduleSession()
    onFontSizeChanged: scheduleSession()
    onWrapChanged: scheduleSession()
    onCurrentChanged: scheduleSession()

    // ---- keys ---------------------------------------------------------------

    Shortcut { sequences: ["Ctrl+T", "Ctrl+N"]; onActivated: win.newNote() }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.requestClose(win.current) }
    Shortcut { sequence: "Ctrl+Shift+T"; onActivated: win.reopenClosed() }
    Shortcut { sequences: ["Ctrl+Tab", "Ctrl+PgDown"]; onActivated: win.cycle(1) }
    Shortcut { sequences: ["Ctrl+Shift+Tab", "Ctrl+PgUp"]; onActivated: win.cycle(-1) }
    Shortcut { sequence: "Ctrl+O"; onActivated: win.pickOpen() }
    Shortcut { sequence: "Ctrl+S"; onActivated: win.saveCurrent(false) }
    Shortcut { sequence: "Ctrl+Shift+S"; onActivated: win.saveCurrent(true) }
    Shortcut { sequence: "Ctrl+F"; onActivated: findBar.open(false) }
    Shortcut { sequence: "Ctrl+H"; onActivated: findBar.open(true) }
    Shortcut { sequence: "Ctrl+G"; onActivated: gotoBar.open() }
    Shortcut { sequences: ["Ctrl+=", "Ctrl++"]; onActivated: win.fontSize = Math.min(48, win.fontSize + 1) }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.fontSize = Math.max(8, win.fontSize - 1) }
    Shortcut { sequence: "Ctrl+0"; onActivated: win.fontSize = 15 }
    Shortcut { sequence: "Alt+Z"; onActivated: win.wrap = !win.wrap }

    // Esc peels back one layer: the font picker, the unsaved-changes
    // question, the find or go-to bar, and then the window itself, which
    // hides (everything is saved first, and Super+N brings it back).
    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (fontPicker.visible)
                fontPicker.close();
            else if (confirm.visible) {
                confirm.index = -1;
                win.focusEditor();
            } else if (findBar.visible)
                findBar.close();
            else if (gotoBar.visible)
                gotoBar.close();
            else
                win.visible = false;
        }
    }

    Repeater {
        model: 9
        Item {
            required property int index
            Shortcut {
                sequence: "Ctrl+" + (index + 1)
                onActivated: if (index < tabs.count) { win.current = index; win.focusEditor(); }
            }
        }
    }

    // ---- layout -------------------------------------------------------------

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Tab strip.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(38 * Theme.s)
            color: Theme.shell

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(6 * Theme.s)
                anchors.rightMargin: Math.round(6 * Theme.s)
                spacing: Math.round(4 * Theme.s)

                ListView {
                    id: strip
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    orientation: ListView.Horizontal
                    spacing: Math.round(3 * Theme.s)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: tabs
                    currentIndex: win.current

                    // Full strip height, background centred inside: the view
                    // owns a delegate's x and y, so a delegate can't centre
                    // itself with y (only the first one kept it).
                    delegate: Item {
                        id: tab

                        required property int index
                        required property string kind
                        required property string title
                        required property bool dirty

                        readonly property bool isCurrent: index === win.current

                        height: strip.height
                        width: Math.min(Math.round(200 * Theme.s), tabRow.implicitWidth + Math.round(16 * Theme.s))

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: Math.round(28 * Theme.s)
                            radius: Theme.controlRadius
                            color: tab.isCurrent ? Theme.surface : (tabArea.containsMouse ? Theme.hover : "transparent")
                        }

                        MouseArea {
                            id: tabArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.MiddleButton)
                                    win.requestClose(tab.index);
                                else {
                                    win.current = tab.index;
                                    win.focusEditor();
                                }
                            }
                        }

                        Row {
                            id: tabRow
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.round(8 * Theme.s)
                            spacing: Math.round(6 * Theme.s)

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tab.kind === "note" ? "󰎚" : "󰈙"
                                color: tab.isCurrent ? Theme.accent : Theme.fgMuted
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSmall
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, Math.round(130 * Theme.s))
                                elide: Text.ElideRight
                                text: (tab.title || "Untitled") + (tab.dirty ? " •" : "")
                                color: tab.isCurrent ? Theme.fg : Theme.fgMuted
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSmall
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰅖"
                                color: closeArea.containsMouse ? Theme.fg : Theme.alpha(Theme.fgMuted, tab.isCurrent || tabArea.containsMouse ? 0.9 : 0)
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSmall

                                MouseArea {
                                    id: closeArea
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    onClicked: win.requestClose(tab.index)
                                }
                            }
                        }
                    }
                }

                Button {
                    icon: "󰐕"
                    flat: true
                    size: Math.round(28 * Theme.s)
                    tooltip: "New note (Ctrl+T)"
                    onClicked: win.newNote()
                }

                Button {
                    icon: "󰝰"
                    flat: true
                    size: Math.round(28 * Theme.s)
                    tooltip: "Open file (Ctrl+O)"
                    onClicked: win.pickOpen()
                }
            }
        }

        // Unsaved-changes question, inline rather than a dialog.
        Rectangle {
            id: confirm
            property int index: -1
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? Math.round(40 * Theme.s) : 0
            visible: index >= 0 && index < tabs.count
            color: Theme.alpha(Theme.orange, 0.18)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.pad
                anchors.rightMargin: Theme.pad
                spacing: Theme.gap

                Text {
                    Layout.fillWidth: true
                    text: confirm.visible ? "Save changes to " + tabs.get(confirm.index).title + " before closing?" : ""
                    color: Theme.fg
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }
                Button { label: "Save"; active: true; onClicked: { pages.itemAt(confirm.index).writeFile(); win.closeTab(confirm.index); } }
                Button { label: "Don't save"; onClicked: win.closeTab(confirm.index) }
                Button { label: "Cancel"; flat: true; onClicked: { confirm.index = -1; win.focusEditor(); } }
            }
        }

        // Editors, one per tab, so each keeps its own undo history.
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Theme.surface

            StackLayout {
                id: stack
                anchors.fill: parent
                currentIndex: win.current

                Repeater {
                    id: pages
                    model: tabs
                    onItemAdded: win.pagesVersion++
                    onItemRemoved: win.pagesVersion++

                    EditorPage {
                        required property int index
                        required property string tid
                        required property string kind
                        required property string path
                        required property int cursor
                        required property int scrollY

                        tabIndex: index
                        tabId: tid
                        tabKind: kind
                        filePath: path
                        savedCursor: cursor
                        savedScroll: scrollY
                        notesDir: win.notesDir
                        fontFamily: win.fontFamily
                        fontSize: win.fontSize
                        wrap: win.wrap
                        onTitleChanged: tabs.setProperty(index, "title", title)
                        onDirtyChanged: tabs.setProperty(index, "dirty", dirty)
                        onPositionChanged: function(c, y) {
                            tabs.setProperty(index, "cursor", c);
                            tabs.setProperty(index, "scrollY", y);
                            win.scheduleSession();
                        }
                    }
                }
            }
        }

        FindBar {
            id: findBar
            Layout.fillWidth: true
            page: win.currentPage
            onDone: win.focusEditor()
        }

        GotoBar {
            id: gotoBar
            Layout.fillWidth: true
            page: win.currentPage
            onDone: win.focusEditor()
        }

        // Status line: position, size, line endings, save state, font.
        Rectangle {
            id: statusLine
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(28 * Theme.s)
            color: Theme.shell

            readonly property var page: win.currentPage
            // Re-read when the tab's flags change (dirty, kind, path).
            readonly property var tab: { win.tabsVersion; return win.current >= 0 && win.current < tabs.count ? tabs.get(win.current) : null; }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.pad
                anchors.rightMargin: Math.round(6 * Theme.s)
                spacing: Theme.pad

                component Status: Text {
                    color: Theme.fgMuted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSmall
                    font.features: { "tnum": 1 }
                }

                Status { text: statusLine.page ? "Ln " + statusLine.page.line + ", Col " + statusLine.page.column : "" }
                Status { text: statusLine.page ? statusLine.page.length + " characters" : "" }
                Status { text: statusLine.page ? statusLine.page.lineEnding : "" }
                Status {
                    Layout.fillWidth: true
                    elide: Text.ElideMiddle
                    text: !statusLine.tab ? ""
                        : statusLine.tab.kind === "note" ? "Note · autosaved"
                        : (statusLine.tab.dirty ? "Unsaved · " : "") + statusLine.tab.path
                }

                Button {
                    label: win.wrap ? "Wrap" : "No wrap"
                    flat: true
                    size: Math.round(22 * Theme.s)
                    labelSize: Theme.fontSmall
                    tooltip: "Word wrap (Alt+Z)"
                    onClicked: win.wrap = !win.wrap
                }

                Button {
                    label: win.fontFamily + " · " + win.fontSize
                    flat: true
                    size: Math.round(22 * Theme.s)
                    labelSize: Theme.fontSmall
                    tooltip: "Font (Ctrl +/− for size)"
                    onClicked: fontPicker.open()
                }
            }
        }
    }

    FontPicker {
        id: fontPicker
        current: win.fontFamily
        onPicked: function(family) {
            win.fontFamily = family;
            win.focusEditor();
        }
    }
}
