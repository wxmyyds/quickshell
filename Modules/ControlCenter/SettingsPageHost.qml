pragma ComponentBehavior: Bound

import QtQuick
import qs.Widgets.common

Item {
    id: root

    property url source
    property string route: ""
    property var initialProperties: ({})
    property int navigationDepth: 0
    property bool presentationActive: false
    property Component headerComponent: null
    readonly property var item: currentLayer ? currentLayer.page : null
    readonly property bool ready: currentLayer !== null && currentLayer.pageSource === source
                                  && currentLayer.route === route && pendingLayer === null
    property var currentLayer: null
    property var pendingLayer: null

    signal loaded
    signal loadFailed(string route)

    function loadPage() {
        if (pendingLayer) {
            pendingLayer.destroy();
            pendingLayer = null;
        }
        if (!source.toString().length || (currentLayer && currentLayer.pageSource === source
                                          && currentLayer.route === route))
            return;
        const next = pageComponent.createObject(root, {
                                                    route: root.route,
                                                    navigationDepth: root.navigationDepth,
                                                    header: root.headerComponent
                                                });
        pendingLayer = next;
        next.load(source, initialProperties);
    }

    function reject(layer) {
        if (pendingLayer !== layer || layer.route !== root.route || layer.pageSource !== root.source)
            return;
        pendingLayer = null;
        layer.destroy();
        root.loadFailed(root.route);
    }

    function present(layer) {
        if (pendingLayer !== layer || layer.pageSource !== root.source || layer.route !== root.route)
            return;
        const previous = currentLayer;
        // Peers fade in place; deeper routes and back navigation share an axis.
        const direction = previous ? Math.sign(layer.navigationDepth - previous.navigationDepth) : 0;
        layer.direction = direction;
        layer.animate = previous !== null;
        currentLayer = layer;
        pendingLayer = null;
        loaded();
        layer.active = true;
        if (previous) {
            previous.direction = -direction;
            previous.animate = true;
            previous.retired = true;
            previous.active = false;
            if (!previous.visible)
                previous.dispose();
        }
    }

    onSourceChanged: Qt.callLater(loadPage)
    onRouteChanged: Qt.callLater(loadPage)
    clip: true

    Component {
        id: pageComponent

        PageTransitionLayer {
            id: pageLayer

            required property string route
            required property int navigationDepth
            property bool animate: false
            transitionsEnabled: root.presentationActive && animate
            property Component header
            property bool retired: false
            readonly property var page: loader.item
            readonly property url pageSource: loader.source

            function load(url, properties) {
                loader.setSource(url, properties);
            }

            anchors.fill: parent
            function dispose() {
                if (retired) {
                    retired = false;
                    destroy();
                }
            }
            onVisibleChanged: if (!visible)
                                  dispose()

            Loader {
                id: headerLoader

                readonly property string route: pageLayer.route
                width: parent.width
                sourceComponent: pageLayer.header
            }

            Loader {
                id: loader

                anchors.fill: parent
                anchors.topMargin: headerLoader.height
                asynchronous: true
                onStatusChanged: if (status === Loader.Error)
                                     root.reject(pageLayer)
                onLoaded: root.present(pageLayer)
            }
        }
    }
}
