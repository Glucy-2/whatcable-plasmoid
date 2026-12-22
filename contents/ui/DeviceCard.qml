pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../code/utils.js" as Utils

Item {
    id: root

    required property int index
    required property string deviceKey
    required property bool justChanged
    required property int treeDepth
    required property string treeGuides
    required property string treePortTag

    property var entry: null
    property bool expanded: false
    property bool keyboardSelected: false
    property bool showRawSysfs: false
    property bool rawLoading: false
    property bool rawExpandedLocal: false
    property bool copiedOptimistic: false

    signal toggleRequested()
    signal focusRequested(int rowIndex)
    signal copySummaryRequested(string summaryText, string deviceTitle)
    signal onDemandRawRequested()

    readonly property string category: entry ? String(entry.category || "usb") : "usb"
    readonly property string headline: entry ? String(entry.headline || "") : ""
    readonly property string subtitle: entry ? String(entry.subtitle || "") : ""
    readonly property string iconName: entry ? String(entry.iconName || "drive-removable-media-usb") : "drive-removable-media-usb"
    readonly property bool connected: entry ? Boolean(entry.connected) : false
    readonly property bool isRootHub: entry ? Boolean(entry.isRootHub) : false
    readonly property bool isCharging: entry ? Boolean(entry.isCharging) : false
    readonly property bool hasWarning: entry ? Boolean(entry.hasWarning) : false
    readonly property string speedBadge: entry ? String(entry.speedBadge || "") : ""
    readonly property string powerBadge: entry ? String(entry.powerBadge || "") : ""
    readonly property string speedFallbackNote: entry ? String(entry.speedFallbackNote || "") : ""
    readonly property var rolePills: (entry && Array.isArray(entry.rolePills)) ? entry.rolePills : []
    readonly property var usbSpecRows: (entry && Array.isArray(entry.usbSpecRows)) ? entry.usbSpecRows : []
    readonly property var rawEntries: (entry && Array.isArray(entry.rawEntries)) ? entry.rawEntries : []
    readonly property var typecObj: entry ? entry.typec : null
    readonly property var cableObj: entry ? entry.cable : null
    readonly property var pdObj: entry ? entry.powerDelivery : null
    readonly property var chargingObj: entry ? entry.charging : null

    readonly property real treeStepPx: Math.round(Kirigami.Units.gridUnit * 1.1)
    readonly property real treeIndentPx: Math.min(Math.max(0, treeDepth), 4) * treeStepPx
    readonly property bool useBundledTypeCIcon: category === "typec" || iconName === "plug"
    readonly property bool rawSectionOpen: showRawSysfs || rawExpandedLocal

    readonly property color spineColor: {
        if (!connected) return "transparent";
        if (hasWarning) return Kirigami.Theme.neutralTextColor;
        if (isCharging) return Kirigami.Theme.positiveTextColor;
        return Kirigami.Theme.highlightColor;
    }

    function triggerCopy() {
        if (!entry) return;
        copiedOptimistic = true;
        copiedResetTimer.restart();
        copySummaryRequested(Utils.formatDeviceReport(entry), headline);
    }

    implicitHeight: cardRect.implicitHeight

    Behavior on implicitHeight {
        NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
    }

    Timer {
        id: copiedResetTimer
        interval: 1800
        onTriggered: root.copiedOptimistic = false
    }

    Item {
        visible: root.treeDepth > 0
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.treeIndentPx

        Repeater {
            model: Math.min(root.treeGuides.length, 4)
            delegate: Item {
                id: guideCol
                required property int index
                readonly property string ch: root.treeGuides.charAt(index)
                readonly property real centerX: Math.round(root.treeStepPx * 0.45)
                readonly property real midY: Math.round(Kirigami.Units.gridUnit * 1.45)

                x: index * root.treeStepPx
                width: root.treeStepPx
                height: parent.height

                Rectangle {
                    visible: guideCol.ch === "|" || guideCol.ch === "T" || guideCol.ch === "L"
                    width: 1
                    x: guideCol.centerX
                    anchors.top: parent.top
                    anchors.topMargin: -Kirigami.Units.smallSpacing
                    height: guideCol.ch === "L"
                        ? (guideCol.midY + Kirigami.Units.smallSpacing)
                        : (parent.height + Kirigami.Units.smallSpacing)
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
                }

                Rectangle {
                    visible: guideCol.ch === "T" || guideCol.ch === "L"
                    height: 1
                    x: guideCol.centerX
                    y: guideCol.midY
                    width: Math.max(4, parent.width - guideCol.centerX - 2)
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
                }
            }
        }
    }

    Rectangle {
        id: cardRect
        anchors.left: parent.left
        anchors.leftMargin: root.treeIndentPx
        anchors.right: parent.right
        implicitHeight: cardLayout.implicitHeight + Kirigami.Units.smallSpacing * (root.isRootHub ? 1.4 : 2.4)
        radius: Kirigami.Units.cornerRadius
        opacity: root.connected ? 1.0 : 0.70
        clip: true

        color: {
            if (root.isRootHub) return Qt.alpha(Kirigami.Theme.textColor, 0.025);
            if (root.justChanged) return Qt.alpha(Kirigami.Theme.highlightColor, 0.13);
            if (root.isCharging) return Qt.alpha(Kirigami.Theme.positiveTextColor, 0.055);
            if (root.category === "typec" && root.connected) return Qt.alpha(Kirigami.Theme.highlightColor, 0.05);
            return Qt.alpha(Kirigami.Theme.textColor, 0.04);
        }

        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

        border.width: root.keyboardSelected ? 2 : 1
        border.color: {
            if (root.keyboardSelected) return Kirigami.Theme.highlightColor;
            if (root.justChanged || headerHover.hovered || root.expanded) return Qt.alpha(Kirigami.Theme.highlightColor, 0.48);
            if (root.hasWarning) return Qt.alpha(Kirigami.Theme.neutralTextColor, 0.42);
            return Qt.alpha(Kirigami.Theme.textColor, 0.14);
        }

        Rectangle {
            visible: root.connected && !root.isRootHub
            width: 3
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            color: root.spineColor
            opacity: 0.85
        }

        ColumnLayout {
            id: cardLayout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Kirigami.Units.smallSpacing * (root.isRootHub ? 1.0 : 1.5)
            anchors.rightMargin: Kirigami.Units.smallSpacing * 1.2
            anchors.topMargin: Kirigami.Units.smallSpacing * (root.isRootHub ? 0.7 : 1.2)
            spacing: Kirigami.Units.smallSpacing

            Item {
                Layout.fillWidth: true
                implicitHeight: headerRow.implicitHeight

                HoverHandler {
                    id: headerHover
                    enabled: !root.isRootHub
                    cursorShape: root.isRootHub ? Qt.ArrowCursor : Qt.PointingHandCursor
                }

                TapHandler {
                    enabled: !root.isRootHub
                    onTapped: {
                        root.focusRequested(root.index);
                        root.toggleRequested();
                    }
                }

                RowLayout {
                    id: headerRow
                    anchors.fill: parent
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: root.useBundledTypeCIcon
                            ? Qt.resolvedUrl("../icons/typec-port.svg")
                            : (root.iconName || "drive-removable-media-usb")
                        isMask: root.useBundledTypeCIcon
                        color: !root.useBundledTypeCIcon
                            ? "transparent"
                            : (root.connected ? root.spineColor : Kirigami.Theme.disabledTextColor)
                        Layout.preferredWidth: root.isRootHub ? Kirigami.Units.iconSizes.small : Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Layout.preferredWidth
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            PlasmaComponents3.Label {
                                visible: root.treePortTag.length > 0
                                text: root.treePortTag
                                font.family: "monospace"
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                opacity: 0.62
                            }
                            PlasmaComponents3.Label {
                                text: root.headline
                                font.bold: true
                                font.pointSize: root.isRootHub ? Kirigami.Theme.smallFont.pointSize : Kirigami.Theme.defaultFont.pointSize
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            BadgePill {
                                visible: root.justChanged
                                text: "Updated"
                                tone: "accent"
                            }
                        }

                        PlasmaComponents3.Label {
                            visible: root.subtitle.length > 0
                            text: root.subtitle
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.72
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    BadgePill {
                        visible: root.powerBadge.length > 0
                        text: root.powerBadge
                        tone: root.hasWarning ? "warning" : (root.isCharging ? "positive" : "accent")
                    }

                    BadgePill {
                        visible: root.speedBadge.length > 0
                        text: root.speedBadge
                        tone: root.speedFallbackNote.length > 0
                            ? "warning"
                            : (root.speedBadge.indexOf("USB4") !== -1 ? "accent" : "neutral")
                    }

                    Kirigami.Icon {
                        visible: root.hasWarning && !root.chargingObj && root.speedFallbackNote.length === 0
                        source: "dialog-warning"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                        Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    }

                    PlasmaComponents3.ToolButton {
                        visible: !root.isRootHub
                        icon.name: "arrow-down"
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium + 8
                        implicitHeight: Kirigami.Units.iconSizes.smallMedium + 8
                        rotation: root.expanded ? 180 : 0
                        onClicked: {
                            root.focusRequested(root.index);
                            root.toggleRequested();
                        }

                        Behavior on rotation {
                            NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
                        }

                        PlasmaComponents3.ToolTip {
                            text: root.expanded
                                ? "Collapse details (Enter / Left)"
                                : "Inspect port, cable, and power details (Enter / Right)"
                        }
                    }
                }
            }

            InfoBanner {
                Layout.fillWidth: true
                visible: root.speedFallbackNote.length > 0
                tone: "warning"
                iconName: "dialog-warning"
                detail: root.speedFallbackNote
            }

            ChargingCard {
                Layout.fillWidth: true
                charging: root.chargingObj
                powerDelivery: root.pdObj
                powerSupply: root.typecObj ? root.typecObj.powerSupply : null
                expanded: root.expanded
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.expanded && !root.isRootHub
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Separator { Layout.fillWidth: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Flow {
                        Layout.fillWidth: true
                        visible: root.rolePills.length > 0
                        spacing: 4

                        Repeater {
                            model: root.rolePills
                            delegate: BadgePill {
                                required property var modelData
                                text: modelData.text
                                tone: modelData.tone
                            }
                        }
                    }

                    Item {
                        visible: root.rolePills.length === 0
                        Layout.fillWidth: true
                    }

                    PlasmaComponents3.ToolButton {
                        Layout.alignment: Qt.AlignTop
                        icon.name: root.copiedOptimistic ? "dialog-ok-apply" : "edit-copy"
                        text: root.copiedOptimistic ? "Copied" : "Copy Specs"
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        display: PlasmaComponents3.AbstractButton.TextBesideIcon
                        onClicked: root.triggerCopy()

                        PlasmaComponents3.ToolTip {
                            text: "Copy diagnostic summary for this connection (C)"
                        }
                    }
                }

                SpecGrid {
                    Layout.fillWidth: true
                    entries: root.usbSpecRows
                }

                CableDetails {
                    Layout.fillWidth: true
                    cable: root.cableObj
                    showMissingEmarkerNote: root.category === "typec" && root.connected
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.showRawSysfs || root.rawEntries.length > 0 || root.connected
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        visible: !root.showRawSysfs

                        PlasmaComponents3.ToolButton {
                            icon.name: root.rawExpandedLocal ? "arrow-up" : "arrow-down"
                            text: root.rawExpandedLocal
                                ? "Hide raw kernel attributes (sysfs)"
                                : (root.rawEntries.length > 0
                                    ? ("Show raw kernel attributes (" + root.rawEntries.length + ")")
                                    : "Show raw kernel attributes (sysfs)")
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.78
                            onClicked: {
                                root.rawExpandedLocal = !root.rawExpandedLocal;
                                if (root.rawExpandedLocal && root.rawEntries.length === 0) {
                                    root.onDemandRawRequested();
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.rawSectionOpen && (root.rawEntries.length > 0 || root.rawLoading)
                        spacing: 2

                        Kirigami.Separator {
                            visible: root.showRawSysfs
                            Layout.fillWidth: true
                        }
                        PlasmaComponents3.Label {
                            visible: root.showRawSysfs
                            text: "Raw Linux Kernel Attributes (sysfs)"
                            font.bold: true
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.72
                        }
                        PlasmaComponents3.Label {
                            visible: root.rawEntries.length === 0 && root.rawLoading
                            text: "Loading raw sysfs attributes…"
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.65
                        }

                        Repeater {
                            model: (root.expanded && root.rawSectionOpen) ? root.rawEntries : []
                            delegate: PlasmaComponents3.Label {
                                required property var modelData
                                Layout.fillWidth: true
                                text: modelData.key + " = " + modelData.value
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.family: "monospace"
                                opacity: 0.75
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                    }
                }
            }
        }
    }
}
