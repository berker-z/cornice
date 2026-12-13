import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs

// A searchable list of installed font families, each shown in itself.
// Arrows move, Enter picks, Esc closes.
Rectangle {
    id: picker

    property string current: ""
    property var families: []
    property string query: ""

    readonly property var shown: {
        var q = query.toLowerCase();
        return q ? families.filter(function(f) { return f.toLowerCase().indexOf(q) >= 0; }) : families;
    }

    signal picked(string family)

    anchors.fill: parent
    visible: false
    color: Theme.alpha(Theme.shell, 0.6)

    function open() {
        if (families.length === 0)
            families = Qt.fontFamilies();
        query = "";
        search.text = "";
        visible = true;
        search.forceActiveFocus();
        Qt.callLater(function() {
            var i = picker.shown.indexOf(picker.current);
            list.currentIndex = Math.max(0, i);
            list.positionViewAtIndex(list.currentIndex, ListView.Center);
        });
    }

    function close() {
        visible = false;
        picked(current);   // hands focus back to the editor
    }

    function choose(family) {
        visible = false;
        picked(family);
    }

    MouseArea {
        anchors.fill: parent
        onClicked: picker.close()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - Theme.pad * 4, Math.round(440 * Theme.s))
        height: Math.min(parent.height - Theme.pad * 4, Math.round(480 * Theme.s))
        radius: Theme.popoverRadius
        color: Theme.surface
        border.width: 1
        border.color: Theme.border

        MouseArea { anchors.fill: parent }   // clicks inside don't close

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.pad
            spacing: Theme.gap

            TextField {
                id: search
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.controlHeight
                placeholderText: "Search fonts"
                color: Theme.fg
                placeholderTextColor: Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
                leftPadding: Math.round(10 * Theme.s)
                background: Rectangle { radius: Theme.controlRadius; color: Theme.raised }
                onTextChanged: { picker.query = text; list.currentIndex = 0; }
                Keys.onEscapePressed: picker.close()
                Keys.onDownPressed: list.incrementCurrentIndex()
                Keys.onUpPressed: list.decrementCurrentIndex()
                Keys.onReturnPressed: if (picker.shown.length) picker.choose(picker.shown[list.currentIndex])
                Keys.onEnterPressed: if (picker.shown.length) picker.choose(picker.shown[list.currentIndex])
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: picker.shown
                highlightMoveDuration: 0
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}

                delegate: Rectangle {
                    required property string modelData
                    required property int index

                    width: ListView.view.width
                    height: Math.round(34 * Theme.s)
                    radius: Theme.controlRadius
                    color: index === list.currentIndex ? Theme.hover : (rowArea.containsMouse ? Theme.raised : "transparent")

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.round(10 * Theme.s)
                        width: parent.width - x * 2
                        elide: Text.ElideRight
                        text: parent.modelData
                        color: parent.modelData === picker.current ? Theme.accent : Theme.fg
                        font.family: parent.modelData
                        font.pixelSize: Theme.fontSize
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: picker.choose(parent.modelData)
                    }
                }
            }
        }
    }
}
