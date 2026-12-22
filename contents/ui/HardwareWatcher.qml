pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support
import "../code/cli.js" as Cli

Item {
    id: root

    property bool watchEnabled: true
    property bool active: true
    property int debounceMs: 400
    property string scriptPath: ""
    property bool foreground: false
    property int foregroundPollSec: 5
    property int backgroundPollSec: 0

    property bool liveActive: false
    property bool _ready: false
    property bool _destroying: false
    property string _pendingReason: "event"
    property bool _acKnown: false
    property bool _lastAcPlugged: false

    signal eventTriggered(string reason)
    signal pollTriggered(string reason)

    function notifyEvent(reason: string) {
        _pendingReason = reason || "event";
        if (!maxWaitTimer.running) {
            maxWaitTimer.restart();
        }
        debounceTimer.restart();
    }

    function _flushCoalescedEvent() {
        debounceTimer.stop();
        maxWaitTimer.stop();
        eventTriggered(_pendingReason || "event");
    }

    function _startWatch() {
        if (!_ready || _destroying || !watchEnabled || !active) {
            _stopWatch();
            return;
        }
        if (watchRunner.busy || retryTimer.running || !scriptPath.trim()) {
            return;
        }
        liveActive = true;
        watchRunner.run(Cli.buildUdevWatchCommand(scriptPath, debounceMs));
    }

    function _stopWatch() {
        retryTimer.stop();
        rearmTimer.stop();
        watchRunner.cancel();
        liveActive = false;
    }

    function _restartWatch() {
        _stopWatch();
        if (watchEnabled && active && !_destroying) {
            _startWatch();
        }
    }

    onWatchEnabledChanged: {
        if (_ready) {
            configTimer.stop();
            if (watchEnabled) {
                _startWatch();
            } else {
                _stopWatch();
            }
        }
    }

    onDebounceMsChanged: {
        if (_ready && watchEnabled) {
            configTimer.restart();
        }
    }

    onScriptPathChanged: {
        if (_ready && watchEnabled) {
            configTimer.restart();
        }
    }

    CommandRunner {
        id: watchRunner

        onFinished: (exitCode, stdoutText, _stderrText) => {
            if (root._destroying || !root.watchEnabled) {
                root.liveActive = false;
                return;
            }
            if (exitCode === 0 && stdoutText.trim().indexOf("\"events\"") !== -1) {
                root.eventTriggered("event");
                rearmTimer.restart();
            } else {
                root.liveActive = false;
                if (exitCode !== 127) {
                    retryTimer.restart();
                }
            }
        }
    }

    Plasma5Support.DataSource {
        id: powerFallbackSource
        engine: "powermanagement"
        connectedSources: (!root.liveActive && root.watchEnabled) ? ["AC Adapter"] : []

        onNewData: (sourceName, data) => {
            if (sourceName !== "AC Adapter" || !data) {
                return;
            }
            const plugged = Boolean(data["Plugged in"]);
            if (root._acKnown && plugged !== root._lastAcPlugged) {
                root.notifyEvent("power");
            }
            root._acKnown = true;
            root._lastAcPlugged = plugged;
        }
    }

    Timer { id: rearmTimer; interval: 60; onTriggered: root._startWatch() }
    Timer { id: retryTimer; interval: 5000; onTriggered: root._startWatch() }
    Timer { id: configTimer; interval: 300; onTriggered: root._restartWatch() }
    Timer { id: debounceTimer; interval: Math.max(100, root.debounceMs); onTriggered: root._flushCoalescedEvent() }
    Timer { id: maxWaitTimer; interval: Math.max(1500, root.debounceMs * 4); onTriggered: root._flushCoalescedEvent() }

    Timer {
        interval: Math.max(1, root.foregroundPollSec) * 1000
        repeat: true
        running: root.active && root.foreground && root.foregroundPollSec > 0
        onTriggered: root.pollTriggered("poll")
    }

    Timer {
        interval: Math.max(5, root.backgroundPollSec) * 1000
        repeat: true
        running: root.active && !root.foreground && root.backgroundPollSec > 0
        onTriggered: root.pollTriggered("background")
    }

    Component.onCompleted: {
        _ready = true;
        if (active && watchEnabled) {
            _startWatch();
        }
    }

    Component.onDestruction: {
        _destroying = true;
        _stopWatch();
    }
}
