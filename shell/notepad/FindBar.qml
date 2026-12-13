import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs
import qs.components

// Ctrl+F finds, Ctrl+H also replaces. Enter: next, Shift+Enter: previous,
// Esc: back to the text.
Rectangle {
    id: bar

    property var page: null
    property bool replacing: false
    property bool caseSensitive: false
    property int matches: 0

    signal done()

    visible: false
    implicitHeight: visible ? column.implicitHeight + Math.round(12 * Theme.s) : 0
    color: Theme.shell

    function open(withReplace) {
        replacing = withReplace;
        visible = true;
        // Start from the selection, like every other editor.
        var sel = page ? page.selection() : "";
        if (sel && sel.indexOf("\n") < 0 && sel.indexOf(" ") < 0)
            findField.text = sel;
        findField.forceActiveFocus();
        findField.selectAll();
        recount();
    }

    function close() {
        visible = false;
        done();
    }

    function recount() {
        matches = page ? page.count(findField.text, caseSensitive) : 0;
    }

    function next(backwards) {
        if (page)
            page.find(findField.text, backwards, caseSensitive);
    }

    onPageChanged: if (visible) recount()

    component Field: TextField {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(28 * Theme.s)
        color: Theme.fg
        placeholderTextColor: Theme.fgMuted
        selectionColor: Theme.alpha(Theme.accent, 0.35)
        selectedTextColor: Theme.fg
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        leftPadding: Math.round(8 * Theme.s)
        background: Rectangle {
            radius: Theme.controlRadius
            color: Theme.surface
            border.width: parent.activeFocus ? 1 : 0
            border.color: Theme.accent
        }
        Keys.onEscapePressed: bar.close()
    }

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Theme.pad
        anchors.rightMargin: Math.round(6 * Theme.s)
        spacing: Math.round(6 * Theme.s)

        RowLayout {
            spacing: Math.round(6 * Theme.s)

            Field {
                id: findField
                placeholderText: "Find"
                onTextChanged: { bar.recount(); if (text) bar.page.find(text, false, bar.caseSensitive); }
                Keys.onReturnPressed: function(e) { bar.next(e.modifiers & Qt.ShiftModifier); }
                Keys.onEnterPressed: function(e) { bar.next(e.modifiers & Qt.ShiftModifier); }
            }

            Text {
                text: findField.text ? (bar.matches === 1 ? "1 match" : bar.matches + " matches") : ""
                color: bar.matches === 0 && findField.text ? Theme.red : Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Theme.fontSmall
            }

            Button { label: "Aa"; flat: !bar.caseSensitive; active: bar.caseSensitive; size: Math.round(26 * Theme.s); tooltip: "Match case"; onClicked: { bar.caseSensitive = !bar.caseSensitive; bar.recount(); } }
            Button { icon: "󰅃"; flat: true; size: Math.round(26 * Theme.s); tooltip: "Previous (Shift+Enter)"; onClicked: bar.next(true) }
            Button { icon: "󰅀"; flat: true; size: Math.round(26 * Theme.s); tooltip: "Next (Enter)"; onClicked: bar.next(false) }
            Button { icon: "󰅖"; flat: true; size: Math.round(26 * Theme.s); tooltip: "Close (Esc)"; onClicked: bar.close() }
        }

        RowLayout {
            visible: bar.replacing
            spacing: Math.round(6 * Theme.s)

            Field {
                id: replaceField
                placeholderText: "Replace with"
                Keys.onReturnPressed: { bar.page.replaceOne(findField.text, text, bar.caseSensitive); bar.recount(); }
                Keys.onEnterPressed: { bar.page.replaceOne(findField.text, text, bar.caseSensitive); bar.recount(); }
            }

            Button { label: "Replace"; size: Math.round(26 * Theme.s); onClicked: { bar.page.replaceOne(findField.text, replaceField.text, bar.caseSensitive); bar.recount(); } }
            Button { label: "All"; size: Math.round(26 * Theme.s); onClicked: { bar.page.replaceAll(findField.text, replaceField.text, bar.caseSensitive); bar.recount(); } }
        }
    }
}
