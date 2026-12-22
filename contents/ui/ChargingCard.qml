pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../code/utils.js" as Utils

ColumnLayout {
    id: root

    property var charging: null
    property var powerDelivery: null
    property var powerSupply: null
    property bool expanded: false

    readonly property bool hasChargingVerdict: Boolean(charging && typeof charging === "object")
    readonly property var pdoList: (powerDelivery && Array.isArray(powerDelivery.sourceCapabilities))
        ? powerDelivery.sourceCapabilities
        : []
    readonly property bool hasPdos: pdoList.length > 0
    readonly property bool isCharger: Boolean(powerDelivery && powerDelivery.isCharger)
    readonly property bool isWarning: Boolean(hasChargingVerdict && charging.isWarning)
    readonly property color bannerColor: isWarning
        ? Kirigami.Theme.neutralTextColor
        : Kirigami.Theme.positiveTextColor

    readonly property int chargerMaxW: {
        if (hasChargingVerdict && typeof charging.chargerMaxW === "number" && charging.chargerMaxW > 0) {
            return charging.chargerMaxW;
        }
        return (powerDelivery && typeof powerDelivery.maxPowerMW === "number" && powerDelivery.maxPowerMW > 0)
            ? Math.round(powerDelivery.maxPowerMW / 1000)
            : 0;
    }

    readonly property int negotiatedW: {
        if (hasChargingVerdict && typeof charging.negotiatedW === "number") {
            return charging.negotiatedW;
        }
        return (powerSupply && powerSupply.online && typeof powerSupply.negotiatedPowerMW === "number")
            ? Math.round(powerSupply.negotiatedPowerMW / 1000)
            : -1;
    }

    readonly property int cableMaxW: (hasChargingVerdict && typeof charging.cableMaxW === "number") ? charging.cableMaxW : -1
    readonly property bool hasCableCeilingOnBar: chargerMaxW > 0 && cableMaxW > 0 && cableMaxW < chargerMaxW
    readonly property string liveContractText: Utils.formatLivePowerSupply(powerSupply)

    readonly property string batteryText: {
        const b = hasChargingVerdict && charging.battery;
        if (!b || typeof b !== "object") {
            return "";
        }
        const parts = [];
        if (typeof b.capacityPercent === "number") parts.push(b.capacityPercent + "%");
        if (b.status) parts.push(Utils.batteryStatusLabel(b.status));
        if (typeof b.chargeLimitPercent === "number" && b.chargeLimitPercent > 0 && b.chargeLimitPercent < 100) {
            parts.push(b.chargeLimitPercent + "% Charge Limit");
        }
        return parts.join(" · ");
    }

    visible: hasChargingVerdict || (expanded && hasPdos)
    spacing: Kirigami.Units.smallSpacing

    Rectangle {
        Layout.fillWidth: true
        visible: root.hasChargingVerdict
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(root.bannerColor, 0.11)
        border.width: 1
        border.color: Qt.alpha(root.bannerColor, 0.28)
        implicitHeight: verdictLayout.implicitHeight + Kirigami.Units.smallSpacing * 1.8

        ColumnLayout {
            id: verdictLayout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Kirigami.Units.smallSpacing * 0.9
            spacing: Kirigami.Units.smallSpacing * 0.75

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: root.isWarning ? "dialog-warning" : "dialog-positive"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }

                PlasmaComponents3.Label {
                    text: (root.charging && root.charging.summary) ? String(root.charging.summary) : "USB-C Power Delivery Status"
                    font.bold: true
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                BadgePill {
                    text: root.charging ? Utils.bottleneckLabel(root.charging.bottleneck) : ""
                    tone: root.isWarning ? "warning" : "positive"
                }
            }

            PlasmaComponents3.Label {
                visible: (root.isWarning || root.expanded) && Boolean(root.charging && root.charging.detail)
                text: (root.charging && root.charging.detail) ? String(root.charging.detail) : ""
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.86
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.chargerMaxW > 0 && root.negotiatedW >= 0
                spacing: 3

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    implicitHeight: 6

                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                    }

                    Rectangle {
                        width: (root.chargerMaxW > 0 && root.negotiatedW > 0)
                            ? parent.width * Math.min(1.0, Math.max(0.04, root.negotiatedW / root.chargerMaxW))
                            : 0
                        height: parent.height
                        radius: 3
                        color: root.bannerColor

                        Behavior on width {
                            NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
                        }
                    }

                    Rectangle {
                        visible: root.hasCableCeilingOnBar
                        width: 2
                        height: parent.height + 4
                        y: -2
                        x: root.chargerMaxW > 0
                            ? Math.max(0, Math.min(parent.width - 2, parent.width * (root.cableMaxW / root.chargerMaxW) - 1))
                            : 0
                        radius: 1
                        color: Kirigami.Theme.negativeTextColor
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    visible: root.expanded
                    spacing: Kirigami.Units.largeSpacing

                    PlasmaComponents3.Label {
                        visible: root.negotiatedW >= 0
                        text: "Negotiated: " + root.negotiatedW + " W"
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.bold: true
                    }
                    PlasmaComponents3.Label {
                        visible: root.cableMaxW > 0
                        text: "Cable Ceiling: " + root.cableMaxW + " W"
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.82
                    }
                    PlasmaComponents3.Label {
                        visible: root.chargerMaxW > 0
                        text: "Charger Max: " + root.chargerMaxW + " W"
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.82
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                visible: root.expanded && (root.liveContractText.length > 0 || root.batteryText.length > 0)
                spacing: Kirigami.Units.smallSpacing

                BadgePill {
                    visible: root.liveContractText.length > 0
                    text: "Live Supply: " + root.liveContractText
                    tone: "accent"
                }
                BadgePill {
                    visible: root.batteryText.length > 0
                    iconName: "battery-080-charging"
                    text: "Battery: " + root.batteryText
                    tone: "neutral"
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: root.expanded && root.hasPdos
        spacing: 4

        RowLayout {
            Layout.fillWidth: true

            PlasmaComponents3.Label {
                text: root.isCharger ? "Charger Power Profiles (USB-PD)" : "Partner Power Profiles (Not Drawing Power)"
                font.bold: true
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.85
                Layout.fillWidth: true
            }
            PlasmaComponents3.Label {
                visible: root.chargerMaxW > 0
                text: "Max " + root.chargerMaxW + " W"
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.65
            }
        }

        Repeater {
            model: root.expanded ? root.pdoList : []

            delegate: Rectangle {
                id: pdoRow
                required property var modelData
                required property int index

                readonly property bool isActivePdo: Boolean(modelData && modelData.active)
                readonly property int pdoNum: (modelData && modelData.index !== undefined) ? Number(modelData.index) : (index + 1)

                Layout.fillWidth: true
                radius: Kirigami.Units.cornerRadius
                color: isActivePdo
                    ? Qt.alpha(Kirigami.Theme.positiveTextColor, 0.14)
                    : Qt.alpha(Kirigami.Theme.textColor, 0.04)
                border.width: isActivePdo ? 1 : 0
                border.color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.40)
                implicitHeight: pdoRowLayout.implicitHeight + 8

                RowLayout {
                    id: pdoRowLayout
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Kirigami.Units.smallSpacing
                    anchors.rightMargin: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents3.Label {
                        text: "#" + pdoRow.pdoNum
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.family: "monospace"
                        opacity: pdoRow.isActivePdo ? 1.0 : 0.6
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 1.4
                    }
                    BadgePill {
                        text: Utils.formatPdoType(pdoRow.modelData ? pdoRow.modelData.type : "Fixed")
                        tone: pdoRow.isActivePdo ? "positive" : "neutral"
                    }
                    PlasmaComponents3.Label {
                        text: Utils.formatPdoVoltage(pdoRow.modelData) + " @ " + Utils.formatPdoCurrent(pdoRow.modelData)
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.bold: pdoRow.isActivePdo
                        Layout.fillWidth: true
                    }
                    PlasmaComponents3.Label {
                        text: Utils.formatPdoPower(pdoRow.modelData)
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.bold: true
                        color: pdoRow.isActivePdo ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.textColor
                    }
                    BadgePill {
                        visible: pdoRow.isActivePdo
                        text: "In Use"
                        tone: "positive"
                    }
                }
            }
        }
    }
}
