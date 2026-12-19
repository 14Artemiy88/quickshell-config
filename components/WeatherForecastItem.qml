import QtQuick
import "primitives" as Primitives
import ".."
import "../js/dashboard/DashboardCards.js" as DashboardCards

Item {
    id: root
    property var entry: ({})
    property bool hourly: true
    property var days: ["", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
    property string presentationMode: "regular"
    // Regular remains the exact legacy layout. Compact and wide modes respond
    // to the actual per-slot width, so a high saved forecast count cannot force
    // oversized content into a narrow column.
    readonly property real referenceSlotWidth: root.hourly ? 67 : 81
    readonly property real presentationScale: {
        if (root.presentationMode === "regular") return 1.0
        const widthScale = root.width / root.referenceSlotWidth
        const maximum = root.presentationMode === "wide" ? 1.2 : 1.0
        return Math.max(0.45, Math.min(maximum, widthScale))
    }
    readonly property bool hasHighTemperature: root.highText(root.entry) !== ""
    readonly property bool hasLowTemperature: !root.hourly && root.lowText(root.entry) !== ""
    // Keep text offsets responsive: compact slots scale, rather than discard,
    // the user's X adjustment.
    readonly property int effectiveHighTemperatureX: Math.round(Config.weatherDailyHighTempX * root.presentationScale)
    readonly property int effectiveLowTemperatureX: Math.round(Config.weatherDailyLowTempX * root.presentationScale)
    readonly property string iconCode: DashboardCards.normalizeWeatherIconCode(root.entry && root.entry.icon)
    // Forecast icons use one square size setting for the shared monochrome SVG
    // component. There is deliberately no separate height setting: the old
    // binding referenced nonexistent weatherHourly/DailyIconHeight properties,
    // which collapsed the icon box and forced fallback glyphs to their minimum.
    readonly property int forecastIconSize: Math.max(16, Math.round(root.hourly ? Config.weatherHourlyIconWidth : Config.weatherDailyIconWidth))
    readonly property int forecastMorphDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")

    Primitives.StyledText {
                       styleId: root.hourly ? "weatherHourlyDayFont" : "weatherDailyDayFont"
        x: Math.round((root.hourly ? Config.weatherHourlyDayX : Config.weatherDailyDayX) * root.presentationScale)
        y: root.hourly ? Config.weatherHourlyDayY : Config.weatherDailyDayY
        width: parent.width
        height: implicitHeight
        text: root.dayText(root.entry)
        color: {
            const override = String((root.hourly ? Config.weatherHourlyDayColor : Config.weatherDailyDayColor) || "").trim()
            return override !== "" ? override : Config.tempZero
        }
        font.family: (root.hourly ? Config.weatherHourlyDayFont : Config.weatherDailyDayFont) || Config.font
        font.pixelSize: Config.uiFontSize(Math.max(6, Math.round((root.hourly ? Config.weatherHourlyDayFontSize : Config.weatherDailyDayFontSize) * root.presentationScale)))
        elide: root.presentationMode === "compact" ? Text.ElideRight : Text.ElideNone
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    // Keep the shared SVG mask/effect component outside MorphGeometry. The
    // parent forecast item owns its placement and square dimensions directly.
    WeatherIcon {
        x: (root.width - root.forecastIconSize) / 2
        y: root.hourly ? Config.weatherHourlyIconY : Config.weatherDailyIconY
        width: root.forecastIconSize
        height: root.forecastIconSize
        scale: root.presentationScale
        iconCode: root.iconCode
        weatherDescription: String(root.entry && root.entry.description
                                   ? root.entry.description.full || "" : "")
    }

    Primitives.MorphGeometry {
        id: forecastHighTemperatureMorph
        fromGeometry: Qt.rect(
            root.hourly ? Math.round(Config.weatherHourlyTempX * root.presentationScale) : root.effectiveHighTemperatureX,
            root.hourly ? Config.weatherHourlyTempY : Config.weatherDailyHighTempY,
            parent.width,
            root.hourly ? Config.weatherHourlyTempHeight : Config.weatherDailyHighTempHeight)
        toGeometry: fromGeometry
        progress: root.hasHighTemperature ? 1 : 0
        visible: root.hasHighTemperature || normalizedProgress > 0.001
        animationDuration: root.forecastMorphDuration
        animationProfile: Config.animationWeatherMorphProfile
        animationPhase: root.hasHighTemperature ? "enter" : "exit"
        animationEasing: Config.animationEasingType(Config.animationWeatherMorphProfile, root.hasHighTemperature ? "enter" : "exit")

        Primitives.StyledText {
                       styleId: root.hourly ? "weatherHourlyTempFont" : "weatherDailyHighTempFont"
            anchors.fill: parent
            text: root.highText(root.entry)
            color: {
                const override = String((root.hourly ? Config.weatherHourlyTempColor : Config.weatherDailyHighTempColor) || "").trim()
                return override !== "" ? override : root.tempColor(root.highNumber(root.entry))
            }
            font.family: (root.hourly ? Config.weatherHourlyTempFont : Config.weatherDailyHighTempFont) || Config.font
            font.pixelSize: root.hourly
                ? Config.uiFontSize(Math.max(6, Math.round(Config.weatherHourlyTempFontSize * root.presentationScale)))
                : Config.uiFontSize(Math.max(6, Math.round(Config.weatherDailyHighTempFontSize * root.presentationScale)))
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: forecastHighTemperatureMorph.normalizedProgress
            scale: 0.96 + 0.04 * forecastHighTemperatureMorph.normalizedProgress
            transformOrigin: Item.Center
        }
    }

    Primitives.MorphGeometry {
        id: forecastLowTemperatureMorph
        fromGeometry: Qt.rect(root.effectiveLowTemperatureX, Config.weatherDailyLowTempY, parent.width, Config.weatherDailyLowTempHeight)
        toGeometry: fromGeometry
        progress: root.hasLowTemperature ? 1 : 0
        visible: root.hasLowTemperature || normalizedProgress > 0.001
        animationDuration: root.forecastMorphDuration
        animationProfile: Config.animationWeatherMorphProfile
        animationPhase: root.hasLowTemperature ? "enter" : "exit"
        animationEasing: Config.animationEasingType(Config.animationWeatherMorphProfile, root.hasLowTemperature ? "enter" : "exit")

        Primitives.StyledText {
                       styleId: "weatherDailyLowTempFont"
            anchors.fill: parent
            text: root.lowText(root.entry)
            color: String(Config.weatherDailyLowTempColor || "").trim() !== ""
                ? Config.weatherDailyLowTempColor : root.tempColor(root.lowNumber(root.entry))
            font.family: Config.weatherDailyLowTempFont || Config.font
            font.pixelSize: Config.uiFontSize(Math.max(6, Math.round(Config.weatherDailyLowTempFontSize * root.presentationScale)))
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: forecastLowTemperatureMorph.normalizedProgress
            scale: 0.96 + 0.04 * forecastLowTemperatureMorph.normalizedProgress
            transformOrigin: Item.Center
        }
    }

    function dayText(e) {
        const timestamp = DashboardCards.normalizeWeatherUnixTimestamp(e && e.date ? e.date.unix : null)
        if (!Number.isFinite(timestamp)) return ""

        const d = new Date(timestamp * 1000)
        if (!Number.isFinite(d.getTime())) return ""
        if (hourly) return Qt.formatTime(d, "HH:mm")
        const day = d.getDate()
        const js = d.getDay()
        const mondayIndex = js === 0 ? 7 : js
        return day + " " + days[mondayIndex] + "."
    }

    function normalizedTemperatureNumber(value) {
        const normalized = DashboardCards.normalizeWeatherTemperature(value)
        return normalized !== "" ? Number(normalized.replace(",", ".")) : NaN
    }

    function highNumber(e) {
        const value = hourly ? e.temperature?.air?.C : e.temperature?.air?.max?.C
        return normalizedTemperatureNumber(value)
    }

    function lowNumber(e) {
        return normalizedTemperatureNumber(e.temperature?.air?.min?.C)
    }

    function highText(e) {
        const n = highNumber(e)
        return Number.isFinite(n) ? ((n >= 30 ? "󰈸 " : "") + n + "°") : ""
    }

    function lowText(e) {
        const n = lowNumber(e)
        return Number.isFinite(n) ? n + "°" : ""
    }

    function tempColor(t) {
        if (t >= 30) return Config.tempHot
        if (t >= 20) return Config.tempWarm
        if (t >= 10) return Config.tempMild
        if (t > 0) return Config.tempCool
        if (t === 0) return Config.tempZero
        if (t > -10) return Config.tempCold
        if (t > -20) return Config.tempVeryCold
        if (t > -30) return Config.tempFreezing
        return Config.tempZero
    }
}
