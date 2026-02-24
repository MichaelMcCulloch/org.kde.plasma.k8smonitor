import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: fullRoot

    collapseMarginsHint: true
    Layout.minimumWidth:  Kirigami.Units.gridUnit * 30
    Layout.minimumHeight: Kirigami.Units.gridUnit * 16
    Layout.preferredWidth:  Kirigami.Units.gridUnit * 40
    Layout.preferredHeight: Kirigami.Units.gridUnit * 24

    header: PlasmaExtras.PlasmoidHeading {
        contentItem: ColumnLayout {
            spacing: 0

            // ── Unhealthy banner ──
            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: unhealthyData.length > 0
                type: Kirigami.MessageType.Error
                text: {
                    var names = []
                    for (var i = 0; i < unhealthyData.length; i++)
                        names.push(unhealthyData[i].name)
                    return i18np("%1 unhealthy pod: %2",
                                "%1 unhealthy pods: %2",
                                unhealthyData.length,
                                names.join(", "))
                }
            }

            // ── Header row ──
            RowLayout {
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 2
                    text: {
                        if (root.errorText !== "") return i18n("Error")
                        return i18n("%1 pods", totalPods)
                    }
                }

                PlasmaComponents.ToolButton {
                    icon.name: "view-refresh"
                    onClicked: root.fetchStatus()
                    enabled: !root.loading
                    PlasmaComponents.ToolTip { text: i18n("Refresh") }
                }

                PlasmaComponents.ToolButton {
                    visible: k9sAvailable
                    icon.name: "utilities-terminal"
                    onClicked: executable.exec("konsole -e bash -c \"EDITOR='kate --block' k9s --insecure-skip-tls-verify\"")
                    PlasmaComponents.ToolTip { text: i18n("Open k9s") }
                }
            }

            // ── Tab bar ──
            PlasmaComponents.TabBar {
                id: tabBar
                Layout.fillWidth: true

                PlasmaComponents.TabButton { text: i18n("Nodes") }
                PlasmaComponents.TabButton { text: i18n("Namespaces") }
                PlasmaComponents.TabButton { text: i18n("Deployments") }
                PlasmaComponents.TabButton { text: i18n("Pods") }
            }
        }
    }

    // ── Error state ──
    Kirigami.InlineMessage {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        visible: root.errorText !== "" && !root.loading
        type: Kirigami.MessageType.Error
        text: root.errorText
    }

    // ── Loading state (only on initial load when no data exists yet) ──
    PlasmaComponents.BusyIndicator {
        anchors.centerIn: parent
        visible: root.loading && nodeData.length === 0 && podData.length === 0
        running: visible
    }

    // ── Tab content ──
    StackLayout {
        anchors.fill: parent
        currentIndex: tabBar.currentIndex
        visible: root.errorText === ""

        // ═══ Nodes ═══
        MetricsTable {
            sourceData: nodeData
            columns: [
                {role: "name",   label: i18n("Node"),   flex: 3},
                {role: "status", label: i18n("Status"), flex: 1},
                {role: "cpu",    label: i18n("CPU"),     flex: 1},
                {role: "cpuPct", label: i18n("CPU%"),    flex: 1},
                {role: "mem",    label: i18n("Mem"),     flex: 1},
                {role: "memPct", label: i18n("Mem%"),    flex: 1},
                {role: "age",    label: i18n("Age"),     flex: 1}
            ]
            emptyText: i18n("No node metrics (is metrics-server running?)")
        }

        // ═══ Namespaces ═══
        MetricsTable {
            sourceData: namespaceData
            columns: [
                {role: "name", label: i18n("Namespace"), flex: 3},
                {role: "cpu",  label: i18n("CPU"),       flex: 1},
                {role: "mem",  label: i18n("Mem"),       flex: 1},
                {role: "pods", label: i18n("Pods"),      flex: 1}
            ]
            emptyText: i18n("No namespace data")
        }

        // ═══ Deployments ═══
        MetricsTable {
            sourceData: deploymentData
            columns: [
                {role: "name",      label: i18n("Deployment"), flex: 2},
                {role: "namespace", label: i18n("NS"),         flex: 1},
                {role: "status",    label: i18n("Status"),     flex: 1},
                {role: "cpu",       label: i18n("CPU"),        flex: 1},
                {role: "mem",       label: i18n("Mem"),        flex: 1},
                {role: "pods",      label: i18n("Pods"),       flex: 1}
            ]
            emptyText: i18n("No deployment data")
        }

        // ═══ Pods ═══
        MetricsTable {
            sourceData: podData
            columns: [
                {role: "name",      label: i18n("Pod"),    flex: 3},
                {role: "namespace", label: i18n("NS"),     flex: 1},
                {role: "status",    label: i18n("Status"), flex: 1},
                {role: "cpu",       label: i18n("CPU"),    flex: 1},
                {role: "mem",       label: i18n("Mem"),    flex: 1},
                {role: "age",       label: i18n("Age"),    flex: 1}
            ]
            emptyText: i18n("No pod metrics")
        }
    }
}
