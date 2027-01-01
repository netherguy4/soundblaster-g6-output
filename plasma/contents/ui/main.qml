import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import "../code/status.mjs" as Status

PlasmoidItem {
    id: root
    readonly property bool russian: Qt.locale().name.startsWith("ru")

    property string output: ""
    property var direct: null
    property bool present: false
    property string problem: ""
    property string error: ""
    property bool busy: false
    property bool discardRead: false
    readonly property bool connected: output === "headphones" || output === "speakers"
    readonly property string executable: "PATH=\"$HOME/.local/bin:$PATH\" g6-output"
    readonly property string statusCommand: executable + " status --json"
    toolTipMainText: qsTr("Sound BlasterX G6")
    toolTipSubText: root.error || root.problem || root.outputLabel()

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
            text: root.directLabel()
            enabled: root.connected && !root.busy && root.direct !== null
            onTriggered: root.run(root.direct ? "direct off" : "direct on")
        }
    ]

    function outputLabel() {
        switch (output) {
        case "headphones": return (root.russian ? "Наушники" : qsTr("Headphones"))
        case "speakers": return (root.russian ? "Колонки" : qsTr("Speakers"))
        }
        if (!present)
            return root.russian ? "G6 отключён" : qsTr("G6 disconnected")
        return root.russian ? "Выход недоступен" : qsTr("Output unavailable")
    }

    function directLabel() {
        return root.direct
            ? (root.russian ? "Выключить Direct Mode" : qsTr("Turn Direct Mode off"))
            : (root.russian ? "Включить Direct Mode" : qsTr("Turn Direct Mode on"))
    }

    function run(operation) {
        if (busy || !connected)
            return
        busy = true
        error = ""
        commands.connectSource(executable + " " + operation)
    }

    function refresh() {
        status.connectSource(statusCommand)
    }

    function applyStatus(exitCode, text) {
        const report = Status.parseStatus(text)
        present = report.connected
        output = report.output
        direct = report.direct
        if (exitCode === 127)
            problem = russian ? "Программа g6-output не найдена. Запустите install.sh" : qsTr("g6-output was not found. Run install.sh")
        else if (report.outdated)
            problem = russian ? "Версии виджета и g6-output не совпадают. Запустите install.sh" : qsTr("The widget and g6-output versions do not match. Run install.sh")
        else
            problem = report.error
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Plasma5Support.DataSource {
        id: status
        engine: "executable"
        onNewData: (source, result) => {
            disconnectSource(source)
            if (root.discardRead) {
                root.discardRead = false
                Qt.callLater(root.refresh)
            } else if (!root.busy) {
                root.applyStatus(result["exit code"], result.stdout || "")
            }
        }
    }

    Plasma5Support.DataSource {
        id: commands
        engine: "executable"

        onNewData: (source, result) => {
            disconnectSource(source)
            root.busy = false
            root.discardRead = status.connectedSources.length > 0
            if (result["exit code"] !== 0)
                root.error = (result.stderr || "").trim() || (root.russian ? "Не удалось выполнить команду G6" : qsTr("G6 did not accept the command"))
            root.refresh()
        }
    }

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
            text: root.directLabel()
            enabled: root.connected && !root.busy && root.direct !== null
            onClicked: root.run(root.direct ? "direct off" : "direct on")
        }
        PlasmaComponents.Label {
            readonly property string message: root.error || root.problem
            visible: message.length > 0
            text: message
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }
}
