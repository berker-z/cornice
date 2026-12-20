import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.components

// Watched git folders: what each is behind, ahead or holding uncommitted,
// with Pull for clean fast-forwards. The gear swaps the list for the
// settings view, where folders are added and removed.
Popover {
    id: pop

    implicitWidth: Math.round(420 * Theme.s)

    property bool editing: Repos.loaded && Repos.paths.length === 0
    property string expanded: ""
    property string draft: ""

    Component.onCompleted: Repos.check()

    function ago(d) {
        if (d.getTime() === 0)
            return "not checked yet";
        var min = Math.floor((Date.now() - d.getTime()) / 60000);
        return min < 1 ? "checked just now" : "checked " + min + " min ago";
    }

    component Chip: Rectangle {
        property string text: ""
        property color tint: Theme.fg

        implicitWidth: chipText.implicitWidth + Math.round(12 * Theme.s)
        implicitHeight: Math.round(20 * Theme.s)
        radius: Math.round(5 * Theme.s)
        color: Theme.raised

        Text {
            id: chipText
            anchors.centerIn: parent
            text: parent.text
            color: parent.tint
            font.family: Theme.font
            font.pixelSize: Theme.fontSmall
            font.features: { "tnum": 1 }
        }
    }

    // ---- list -----------------------------------------------------------------
    Header {
        visible: !pop.editing
        title: "Folders"
        subtitle: Repos.checking ? "checking…" : pop.ago(Repos.lastChecked)

        Button {
            icon: "󰑐"
            flat: true
            tooltip: "Check now"
            onClicked: Repos.check()
        }

        Button {
            icon: "󰒓"
            flat: true
            tooltip: "Watched folders"
            onClicked: pop.editing = true
        }
    }

    Card {
        visible: !pop.editing

        Repeater {
            model: Repos.entries

            delegate: ColumnLayout {
                id: entry

                required property var modelData
                readonly property var e: modelData
                readonly property bool hasDetail: e.incoming.length > 0 || e.systemBehind > 0
                readonly property bool open: pop.expanded === e.path && hasDetail

                Layout.fillWidth: true
                spacing: Math.round(2 * Theme.s)

                ListRow {
                    Layout.fillWidth: true
                    icon: e.state !== "ok" ? "󰀦"
                        : !e.fetched ? "󰀦"
                        : e.behind > 0 && e.ahead > 0 ? "󰓦"
                        : e.behind > 0 ? "󰁅"
                        : e.ahead > 0 ? "󰁝"
                        : e.dirty > 0 ? "󰏫"
                        : "󰄬"
                    title: e.name
                    subtitle: e.state === "missing" ? e.path + " · not on this machine"
                        : e.state === "notgit" ? e.path + " · not a git repository"
                        : e.state === "noupstream" ? e.path + " · no upstream branch"
                        : !e.fetched ? e.path + " · couldn't reach " + e.upstream.split("/")[0]
                        : e.path + " · " + e.branch + " → " + e.upstream
                    selected: entry.open
                    onClicked: if (entry.hasDetail) pop.expanded = entry.open ? "" : e.path

                    Chip { visible: e.behind > 0; text: "↓" + e.behind; tint: Theme.yellow }
                    Chip { visible: e.ahead > 0; text: "↑" + e.ahead; tint: Theme.accent }
                    Chip { visible: e.dirty > 0; text: "● " + e.dirty; tint: Theme.orange }
                    Chip { visible: e.systemBehind > 0 && e.behind === 0; text: "rebuild"; tint: Theme.purple }
                    Chip { visible: e.state === "ok" && !e.fetched; text: "stale"; tint: Theme.red }
                    Chip {
                        visible: e.state === "ok" && e.fetched && e.behind + e.ahead + e.dirty + e.systemBehind === 0
                        text: "in sync"
                        tint: Theme.green
                    }

                    Button {
                        visible: e.behind > 0
                        label: "Pull"
                        fill: Repos.canPull(e)
                        enabled: Repos.canPull(e)
                        opacity: enabled ? 1 : 0.4
                        tooltip: Repos.canPull(e) ? "" : "Not a clean fast-forward"
                        size: Math.round(24 * Theme.s)
                        labelSize: Theme.fontSmall
                        onClicked: Repos.pull(e)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Math.round(38 * Theme.s)
                    Layout.rightMargin: Math.round(8 * Theme.s)
                    Layout.bottomMargin: Math.round(4 * Theme.s)
                    visible: entry.open
                    spacing: Math.round(2 * Theme.s)

                    Repeater {
                        model: entry.e.incoming

                        delegate: Text {
                            required property string modelData
                            Layout.fillWidth: true
                            text: modelData
                            color: Theme.fgMuted
                            elide: Text.ElideRight
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSmall
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: entry.e.systemBehind > 0
                        text: "Running system is " + entry.e.systemBehind + " commit" + (entry.e.systemBehind === 1 ? "" : "s") + " behind " + entry.e.upstream
                        color: Theme.purple
                        elide: Text.ElideRight
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSmall
                    }
                }
            }
        }
    }

    // ---- settings -------------------------------------------------------------
    Header {
        visible: pop.editing
        title: "Watched folders"
        subtitle: "saved on this machine"

        Button {
            visible: Repos.paths.length > 0
            icon: "󰁍"
            flat: true
            tooltip: "Back"
            onClicked: pop.editing = false
        }
    }

    Card {
        visible: pop.editing

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.gap

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.controlHeight
                radius: Theme.controlRadius
                color: Theme.shell
                border.width: 1
                border.color: input.activeFocus ? Theme.accent : Theme.border

                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(10 * Theme.s)
                    anchors.rightMargin: Math.round(10 * Theme.s)
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.fg
                    selectionColor: Theme.accentStrong
                    selectedTextColor: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    clip: true
                    text: pop.draft
                    onTextEdited: {
                        pop.draft = text;
                        Repos.addError = "";
                    }
                    onAccepted: Repos.add(pop.draft)
                }

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(10 * Theme.s)
                    verticalAlignment: Text.AlignVCenter
                    visible: input.text.length === 0
                    text: "~/Projects/something"
                    color: Theme.alpha(Theme.fgMuted, 0.6)
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }
            }

            Button {
                label: "Add"
                icon: "󰐕"
                onClicked: Repos.add(pop.draft)
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: Math.round(4 * Theme.s)
            visible: Repos.addError.length > 0
            text: Repos.addError
            color: Theme.red
            font.family: Theme.font
            font.pixelSize: Theme.fontSmall
        }

        Repeater {
            model: Repos.paths

            delegate: ListRow {
                required property string modelData
                Layout.fillWidth: true
                icon: "󰉋"
                title: modelData

                Button {
                    icon: "󰆴"
                    flat: true
                    tooltip: "Stop watching"
                    size: Math.round(24 * Theme.s)
                    onClicked: Repos.remove(modelData)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: Math.round(8 * Theme.s)
            visible: Repos.paths.length === 0
            spacing: Theme.gap

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "No folders on this machine yet."
                color: Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
            }

            Button {
                Layout.alignment: Qt.AlignHCenter
                label: "Watch ~/dotfiles"
                icon: "󰊢"
                fill: true
                onClicked: Repos.add("~/dotfiles")
            }
        }
    }

    // Clear the field once a folder made it into the list.
    Connections {
        target: Repos
        function onPathsChanged() {
            if (Repos.paths.indexOf(pop.draft.trim().replace(/\/+$/, "")) >= 0)
                pop.draft = "";
        }
    }
}
