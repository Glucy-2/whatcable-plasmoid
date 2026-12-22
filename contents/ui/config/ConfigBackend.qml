pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard
import "../../code/utils.js" as Utils
import ".." as UI

FormCard.FormCardPage {
    id: root

    bottomPadding: Kirigami.Units.largeSpacing

    property alias cfg_cliPath: cliPathField.text

    readonly property bool testing: testRunner.busy
    property bool testDone: false
    property int testMessageType: Kirigami.MessageType.Information
    property string testResultText: ""

    function _finishTest(msgType: int, text: string) {
        testMessageType = msgType;
        testResultText = text;
        testDone = true;
    }

    function runCliTest() {
        if (testing) {
            return;
        }
        testDone = false;
        const cmd = Utils.buildShellCommand(cliPathField.text, ["--json"])
            + " && printf '\\n---WC_PROBE---\\n' && (" + Utils.buildProbeCommand(cliPathField.text) + ")";
        testRunner.run(cmd);
    }

    UI.CommandRunner {
        id: testRunner
        timeoutMs: 10000

        onFinished: (exitCode, stdoutText, stderrText) => {
            const splitProbe = stdoutText.split("---WC_PROBE---");
            const res = Utils.evaluateCliResult(exitCode, splitProbe[0], stderrText);
            if (!res.ok) {
                root._finishTest(Kirigami.MessageType.Error,
                    res.missing
                        ? "Executable not found. Make sure vzaliva/whatcable-linux-cli is installed, or enter its full path above."
                        : res.error);
                return;
            }
            const probeInfo = Utils.parseProbeOutput(splitProbe[1]);
            const isLegacy = res.flavor === "legacy" || (res.flavor === "unknown" && probeInfo.isLegacy === true);
            const verSuffix = probeInfo.version ? (" (" + probeInfo.version + ")") : "";
            const count = res.devices.length;

            if (isLegacy) {
                root._finishTest(Kirigami.MessageType.Warning,
                    "Detected legacy Zetaphor/whatcable-linux" + verSuffix
                    + " (" + count + " entries). Switch to vzaliva/whatcable-linux-cli for accurate USB-PD and E-Marker support.");
            } else {
                root._finishTest(Kirigami.MessageType.Positive,
                    "Connected! Compatible whatcable-linux-cli" + verSuffix
                    + " detected (" + count + (count === 1 ? " port/device found)." : " ports/devices found)."));
            }
        }

        onTimedOut: root._finishTest(Kirigami.MessageType.Error, "CLI test timed out after 10 seconds.")
    }

    FormCard.FormHeader { title: "whatcable-linux CLI" }

    FormCard.FormCard {
        autoSeparators: true

        FormCard.FormTextFieldDelegate {
            id: cliPathField
            label: "Executable path or command"
            placeholderText: "whatcable-linux or /path/to/whatcable-linux"
            description: "Searches PATH, ~/.local/bin, and /usr/local/bin by default. Requires the maintained vzaliva/whatcable-linux-cli fork."
            status: root.testMessageType
            statusMessage: root.testDone ? root.testResultText : ""
            onAccepted: root.runCliTest()

            trailing: QQC2.Button {
                icon.name: "checkmark"
                text: root.testing ? "Testing…" : "Test Connection"
                enabled: !root.testing
                onClicked: root.runCliTest()
            }
        }
    }

    FormCard.FormSectionText {
        text: "Install the maintained fork with: cargo install --git https://github.com/vzaliva/whatcable-linux-cli.git"
    }
}
