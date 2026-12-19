import QtQuick
import "../js/mouse/MouseActions.js" as MouseActions
import "primitives" as Primitives
import ".."
import "../js/dashboard/DashboardCards.js" as DashboardCards

Primitives.ModuleFrame {
    id: root
    moduleName: "weatherNow"
    width: 315
    height: 80
    property var weather: ({})
    property var weatherService: null
    property bool hasData: weather && Object.keys(weather).length > 0
    property string statusMessage: weatherService ? weatherService.nowStatusMessage : "Погода недоступна"
    readonly property string normalizedIconCode: DashboardCards.normalizeWeatherIconCode(root.weather && root.weather.icon)
    readonly property string normalizedWindSpeed: {
        var wind = root.weather && root.weather.wind ? root.weather.wind : null
        var speed = wind && wind.speed ? wind.speed.m_s : null
        return DashboardCards.normalizeWeatherWindSpeed(speed)
    }
    readonly property string normalizedPressure: {
        var pressure = root.weather && root.weather.pressure ? root.weather.pressure.mm_hg_atm : null
        return DashboardCards.normalizeWeatherPressure(pressure)
    }
    readonly property string normalizedAirTemperature: {
        var temperature = root.weather && root.weather.temperature ? root.weather.temperature.air : null
        var value = temperature ? temperature.C : null
        return DashboardCards.normalizeWeatherTemperature(value)
    }
    readonly property string normalizedComfortTemperature: {
        var temperature = root.weather && root.weather.temperature ? root.weather.temperature.comfort : null
        var value = temperature ? temperature.C : null
        return DashboardCards.normalizeWeatherTemperature(value)
    }
    signal settingsRequested()

    // Weather Now uses user-configurable absolute coordinates. Keep that layout
    // intact at its 315x80 reference size, but fit the complete composition into
    // smaller surfaces as one unit instead of rewriting saved coordinate values.
    readonly property real contentScale: Math.max(0.01, Math.min(1,
        Number(root.width) / 315,
        Number(root.height) / 80))

    function windDirectionKey(scale) {
        const n = DashboardCards.normalizeWeatherWindScale(scale)
        switch (n) {
        case 1: return "N"
        case 2: return "NE"
        case 3: return "E"
        case 4: return "SE"
        case 5: return "S"
        case 6: return "SW"
        case 7: return "W"
        case 8: return "NW"
        case 0: return "Calm"
        default: return ""
        }
    }

    function windIcon(scale) {
        const key = windDirectionKey(scale)
        return key !== "" ? (Config["weatherWind" + key + "Icon"] || "") : ""
    }

    function windFont(scale) {
        const key = windDirectionKey(scale)
        return key !== "" ? (Config["weatherWind" + key + "Font"] || Config.font) : Config.font
    }

    function textAlignment(value) {
        if (value === "left") return Text.AlignLeft
        if (value === "right") return Text.AlignRight
        return Text.AlignHCenter
    }

    // StyledText occupies the configured speed column, which is often wider
    // than the actual number. Resolve the visible text's left edge according
    // to its alignment before placing the adjacent wind-direction glyph.
    function windSpeedTextLeft(containerX, containerWidth, contentWidth, alignment) {
        var available = Math.max(0, Number(containerWidth) || 0)
        var rendered = Math.max(0, Math.min(available, Number(contentWidth) || 0))
        var free = Math.max(0, available - rendered)
        if (alignment === "right") return Number(containerX) + free
        if (alignment === "center") return Number(containerX) + free / 2
        return Number(containerX)
    }

    // X is an intuitive horizontal offset: increasing it moves the arrow
    // towards the speed. Keep a two-pixel safety gap so the glyph never joins
    // the first digit; profile values above the safe limit are normalized.
    function windArrowX(textLeft, arrowWidth, offsetX) {
        var measuredArrowWidth = Math.max(0, Number(arrowWidth) || 0)
        var offset = Number(offsetX)
        if (!isFinite(offset)) offset = 2
        var requested = Number(textLeft) - measuredArrowWidth - 4 + offset
        var maximum = Number(textLeft) - measuredArrowWidth - 2
        return Math.min(requested, maximum)
    }

    function blockOffset(blockWidth, itemWidth, alignment) {
        var freeSpace = Math.max(0, Number(blockWidth) - Number(itemWidth))
        if (alignment === "right") return freeSpace
        if (alignment === "center") return freeSpace / 2
        return 0
    }

    Item {
        id: weatherContent
        width: 315
        height: root.height
        scale: root.contentScale
        transformOrigin: Item.TopLeft
        x: root.widePresentation ? Math.max(0, (root.width - width * scale) / 2) : 0
        y: Math.max(0, (root.height - height * scale) / 2)

        Item {
            x: Config.weatherIconPlacement === "left" ? Config.weatherMiddleBlockWidth : 0
            y: 0
            width: Config.weatherTempColumnWidth
            height: parent.height

            Primitives.StyledText {
                       styleId: "weatherNowTemperatureFont"
                x: Config.weatherTempX + Config.weatherTempOffsetX
                // Keep the configured position while the comfort row is present.
                // When it collapses (disabled, unavailable, or equal to air temperature),
                // move the air temperature toward the visual center of the module.
                // A small upward optical correction compensates for the font's visual
                // bounds sitting lower than the Text item's 55 px layout box.
                // Reading morph progress keeps the movement in sync with the comfort row.
                y: Config.weatherTempOffsetY + Math.max(0, (root.height - height) / 2 - 6) * (1 - weatherComfortMorph.normalizedProgress)
                width: Math.max(1, Config.weatherTempColumnWidth - Config.weatherTempX - Config.weatherTempOffsetX)
                height: 55
                text: root.normalizedAirTemperature
                visible: root.normalizedAirTemperature !== ""
                color: String(Config.weatherNowTemperatureColor || "").trim() !== "" ? Config.weatherNowTemperatureColor : Config.currentWeather
                font.family: Config.weatherNowTemperatureFont || Config.weatherFont || Config.ledFont
                font.pixelSize: Config.uiFontSize(Config.weatherTempFontSize)
                lineHeight: 55
                lineHeightMode: Text.FixedHeight
                verticalAlignment: Text.AlignTop
                horizontalAlignment: root.textAlignment(Config.weatherLeftBlockAlignment)
            }

            Primitives.MorphGeometry {
                id: weatherComfortMorph
                clip: true
                visible: weatherComfortLabel.shouldShow || normalizedProgress > 0.001
                fromGeometry: Qt.rect(
                    Config.weatherTempX + Config.weatherComfortOffsetX,
                    Config.weatherComfortY + Config.weatherComfortOffsetY,
                    Math.max(1, Config.weatherTempColumnWidth - Config.weatherTempX - Config.weatherTempOffsetX),
                    0)
                toGeometry: Qt.rect(
                    Config.weatherTempX + Config.weatherComfortOffsetX,
                    Config.weatherComfortY + Config.weatherComfortOffsetY,
                    Math.max(1, Config.weatherTempColumnWidth - Config.weatherTempX - Config.weatherTempOffsetX),
                    Config.weatherComfortHeight)
                progress: weatherComfortLabel.shouldShow ? 1 : 0
                animationDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")
                animationProfile: Config.animationWeatherMorphProfile
                animationPhase: weatherComfortLabel.shouldShow ? "enter" : "exit"
                animationEasing: Config.animationEasingType(Config.animationWeatherMorphProfile, weatherComfortLabel.shouldShow ? "enter" : "exit")

                Item {
                    id: weatherComfortLabel
                    anchors.fill: parent
                    property string comfortValue: {
                        var comfort = root.normalizedComfortTemperature
                        if (comfort === "") return ""
                        var air = root.normalizedAirTemperature
                        if (air === "") return comfort
                        return Number(comfort.replace(",", ".")) !== Number(air.replace(",", "."))
                                ? comfort : ""
                    }
                    readonly property bool shouldShow: Config.weatherShowComfort && comfortValue !== ""
                    // QtQuick Text.Outline exposes a color but not a stroke width. Build a
                    // smoother outline from evenly spaced fractional offsets behind the fill.
                    // One UI step maps to a 0.5 px radius (about a 1 px total stroke), rather
                    // than a full 1 px radius which made the thinnest setting look too heavy.
                    property var outlineOffsets: {
                        var offsets = []
                        var thickness = Math.max(0, Math.min(4, Math.round(Number(Config.weatherComfortOutlineWidth) || 0)))
                        if (thickness <= 0)
                            return offsets
                        var radius = thickness * 0.5
                        var sampleCount = 8
                        for (var i = 0; i < sampleCount; ++i) {
                            var angle = (Math.PI * 2 * i) / sampleCount
                            offsets.push({ x: Math.cos(angle) * radius, y: Math.sin(angle) * radius })
                        }
                        return offsets
                    }

                    Repeater {
                        model: (Config.textStyleOutlineSettings || ({})).weatherNowComfortFont ? [] : weatherComfortLabel.outlineOffsets
                        delegate: Text {
                            z: -1
                            x: modelData.x
                            y: modelData.y
                            width: weatherComfortLabel.width
                            height: weatherComfortLabel.height
                            text: weatherComfortLabel.comfortValue
                            color: Config.weatherComfortOutlineColor
                            font.family: Config.weatherNowComfortFont || Config.weatherFont || Config.ledFont
                            font.pixelSize: Config.uiFontSize(Config.weatherComfortFontSize)
                            lineHeight: Config.weatherComfortHeight
                            lineHeightMode: Text.FixedHeight
                            verticalAlignment: Text.AlignTop
                            horizontalAlignment: root.textAlignment(Config.weatherLeftBlockAlignment)
                        }
                    }

                    Primitives.StyledText {
                       styleId: "weatherNowComfortFont"
                        z: 1
                        anchors.fill: parent
                        text: weatherComfortLabel.comfortValue
                        color: String(Config.weatherNowComfortColor || "").trim() !== "" ? Config.weatherNowComfortColor : Config.textMuted
                        font.family: Config.weatherNowComfortFont || Config.weatherFont || Config.ledFont
                        font.pixelSize: Config.uiFontSize(Config.weatherComfortFontSize)
                        lineHeight: Config.weatherComfortHeight
                        lineHeightMode: Text.FixedHeight
                        verticalAlignment: Text.AlignTop
                        horizontalAlignment: root.textAlignment(Config.weatherLeftBlockAlignment)
                    }
                }
            }
        }

        Primitives.MorphGeometry {
            id: weatherIconMorph
            fromGeometry: Qt.rect(
                Config.weatherIconPlacement === "left"
                    ? root.blockOffset(Config.weatherMiddleBlockWidth, Config.weatherIconSize, Config.weatherMiddleBlockAlignment)
                    : Config.weatherIconX + root.blockOffset(Config.weatherMiddleBlockWidth, Config.weatherIconSize, Config.weatherMiddleBlockAlignment),
                Config.weatherIconY,
                Config.weatherIconSize,
                Config.weatherIconSize)
            toGeometry: Qt.rect(
                Config.weatherIconPlacement === "left"
                    ? root.blockOffset(Config.weatherMiddleBlockWidth, Config.weatherIconSize, Config.weatherMiddleBlockAlignment)
                    : Config.weatherIconX + root.blockOffset(Config.weatherMiddleBlockWidth, Config.weatherIconSize, Config.weatherMiddleBlockAlignment),
                Config.weatherIconY,
                Config.weatherIconSize,
                Config.weatherIconSize)
            progress: root.hasData && root.normalizedIconCode !== "" && Config.weatherIconPlacement !== "off" ? 1 : 0
            visible: (root.hasData && root.normalizedIconCode !== "" && Config.weatherIconPlacement !== "off") || normalizedProgress > 0.001
            animationDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")
            animationProfile: Config.animationWeatherMorphProfile
            animationPhase: root.hasData && root.normalizedIconCode !== "" && Config.weatherIconPlacement !== "off" ? "enter" : "exit"
            animationEasing: Config.animationEasingType(Config.animationWeatherMorphProfile, root.hasData && root.normalizedIconCode !== "" && Config.weatherIconPlacement !== "off" ? "enter" : "exit")

            Item {
                anchors.fill: parent
                opacity: weatherIconMorph.normalizedProgress
                scale: 0.96 + 0.04 * weatherIconMorph.normalizedProgress
                transformOrigin: Item.Center

                WeatherIcon {
                    anchors.fill: parent
                    iconCode: root.normalizedIconCode
                    weatherDescription: String(root.weather && root.weather.description
                                               ? root.weather.description.full || "" : "")
                }
            }
        }

        WeatherAttributionLink {
            available: root.hasData && String(root.weather && root.weather.source || "") === "Open-Meteo"
            x: Math.max(0, root.width - width - 2)
            y: 1
            z: 4
        }

        Primitives.MorphGeometry {
            id: weatherWindMorph
            fromGeometry: Qt.rect(Config.weatherWindColumnX, Config.weatherWindColumnY, Config.weatherWindColumnWidth, root.height)
            toGeometry: Qt.rect(Config.weatherWindColumnX, Config.weatherWindColumnY, Config.weatherWindColumnWidth, root.height)
            progress: root.hasData ? 1 : 0
            visible: root.hasData || normalizedProgress > 0.001
            animationDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")
            animationProfile: Config.animationWeatherMorphProfile
            animationPhase: root.hasData ? "enter" : "exit"
            animationEasing: Config.animationEasingType(Config.animationWeatherMorphProfile, root.hasData ? "enter" : "exit")

            Item {
                anchors.fill: parent
                opacity: weatherWindMorph.normalizedProgress
                scale: 0.96 + 0.04 * weatherWindMorph.normalizedProgress
                transformOrigin: Item.Center

                Item {
                    x: 0
                    y: 0
                    width: Config.weatherWindColumnWidth
                    height: 40

                    Text {
                        id: windArrow
                        // Anchor to the actual rendered number, not the left
                        // edge of its fixed-width StyledText column. This keeps
                        // the arrow close to right/center-aligned speed text.
                        // The X setting moves it right intuitively, with a
                        // two-pixel guard against overlapping the first digit.
                        x: root.windArrowX(
                            root.windSpeedTextLeft(windSpeed.x, windSpeed.width, windSpeed.contentWidth, Config.weatherRightBlockAlignment),
                            width,
                            Config.weatherArrowOffsetX)
                        y: Config.weatherArrowYOffset
                        text: root.windIcon(root.weather.wind?.direction?.scale_8)
                        visible: root.windDirectionKey(root.weather.wind?.direction?.scale_8) !== "" && Config.weatherArrowEnabled
                        color: String(Config.weatherArrowColor || "").trim() !== "" ? Config.weatherArrowColor : Config.text
                        font.family: root.windFont(root.weather.wind?.direction?.scale_8)
                        font.pixelSize: Config.uiFontSize(Config.weatherArrowSize)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    Primitives.StyledText {
                       styleId: "weatherNowWindSpeedFont"
                        id: windSpeed
                        x: Config.weatherWindSpeedX
                        y: Config.weatherWindSpeedY
                        width: Config.weatherWindSpeedWidth
                        height: 25
                        text: root.normalizedWindSpeed
                        visible: root.normalizedWindSpeed !== ""
                        color: String(Config.weatherNowWindSpeedColor || "").trim() !== "" ? Config.weatherNowWindSpeedColor : Config.text
                        font.family: Config.weatherNowWindSpeedFont || Config.weatherFont || Config.ledFont
                        font.pixelSize: Config.uiFontSize(Config.weatherWindSpeedFontSize)
                        horizontalAlignment: root.textAlignment(Config.weatherRightBlockAlignment)
                        verticalAlignment: Text.AlignTop
                    }

                    Primitives.StyledText {
                       styleId: "weatherNowWindUnitFont"
                        x: Config.weatherWindUnitX
                        y: Config.weatherWindUnitY
                        width: Config.weatherWindUnitWidth
                        height: 18
                        text: "м/с"
                        visible: root.normalizedWindSpeed !== ""
                        color: String(Config.weatherNowWindUnitColor || "").trim() !== "" ? Config.weatherNowWindUnitColor : Config.text
                        font.family: Config.weatherNowWindUnitFont || Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Config.weatherWindUnitFontSize)
                        horizontalAlignment: root.textAlignment(Config.weatherRightBlockAlignment)
                        verticalAlignment: Text.AlignTop
                    }
                }

                Item {
                    x: 0
                    y: Config.weatherPressureY
                    width: Config.weatherWindColumnWidth
                    height: 25

                    Primitives.StyledText {
                       styleId: "weatherNowPressureFont"
                        x: Config.weatherPressureX
                        y: Config.weatherNowPressureTextY
                        width: Config.weatherPressureValueWidth
                        height: 20
                        text: root.normalizedPressure
                        visible: root.normalizedPressure !== ""
                        color: String(Config.weatherNowPressureColor || "").trim() !== "" ? Config.weatherNowPressureColor : Config.text
                        font.family: Config.weatherNowPressureFont || Config.weatherFont || Config.ledFont
                        font.pixelSize: Config.uiFontSize(Config.weatherPressureFontSize)
                        horizontalAlignment: root.textAlignment(Config.weatherRightBlockAlignment)
                        verticalAlignment: Text.AlignTop
                    }

                    Primitives.StyledText {
                       styleId: "weatherNowPressureUnitFont"
                        x: Config.weatherPressureUnitX
                        y: Config.weatherPressureUnitY
                        width: Math.max(1, Config.weatherWindColumnWidth - Config.weatherPressureUnitX)
                        height: 12
                        text: "MM.PT.CT"
                        visible: root.normalizedPressure !== ""
                        color: String(Config.weatherNowPressureUnitColor || "").trim() !== "" ? Config.weatherNowPressureUnitColor : Config.text
                        font.family: Config.weatherNowPressureUnitFont || Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(Config.weatherPressureUnitFontSize)
                        horizontalAlignment: root.textAlignment(Config.weatherRightBlockAlignment)
                        verticalAlignment: Text.AlignTop
                    }
                }

                Primitives.StyledText {
                       styleId: "weatherNowDescriptionFont"
                    x: Config.weatherDescriptionX
                    y: Config.weatherDescriptionY
                    width: Config.weatherDescriptionWidth
                    height: Config.weatherDescriptionHeight
                    text: root.weather.description?.full ?? ""
                    color: String(Config.weatherNowDescriptionColor || "").trim() !== "" ? Config.weatherNowDescriptionColor : Config.text
                    horizontalAlignment: root.textAlignment(Config.weatherRightBlockAlignment)
                    verticalAlignment: Text.AlignTop
                    font.family: Config.weatherNowDescriptionFont || Config.weatherFont || Config.ledFont
                    font.pixelSize: Config.uiFontSize(Config.weatherDescriptionFontSize)
                    wrapMode: Text.NoWrap
                    elide: Text.ElideNone
                    clip: false
                }
            }
        }

    }

    WeatherPlaceholder {
        active: !root.hasData
        message: root.statusMessage
        weatherService: root.weatherService
        onSettingsRequested: root.settingsRequested()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        propagateComposedEvents: true
        onClicked: function(mouse) {
            var button = mouse.button === Qt.LeftButton ? "left" : mouse.button === Qt.MiddleButton ? "middle" : "right"
            var action = MouseActions.actionForButton(button, Config.weatherMouseLeftAction, Config.weatherMouseMiddleAction, Config.weatherMouseRightAction)
            if (action === "manual_refresh" && root.weatherService)
                root.weatherService.manualRefresh()
            else if (action === "none")
                mouse.accepted = false
        }
    }
}
