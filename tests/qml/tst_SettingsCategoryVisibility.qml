import QtQuick
import QtTest
import "../../Modules/ControlCenter/SettingsCategoryPage.qml" as CategoryPage

TestCase {
    name: "SettingsCategoryVisibility"
    when: windowShown

    Component {
        id: categoryComponent
        CategoryPage.SettingsCategoryPage {
            category: "display"
            width: 800
            height: 600
        }
    }

    function test_categoryListIsVisible() {
        const page = createTemporaryObject(categoryComponent, this);
        verify(page !== null);
        tryCompare(page.searchLeaf, "visible", true);
    }
}
