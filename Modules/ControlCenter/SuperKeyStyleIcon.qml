import QtQuick
import qs.Common
import qs.Components
import "../../Common/BrandSymbols.js" as BrandSymbols

Item {
    id: root
    property var optionData: null
    readonly property string style: optionData?.value || "text"
    readonly property string glyph: BrandSymbols.glyph(style)
    readonly property bool branded: glyph !== "" && Fonts.simpleIconsAvailable
    MaterialSymbol {
        anchors.centerIn: parent
        visible: root.style === "text"
        text: "text_fields"
        iconSize: Metrics.iconM
        color: Appearance.colors.colOnSurface
    }
    Text {
        anchors.centerIn: parent
        visible: root.style !== "text"
        text: root.style === "command" ? "⌘" : root.branded ? root.glyph : root.optionData?.label?.slice(0,
                                                                                                         1) || ""
        font.family: root.branded ? Fonts.simpleIcons : Fonts.ui
        font.pixelSize: Metrics.iconM - Metrics.spacingXS
        color: Appearance.colors.colOnSurface
    }
}
