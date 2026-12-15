import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common

Dialog {
    id: root

    // A filled card is the dialog surface. Keep native modal focus and dismissal.
    property string dialogTitle: ""
    property string messageText: ""
    property Component contentComponent
    property Component actionsComponent
    property Item initialFocusItem
    property real contentPadding: Metrics.spacingL
    property real contentSpacing: Metrics.spacingL
    readonly property alias blurRegionItem: surfaceFill

    implicitWidth: 380
    implicitHeight: contentFrame.implicitHeight
    width: implicitWidth
    height: implicitHeight
    padding: 0
    modal: true
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape
    Overlay.modal: Rectangle {
        color: "transparent"
    }

    background: FilledCardSurface {
        id: surfaceFill
    }

    contentItem: Item {
        id: contentFrame

        implicitWidth: root.implicitWidth
        implicitHeight: contentColumn.implicitHeight + root.contentPadding * 2

        ColumnLayout {
            id: contentColumn

            anchors.fill: parent
            anchors.margins: root.contentPadding
            spacing: root.contentSpacing

            Text {
                Layout.fillWidth: true
                visible: root.dialogTitle.length > 0
                text: root.dialogTitle
                textFormat: Text.PlainText
                color: Appearance.colors.colOnSurface
                font.family: Typography.titleLarge.family
                font.pixelSize: Typography.titleLarge.pixelSize
                font.weight: Typography.titleLarge.weight
                wrapMode: Text.Wrap
            }

            Text {
                Layout.fillWidth: true
                visible: root.messageText.length > 0
                text: root.messageText
                textFormat: Text.PlainText
                color: Appearance.colors.colOnSurfaceVariant
                font.family: Typography.bodyMedium.family
                font.pixelSize: Typography.bodyMedium.pixelSize
                font.weight: Typography.bodyMedium.weight
                wrapMode: Text.Wrap
            }

            Loader {
                id: contentLoader

                Layout.fillWidth: true
                visible: root.contentComponent !== null
                active: root.contentComponent !== null
                sourceComponent: root.contentComponent
                Layout.preferredHeight: item ? item.implicitHeight : 0
            }

            Loader {
                id: actionsLoader

                Layout.fillWidth: true
                visible: root.actionsComponent !== null
                active: root.actionsComponent !== null
                sourceComponent: root.actionsComponent
                Layout.preferredHeight: item ? item.implicitHeight : 0
            }
        }
    }

    onOpened: {
        if (root.initialFocusItem)
            root.initialFocusItem.forceActiveFocus();
    }
}
