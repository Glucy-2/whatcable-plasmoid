pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import "../code/utils.js" as Utils

PlasmaExtras.Representation {
    id: root

    required property WhatCableSource dataSource
    property bool inSystemTrayHeader: false
    property bool showPinButton: false
    property bool pinned: false
    property bool hasExternalConfigHost: false

    property bool commandBarOpen: false
    property bool shortcutsSheetOpen: false
    property bool legacyBannerDismissed: false
    property bool showSlowRefresh: false
    property int selectedIndex: -1

    signal configPatchRequested(var patch)
    signal togglePinRequested()
    signal openSettingsRequested()

    component ToolbarButton : PlasmaComponents3.ToolButton {
        id: tbBtn
        property string tip: ""
        PlasmaComponents3.ToolTip {
            visible: tbBtn.hovered && tbBtn.tip.length > 0
            text: tbBtn.tip
        }
    }

    component EdgePlaceholder : PlasmaExtras.PlaceholderMessage {
        anchors.centerIn: parent
        width: parent ? (parent.width - Kirigami.Units.largeSpacing * 2) : 0
    }

    readonly property bool showFilterButtonLabels: width >= Kirigami.Units.gridUnit * 23
    readonly property int hiddenEmptyPortCount: Math.max(0, dataSource.totalTypeCPorts - dataSource.connectedTypeCPorts)
    readonly property bool isSlashCommandMode: commandBarOpen && commandInput.text.trim().indexOf("/") === 0

    readonly property var slashCommands: [
        { cmd: "/refresh", label: "Scan ports & cables now" },
        { cmd: "/issues", label: "Focus bottlenecks & warnings" },
        { cmd: "/expand", label: "Expand all visible cards" },
        { cmd: "/collapse", label: "Collapse all cards" },
        { cmd: "/copy", label: "Copy full diagnostic report" },
        { cmd: "/empty", label: "Toggle empty USB-C ports" },
        { cmd: "/hubs", label: "Toggle USB hubs" },
        { cmd: "/tree", label: "Toggle USB hub tree indentation" },
        { cmd: "/raw", label: "Toggle raw kernel sysfs attributes" },
        { cmd: "/reset", label: "Reset filters & search" },
        { cmd: "/settings", label: "Open WhatCable settings" }
    ]

    readonly property var shortcutRows: [
        { label: "↑ / ↓ or J / K", value: "Move focus across connections", keyMono: true },
        { label: "Enter / ← / →", value: "Toggle, collapse, or expand card details", keyMono: true },
        { label: "/ or Ctrl+K", value: "Filter list or run /refresh, /copy, /issues, /expand…", keyMono: true },
        { label: "C / Ctrl+Shift+C", value: "Copy selected card or full diagnostic report", keyMono: true },
        { label: "E · R", value: "Expand/collapse all · Refresh", keyMono: true }
    ]

    readonly property var matchingSlashCommands: {
        if (!isSlashCommandMode) {
            return [];
        }
        const q = commandInput.text.trim().toLowerCase();
        return slashCommands.filter(item => item.cmd.indexOf(q) === 0 || item.label.toLowerCase().indexOf(q.slice(1)) !== -1);
    }

    readonly property string statusSubtitle: {
        if (!dataSource.initialized && dataSource.loading) {
            return "Scanning USB ports & cables…";
        }
        if (dataSource.cliMissing && !dataSource.hasData) {
            return "Backend CLI not installed";
        }
        const parts = [dataSource.totalConnectedCount + " active"];
        if (dataSource.anyCharging) {
            parts.push(dataSource.totalChargingWatts > 0 ? (dataSource.totalChargingWatts + " W in") : "Power in");
        }
        if (showSlowRefresh && dataSource.loading && dataSource.hasData) {
            parts.push("Refreshing…");
        } else if (dataSource.lastUpdatedText.length > 0) {
            parts.push(((dataSource.liveWatchActive || dataSource.lastTriggerReason === "event") ? "Live · " : "Updated ")
                + dataSource.lastUpdatedText);
        }
        return parts.join(" · ");
    }

    Connections {
        target: root.dataSource
        function onLoadingChanged() {
            if (root.dataSource.loading && root.dataSource.hasData) {
                slowRefreshTimer.restart();
            } else {
                slowRefreshTimer.stop();
                root.showSlowRefresh = false;
            }
        }
    }

    Timer {
        id: slowRefreshTimer
        interval: 450
        onTriggered: {
            if (root.dataSource.loading && root.dataSource.hasData) {
                root.showSlowRefresh = true;
            }
        }
    }

    function applyConfigPatch(patch) {
        if (!hasExternalConfigHost) {
            const keys = Object.keys(patch);
            for (let i = 0; i < keys.length; ++i) {
                const k = keys[i];
                if (k in dataSource) {
                    dataSource[k] = patch[k];
                }
            }
        }
        configPatchRequested(patch);
    }

    function copyToClipboard(text: string, feedbackMessage: string) {
        if (text && text.length > 0) {
            clipboardHelper.copyText(text);
            actionToast.showFeedback(feedbackMessage);
        }
    }

    function openCommandBar(prefill: string) {
        commandBarOpen = true;
        if (prefill && prefill.length > 0) {
            commandInput.text = prefill;
        }
        Qt.callLater(() => {
            commandInput.forceActiveFocus();
            commandInput.cursorPosition = commandInput.text.length;
        });
    }

    function closeCommandBar() {
        commandInput.text = "";
        dataSource.searchQuery = "";
        commandBarOpen = false;
        focusScope.forceActiveFocus();
    }

    function resetAllFilters() {
        dataSource.intentFilter = "all";
        closeCommandBar();
    }

    function toggleExpandAll() {
        if (deviceListView.count === 0) {
            return;
        }
        let allOpen = true;
        for (let i = 0; i < dataSource.model.count; ++i) {
            const row = dataSource.model.get(i);
            if (row.category !== "roothub" && !dataSource.isExpanded(row.deviceKey)) {
                allOpen = false;
                break;
            }
        }
        if (allOpen) {
            dataSource.collapseAllVisible();
        } else {
            dataSource.expandAllVisible();
        }
    }

    function focusFirstIssue() {
        if (dataSource.intentFilter === "issues") {
            dataSource.intentFilter = "all";
            return;
        }
        const key = dataSource.firstIssueDeviceKey();
        if (key) {
            for (let i = 0; i < dataSource.model.count; ++i) {
                if (dataSource.model.get(i).deviceKey === key) {
                    selectedIndex = i;
                    dataSource.setExpanded(key, true);
                    deviceListView.positionViewAtIndex(i, ListView.Contain);
                    return;
                }
            }
        }
        dataSource.intentFilter = "issues";
    }

    function executeSlashCommand(cmdName: string) {
        const clean = String(cmdName || "").trim().toLowerCase();
        closeCommandBar();

        switch (clean) {
        case "/refresh":
            dataSource.refresh(true, "manual");
            break;
        case "/issues":
            dataSource.intentFilter = (dataSource.intentFilter === "issues") ? "all" : "issues";
            if (dataSource.intentFilter === "issues") {
                commandBarOpen = true;
            }
            break;
        case "/expand":
            dataSource.expandAllVisible();
            break;
        case "/collapse":
            dataSource.collapseAllVisible();
            break;
        case "/copy":
            copySelectedOrAll(true);
            break;
        case "/empty":
            applyConfigPatch({ showEmptyPorts: !dataSource.showEmptyPorts });
            break;
        case "/hubs":
            applyConfigPatch({ showHubs: !dataSource.showHubs });
            break;
        case "/tree":
            applyConfigPatch({ showHubs: true, showHubTree: !dataSource.showHubTree });
            break;
        case "/raw":
            applyConfigPatch({ includeRawSysfs: !dataSource.includeRawSysfs });
            break;
        case "/reset":
            dataSource.intentFilter = "all";
            break;
        case "/settings":
            openSettingsRequested();
            break;
        }
    }

    function moveSelection(delta: int) {
        const count = dataSource.model.count;
        if (count <= 0) {
            selectedIndex = -1;
            return;
        }
        selectedIndex = selectedIndex < 0
            ? (delta >= 0 ? 0 : (count - 1))
            : Math.max(0, Math.min(count - 1, selectedIndex + delta));
        deviceListView.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function withSelectedDevice(actionFn) {
        if (selectedIndex >= 0 && selectedIndex < dataSource.model.count) {
            const row = dataSource.model.get(selectedIndex);
            if (row.category !== "roothub") {
                actionFn(row.deviceKey);
            }
            return true;
        }
        return false;
    }

    function copySelectedOrAll(forceAll: bool) {
        const count = dataSource.model.count;
        if (count <= 0) {
            return;
        }
        if (!forceAll && selectedIndex >= 0 && selectedIndex < count) {
            const row = dataSource.model.get(selectedIndex);
            const entry = dataSource.getEntry(row.deviceKey);
            copyToClipboard(entry ? Utils.formatDeviceReport(entry) : row.headline,
                            "Copied " + row.headline + " specs");
            return;
        }
        copyToClipboard(dataSource.formatVisibleReport(),
                        "Copied report for " + count + (count === 1 ? " connection" : " connections"));
    }

    collapseMarginsHint: true

    Layout.preferredWidth: Kirigami.Units.gridUnit * 26
    Layout.preferredHeight: Kirigami.Units.gridUnit * 31
    Layout.minimumWidth: Kirigami.Units.gridUnit * 19
    Layout.minimumHeight: Kirigami.Units.gridUnit * 16

    header: PlasmaExtras.PlasmoidHeading {
        contentItem: ColumnLayout {
            spacing: Kirigami.Units.smallSpacing * 0.8

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing * 0.75

                Kirigami.Icon {
                    visible: !root.inSystemTrayHeader
                    source: "drive-removable-media-usb"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    PlasmaComponents3.Label {
                        visible: !root.inSystemTrayHeader
                        text: "WhatCable"
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    PlasmaComponents3.Label {
                        text: root.statusSubtitle
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: root.inSystemTrayHeader ? 0.84 : 0.70
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                ToolbarButton {
                    visible: root.dataSource.issueCount > 0
                    icon.name: "dialog-warning"
                    text: root.dataSource.issueCount + (root.dataSource.issueCount === 1 ? " Issue" : " Issues")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.bold: true
                    checkable: true
                    checked: root.dataSource.intentFilter === "issues"
                    display: PlasmaComponents3.AbstractButton.TextBesideIcon
                    tip: root.dataSource.intentFilter === "issues"
                        ? "Show all connections"
                        : "Jump to active charging bottleneck or cable warning"
                    onClicked: root.focusFirstIssue()
                }

                ToolbarButton {
                    visible: root.dataSource.totalTypeCPorts > 0 || root.dataSource.showEmptyPorts
                    icon.source: Qt.resolvedUrl("../icons/typec-port.svg")
                    text: (!root.dataSource.showEmptyPorts && root.hiddenEmptyPortCount > 0)
                        ? ("Empty (" + root.hiddenEmptyPortCount + ")")
                        : "Empty"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    checkable: true
                    checked: root.dataSource.showEmptyPorts
                    display: root.showFilterButtonLabels
                        ? PlasmaComponents3.AbstractButton.TextBesideIcon
                        : PlasmaComponents3.AbstractButton.IconOnly
                    tip: root.dataSource.showEmptyPorts
                        ? "Hide empty USB-C ports with nothing plugged in"
                        : ("Show empty USB-C ports (" + root.hiddenEmptyPortCount + " currently hidden)")
                    onClicked: root.applyConfigPatch({ showEmptyPorts: !root.dataSource.showEmptyPorts })
                }

                ToolbarButton {
                    visible: root.dataSource.totalHubCount > 0 || root.dataSource.showHubs
                    icon.name: "network-wired"
                    text: (!root.dataSource.showHubs && root.dataSource.totalHubCount > 0)
                        ? ("Hubs (" + root.dataSource.totalHubCount + ")")
                        : "Hubs"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    checkable: true
                    checked: root.dataSource.showHubs
                    display: root.showFilterButtonLabels
                        ? PlasmaComponents3.AbstractButton.TextBesideIcon
                        : PlasmaComponents3.AbstractButton.IconOnly
                    tip: root.dataSource.showHubs
                        ? "Hide internal and external USB hubs"
                        : ("Show USB hubs (" + root.dataSource.totalHubCount + " hidden)")
                    onClicked: root.applyConfigPatch({ showHubs: !root.dataSource.showHubs })
                }

                ToolbarButton {
                    visible: root.dataSource.showHubs
                    icon.name: "view-list-tree"
                    text: "Tree"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    checkable: true
                    checked: root.dataSource.showHubTree
                    display: root.showFilterButtonLabels
                        ? PlasmaComponents3.AbstractButton.TextBesideIcon
                        : PlasmaComponents3.AbstractButton.IconOnly
                    tip: root.dataSource.showHubTree
                        ? "Show flat USB device list"
                        : "Indent USB devices under their parent hub (tree view)"
                    onClicked: root.applyConfigPatch({ showHubTree: !root.dataSource.showHubTree })
                }

                ToolbarButton {
                    icon.name: "search"
                    checkable: true
                    checked: root.commandBarOpen || root.dataSource.hasActiveFilter
                    display: PlasmaComponents3.AbstractButton.IconOnly
                    tip: "Filter connections or run /commands (/ or Ctrl+K)"
                    onClicked: root.commandBarOpen ? root.closeCommandBar() : root.openCommandBar("")
                }

                ToolbarButton {
                    text: "?"
                    checkable: true
                    checked: root.shortcutsSheetOpen
                    display: PlasmaComponents3.AbstractButton.TextOnly
                    tip: "Keyboard shortcuts & slash commands (?)"
                    onClicked: root.shortcutsSheetOpen = !root.shortcutsSheetOpen
                }

                ToolbarButton {
                    icon.name: "view-refresh"
                    display: PlasmaComponents3.AbstractButton.IconOnly
                    tip: root.dataSource.loading
                        ? "Refreshing now…"
                        : "Refresh USB ports, cables, and power status (R)"
                    onClicked: root.dataSource.refresh(true, "manual")
                }

                ToolbarButton {
                    visible: root.showPinButton
                    icon.name: "window-pin"
                    checkable: true
                    checked: root.pinned
                    display: PlasmaComponents3.AbstractButton.IconOnly
                    tip: root.pinned ? "Unpin popup" : "Keep popup open"
                    onClicked: root.togglePinRequested()
                }

                ToolbarButton {
                    visible: !root.inSystemTrayHeader
                    icon.name: "configure"
                    display: PlasmaComponents3.AbstractButton.IconOnly
                    tip: "Configure WhatCable…"
                    onClicked: root.openSettingsRequested()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.commandBarOpen || root.dataSource.intentFilter !== "all"
                spacing: Kirigami.Units.smallSpacing * 0.75

                RowLayout {
                    Layout.fillWidth: true
                    visible: root.commandBarOpen
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents3.TextField {
                        id: commandInput
                        Layout.fillWidth: true
                        placeholderText: "Filter by name, speed, VID:PID — or type / for commands…"
                        clearButtonShown: true

                        onTextChanged: {
                            root.dataSource.searchQuery = text.trim().indexOf("/") === 0 ? "" : text;
                        }

                        Keys.onPressed: (event) => {
                            if (event.key === Qt.Key_Escape) {
                                root.closeCommandBar();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (root.isSlashCommandMode && root.matchingSlashCommands.length > 0) {
                                    root.executeSlashCommand(root.matchingSlashCommands[0].cmd);
                                } else {
                                    focusScope.forceActiveFocus();
                                    if (root.dataSource.model.count > 0 && root.selectedIndex < 0) {
                                        root.selectedIndex = 0;
                                    }
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                focusScope.forceActiveFocus();
                                root.moveSelection(1);
                                event.accepted = true;
                            }
                        }
                    }

                    ToolbarButton {
                        icon.name: "dialog-close"
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        tip: "Close filter bar (Esc)"
                        onClicked: root.closeCommandBar()
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    visible: root.isSlashCommandMode
                    spacing: 4

                    Repeater {
                        model: root.matchingSlashCommands
                        delegate: PlasmaComponents3.ToolButton {
                            id: cmdChip
                            required property var modelData
                            required property int index
                            flat: index !== 0
                            highlighted: index === 0
                            text: modelData.cmd + " · " + modelData.label
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            onClicked: root.executeSlashCommand(cmdChip.modelData.cmd)
                        }
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    visible: !root.isSlashCommandMode && root.dataSource.hasData
                    spacing: 4

                    Repeater {
                        model: [
                            { id: "all", label: "All" },
                            { id: "issues", label: root.dataSource.issueCount > 0 ? ("Issues (" + root.dataSource.issueCount + ")") : "Issues" },
                            { id: "power", label: "Power & PD" },
                            { id: "cables", label: "E-Marker Cables" },
                            { id: "data", label: "USB Data" }
                        ]
                        delegate: PlasmaComponents3.ToolButton {
                            id: intentBtn
                            required property var modelData
                            checkable: true
                            checked: root.dataSource.intentFilter === modelData.id
                            text: modelData.label
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.bold: checked
                            onClicked: {
                                root.dataSource.intentFilter = (root.dataSource.intentFilter === intentBtn.modelData.id && intentBtn.modelData.id !== "all")
                                    ? "all"
                                    : intentBtn.modelData.id;
                            }
                        }
                    }
                }
            }
        }
    }

    contentItem: FocusScope {
        id: focusScope
        focus: true

        Component.onCompleted: Qt.callLater(() => focusScope.forceActiveFocus())

        TextEdit {
            id: clipboardHelper
            visible: false
            function copyText(val: string) {
                text = val;
                selectAll();
                copy();
            }
        }

        Keys.onPressed: (event) => {
            if (commandInput.activeFocus) {
                return;
            }
            const ctrl = Boolean(event.modifiers & Qt.ControlModifier);
            const shift = Boolean(event.modifiers & Qt.ShiftModifier);

            if ((ctrl && (event.key === Qt.Key_F || event.key === Qt.Key_K)) || (!ctrl && event.text === "/")) {
                root.openCommandBar(event.text === "/" ? "/" : "");
                event.accepted = true;
            } else if (ctrl && event.key === Qt.Key_C) {
                root.copySelectedOrAll(shift);
                event.accepted = true;
            } else if (event.key === Qt.Key_Question || event.text === "?") {
                root.shortcutsSheetOpen = !root.shortcutsSheetOpen;
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                if (root.shortcutsSheetOpen) {
                    root.shortcutsSheetOpen = false;
                    event.accepted = true;
                } else if (root.commandBarOpen || root.dataSource.hasActiveFilter) {
                    root.resetAllFilters();
                    event.accepted = true;
                } else if (root.selectedIndex >= 0) {
                    root.selectedIndex = -1;
                    event.accepted = true;
                }
            } else if (event.key === Qt.Key_Down || (!ctrl && event.key === Qt.Key_J)) {
                root.moveSelection(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Up || (!ctrl && event.key === Qt.Key_K)) {
                root.moveSelection(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                event.accepted = root.withSelectedDevice(k => root.dataSource.toggleExpanded(k));
            } else if (event.key === Qt.Key_Right || (!ctrl && event.key === Qt.Key_L)) {
                event.accepted = root.withSelectedDevice(k => root.dataSource.setExpanded(k, true));
            } else if (event.key === Qt.Key_Left || (!ctrl && event.key === Qt.Key_H)) {
                event.accepted = root.withSelectedDevice(k => root.dataSource.setExpanded(k, false));
            } else if (!ctrl && (event.key === Qt.Key_R || event.key === Qt.Key_F5)) {
                root.dataSource.refresh(true, "manual");
                event.accepted = true;
            } else if (!ctrl && event.key === Qt.Key_E) {
                root.toggleExpandAll();
                event.accepted = true;
            } else if (!ctrl && event.key === Qt.Key_C) {
                root.copySelectedOrAll(false);
                event.accepted = true;
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.smallSpacing
                visible: root.shortcutsSheetOpen
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.highlightColor, 0.08)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.28)
                implicitHeight: helpGrid.implicitHeight + Kirigami.Units.smallSpacing * 2

                ColumnLayout {
                    id: helpGrid
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Kirigami.Units.smallSpacing
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true

                        PlasmaComponents3.Label {
                            text: "Keyboard Navigation & Commands"
                            font.bold: true
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            Layout.fillWidth: true
                        }
                        PlasmaComponents3.ToolButton {
                            icon.name: "window-close"
                            display: PlasmaComponents3.AbstractButton.IconOnly
                            implicitWidth: Kirigami.Units.iconSizes.small + 6
                            implicitHeight: Kirigami.Units.iconSizes.small + 6
                            onClicked: root.shortcutsSheetOpen = false
                        }
                    }

                    SpecGrid {
                        Layout.fillWidth: true
                        entries: root.shortcutRows
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.margins: visible ? Kirigami.Units.smallSpacing : 0
                visible: legacyBanner.visible || transientErrorBanner.visible
                spacing: Kirigami.Units.smallSpacing

                Kirigami.InlineMessage {
                    id: legacyBanner
                    Layout.fillWidth: true
                    type: Kirigami.MessageType.Warning
                    visible: root.dataSource.isLegacyCli && !root.legacyBannerDismissed
                    text: "Outdated 'whatcable-linux' CLI detected (original Zetaphor build). USB-C Power Delivery profiles, cable E-Marker ratings, and charging bottleneck diagnostics require vzaliva/whatcable-linux-cli."

                    actions: [
                        Kirigami.Action {
                            text: "Get Recommended CLI"
                            icon.name: "internet-services"
                            onTriggered: Qt.openUrlExternally("https://github.com/vzaliva/whatcable-linux-cli")
                        },
                        Kirigami.Action {
                            text: "Set CLI Path…"
                            icon.name: "configure"
                            onTriggered: root.openSettingsRequested()
                        },
                        Kirigami.Action {
                            text: "Hide"
                            icon.name: "window-close"
                            onTriggered: root.legacyBannerDismissed = true
                        }
                    ]
                }

                Kirigami.InlineMessage {
                    id: transientErrorBanner
                    Layout.fillWidth: true
                    type: Kirigami.MessageType.Error
                    visible: root.dataSource.hasData && root.dataSource.lastError.length > 0
                    text: "Refresh failed (showing snapshot from " + (root.dataSource.lastUpdatedText || "earlier") + "): " + root.dataSource.lastError

                    actions: [
                        Kirigami.Action {
                            text: "Retry"
                            icon.name: "view-refresh"
                            onTriggered: root.dataSource.refresh(true, "manual")
                        },
                        Kirigami.Action {
                            text: "Copy Error"
                            icon.name: "edit-copy"
                            onTriggered: root.copyToClipboard(root.dataSource.lastError, "Copied error message")
                        },
                        Kirigami.Action {
                            text: "Settings…"
                            icon.name: "configure"
                            onTriggered: root.openSettingsRequested()
                        }
                    ]
                }
            }

            PlasmaComponents3.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                contentItem: ListView {
                    id: deviceListView
                    clip: true
                    model: root.dataSource.model
                    spacing: Kirigami.Units.smallSpacing
                    topMargin: Kirigami.Units.smallSpacing
                    bottomMargin: actionToast.visible
                        ? (actionToast.implicitHeight + Kirigami.Units.largeSpacing * 1.4)
                        : Kirigami.Units.smallSpacing
                    leftMargin: Kirigami.Units.smallSpacing
                    rightMargin: Kirigami.Units.smallSpacing

                    displaced: Transition {
                        NumberAnimation { properties: "y"; duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
                    }

                    delegate: DeviceCard {
                        id: cardDelegate
                        required property int entryRev
                        width: ListView.view.width - ListView.view.leftMargin - ListView.view.rightMargin
                        entry: {
                            void cardDelegate.entryRev;
                            return root.dataSource.getEntry(cardDelegate.deviceKey);
                        }
                        keyboardSelected: root.selectedIndex === cardDelegate.index
                        expanded: {
                            void root.dataSource.expandedRevision;
                            return root.dataSource.isExpanded(cardDelegate.deviceKey);
                        }
                        showRawSysfs: root.dataSource.includeRawSysfs
                        rawLoading: root.dataSource.loading && root.dataSource.onDemandRawRequested
                        onFocusRequested: (rowIdx) => {
                            root.selectedIndex = rowIdx;
                            focusScope.forceActiveFocus();
                        }
                        onToggleRequested: root.dataSource.toggleExpanded(cardDelegate.deviceKey)
                        onCopySummaryRequested: (summaryText, deviceTitle) => {
                            root.copyToClipboard(summaryText, "Copied " + deviceTitle + " specs");
                        }
                        onOnDemandRawRequested: root.dataSource.requestOnDemandRaw()
                    }

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Kirigami.Units.smallSpacing
                        visible: !root.dataSource.initialized && root.dataSource.loading
                        spacing: Kirigami.Units.smallSpacing

                        Repeater {
                            model: 3
                            delegate: Rectangle {
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: Kirigami.Units.gridUnit * (index === 0 ? 4.4 : 3.2)
                                radius: Kirigami.Units.cornerRadius
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.04)
                                border.width: 1
                                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.10)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: Kirigami.Units.smallSpacing * 1.2
                                    spacing: Kirigami.Units.smallSpacing

                                    Rectangle {
                                        implicitWidth: Kirigami.Units.iconSizes.medium
                                        implicitHeight: Kirigami.Units.iconSizes.medium
                                        radius: Kirigami.Units.cornerRadius
                                        color: Qt.alpha(Kirigami.Theme.textColor, 0.09)
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Rectangle {
                                            Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                                            implicitHeight: 11
                                            radius: 3
                                            color: Qt.alpha(Kirigami.Theme.textColor, 0.11)
                                        }
                                        Rectangle {
                                            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                                            implicitHeight: 9
                                            radius: 3
                                            color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
                                        }
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: Kirigami.Units.gridUnit * 4.5
                                        implicitHeight: 20
                                        radius: Kirigami.Units.cornerRadius
                                        color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                                    }
                                }
                            }
                        }
                    }

                    EdgePlaceholder {
                        visible: root.dataSource.initialized && !root.dataSource.hasData && root.dataSource.cliMissing
                        iconName: "dialog-warning"
                        text: "whatcable-linux Backend Not Found"
                        explanation: "WhatCable runs 'whatcable-linux --json' in an isolated process so hardware queries never freeze Plasma. Install vzaliva/whatcable-linux-cli or set its path in Settings."
                        helpfulAction: QQC2.Action {
                            text: "Configure Executable Path…"
                            icon.name: "configure"
                            onTriggered: root.openSettingsRequested()
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: Kirigami.Units.smallSpacing

                            PlasmaComponents3.Button {
                                icon.name: "edit-copy"
                                text: "Copy Build Commands"
                                onClicked: root.copyToClipboard(
                                    "git clone https://github.com/vzaliva/whatcable-linux-cli.git && cd whatcable-linux-cli && cmake -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build -j4 && install -Dm755 build/whatcable-linux ~/.local/bin/whatcable-linux",
                                    "Copied build & install commands to clipboard"
                                )
                            }
                            PlasmaComponents3.Button {
                                icon.name: "internet-services"
                                text: "View on GitHub"
                                onClicked: Qt.openUrlExternally("https://github.com/vzaliva/whatcable-linux-cli")
                            }
                        }
                    }

                    EdgePlaceholder {
                        visible: root.dataSource.initialized && !root.dataSource.hasData && !root.dataSource.cliMissing && root.dataSource.lastError.length > 0
                        iconName: "dialog-error"
                        text: "Unable to Read USB & Cable Data"
                        explanation: root.dataSource.lastError
                        helpfulAction: QQC2.Action {
                            text: "Try Again"
                            icon.name: "view-refresh"
                            onTriggered: root.dataSource.refresh(true, "manual")
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: Kirigami.Units.smallSpacing

                            PlasmaComponents3.Button {
                                icon.name: "edit-copy"
                                text: "Copy Error Details"
                                onClicked: root.copyToClipboard(root.dataSource.lastError, "Copied error details")
                            }
                            PlasmaComponents3.Button {
                                icon.name: "configure"
                                text: "Configure CLI Path…"
                                onClicked: root.openSettingsRequested()
                            }
                        }
                    }

                    EdgePlaceholder {
                        visible: root.dataSource.hasData && deviceListView.count === 0 && root.dataSource.hasActiveFilter
                        iconName: "search"
                        text: "No Matching Connections"
                        explanation: root.dataSource.searchQuery.trim().length > 0
                            ? ("Nothing matched \"" + root.dataSource.searchQuery.trim() + "\". Try searching by port, vendor, speed (e.g. 10 Gbps), or VID:PID.")
                            : (root.dataSource.intentFilter === "issues"
                                ? "No charging bottlenecks, speed fallbacks, or unusual cable E-Marker warnings detected."
                                : "No currently connected ports or devices match this filter.")
                        helpfulAction: QQC2.Action {
                            text: "Clear Filter (Esc)"
                            icon.name: "edit-clear"
                            onTriggered: root.resetAllFilters()
                        }
                    }

                    EdgePlaceholder {
                        visible: root.dataSource.hasData && deviceListView.count === 0 && !root.dataSource.hasActiveFilter
                        iconName: "drive-removable-media-usb"
                        text: "No Active USB Connections"
                        explanation: (!root.dataSource.showEmptyPorts && root.dataSource.totalTypeCPorts > 0)
                            ? ((root.dataSource.totalTypeCPorts === 1
                                ? "1 USB-C port was detected on this system and is currently idle."
                                : (root.dataSource.totalTypeCPorts + " USB-C ports were detected on this system and are currently idle."))
                               + " Plug in a cable or show empty ports below.")
                            : "Plug in a USB device, USB-C cable, or charger — this view updates automatically as soon as hardware settles."
                        helpfulAction: QQC2.Action {
                            enabled: !root.dataSource.showEmptyPorts && root.dataSource.totalTypeCPorts > 0
                            text: "Show " + root.dataSource.totalTypeCPorts + " Empty USB-C " + (root.dataSource.totalTypeCPorts === 1 ? "Port" : "Ports")
                            icon.source: Qt.resolvedUrl("../icons/typec-port.svg")
                            onTriggered: root.applyConfigPatch({ showEmptyPorts: !root.dataSource.showEmptyPorts })
                        }
                    }
                }
            }
        }

        ActionToast {
            id: actionToast
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Kirigami.Units.smallSpacing * 1.2
            z: 20
        }
    }
}
