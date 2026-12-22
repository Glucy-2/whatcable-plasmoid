pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../code/utils.js" as Utils

ColumnLayout {
    id: root

    property var cable: null
    property bool showMissingEmarkerNote: false

    readonly property bool hasCable: Boolean(cable && typeof cable === "object")
    readonly property bool hasCertXid: Boolean(hasCable && cable.certificationXid !== null && cable.certificationXid !== undefined)
    readonly property var vdo: (hasCable && cable.vdo && typeof cable.vdo === "object") ? cable.vdo : null
    readonly property var activeCable: (hasCable && cable.activeCable && typeof cable.activeCable === "object") ? cable.activeCable : null
    readonly property var identity: (hasCable && cable.identity && typeof cable.identity === "object") ? cable.identity : null
    readonly property var trustNotes: (hasCable && Array.isArray(cable.trustNotes)) ? cable.trustNotes : []

    readonly property string vendorDisplay: {
        if (!hasCable) return "";
        const name = String(cable.vendorName || "");
        const vid = String(cable.vendorId || "");
        const pid = identity && identity.productId ? String(identity.productId) : "";
        const idStr = (pid && pid !== "0x0000") ? (vid + ":" + pid.replace(/^0x/, "")) : vid;
        if (name && name.toLowerCase() !== vid.toLowerCase()) {
            return idStr ? (name + " (" + idStr + ")") : name;
        }
        return vid.toLowerCase() === "0x0000" ? "Unassigned (0x0000)" : idStr;
    }

    readonly property string powerSpecText: {
        if (!hasCable) return "";
        const parts = [];
        if (typeof cable.maxWatts === "number" && cable.maxWatts > 0) parts.push("Up to " + cable.maxWatts + " W");
        if (typeof cable.ratedVbusVolts === "number" && cable.ratedVbusVolts > 0) parts.push(cable.ratedVbusVolts + " V");
        if (cable.current) parts.push(String(cable.current));
        return parts.join(" · ");
    }

    readonly property string speedSpecText: {
        if (!hasCable) return "";
        if (cable.speed) return String(cable.speed);
        return (vdo && vdo.speedReserved) ? ("Reserved speed code (" + vdo.speedEncoded + ")") : "";
    }

    readonly property string activeProtocolsText: {
        if (!activeCable) return "";
        const protos = [];
        if (activeCable.usb4Supported) {
            protos.push(activeCable.usb4Asymmetric ? "USB4 (Asymmetric)" : "USB4");
        }
        if (activeCable.usb32Supported) {
            protos.push("USB 3.2 " + (activeCable.gen2OrHigher ? "Gen 2+" : "Gen 1") + (activeCable.twoLanes ? " (Dual-Lane x2)" : ""));
        }
        if (activeCable.usb2Supported) protos.push("USB 2.0");
        return protos.join(", ");
    }

    readonly property string activeHardwareText: {
        if (!activeCable) return "";
        const parts = [
            activeCable.physicalConnection === "optical" ? "Optical Fiber" : "Copper Wire",
            activeCable.activeElement === "re-timer" ? "Signal Re-timer" : "Signal Re-driver"
        ];
        if (activeCable.opticallyIsolated) parts.push("Optically Isolated");
        if (typeof activeCable.maxOperatingTempC === "number" && activeCable.maxOperatingTempC > 0) {
            parts.push("Max operating temp " + activeCable.maxOperatingTempC + " °C");
        }
        if (typeof activeCable.shutdownTempC === "number" && activeCable.shutdownTempC > 0) {
            parts.push("Thermal shutdown at " + activeCable.shutdownTempC + " °C");
        }
        return parts.join(" · ");
    }

    readonly property var specRows: [
        { label: "Max Power Rating", value: powerSpecText, bold: true },
        { label: "Max Data Speed", value: speedSpecText },
        { label: "Manufacturer", value: vendorDisplay },
        { label: "Length / Latency", value: (vdo && vdo.latency) ? String(vdo.latency) : "" },
        { label: "Connector & Wiring", value: [hasCable && cable.plugType, vdo && vdo.termination].filter(Boolean).join(" · ") },
        { label: "Signal Hardware", value: activeHardwareText },
        { label: "Supported Protocols", value: activeProtocolsText },
        { label: "USB-IF Cert ID (XID)", value: (cable && hasCertXid) ? String(cable.certificationXid) : "", mono: true, noWrap: true }
    ]

    visible: hasCable || showMissingEmarkerNote
    spacing: Kirigami.Units.smallSpacing

    InfoBanner {
        Layout.fillWidth: true
        visible: !root.hasCable && root.showMissingEmarkerNote
        tone: "neutral"
        iconName: "dialog-information"
        title: "No Cable E-Marker Chip Reported"
        detail: "Standard passive USB-C cables rated up to 60 W (3 A, USB 2.0) do not require an E-Marker chip, or the host controller does not expose cable identity."
    }

    Rectangle {
        Layout.fillWidth: true
        visible: root.hasCable
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.06)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.22)
        implicitHeight: innerLayout.implicitHeight + Kirigami.Units.smallSpacing * 2

        ColumnLayout {
            id: innerLayout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            Flow {
                Layout.fillWidth: true
                spacing: 4

                PlasmaComponents3.Label {
                    text: "Cable Capabilities (E-Marker Chip)"
                    font.bold: true
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    rightPadding: Kirigami.Units.smallSpacing
                }
                BadgePill {
                    text: root.hasCable ? Utils.cableTypeLabel(root.cable.type) : ""
                    tone: (root.hasCable && root.cable.type === "active") ? "accent" : "neutral"
                }
                BadgePill {
                    visible: Boolean(root.vdo && root.vdo.eprCapable)
                    text: "EPR · Up to 240 W"
                    tone: "positive"
                }
                BadgePill {
                    visible: Boolean(root.activeCable && root.activeCable.usb4Supported)
                    text: "USB4"
                    tone: "accent"
                }
                BadgePill {
                    visible: Boolean(root.hasCable && root.cable.pdRevision)
                    text: (root.hasCable && root.cable.pdRevision) ? ("USB-PD " + root.cable.pdRevision) : ""
                    tone: "neutral"
                }
                BadgePill {
                    visible: root.hasCertXid
                    text: "USB-IF Certified"
                    tone: "positive"
                }
            }

            SpecGrid {
                Layout.fillWidth: true
                entries: root.specRows
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.trustNotes.length > 0
                spacing: 4

                Repeater {
                    model: root.trustNotes
                    delegate: InfoBanner {
                        required property var modelData
                        readonly property bool isUnusual: Boolean(modelData && modelData.severity === "unusual")
                        Layout.fillWidth: true
                        tone: isUnusual ? "warning" : "accent"
                        iconName: isUnusual ? "dialog-warning" : "dialog-information"
                        title: (modelData && modelData.title) ? String(modelData.title) : ""
                        detail: (modelData && modelData.detail) ? String(modelData.detail) : ""
                    }
                }
            }
        }
    }
}
