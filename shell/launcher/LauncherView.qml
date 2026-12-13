import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs
import qs.services

// The launcher panel: search field, ranked results, key hints. All the
// searching and doing lives in services/Launcher.qml; this file only draws
// and routes keys. Opened on the focused monitor by `cornice launcher`
// (Super+R) or the bar's launcher button.
FocusScope {
    id: view

    required property string monitor

    property var results: []
    property int current: 0
    readonly property var selected: current >= 0 && current < results.length ? results[current] : null
    readonly property bool searching: input.text.trim().length > 0

    readonly property real rowHeight: Math.round(46 * Theme.s)
    readonly property int visibleRows: 8

    implicitWidth: Math.round(640 * Theme.s)
    implicitHeight: panel.implicitHeight

    function refresh() {
        results = Launcher.search(input.text);
        model.clear();
        for (var i = 0; i < results.length; i++)
            model.append({ idx: i, section: results[i].section || "" });
        current = results.length > 0 ? 0 : -1;
        list.positionViewAtBeginning();
    }

    function move(delta) {
        if (results.length === 0)
            return;
        current = Math.max(0, Math.min(results.length - 1, current + delta));
        list.positionViewAtIndex(current, ListView.Contain);
    }

    function run(alt) {
        if (selected)
            Launcher.activate(selected, view.monitor, alt);
    }

    // "Firefox" with the matched characters picked out.
    function highlight(text, hits) {
        function esc(c) {
            return c === "&" ? "&amp;" : c === "<" ? "&lt;" : c === ">" ? "&gt;" : c;
        }
        if (!hits || hits.length === 0) {
            var plain = "";
            for (var k = 0; k < text.length; k++)
                plain += esc(text[k]);
            return plain;
        }
        var set = {};
        hits.forEach(function(h) { set[h] = true; });
        var out = "";
        var open = false;
        for (var i = 0; i < text.length; i++) {
            if (set[i] && !open) {
                out += "<span style=\"color:" + Theme.accent + "\"><b>";
                open = true;
            } else if (!set[i] && open) {
                out += "</b></span>";
                open = false;
            }
            out += esc(text[i]);
        }
        return open ? out + "</b></span>" : out;
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        refresh();
        input.forceActiveFocus();
    }

    ListModel {
        id: model
    }

    // Desktop entries load asynchronously; windows come and go.
    Connections {
        target: Launcher
        function onAppsChanged() { view.refresh(); }
        function onWindowsChanged() { view.refresh(); }
    }

    RectangularShadow {
        anchors.fill: panel
        radius: panel.radius
        blur: Math.round(36 * Theme.s)
        spread: 0
        offset.y: Math.round(10 * Theme.s)
        color: Theme.alpha("#000000", 0.45)
    }

    Rectangle {
        id: panel

        width: parent.width
        implicitHeight: column.implicitHeight
        radius: Theme.popoverRadius + Math.round(4 * Theme.s)
        color: Theme.surface
        border.width: 1
        border.color: Theme.border
        clip: true

        // Swallow clicks so they never reach the click-outside layer.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: function(w) { w.accepted = true; }
        }

        ColumnLayout {
            id: column
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0

            // ---- search field -------------------------------------------------
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(56 * Theme.s)
                Layout.leftMargin: Math.round(18 * Theme.s)
                Layout.rightMargin: Math.round(14 * Theme.s)
                spacing: Math.round(12 * Theme.s)

                Text {
                    text: "󰍉"
                    color: input.text.length > 0 ? Theme.accent : Theme.fgMuted
                    font.family: Theme.font
                    font.pixelSize: Math.round(20 * Theme.s)
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    TextInput {
                        id: input
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        focus: true
                        color: Theme.fg
                        selectionColor: Theme.accentStrong
                        selectedTextColor: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: Math.round(18 * Theme.s)
                        clip: true
                        onTextChanged: view.refresh()

                        Keys.onPressed: function(event) {
                            var ctrl = event.modifiers & Qt.ControlModifier;
                            switch (event.key) {
                            case Qt.Key_Down:
                            case Qt.Key_Tab:
                                view.move(1); break;
                            case Qt.Key_Up:
                            case Qt.Key_Backtab:
                                view.move(-1); break;
                            case Qt.Key_PageDown:
                                view.move(view.visibleRows); break;
                            case Qt.Key_PageUp:
                                view.move(-view.visibleRows); break;
                            case Qt.Key_N:
                            case Qt.Key_J:
                                if (!ctrl) return;
                                view.move(1); break;
                            case Qt.Key_P:
                            case Qt.Key_K:
                                if (!ctrl) return;
                                view.move(-1); break;
                            case Qt.Key_Return:
                            case Qt.Key_Enter:
                                view.run(ctrl); break;
                            case Qt.Key_Escape:
                                if (input.text.length > 0)
                                    input.text = "";
                                else
                                    Panels.closeAll();
                                break;
                            default:
                                return;
                            }
                            event.accepted = true;
                        }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text.length === 0
                        text: "Search apps, windows and commands…"
                        color: Theme.alpha(Theme.fgMuted, 0.7)
                        elide: Text.ElideRight
                        font: input.font
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.border
            }

            // ---- results ------------------------------------------------------
            ListView {
                id: list

                Layout.fillWidth: true
                Layout.preferredHeight: view.results.length === 0 ? 0 : Math.min(contentHeight, view.rowHeight * view.visibleRows + Math.round(30 * Theme.s)) + Math.round(12 * Theme.s)
                Layout.leftMargin: Math.round(8 * Theme.s)
                Layout.rightMargin: Math.round(8 * Theme.s)
                topMargin: Math.round(6 * Theme.s)
                bottomMargin: Math.round(6 * Theme.s)
                visible: view.results.length > 0
                clip: true
                model: model
                currentIndex: view.current
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0
                interactive: contentHeight > height

                section.property: view.searching ? "" : "section"
                section.criteria: ViewSection.FullString
                section.delegate: Item {
                    required property string section

                    width: ListView.view.width
                    height: Math.round(28 * Theme.s)

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: Math.round(10 * Theme.s)
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(5 * Theme.s)
                        text: parent.section
                        color: Theme.fgMuted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSmall
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.4
                    }
                }

                delegate: Item {
                    id: row

                    required property int idx
                    readonly property var item: view.results[idx] || null
                    readonly property bool isCurrent: idx === view.current
                    readonly property bool hasIcon: item !== null && (item.kind === "app" || item.kind === "window")
                    readonly property string iconSource: hasIcon && item.icon ? Quickshell.iconPath(item.icon, true) : ""

                    width: ListView.view.width
                    height: view.rowHeight

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.controlRadius
                        color: row.isCurrent ? Theme.alpha(Theme.accentStrong, 0.42) : "transparent"
                    }

                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        property point last: Qt.point(-1, -1)
                        // Only real pointer motion selects, so the list does
                        // not jump under a resting cursor while typing.
                        onPositionChanged: function(mouse) {
                            if (last.x >= 0 && (Math.abs(mouse.x - last.x) > 1 || Math.abs(mouse.y - last.y) > 1))
                                view.current = row.idx;
                            last = Qt.point(mouse.x, mouse.y);
                        }
                        onExited: last = Qt.point(-1, -1)
                        onClicked: {
                            view.current = row.idx;
                            view.run(false);
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(10 * Theme.s)
                        anchors.rightMargin: Math.round(12 * Theme.s)
                        spacing: Math.round(12 * Theme.s)

                        // App icon, or a glyph tile for commands / missing icons.
                        Item {
                            Layout.preferredWidth: Math.round(28 * Theme.s)
                            Layout.preferredHeight: Math.round(28 * Theme.s)

                            IconImage {
                                anchors.fill: parent
                                visible: row.iconSource.length > 0
                                source: row.iconSource
                                asynchronous: true
                            }

                            Rectangle {
                                anchors.fill: parent
                                visible: row.iconSource.length === 0
                                radius: Math.round(7 * Theme.s)
                                color: row.isCurrent ? Theme.alpha(Theme.shell, 0.35) : Theme.raised

                                Text {
                                    anchors.centerIn: parent
                                    text: !row.item ? ""
                                        : row.item.glyph ? row.item.glyph
                                        : row.item.title.length > 0 ? row.item.title[0].toUpperCase() : "?"
                                    color: row.item && row.item.danger ? Theme.red : Theme.accent
                                    font.family: Theme.font
                                    font.pixelSize: Math.round(15 * Theme.s)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(1 * Theme.s)

                            Text {
                                Layout.fillWidth: true
                                text: row.item ? view.highlight(row.item.title, row.item.hits) : ""
                                textFormat: Text.StyledText
                                color: Theme.fg
                                elide: Text.ElideRight
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: row.item ? row.item.subtitle : ""
                                color: row.isCurrent ? Theme.alpha(Theme.fg, 0.72) : Theme.fgMuted
                                elide: Text.ElideRight
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSmall
                            }
                        }

                        // Kind when resting; the Enter action when selected.
                        Text {
                            visible: !row.isCurrent && view.searching
                            text: !row.item ? ""
                                : row.item.kind === "app" ? "Application"
                                : row.item.kind === "window" ? "Window"
                                : row.item.kind === "calc" ? "Calculator"
                                : "Command"
                            color: Theme.alpha(Theme.fgMuted, 0.75)
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSmall
                        }

                        RowLayout {
                            visible: row.isCurrent
                            spacing: Math.round(6 * Theme.s)

                            Text {
                                text: Launcher.verb(row.item)
                                color: Theme.alpha(Theme.fg, 0.85)
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSmall
                            }

                            Keycap { label: "↵" }
                        }
                    }
                }
            }

            // ---- nothing found -----------------------------------------------
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(22 * Theme.s)
                Layout.bottomMargin: Math.round(22 * Theme.s)
                visible: view.results.length === 0
                spacing: Math.round(4 * Theme.s)

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No results for “" + input.text.trim() + "”"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Try an app name, a window title, a command like “dnd”, or = 12*7"
                    color: Theme.fgMuted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSmall
                }
            }

            // ---- footer --------------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(34 * Theme.s)
                color: Theme.alpha(Theme.shell, 0.45)

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 1
                    color: Theme.border
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(16 * Theme.s)
                    anchors.rightMargin: Math.round(14 * Theme.s)
                    spacing: Math.round(14 * Theme.s)

                    Text {
                        Layout.fillWidth: true
                        text: !view.searching ? "Type to search · = for math" : view.results.length === 0 ? "" : view.results.length + (view.results.length === 1 ? " result" : " results")
                        color: Theme.fgMuted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSmall
                    }

                    Hint { keys: ["↑", "↓"]; label: "Select" }
                    Hint { keys: ["↵"]; label: view.selected ? Launcher.verb(view.selected) : "Open" }
                    Hint {
                        visible: view.selected !== null && view.selected.kind === "app" && view.selected.windows.length > 0
                        keys: ["Ctrl", "↵"]
                        label: "New window"
                    }
                    Hint { keys: ["Esc"]; label: "Close" }
                }
            }
        }
    }

    component Keycap: Rectangle {
        property string label: ""

        implicitWidth: Math.max(implicitHeight, capText.implicitWidth + Math.round(10 * Theme.s))
        implicitHeight: Math.round(18 * Theme.s)
        radius: Math.round(4 * Theme.s)
        color: Theme.alpha(Theme.fg, 0.08)
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.14)

        Text {
            id: capText
            anchors.centerIn: parent
            text: parent.label
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: Math.round(10 * Theme.s)
        }
    }

    component Hint: RowLayout {
        property var keys: []
        property string label: ""

        spacing: Math.round(4 * Theme.s)

        Repeater {
            model: parent.keys
            Keycap { required property string modelData; label: modelData }
        }

        Text {
            Layout.leftMargin: Math.round(2 * Theme.s)
            text: parent.label
            color: Theme.fgMuted
            font.family: Theme.font
            font.pixelSize: Theme.fontSmall
        }
    }
}
