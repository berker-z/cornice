import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs
import qs.components

// Ctrl+G: type a line number, Enter jumps there, Esc goes back.
Rectangle {
    id: bar

    property var page: null

    signal done()

    visible: false
    implicitHeight: visible ? Math.round(40 * Theme.s) : 0
    color: Theme.shell

    function open() {
        visible = true;
        field.text = "";
        field.forceActiveFocus();
    }

    function close() {
        visible = false;
        done();
    }

    function go() {
        var n = parseInt(field.text, 10);
        if (page && n > 0)
            page.gotoLine(n);
        visible = false;
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.pad
        anchors.rightMargin: Math.round(6 * Theme.s)
        spacing: Math.round(6 * Theme.s)

        Text {
            text: "Go to line"
            color: Theme.fgMuted
            font.family: Theme.font
            font.pixelSize: Theme.fontSmall
        }

        TextField {
            id: field
            Layout.preferredWidth: Math.round(120 * Theme.s)
            Layout.preferredHeight: Math.round(28 * Theme.s)
            validator: IntValidator { bottom: 1 }
            placeholderText: bar.page ? "1–" + bar.page.lineCount : ""
            color: Theme.fg
            placeholderTextColor: Theme.fgMuted
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            leftPadding: Math.round(8 * Theme.s)
            background: Rectangle {
                radius: Theme.controlRadius
                color: Theme.surface
                border.width: 1
                border.color: Theme.accent
            }
            Keys.onReturnPressed: bar.go()
            Keys.onEnterPressed: bar.go()
            Keys.onEscapePressed: bar.close()
        }

        Item { Layout.fillWidth: true }

        Button { icon: "󰅖"; flat: true; size: Math.round(26 * Theme.s); onClicked: bar.close() }
    }
}
