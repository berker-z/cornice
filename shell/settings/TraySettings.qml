import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.components

// Which tray items sit in the bar and which go behind the overflow chevron.
ColumnLayout {
    id: page

    spacing: Math.round(10 * Theme.s)

    // Hidden ids whose app is not running right now, so they can still be
    // brought back.
    readonly property var absent: Settings.trayHidden.filter(function(key) {
        return !TrayItems.all.some(function(item) { return Settings.trayKey(item) === key; });
    })

    Header {
        Layout.fillWidth: true
        Layout.rightMargin: Math.round(36 * Theme.s)
        title: "Tray"
        subtitle: "Hidden icons move behind the 󰅀 at the end of the tray."
    }

    ListRow {
        Layout.fillWidth: true
        title: "Bring hidden icons back when they need attention"
        subtitle: "A message, an update, anything the app flags"
        onClicked: Settings.setTrayAttention(!Settings.trayAttention)

        Switch {
            checked: Settings.trayAttention
            onToggled: Settings.setTrayAttention(!Settings.trayAttention)
        }
    }

    Divider { Layout.fillWidth: true }

    Text {
        visible: TrayItems.all.length === 0 && page.absent.length === 0
        text: "No tray icons right now."
        color: Theme.fgMuted
        font.family: Theme.font
        font.pixelSize: Theme.fontSmall
    }

    Repeater {
        model: TrayItems.all

        ListRow {
            id: row

            required property var modelData
            readonly property string key: Settings.trayKey(modelData)
            readonly property bool shown: !Settings.isTrayHidden(key)

            Layout.fillWidth: true
            title: modelData.title || modelData.tooltipTitle || key
            subtitle: key + (modelData.status === TrayItems.needsAttention ? "  ·  needs attention" : "")
            onClicked: Settings.setTrayHidden(key, shown)

            leading: Image {
                width: Math.round(18 * Theme.s)
                height: width
                source: row.modelData.icon || ""
                sourceSize.width: 36
                sourceSize.height: 36
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: row.shown ? "In bar" : "Hidden"
                color: Theme.fgMuted
                font.family: Theme.font
                font.pixelSize: Theme.fontSmall
            }

            Switch {
                anchors.verticalCenter: parent.verticalCenter
                checked: row.shown
                onToggled: Settings.setTrayHidden(row.key, row.shown)
            }
        }
    }

    Repeater {
        model: page.absent

        ListRow {
            id: gone

            required property string modelData

            Layout.fillWidth: true
            icon: "󰀻"
            title: modelData
            subtitle: "Hidden, not running"

            Button {
                anchors.verticalCenter: parent.verticalCenter
                icon: "󰅖"
                flat: true
                tooltip: "Forget"
                size: Math.round(24 * Theme.s)
                onClicked: Settings.setTrayHidden(gone.modelData, false)
            }
        }
    }
}
