import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import qs.Common
import qs.Components
import qs.Services
import qs.Widgets.common

Item {
    id: root

    property var model: []
    property string currentValue: ""
    property int buttonHeight: 36
    property int minimumWidth: 112
    property int maximumWidth: 172
    property int menuMinimumWidth: Appearance.menu.minimumWidth
    property int menuMaximumWidth: Appearance.menu.maximumWidth
    property string leadingIcon: ""
    readonly property int gap: 2
    readonly property int menuMargin: 12
    readonly property int menuVerticalGap: 6
    readonly property int leadingLeftPadding: 10
    readonly property int leadingRightPadding: 8
    readonly property int trailingWidth: 34
    property color buttonColor: Appearance.colors.colPrimary
    property color buttonHoverColor: Appearance.colors.colPrimaryHover
    property color buttonPressedColor: Appearance.colors.colPrimaryActive
    property color buttonTextColor: Appearance.colors.colOnPrimary
    property color menuSurfaceColor: Appearance.menu.surfaceColor
    property real popupX: 0
    property real popupY: 0
    property real popupHeight: menuPreferredHeight
    readonly property Item popupParentItem: root.Window.window ? root.Window.window.contentItem : null
    readonly property real menuAvailableHeight: Math.max(0, (popupParentItem?.height ?? 0) - menuMargin * 2)
    property var registeredPopupWindow: null
    property real popupWidth: 0
    onModelChanged: if (optionsPopup.visible)
                        updatePopupGeometry()
    onMenuPreferredHeightChanged: if (optionsPopup.visible)
                                      updatePopupGeometry()
    readonly property real menuPreferredHeight: backdrop.implicitHeight

    signal valueSelected(string value)
    signal toggleSelected(string value, bool checked)

    function labelFor(value) {
        for (let i = 0; i < model.length; i += 1) {
            if (model[i].value === value)
                return model[i].label;
        }
        return value;
    }

    function clamp(value, minValue, maxValue) {
        return Math.max(minValue, Math.min(value, maxValue));
    }

    function updatePopupGeometry() {
        const parentItem = root.popupParentItem;
        if (!parentItem || root.width <= 0 || root.height <= 0)
            return false;

        const labels = root.model.map(item => item.label || item.value || "");
        const leading = Appearance.menu.iconSize + Appearance.menu.iconTextSpacing;
        const measured = menuLabelMetrics.preferredWidth(labels, leading);
        root.popupWidth = Math.min(root.menuMaximumWidth, Math.max(0, parentItem.width - 2 * root.menuMargin), Math.max(
                                       root.menuMinimumWidth, measured));
        const origin = root.mapToItem(parentItem, root.width - root.popupWidth, 0);
        const minX = root.menuMargin;
        const maxX = Math.max(minX, parentItem.width - root.menuMargin - root.popupWidth);
        const below = root.mapToItem(parentItem, 0, root.height + root.menuVerticalGap).y;
        const above = root.mapToItem(parentItem, 0, 0).y - root.menuVerticalGap;
        const availableBelow = Math.max(0, parentItem.height - root.menuMargin - below);
        const availableAbove = Math.max(0, above - root.menuMargin);
        const openAbove = root.menuPreferredHeight > availableBelow && availableAbove > availableBelow;
        const nextHeight = Math.min(root.menuPreferredHeight, root.menuAvailableHeight);
        const preferredY = openAbove ? above - nextHeight : below;
        const maxY = Math.max(root.menuMargin, parentItem.height - root.menuMargin - nextHeight);
        root.popupX = root.clamp(origin.x, minX, maxX);
        root.popupY = root.clamp(preferredY, root.menuMargin, maxY);
        root.popupHeight = nextHeight;
        return true;
    }

    function openMenu() {
        if (!optionsPopup.visible && root.updatePopupGeometry()) {
            optionsPopup.open();
            Qt.callLater(root.updatePopupGeometry);
        }
    }

    function toggleMenu() {
        if (optionsPopup.visible)
            optionsPopup.close();
        else
            root.openMenu();
    }

    function updateWindowInputRegion(active) {
        const popupWindow = root.Window.window;
        if (active && popupWindow) {
            if (root.registeredPopupWindow && root.registeredPopupWindow !== popupWindow)
                PopupInputRegionService.unregisterPopup(root.registeredPopupWindow, optionsPopup.contentItem);

            PopupInputRegionService.registerPopup(popupWindow, optionsPopup.contentItem);
            root.registeredPopupWindow = popupWindow;
        } else if (root.registeredPopupWindow) {
            PopupInputRegionService.unregisterPopup(root.registeredPopupWindow, optionsPopup.contentItem);
            root.registeredPopupWindow = null;
        }
    }

    implicitWidth: Math.min(maximumWidth, Math.max(minimumWidth, labelMetrics.advanceWidth
                                                   + leadingLeftPadding + leadingRightPadding + (leadingIcon
                                                                                                 !== "" ? 24 :
                                                                                                          0) + gap
                                                   + trailingWidth))
    implicitHeight: buttonHeight
    Component.onDestruction: root.updateWindowInputRegion(false)
    onXChanged: {
        if (optionsPopup.visible)
            root.updatePopupGeometry();
    }
    onYChanged: {
        if (optionsPopup.visible)
            root.updatePopupGeometry();
    }
    onWidthChanged: {
        if (optionsPopup.visible)
            root.updatePopupGeometry();
    }
    onHeightChanged: {
        if (optionsPopup.visible)
            root.updatePopupGeometry();
    }

    TextMetrics {
        id: labelMetrics

        font.family: Fonts.ui
        font.pixelSize: 13
        font.weight: Font.Medium
        text: root.labelFor(root.currentValue)
    }

    MenuLabelMetrics {
        id: menuLabelMetrics
    }

    Connections {
        function onWidthChanged() {
            if (optionsPopup.visible)
                root.updatePopupGeometry();
        }

        function onHeightChanged() {
            if (optionsPopup.visible)
                root.updatePopupGeometry();
        }

        function onVisibleChanged() {
            if (!root.Window.window.visible)
                optionsPopup.close();
            else if (optionsPopup.visible)
                root.updatePopupGeometry();
        }

        target: root.Window.window
    }

    RowLayout {
        anchors.fill: parent
        spacing: root.gap

        Item {
            id: leadingButton

            property bool pressed: leadingMouse.pressed
            property bool hovered: leadingMouse.containsMouse
            property real innerRadius: (pressed || hovered || optionsPopup.visible)
                                       ? Appearance.rounding.small : Appearance.rounding.extraSmall
            property color fillColor: pressed ? root.buttonPressedColor : hovered ? root.buttonHoverColor :
                                                                                    root.buttonColor

            Layout.fillWidth: true
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                topLeftRadius: root.buttonHeight / 2
                bottomLeftRadius: root.buttonHeight / 2
                topRightRadius: leadingButton.innerRadius
                bottomRightRadius: leadingButton.innerRadius
                color: leadingButton.fillColor

                Behavior on topRightRadius {
                    NumberAnimation {
                        duration: Appearance.animation.elementMoveFast.duration
                        easing.type: Appearance.animation.elementMoveFast.type
                        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
                    }
                }

                Behavior on bottomRightRadius {
                    NumberAnimation {
                        duration: Appearance.animation.elementMoveFast.duration
                        easing.type: Appearance.animation.elementMoveFast.type
                        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Appearance.animation.expressiveEffects.duration
                        easing.type: Appearance.animation.expressiveEffects.type
                        easing.bezierCurve: Appearance.animation.expressiveEffects.bezierCurve
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.leadingLeftPadding
                anchors.rightMargin: root.leadingRightPadding
                spacing: 6

                MaterialSymbol {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    text: root.leadingIcon
                    iconSize: 18
                    fill: 1
                    color: root.buttonTextColor
                    visible: root.leadingIcon !== ""
                }

                Text {
                    Layout.fillWidth: true
                    text: root.labelFor(root.currentValue)
                    color: root.buttonTextColor
                    font.family: Fonts.ui
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            MouseArea {
                id: leadingMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleMenu()
            }
        }

        Item {
            id: trailingButton

            property bool pressed: trailingMouse.pressed
            property bool hovered: trailingMouse.containsMouse
            property real innerRadius: optionsPopup.visible ? (root.buttonHeight / 2) : (pressed || hovered
                                                                                         ? Appearance.rounding.small :
                                                                                           Appearance.rounding.extraSmall)
            property color fillColor: pressed ? root.buttonPressedColor : hovered ? root.buttonHoverColor :
                                                                                    root.buttonColor

            Layout.preferredWidth: root.trailingWidth
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                topLeftRadius: trailingButton.innerRadius
                bottomLeftRadius: trailingButton.innerRadius
                topRightRadius: root.buttonHeight / 2
                bottomRightRadius: root.buttonHeight / 2
                color: trailingButton.fillColor

                Behavior on topLeftRadius {
                    NumberAnimation {
                        duration: Appearance.animation.elementMoveFast.duration
                        easing.type: Appearance.animation.elementMoveFast.type
                        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
                    }
                }

                Behavior on bottomLeftRadius {
                    NumberAnimation {
                        duration: Appearance.animation.elementMoveFast.duration
                        easing.type: Appearance.animation.elementMoveFast.type
                        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Appearance.animation.expressiveEffects.duration
                        easing.type: Appearance.animation.expressiveEffects.type
                        easing.bezierCurve: Appearance.animation.expressiveEffects.bezierCurve
                    }
                }
            }

            MaterialSymbol {
                id: arrowIcon

                anchors.centerIn: parent
                text: "expand_more"
                iconSize: 20
                color: root.buttonTextColor
                rotation: optionsPopup.visible ? 180 : 0

                Behavior on rotation {
                    NumberAnimation {
                        duration: Appearance.animation.expressiveEffects.duration
                        easing.type: Appearance.animation.expressiveEffects.type
                        easing.bezierCurve: Appearance.animation.expressiveEffects.bezierCurve
                    }
                }
            }

            MouseArea {
                id: trailingMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleMenu()
            }
        }
    }

    Popup {
        id: optionsPopup

        parent: root.popupParentItem
        x: root.popupX
        y: root.popupY
        width: root.popupWidth
        height: root.popupHeight
        // Popup's right edge is pinned to the button's right edge and it opens
        // below, so the scale expands from the button's bottom-right corner.
        transformOrigin: Item.TopRight
        padding: Appearance.menu.itemOuterMargin
        modal: true
        dim: false
        focus: true
        clip: false
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        onAboutToShow: root.updatePopupGeometry()
        onOpened: Qt.callLater(root.updatePopupGeometry)
        onVisibleChanged: root.updateWindowInputRegion(visible)

        enter: Transition {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: Appearance.menu.openAlphaDuration
                easing.type: Appearance.animation.expressiveFastEffects.type
                easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
            }
            NumberAnimation {
                property: "scale"
                from: 0.8
                to: 1
                duration: Appearance.menu.openScaleDuration
                easing.type: Appearance.animation.expressiveFastSpatial.type
                easing.bezierCurve: Appearance.animation.expressiveFastSpatial.bezierCurve
            }
        }

        exit: Transition {
            NumberAnimation {
                property: "opacity"
                from: 1
                to: 0
                duration: Appearance.menu.closeAlphaDuration
                easing.type: Appearance.animation.expressiveFastEffects.type
                easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
            }
            NumberAnimation {
                property: "scale"
                from: 1
                to: 0.8
                duration: Appearance.menu.closeScaleDuration
                easing.type: Appearance.animation.expressiveFastSpatial.type
                easing.bezierCurve: Appearance.animation.expressiveFastSpatial.bezierCurve
            }
        }

        background: MenuBackdrop {
            id: backdrop
            model: root.model
            rowHeight: Appearance.menu.itemMinHeight
            padding: optionsPopup.padding
            innerPadding: padding
            gap: Metrics.spacingXXS
            shadowExtent: Appearance.menu.shadowBlur * 2
            scrollOffset: menuList.contentY - menuList.originY
            surface: MenuSurface {
                topRadius: parent.firstSection ? Appearance.menu.outerRadius : Appearance.rounding.seam
                bottomRadius: parent.lastSection ? Appearance.menu.outerRadius : Appearance.rounding.seam
                color: root.menuSurfaceColor
            }
        }

        contentItem: StyledListView {
            id: menuList

            clip: true
            spacing: 0
            boundsBehavior: Flickable.StopAtBounds
            model: root.model
            interactive: contentHeight > height
            animateAppearance: false
            animateMovement: false
            showVerticalScrollBar: root.menuPreferredHeight > root.menuAvailableHeight

            delegate: Item {
                id: option

                required property var modelData
                property bool checkable: !!modelData.checkable
                property bool selected: !checkable && root.currentValue === modelData.value
                property bool checked: checkable ? !!modelData.checked : selected
                required property int index
                readonly property real gapBefore: index > 0 && backdrop.startsGroup(index)
                                                  ? backdrop.sectionSpacing : 0
                width: ListView.view.width
                height: backdrop.rowHeight + gapBefore

                MenuRowSurface {
                    id: rowSurface
                    anchors.fill: parent
                    anchors.topMargin: option.gapBefore
                    first: backdrop.startsGroup(option.index)
                    last: option.index === menuList.count - 1 || backdrop.startsGroup(option.index + 1)
                    topLeftRadius: first && option.index > 0 ? Appearance.rounding.seam : first ? outside :
                                                                                                  inside
                    bottomLeftRadius: last && option.index < menuList.count - 1 ? Appearance.rounding.seam :
                                                                                  last ? outside : inside
                    selected: option.checked
                    pressed: optionMouse.pressed
                    highlighted: optionMouse.containsMouse
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Appearance.menu.itemHorizontalPadding
                        anchors.rightMargin: Appearance.menu.itemHorizontalPadding
                        spacing: Appearance.menu.iconTextSpacing

                        MaterialSymbol {
                            Layout.preferredWidth: Appearance.menu.iconSize
                            Layout.preferredHeight: Appearance.menu.iconSize
                            visible: option.checked
                            text: "check"
                            iconSize: Appearance.menu.iconSize
                            color: Appearance.menu.selectedContentColor
                        }

                        Text {
                            Layout.fillWidth: true
                            text: option.modelData.label
                            color: option.checked ? Appearance.menu.selectedContentColor :
                                                    Appearance.m3colors.m3onSurface
                            font.family: Fonts.ui
                            font.pixelSize: 14
                            font.weight: option.checked ? Font.Medium : Font.Normal
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                MouseArea {
                    id: optionMouse

                    anchors.fill: rowSurface
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (option.checkable)
                            root.toggleSelected(option.modelData.value, !option.checked);
                        else
                            root.valueSelected(option.modelData.value);
                        optionsPopup.close();
                    }
                }
            }
        }
    }
}
