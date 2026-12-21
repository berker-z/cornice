import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.components
import qs.popovers

// Control centre. Only things that are not one click away on the bar:
// the toggle grid, sliders, now playing, notifications, theme.
Rectangle {
    id: side

    property real maxHeight: 0

    implicitHeight: Math.min(maxHeight > 0 ? maxHeight : 1e9, content.implicitHeight + Theme.pad * 2)
    radius: Theme.popoverRadius
    color: Theme.surface
    border.width: 1
    border.color: Theme.border
    clip: true

    Component.onCompleted: Notifs.refresh()

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: Theme.pad
        contentHeight: content.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ColumnLayout {
            id: content
            width: parent.width
            spacing: Theme.pad

            Header {
                Layout.fillWidth: true
                title: "Control centre"
                subtitle: Qt.formatDateTime(new Date(), "dddd, d MMMM") + (Battery.present ? "  ·  " + Battery.icon + " " + Battery.percent + "%, " + Battery.timeText : "")

                Button {
                    icon: "󰒓"
                    flat: true
                    tooltip: "Cornice settings"
                    onClicked: Settings.open(Panels.monitor)
                }

                Button {
                    icon: "󰅖"
                    flat: true
                    onClicked: Panels.closeAll()
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: Theme.gap
                columnSpacing: Theme.gap

                Toggle {
                    Layout.fillWidth: true
                    icon: Wifi.icon
                    label: "Wi-Fi"
                    checked: Wifi.enabled
                    stateText: Wifi.enabled ? (Wifi.ssid.length > 0 ? Wifi.ssid : "On") : "Off"
                    onClicked: Wifi.toggle()
                }

                Toggle {
                    Layout.fillWidth: true
                    icon: Bt.powered ? "󰂯" : "󰂲"
                    label: "Bluetooth"
                    checked: Bt.powered
                    enabled: Bt.adapter !== null
                    stateText: !Bt.powered ? "Off" : (Bt.connectedCount > 0 ? Bt.connectedCount + " connected" : "On")
                    onClicked: Bt.toggle()
                }

                Toggle {
                    Layout.fillWidth: true
                    icon: "󰦝"
                    label: "Exit node"
                    checked: Status.vpn
                    busy: Status.exitBusy
                    enabled: Status.exitNodes.length > 0
                    stateText: Status.exitNodes.length === 0 ? "None available" : (Status.exitNode ? Status.exitNode.name : "Off")
                    onClicked: Status.toggleExitNode()
                }

                Toggle {
                    Layout.fillWidth: true
                    icon: Status.dnd ? "󰂛" : "󰂚"
                    label: "Do not disturb"
                    checked: Status.dnd
                    onClicked: Status.toggleDnd()
                }

                Toggle {
                    Layout.fillWidth: true
                    icon: "󰅶"
                    label: "Keep awake"
                    checked: Status.keepAwake
                    stateText: Status.keepAwake ? "Idle blocked" : "Off"
                    onClicked: Status.toggleKeepAwake()
                }

                Toggle {
                    Layout.fillWidth: true
                    icon: Audio.micMuted ? "󰍭" : "󰍬"
                    label: "Microphone"
                    checked: !Audio.micMuted
                    enabled: Audio.sourceReady
                    stateText: Audio.micMuted ? "Muted" : Audio.micPct + "%"
                    onClicked: Audio.toggleMicMute()
                }
            }

            Card {
                padding: Theme.pad
                AudioControls { Layout.fillWidth: true }
            }

            Card {
                padding: Theme.pad
                NowPlaying { Layout.fillWidth: true }
            }

            Header {
                Layout.fillWidth: true
                title: "Notifications"
                subtitle: Notifs.count === 0 ? "Nothing new" : Notifs.count + (Notifs.count === 1 ? " item" : " items")

                Button {
                    icon: "󰆴"
                    flat: true
                    danger: true
                    enabled: Notifs.count > 0
                    onClicked: Notifs.dismissAll()
                }

                Button {
                    icon: Panels.notifsCollapsed ? "󰅀" : "󰅃"
                    flat: true
                    onClicked: Panels.notifsCollapsed = !Panels.notifsCollapsed
                }
            }

            NotificationList {
                Layout.fillWidth: true
                visible: !Panels.notifsCollapsed
            }

            Header {
                Layout.fillWidth: true
                title: "Size"
                subtitle: Math.round(Theme.userScale * 100) + "% · this machine"

                Button {
                    visible: Math.round(Theme.userScale * 100) !== 100
                    icon: "󰑓"
                    flat: true
                    tooltip: "Reset to 100%"
                    onClicked: Theme.setScale(1)
                }

                Button {
                    icon: "󰍴"
                    enabled: Theme.userScale > Theme.minUserScale + 0.001
                    onClicked: Theme.stepScale(-1)
                }

                Button {
                    icon: "󰐕"
                    enabled: Theme.userScale < Theme.maxUserScale - 0.001
                    onClicked: Theme.stepScale(1)
                }
            }

            Header {
                Layout.fillWidth: true
                title: "Theme"
                subtitle: Theme.options.find(function(o) { return o.id === Theme.name; }).label
            }

            ThemePicker {
                Layout.fillWidth: true
            }
        }
    }
}
