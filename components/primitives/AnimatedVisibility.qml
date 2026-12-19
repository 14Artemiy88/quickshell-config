import QtQuick
import "../.."

Item {
    id: root
    property bool shown: true
    property string animationStyle: "fade"
    // Optional per-direction styles; empty values preserve the legacy shared style.
    property string showAnimationStyle: ""
    property string hideAnimationStyle: ""
    // The profile is a CSS timing function; it changes only interpolation.
    property string animationProfile: "ease-in-out"
    property int duration: Config.animationDuration(250, "appearance")
    // Freeze all transition parameters for each in-flight transition. Settings
    // changes must not alter the path halfway through an animation.
    property string activeAnimationStyle: "fade"
    property string activeAnimationProfile: "ease-in-out"
    property int activeDuration: 250
    // Reversing a transition only animates the remaining normalized distance.
    // This keeps quick toggles responsive instead of replaying a full duration.
    property int activeTransitionDuration: 250
    // One normalized progress value drives position and opacity together:
    // 0 = fully shown, 1 = fully hidden. This keeps multi-property transitions
    // synchronized and lets the blur region follow the actual content geometry.
    property real transitionProgress: 0
    // Freeze slide distance at transition start. Resizing a panel while it is
    // moving must not change its trajectory or cause a visible jump.
    property real activeHiddenX: 0
    property real activeHiddenY: 0
    // Optional explicit travel distances for content whose height/width is
    // supplied by a separate animated layout. -1 preserves the natural
    // bounds-based distance used by all existing callers.
    property real slideDistanceX: -1
    property real slideDistanceY: -1
    // Cache large, text-heavy panels as a texture while they move. This avoids
    // repeatedly rasterizing every child at fractional slide coordinates.
    property bool cacheContent: false
    readonly property bool running: showTransition.running || hideTransition.running
    readonly property Item blurRegionItem: contentHost

    default property alias contentData: contentHost.data

    Item {
        id: exitHost
        anchors.fill: parent
        x: 0
        y: 0

        Item {
            id: contentHost
            width: parent.width
            height: parent.height
            x: root.transitionProgress * root.activeHiddenX
            y: root.transitionProgress * root.activeHiddenY
            opacity: root.usesOpacity() ? Math.max(0, Math.min(1, 1 - root.transitionProgress)) : 1
            scale: 1
            transformOrigin: Item.Center
            layer.enabled: root.cacheContent
            layer.smooth: root.cacheContent
            visible: true
            enabled: true
        }
    }

    function hiddenX() {
        var distance = root.slideDistanceX >= 0 ? root.slideDistanceX : root.width
        if (root.activeAnimationStyle === "slideLeft") return -distance
        if (root.activeAnimationStyle === "slideRight") return distance
        return 0
    }

    function hiddenY() {
        var distance = root.slideDistanceY >= 0 ? root.slideDistanceY : root.height
        if (root.activeAnimationStyle === "slideUp") return -distance
        if (root.activeAnimationStyle === "slideDown") return distance
        return 0
    }

    function captureTransitionGeometry() {
        activeHiddenX = hiddenX()
        activeHiddenY = hiddenY()
    }

    function usesOpacity() {
        return root.activeAnimationStyle === "fade"
    }

    function usesHorizontalSlide() {
        return root.activeAnimationStyle === "slideLeft" || root.activeAnimationStyle === "slideRight"
    }

    function usesVerticalSlide() {
        return root.activeAnimationStyle === "slideUp" || root.activeAnimationStyle === "slideDown"
    }

    function animationAllowed() {
        return root.activeAnimationStyle !== "none" && root.activeDuration > 0
    }

    function transitionDurationFor(targetProgress) {
        var remaining = Math.abs(Number(targetProgress) - Number(root.transitionProgress))
        remaining = Math.max(0, Math.min(1, remaining))
        return Math.max(1, Math.round(root.activeDuration * remaining))
    }

    function applyImmediate(visible) {
        showTransition.stop()
        hideTransition.stop()
        contentHost.visible = visible
        contentHost.enabled = visible
        transitionProgress = visible ? 0 : 1
    }

    function effectiveStyle(visible) {
        var directional = visible ? root.showAnimationStyle : root.hideAnimationStyle
        return String(directional || root.animationStyle || "fade")
    }

    function handleAnimationStyleChange() {
        if (root.animationStyle === "none" && !root.showAnimationStyle && !root.hideAnimationStyle) {
            activeAnimationStyle = "none"
            captureTransitionGeometry()
            activeDuration = 0
            applyImmediate(root.shown)
            return
        }
        if (root.running) return
        activeAnimationStyle = root.effectiveStyle(root.shown)
        captureTransitionGeometry()
        activeDuration = root.duration
        applyImmediate(root.shown)
    }

    function handleAnimationProfileChange() {
        if (root.running) return
        activeAnimationProfile = root.animationProfile
    }

    function handleDurationChange() {
        if (root.running) {
            if (root.duration <= 0)
                applyImmediate(root.shown)
            return
        }
        activeDuration = root.duration
    }

    function startTransition() {
        if (root.effectiveStyle(root.shown) === "none") {
            activeAnimationStyle = "none"
            activeAnimationProfile = root.animationProfile
            captureTransitionGeometry()
            activeDuration = 0
            applyImmediate(root.shown)
            return
        }

        var wasRunning = root.running
        var wasVisible = contentHost.visible
        if (!wasRunning) {
            activeAnimationStyle = root.effectiveStyle(root.shown)
            activeAnimationProfile = root.animationProfile
            captureTransitionGeometry()
            activeDuration = root.duration
        }
        showTransition.stop()
        hideTransition.stop()

        // A fully hidden item must not be resurrected for another exit.
        if (!root.shown && !wasVisible) {
            applyImmediate(false)
            return
        }

        if (!animationAllowed()) {
            applyImmediate(root.shown)
            return
        }

        if (root.shown) {
            contentHost.visible = true
            contentHost.enabled = true
            if (!wasVisible)
                transitionProgress = 1
            activeTransitionDuration = transitionDurationFor(0)
            showTransition.start()
        } else {
            contentHost.visible = true
            contentHost.enabled = false
            activeTransitionDuration = transitionDurationFor(1)
            hideTransition.start()
        }
    }

    NumberAnimation {
        id: showTransition
        target: root
        property: "transitionProgress"
        to: 0
        duration: root.activeTransitionDuration
        easing.type: Config.animationEasingType(root.activeAnimationProfile, "enter")
        easing.bezierCurve: Config.animationBezierCurve(root.activeAnimationProfile, "enter")
        onFinished: {
            if (root.shown) {
                contentHost.visible = true
                contentHost.enabled = true
                root.transitionProgress = 0
            }
        }
    }

    NumberAnimation {
        id: hideTransition
        target: root
        property: "transitionProgress"
        to: 1
        duration: root.activeTransitionDuration
        easing.type: Config.animationEasingType(root.activeAnimationProfile, "exit")
        easing.bezierCurve: Config.animationBezierCurve(root.activeAnimationProfile, "exit")
        onFinished: {
            if (!root.shown) {
                contentHost.visible = false
                contentHost.enabled = false
                root.transitionProgress = 1
            }
        }
    }

    onShownChanged: startTransition()
    onAnimationStyleChanged: handleAnimationStyleChange()
    onShowAnimationStyleChanged: handleAnimationStyleChange()
    onHideAnimationStyleChanged: handleAnimationStyleChange()
    onAnimationProfileChanged: handleAnimationProfileChange()
    onDurationChanged: handleDurationChange()
    onWidthChanged: {
        if (!root.shown && !root.running) {
            activeAnimationStyle = root.effectiveStyle(root.shown)
            activeAnimationProfile = root.animationProfile
            captureTransitionGeometry()
            activeDuration = root.duration
            applyImmediate(false)
        }
    }
    onHeightChanged: {
        if (!root.shown && !root.running) {
            activeAnimationStyle = root.effectiveStyle(false)
            activeAnimationProfile = root.animationProfile
            captureTransitionGeometry()
            activeDuration = root.duration
            applyImmediate(false)
        }
    }
    Component.onCompleted: {
        activeAnimationStyle = root.effectiveStyle(root.shown)
        activeAnimationProfile = root.animationProfile
        captureTransitionGeometry()
        activeDuration = root.duration
        applyImmediate(root.shown)
    }
}
