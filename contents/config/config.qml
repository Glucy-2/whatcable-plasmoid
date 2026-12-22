pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: "Display & Filtering"
        icon: "preferences-desktop-display"
        source: "config/ConfigDisplay.qml"
    }

    ConfigCategory {
        name: "Events & Refresh"
        icon: "preferences-system-time"
        source: "config/ConfigRefresh.qml"
    }

    ConfigCategory {
        name: "Backend CLI"
        icon: "utilities-terminal"
        source: "config/ConfigBackend.qml"
    }
}
