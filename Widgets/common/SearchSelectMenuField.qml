import QtQuick
import QtQuick.Controls
import QtQuick.Window
import QtQuick.Effects
import qs.Common
import qs.Components

FocusScope {
    id: root

    property var options: []
    property string value: ""
    property string placeholder: ""
    property bool expanded: false
    property int maxVisibleItems: 10
    property string textRole: "label"
    property string valueRole: "value"
    property bool forbiddenDisabledCursor: false
    property string enabledRole: "enabled"
    property string tooltipRole: "tooltip"
    property bool closeOnAccept: false
    property bool showCheckmark: true
    property Component leadingDelegate
    property real leadingWidth: Metrics.iconM
    property real fieldHeight: 40
    property real itemHeight: 40
    property Item popupBoundsItem: null
    // Selected value renders as highlighted text only: no arrow, no box, no
    // underline. Right-aligned by default so the value sits where a trailing
    // switch sits (KernelSU value/switch column); form fields that want a
    // leading value pass Text.AlignLeft.
    property int valueAlignment: Text.AlignRight

    property int highlightedIndex: -1
    property point pendingAnchor: Qt.point(-1, -1)
    property point openAnchor: Qt.point(-1, -1)
    readonly property string visualSelectedValue: hasPendingAccepted ? pendingAcceptedValue : value
    readonly property string currentText: labelFor(visualSelectedValue)
    readonly property string displayText: currentText !== "" ? currentText : placeholder
    readonly property bool showingPlaceholder: currentText === "" && placeholder !== ""
    readonly property color menuSurfaceColor: Appearance.menu.surfaceColor
    readonly property real menuPadding: Appearance.menu.itemOuterMargin
    MenuLabelMetrics {
        id: menuMetrics
    }
    readonly property real listTargetHeight: Math.min(Math.max(1, maxVisibleItems) * itemHeight, Math.max(
                                                          itemHeight, options.length * itemHeight))
    readonly property Item popupParentItem: root.Window.window ? root.Window.window.contentItem : null

    property bool hasPendingAccepted: false
    property string pendingAcceptedValue: ""

    signal accepted(string value)

    implicitWidth: 240
    implicitHeight: fieldHeight
    activeFocusOnTab: true

    function isObject(option) {
        return option !== null && typeof option === "object";
    }

    function hasRole(option, role) {
        return isObject(option) && role !== "" && option[role] !== undefined && option[role] !== null;
    }

    function roleText(option, role) {
        if (!hasRole(option, role))
            return "";
        return String(option[role]);
    }

    function optionText(option) {
        if (isObject(option)) {
            const explicitText = roleText(option, textRole);
            if (explicitText !== "")
                return explicitText;
            const label = roleText(option, "label");
            if (label !== "")
                return label;
            const optionValue = roleText(option, valueRole);
            if (optionValue !== "")
                return optionValue;
        }
        return option === undefined || option === null ? "" : String(option);
    }

    function optionValue(option) {
        if (isObject(option)) {
            if (hasRole(option, valueRole))
                return String(option[valueRole]);
            return optionText(option);
        }
        return option === undefined || option === null ? "" : String(option);
    }

    function optionEnabled(option) {
        if (!hasRole(option, enabledRole))
            return true;
        return option[enabledRole] !== false;
    }

    function optionTooltip(option) {
        return roleText(option, tooltipRole);
    }

    function labelFor(currentValue) {
        for (let i = 0; i < options.length; i += 1) {
            if (optionValue(options[i]) === currentValue)
                return optionText(options[i]);
        }
        return currentValue;
    }

    function optionForValue(currentValue) {
        for (let i = 0; i < options.length; i += 1) {
            if (optionValue(options[i]) === currentValue)
                return options[i];
        }
        return null;
    }

    function selectedIndexInOptions() {
        for (let i = 0; i < options.length; i += 1) {
            if (optionValue(options[i]) === visualSelectedValue)
                return i;
        }
        return options.length > 0 ? 0 : -1;
    }

    function ensureHighlightedVisible() {
        if (highlightedIndex < 0 || highlightedIndex >= options.length)
            return;
        menuList.positionViewAtIndex(highlightedIndex, ListView.Contain);
    }

    function updatePopupGeometry() {
        if (!popupParentItem)
            return false;

        const boundsItem = popupBoundsItem || popupParentItem;
        const boundsOrigin = boundsItem.mapToItem(popupParentItem, 0, 0);
        const edgeMargin = 12;
        const boundsLeft = boundsOrigin.x + edgeMargin;
        const boundsTop = boundsOrigin.y + edgeMargin;
        const boundsRight = boundsOrigin.x + boundsItem.width - edgeMargin;
        const boundsBottom = boundsOrigin.y + boundsItem.height - edgeMargin;
        const availableWidth = Math.max(0, boundsRight - boundsLeft);
        const availableHeight = Math.max(0, boundsBottom - boundsTop);
        if (availableWidth <= 0 || availableHeight <= menuPadding * 2)
            return false;

        const naturalHeight = menuPadding * 2 + listTargetHeight;
        const labels = options.length ? options.map(option => root.optionText(option)) : [qsTr(
                                                                                              "No options available")];
        const leading = (showCheckmark ? 32 : 0) + (leadingDelegate ? leadingWidth + 10 : 0);
        const scrollSpace = naturalHeight > availableHeight || options.length > maxVisibleItems
              ? Appearance.scrollBar.width + Appearance.scrollBar.margin : 0;
        const measured = menuMetrics.preferredWidth(labels, leading, scrollSpace);
        optionsPopup.width = Math.min(availableWidth, Appearance.menu.maximumWidth, Math.max(Appearance.menu.minimumWidth,
                                                                                             measured));
        optionsPopup.height = Math.min(naturalHeight, availableHeight);
        optionsPopup.effectiveListHeight = Math.max(0, optionsPopup.height - menuPadding * 2);

        const maxX = boundsRight - optionsPopup.width;
        const anchorX = openAnchor.x >= 0 ? openAnchor.x : fieldFrame.mapToItem(popupParentItem, 0, 0).x;
        const anchorY = openAnchor.y >= 0 ? openAnchor.y : fieldFrame.mapToItem(popupParentItem, 0, 0).y;
        optionsPopup.x = Math.max(boundsLeft, Math.min(anchorX, maxX));
        optionsPopup.y = Math.max(boundsTop, Math.min(anchorY, boundsBottom - optionsPopup.height));
        optionsPopup.transformOrigin = root.transformOriginFor(optionsPopup.x, optionsPopup.y,
                                                               optionsPopup.width, optionsPopup.height);
        return true;
    }

    // Map an anchor point to the popup's 9-way transform origin so the scale
    // animation expands from the click point (androidx calculateTransformOrigin,
    // quantised to the nearest corner/edge/centre).
    function transformOriginFor(px, py, pw, ph) {
        const ox = openAnchor.x >= 0 ? openAnchor.x : px + pw / 2;
        const oy = openAnchor.y >= 0 ? openAnchor.y : py + ph / 2;
        const column = ox < px + pw / 3 ? 0 : (ox > px + pw * 2 / 3 ? 2 : 1);
        const row = oy < py + ph / 3 ? 0 : (oy > py + ph * 2 / 3 ? 2 : 1);
        if (row === 0)
            return [Item.TopLeft, Item.Top, Item.TopRight][column];
        if (row === 2)
            return [Item.BottomLeft, Item.Bottom, Item.BottomRight][column];
        return [Item.Left, Item.Center, Item.Right][column];
    }

    function openMenu() {
        if (expanded)
            return;

        hasPendingAccepted = false;
        highlightedIndex = selectedIndexInOptions();
        if (pendingAnchor.x >= 0) {
            openAnchor = pendingAnchor;
            pendingAnchor = Qt.point(-1, -1);
        } else {
            openAnchor = fieldFrame.mapToItem(popupParentItem, fieldFrame.width / 2, fieldFrame.height / 2);
        }
        if (updatePopupGeometry())
            expanded = true;
    }

    // Open the menu anchored at a point given in this control's local space.
    // SettingsRow forwards the whole-row click here so the popup expands from
    // the exact spot the user pressed.
    function toggleMenuAt(itemPoint) {
        if (!popupParentItem)
            return;
        pendingAnchor = root.mapToItem(popupParentItem, itemPoint.x, itemPoint.y);
        toggleMenu();
    }

    function closeMenu() {
        pendingAnchor = Qt.point(-1, -1);
        expanded = false;
    }

    function toggleMenu() {
        if (expanded)
            closeMenu();
        else
            openMenu();
    }

    function moveHighlight(delta) {
        if (options.length === 0) {
            highlightedIndex = -1;
            return;
        }

        let nextIndex = highlightedIndex < 0 ? (delta >= 0 ? 0 : options.length - 1) : (highlightedIndex
                                                                                        + delta + options.length)
                                               % options.length;

        for (let attempts = 0; attempts < options.length; attempts += 1) {
            if (optionEnabled(options[nextIndex])) {
                highlightedIndex = nextIndex;
                ensureHighlightedVisible();
                return;
            }
            nextIndex = (nextIndex + (delta >= 0 ? 1 : -1) + options.length) % options.length;
        }

        highlightedIndex = -1;
    }

    function moveHighlightToBoundary(first) {
        if (options.length === 0) {
            highlightedIndex = -1;
            return;
        }

        let nextIndex = first ? 0 : options.length - 1;
        for (let attempts = 0; attempts < options.length; attempts += 1) {
            if (optionEnabled(options[nextIndex])) {
                highlightedIndex = nextIndex;
                ensureHighlightedVisible();
                return;
            }
            nextIndex = (nextIndex + (first ? 1 : -1) + options.length) % options.length;
        }
        highlightedIndex = -1;
    }

    function handleMenuKey(event) {
        if (!root.expanded)
            return false;

        if (event.key === Qt.Key_Escape) {
            root.closeMenu();
        } else if (event.key === Qt.Key_Down) {
            root.moveHighlight(1);
        } else if (event.key === Qt.Key_Up) {
            root.moveHighlight(-1);
        } else if (event.key === Qt.Key_Home) {
            root.moveHighlightToBoundary(true);
        } else if (event.key === Qt.Key_End) {
            root.moveHighlightToBoundary(false);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.acceptHighlighted();
        } else {
            return false;
        }

        event.accepted = true;
        return true;
    }

    function acceptHighlighted() {
        if (highlightedIndex < 0 || highlightedIndex >= options.length)
            return;
        acceptOption(options[highlightedIndex]);
    }

    function acceptOption(option) {
        if (!optionEnabled(option))
            return;
        const acceptedValue = optionValue(option);
        hasPendingAccepted = true;
        pendingAcceptedValue = acceptedValue;
        highlightedIndex = selectedIndexInOptions();
        accepted(acceptedValue);
        if (closeOnAccept)
            closeDelay.restart();
    }

    // The popup lives under the window, not the page that owns this field.
    // A permanently hidden field can still be used as a programmatic anchor.
    onVisibleChanged: if (!visible && expanded)
                          closeMenu()
    onEnabledChanged: if (!enabled && expanded)
                          closeMenu()

    function positionOpenMenu() {
        if (!root.expanded || !optionsPopup.visible)
            return;
        root.updatePopupGeometry();
        root.ensureHighlightedVisible();
    }

    onExpandedChanged: {
        if (expanded) {
            updatePopupGeometry();
            optionsPopup.open();
            Qt.callLater(root.positionOpenMenu);
        } else {
            closeDelay.stop();
            hasPendingAccepted = false;
            if (optionsPopup.visible)
                optionsPopup.close();
            if (root.visible && root.enabled)
                root.forceActiveFocus();
        }
    }

    Connections {
        target: root.popupBoundsItem || root.popupParentItem
        enabled: root.expanded
        function onWidthChanged() {
            root.updatePopupGeometry();
        }
        function onHeightChanged() {
            root.updatePopupGeometry();
        }
    }
    onOptionsChanged: {
        if (!expanded)
            return;
        highlightedIndex = selectedIndexInOptions();
        updatePopupGeometry();
        ensureHighlightedVisible();
    }

    Keys.onPressed: event => {
        if (root.expanded) {
            root.handleMenuKey(event);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space
                   || event.key === Qt.Key_Down) {
            root.openMenu();
            event.accepted = true;
        }
    }

    Item {
        id: fieldFrame

        anchors.fill: parent
        clip: true

        Text {
            id: displayLabel

            readonly property real leadingSpace: currentLeadingLoader.active ? root.leadingWidth + 10 : 0
            width: Math.max(0, Math.min(implicitWidth, parent.width - leadingSpace))
            x: root.valueAlignment === Text.AlignRight ? parent.width - width : leadingSpace
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: root.valueAlignment
            visible: true
            text: root.displayText
            color: !root.enabled ? Appearance.colors.colOnSurfaceVariant : root.showingPlaceholder
                                   ? Appearance.colors.colSubtext : Appearance.colors.colPrimary
            font.family: Fonts.ui
            font.pixelSize: 14
            font.weight: root.showingPlaceholder ? Font.Normal : Font.Medium
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter

            Behavior on color {
                ColorAnimation {
                    duration: Appearance.animation.expressiveFastEffects.duration
                    easing.type: Appearance.animation.expressiveFastEffects.type
                    easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
                }
            }
        }

        Loader {
            id: currentLeadingLoader

            x: displayLabel.x - displayLabel.leadingSpace
            anchors.verticalCenter: parent.verticalCenter
            width: active ? root.leadingWidth : 0
            height: active ? root.leadingWidth : 0
            active: root.leadingDelegate !== null && root.optionForValue(root.visualSelectedValue) !== null
            sourceComponent: root.leadingDelegate
            onLoaded: {
                if (item && "optionData" in item)
                    item.optionData = Qt.binding(() => root.optionForValue(root.visualSelectedValue));
            }
        }

        MouseArea {
            id: fieldMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => {
                root.pendingAnchor = root.mapToItem(root.popupParentItem, mouse.x, mouse.y);
            }
            onClicked: {
                root.forceActiveFocus();
                root.toggleMenu();
            }
        }
    }

    Timer {
        id: closeDelay

        interval: 150
        onTriggered: root.closeMenu()
    }

    Popup {
        id: optionsPopup

        property real effectiveListHeight: root.listTargetHeight

        parent: root.popupParentItem
        padding: 0
        modal: true
        dim: false
        focus: true
        clip: false
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        onAboutToShow: root.updatePopupGeometry()
        onOpened: {
            if (root.expanded)
                popupContent.forceActiveFocus();
            Qt.callLater(root.positionOpenMenu);
        }
        onClosed: {
            if (root.expanded)
                root.expanded = false;
            root.hasPendingAccepted = false;
        }

        // MD3E DropdownMenu expansion: the whole surface scales 0.8 -> 1 with
        // FastSpatial while alpha goes 0 -> 1 with FastEffects, pivoting on the
        // anchor corner (androidx calculateTransformOrigin). No height unfold,
        // no slide.
        enter: Transition {
            NumberAnimation {
                property: "scale"
                from: 0.8
                to: 1
                duration: Appearance.menu.openScaleDuration
                easing.type: Appearance.animation.expressiveFastSpatial.type
                easing.bezierCurve: Appearance.animation.expressiveFastSpatial.bezierCurve
            }
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: Appearance.menu.openAlphaDuration
                easing.type: Appearance.animation.expressiveFastEffects.type
                easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
            }
        }

        exit: Transition {
            NumberAnimation {
                property: "scale"
                to: 0.8
                duration: Appearance.menu.closeScaleDuration
                easing.type: Appearance.animation.expressiveFastSpatial.type
                easing.bezierCurve: Appearance.animation.expressiveFastSpatial.bezierCurve
            }
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: Appearance.menu.closeAlphaDuration
                easing.type: Appearance.animation.expressiveFastEffects.type
                easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
            }
        }

        background: MenuSurface {
            color: root.menuSurfaceColor
        }

        contentItem: FocusScope {
            id: popupContent

            focus: optionsPopup.visible
            implicitWidth: optionsPopup.width
            implicitHeight: optionsPopup.height

            Keys.onPressed: event => {
                root.handleMenuKey(event);
            }

            Item {
                id: maskedSurface

                width: parent.width
                height: root.menuPadding * 2 + optionsPopup.effectiveListHeight
                visible: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: maskedSurfaceMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }

                Rectangle {
                    id: maskedSurfaceMask

                    width: maskedSurface.width
                    height: maskedSurface.height
                    radius: Appearance.menu.outerRadius
                    visible: false
                    layer.enabled: true
                }

                Item {
                    id: revealClip

                    x: root.menuPadding
                    y: root.menuPadding
                    width: parent.width - root.menuPadding * 2
                    height: optionsPopup.effectiveListHeight
                    clip: true

                    StyledListView {
                        id: menuList

                        width: parent.width
                        height: optionsPopup.effectiveListHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.options
                        interactive: contentHeight > height
                        currentIndex: root.highlightedIndex
                        animateAppearance: false
                        animateMovement: false

                        delegate: Item {
                            id: optionItem

                            required property var modelData
                            required property int index

                            readonly property string itemText: root.optionText(modelData)
                            readonly property string itemValue: root.optionValue(modelData)
                            readonly property bool itemEnabled: root.optionEnabled(modelData)
                            readonly property bool selected: itemValue === root.visualSelectedValue
                            readonly property bool highlighted: index === root.highlightedIndex
                            readonly property string tooltipText: root.optionTooltip(modelData)

                            width: ListView.view.width
                            height: root.itemHeight

                            MenuRowSurface {
                                anchors.fill: parent
                                first: optionItem.index === 0
                                last: optionItem.index === menuList.count - 1
                                selected: optionItem.selected && optionItem.itemEnabled
                                highlighted: optionItem.highlighted && optionItem.itemEnabled
                                pressed: optionMouse.pressed
                            }

                            Item {
                                anchors.fill: parent
                                anchors.leftMargin: Appearance.menu.itemHorizontalPadding
                                anchors.rightMargin: Appearance.menu.itemHorizontalPadding + (
                                                         menuList.interactive ? Appearance.scrollBar.width
                                                                                + Appearance.scrollBar.margin :
                                                                                0)

                                Item {
                                    id: checkSlot

                                    width: 22
                                    height: parent.height
                                    scale: optionItem.selected && optionItem.itemEnabled
                                           && root.showCheckmark ? 1 : 0
                                    transformOrigin: Item.Left

                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: Appearance.animation.clickBounce.duration
                                            easing.type: Appearance.animation.clickBounce.type
                                            easing.bezierCurve: Appearance.animation.clickBounce.bezierCurve
                                        }
                                    }

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "check"
                                        iconSize: 19
                                        fill: 1
                                        color: Appearance.menu.selectedContentColor
                                        visible: root.showCheckmark
                                        opacity: optionItem.selected && optionItem.itemEnabled ? 1 : 0
                                        scale: optionItem.selected && optionItem.itemEnabled ? 1 : 0.6

                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: Appearance.animation.expressiveFastEffects.duration
                                                easing.type: Appearance.animation.expressiveFastEffects.type
                                                easing.bezierCurve:
                                                    Appearance.animation.expressiveFastEffects.bezierCurve
                                            }
                                        }

                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Appearance.animation.clickBounce.duration
                                                easing.type: Appearance.animation.clickBounce.type
                                                easing.bezierCurve:
                                                    Appearance.animation.clickBounce.bezierCurve
                                            }
                                        }
                                    }
                                }

                                Loader {
                                    id: optionLeadingLoader

                                    x: optionItem.selected && root.showCheckmark ? 30 : 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: active ? root.leadingWidth : 0
                                    height: active ? root.leadingWidth : 0
                                    active: root.leadingDelegate !== null
                                    sourceComponent: root.leadingDelegate
                                    Behavior on x {
                                        NumberAnimation {
                                            duration: Appearance.animation.expressiveFastSpatial.duration
                                            easing.type: Appearance.animation.expressiveFastSpatial.type
                                            easing.bezierCurve:
                                                Appearance.animation.expressiveFastSpatial.bezierCurve
                                        }
                                    }
                                    onLoaded: {
                                        if (item && "optionData" in item)
                                            item.optionData = Qt.binding(() => optionItem.modelData);
                                    }
                                }

                                Text {
                                    x: (optionItem.selected && root.showCheckmark ? 32 : 0) + (
                                           optionLeadingLoader.active ? root.leadingWidth + 10 : 0)
                                    width: parent.width - x
                                    height: parent.height
                                    text: optionItem.itemText
                                    textFormat: Text.PlainText
                                    color: optionItem.selected && optionItem.itemEnabled
                                           ? Appearance.menu.selectedContentColor :
                                             Appearance.colors.colOnLayer3
                                    font.family: Fonts.ui
                                    font.pixelSize: 14
                                    font.weight: optionItem.selected ? Font.Medium : Font.Normal
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter

                                    Behavior on x {
                                        NumberAnimation {
                                            duration: Appearance.animation.expressiveFastSpatial.duration
                                            easing.type: Appearance.animation.expressiveFastSpatial.type
                                            easing.bezierCurve:
                                                Appearance.animation.expressiveFastSpatial.bezierCurve
                                        }
                                    }

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: Appearance.animation.expressiveFastEffects.duration
                                            easing.type: Appearance.animation.expressiveFastEffects.type
                                            easing.bezierCurve:
                                                Appearance.animation.expressiveFastEffects.bezierCurve
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: optionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: optionItem.itemEnabled
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onEntered: root.highlightedIndex = optionItem.index
                                onExited: if (optionItem.highlighted)
                                              root.highlightedIndex = -1
                                onClicked: root.acceptOption(optionItem.modelData)
                            }

                            HoverHandler {
                                id: optionHover
                                cursorShape: root.forbiddenDisabledCursor && !optionItem.itemEnabled
                                             ? Qt.ForbiddenCursor : (optionItem.itemEnabled
                                                                     ? Qt.PointingHandCursor : Qt.ArrowCursor)
                                enabled: optionItem.tooltipText !== ""
                            }

                            StyledToolTip {
                                extraVisibleCondition: optionHover.hovered && optionItem.tooltipText !== ""
                                text: optionItem.tooltipText
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        height: root.itemHeight
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        visible: root.options.length === 0
                        text: qsTr("No options available")
                        color: Appearance.colors.colSubtext
                        font.family: Fonts.ui
                        font.pixelSize: 14
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignLeft
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
