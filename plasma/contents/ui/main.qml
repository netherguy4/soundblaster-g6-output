import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root
    readonly property bool russian: Qt.locale().name.startsWith("ru")

    property string output: ""
    property string directMode: ""
    property string error: ""
    property bool busy: false
    readonly property bool connected: output === "headphones" || output === "speakers"
    readonly property string executable: "g6-output"
    readonly property string statusCommand: executable + " status"
    toolTipMainText: qsTr("Sound BlasterX G6")
    toolTipSubText: root.error || root.outputLabel()

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: root.russian ? "Наушники" : qsTr("Headphones")
            icon.name: "audio-headphones-symbolic"
            enabled: root.connected && !root.busy && root.output !== "headphones"
            onTriggered: root.run("headphones")
        },
        PlasmaCore.Action {
            text: root.russian ? "Колонки" : qsTr("Speakers")
            icon.name: "audio-speakers-symbolic"
            enabled: root.connected && !root.busy && root.output !== "speakers"
            onTriggered: root.run("speakers")
        },
        PlasmaCore.Action {
            text: root.russian ? "Переключить Direct Mode" : qsTr("Toggle Direct Mode")
            enabled: root.connected && !root.busy
            onTriggered: root.run("direct toggle")
        }
    ]

    function outputLabel() {
        switch (output) {
        case "headphones": return (root.russian ? "Наушники" : qsTr("Headphones"))
        case "speakers": return (root.russian ? "Колонки" : qsTr("Speakers"))
        case "disconnected": return (root.russian ? "G6 отключён" : qsTr("G6 disconnected"))
        default: return (root.russian ? "Выход недоступен" : qsTr("Output unavailable"))
        }
    }

    function run(operation) {
        if (busy || !connected)
            return
        busy = true
        error = ""
        commands.connectSource(executable + " " + operation)
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: status.connectSource(root.statusCommand)
    }

    Plasma5Support.DataSource {
        id: status
        engine: "executable"
        onNewData: (source, result) => {
            disconnectSource(source)
            if (!root.busy)
                root.output = result["exit code"] === 0 ? (result.stdout || "").trim() : "unknown"
            if (!root.connected)
                root.directMode = ""
        }
    }

    Plasma5Support.DataSource {
        id: commands
        engine: "executable"

        onNewData: (source, result) => {
            disconnectSource(source)
            const value = (result.stdout || "").trim()
            if (result["exit code"] !== 0) {
                root.error = (root.russian ? "Не удалось выполнить команду G6" : qsTr("G6 did not accept the command"))
            } else if (value === "headphones" || value === "speakers") {
                root.output = value
            } else if (value === "on" || value === "off") {
                root.directMode = value
            }
            root.busy = false
        }
    }

    onExpandedChanged: if (expanded && connected && !directMode) run("direct")

    compactRepresentation: PlasmaComponents.ToolButton {
        Layout.fillHeight: true
        icon.name: root.output === "headphones" ? "audio-headphones-symbolic" : "audio-speakers-symbolic"
        text: root.russian ? "Переключить выход G6" : qsTr("Switch G6 output")
        display: PlasmaComponents.ToolButton.IconOnly
        opacity: root.connected ? 1 : 0.5
        onClicked: root.run("toggle")
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 15
        Layout.preferredHeight: implicitHeight

        PlasmaComponents.Label {
            text: root.outputLabel()
            font.bold: true
        }
        PlasmaComponents.Button {
            text: (root.russian ? "Наушники" : qsTr("Headphones"))
            enabled: root.connected && !root.busy && root.output !== "headphones"
            onClicked: root.run("headphones")
        }
        PlasmaComponents.Button {
            text: (root.russian ? "Колонки" : qsTr("Speakers"))
            enabled: root.connected && !root.busy && root.output !== "speakers"
            onClicked: root.run("speakers")
        }
        PlasmaComponents.Button {
            text: root.directMode === "on" ? (root.russian ? "Выключить Direct Mode" : qsTr("Turn Direct Mode off")) : (root.russian ? "Включить Direct Mode" : qsTr("Turn Direct Mode on"))
            enabled: root.connected && !root.busy && root.directMode.length > 0
            onClicked: root.run(root.directMode === "on" ? "direct off" : "direct on")
        }
        PlasmaComponents.Label {
            visible: root.error.length > 0
            text: root.error
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }
}
