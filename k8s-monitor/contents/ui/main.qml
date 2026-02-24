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

    // ── Compact / Full switching ──
    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}
    preferredRepresentation: fullRepresentation

    toolTipMainText: i18n("K8s Monitor")
    toolTipSubText: {
        if (errorText !== "") return i18n("Error: %1", errorText);
        return i18np("%1 resource", "%1 resources", resourceModel.count);
    }

    // ── Shared state ──
    property string errorText: ""
    property bool loading: false

    ListModel { id: resourceModel }

    // ── Executable DataSource (Plasma 6 way via plasma5support) ──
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
                    updateResourceModel(result.resources)
                } catch (e) {
                    errorText = i18n("Failed to parse kubectl output")
                }
            } else {
                errorText = stderr.trim() || i18n("kubectl exited with code %1", exitCode)
            }
            loading = false
            disconnectSource(sourceName)
        }

        function exec(cmd) {
            connectSource(cmd)
        }
    }

    // ── Refresh timer ──
    Timer {
        id: refreshTimer
        interval: plasmoid.configuration.refreshInterval * 1000
        running: true
        repeat: true
        onTriggered: fetchK8sStatus()
    }

    Component.onCompleted: fetchK8sStatus()

    // ── Context actions ──
    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh Now")
            icon.name: "view-refresh"
            onTriggered: fetchK8sStatus()
        }
    ]

    // ── Logic ──
    function fetchK8sStatus() {
        if (loading) return
        loading = true

        var scriptPath = Qt.resolvedUrl("../scripts/k8s-monitor.sh").toString()
        // Strip the file:// prefix for shell execution
        if (scriptPath.startsWith("file://")) {
            scriptPath = scriptPath.substring(7)
        }

        var resourceKind = plasmoid.configuration.resourceKind || "pods"
        var namespaces   = plasmoid.configuration.namespaces   || "all"
        var kubeConfig   = plasmoid.configuration.kubeConfig   || ""

        var cmd = "bash '" + scriptPath + "' '" + resourceKind + "' '" + namespaces + "' '" + kubeConfig + "'"
        executable.exec(cmd)
    }

    function updateResourceModel(resources) {
        resourceModel.clear()
        if (!resources) return
        for (var i = 0; i < resources.length; i++) {
            resourceModel.append({
                name:      resources[i].name      || "",
                namespace: resources[i].namespace  || "",
                status:    resources[i].status     || "N/A"
            })
        }
    }
}