pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import qs.Components
import qs.Widgets.common

import "SettingsNavigation.js" as Navigation
import "../../Common/functions/SpotlightLocalSearch.js" as LocalSearch

FloatingWindow {
    id: root

    property bool _wasShown: false
    property string routeId: "network-internet"
    property var history: []
    property var device: ({})
    property real restoreY: 0
    property int searchRequestSerial: -1
    property var searchLeaf: null
    readonly property var searchPageAnchor: pageSearchAnchor
    readonly property string category: Navigation.category(routeId)
    readonly property var route: SpotlightCatalog.route(routeId)
    readonly property var page: pageLoader.ready ? pageLoader.item : null
    readonly property bool nested: !!page && "subpageTitle" in page && !!page.subpageTitle
    readonly property bool canReturn: history.length > 0 || routeId !== category || nested
    readonly property bool recordingShortcut: !!page && "recording" in page && page.recording

    function suggestion(entry) {
        const label = entry.title;
        const path = entry.anchor || entry.path.length > 1 ? entry.breadcrumb : "";
        return {
            label,
            supportingText: path,
            icon: entry.icon,
            payload: entry.id
        };
    }

    function pageProperties() {
        switch (routeId) {
        case "bluetooth-device":
            return {
                deviceAddress: device.address,
                deviceAdapterId: device.adapterId
            };
        case "desktop-layout":
            return {
                layoutOnly: true
            };
        case "eye-comfort":
            return {
                eyeComfortOnly: true
            };
        case "general.displays.configuration":
        case "general.displays.gamma":
            return {
                section: route.path[2]
            };
        default:
            return route?.source === "SettingsCategoryPage.qml" ? {
                                                                      category: routeId
                                                                  } : {};
        }
    }

    function prepareSearchTarget(entry, serial) {
        searchRequestSerial = serial;
        root.navigate(entry.route, root.visible && pageLoader.ready, 0);
        root.advanceSearchTarget(entry, serial);
    }

    function advanceSearchTarget(entry, serial) {
        if (searchRequestSerial !== serial || root.routeId !== entry.route)
            return "cancelled";
        if (!root.page)
            return "loading";
        const path = entry.path[0] === "keystone" ? entry.path.slice(1) : entry.path.slice(2);
        const state = typeof page.openSearchPath === "function" ? page.openSearchPath(path, serial) : "ready";
        searchLeaf = page.searchLeaf || page;
        return state;
    }

    SettingsSearchAnchor {
        id: pageSearchAnchor
        registerAnchor: false
        declaration: JSON.stringify({
                                        id: "page"
                                    })
        target: root.searchLeaf
        wholePage: true
    }

    signal popoutClosed

    function showWindow() {
        root._wasShown = true;
        root.visible = true;
        root.minimized = false;
    }

    function hideWindow() {
        if (root.visible) {
            settingsSearch.dismiss();
            root.closeChildWindows();
            root.visible = false;
        }
    }

    function toggleWindow() {
        if (root.visible)
            root.hideWindow();
        else
            root.showWindow();
    }

    function remember() {
        const leaf = page?.searchLeaf || page;
        return {
            id: routeId,
            device: routeId === "bluetooth-device" ? root.device : null,
            y: leaf instanceof Flickable ? leaf.contentY : 0
        };
    }

    function navigate(id, push, y) {
        id = Navigation.legacy(id);
        if (id !== "bluetooth-device" && !SpotlightCatalog.route(id))
            return false;
        if (!ControlCenterService.applyingSearch) {
            ControlCenterService.cancelSearch();
            ControlCenterService.searchError = "";
        }
        settingsSearch.dismiss();
        if (push && id !== routeId)
            history = history.concat([remember()]).slice(-32);
        restoreY = y || 0;
        if (routeId !== id) {
            closeChildWindows();
            searchLeaf = null;
            routeId = id;
        } else if (!ControlCenterService.applyingSearch && root.page) {
            if (id === "keystone.horizontal-clock")
                root.page.openSection("horizontal-clock");
            else if (nested)
                root.closeNested();
            root.restoreScroll();
        }
        return true;
    }

    function restoreScroll() {
        const leaf = page?.searchLeaf || page;
        if (!(leaf instanceof Flickable) || ControlCenterService.searchTarget)
            return;
        leaf.ensurePolished();
        leaf.contentY = Math.max(leaf.originY, Math.min(restoreY, leaf.originY + leaf.contentHeight
                                                        - leaf.height));

    }

    function openPage(id) {
        const target = Navigation.legacy(id);
        if (!SpotlightCatalog.route(target))
            return false;
        history = [];
        return navigate(target, false, 0);
    }
    function openPageSection(pageId, section) {
        return openPage(section === "overview" ? pageId : pageId + "." + section);
    }
    function closeNested() {
        if (typeof page.showOverview === "function")
            page.showOverview();
        else if (typeof page.goBack === "function")
            page.goBack();
    }

    function goBack() {
        if (ControlCenterService.searchTarget)
            ControlCenterService.cancelSearch();
        if (nested && root.routeId !== "keystone.horizontal-clock") {
            closeNested();
            return;
        }
        if (nested && history[history.length - 1]?.id !== "keystone") {
            root.navigate("keystone", false, 0);
            return;
        }
        if (page && typeof page.goBack === "function" && page.goBack() === true)
            return;
        const previous = history.length ? history[history.length - 1] : {
                                              id: routeId === "network-internet.hotspot.settings"
                                                  ? "network-internet.hotspot" : category,
                                              y: 0
                                          };
        history = history.slice(0, -1);
        if (previous.device)
            root.device = previous.device;
        navigate(previous.id, false, previous.y);
    }

    function closeChildWindows() {
        const page = pageLoader.item;
        if (page && typeof page.closeChildWindows === "function")
            page.closeChildWindows();
    }

    visible: false
    title: "clavis-control-center"
    implicitWidth: 1100
    implicitHeight: 750
    minimumSize: Qt.size(760, 520)
    color: Appearance.colors.colLayer0Base
    Material.theme: PersonalizationConfig.themeMode === "light" ? Material.Light : Material.Dark
    Material.accent: Appearance.colors.colPrimary
    onVisibleChanged: {
        if (!root.visible && root._wasShown) {
            ControlCenterService.cancelSearch();
            root.closeChildWindows();
            root._wasShown = false;
            root.popoutClosed();
        }
    }
    Item {
        id: focusBoundary
        anchors.fill: parent

        Shortcut {
            sequence: "Ctrl+F"
            enabled: root.visible && focusBoundary.Window.active && !root.recordingShortcut
            onActivated: settingsSearch.focusSearch()
        }
        Shortcut {
            sequence: "Alt+Left"
            enabled: root.canReturn && focusBoundary.Window.active && !settingsSearch.expanded &&
                     !root.recordingShortcut
            onActivated: root.goBack()
        }

        function releaseInputFocus(position) {
            if (settingsSearch.expanded && settingsSearch.containsSearchPoint(settingsSearch.mapFromItem(
                                                                                  focusBoundary, position)))
                return;
            const input = focusBoundary.Window.activeFocusItem;
            if (!(input instanceof TextInput) && !(input instanceof TextEdit))
                return;
            if (input.contains(input.mapFromItem(focusBoundary, position)))
                return;
            // Clear the field's local focus as well as the window's active focus:
            // otherwise a nested FocusScope can restore the field immediately.
            input.focus = false;
            focusBoundary.forceActiveFocus(Qt.MouseFocusReason);
        }

        MouseArea {
            anchors.fill: parent
            z: 1000
            acceptedButtons: Qt.AllButtons
            // Inspect presses before page controls handle them, then let the
            // original press through for text selection, buttons and dragging.
            onPressed: mouse => {
                focusBoundary.releaseInputFocus(Qt.point(mouse.x, mouse.y));
                mouse.accepted = false;
            }
            onWheel: wheel => wheel.accepted = false
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0
            ColumnLayout {
                Layout.fillHeight: true
                Layout.margins: Metrics.spacingM
                Layout.preferredWidth: Math.max(190, Math.min(300, root.width * 0.32)) - Metrics.spacingM * 2
                Layout.maximumWidth: Layout.preferredWidth
                spacing: Metrics.spacingS
                z: 2
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Metrics.controlHeightXL
                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: Metrics.spacingM
                        text: qsTr("Settings")
                        color: Appearance.colors.colOnSurface
                        font.family: Fonts.ui
                        font.pixelSize: 24
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                        DragHandler {
                            target: null
                            onActiveChanged: if (active)
                                                 root.startSystemMove()
                        }
                        TapHandler {
                            onDoubleTapped: root.maximized = !root.maximized
                        }
                    }
                }
                SettingsSearchBar {
                    id: settingsSearch
                    Layout.fillWidth: true
                    Layout.leftMargin: Appearance.rounding.extraSmall
                    Layout.rightMargin: Appearance.rounding.extraSmall
                    Layout.preferredHeight: fieldHeight
                    z: 3
                    placeholder: qsTr("Search settings")
                    suggestions: {
                        const entries = SpotlightCatalog.settings.filter(e => SpotlightCatalog.available(e));
                        const results = value.trim() ? LocalSearch.matchCatalog(entries, value) :
                                                       entries.filter(e => !e.anchor);
                        return results.map(root.suggestion);
                    }
                    onAccepted: item => ControlCenterService.openSearch(item.payload)
                }
                SettingsCategoryRail {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    category: root.category
                    onSelected: id => root.openPage(id)
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: Metrics.pageMargin
                spacing: Metrics.spacingL
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    spacing: Metrics.spacingS
                    IconButton {
                        visible: opacity > 0
                        enabled: root.canReturn
                        opacity: root.canReturn ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Appearance.animation.expressiveFastEffects.duration
                                easing.type: Appearance.animation.expressiveFastEffects.type
                                easing.bezierCurve: Appearance.animation.expressiveFastEffects.bezierCurve
                            }
                        }
                        iconName: "arrow_back"
                        accessibleName: qsTr("Back")
                        onClicked: root.goBack()
                    }
                    Text {
                        id: pageHeading
                        Layout.fillWidth: true
                        verticalAlignment: Text.AlignVCenter
                        ContentFade {
                            id: titleFade
                            target: pageHeading
                        }
                        onTextChanged: if (root.visible && pageLoader.ready)
                                           titleFade.restart()
                        text: root.nested ? root.page.subpageTitle : root.page?.pageTitle || SpotlightCatalog.title(
                                                root.routeId)
                        textFormat: Text.PlainText
                        color: Appearance.colors.colOnSurface
                        font.family: Typography.titleLarge.family
                        font.pixelSize: 28
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                        DragHandler {
                            target: null
                            onActiveChanged: if (active)
                                                 root.startSystemMove()
                        }
                        TapHandler {
                            onDoubleTapped: root.maximized = !root.maximized
                        }
                    }
                }
                InlineStatusBanner {
                    Layout.fillWidth: true
                    visible: ControlCenterService.searchError !== ""
                    tone: "error"
                    message: ControlCenterService.searchError
                }
                InlineStatusBanner {
                    Layout.fillWidth: true
                    readonly property string reason: PersonalizationConfig.storeError
                                                     || UiPreferences.storeError
                    visible: reason !== ""
                    tone: "error"
                    message: qsTr("Settings file error: %1").arg(reason)
                }
                SettingsPageHost {
                    id: pageLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    route: root.routeId
                    source: {
                        if (route === "bluetooth-device")
                            return Qt.resolvedUrl("BluetoothDevicePage.qml");
                        if (route.startsWith("general.displays."))
                            return Qt.resolvedUrl("DisplaysPage.qml");
                        if (route === "keystone.horizontal-clock")
                            return Qt.resolvedUrl("KeystonePage.qml");
                        return root.route ? Qt.resolvedUrl(root.route.source) : "";
                    }
                    navigationDepth: root.history.length + (root.routeId === root.category ? 0 : 1)
                    initialProperties: root.pageProperties()
                    presentationActive: root.visible
                    onLoadFailed: failedRoute => {
                        ControlCenterService.cancelSearch();
                        const fallback = pageLoader.currentLayer?.route;
                        if (fallback) {
                            root.routeId = fallback;
                            if (root.history[root.history.length - 1]?.id === fallback)
                                root.history = root.history.slice(0, -1);
                        }
                        ControlCenterService.reportSearchError(qsTr("Could not load %1").arg(
                                                                   SpotlightCatalog.title(failedRoute)));
                    }
                    onLoaded: {
                        const itemPage = item;
                        if ("parentModal" in itemPage)
                            itemPage.parentModal = root;
                        if ("presentationActive" in itemPage)
                            itemPage.presentationActive = Qt.binding(() => root.visible && pageLoader.item
                                                                           === itemPage);
                        if (route === "keystone.horizontal-clock" && !ControlCenterService.searchTarget
                                && PersonalizationConfig.keystoneEnabled)
                            itemPage.openSection("horizontal-clock");
                    }
                    // Cancelling a pending load can make the old layer ready again without a loaded signal.
                    onReadyChanged: {
                        if (!ready)
                            return;
                        if (ControlCenterService.searchTarget)
                            ControlCenterService.retrySearch();
                        else
                            Qt.callLater(root.restoreScroll);
                    }
                }
                Connections {
                    target: root.page
                    ignoreUnknownSignals: true
                    function onNavigateRequested(id) {
                        root.navigate(id, true);
                    }
                    function onPairingRequested() {
                        root.navigate("general.bluetooth-pairing", true);
                    }
                    function onDeviceRequested(address, adapterId) {
                        root.device = {
                            address,
                            adapterId
                        };
                        root.navigate("bluetooth-device", true);
                    }
                    function onReturnRequested() {
                        root.goBack();
                    }
                }
            }
        }
    }
}
