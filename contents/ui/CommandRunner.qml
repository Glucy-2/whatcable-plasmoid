pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

Item {
    id: root

    property int timeoutMs: 0
    readonly property bool busy: _activeCmd.length > 0

    property string _activeCmd: ""
    property int _seq: 0

    signal finished(int exitCode, string stdoutText, string stderrText)
    signal timedOut()

    function run(command: string) {
        cancel();
        if (!command || command.trim().length === 0) {
            return;
        }
        _seq += 1;
        _activeCmd = command + " #seq=" + _seq;
        if (timeoutMs > 0) {
            watchdog.restart();
        }
        execSource.connectSource(_activeCmd);
    }

    function cancel() {
        watchdog.stop();
        if (_activeCmd.length > 0) {
            const cmd = _activeCmd;
            _activeCmd = "";
            execSource.disconnectSource(cmd);
        }
    }

    Plasma5Support.DataSource {
        id: execSource
        engine: "executable"
        connectedSources: []

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (sourceName !== root._activeCmd) {
                return;
            }
            watchdog.stop();
            root._activeCmd = "";
            const exitCode = (data["exit code"] !== undefined) ? Number(data["exit code"]) : -1;
            root.finished(exitCode, String(data["stdout"] || ""), String(data["stderr"] || ""));
        }
    }

    Timer {
        id: watchdog
        interval: Math.max(100, root.timeoutMs)
        onTriggered: {
            if (root.busy) {
                root.cancel();
                root.timedOut();
            }
        }
    }

    Component.onDestruction: cancel()
}
