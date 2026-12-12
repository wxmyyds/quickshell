import QtQuick
import QtQuick.Layouts
import qs.Common

Rectangle {
    id: root

    property real contentSpacing: Metrics.spacingS
    property real verticalPadding: Metrics.spacingL
    property real horizontalPadding: Metrics.spacingL
    default property alias content: cardContent.data

    Layout.fillWidth: true
    implicitHeight: cardContent.implicitHeight + root.verticalPadding * 2
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer1

    ColumnLayout {
        id: cardContent

        anchors {
            fill: parent
            leftMargin: root.horizontalPadding
            rightMargin: root.horizontalPadding
            topMargin: root.verticalPadding
            bottomMargin: root.verticalPadding
        }
        spacing: root.contentSpacing
    }
}
