import QtQuick
import QtTest
import "../../Widgets/common" as Widgets

Rectangle {
    id: page
    width: 120
    height: 200
    color: "#00ff00"

    Widgets.MenuBackdrop {
        id: menu
        width: parent.width
        model: [
            {},
            {},
            {},
            {
                separatorBefore: true
            }
        ]
        rowHeight: 44
        padding: 4
        gap: 2
        surface: Rectangle {
            color: "#0000ff"
        }
    }

    TestCase {
        name: "MenuBackdrop"
        when: windowShown

        function test_onlyTheGroupBreakShowsThePage_data() {
            return [
                        {
                            tag: "flush",
                            inset: 0
                        },
                        {
                            tag: "hover inset",
                            inset: 4
                        }
                    ];
        }

        function test_onlyTheGroupBreakShowsThePage(data) {
            menu.innerPadding = data.inset;
            waitForPolish(menu);
            const image = grabImage(page);
            const seam = 4 + 3 * 44 + data.inset;
            for (const x of [1, page.width / 2, page.width - 2]) {
                compare(image.blue(x, seam - 1), 255);
                compare(image.green(x, seam), 255, "Page must show through the first pixel of the gap");
                compare(image.green(x, seam + 1), 255, "Page must show through the second pixel of the gap");
                compare(image.blue(x, seam + 2), 255);
                compare(image.blue(x, 4 + 44), 255);
                compare(image.blue(x, 4 + 2 * 44), 255);
            }
            compare(menu.implicitHeight, 2 * 4 + 4 * 44 + 2 + 2 * data.inset);
        }
    }
}
