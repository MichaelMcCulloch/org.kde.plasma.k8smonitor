import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: root

    property alias cfg_kubeConfig:      kubeConfigField.text
    property alias cfg_refreshInterval: refreshIntervalField.value

    QQC2.TextField {
        id: kubeConfigField
        Kirigami.FormData.label: i18n("Kubeconfig Path:")
        placeholderText: i18n("Leave empty for default (~/.kube/config)")
    }

    Item { Kirigami.FormData.isSection: true }

    QQC2.SpinBox {
        id: refreshIntervalField
        Kirigami.FormData.label: i18n("Refresh Interval (seconds):")
        from: 5
        to: 3600
        value: 30
    }
}
