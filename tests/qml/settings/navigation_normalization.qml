import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsNavigationVisualState.js" as VisualState
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../../../js/utils/DragReorder.js" as DragReorder
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: controller; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigation.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: folder; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsNavigationFolder.qml"); blockLoading: true; printErrors: false }
    FileView { id: groupOrderHandle; path: Qt.resolvedUrl("../../../components/primitives/DragReorderHandle.qml"); blockLoading: true; printErrors: false }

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
            Test.same(all.length, 28, "normalization retains all 28 canonical pages")
            Test.same(new Set(all).size, 28, "every canonical page occurs exactly once")
        })

        Test.runCase("direct drop on a standalone row resolves to that row's final order index", function() {
            var rows = [
                { x: 0, y: 0, width: 180, height: 30 },
                { x: 0, y: 35, width: 180, height: 30 },
                { x: 0, y: 70, width: 180, height: 30 }
            ]
            Test.same(DragReorder.nearestRowDropDestination(0, rows, 90, 50, 120), 1,
                      "dropping the first standalone tab on the second row resolves to index one")
            Test.same(DragReorder.nearestRowDropDestination(2, rows, 90, 15, 120), 0,
                      "dropping the last standalone tab on the first row resolves to index zero")
            Test.same(DragReorder.nearestRowDropDestination(1, rows, 90, 50, 120), -1,
                      "dropping on the source standalone row remains a no-op")
        })

        Test.runCase("standalone pages use one sortable list in the order editor but stay separate in the sidebar", function() {
            var source = Registry.defaultNavigationOrder()
            source.pagesByGroup.general = source.pagesByGroup.general.filter(function(id) { return id !== "powerWindow" })
            source.pagesByGroup.modules = source.pagesByGroup.modules.filter(function(id) { return id !== "weather" })
            source.standalonePages = ["powerWindow", "weather"]

            var sidebarGroups = Registry.navigationGroupsForOrder(source, {})
            var sidebarStandalone = sidebarGroups.filter(function(group) { return group.standalone === true })
            Test.same(sidebarStandalone.length, 2, "sidebar retains one independent top-level item per standalone page")

            var editorGroups = Registry.navigationEditorGroupsForOrder(source, {})
            var editorStandalone = editorGroups.filter(function(group) { return group.id === "standalone-pages" })
            Test.same(editorStandalone.length, 1, "order editor exposes one combined standalone group")
            Test.deepSame(editorStandalone[0].items.map(function(item) { return item.id }),
                          ["powerWindow", "weather"], "combined editor list preserves the standalone order")

            var reordered = Registry.moveStandalonePageToIndex(source, "powerWindow", 1)
            Test.deepSame(reordered.standalonePages, ["weather", "powerWindow"],
                          "shared list final-index reorder changes standalone page order")
            Test.same(Registry.moveStandalonePageToIndex(reordered, "powerWindow", 1), null,
                      "same-index standalone reorder is rejected")
        })

        Test.runCase("standalone pages remain outside folders and can be grouped again", function() {
            var source = Registry.defaultNavigationOrder()
            source.pagesByGroup.general = source.pagesByGroup.general.filter(function(id) { return id !== "powerWindow" })
            source.standalonePages = ["powerWindow"]
            var normalized = Registry.normalizeNavigationOrder(source)
            Test.deepSame(normalized.standalonePages, ["powerWindow"], "standalone placement survives normalization")
            Test.same(Registry.navigationGroupIdForTabIdInOrder(normalized, "powerWindow"), "standalone:powerWindow",
                      "standalone page no longer resolves to its canonical default folder")
            Test.same(Registry.flattenNavigationOrder(normalized).slice(-1)[0], "powerWindow",
                      "standalone page remains in the flattened navigation inventory")
            var regroupedSource = Registry.normalizeNavigationOrder(normalized)
            regroupedSource.pagesByGroup.dashboard.push("powerWindow")
            regroupedSource.standalonePages = []
            var regrouped = Registry.normalizeNavigationOrder(regroupedSource)
            Test.same(Registry.navigationGroupIdForTabIdInOrder(regrouped, "powerWindow"), "dashboard",
                      "standalone page can be moved into a different folder")
            Test.same(regrouped.standalonePages.length, 0, "regrouping clears standalone membership")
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
            Test.check(source.indexOf("function moveSettingsTabToStandalone(id)") >= 0, "folder extraction has one controller entrypoint")
            Test.check(source.indexOf("function moveSettingsTabToStandaloneAt(id, targetPageId, afterTarget)") >= 0, "standalone tabs have a reorder entrypoint")
            Test.check(source.indexOf("SettingsPageRegistry.movePageToStandaloneRelativeTo(") >= 0, "standalone reorder uses the canonical order model")
            Test.check(source.indexOf("SettingsPageRegistry.moveStandalonePageToIndex(") >= 0, "standalone in-list reorder uses the canonical final-index model")
            Test.check(source.indexOf("function moveSettingsTabWithinGroupTo(groupId, id, toIndex)") >= 0, "within-folder page order has one controller entrypoint")
            Test.check(source.indexOf("function moveSettingsNavigationGroupTo(id, toIndex)") >= 0, "frame order has one controller entrypoint")
            Test.check(source.indexOf("DragReorder.move(pageOrder, fromIndex, destination)") >= 0, "page movement uses shared reorder helper")
            Test.check(widget.text().indexOf("moveSettingsTabToGroup(id, targetGroupId, toIndex)") >= 0, "widget exposes cross-folder movement")
            Test.check(widget.text().indexOf("moveSettingsTabToStandalone(id)") >= 0, "widget exposes standalone extraction")
            Test.check(widget.text().indexOf("moveSettingsTabToStandaloneAt(id, targetPageId, afterTarget)") >= 0, "widget exposes standalone reorder")
            Test.check(windowSection.text().indexOf("host.moveSettingsTabToGroup(pageId, targetGroupId, targetIndex)") >= 0, "page editor delegates folder drag to widget")
            Test.check(windowSection.text().indexOf("host.moveSettingsTabToStandaloneAt(pageId, targetStandalonePageId, afterStandaloneTarget)") >= 0, "page editor delegates standalone reorder to widget")
            Test.check(windowSection.text().indexOf("interactionEnabled: !settingsGroupOrderRow.modelData.standalone") < 0,
                       "standalone top-level entries keep their drag handle enabled")
            Test.check(windowSection.text().indexOf("listRepeater: settingsNavigationGroupsOrderRepeater") >= 0,
                       "standalone and folder rows use the same top-level reorder list")
            Test.check(groupOrderHandle.text().indexOf("enabled: root.interactionEnabled && (root.listRepeater !== null || root.reorderAdapter !== null)") >= 0,
                       "shared drag handle is actually enabled when it has a multi-row top-level Repeater")
            Test.check(windowSection.text().indexOf("host.moveSettingsNavigationGroupTo(") >= 0,
                       "standalone top-level drag commits through the shared folder-order controller")
            Test.check(Registry.navigationGroupsForOrder({
                groupOrder: ["appearance", "standalone:powerWindow", "modules"],
                pagesByGroup: { general: ["general", "hotkeys"] },
                standalonePages: ["powerWindow"]
            }, {}).map(function(group) { return group.id; }).indexOf("standalone:powerWindow") === 1,
                       "standalone page is rendered at its configured top-level order slot")
            Test.check(windowSection.text().indexOf("pageGroupDropTargetStandalonePageId = targetPageId") >= 0, "standalone rows participate in drag target detection")
            Test.check(windowSection.text().indexOf("host.moveSettingsTabWithinStandaloneTo(") >= 0, "standalone list reorders through the same local drag handle")
            Test.check(windowSection.text().indexOf("dropOnRowTarget: settingsNavigationPageGroup.groupData.standalone === true") >= 0, "standalone drag accepts direct drops on another row")
            Test.check(widget.text().indexOf("settingsNavigationEditorGroups: SettingsPageRegistry.navigationEditorGroupsForOrder(") >= 0, "order editor has a combined standalone-list model separate from sidebar rendering")
            Test.check(navigation.text().indexOf("SettingsNavigationFolder {") >= 0, "sidebar uses framed group primitive")
            Test.check(folder.text().indexOf("collapsed") >= 0, "folder primitive keeps collapse state")
        })

        Test.finish("settings-navigation-normalization", 8)
    }
}
