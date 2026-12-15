pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Item {
    id: root

    // 获取所有可用的播放器数组
    readonly property list<MprisPlayer> list: Mpris.players.values

    // 保存用户手动指定的播放器
    property var manualActive: null

    // 核心计算逻辑：优先手动指定 -> 正在播放的 -> 列表第一个 -> null
    readonly property MprisPlayer active: {
        if (manualActive)
            return manualActive;
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    // Release manual selection when the player disappears.
    Connections {
        target: Mpris.players
        function onValuesChanged() {
            if (root.manualActive && !root.list.includes(root.manualActive))
                root.manualActive = null;
        }
    }

    // 辅助函数：将乱七八糟的底层进程名清洗为美观的名称
    function getIdentity(player) {
        if (!player || !player.identity)
            return qsTr("No media");
        let name = player.identity.toLowerCase();

        if (name.includes("chrome") || name.includes("chromium"))
            return qsTr("Browser");
        if (name.includes("firefox"))
            return "Firefox";
        if (name.includes("spotify"))
            return "Spotify";
        if (name.includes("vlc"))
            return "VLC";
        if (name.includes("edge"))
            return "Edge";

        return player.identity;
    }
}
