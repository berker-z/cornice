import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.components

// Now playing, the output picker (incl. one-click Bluetooth headphones) and
// the two audio sliders. The sliders are the same block the sidebar embeds.
Popover {
    id: pop

    implicitWidth: Math.round(360 * Theme.s)

    NowPlaying {
        Layout.fillWidth: true
    }

    Divider {}

    AudioOutputs {
        Layout.fillWidth: true
    }

    AudioControls {
        Layout.fillWidth: true
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gap

        Button {
            Layout.fillWidth: true
            icon: "󰕾"
            label: "Mixer"
            onClicked: {
                Panels.closeAll();
                Quickshell.execDetached(["pavucontrol"]);
            }
        }

        Button {
            Layout.fillWidth: true
            icon: ""
            label: "Wiremix"
            onClicked: {
                Panels.closeAll();
                Quickshell.execDetached(["kitty", "wiremix"]);
            }
        }
    }
}
