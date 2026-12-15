import QtQuick
import qs.Common

FontMetrics {
    id: root
    font.family: Fonts.ui
    font.pixelSize: Typography.labelLarge.pixelSize
    font.weight: Font.Medium

    function preferredWidth(labels, leadingSpace, extraSpace = 0) {
        let widest = 0;
        for (const label of labels)
            widest = Math.max(widest, root.advanceWidth(String(label)));
        const padding = 2 * (Appearance.menu.itemOuterMargin + Appearance.menu.itemHorizontalPadding);
        return Math.ceil(widest + padding + leadingSpace + extraSpace);
    }
}
