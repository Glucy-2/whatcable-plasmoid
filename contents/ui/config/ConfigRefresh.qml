pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

FormCard.FormCardPage {
    id: root

    bottomPadding: Kirigami.Units.largeSpacing

    property alias cfg_watchUdevEvents: watchUdevSwitch.checked
    property alias cfg_eventDebounceMs: debounceSpin.value
    property alias cfg_refreshIntervalSec: refreshSpin.value
    property alias cfg_backgroundRefreshSec: bgRefreshSpin.value

    FormCard.FormHeader {
        title: "Hardware Hotplug Detection"
    }

    FormCard.FormCard {
        autoSeparators: true

        FormCard.FormSwitchDelegate {
            id: watchUdevSwitch
            text: "Auto-refresh on hardware changes"
            description: "Listen to Linux udev netlink events with zero idle CPU usage whenever USB devices, cables, or chargers change."
        }

        FormCard.FormSpinBoxDelegate {
            id: debounceSpin
            enabled: watchUdevSwitch.checked
            label: "Quiet window (debounce)"
            description: "Wait after the last udev event so USB enumeration and USB-PD power negotiation settle before scanning. 400 ms is recommended."
            from: 150
            to: 2000
            stepSize: 50
            textFromValue: (val, loc) => val + " ms"
            valueFromText: (txt, loc) => {
                const n = parseInt(txt, 10);
                return isNaN(n) ? 400 : n;
            }
        }
    }

    FormCard.FormHeader {
        title: "Periodic Polling"
    }

    FormCard.FormCard {
        autoSeparators: true

        FormCard.FormSpinBoxDelegate {
            id: refreshSpin
            label: "While popup is open"
            description: value === 0
                ? "Periodic polling disabled — refreshes only on hardware events and manual refresh."
                : "Periodically re-scan while the widget popup is open to track live voltage and current drift."
            from: 0
            to: 60
            stepSize: 1
            textFromValue: (val, loc) => val === 0 ? "Off" : (val === 1 ? "1 second" : val + " seconds")
            valueFromText: (txt, loc) => {
                const n = parseInt(txt, 10);
                return isNaN(n) ? 0 : n;
            }
        }

        FormCard.FormSpinBoxDelegate {
            id: bgRefreshSpin
            label: "While popup is closed (background)"
            description: value === 0
                ? "Off — hotplug detection already handles plug and unplug events for the tray wattage badge."
                : "Re-scan in the background while collapsed to keep the panel wattage badge updated."
            from: 0
            to: 300
            stepSize: 5
            textFromValue: (val, loc) => val === 0 ? "Off" : val + " seconds"
            valueFromText: (txt, loc) => {
                const n = parseInt(txt, 10);
                return isNaN(n) ? 0 : n;
            }
        }
    }
}
