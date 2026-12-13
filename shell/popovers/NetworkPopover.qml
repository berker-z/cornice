import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.components

// Wi-Fi networks, Bluetooth devices, VPN. Each block is a card with a
// header row (icon, name, state, actions, switch) and a list underneath.
Popover {
    id: pop

    implicitWidth: Math.round(380 * Theme.s)

    property string expandedSsid: ""
    property string password: ""

    Component.onCompleted: {
        Wifi.wanted = true;
        Wifi.refresh();
    }
    Component.onDestruction: Wifi.wanted = false

    // ---- Wi-Fi ---------------------------------------------------------------
    Card {
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.gap

            Text {
                text: Wifi.icon
                color: Wifi.enabled ? Theme.accent : Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Math.round(17 * Theme.s)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: "Wi-Fi"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    font.weight: Font.DemiBold
                }

                Text {
                    Layout.fillWidth: true
                    text: Wifi.status.length > 0 ? Wifi.status
                        : !Wifi.enabled ? "Off"
                        : Wifi.connected ? Wifi.ssid + " · " + Wifi.signal + "%"
                        : "Not connected"
                    color: Theme.fgMuted
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSmall
                }
            }

            Button {
                icon: "󰑓"
                flat: true
                enabled: Wifi.enabled
                onClicked: Wifi.scan()
            }

            Switch {
                checked: Wifi.enabled
                onToggled: Wifi.toggle()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: Wifi.enabled
            spacing: Math.round(2 * Theme.s)

            Repeater {
                model: Wifi.networks.slice(0, 6)

                ColumnLayout {
                    id: net

                    required property var modelData

                    readonly property bool expanded: pop.expandedSsid === modelData.ssid

                    Layout.fillWidth: true
                    spacing: 0

                    ListRow {
                        Layout.fillWidth: true
                        icon: net.modelData.active ? "󰸞" : (Wifi.secured(net.modelData) ? "󰌾" : "")
                        title: net.modelData.ssid
                        subtitle: net.modelData.active ? "Connected" : (Wifi.secured(net.modelData) ? net.modelData.security : "Open")
                        trailingText: net.modelData.signal + "%"
                        selected: net.modelData.active
                        highlighted: net.expanded
                        onClicked: {
                            if (net.modelData.active) {
                                Wifi.disconnect();
                            } else if (Wifi.secured(net.modelData)) {
                                pop.expandedSsid = net.expanded ? "" : net.modelData.ssid;
                                pop.password = "";
                            } else {
                                Wifi.connect(net.modelData.ssid, "");
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: Math.round(10 * Theme.s)
                        Layout.rightMargin: Math.round(10 * Theme.s)
                        Layout.topMargin: Math.round(4 * Theme.s)
                        Layout.bottomMargin: Math.round(6 * Theme.s)
                        visible: net.expanded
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
                                echoMode: TextInput.Password
                                color: Theme.fg
                                selectionColor: Theme.accentStrong
                                selectedTextColor: Theme.fg
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                                clip: true
                                onTextEdited: pop.password = text
                                onAccepted: Wifi.connect(net.modelData.ssid, pop.password)
                                Component.onCompleted: if (net.expanded) forceActiveFocus()
                            }

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(10 * Theme.s)
                                verticalAlignment: Text.AlignVCenter
                                visible: input.text.length === 0
                                text: "Password (empty = use saved)"
                                color: Theme.alpha(Theme.fgMuted, 0.6)
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                            }
                        }

                        Button {
                            label: "Join"
                            icon: "󰌘"
                            onClicked: Wifi.connect(net.modelData.ssid, pop.password)
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.margins: Math.round(8 * Theme.s)
                visible: Wifi.networks.length === 0
                text: "No networks found"
                color: Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
            }
        }
    }

    // ---- Bluetooth -------------------------------------------------------------
    Card {
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.gap

            Text {
                text: Bt.powered ? (Bt.connectedCount > 0 ? "󰂱" : "󰂯") : "󰂲"
                color: Bt.powered ? Theme.accent : Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Math.round(17 * Theme.s)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: "Bluetooth"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    font.weight: Font.DemiBold
                }

                Text {
                    Layout.fillWidth: true
                    text: !Bt.adapter ? "No adapter"
                        : !Bt.powered ? "Off"
                        : Bt.scanning ? "Scanning…"
                        : Bt.connectedCount > 0 ? Bt.connectedCount + " connected"
                        : "Not connected"
                    color: Theme.fgMuted
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSmall
                }
            }

            Button {
                icon: "󰑓"
                flat: true
                enabled: Bt.powered
                active: Bt.scanning
                onClicked: Bt.toggleScan()
            }

            Switch {
                checked: Bt.powered
                enabled: Bt.adapter !== null
                onToggled: Bt.toggle()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: Bt.powered
            spacing: Math.round(2 * Theme.s)

            // Whole row and the button do the same thing; the button is
            // there so the action is visible, not hidden in grey text.
            Repeater {
                model: Bt.devices

                ListRow {
                    id: dev

                    required property var modelData
                    readonly property bool busy: Bt.busy(modelData)

                    Layout.fillWidth: true
                    icon: modelData.connected ? "󰂱" : "󰂯"
                    title: Bt.name(modelData)
                    subtitle: Bt.status(modelData)
                    selected: modelData.connected
                    onClicked: Bt.activate(modelData)

                    Button {
                        anchors.verticalCenter: parent.verticalCenter
                        size: Math.round(26 * Theme.s)
                        labelSize: Theme.fontSmall
                        enabled: !dev.busy
                        active: !dev.modelData.connected && !dev.busy
                        label: dev.busy ? "…" : dev.modelData.connected ? "Disconnect" : dev.modelData.paired ? "Connect" : "Pair"
                        onClicked: Bt.activate(dev.modelData)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.margins: Math.round(8 * Theme.s)
                visible: Bt.devices.length === 0
                text: Bt.scanning ? "Searching…" : "No devices — press 󰑓 to scan"
                color: Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Theme.fontSize
            }
        }
    }

    // ---- Tailscale exit nodes ----------------------------------------------------
    // Every exit node the tailnet offers, by machine name; pick one to route
    // through it, pick it again (or flip the switch) to go direct. Hidden
    // when Tailscale is absent or offers none.
    Card {
        visible: Status.exitNodes.length > 0

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.gap

            Text {
                text: "󰦝"
                color: Status.vpn ? Theme.accent : Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Math.round(17 * Theme.s)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: "Exit node"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                    font.weight: Font.DemiBold
                }

                Text {
                    Layout.fillWidth: true
                    text: Status.exitBusy ? "Switching…" : Status.exitNode ? "Via " + Status.exitNode.name : "Off · direct connection"
                    color: Theme.fgMuted
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSmall
                }
            }

            Switch {
                checked: Status.vpn
                enabled: !Status.exitBusy
                onToggled: Status.toggleExitNode()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(2 * Theme.s)

            Repeater {
                model: Status.exitNodes

                ListRow {
                    id: exitRow

                    required property var modelData

                    Layout.fillWidth: true
                    icon: modelData.active ? "󰦝" : "󰖟"
                    title: modelData.name
                    subtitle: modelData.active ? "Routing all traffic · " + modelData.ip
                        : modelData.online ? modelData.ip : "Offline"
                    selected: modelData.active
                    opacity: modelData.online || modelData.active ? 1 : 0.55
                    onClicked: if (!Status.exitBusy && (modelData.online || modelData.active)) Status.useExitNode(modelData.active ? null : modelData)

                    Button {
                        anchors.verticalCenter: parent.verticalCenter
                        size: Math.round(26 * Theme.s)
                        labelSize: Theme.fontSmall
                        enabled: !Status.exitBusy && (exitRow.modelData.online || exitRow.modelData.active)
                        active: !exitRow.modelData.active && exitRow.modelData.online
                        label: Status.exitBusy ? "…" : exitRow.modelData.active ? "Stop" : "Use"
                        onClicked: Status.useExitNode(exitRow.modelData.active ? null : exitRow.modelData)
                    }
                }
            }
        }
    }
}
