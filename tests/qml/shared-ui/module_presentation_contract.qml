import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/ModulePresentation.js" as Presentation
import "../lib/TestAssertions.js" as Test


ShellRoot {
    FileView { id: bottomWidget; path: Qt.resolvedUrl("../../../components/BottomWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: widgetWindow; path: Qt.resolvedUrl("../../../components/WidgetWindow.qml"); blockLoading: true; printErrors: false }
    FileView { id: moduleFrame; path: Qt.resolvedUrl("../../../components/primitives/ModuleFrame.qml"); blockLoading: true; printErrors: false }
    Component.onCompleted: {
        Test.begin()

        Test.runCase("automatic presentation uses inclusive logical-pixel breakpoints", function() {
            var uninitialized = [Number.NaN, -10, 0]
            for (var i = 0; i < uninitialized.length; ++i)
                Test.same(Presentation.resolveMode(uninitialized[i], "auto", 260, 420), "regular",
                          "uninitialized width stays regular: " + String(uninitialized[i]))

            var compact = [1, 259, 260]
            for (var c = 0; c < compact.length; ++c)
                Test.same(Presentation.resolveMode(compact[c], "auto", 260, 420), "compact",
                          "compact boundary: " + compact[c])

            var regular = [260.001, 261, 315, 419, 419.999]
            for (var r = 0; r < regular.length; ++r)
                Test.same(Presentation.resolveMode(regular[r], "auto", 260, 420), "regular",
                          "regular interval: " + regular[r])

            var wide = [420, 421, 1000]
            for (var w = 0; w < wide.length; ++w)
                Test.same(Presentation.resolveMode(wide[w], "auto", 260, 420), "wide",
                          "wide boundary: " + wide[w])
        })

        Test.runCase("explicit overrides normalize case and whitespace and recover safely", function() {
            Test.same(Presentation.MODES.join(","), "compact,regular,wide", "supported modes remain canonical")
            Test.same(Presentation.resolveMode(180, " COMPACT ", 260, 420), "compact", "compact override is normalized")
            Test.same(Presentation.resolveMode(315, "Wide", 260, 420), "wide", "wide override is case-insensitive")
            Test.same(Presentation.resolveMode(600, "regular", 260, 420), "regular", "explicit regular overrides width")
            Test.same(Presentation.resolveMode(180, "unknown", 260, 420), "regular", "invalid override falls back to regular")
            Test.same(Presentation.normalizeMode(" WIDE ", "regular"), "wide", "normalizer trims and lowercases")
            Test.same(Presentation.normalizeMode("broken", "regular"), "regular", "normalizer uses safe fallback")
        })

        Test.runCase("custom and invalid breakpoints preserve a valid compact regular wide partition", function() {
            Test.same(Presentation.resolveMode(300, "auto", 300, 500), "compact", "custom compact threshold is inclusive")
            Test.same(Presentation.resolveMode(499, "auto", 300, 500), "regular", "custom regular interval")
            Test.same(Presentation.resolveMode(500, "auto", 300, 500), "wide", "custom wide threshold is inclusive")
            Test.same(Presentation.resolveMode(260, "auto", -1, 0), "compact", "invalid thresholds recover defaults")
        })

        Test.runCase("WidgetWindow and ModuleFrame forward host mode and retain local fallback", function() {
            var bottom = bottomWidget.text()
            var host = widgetWindow.text()
            var frame = moduleFrame.text()
            var hostTokens = [
                'property string presentationModeOverride: "auto"',
                'property int compactWidthBreakpoint: 260',
                'property int wideWidthBreakpoint: 420',
                'root.animatedContentWidth,',
                'readonly property string presentationMode: root.presentationMode',
                'readonly property real widthBudget: root.animatedContentWidth',
                'readonly property bool active: root.moduleEnabled',
                'readonly property string presentationMode: contentHost.presentationMode',
                'readonly property real widthBudget: contentHost.widthBudget',
                'readonly property bool active: contentHost.active'
            ]
            for (var i = 0; i < hostTokens.length; ++i) {
                Test.check(bottom.indexOf(hostTokens[i]) >= 0, "BottomWidget host token: " + hostTokens[i])
                Test.check(host.indexOf(hostTokens[i]) >= 0, "WidgetWindow host token: " + hostTokens[i])
            }
            Test.check(bottom.indexOf('default property alias contentData: moduleVisualHost.data') >= 0,
                       "BottomWidget child content attaches to the animated visual host")
            Test.check(host.indexOf('default property alias contentData: moduleVisualHost.data') >= 0,
                       "WidgetWindow child content attaches to the animated visual host")
            var frameTokens = [
                'root.hostPresentationMode !== ""',
                'ModulePresentation.normalizeMode(root.hostPresentationMode, "regular")',
                'ModulePresentation.resolveMode(root.width, "auto", 260, 420)',
                'host && host.widthBudget !== undefined',
                'readonly property bool compactPresentation:',
                'readonly property bool regularPresentation:',
                'readonly property bool widePresentation:',
                'readonly property bool presentationActive:'
            ]
            for (var f = 0; f < frameTokens.length; ++f)
                Test.check(frame.indexOf(frameTokens[f]) >= 0, "ModuleFrame contract token: " + frameTokens[f])
        })

        Test.finish("shared-ui-module-presentation-contract", 4)
    }
}
