import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsNavigationVisualState.js" as VisualState
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: controller; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigation.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: folder; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsNavigationFolder.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("navigation normalization preserves cross-folder moves and rejects duplicate or unknown pages", function() {
            var order = Registry.defaultNavigationOrder()
            order.pagesByGroup.modules = order.pagesByGroup.modules.filter(function(id) { return id !== "weather" })
            order.pagesByGroup.appearance.splice(1, 0, "weather")
            var normalized = Registry.normalizeNavigationOrder(order)
            Test.same(Registry.navigationGroupIdForTabIdInOrder(normalized, "weather"), "appearance", "moved page uses its configured group")
            Test.deepSame(Registry.navigationGroupsForOrder(normalized, {}).filter(function(group) { return group.id === "appearance"; })[0].items.map(function(item) { return item.id }),
                          ["themes", "weather", "interface", "settingsWindow"], "sidebar model follows cross-folder membership")
            var malformed = Registry.normalizeNavigationOrder({
                groupOrder: order.groupOrder,
                pagesByGroup: { appearance: ["weather", "modules", "weather", "not-a-page"], modules: ["modules", "time"] }
            })
            Test.check(malformed.pagesByGroup.appearance.indexOf("weather") >= 0, "first valid page occurrence is retained")
            Test.same(malformed.pagesByGroup.modules.indexOf("modules"), -1, "duplicate page is omitted from later group")
            var all = []
            for (var key in malformed.pagesByGroup) all = all.concat(malformed.pagesByGroup[key])
            Test.same(all.length, 27, "normalization retains all canonical pages")
            Test.same(new Set(all).size, 27, "every canonical page occurs exactly once")
        })

        Test.runCase("navigation group and page order remain independent and legacy order is upgraded", function() {
            var order = Registry.defaultNavigationOrder()
            var firstGroups = order.groupOrder.slice()
            order.groupOrder = ["general", "launcher", "appearance"]
            var normalized = Registry.normalizeNavigationOrder(order)
            Test.same(normalized.groupOrder[0], "general", "saved group order is retained")
            Test.same(normalized.groupOrder.length, firstGroups.length, "missing groups are restored")
            var legacy = Registry.navigationOrderFromLegacyTabOrder(["weather", "themes", "dashboard", "weather"])
            Test.same(Registry.navigationGroupIdForTabIdInOrder(legacy, "weather"), "modules", "legacy page remains in canonical group")
            Test.check(Registry.flattenNavigationOrder(legacy).indexOf("weather") >= 0, "legacy order can be flattened")
            Test.same(Registry.navigationGroupIdForTabIdInOrder(normalized, "launcherSearch"), "launcher", "search page remains inside its configured group")
        })

        Test.runCase("collapsed navigation state distinguishes folder hints from selected singleton pages", function() {
            var modules = { id: "modules", items: [{ id: "time" }, { id: "weather" }] }
            var dashboard = { id: "dashboard", items: [{ id: "dashboard" }] }
            Test.same(VisualState.groupContainsCurrentPage(modules, "weather"), true, "folder contains selected page")
            Test.same(VisualState.isStandalonePageSelected(modules, "weather"), false, "multi-page folder is not itself a page")
            Test.same(VisualState.isStandalonePageSelected(dashboard, "dashboard"), true, "singleton page owns selected treatment")
            Test.same(VisualState.shouldShowCollapsedPageHint(modules, true, "weather"), true, "collapsed folder marks its active child")
            Test.same(VisualState.shouldShowCollapsedPageHint(modules, false, "weather"), false, "expanded folder hides collapsed hint")
            Test.same(VisualState.shouldShowCollapsedPageHint(modules, 1, "weather"), false, "collapsed state must be boolean true")
            Test.same(VisualState.groupContainsCurrentPage(null, "weather"), false, "missing group is safe")
        })

        Test.runCase("last active page normalization accepts only registered IDs", function() {
            Test.same(ApplyCore.normalizeSettingsLastActivePageId("weather"), "weather", "known page is retained")
            Test.same(ApplyCore.normalizeSettingsLastActivePageId("  player  "), "player", "known page is trimmed")
            Test.same(ApplyCore.normalizeSettingsLastActivePageId("not-a-page"), "interface", "unknown page falls back to Interface")
            Test.same(ApplyCore.normalizeSettingsLastActivePageId({ id: "weather" }), "interface", "non-string page falls back to Interface")
            Test.same(ApplyCore.normalizeSettingsLastActivePageId(""), "interface", "empty page falls back to Interface")
        })

        Test.runCase("navigation editor routes page and frame reorder through the shared controller", function() {
            var source = controller.text()
            Test.check(source.indexOf("function moveSettingsTabToGroup(id, targetGroupId, toIndex)") >= 0, "cross-folder movement has one controller entrypoint")
            Test.check(source.indexOf("function moveSettingsTabWithinGroupTo(groupId, id, toIndex)") >= 0, "within-folder page order has one controller entrypoint")
            Test.check(source.indexOf("function moveSettingsNavigationGroupTo(id, toIndex)") >= 0, "frame order has one controller entrypoint")
            Test.check(source.indexOf("DragReorder.move(pageOrder, fromIndex, destination)") >= 0, "page movement uses shared reorder helper")
            Test.check(widget.text().indexOf("moveSettingsTabToGroup(id, targetGroupId, toIndex)") >= 0, "widget exposes cross-folder movement")
            Test.check(windowSection.text().indexOf("host.moveSettingsTabToGroup(pageId, targetGroupId, targetIndex)") >= 0, "page editor delegates drag to widget")
            Test.check(navigation.text().indexOf("SettingsNavigationFolder {") >= 0, "sidebar uses framed group primitive")
            Test.check(folder.text().indexOf("collapsed") >= 0, "folder primitive keeps collapse state")
        })

        Test.finish("settings-navigation-normalization", 5)
    }
}
