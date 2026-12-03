import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/AnimationCurves.js" as AnimationCurves
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: animationGroupSource; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsAnimationGroup.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_animation_expressive_curves.sh.
        Test.runCase("expressive CSS curves and legacy profile mapping", function() {
            Test.same(AnimationCurves.normalizeProfile("standard"), "ease-out", "standard legacy profile maps to ease-out")
            Test.same(AnimationCurves.normalizeProfile("spatial"), "ease-out", "spatial legacy profile maps to ease-out")
            Test.same(AnimationCurves.normalizeProfile("effects"), "ease-in", "effects legacy profile maps to ease-in")
            Test.same(AnimationCurves.normalizeProfile("expressive"), "ease-in-out", "expressive legacy profile maps to ease-in-out")
            Test.deepSame(AnimationCurves.forProfile("ease", "enter"), [0.25, 0.1, 0.25, 1, 1, 1], "CSS ease curve uses Qt bezier points")
            Test.same(AnimationCurves.normalizeProfile("cubic-bezier(0.2, -12.3, 0.8, 14.4)"),
                      "cubic-bezier(0.2, -12.3, 0.8, 14.4)", "finite Y overshoot is retained")
            Test.deepSame(AnimationCurves.forProfile("cubic-bezier(0.2, -12.3, 0.8, 14.4)", "enter"),
                          [0.2, -12.3, 0.8, 14.4, 1, 1], "custom Bezier maps to Qt spline points")
            Test.same(AnimationCurves.normalizeProfile("cubic-bezier(-0.1, 0, 1, 1)"), "", "negative X control point is rejected")
            Test.same(AnimationCurves.normalizeProfile("cubic-bezier(0, 0, 1.1, 1)"), "", "X control point above one is rejected")
            Test.same(AnimationCurves.normalizeProfile("cubic-bezier(0, 0, 1, NaN)"), "", "non-finite Bezier component is rejected")
            Test.same(AnimationCurves.normalizeProfile("cubic-bezier(0, 0, 1)"), "", "Bezier with wrong component count is rejected")
            var config = configSource.text()
            var group = animationGroupSource.text()
            Test.check(config.indexOf("AnimationCurves.forProfile(profile, phase)") >= 0, "Config delegates profile curves to shared module")
            Test.check(group.indexOf('property var profileValues: ["none", "linear", "ease", "ease-in", "ease-out", "ease-in-out", "cubic-bezier"]') >= 0,
                       "animation editor exposes CSS curve choices")
            Test.check(group.indexOf('root.profileEdited("cubic-bezier(" + parts.join(", ") + ")")') >= 0,
                       "Bezier editor commits normalized values")
        })

        // Port of test_animation_none_profile.sh.
        Test.runCase("none and linear profiles stay non-animated", function() {
            Test.same(AnimationCurves.normalizeProfile("none"), "none", "none profile remains canonical")
            Test.same(AnimationCurves.normalizeProfile("linear"), "linear", "linear profile remains canonical")
            Test.same(AnimationCurves.forProfile("none", "enter").length, 0, "none does not create a Bezier transition")
            Test.same(AnimationCurves.forProfile("linear", "enter").length, 0, "linear uses Qt linear easing rather than spline points")
            Test.same(SettingsSchema.normalizeAnimationProfileValue("spatial"), "ease-out", "schema migrates spatial legacy profile")
            Test.same(SettingsSchema.normalizeAnimationProfileValue("expressiveeffects"), "ease-in", "schema migrates expressive effects profile")
            Test.same(SettingsProfiles.normalizeAnimationProfileValue("expressive"), "ease-in-out", "profiles module uses the same legacy mapping")
            Test.same(SettingsSchema.normalizeAnimationProfileValue("cubic-bezier(-0.2, 0, 0.8, 1)"), "", "invalid persisted Bezier is discarded")
            Test.check(configSource.text().indexOf('name === "none" || name === "linear" || name === ""') >= 0,
                       "Config keeps explicit none and linear easing path")
            Test.check(animationGroupSource.text().indexOf('root.normalizedProfile === "none"') >= 0,
                       "animation editor hides controls for none profile")
        })

        Test.finish("animation-curves-profiles", 2)
    }
}
