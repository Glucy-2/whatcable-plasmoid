pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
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

    readonly property bool showWattBadge: showTrayWattage
        && dataSource.anyCharging
        && dataSource.totalChargingWatts > 0
    readonly property string wattText: dataSource.totalChargingWatts + "W"
    readonly property bool wideLayout: showWattBadge && width >= height * 1.45

    Layout.minimumWidth: showWattBadge && inPanel
        ? implicitRow.implicitWidth + Kirigami.Units.smallSpacing * 2
        : Kirigami.Units.iconSizes.small
    Layout.preferredWidth: Layout.minimumWidth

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

    // Wide layout (when placed directly on a horizontal panel)
    RowLayout {
        id: implicitRow
        anchors.centerIn: parent
        visible: root.wideLayout
        spacing: 4

        Kirigami.Icon {
            source: root.inPanel ? "drive-removable-media-usb-symbolic" : "drive-removable-media-usb"
            active: mouseArea.containsMouse
            Layout.preferredWidth: Math.min(root.height, Kirigami.Units.iconSizes.smallMedium)
            Layout.preferredHeight: Layout.preferredWidth
        }

        PlasmaComponents3.Label {
            text: root.wattText
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.bold: true
            color: root.dataSource.anyBottleneckWarning
                ? Kirigami.Theme.neutralTextColor
                : Kirigami.Theme.positiveTextColor
        }
    }

    // Square / System Tray layout
    Item {
        anchors.fill: parent
        visible: !root.wideLayout

        Kirigami.Icon {
            anchors.fill: parent
            source: root.inPanel ? "drive-removable-media-usb-symbolic" : "drive-removable-media-usb"
            active: mouseArea.containsMouse
        }

        // Compact corner wattage pill in system tray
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
                font.pixelSize: Math.max(8, Math.round(root.height * 0.36))
                font.bold: true
                color: Kirigami.Theme.backgroundColor
            }
        }

        // Status indicator dot (warning or active charging when wattage badge is off)
        Rectangle {
            visible: !root.showWattBadge && (root.dataSource.anyWarning || root.dataSource.anyCharging)
            width: Math.max(6, Math.round(Math.min(parent.width, parent.height) * 0.28))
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
}
