pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Rectangle {
    id: root

    property string message: ""
    property bool active: false

    function showFeedback(text: string) {
        message = text;
        active = true;
        dismissTimer.restart();
    }

    visible: opacity > 0.01
    opacity: active ? 1.0 : 0.0
    radius: Kirigami.Units.cornerRadius * 1.2
    color: Kirigami.Theme.backgroundColor
    border.width: 1
    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.45)

    implicitWidth: Math.min(parent ? parent.width - Kirigami.Units.largeSpacing * 2 : 360,
                            Math.max(180, toastRow.implicitWidth + Kirigami.Units.largeSpacing * 1.5))
    implicitHeight: toastRow.implicitHeight + Kirigami.Units.smallSpacing * 1.8

    Behavior on opacity {
        NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
    }

    Timer {
        id: dismissTimer
        interval: 2000
        onTriggered: root.active = false
    }

    RowLayout {
        id: toastRow
        anchors.fill: parent
        anchors.leftMargin: Kirigami.Units.smallSpacing * 1.5
        anchors.rightMargin: Kirigami.Units.smallSpacing * 1.5
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: "dialog-ok-apply"
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
        }

        PlasmaComponents3.Label {
            text: root.message
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
}
