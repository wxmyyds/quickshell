import QtQuick
import qs.Services
import qs.Common

Item {
    id: root

    readonly property string subpageTitle: pageLoader.item?.subpageTitle || ""
    readonly property string pageTitle: section === "gamma" ? qsTr("Gamma") : SpotlightCatalog.title(
                                                                  "general.displays.configuration")
    property int searchRequestSerial: -1
    readonly property var searchLeaf: pageLoader.item ? (pageLoader.item.searchLeaf || pageLoader.item) : root
    function openSearchPath(path, serial) {
        const section = path.length ? path[0] : "configuration";
        if (searchRequestSerial !== serial) {
            searchRequestSerial = serial;
            root.section = section;
        }
        if (root.section !== section)
            return "cancelled";
        if (!(pageLoader.status === Loader.Ready) || !pageLoader.item)
            return "loading";
        return typeof pageLoader.item.openSearchPath === "function" ? pageLoader.item.openSearchPath(
                                                                          path.slice(1), serial) : "ready";
    }
    property string section: "configuration"
    property bool presentationActive: false
    property var parentModal: null
    function goBack() {
        const page = pageLoader.item;
        return !!page && typeof page.goBack === "function" && page.goBack();
    }
    function closeChildWindows() {
        if (pageLoader.item && typeof pageLoader.item.closeChildWindows === "function")
            pageLoader.item.closeChildWindows();
    }
    onSectionChanged: {
        if (ControlCenterService.searchTarget && !ControlCenterService.applyingSearch && searchRequestSerial
                === ControlCenterService.searchSerial)
            ControlCenterService.cancelSearch();
        ControlCenterService.retrySearch();
        closeChildWindows();
        DisplayConfigService.clearCompletionNotice();
    }
    onPresentationActiveChanged: {
        if (!presentationActive) {
            closeChildWindows();
            DisplayConfigService.clearCompletionNotice();
        }
    }
    onVisibleChanged: {
        if (!visible)
            DisplayConfigService.clearCompletionNotice();
    }
    Component.onDestruction: DisplayConfigService.clearCompletionNotice()
    Loader {
        id: pageLoader
        onLoaded: {
            ControlCenterService.retrySearch();
            if (item && "parentModal" in item)
                item.parentModal = Qt.binding(() => root.parentModal);
        }
        anchors.fill: parent
        source: {
            const route = SpotlightCatalog.route("general.displays." + root.section);
            return route ? Qt.resolvedUrl(route.source) : "";
        }
    }
}
