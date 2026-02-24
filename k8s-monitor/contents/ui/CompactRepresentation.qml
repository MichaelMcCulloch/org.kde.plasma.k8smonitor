import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

MouseArea {
    id: compactRoot

    property bool wasExpanded: false

    acceptedButtons: Qt.LeftButton
    hoverEnabled: true

    onPressed: wasExpanded = root.expanded
    onClicked: root.expanded = !wasExpanded

    Kirigami.Icon {
        id: icon
        source: {
            if (root.loading) return "view-refresh"
            if (root.errorText !== "") return "dialog-error"
            return "applications-system"
        }
        active: compactRoot.containsMouse
        anchors.fill: parent

        // Spin animation while loading
        RotationAnimation on rotation {
            running: root.loading
            from: 0
            to: 360
            duration: 1500
            loops: Animation.Infinite
        }
    }

    // Badge showing resource count
    Rectangle {
        visible: !root.loading && root.errorText === "" && resourceModel.count > 0
        width: Math.max(badgeLabel.implicitWidth + Kirigami.Units.smallSpacing * 2,
                        height)
        height: badgeLabel.implicitHeight + Kirigami.Units.smallSpacing
        radius: height / 2
        color: Kirigami.Theme.highlightColor
        anchors {
            top: parent.top
            right: parent.right
            topMargin: -Kirigami.Units.smallSpacing
            rightMargin: -Kirigami.Units.smallSpacing
        }

        PlasmaComponents.Label {
            id: badgeLabel
            anchors.centerIn: parent
            text: resourceModel.count
            font.pixelSize: Math.max(parent.height * 0.6, Kirigami.Theme.smallFont.pixelSize)
            color: Kirigami.Theme.highlightedTextColor
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
