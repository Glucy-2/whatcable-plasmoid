pragma ComponentBehavior: Bound

import QtQuick
import "../code/utils.js" as Utils

Item {
    id: root

    // Configuration inputs
    property string cliPath: "whatcable-linux"
    property bool watchUdevEvents: true
    property int eventDebounceMs: 400
    property string watchScriptPath: Qt.resolvedUrl("../code/udev-watch.py").toString().replace(/^file:\/\//, "")
    property bool activePolling: false
    property int refreshIntervalSec: 5
    property int backgroundRefreshSec: 0
    property bool showEmptyPorts: false
    property bool showHubs: false
    property bool showHubTree: false
    property bool includeRawSysfs: false
    property bool autoStart: true

    // Client-side filter state
    property string searchQuery: ""
    property string intentFilter: "all"
    property bool onDemandRawRequested: false
    readonly property bool needRawForTopology: showHubs && showHubTree
    readonly property bool effectiveRawSysfs: includeRawSysfs || onDemandRawRequested || needRawForTopology

    readonly property alias model: deviceListModel
    readonly property int visibleCount: deviceListModel.count

    // Runtime & diagnostic status
    property bool loading: false
    property bool initialized: false
    property bool hasData: false
    property bool cliMissing: false
    property bool isLegacyCli: false
    readonly property bool liveWatchActive: watcher.liveActive
    property string cliVersion: ""
    property string lastError: ""
    property string lastUpdatedText: ""
    property string lastTriggerReason: "initial"
    property int eventRefreshCount: 0

    // Aggregated summary metrics
    property int totalConnectedCount: 0
    property int totalTypeCPorts: 0
    property int connectedTypeCPorts: 0
    property int totalHubCount: 0
    property int issueCount: 0
    property int totalChargingWatts: 0
    property bool anyCharging: false
    property bool anyBottleneckWarning: false
    readonly property bool anyWarning: anyBottleneckWarning || isLegacyCli || cliMissing || lastError.length > 0
    readonly property bool hasActiveFilter: (searchQuery.trim().length > 0 && searchQuery.trim().indexOf("/") !== 0)
        || intentFilter !== "all"

    // View state (card expansion & arrival highlights)
    property var expandedKeys: ({})
    property int expandedRevision: 0
    property var recentlyChangedKeys: ({})
    property int entryRevision: 0

    // Normalized in-memory device store (zero JSON stringify/parse round-trips)
    property var _entries: []
    property var _entryByKey: ({})
    property var _rootHubByKey: ({})
    property var _previousSignatures: ({})
    property bool _hasPreviousSnapshot: false
    property string _probedCliPath: ""
    property bool _pendingRefresh: false
    property string _pendingReason: "manual"
    property bool _componentReady: false

    function getEntry(deviceKey: string): var {
        void entryRevision;
        return _entryByKey[deviceKey] || _rootHubByKey[deviceKey] || null;
    }

    function isExpanded(deviceKey: string): bool {
        void expandedRevision;
        return Boolean(expandedKeys[deviceKey]);
    }

    function setExpanded(deviceKey: string, expanded: bool) {
        if (Boolean(expandedKeys[deviceKey]) === expanded) {
            return;
        }
        const next = Object.assign({}, expandedKeys);
        if (expanded) {
            next[deviceKey] = true;
        } else {
            delete next[deviceKey];
        }
        expandedKeys = next;
        expandedRevision += 1;
    }

    function toggleExpanded(deviceKey: string) {
        setExpanded(deviceKey, !expandedKeys[deviceKey]);
    }

    function expandAllVisible() {
        const next = Object.assign({}, expandedKeys);
        for (let i = 0; i < deviceListModel.count; ++i) {
            const row = deviceListModel.get(i);
            if (row.category !== "roothub") {
                next[row.deviceKey] = true;
            }
        }
        expandedKeys = next;
        expandedRevision += 1;
    }

    function collapseAllVisible() {
        const next = Object.assign({}, expandedKeys);
        for (let i = 0; i < deviceListModel.count; ++i) {
            delete next[deviceListModel.get(i).deviceKey];
        }
        expandedKeys = next;
        expandedRevision += 1;
    }

    function requestOnDemandRaw() {
        if (!onDemandRawRequested) {
            onDemandRawRequested = true;
            refresh(true, "raw");
        }
    }

    function formatVisibleReport() {
        const blocks = [];
        for (let i = 0; i < deviceListModel.count; ++i) {
            const row = deviceListModel.get(i);
            if (row.category === "roothub") {
                continue;
            }
            const entry = _entryByKey[row.deviceKey];
            blocks.push(entry ? Utils.formatDeviceReport(entry) : row.headline);
        }
        return blocks.join("\n\n");
    }

    function firstIssueDeviceKey() {
        for (let i = 0; i < deviceListModel.count; ++i) {
            const row = deviceListModel.get(i);
            if (row.hasWarning) {
                return row.deviceKey;
            }
        }
        return "";
    }

    function notifyHardwareEvent(reason: string) {
        watcher.notifyEvent(reason);
    }

    function refresh(queueIfBusy: bool, reason: string) {
        const triggerReason = reason || "manual";
        if (loading) {
            if (queueIfBusy) {
                _pendingRefresh = true;
                _pendingReason = triggerReason;
            }
            return;
        }
        _pendingRefresh = false;
        lastTriggerReason = triggerReason;
        loading = true;
        const args = effectiveRawSysfs ? ["--json", "--raw"] : ["--json"];
        scanRunner.run(Utils.buildShellCommand(cliPath, args));
    }

    function _drainPendingRefresh() {
        if (_pendingRefresh) {
            const nextReason = _pendingReason;
            _pendingRefresh = false;
            Qt.callLater(() => root.refresh(false, nextReason));
        }
    }

    function _runProbeIfNeeded(flavor: string) {
        if (flavor === "vzaliva") {
            isLegacyCli = false;
        } else if (flavor === "legacy") {
            isLegacyCli = true;
        }
        const normalizedPath = cliPath.trim();
        if (_probedCliPath !== normalizedPath) {
            _probedCliPath = normalizedPath;
            probeRunner.run(Utils.buildProbeCommand(cliPath));
        }
    }

    function _applyDevices(rawDevices) {
        const entries = [];
        const byKey = {};
        const nextSignatures = {};
        const changedMap = Object.assign({}, recentlyChangedKeys);

        let connectedCount = 0, typeCCount = 0, typeCConnected = 0;
        let hubs = 0, issues = 0, chargingWatts = 0;
        let chargingFound = false, warningFound = false, anyDiff = false;

        for (let i = 0; i < rawDevices.length; ++i) {
            const entry = Utils.normalizeDevice(rawDevices[i], i);
            entries.push(entry);
            byKey[entry.deviceKey] = entry;
            nextSignatures[entry.deviceKey] = entry.signature;

            if (_hasPreviousSnapshot && entry.connected && _previousSignatures[entry.deviceKey] !== entry.signature) {
                changedMap[entry.deviceKey] = true;
                anyDiff = true;
            }
            if (entry.isHub) {
                hubs += 1;
            }
            if (entry.category === "typec") {
                typeCCount += 1;
                if (entry.connected) {
                    typeCConnected += 1;
                    connectedCount += 1;
                }
            } else if (!entry.isHub && entry.connected) {
                connectedCount += 1;
            }
            if (entry.isCharging) {
                chargingFound = true;
                if (entry.negotiatedWatts > 0) {
                    chargingWatts += entry.negotiatedWatts;
                }
            }
            if (entry.hasWarning) {
                warningFound = true;
                issues += 1;
            }
        }

        _entries = entries;
        _entryByKey = byKey;
        _previousSignatures = nextSignatures;
        _hasPreviousSnapshot = true;
        hasData = true;
        entryRevision += 1;

        if (anyDiff) {
            recentlyChangedKeys = changedMap;
            clearChangedHighlightTimer.restart();
        }

        totalConnectedCount = connectedCount;
        totalTypeCPorts = typeCCount;
        connectedTypeCPorts = typeCConnected;
        totalHubCount = hubs;
        issueCount = issues;
        totalChargingWatts = chargingWatts;
        anyCharging = chargingFound;
        anyBottleneckWarning = warningFound;

        _rebuildFilteredModel();
    }

    function _rebuildFilteredModel() {
        const queryParts = Utils.parseSearchParts(searchQuery);
        const noSearch = queryParts.length === 0 && searchQuery.trim().length === 0;
        const matched = [];

        for (let i = 0; i < _entries.length; ++i) {
            const e = _entries[i];
            if ((!showEmptyPorts && e.category === "typec" && !e.connected && noSearch)
                    || (!showHubs && e.isHub && noSearch)
                    || !Utils.matchesEntryIntent(e, intentFilter)
                    || !Utils.matchesEntryQuery(e, queryParts)) {
                continue;
            }
            matched.push({
                entry: e,
                row: {
                    deviceKey: e.deviceKey,
                    entryRev: entryRevision,
                    category: e.category,
                    headline: e.headline,
                    hasWarning: e.hasWarning,
                    justChanged: Boolean(recentlyChangedKeys[e.deviceKey]),
                    treeDepth: 0,
                    treeGuides: "",
                    treePortTag: "",
                    speedBadge: e.speedBadge,
                    powerBadge: e.powerBadge
                }
            });
        }

        let projectedRows = null;
        if (showHubs && showHubTree && !hasActiveFilter) {
            const tree = Utils.buildUsbTree(matched);
            _rootHubByKey = tree.rootHubEntries;
            projectedRows = tree.rows;
        } else {
            _rootHubByKey = ({});
            projectedRows = matched.map(m => m.row);
        }

        while (deviceListModel.count > projectedRows.length) {
            deviceListModel.remove(deviceListModel.count - 1);
        }

        for (let idx = 0; idx < projectedRows.length; ++idx) {
            const nextRow = projectedRows[idx];
            if (idx >= deviceListModel.count) {
                deviceListModel.append(nextRow);
            } else {
                const existing = deviceListModel.get(idx);
                const roles = Object.keys(nextRow);
                for (let r = 0; r < roles.length; ++r) {
                    const role = roles[r];
                    if (existing[role] !== nextRow[role]) {
                        deviceListModel.setProperty(idx, role, nextRow[role]);
                    }
                }
            }
        }
    }

    function _hasDevpathData() {
        for (let i = 0; i < _entries.length; ++i) {
            const u = _entries[i].usb;
            if (u) {
                return Boolean((u.raw && u.raw.devpath) || u.devpath);
            }
        }
        return true;
    }

    function _onFilterChanged() {
        if (hasData) {
            _rebuildFilteredModel();
        }
    }

    function _onTopologyOptionChanged() {
        _onFilterChanged();
        if (_componentReady && needRawForTopology && !_hasDevpathData()) {
            refresh(true, "topology");
        }
    }

    onCliPathChanged: {
        if (!_componentReady) {
            return;
        }
        _probedCliPath = "";
        cliVersion = "";
        isLegacyCli = false;
        if (initialized || loading) {
            refresh(true, "config");
        }
    }

    onIncludeRawSysfsChanged: {
        if (_componentReady && (initialized || loading)) {
            refresh(true, "config");
        }
    }

    onShowEmptyPortsChanged: _onFilterChanged()
    onSearchQueryChanged: _onFilterChanged()
    onIntentFilterChanged: _onFilterChanged()
    onShowHubsChanged: _onTopologyOptionChanged()
    onShowHubTreeChanged: _onTopologyOptionChanged()

    onActivePollingChanged: {
        if (_componentReady && activePolling) {
            refresh(false, "expand");
        }
    }

    ListModel { id: deviceListModel }

    CommandRunner {
        id: scanRunner
        timeoutMs: 10000

        onFinished: (exitCode, stdoutText, stderrText) => {
            const res = Utils.evaluateCliResult(exitCode, stdoutText, stderrText);
            root.cliMissing = res.missing;
            if (!res.ok) {
                root.lastError = res.error;
            } else {
                root.lastError = "";
                root.lastUpdatedText = Qt.formatTime(new Date(), "HH:mm:ss");
                root._applyDevices(res.devices);
                root._runProbeIfNeeded(res.flavor);
            }
            root.loading = false;
            root.initialized = true;
            root._drainPendingRefresh();
        }

        onTimedOut: {
            root.loading = false;
            root.initialized = true;
            root.lastError = "CLI query timed out after 10 seconds (keeping previous data).";
            root._drainPendingRefresh();
        }
    }

    CommandRunner {
        id: probeRunner

        onFinished: (_exitCode, stdoutText, _stderrText) => {
            const info = Utils.parseProbeOutput(stdoutText);
            if (info.version) {
                root.cliVersion = info.version;
            }
            if (info.isLegacy !== null) {
                root.isLegacyCli = info.isLegacy;
            }
        }
    }

    HardwareWatcher {
        id: watcher
        watchEnabled: root.watchUdevEvents
        active: root.autoStart
        debounceMs: root.eventDebounceMs
        scriptPath: root.watchScriptPath
        foreground: root.activePolling
        foregroundPollSec: root.refreshIntervalSec
        backgroundPollSec: root.backgroundRefreshSec

        onEventTriggered: (reason) => {
            root.eventRefreshCount += 1;
            root.refresh(true, reason);
        }
        onPollTriggered: (reason) => root.refresh(false, reason)
    }

    Timer {
        id: clearChangedHighlightTimer
        interval: 2600
        onTriggered: {
            root.recentlyChangedKeys = ({});
            root.entryRevision += 1;
            root._onFilterChanged();
        }
    }

    Component.onCompleted: {
        _componentReady = true;
        if (autoStart) {
            refresh(false, "initial");
        }
    }
}
