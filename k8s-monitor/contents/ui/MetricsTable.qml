import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: metricsRoot

    property var sourceData: []   // JS array from model layer — input
    property var columns: []      // [{role, label, flex}]
    property string emptyText: i18n("No data")

    // Sort state (persists across refreshes)
    property string sortRole: ""
    property bool sortAscending: true

    // Internal display model (the view-model layer)
    ListModel { id: displayModel }

    // Re-apply sort whenever source data changes
    onSourceDataChanged: rebuildDisplayModel()

    spacing: 0

    // ── Column headers (clickable) ──
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.smallSpacing
        Layout.rightMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: metricsRoot.columns
            MouseArea {
                Layout.fillWidth: modelData.flex >= 2
                Layout.preferredWidth: modelData.flex >= 2 ? -1 : Kirigami.Units.gridUnit * 4
                implicitHeight: headerLabel.implicitHeight

                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (metricsRoot.sortRole === modelData.role) {
                        metricsRoot.sortAscending = !metricsRoot.sortAscending
                    } else {
                        metricsRoot.sortRole = modelData.role
                        metricsRoot.sortAscending = true
                    }
                    rebuildDisplayModel()
                }

                PlasmaComponents.Label {
                    id: headerLabel
                    anchors.fill: parent
                    text: modelData.label + (metricsRoot.sortRole === modelData.role
                        ? (metricsRoot.sortAscending ? " ▲" : " ▼") : "")
                    font.bold: true
                    opacity: metricsRoot.sortRole === modelData.role ? 1.0 : 0.7
                    elide: Text.ElideRight
                    horizontalAlignment: modelData.flex >= 2 ? Text.AlignLeft : Text.AlignRight
                }
            }
        }
    }

    // ── Separator ──
    Kirigami.Separator { Layout.fillWidth: true }

    // ── Empty state ──
    PlasmaExtras.PlaceholderMessage {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: displayModel.count === 0
        text: metricsRoot.emptyText
        iconName: "edit-none"
    }

    // ── Data rows ──
    PlasmaComponents.ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: displayModel.count > 0

        ListView {
            id: listView
            model: displayModel
            clip: true

            delegate: Rectangle {
                id: rowDelegate
                required property int index
                width: listView.width
                height: rowLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
                color: rowDelegate.index % 2 === 0 ? "transparent"
                    : Qt.rgba(Kirigami.Theme.textColor.r,
                              Kirigami.Theme.textColor.g,
                              Kirigami.Theme.textColor.b, 0.04)

                RowLayout {
                    id: rowLayout
                    anchors {
                        fill: parent
                        leftMargin: Kirigami.Units.smallSpacing
                        rightMargin: Kirigami.Units.smallSpacing
                        topMargin: Kirigami.Units.smallSpacing / 2
                        bottomMargin: Kirigami.Units.smallSpacing / 2
                    }
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: metricsRoot.columns
                        PlasmaComponents.Label {
                            property string cellValue: {
                                var v = displayModel.get(rowDelegate.index)
                                return v ? (v[modelData.role] !== undefined ? String(v[modelData.role]) : "") : ""
                            }
                            text: cellValue
                            Layout.fillWidth: modelData.flex >= 2
                            Layout.preferredWidth: modelData.flex >= 2 ? -1 : Kirigami.Units.gridUnit * 4
                            horizontalAlignment: modelData.flex >= 2 ? Text.AlignLeft : Text.AlignRight
                        }
                    }
                }
            }
        }
    }

    // ── ViewModel logic: copy source → sort → display ──
    function rebuildDisplayModel() {
        // Copy source data into a plain JS array
        var items = []
        for (var i = 0; i < sourceData.length; i++) {
            var copy = {}
            for (var c = 0; c < columns.length; c++) {
                var r = columns[c].role
                copy[r] = sourceData[i][r] !== undefined ? sourceData[i][r] : ""
            }
            items.push(copy)
        }

        // Apply sort if active
        if (sortRole) {
            var role = sortRole
            var asc = sortAscending
            items.sort(function(a, b) {
                var va = a[role] !== undefined ? a[role] : ""
                var vb = b[role] !== undefined ? b[role] : ""

                var na = parseAge(String(va))
                var nb = parseAge(String(vb))
                if (isNaN(na)) na = parseFloat(String(va).replace(/[^0-9.\-]/g, ""))
                if (isNaN(nb)) nb = parseFloat(String(vb).replace(/[^0-9.\-]/g, ""))

                var result
                if (!isNaN(na) && !isNaN(nb)) {
                    result = na - nb
                } else {
                    result = String(va).localeCompare(String(vb))
                }
                return asc ? result : -result
            })
        }

        // Write to display model
        displayModel.clear()
        for (var j = 0; j < items.length; j++) {
            displayModel.append(items[j])
        }
    }

    // Convert age strings like "248d13h", "3h45m", "5m" to total minutes
    function parseAge(s) {
        var m = s.match(/^(\d+)d(\d+)h$/)
        if (m) return parseInt(m[1]) * 1440 + parseInt(m[2]) * 60
        m = s.match(/^(\d+)h(\d+)m$/)
        if (m) return parseInt(m[1]) * 60 + parseInt(m[2])
        m = s.match(/^(\d+)m$/)
        if (m) return parseInt(m[1])
        return NaN
    }
}
