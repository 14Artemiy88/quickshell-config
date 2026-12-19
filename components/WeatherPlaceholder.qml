import QtQuick
import "primitives" as Primitives
import ".."

Item {
    id: root
    anchors.fill: parent
    property string message: "Погода недоступна"
    property var weatherService: null
    property bool active: true
    property bool retryLocked: !!(weatherService && weatherService.manualRefreshCoolingDown)
    readonly property string providerMode: ["gismeteo", "openmeteo", "auto"].indexOf(String(Config.weatherProvider || "gismeteo").trim().toLowerCase()) >= 0
        ? String(Config.weatherProvider || "gismeteo").trim().toLowerCase() : "gismeteo"
    readonly property bool openMeteoCoordinatesValid: Number.isFinite(Number(Config.weatherFallbackLatitude))
        && Number(Config.weatherFallbackLatitude) >= -90
        && Number(Config.weatherFallbackLatitude) <= 90
        && Number.isFinite(Number(Config.weatherFallbackLongitude))
        && Number(Config.weatherFallbackLongitude) >= -180
        && Number(Config.weatherFallbackLongitude) <= 180
        && !(Number(Config.weatherFallbackLatitude) === 0 && Number(Config.weatherFallbackLongitude) === 0)
    readonly property bool providerConfigurationMissing: providerMode === "gismeteo"
        ? !String(Settings.weatherToken || "").trim() : !openMeteoCoordinatesValid
    signal settingsRequested()

    // Keep the placeholder alive through its exit transition. Its parent remains
    // fixed-size, so only the centered content scales; no forecast geometry moves.
    visible: active || placeholderMorph.normalizedProgress > 0.001

    Primitives.MorphGeometry {
        id: placeholderMorph
        fromGeometry: Qt.rect(0, 0, root.width, root.height)
        toGeometry: Qt.rect(0, 0, root.width, root.height)
        progress: root.active ? 1 : 0
        animationDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")
        animationProfile: Config.animationWeatherMorphProfile
        animationPhase: root.active ? "enter" : "exit"

        Item {
            anchors.fill: parent
            opacity: placeholderMorph.normalizedProgress
            scale: 0.97 + 0.03 * placeholderMorph.normalizedProgress
            transformOrigin: Item.Center

            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - 20, 280)
                spacing: 8

                Primitives.StyledText {
                       styleId: "weatherPlaceholderMessageFont"
                    width: parent.width
                    text: root.message
                    color: String(Config.weatherPlaceholderMessageColor || "").trim() !== ""
                        ? Config.weatherPlaceholderMessageColor : Config.textMuted
                    font.family: Config.resolveFontFamily(Config.weatherPlaceholderMessageFont || Config.font)
                    font.pixelSize: Config.uiFontSize(Config.weatherPlaceholderMessageFontSize)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    transform: Translate { x: Config.weatherPlaceholderMessageX; y: Config.weatherPlaceholderMessageY }
                }

                Primitives.StyledTextButton {
                    id: refreshButton
                    textStyleId: "weatherPlaceholderButtonFont"
                    anchors.horizontalCenter: parent.horizontalCenter
                    enabled: root.providerConfigurationMissing || (root.weatherService !== null && !root.retryLocked)
                    text: root.providerConfigurationMissing ? "⚙  Настроить источник" : (root.retryLocked ? ("↻  Подожди " + (root.weatherService ? root.weatherService.manualCooldownRemaining : 0) + "с") : "↻  Обновить")
                    textFontFamily: Config.weatherPlaceholderButtonFont || Config.font
                    textFontPixelSize: Config.weatherPlaceholderButtonFontSize
                    textColor: String(Config.weatherPlaceholderButtonColor || "").trim() !== ""
                        ? Config.weatherPlaceholderButtonColor : (enabled ? Config.text : Config.textDisabled)
                    textOffsetX: Config.weatherPlaceholderButtonX
                    textOffsetY: Config.weatherPlaceholderButtonY
                    normalBackground: enabled ? Config.background : Config.playerOverlay
                    pressedBackground: Config.baseColor
                    outlineColor: Config.baseColor
                    cornerRadius: Config.radius
                    onClicked: {
                        if (root.providerConfigurationMissing) {
                            root.settingsRequested()
                        } else if (root.weatherService) {
                            root.weatherService.manualRefresh()
                        }
                    }
                }
            }
        }
    }
}
