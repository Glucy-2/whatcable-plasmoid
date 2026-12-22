pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Rectangle {
    id: root

    property string text: ""
    property string iconName: ""
    property string tone: "neutral"
    property bool boldText: false

    readonly property color toneColor: {
        switch (tone) {
        case "accent": return Kirigami.Theme.highlightColor;
        case "positive": return Kirigami.Theme.positiveTextColor;
        case "warning": return Kirigami.Theme.neutralTextColor;
        case "negative": return Kirigami.Theme.negativeTextColor;
        default: return Kirigami.Theme.textColor;
        }
    }

    visible: text.length > 0
    radius: Kirigami.Units.cornerRadius
    color: Qt.alpha(toneColor, tone === "neutral" ? 0.09 : 0.16)
    border.width: 1
    border.color: Qt.alpha(toneColor, tone === "neutral" ? 0.18 : 0.35)
    implicitWidth: contentRow.implicitWidth + Kirigami.Units.smallSpacing * 2.4
    implicitHeight: Math.max(contentRow.implicitHeight + 4, Kirigami.Units.gridUnit * 1.1)

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 3

        Kirigami.Icon {
            visible: root.iconName.length > 0
            source: root.iconName
            Layout.preferredWidth: Kirigami.Units.iconSizes.small * 0.85
            Layout.preferredHeight: Kirigami.Units.iconSizes.small * 0.85
        }

        PlasmaComponents3.Label {
            text: root.text
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.bold: root.boldText || root.tone !== "neutral"
            color: root.tone === "neutral" ? Kirigami.Theme.textColor : root.toneColor
        }
    }
}
