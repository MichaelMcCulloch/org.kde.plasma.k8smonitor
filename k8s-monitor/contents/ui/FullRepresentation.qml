import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: fullRoot

    collapseMarginsHint: true
    Layout.minimumWidth:  Kirigami.Units.gridUnit * 14
    Layout.minimumHeight: Kirigami.Units.gridUnit * 8
    Layout.preferredWidth:  Kirigami.Units.gridUnit * 18
    Layout.preferredHeight: Kirigami.Units.gridUnit * 12

    header: PlasmaExtras.PlasmoidHeading {
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 2
                text: {
                    if (root.loading) return i18n("Loading…")
                    if (root.errorText !== "") return i18n("Error")
                    return i18np("%1 pod running", "%1 pods running", totalPods)
                }
            }

            PlasmaComponents.ToolButton {
                icon.name: "view-refresh"
                onClicked: root.fetchStatus()
                enabled: !root.loading
                PlasmaComponents.ToolTip { text: i18n("Refresh") }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        // Error
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: root.errorText !== ""
            type: Kirigami.MessageType.Error
            text: root.errorText
        }

        // Loading
        PlasmaComponents.BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            visible: root.loading && totalPods === 0
            running: visible
        }

        // All healthy
        PlasmaExtras.PlaceholderMessage {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.loading && root.errorText === "" && unhealthyModel.count === 0 && totalPods > 0
            text: i18n("All pods healthy")
            iconName: "dialog-ok"
        }

        // No pods
        PlasmaExtras.PlaceholderMessage {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.loading && root.errorText === "" && totalPods === 0
            text: i18n("No pods found")
            iconName: "edit-none"
        }

        // Unhealthy pods list
        Kirigami.Heading {
            level: 4
            text: i18np("%1 unhealthy pod", "%1 unhealthy pods", unhealthyModel.count)
            color: Kirigami.Theme.negativeTextColor
            visible: unhealthyModel.count > 0
            Layout.fillWidth: true
        }

        PlasmaComponents.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: unhealthyModel.count > 0

            ListView {
                model: unhealthyModel
                clip: true
                delegate: PlasmaComponents.ItemDelegate {
                    width: ListView.view.width
                    contentItem: ColumnLayout {
                        spacing: 0
                        PlasmaComponents.Label {
                            text: model.name
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        PlasmaComponents.Label {
                            text: (model.namespace || "") + " · " + (model.status || "Unknown")
                            opacity: 0.7
                            font: Kirigami.Theme.smallFont
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }
}
