import QtQuick
import Quickshell
import qs.Common
import qs.Components

Item {
    id: root
    property string fallbackIcon: "music_note"
    required property var player
    readonly property var desktopEntry: {
        if (!player)
            return null;
        // Only look up real identifiers. heuristicLookup("") matches any entry
        // whose StartupWMClass is empty, which surfaced a random app's icon.
        const desktopId = String(player.desktopEntry || "");
        if (desktopId.length > 0) {
            const exact = DesktopEntries.byId(desktopId);
            if (exact)
                return exact;
            const heuristic = DesktopEntries.heuristicLookup(desktopId);
            if (heuristic)
                return heuristic;
        }
        const identity = String(player.identity || "");
        if (identity.length > 0)
            return DesktopEntries.heuristicLookup(identity);
        return null;
    }
    implicitWidth: 24
    implicitHeight: 24

    ThemeIcon {
        id: appIcon
        anchors.fill: parent
        iconSource: root.desktopEntry && root.desktopEntry.icon ? Quickshell.iconPath(root.desktopEntry.icon,
                                                                                      true) : ""
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(width * 2, height * 2)
        visible: status === Image.Ready
    }
    MaterialSymbol {
        anchors.centerIn: parent
        visible: appIcon.status !== Image.Ready
        text: root.fallbackIcon
        iconSize: Math.min(root.width, root.height)
        color: Appearance.colors.colPrimary
    }
}
