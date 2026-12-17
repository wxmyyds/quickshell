import QtQuick
import QtTest
import "../../Common/functions/PackageBrowser.js" as Browser

TestCase {
    name: "PackageBrowser"
    readonly property var rows: [
        {
            packageName: "ab",
            name: "",
            installedAt: 9,
            isDependency: false
        },
        {
            packageName: "zz",
            name: "Alpha",
            installedAt: 6,
            isDependency: true
        },
        {
            packageName: "aa",
            name: "Zulu",
            installedAt: 8,
            isDependency: false
        },
        {
            packageName: "bb",
            name: "Alpha",
            installedAt: 6,
            isDependency: false
        }
    ]
    function test_packageList() {
        function order(key, include = true, query = "") {
            return Browser.filter(Browser.sorted(rows, key), include, query).map(row => row.packageName).join(
                        ",");
        }
        compare(order("name"), "bb,zz,aa,ab");
        compare(order("time"), "ab,aa,bb,zz");
        compare(order("package"), "aa,ab,bb,zz");
        compare(order("name", false, " ALPH "), "bb");
        compare(order("name", true, "AB"), "ab");
        compare(order("name", false, "zz"), "");
        compare(rows[0].packageName, "ab");
    }
    function test_dependencyCycle() {
        const graph = {
            a: [
                {
                    requirement: "b>=2",
                    packageName: "b"
                },
                {
                    requirement: "missing",
                    packageName: ""
                }
            ],
            b: [
                {
                    requirement: "a",
                    packageName: "a"
                }
            ]
        };
        const first = Browser.children(graph.a, ["a"]);
        compare(first.length, 2);
        compare(first[0].requirement, "b>=2");
        verify(!first[0].cycle);
        verify(!first[1].packageName);
        const open = Browser.toggle(first, 0, graph.b);
        compare(open.length, 3);
        verify(open[1].cycle);
        compare(Browser.toggle(open, 1, graph.a).length, 3);
        compare(Browser.toggle(open, 0, []), first);
    }
}
