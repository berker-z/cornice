pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Power profile (Quiet / Balanced / Turbo) through power-profiles-daemon,
// which drives the ASUS platform_profile and the CPU EPP on the laptop; asusd
// applies the matching fan curve. Fn+F5 changes the same state, so the item
// follows it. `present` needs ppd with a performance profile, so the item
// never shows on the desktop. mock("balanced") previews it anywhere.
Singleton {
    id: pp

    property string mockClass: ""

    readonly property string reported: !PowerProfiles.hasPerformanceProfile ? "" : PowerProfiles.profile === PowerProfile.PowerSaver ? "quiet" : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
    readonly property string profile: mockClass.length > 0 ? mockClass : reported
    readonly property bool present: profile.length > 0

    readonly property string label: profile === "quiet" ? "Quiet" : profile === "balanced" ? "Balanced" : profile === "performance" ? "Turbo" : "?"
    readonly property string icon: profile === "quiet" ? "󰌪" : profile === "balanced" ? "󰾅" : profile === "performance" ? "󰓅" : "󰾆"

    function cycle() {
        if (mockClass.length > 0) {
            mockClass = mockClass === "quiet" ? "balanced" : mockClass === "balanced" ? "performance" : "quiet";
            return;
        }
        if (!PowerProfiles.hasPerformanceProfile)
            return;
        PowerProfiles.profile = profile === "quiet" ? PowerProfile.Balanced : profile === "balanced" ? PowerProfile.Performance : PowerProfile.PowerSaver;
    }

    // "quiet" / "balanced" / "performance", as `profile` reports them.
    function set(cls) {
        if (mockClass.length > 0) {
            mock(cls);
            return;
        }
        if (!PowerProfiles.hasPerformanceProfile)
            return;
        PowerProfiles.profile = cls === "quiet" ? PowerProfile.PowerSaver : cls === "performance" ? PowerProfile.Performance : PowerProfile.Balanced;
    }

    function mock(cls) {
        mockClass = cls === "quiet" || cls === "balanced" || cls === "performance" ? cls : "";
    }
}
