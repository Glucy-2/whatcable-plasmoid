pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

FormCard.FormCardPage {
    id: root

    bottomPadding: Kirigami.Units.largeSpacing

    property alias cfg_showTrayWattage: showTrayWattageSwitch.checked
    property alias cfg_independentPopup: independentPopupSwitch.checked
    property alias cfg_showEmptyPorts: showEmptySwitch.checked
    property alias cfg_showHubs: showHubsSwitch.checked
    property alias cfg_showHubTree: showHubTreeSwitch.checked
    property alias cfg_includeRawSysfs: includeRawSwitch.checked

    FormCard.FormHeader {
        title: "Panel & Tray Icon"
    }

    FormCard.FormCard {
        autoSeparators: true

        FormCard.FormSwitchDelegate {
            id: showTrayWattageSwitch
            text: "Show negotiated charging wattage"
            description: "Display a live wattage badge (e.g. 65W) on the panel or system tray icon while charging."
        }

        FormCard.FormSwitchDelegate {
            id: independentPopupSwitch
            text: "Independent popup size (System Tray)"
            description: "Open in a dedicated resizable popup when clicked on the System Tray bar so resizing WhatCable never affects Network, Bluetooth, or other tray widgets."
        }
    }

    FormCard.FormHeader {
        title: "Device List"
    }

    FormCard.FormCard {
        autoSeparators: true

        FormCard.FormSwitchDelegate {
            id: showEmptySwitch
            text: "Show empty USB-C ports"
            description: "Include disconnected Type-C ports with no cable or device attached."
        }

        FormCard.FormSwitchDelegate {
            id: showHubsSwitch
            text: "Show USB hubs"
            description: "Include internal and external USB hubs in the device list."
        }

        FormCard.FormSwitchDelegate {
            id: showHubTreeSwitch
            enabled: showHubsSwitch.checked
            text: "Indent devices under parent hub (tree view)"
            description: "Group USB devices under their bus root hub and parent hubs, matching lsusb tree topology."
        }
    }

    FormCard.FormHeader {
        title: "Diagnostics"
    }

    FormCard.FormCard {
        autoSeparators: true

        FormCard.FormSwitchDelegate {
            id: includeRawSwitch
            text: "Always include raw kernel attributes (sysfs)"
            description: "Fetch raw Linux sysfs fields on every scan instead of loading them on demand inside expanded cards."
        }
    }
}
