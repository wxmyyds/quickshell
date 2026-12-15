import QtQuick
import QtTest
import "../../Common/functions/SpotlightSession.js" as Session
import "../../Common/functions/SpotlightCommands.js" as Commands

TestCase {
    name: "SpotlightSession"

    function test_parentAndOverrides() {
        let state = Session.create("apps");
        state = Session.setOverride(state, "appsLayout", "grid", "list");
        state = Session.setOverride(state, "appsOrder", "smart", "name");
        state = Session.input(state, "/web", false, "app:one");
        const tool = Session.enterTool(state, "web", "/apps", true);
        compare(tool.query, "/apps");
        compare(Session.route(tool, "/apps").kind, "query");
        state = Session.pop(tool);
        compare(state.mode, "apps");
        compare(state.query, "");
        compare(state.selectionId, "app:one");
        compare(Session.effective(state, "appsLayout", "list"), "grid");
        compare(Session.effective(state, "appsOrder", "name"), "smart");
        state = Session.pop(state);
        compare(Session.effective(state, "appsOrder", "name"), "name");
        compare(Session.effective(state, "appsLayout", "list"), "grid");
        state = Session.pop(state);
        compare(Session.effective(state, "appsLayout", "list"), "list");
        compare(Session.pop(state), state);
    }

    function test_boundedReplacement() {
        let state = Session.create("apps");
        for (let i = 0; i < 100; ++i)
            state = Session.setOverride(state, "appsLayout", i % 2 ? "grid" : "list", "list");
        compare(state.overrides.length, 1);
        let tool = Session.enterTool(state, "web", "", false);
        for (let i = 0; i < 100; ++i)
            tool = Session.enterTool(tool, i % 2 ? "settings" : "actions", "", false);
        compare(Session.pop(tool).overrides.length, 1);
        verify(!Session.pop(tool).parent);
        state = Session.setOverride(state, "appsLayout", "list", "list");
        compare(state.overrides.length, 0);
    }

    function test_commandsAndLiteral() {
        const state = Session.create("search");
        compare(Session.route(state, ">web").query, "web");
        compare(Session.route(state, "\\/etc").kind, "literal");
        compare(Session.route(state, "\\>hello").query, ">hello");
        compare(Session.route(Session.input(state, "/app", true), "/app").kind, "query");
        verify(Commands.match("", true).every(entry => !!Commands.exact(entry.slashName)));
        verify(Commands.match("", true).every(entry => entry.kind !== "override"));
        compare(Commands.exact("search").value, "web");
        compare(Commands.exact("default").value, "search");
        compare(Commands.exact("clal"), null);
        compare(Commands.resolve("grid", "", state).error, "scope");
        compare(Commands.resolve("light", "extra", state).error, "arguments");
        for (const removed of ["calc", "fx", "currency", "time", "tz"])
            compare(Commands.resolve(removed, "", state).error, "unknown");
        compare(Commands.resolve("web", "Qt Quick", state).entry.id, "tool.web");
        const commands = Session.input(Session.create("commands"), "web", false);
        compare(Session.pop(Session.enterTool(commands, "web", "", false)).query, "web");
    }

    function test_commandContextReturn() {
        let source = Session.setOverride(Session.create("apps"), "appsLayout", "grid", "list");
        source = Session.input(source, "terminal", false, "app:terminal");
        const commands = Session.enterCommands(source, "");
        compare(commands.mode, "commands");
        verify(Session.canBackspace(commands, {
                                        searchFocus: true
                                    }));
        verify(!Session.canBackspace(Session.input(commands, "web", false), {
                                         searchFocus: true
                                     }));
        const restored = Session.pop(commands);
        compare(restored.mode, "apps");
        compare(restored.query, "terminal");
        compare(restored.selectionId, "app:terminal");
        compare(Session.effective(restored, "appsLayout", "list"), "grid");
        const tool = Session.enterTool(commands, "settings", "theme", false);
        compare(Session.pop(tool).mode, "commands");
        compare(Session.pop(Session.pop(tool)).mode, "apps");
        verify(!Session.switchMode(commands, "files", false).parent);
        verify(!Session.canBackspace(Session.create("commands"), {
                                         searchFocus: true
                                     }));
    }

    function test_backspaceGuards() {
        const state = Session.enterTool(Session.create("apps"), "web", "", false);
        const event = {
            searchFocus: true
        };
        verify(Session.canBackspace(state, event));
        for (const guard of ["selection", "preedit", "modal", "repeat"])
            verify(!Session.canBackspace(state, Object.assign({}, event, {
                                                                  [guard]: true
                                                              })));
        verify(!Session.canBackspace(state, {
                                         searchFocus: false
                                     }));
        verify(!Session.canBackspace(Session.input(state, " ", false), event));
        compare(Session.switchMode(state, "files", true).query, "");
    }
}
