import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: metricsRoot

    property var model
    property var columns: []  // [{role, label, flex}]
    property string emptyText: i18n("No data")

    // Sort state
    property string sortRole: ""
    property bool sortAscending: true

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
                    sortModel()
                }

                PlasmaComponents.Label {
                    id: headerLabel
                    anchors.fill: parent
                    text: modelData.label + (metricsRoot.sortRole === modelData.role
                        ? (metricsRoot.sortAscending ? " ▲" : " ▼") : "")
                    font.bold: true
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    opacity: metricsRoot.sortRole === modelData.role ? 1.0 : 0.7
                    elide: Text.ElideRight
                    horizontalAlignment: modelData.flex >= 2 ? Text.AlignLeft : Text.AlignRight
                }
            }
        }
    }

    // ── Separator ──
    Kirigami.Separator {
        Layout.fillWidth: true
    }

    // ── Empty state ──
    PlasmaExtras.PlaceholderMessage {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: metricsRoot.model.count === 0
        text: metricsRoot.emptyText
        iconName: "edit-none"
    }

    // ── Data rows ──
    PlasmaComponents.ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: metricsRoot.model.count > 0

        ListView {
            id: listView
            model: metricsRoot.model
            clip: true

            delegate: Rectangle {
                id: rowDelegate
                required property int index
                width: listView.width
                height: rowLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
                color: rowDelegate.index % 2 === 0 ? "transparent" : Qt.rgba(Kirigami.Theme.textColor.r,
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
                                var v = listView.model.get(rowDelegate.index)
                                return v ? (v[modelData.role] !== undefined ? String(v[modelData.role]) : "") : ""
                            }
                            text: cellValue
                            elide: Text.ElideMiddle
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            Layout.fillWidth: modelData.flex >= 2
                            Layout.preferredWidth: modelData.flex >= 2 ? -1 : Kirigami.Units.gridUnit * 4
                            horizontalAlignment: modelData.flex >= 2 ? Text.AlignLeft : Text.AlignRight
                        }
                    }
                }
            }
        }
    }

    // ── Sort logic ──
    function sortModel() {
        var role = metricsRoot.sortRole
        if (!role || metricsRoot.model.count <= 1) return

        // Extract items into plain JS objects (deep copy — model.get() returns live refs)
        var items = []
        for (var i = 0; i < metricsRoot.model.count; i++) {
            var src = metricsRoot.model.get(i)
            var copy = {}
            for (var c = 0; c < metricsRoot.columns.length; c++) {
                var r = metricsRoot.columns[c].role
                copy[r] = src[r] !== undefined ? src[r] : ""
            }
            items.push(copy)
        }

        items.sort(function(a, b) {
            var va = a[role] !== undefined ? a[role] : ""
            var vb = b[role] !== undefined ? b[role] : ""

            // Try numeric comparison (strip units like "m", "Mi", "%")
            var na = parseFloat(String(va).replace(/[^0-9.\-]/g, ""))
            var nb = parseFloat(String(vb).replace(/[^0-9.\-]/g, ""))

            var result
            if (!isNaN(na) && !isNaN(nb)) {
                result = na - nb
            } else {
                result = String(va).localeCompare(String(vb))
            }

            return metricsRoot.sortAscending ? result : -result
        })

        // Rewrite model in sorted order
        metricsRoot.model.clear()
        for (var j = 0; j < items.length; j++) {
            metricsRoot.model.append(items[j])
        }
    }
}
