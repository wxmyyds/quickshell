import QtQuick
import QtTest
import "../../Modules/ControlCenter" as CategoryPage

TestCase {
    name: "SettingsCategoryVisibility"
    when: windowShown

    Component {
        id: categoryComponent
        CategoryPage.SettingsCategoryPage {
            width: 800
            height: 600
        }
    }

    function test_categoryContent_data() {
        return [
                    {
                        tag: "network",
                        category: "network-internet"
                    },
                    {
                        tag: "display",
                        category: "display"
                    },
                    {
                        tag: "apps",
                        category: "apps"
                    }
                ];
    }

    function test_categoryContent(data) {
        const page = createTemporaryObject(categoryComponent, this, {
                                               category: data.category
                                           });
        verify(page !== null);
        tryVerify(() => page.searchLeaf !== null && page.searchLeaf.visible && page.searchLeaf.contentHeight
                        > 0);
    }
}
