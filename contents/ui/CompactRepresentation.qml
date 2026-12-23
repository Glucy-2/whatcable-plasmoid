pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

Item {
    id: root

    required property PlasmoidItem plasmoidItem
    required property WhatCableSource dataSource
    property bool inPanel: true
    property bool showTrayWattage: true
    property bool useStandalonePopup: false
    property bool standaloneExpanded: false

    signal toggleStandaloneRequested(bool open)

    readonly property bool isHorizontal: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
    readonly property bool isVertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool showWattBadge: showTrayWattage
        && dataSource.anyCharging
        && dataSource.totalChargingWatts > 0
    readonly property string wattText: dataSource.totalChargingWatts + "W"
    readonly property real iconEdge: Math.min(width, height)

    Layout.minimumWidth: isHorizontal ? height : Kirigami.Units.iconSizes.small
    Layout.maximumWidth: isHorizontal ? height : Infinity
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: isVertical ? width : Kirigami.Units.iconSizes.small
    Layout.maximumHeight: isVertical ? width : Infinity
    Layout.preferredHeight: Layout.minimumHeight

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true

        property bool wasExpanded: false

        onPressed: {
            wasExpanded = root.useStandalonePopup
                ? root.standaloneExpanded
                : root.plasmoidItem.expanded;
        }
        onClicked: {
            if (root.useStandalonePopup) {
                root.toggleStandaloneRequested(!wasExpanded);
            } else {
                root.plasmoidItem.expanded = !wasExpanded;
            }
        }
    }

    Kirigami.Icon {
        anchors.centerIn: parent
        width: root.iconEdge
        height: root.iconEdge
        source: root.inPanel ? "drive-removable-media-usb-symbolic" : "drive-removable-media-usb"
        active: mouseArea.containsMouse
    }

    // Compact corner wattage pill overlaid on the icon
    Rectangle {
        visible: root.showWattBadge
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        radius: 3
        color: root.dataSource.anyBottleneckWarning
            ? Kirigami.Theme.neutralTextColor
            : Kirigami.Theme.positiveTextColor
        implicitWidth: Math.min(parent.width, cornerWattLabel.implicitWidth + 4)
        implicitHeight: cornerWattLabel.implicitHeight + 1

        Text {
            id: cornerWattLabel
            anchors.centerIn: parent
            text: root.wattText
            font.pixelSize: Math.max(8, Math.round(root.iconEdge * 0.34))
            font.bold: true
            color: Kirigami.Theme.backgroundColor
        }
    }

    // Status indicator dot (warning or active charging when wattage badge is off)
    Rectangle {
        visible: !root.showWattBadge && (root.dataSource.anyWarning || root.dataSource.anyCharging)
        width: Math.max(6, Math.round(root.iconEdge * 0.28))
        height: width
        radius: width / 2
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 1
        color: root.dataSource.anyWarning
            ? Kirigami.Theme.neutralTextColor
            : Kirigami.Theme.positiveTextColor
        border.width: 1
        border.color: Kirigami.Theme.backgroundColor
    }
}
