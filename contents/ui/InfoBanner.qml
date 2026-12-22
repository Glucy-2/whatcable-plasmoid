pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Rectangle {
    id: root

    // "neutral" | "accent" | "warning"
    property string tone: "neutral"
    property string iconName: "dialog-information"
    property string title: ""
    property string detail: ""

    readonly property color toneColor: {
        switch (tone) {
        case "warning": return Kirigami.Theme.neutralTextColor;
        case "accent": return Kirigami.Theme.highlightColor;
        default: return Kirigami.Theme.textColor;
        }
    }

    radius: Kirigami.Units.cornerRadius
    color: Qt.alpha(toneColor, tone === "neutral" ? 0.04 : 0.13)
    border.width: 1
    border.color: Qt.alpha(toneColor, tone === "neutral" ? 0.14 : 0.34)
    implicitHeight: row.implicitHeight + Kirigami.Units.smallSpacing * 1.8

    RowLayout {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Kirigami.Units.smallSpacing * 0.9
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            visible: root.iconName.length > 0
            source: root.iconName
            opacity: root.tone === "neutral" ? 0.72 : 1.0
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
            Layout.alignment: Qt.AlignTop
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            PlasmaComponents3.Label {
                visible: root.title.length > 0
                text: root.title
                font.bold: true
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: root.tone === "neutral" ? 0.86 : 1.0
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                visible: root.detail.length > 0
                text: root.detail
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: root.title.length > 0 ? (root.tone === "neutral" ? 0.68 : 0.86) : 1.0
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
    }
}
