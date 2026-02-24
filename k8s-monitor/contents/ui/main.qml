import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}

    toolTipMainText: i18n("K8s Monitor")
    toolTipSubText: {
        if (errorText !== "") return errorText
        if (unhealthyModel.count > 0)
            return i18np("%1 pod total, %2 unhealthy", "%1 pods total, %2 unhealthy", totalPods, unhealthyModel.count)
        return i18np("%1 pod", "%1 pods", totalPods)
    }

    property string errorText: ""
    property bool loading: false
    property int totalPods: 0

    ListModel { id: unhealthyModel }

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            var exitCode = data["exit code"]
            var stdout = data["stdout"]
            var stderr = data["stderr"]

            if (exitCode === 0) {
                try {
                    var result = JSON.parse(stdout.trim())
                    errorText = ""
                    totalPods = result.total || 0
                    unhealthyModel.clear()
                    if (result.unhealthy) {
                        for (var i = 0; i < result.unhealthy.length; i++) {
                            unhealthyModel.append(result.unhealthy[i])
                        }
                    }
                } catch (e) {
                    errorText = i18n("Failed to parse output")
                }
            } else {
                errorText = stderr.trim() || i18n("kubectl error %1", exitCode)
            }
            loading = false
            disconnectSource(sourceName)
        }

        function exec(cmd) { connectSource(cmd) }
    }

    Timer {
        interval: plasmoid.configuration.refreshInterval * 1000
        running: true
        repeat: true
        onTriggered: fetchStatus()
    }

    Component.onCompleted: fetchStatus()

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh")
            icon.name: "view-refresh"
            onTriggered: fetchStatus()
        }
    ]

    function fetchStatus() {
        if (loading) return
        loading = true
        var scriptPath = Qt.resolvedUrl("../scripts/k8s-monitor.sh").toString()
        if (scriptPath.startsWith("file://")) scriptPath = scriptPath.substring(7)
        var kubeConfig = plasmoid.configuration.kubeConfig || ""
        executable.exec("bash '" + scriptPath + "' '" + kubeConfig + "'")
    }
}