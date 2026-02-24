import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

Item {
    id: compactRoot

    Layout.preferredWidth: rowContent.implicitWidth + Kirigami.Units.smallSpacing * 2

    RowLayout {
        id: rowContent
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        Image {
            source: Qt.resolvedUrl("Kubernetes_logo.svg")
            Layout.fillHeight: true
            Layout.preferredWidth: height
            fillMode: Image.PreserveAspectFit
            sourceSize.height: height
        }

        ColumnLayout {
            spacing: 0
            Layout.fillHeight: true

            PlasmaComponents.Label {
                text: root.errorText !== "" ? "!" : totalCpu
                color: unhealthyData.length > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }

            PlasmaComponents.Label {
                text: root.errorText !== "" ? "" : totalMem
                color: unhealthyData.length > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        property bool wasExpanded: false
        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded
    }
}
