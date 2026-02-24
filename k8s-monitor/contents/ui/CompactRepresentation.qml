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

        PlasmaComponents.Label {
            text: {
                if (root.errorText !== "") return "!"
                if (unhealthyModel.count > 0) return totalPods + " ⚠" + unhealthyModel.count
                return String(totalPods)
            }
            font.bold: unhealthyModel.count > 0
            color: unhealthyModel.count > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            Layout.fillHeight: true
            verticalAlignment: Text.AlignVCenter
        }
    }
}
