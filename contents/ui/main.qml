pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property bool inPanel: [
        PlasmaCore.Types.TopEdge,
        PlasmaCore.Types.RightEdge,
        PlasmaCore.Types.BottomEdge,
        PlasmaCore.Types.LeftEdge
    ].includes(Plasmoid.location)

    readonly property var cfg: Plasmoid.configuration
    readonly property bool inSystemTray: Boolean(
        Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading
    )
    readonly property bool independentPopupEnabled: root.cfg.independentPopup !== undefined
        ? Boolean(root.cfg.independentPopup)
        : true
    readonly property bool compactInPanelWindow: root.compactRepresentationItem !== null
        && root.compactRepresentationItem.visible
        && root.compactRepresentationItem.Window.window !== null
        && root.compactRepresentationItem.Window.window.visible
        && root.compactRepresentationItem.Window.window.objectName !== "popupWindow"
    readonly property bool useStandalonePopup: inSystemTray && independentPopupEnabled && compactInPanelWindow

    property bool standaloneExpanded: false
    property bool standalonePinned: false
    property bool _standaloneEverOpened: false

    component ConfiguredFullView : FullRepresentation {
        dataSource: cableSource
        hasExternalConfigHost: true
        onConfigPatchRequested: (patch) => {
            const keys = Object.keys(patch);
            for (let i = 0; i < keys.length; ++i) {
                root.cfg[keys[i]] = patch[keys[i]];
            }
        }
        onTogglePinRequested: root.standalonePinned = !root.standalonePinned
        onOpenSettingsRequested: root.openSettingsDialog()
    }

    switchWidth: Kirigami.Units.gridUnit * 18
    switchHeight: Kirigami.Units.gridUnit * 16

    Plasmoid.icon: inPanel ? "drive-removable-media-usb-symbolic" : "drive-removable-media-usb"
    Plasmoid.status: (cableSource.anyWarning || cableSource.anyCharging || cableSource.totalConnectedCount > 0)
        ? PlasmaCore.Types.ActiveStatus
        : PlasmaCore.Types.PassiveStatus

    onExpandedChanged: {
        if (root.expanded && root.useStandalonePopup) {
            root.expanded = false;
            root.openStandalonePopup(true);
        }
    }

    onUseStandalonePopupChanged: {
        if (!useStandalonePopup && standaloneExpanded) {
            standaloneExpanded = false;
        }
    }

    function openStandalonePopup(open: bool) {
        if (open) {
            if (root.expanded) {
                root.expanded = false;
            }
            root._standaloneEverOpened = true;
        }
        root.standaloneExpanded = open;
    }

    function openSettingsDialog() {
        if (root.standaloneExpanded && !root.standalonePinned) {
            root.standaloneExpanded = false;
        }
        const act = Plasmoid.internalAction("configure");
        if (act) {
            act.trigger();
        }
    }

    toolTipMainText: "WhatCable"
    toolTipSubText: {
        if (!cableSource.initialized && cableSource.loading) {
            return "Scanning USB ports, cables, and chargers…";
        }
        if (cableSource.cliMissing && !cableSource.hasData) {
            return "Backend tool 'whatcable-linux' not found. Click for setup instructions.";
        }
        const lines = [];
        if (cableSource.anyCharging) {
            lines.push(cableSource.totalChargingWatts > 0
                ? ("External power: " + cableSource.totalChargingWatts + " W negotiated")
                : "USB-C external power connected");
        }
        if (cableSource.anyBottleneckWarning) {
            lines.push("Attention: Charging bottleneck, speed fallback, or cable E-Marker warning");
        }
        if (cableSource.isLegacyCli) {
            lines.push("Legacy CLI detected — install whatcable-linux-cli for full USB-PD details");
        }
        lines.push(cableSource.totalConnectedCount === 1
            ? "1 active USB connection"
            : (cableSource.totalConnectedCount > 1
                ? (cableSource.totalConnectedCount + " active USB connections")
                : "No active USB connections"));
        return lines.join("\n");
    }

    TextEdit {
        id: trayClipboardHelper
        visible: false
        function copyText(val: string) {
            text = val;
            selectAll();
            copy();
        }
    }

    WhatCableSource {
        id: cableSource
        cliPath: root.cfg.cliPath || "whatcable-linux"
        watchUdevEvents: root.cfg.watchUdevEvents !== undefined ? Boolean(root.cfg.watchUdevEvents) : true
        eventDebounceMs: root.cfg.eventDebounceMs !== undefined ? Number(root.cfg.eventDebounceMs) : 400
        activePolling: root.expanded || standalonePopup.visible
        refreshIntervalSec: root.cfg.refreshIntervalSec !== undefined ? Number(root.cfg.refreshIntervalSec) : 5
        backgroundRefreshSec: root.cfg.backgroundRefreshSec !== undefined ? Number(root.cfg.backgroundRefreshSec) : 0
        showEmptyPorts: Boolean(root.cfg.showEmptyPorts)
        showHubs: Boolean(root.cfg.showHubs)
        showHubTree: Boolean(root.cfg.showHubTree)
        includeRawSysfs: Boolean(root.cfg.includeRawSysfs)
    }

    Timer {
        id: standaloneExpandedSync
        interval: 100
        onTriggered: root.standaloneExpanded = standalonePopup.visible
    }

    Connections {
        target: Plasmoid.internalAction("configure")
        function onTriggered() {
            if (!root.standalonePinned) {
                root.standaloneExpanded = false;
            }
        }
    }

    PlasmaCore.AppletPopup {
        id: standalonePopup
        objectName: "whatcableStandalonePopup"

        popupDirection: {
            switch (Plasmoid.location) {
            case PlasmaCore.Types.TopEdge: return Qt.BottomEdge;
            case PlasmaCore.Types.LeftEdge: return Qt.RightEdge;
            case PlasmaCore.Types.RightEdge: return Qt.LeftEdge;
            default: return Qt.TopEdge;
            }
        }
        margin: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentPrefersFloatingApplets)
            ? Kirigami.Units.largeSpacing
            : 0
        floating: Plasmoid.location === PlasmaCore.Types.Floating
        removeBorderStrategy: Plasmoid.location === PlasmaCore.Types.Floating
            ? PlasmaCore.AppletPopup.AtScreenEdges
            : (PlasmaCore.AppletPopup.AtScreenEdges | PlasmaCore.AppletPopup.AtPanelEdges)
        backgroundHints: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentPrefersOpaqueBackground)
            ? PlasmaCore.AppletPopup.SolidBackground
            : PlasmaCore.AppletPopup.StandardBackground
        hideOnWindowDeactivate: !root.standalonePinned
        visualParent: root.compactRepresentationItem
        appletInterface: root
        visible: root.standaloneExpanded && root.useStandalonePopup

        onVisibleChanged: {
            if (!visible) {
                standaloneExpandedSync.restart();
            } else {
                standalonePopup.requestActivate();
                const rep = popupContainer.loadedRep;
                if (rep) {
                    rep.forceActiveFocus();
                }
            }
        }

        mainItem: FocusScope {
            id: popupContainer
            focus: true
            enabled: standalonePopup.visible

            readonly property Item loadedRep: popupFullRepLoader.item as Item

            implicitWidth: loadedRep ? loadedRep.Layout.preferredWidth : Kirigami.Units.gridUnit * 26
            implicitHeight: loadedRep ? loadedRep.Layout.preferredHeight : Kirigami.Units.gridUnit * 31
            Layout.minimumWidth: loadedRep ? loadedRep.Layout.minimumWidth : Kirigami.Units.gridUnit * 19
            Layout.minimumHeight: loadedRep ? loadedRep.Layout.minimumHeight : Kirigami.Units.gridUnit * 16

            Keys.onEscapePressed: root.standaloneExpanded = false
            onActiveFocusChanged: {
                if (activeFocus && loadedRep) {
                    loadedRep.forceActiveFocus();
                }
            }

            Loader {
                id: popupFullRepLoader
                anchors.fill: parent
                active: root.useStandalonePopup && (root.standaloneExpanded || root._standaloneEverOpened)
                sourceComponent: Component {
                    ConfiguredFullView {
                        inSystemTrayHeader: false
                        showPinButton: true
                        pinned: root.standalonePinned
                    }
                }
            }
        }
    }

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
        dataSource: cableSource
        inPanel: root.inPanel
        showTrayWattage: root.cfg.showTrayWattage !== undefined ? Boolean(root.cfg.showTrayWattage) : true
        useStandalonePopup: root.useStandalonePopup
        standaloneExpanded: root.standaloneExpanded
        onToggleStandaloneRequested: (open) => root.openStandalonePopup(open)
    }

    fullRepresentation: ConfiguredFullView {
        Plasmoid.backgroundHints: root.inPanel
            ? PlasmaCore.Types.NoBackground
            : PlasmaCore.Types.DefaultBackground
        inSystemTrayHeader: root.inSystemTray
    }

    PlasmaCore.Action {
        id: refreshMenuAction
        text: "Refresh USB & Cable Status"
        icon.name: "view-refresh"
        onTriggered: cableSource.refresh(true, "manual")
    }

    PlasmaCore.Action {
        id: copyReportMenuAction
        text: "Copy USB & Cable Diagnostic Report"
        icon.name: "edit-copy"
        enabled: cableSource.hasData && cableSource.visibleCount > 0
        onTriggered: trayClipboardHelper.copyText(cableSource.formatVisibleReport())
    }

    Component.onCompleted: {
        Plasmoid.setInternalAction("refresh", refreshMenuAction);
        Plasmoid.setInternalAction("copy-report", copyReportMenuAction);
    }
}
