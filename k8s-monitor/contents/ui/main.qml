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
            return i18n("%1 pods · %2 unhealthy", totalPods, unhealthyModel.count)
        return i18n("%1 pods · all healthy", totalPods)
    }

    property string errorText: ""
    property bool loading: false
    property int totalPods: 0
    property string totalCpu: "0m"
    property string totalMem: "0Mi"

    ListModel { id: nodeModel }
    ListModel { id: podModel }
    ListModel { id: namespaceModel }
    ListModel { id: deploymentModel }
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
                    var r = JSON.parse(stdout.trim())
                    errorText = ""
                    totalPods = r.total || 0

                    fillModel(nodeModel, r.nodes || [])
                    fillModel(podModel, r.pods || [])
                    fillModel(namespaceModel, r.namespaces || [])
                    fillModel(deploymentModel, r.deployments || [])
                    fillModel(unhealthyModel, r.unhealthy || [])

                    // Sum CPU/mem across nodes
                    var cpuSum = 0, memSum = 0
                    var nodes = r.nodes || []
                    for (var i = 0; i < nodes.length; i++) {
                        cpuSum += parseInt(String(nodes[i].cpu).replace(/[^0-9]/g, "")) || 0
                        memSum += parseInt(String(nodes[i].mem).replace(/[^0-9]/g, "")) || 0
                    }
                    totalCpu = cpuSum >= 1000 ? (cpuSum / 1000).toFixed(1) + "c" : cpuSum + "m"
                    totalMem = memSum >= 1024 ? (memSum / 1024).toFixed(1) + "Gi" : memSum + "Mi"
                } catch (e) {
                    errorText = i18n("Parse error: %1", e.message)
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

    function fillModel(model, arr) {
        model.clear()
        for (var i = 0; i < arr.length; i++) {
            model.append(arr[i])
        }
    }
}