pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

GridLayout {
    id: root

    // Array of { label, value, bold?, mono?, keyMono?, noWrap?, wrapAnywhere? }
    property var entries: []

    readonly property var _cells: {
        const out = [];
        const src = Array.isArray(entries) ? entries : [];
        for (let i = 0; i < src.length; ++i) {
            const r = src[i];
            if (!r || !r.value) {
                continue;
            }
            out.push({
                text: String(r.label || ""),
                isKey: true,
                bold: false,
                mono: Boolean(r.keyMono),
                wrap: Text.NoWrap
            });
            out.push({
                text: String(r.value),
                isKey: false,
                bold: Boolean(r.bold),
                mono: Boolean(r.mono),
                wrap: r.wrapAnywhere ? Text.WrapAnywhere : (r.noWrap ? Text.NoWrap : Text.WordWrap)
            });
        }
        return out;
    }

    visible: _cells.length > 0
    columns: 2
    columnSpacing: Kirigami.Units.largeSpacing
    rowSpacing: 3

    Repeater {
        model: root._cells

        delegate: PlasmaComponents3.Label {
            required property var modelData
            text: modelData.text
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.bold: modelData.bold
            font.family: modelData.mono ? "monospace" : Kirigami.Theme.defaultFont.family
            opacity: modelData.isKey ? 0.72 : 1.0
            wrapMode: modelData.wrap
            Layout.fillWidth: !modelData.isKey
        }
    }
}
