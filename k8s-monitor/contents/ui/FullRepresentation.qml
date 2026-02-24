import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: fullRoot

    collapseMarginsHint: true

    Layout.minimumWidth:  Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 14
    Layout.preferredWidth:  Kirigami.Units.gridUnit * 24
    Layout.preferredHeight: Kirigami.Units.gridUnit * 20

    header: PlasmaExtras.PlasmoidHeading {
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 2
                text: {
                    if (root.loading) return i18n("Loading…")
                    if (root.errorText !== "") return i18n("Error")
                    return i18np("%1 resource", "%1 resources", resourceModel.count)
                }
            }

            PlasmaComponents.ToolButton {
                icon.name: "view-refresh"
                onClicked: root.fetchK8sStatus()
                PlasmaComponents.ToolTip { text: i18n("Refresh") }
                enabled: !root.loading
            }
        }
    }

    // ── Error banner ──
    Kirigami.InlineMessage {
        id: errorBanner
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        visible: root.errorText !== ""
        type: Kirigami.MessageType.Error
        text: root.errorText
    }

    // ── Loading indicator ──
    PlasmaComponents.BusyIndicator {
        anchors.centerIn: parent
        visible: root.loading && resourceModel.count === 0
        running: visible
    }

    // ── Empty state ──
    PlasmaExtras.PlaceholderMessage {
        anchors.centerIn: parent
        visible: !root.loading && root.errorText === "" && resourceModel.count === 0
        text: i18n("No resources found")
        iconName: "edit-none"
    }

    // ── Resource list ──
    PlasmaComponents.ScrollView {
        anchors {
            top: errorBanner.visible ? errorBanner.bottom : parent.top
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: errorBanner.visible ? Kirigami.Units.smallSpacing : 0
        }
        visible: resourceModel.count > 0

        ListView {
            id: resourceList
            model: resourceModel
            clip: true

            delegate: PlasmaExtras.ExpandableListItem {
                title: model.name
                subtitle: model.namespace ? i18n("Namespace: %1", model.namespace) : ""
                icon: statusIcon(model.status)

                customExpandedViewContent: Component {
                    ColumnLayout {
                        spacing: Kirigami.Units.smallSpacing

                        PlasmaComponents.Label {
                            text: i18n("Status: %1", model.status)
                            Layout.fillWidth: true
                        }

                        PlasmaComponents.Label {
                            text: i18n("Name: %1", model.name)
                            Layout.fillWidth: true
                            opacity: 0.7
                        }

                        PlasmaComponents.Label {
                            visible: model.namespace !== ""
                            text: i18n("Namespace: %1", model.namespace)
                            Layout.fillWidth: true
                            opacity: 0.7
                        }
                    }
                }
            }
        }
    }

    function statusIcon(status) {
        switch (status) {
            case "Running":     return "media-playback-start"
            case "Succeeded":   return "dialog-ok"
            case "Pending":     return "chronometer"
            case "Failed":      return "dialog-error"
            case "Unknown":     return "dialog-question"
            default:            return "dialog-information"
        }
    }
}
