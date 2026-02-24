import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

MouseArea {
    id: compactRoot

    property bool wasExpanded: false
    acceptedButtons: Qt.LeftButton
    hoverEnabled: true

    onPressed: wasExpanded = root.expanded
    onClicked: root.expanded = !wasExpanded

    RowLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            source: root.errorText !== "" ? "dialog-error" : "applications-system"
            Layout.fillHeight: true
            Layout.preferredWidth: height
        }

        ColumnLayout {
            spacing: 0
            Layout.fillHeight: true

            PlasmaComponents.Label {
                text: root.errorText !== "" ? "!" : totalCpu
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                color: unhealthyData.length > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }

            PlasmaComponents.Label {
                text: root.errorText !== "" ? "" : totalMem
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                color: unhealthyData.length > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
        }
    }
}
