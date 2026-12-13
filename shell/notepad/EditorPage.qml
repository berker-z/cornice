import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs

// One tab's editor: the text, its undo history, cursor and scroll, and how
// it is stored. A note writes itself to notes/<id>.txt shortly after each
// edit; a file is written only by writeFile() (Ctrl+S).
Item {
    id: page

    property int tabIndex: 0
    property string tabId: ""
    property string tabKind: "note"
    property string filePath: ""
    property int savedCursor: 0
    property real savedScroll: 0
    property string notesDir: ""
    property string fontFamily: Theme.font
    property int fontSize: 15
    property bool wrap: true

    property string title: ""
    property bool dirty: false
    property string lineEnding: "LF"
    property string error: ""

    // The file's text as last read or written, to tell whether it changed.
    property string savedText: ""
    property bool loaded: false
    property bool loading: false

    readonly property string storePath: tabKind === "note" ? notesDir + "/" + tabId + ".txt" : filePath
    readonly property int length: area.length
    readonly property int line: visible ? area.text.substring(0, area.cursorPosition).split("\n").length : 0
    readonly property int column: visible ? area.cursorPosition - area.text.lastIndexOf("\n", area.cursorPosition - 1) : 0

    signal positionChanged(int cursor, real scrollY)

    function content() { return area.text; }
    function label() { return title; }
    function focusText() { area.forceActiveFocus(); }
    function selection() { return area.selectedText; }

    function setContent(t) {
        area.text = t;
        updateTitle();
    }

    function remember() {
        positionChanged(area.cursorPosition, flick.contentY);
    }

    // ---- storage ------------------------------------------------------------

    function load() {
        if (!storePath)
            return;
        loading = true;
        store.path = storePath;
        store.reload();
    }

    function applyLoaded(raw) {
        var crlf = raw.indexOf("\r\n") >= 0;
        lineEnding = crlf ? "CRLF" : "LF";
        var t = crlf ? raw.replace(/\r\n/g, "\n") : raw;
        area.text = t;
        savedText = t;
        loading = false;
        loaded = true;
        dirty = false;
        updateTitle();
        area.cursorPosition = Math.min(savedCursor, area.length);
        Qt.callLater(function() {
            flick.contentY = Math.max(0, Math.min(page.savedScroll, flick.contentHeight - flick.height));
        });
    }

    function write() {
        if (!loaded || !storePath)
            return;
        if (store.path !== storePath)
            store.path = storePath;
        var t = area.text;
        store.setText(lineEnding === "CRLF" ? t.replace(/\n/g, "\r\n") : t);
        savedText = t;
        dirty = false;
        error = "";
    }

    function writeFile() {
        if (tabKind === "file")
            write();
    }

    // Writes a note now if it has a pending change (closing, hiding, quitting).
    function flush() {
        if (tabKind === "note" && noteTimer.running) {
            noteTimer.stop();
            write();
        }
    }

    function updateTitle() {
        if (tabKind === "file") {
            var parts = filePath.split("/");
            title = parts[parts.length - 1] || "Untitled";
            return;
        }
        var m = area.text.match(/^\s*(\S.*)$/m);
        var t = m ? m[1].trim() : "";
        title = t.length > 40 ? t.substring(0, 40) + "…" : t;
    }

    FileView {
        id: store
        blockLoading: false
        atomicWrites: true
        printErrors: false
        watchChanges: false

        onLoaded: if (page.loading) page.applyLoaded(text())
        onLoadFailed: function(err) {
            if (!page.loading)
                return;
            // A note that was never written is simply empty.
            if (page.tabKind === "file")
                page.error = "Could not open " + page.filePath;
            page.applyLoaded("");
        }
        onSaveFailed: function(err) {
            page.error = "Could not save " + page.storePath;
            page.dirty = true;
        }
    }

    Timer {
        id: noteTimer
        interval: 500
        onTriggered: page.write()
    }

    Component.onCompleted: load()

    // ---- find, replace, go to line -------------------------------------------

    function find(term, backwards, caseSensitive) {
        if (!term)
            return false;
        var hay = caseSensitive ? area.text : area.text.toLowerCase();
        var needle = caseSensitive ? term : term.toLowerCase();
        var i;
        if (backwards) {
            var from = area.selectionStart - 1;
            i = from >= 0 ? hay.lastIndexOf(needle, from) : -1;
            if (i < 0)
                i = hay.lastIndexOf(needle);
        } else {
            i = hay.indexOf(needle, area.selectionEnd);
            if (i < 0)
                i = hay.indexOf(needle);
        }
        if (i < 0)
            return false;
        area.select(i, i + term.length);
        return true;
    }

    function count(term, caseSensitive) {
        if (!term)
            return 0;
        var hay = caseSensitive ? area.text : area.text.toLowerCase();
        var needle = caseSensitive ? term : term.toLowerCase();
        var n = 0;
        var i = hay.indexOf(needle);
        while (i >= 0) {
            n++;
            i = hay.indexOf(needle, i + needle.length);
        }
        return n;
    }

    function replaceOne(term, replacement, caseSensitive) {
        var sel = area.selectedText;
        var matches = caseSensitive ? sel === term : sel.toLowerCase() === term.toLowerCase();
        if (term && matches) {
            var at = area.selectionStart;
            area.remove(area.selectionStart, area.selectionEnd);
            area.insert(at, replacement);
            area.cursorPosition = at + replacement.length;
        }
        return find(term, false, caseSensitive);
    }

    function replaceAll(term, replacement, caseSensitive) {
        var n = count(term, caseSensitive);
        if (n === 0)
            return 0;
        var escaped = term.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
        var next = area.text.replace(new RegExp(escaped, caseSensitive ? "g" : "gi"), function() { return replacement; });
        var keep = area.cursorPosition;
        // remove + insert keeps it undoable (Ctrl+Z), unlike assigning text.
        area.remove(0, area.length);
        area.insert(0, next);
        area.cursorPosition = Math.min(keep, area.length);
        return n;
    }

    function gotoLine(n) {
        var lines = area.text.split("\n");
        n = Math.max(1, Math.min(n, lines.length));
        var pos = 0;
        for (var i = 0; i < n - 1; i++)
            pos += lines[i].length + 1;
        area.cursorPosition = pos;
        focusText();
    }

    readonly property int lineCount: area.lineCount

    // ---- the editor -----------------------------------------------------------

    FontMetrics {
        id: metrics
        font: area.font
    }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: false   // wheel and scrollbars only; drag selects text

        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }

        onContentYChanged: if (page.loaded) scrollSave.restart()

        TextArea.flickable: TextArea {
            id: area

            textFormat: TextEdit.PlainText
            wrapMode: page.wrap ? TextEdit.Wrap : TextEdit.NoWrap
            selectByMouse: true
            persistentSelection: true
            tabStopDistance: metrics.advanceWidth(" ") * 4
            padding: Math.round(14 * Theme.s)
            leftPadding: Math.round(18 * Theme.s)
            rightPadding: Math.round(18 * Theme.s)

            font.family: page.fontFamily
            font.pixelSize: Math.round(page.fontSize * Theme.s)
            color: Theme.fg
            selectionColor: Theme.alpha(Theme.accent, 0.35)
            selectedTextColor: Theme.fg
            placeholderText: page.tabKind === "note" ? "Start typing. Notes save themselves." : ""
            placeholderTextColor: Theme.alpha(Theme.fgMuted, 0.6)
            background: null

            onTextChanged: {
                if (!page.loaded || page.loading)
                    return;
                if (page.tabKind === "note") {
                    noteTimer.restart();
                    titleTimer.restart();
                } else {
                    page.dirty = text !== page.savedText;
                }
            }

            onCursorPositionChanged: if (page.loaded) scrollSave.restart()
        }
    }

    Timer {
        id: titleTimer
        interval: 250
        onTriggered: page.updateTitle()
    }

    Timer {
        id: scrollSave
        interval: 600
        onTriggered: if (page.loaded) page.remember()
    }

    // A failed open or save, shown over the bottom of the editor.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: visible ? Math.round(30 * Theme.s) : 0
        visible: page.error.length > 0
        color: Theme.alpha(Theme.red, 0.25)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: Theme.pad
            text: page.error
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: Theme.fontSmall
        }
    }
}
