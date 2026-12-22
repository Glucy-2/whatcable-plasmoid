pragma ComponentBehavior: Bound

import QtQuick
import "../contents/ui" as UI
import "../contents/ui/config" as ConfigUI
import "../contents/code/utils.js" as Utils

Item {
    id: win
    width: 520
    height: 760

    readonly property string testsDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "")
    readonly property string mockCli: testsDir + "/mock-whatcable-cli.py"
    readonly property string legacyCli: testsDir + "/mock-legacy-cli.py"
    readonly property string failingCli: testsDir + "/mock-failing-cli.py"
    readonly property string missingCli: testsDir + "/does-not-exist-whatcable"
    readonly property string mockWatchScript: testsDir + "/mock-udev-watch.py"

    property int failures: 0
    property int assertions: 0
    property int stage: 0
    property int beforeBurstCount: 0

    function check(cond, msg) {
        assertions += 1;
        if (!cond) {
            failures += 1;
            console.error("FAIL:", msg);
        } else {
            console.log("PASS:", msg);
        }
    }

    UI.WhatCableSource {
        id: source
        cliPath: win.mockCli
        watchUdevEvents: true
        eventDebounceMs: 180
        watchScriptPath: win.mockWatchScript
        activePolling: false
        includeRawSysfs: true
    }

    UI.WhatCableSource {
        id: missingSource
        cliPath: win.missingCli
        watchUdevEvents: false
        activePolling: false
    }

    UI.FullRepresentation {
        id: fullView
        anchors.fill: parent
        dataSource: source
    }

    ConfigUI.ConfigDisplay {
        id: configDisplayView
        visible: false
        width: 580
        height: 520
    }

    ConfigUI.ConfigRefresh {
        id: configRefreshView
        visible: false
        width: 580
        height: 520
    }

    ConfigUI.ConfigBackend {
        id: configBackendView
        visible: false
        width: 580
        height: 520
    }

    Timer {
        id: stepTimer
        interval: 240
        repeat: true
        running: true
        onTriggered: {
            if (win.stage === 0) {
                if (!source.initialized || !missingSource.initialized || source.loading || source.eventRefreshCount < 1) {
                    return;
                }
                win.check(source.hasData === true, "vzaliva CLI data loaded");
                win.check(source.cliMissing === false, "vzaliva CLI not marked missing");
                win.check(source.isLegacyCli === false, "vzaliva CLI recognized as compatible (not legacy)");
                win.check(source.lastError === "", "no error on valid CLI");
                win.check(source.eventRefreshCount >= 1, "mock udev-watch triggered automatic hotplug refresh");
                win.check(source.visibleCount === 4, "default filter shows 4 items (hides empty port & hub)");
                win.check(source.totalConnectedCount === 4, "totalConnectedCount === 4");
                win.check(source.totalHubCount === 1, "totalHubCount === 1");
                win.check(source.issueCount === 1, "issueCount === 1 (Port 2 cable bottleneck)");
                win.check(source.anyCharging === true, "anyCharging === true");
                win.check(source.totalChargingWatts === 105, "totalChargingWatts === 105 (45W + 60W)");
                win.check(source.anyBottleneckWarning === true, "anyBottleneckWarning === true");
                win.check(source.model.get(0).powerBadge === "45 W Power In", "Port 0 power badge distinguishes external power in when battery held");
                win.check(source.model.get(1).powerBadge === "240 W Cable Max", "Port 1 power badge distinguishes cable max rating from live power");
                win.check(source.model.get(2).powerBadge === "60 W Charging", "Port 2 power badge shows active charging wattage");
                win.check(source.model.get(2).speedBadge === "USB 2.0 · 480 Mbps", "Port 2 speed badge highlights USB 2.0 cable limit");
                const port1Entry = source.getEntry("typec:port-1");
                win.check(Boolean(port1Entry && port1Entry.cable && port1Entry.cable.maxWatts === 240),
                          "normalized store exposes live JS entry via getEntry without JSON re-parse");

                // Verify intent-driven USB 3.x -> USB 2.0 speed fallback detector
                const downgradedDevice = {
                    category: "usb",
                    headline: "Portable NVMe",
                    usb: { version: "3.20", speed: 480, isHub: false, interfaces: [{ "class": "Mass Storage" }] }
                };
                win.check(Utils.isSpeedDowngraded(downgradedDevice) === true, "detects USB 3.2 device throttled to 480 Mbps USB 2.0");

                win.check(missingSource.cliMissing === true, "missing binary sets cliMissing === true");
                win.check(missingSource.hasData === false, "missing binary has no data");

                // Test optimistic 0ms intent & search filtering
                source.intentFilter = "issues";
                win.check(source.visibleCount === 1, "issues intent filter narrows immediately to 1 bottlenecked port");
                source.intentFilter = "all";
                source.searchQuery = "Samsung";
                win.check(source.visibleCount === 1 && source.model.get(0).headline === "PSSD T7 Shield", "instant search matches manufacturer/device");
                fullView.resetAllFilters();
                win.check(source.visibleCount === 4 && source.searchQuery === "", "resetAllFilters clears search optimistically");

                // Test slash commands (/expand, /collapse, /copy)
                fullView.executeSlashCommand("/expand");
                win.check(source.isExpanded("typec:port-0") === true && source.isExpanded("typec:port-1") === true, "/expand command expands all visible cards");
                fullView.executeSlashCommand("/copy");
                const reportText = source.formatVisibleReport();
                win.check(reportText.indexOf("Limited by Cable") !== -1 && reportText.indexOf("240 W") !== -1, "diagnostic report contains self-explanatory cable & bottleneck specs");

                // Verify Built-in / Removable formatter and USB descriptors / BOS decoders
                win.check(Utils.formatUsbRemovable("fixed") === "Built-in" && Utils.formatUsbRemovable("removable") === "Removable",
                          "formatUsbRemovable maps fixed -> Built-in and removable -> Removable");
                const decodedDesc = Utils.formatRawSysfsValue(
                    "descriptors",
                    "\x12\x01\x10\x02\x00\x00\x00\x10\xa0 \xd4B\x00\x01\x01\x02\x03\x01"
                    + "\x09\x02\x20\x00\x01\x01\x00\x80\x32"
                    + "\x09\x04\x00\x00\x01\x03\x00\x00\x00"
                    + "\x07\x05\x81\x03\x40\x00\x02"
                );
                win.check(decodedDesc.indexOf("Device USB 2.10") !== -1
                          && decodedDesc.indexOf("100mA") !== -1
                          && decodedDesc.indexOf("HID") !== -1
                          && decodedDesc.indexOf("Interrupt") !== -1,
                          "USB descriptors decoded cleanly (" + decodedDesc + ")");
                const decodedBos = Utils.formatRawSysfsValue(
                    "bos_descriptors",
                    "\x05\x0f\x1d\x00\x01"
                    + "\x18\x10\x05\x00\x38\xb6\x08\x34\xa9\x09\xa0\x47\x8b\xfd\xa0\x76\x88\x15\xb6\x65\x00\x01\x01\x00"
                );
                win.check(decodedBos.indexOf("WebUSB v1.00") !== -1,
                          "BOS descriptors decoded WebUSB capability (" + decodedBos + ")");

                // Toggle filters dynamically & test lsusb.py-style USB Root Hub + nested Hub tree indentation
                source.showEmptyPorts = true;
                source.showHubs = true;
                win.check(source.visibleCount === 6, "enabling empty ports & hubs shows all 6 items");
                source.showHubTree = true;
                let rootHubIdx = -1;
                let hubIdx = -1;
                let ssdIdx = -1;
                for (let idx = 0; idx < source.model.count; ++idx) {
                    const r = source.model.get(idx);
                    if (r.category === "roothub" && r.treePortTag === "usb2") rootHubIdx = idx;
                    if (r.headline === "USB3.0 Hub") hubIdx = idx;
                    if (r.headline === "PSSD T7 Shield") ssdIdx = idx;
                }
                win.check(rootHubIdx >= 0
                          && hubIdx === rootHubIdx + 1 && source.model.get(hubIdx).treeDepth === 1
                          && ssdIdx === hubIdx + 1 && source.model.get(ssdIdx).treeDepth === 2
                          && source.model.get(ssdIdx).treePortTag === "2-1.2",
                          "hub tree places Bus Root Hub (depth 0) -> Hub (depth 1) -> child SSD (depth 2, 2-1.2)");

                // Test burst quiet-window debounce coalescing (4 rapid events -> 1 refresh)
                win.beforeBurstCount = source.eventRefreshCount;
                source.notifyHardwareEvent("usb-burst-1");
                source.notifyHardwareEvent("usb-burst-2");
                source.notifyHardwareEvent("usb-burst-3");
                source.notifyHardwareEvent("usb-burst-4");
                win.check(source.eventRefreshCount === win.beforeBurstCount, "rapid event burst waits for quiet window before refreshing");

                configDisplayView.cfg_showHubs = true;
                configDisplayView.cfg_showHubTree = true;
                configDisplayView.cfg_showEmptyPorts = false;
                configDisplayView.cfg_showTrayWattage = true;
                configDisplayView.cfg_independentPopup = true;
                configDisplayView.cfg_includeRawSysfs = false;
                win.check(configDisplayView.cfg_showHubTree === true, "ConfigDisplay binds cfg_showHubTree");
                win.check(configDisplayView.cfg_independentPopup === true, "ConfigDisplay binds cfg_independentPopup");
                win.check(configDisplayView.flickable.contentWidth <= configDisplayView.flickable.width + 1,
                          "ConfigDisplay does not overflow horizontally (" + configDisplayView.flickable.contentWidth + " <= " + configDisplayView.flickable.width + ")");

                configRefreshView.cfg_watchUdevEvents = true;
                configRefreshView.cfg_eventDebounceMs = 400;
                configRefreshView.cfg_refreshIntervalSec = 5;
                configRefreshView.cfg_backgroundRefreshSec = 0;
                win.check(configRefreshView.cfg_eventDebounceMs === 400, "ConfigRefresh binds cfg_eventDebounceMs");
                win.check(configRefreshView.flickable.contentWidth <= configRefreshView.flickable.width + 1,
                          "ConfigRefresh does not overflow horizontally (" + configRefreshView.flickable.contentWidth + " <= " + configRefreshView.flickable.width + ")");

                configBackendView.cfg_cliPath = win.mockCli;
                configBackendView.runCliTest();
                win.check(configBackendView.flickable.contentWidth <= configBackendView.flickable.width + 1,
                          "ConfigBackend does not overflow horizontally (" + configBackendView.flickable.contentWidth + " <= " + configBackendView.flickable.width + ")");
                win.stage = 1;
                return;
            }

            if (win.stage === 1) {
                if (source.loading || configBackendView.testing || source.eventRefreshCount < win.beforeBurstCount + 1) {
                    return;
                }
                win.check(win.beforeBurstCount === 1 && source.eventRefreshCount === 2,
                          "4 rapid events coalesced into exactly 1 debounced refresh (count " + win.beforeBurstCount + " -> " + source.eventRefreshCount + ")");
                win.check(source.isExpanded("typec:port-1") === true, "in-place refresh preserves card expansion state");
                win.check(configBackendView.testDone === true, "ConfigBackend test completed");
                win.check(configBackendView.testResultText.indexOf("Connected!") !== -1, "ConfigBackend test reports compatible CLI");

                // Switch to failing CLI to verify transient error keeps previous data
                source.cliPath = win.failingCli;
                win.stage = 2;
                return;
            }

            if (win.stage === 2) {
                if (source.loading) {
                    return;
                }
                win.check(source.hasData === true, "transient CLI failure retains previous device data");
                win.check(source.visibleCount === 7, "transient CLI failure preserves visible rows (6 devices + 1 bus root hub)");
                win.check(source.lastError.indexOf("permission denied") !== -1, "transient CLI failure surfaces stderr message");

                // Switch to legacy Zetaphor CLI to verify legacy compatibility warning
                source.cliPath = win.legacyCli;
                win.stage = 3;
                return;
            }

            if (win.stage === 3) {
                if (source.loading) {
                    return;
                }
                win.check(source.isLegacyCli === true, "legacy Zetaphor CLI detected accurately");
                win.check(source.lastError === "", "legacy CLI clears previous error while showing warning banner");

                source.watchUdevEvents = false;
                stepTimer.stop();
                console.log("SUMMARY:", win.assertions, "assertions,", win.failures, "failures");
                Qt.exit(win.failures === 0 ? 0 : 1);
            }
        }
    }
}
