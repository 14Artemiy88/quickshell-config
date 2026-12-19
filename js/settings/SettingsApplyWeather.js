.pragma library

function apply(Config, o) {
        if (o.weatherProvider !== undefined) {
            var weatherProvider = String(o.weatherProvider || "").trim().toLowerCase()
            Config.weatherProvider = ["gismeteo", "openmeteo", "auto"].indexOf(weatherProvider) >= 0
                ? weatherProvider : "gismeteo"
        } else if (typeof o.weatherFallbackEnabled === "boolean") {
            // Compatibility with early, unpublished fallback profiles.
            Config.weatherProvider = o.weatherFallbackEnabled ? "auto" : "gismeteo"
        }
        var fallbackLatitude = Number(o.weatherFallbackLatitude)
        if (o.weatherFallbackLatitude !== undefined && isFinite(fallbackLatitude))
            Config.weatherFallbackLatitude = Math.round(Math.max(-90, Math.min(90, fallbackLatitude)) * 100000) / 100000
        var fallbackLongitude = Number(o.weatherFallbackLongitude)
        if (o.weatherFallbackLongitude !== undefined && isFinite(fallbackLongitude))
            Config.weatherFallbackLongitude = Math.round(Math.max(-180, Math.min(180, fallbackLongitude)) * 100000) / 100000

        if (o.weatherFont !== undefined) {
            Config.weatherFont = typeof o.weatherFont === "string"
                ? o.weatherFont.replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
        }

        var weatherPlaceholderRoles = ["weatherPlaceholderMessage", "weatherPlaceholderButton"]
        for (var wpr = 0; wpr < weatherPlaceholderRoles.length; ++wpr) {
            var placeholderRole = weatherPlaceholderRoles[wpr]
            var placeholderFontKey = placeholderRole + "Font"
            var placeholderColorKey = placeholderRole + "Color"
            if (o[placeholderFontKey] !== undefined) {
                Config[placeholderFontKey] = typeof o[placeholderFontKey] === "string"
                    ? o[placeholderFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
            }
            if (o[placeholderColorKey] !== undefined) {
                var placeholderColor = String(o[placeholderColorKey] === null ? "" : o[placeholderColorKey]).trim()
                if (placeholderColor === "" || /^#[0-9a-fA-F]{6}$/.test(placeholderColor)) Config[placeholderColorKey] = placeholderColor
            }
        }

        if (o.weatherIconColor !== undefined) {
            var weatherIconColor = String(o.weatherIconColor === null ? "" : o.weatherIconColor).trim()
            if (weatherIconColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(weatherIconColor))
                Config.weatherIconColor = weatherIconColor
        }

        var weatherTextRoles = ["Temperature", "Comfort", "WindSpeed", "WindUnit", "Pressure", "PressureUnit", "Description"]
        for (var wt = 0; wt < weatherTextRoles.length; ++wt) {
            var weatherRole = weatherTextRoles[wt]
            var weatherFontKey = "weatherNow" + weatherRole + "Font"
            var weatherColorKey = "weatherNow" + weatherRole + "Color"
            if (o[weatherFontKey] !== undefined) {
                Config[weatherFontKey] = typeof o[weatherFontKey] === "string"
                    ? o[weatherFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
            }
            if (o[weatherColorKey] !== undefined) {
                var weatherRoleColor = String(o[weatherColorKey] === null ? "" : o[weatherColorKey]).trim()
                if (weatherRoleColor === "" || /^#[0-9a-fA-F]{6}$/.test(weatherRoleColor))
                    Config[weatherColorKey] = weatherRoleColor
            }
        }

        // Hourly/daily forecast text roles use independent font/color overrides.
        // Empty font/color values preserve the system font and semantic weather colors.
        var weatherForecastTextRoles = ["weatherHourlyDay", "weatherHourlyTemp", "weatherDailyDay", "weatherDailyHighTemp", "weatherDailyLowTemp"]
        for (var wfr = 0; wfr < weatherForecastTextRoles.length; ++wfr) {
            var forecastRole = weatherForecastTextRoles[wfr]
            var forecastFontKey = forecastRole + "Font"
            var forecastColorKey = forecastRole + "Color"
            if (o[forecastFontKey] !== undefined) {
                Config[forecastFontKey] = typeof o[forecastFontKey] === "string"
                    ? o[forecastFontKey].replace(/[\r\n\t]/g, " ").trim().slice(0, 128) : ""
            }
            if (o[forecastColorKey] !== undefined) {
                var forecastColor = String(o[forecastColorKey] === null ? "" : o[forecastColorKey]).trim()
                if (forecastColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(forecastColor))
                    Config[forecastColorKey] = forecastColor
            }
        }

        if (o.weatherArrowColor !== undefined) {
            var weatherArrowColor = String(o.weatherArrowColor === null ? "" : o.weatherArrowColor).trim()
            if (weatherArrowColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(weatherArrowColor))
                Config.weatherArrowColor = weatherArrowColor
        }
        if (o.weatherArrowEnabled !== undefined)
            Config.weatherArrowEnabled = o.weatherArrowEnabled === true

        // Weather tuning
        var weatherNumberFields = [
            ["weatherIconSize", 16, 128], ["weatherArrowSize", 8, 64],
            ["weatherArrowYOffset", -40, 40], ["weatherArrowOffsetX", -40, 2],
            ["weatherHourlyCount", 1, 12], ["weatherDailyCount", 1, 4],
            ["weatherIconX", 0, 500], ["weatherIconY", -100, 100],
            ["weatherWindColumnX", 0, 500], ["weatherWindColumnY", -100, 100], ["weatherWindSpeedFontSize", 8, 64],
            ["weatherWindUnitFontSize", 6, 48], ["weatherPressureX", -100, 300], ["weatherPressureY", 0, 100],
            ["weatherDescriptionX", -300, 300], ["weatherDescriptionY", 0, 120], ["weatherDescriptionWidth", 20, 400], ["weatherDescriptionFontSize", 6, 48],
            ["weatherTempFontSize", 12, 96], ["weatherComfortFontSize", 8, 72], ["weatherComfortOutlineWidth", 0, 4],
            ["weatherTempColumnWidth", 40, 200], ["weatherMiddleBlockWidth", 16, 180], ["weatherTempX", 0, 200], ["weatherTempWidth", 20, 200],
            ["weatherTempOffsetX", -100, 100], ["weatherTempOffsetY", -100, 100],
            ["weatherComfortY", -20, 100], ["weatherComfortOffsetX", -100, 100], ["weatherComfortOffsetY", -100, 100], ["weatherComfortHeight", 10, 100], ["weatherWindColumnWidth", 60, 300],
            ["weatherWindArrowWidth", 8, 50], ["weatherWindArrowHeight", 15, 80],
            ["weatherWindSpeedX", 0, 250], ["weatherWindSpeedY", -20, 80], ["weatherWindSpeedWidth", 20, 150],
            ["weatherWindUnitX", 0, 300], ["weatherWindUnitY", -20, 80], ["weatherWindUnitWidth", 10, 120],
            ["weatherPressureValueWidth", 20, 180], ["weatherPressureFontSize", 8, 48],
            ["weatherNowPressureTextY", -100, 100],
            ["weatherPressureUnitX", 0, 300], ["weatherPressureUnitY", -20, 80], ["weatherPressureUnitFontSize", 6, 30],
            ["weatherDescriptionHeight", 8, 40],
            ["weatherPlaceholderMessageFontSize", 6, 32], ["weatherPlaceholderMessageX", -100, 100], ["weatherPlaceholderMessageY", -100, 100],
            ["weatherPlaceholderButtonFontSize", 6, 32], ["weatherPlaceholderButtonX", -100, 100], ["weatherPlaceholderButtonY", -100, 100],
            ["weatherHourlyTopPadding", 0, 40], ["weatherHourlyDayX", -100, 100], ["weatherHourlyDayY", 0, 120], ["weatherHourlyDayFontSize", 6, 32],
            ["weatherHourlyIconWidth", 16, 90], ["weatherHourlyIconY", 0, 120],
            ["weatherHourlyTempX", -100, 100], ["weatherHourlyTempY", 0, 150], ["weatherHourlyTempHeight", 10, 50], ["weatherHourlyTempFontSize", 6, 32],
            ["weatherDailyTopPadding", 0, 40], ["weatherDailyDayX", -100, 100], ["weatherDailyDayY", 0, 120], ["weatherDailyDayFontSize", 6, 32],
            ["weatherDailyIconWidth", 16, 90], ["weatherDailyIconY", 0, 120],
            ["weatherDailyHighTempX", -100, 100], ["weatherDailyHighTempY", 0, 150], ["weatherDailyHighTempFontSize", 6, 32],
            ["weatherDailyLowTempX", -100, 100], ["weatherDailyLowTempY", 0, 180], ["weatherDailyLowTempFontSize", 6, 32]
        ]
        for (var wf = 0; wf < weatherNumberFields.length; ++wf) {
            var wname = weatherNumberFields[wf][0]
            if (o[wname] !== undefined) {
                var wv = Number(o[wname])
                if (isFinite(wv)) Config[wname] = Math.max(weatherNumberFields[wf][1], Math.min(weatherNumberFields[wf][2], Math.round(wv)))
            }
        }

        // Backward-compatible migration from the old shared hourly/daily list geometry.
        var weatherListMigration = [
            ["weatherHourlyTopPadding", "weatherListTopPadding"], ["weatherHourlyDayY", "weatherListDayY"], ["weatherDailyTopPadding", "weatherListTopPadding"], ["weatherDailyDayY", "weatherListDayY"],
            ["weatherHourlyDayFontSize", "weatherListDayFontSize"], ["weatherDailyDayFontSize", "weatherListDayFontSize"],
            ["weatherHourlyIconWidth", "weatherListIconWidth"], ["weatherDailyIconWidth", "weatherListIconWidth"],
            ["weatherHourlyIconY", "weatherListIconY"], ["weatherDailyIconY", "weatherListIconY"],
            ["weatherHourlyTempY", "weatherListHourlyTempY"], ["weatherDailyHighTempY", "weatherListDailyTempY"],
            ["weatherHourlyTempFontSize", "weatherListHourlyTempFontSize"], ["weatherDailyHighTempFontSize", "weatherListDailyTempFontSize"],
            ["weatherDailyLowTempY", "weatherListLowTempY"], ["weatherDailyLowTempFontSize", "weatherListLowTempFontSize"]
        ]
        for (var wm = 0; wm < weatherListMigration.length; ++wm) {
            var target = weatherListMigration[wm][0], legacy = weatherListMigration[wm][1]
            if (o[target] === undefined && o[legacy] !== undefined) {
                var mv = Number(o[legacy])
                if (isFinite(mv)) Config[target] = Math.round(mv)
            }
        }
        if (o.weatherWindIcon !== undefined) Config.weatherWindIcon = String(o.weatherWindIcon)
        // Direction-specific glyphs and font families; legacy weatherWindIcon remains readable.
        var weatherWindDirectionKeys = ["Calm", "N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        for (var wi = 0; wi < weatherWindDirectionKeys.length; ++wi) {
            var weatherWindDirectionKey = weatherWindDirectionKeys[wi]
            var weatherWindIconKey = "weatherWind" + weatherWindDirectionKey + "Icon"
            var weatherWindFontKey = "weatherWind" + weatherWindDirectionKey + "Font"
            if (o[weatherWindIconKey] !== undefined) Config[weatherWindIconKey] = String(o[weatherWindIconKey]).slice(0, 16)
            if (o[weatherWindFontKey] !== undefined) Config[weatherWindFontKey] = String(o[weatherWindFontKey]).trim().slice(0, 128)
        }
        if (o.weatherComfortOutlineColor !== undefined) {
            var comfortOutlineColor = String(o.weatherComfortOutlineColor).trim()
            if (/^#[0-9a-fA-F]{6}$/.test(comfortOutlineColor))
                Config.weatherComfortOutlineColor = comfortOutlineColor
        }
        var weatherAlignments = ["left", "center", "right"]
        var weatherAlignmentKeys = ["weatherLeftBlockAlignment", "weatherMiddleBlockAlignment", "weatherRightBlockAlignment"]
        for (var wa = 0; wa < weatherAlignmentKeys.length; ++wa) {
            var alignmentKey = weatherAlignmentKeys[wa]
            if (o[alignmentKey] !== undefined) {
                var alignmentValue = String(o[alignmentKey])
                Config[alignmentKey] = weatherAlignments.indexOf(alignmentValue) >= 0 ? alignmentValue : "center"
            }
        }
        if (o.weatherIconPlacement !== undefined) {
            var iconPlacement = String(o.weatherIconPlacement)
            Config.weatherIconPlacement = ["left", "center", "off"].indexOf(iconPlacement) >= 0 ? iconPlacement : "center"
        }
        if (o.weatherShowComfort !== undefined) Config.weatherShowComfort = !!o.weatherShowComfort

        Config.weatherDailyCount = Math.max(1, Math.min(4, Config.weatherDailyCount))

        if (o.cavaBarColor !== undefined) {
            var cavaBarColor = String(o.cavaBarColor === null ? "" : o.cavaBarColor).trim()
            if (cavaBarColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(cavaBarColor))
                Config.cavaBarColor = cavaBarColor
        }
        var legacyTransparentCavaOutline = false
        if (o.cavaBarOutlineColor !== undefined) {
            var cavaBarOutlineColor = String(o.cavaBarOutlineColor === null ? "" : o.cavaBarOutlineColor).trim()
            if (cavaBarOutlineColor.toLowerCase() === "transparent") {
                // Old snapshots used the color name to disable the outline.
                // Keep the same visual result with the new width=0 contract.
                Config.cavaBarOutlineColor = "#ffffff"
                Config.cavaBarOutlineWidth = 0
                legacyTransparentCavaOutline = true
            } else {
                var cavaOutlineDigits = cavaBarOutlineColor.charAt(0) === "#"
                    ? cavaBarOutlineColor.slice(1) : cavaBarOutlineColor
                if (/^(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(cavaOutlineDigits))
                    Config.cavaBarOutlineColor = "#" + cavaOutlineDigits
            }
        }
        if (o.cavaBarOutlineWidth !== undefined) {
            var cavaBarOutlineWidth = Number(o.cavaBarOutlineWidth)
            if (isFinite(cavaBarOutlineWidth)) Config.cavaBarOutlineWidth = legacyTransparentCavaOutline
                ? 0 : Math.max(0, Math.min(4, Math.round(cavaBarOutlineWidth)))
        } else if (legacyTransparentCavaOutline) {
            Config.cavaBarOutlineWidth = 0
        }
        if (o.cavaBars !== undefined) Config.cavaBars = Math.max(8, Number(o.cavaBars) || Config.cavaBars)
        if (o.cavaFramerate !== undefined) Config.cavaFramerate = Math.max(1, Math.min(120, Math.round(Number(o.cavaFramerate) || Config.cavaFramerate)))
        if (o.cavaRowSpacing !== undefined) Config.cavaRowSpacing = Math.max(0, Math.min(20, Math.round(Number(o.cavaRowSpacing) || Config.cavaRowSpacing)))
        if (o.cavaBarWidthRatio !== undefined) { var cbwr=Number(o.cavaBarWidthRatio); if (isFinite(cbwr)) Config.cavaBarWidthRatio=Math.max(0.05,Math.min(1,cbwr)) }
        if (o.cavaMode !== undefined) { var cm = String(o.cavaMode); Config.cavaMode = ["both", "top", "bottom"].indexOf(cm) >= 0 ? cm : "both" }
        if (o.cavaHideWhenSilent !== undefined) Config.cavaHideWhenSilent = !!o.cavaHideWhenSilent
        if (o.cavaHideZeroBars !== undefined) Config.cavaHideZeroBars = !!o.cavaHideZeroBars
        if (o.frameBorderWidth !== undefined) {
            var bw = Number(o.frameBorderWidth)
            if (isFinite(bw)) Config.frameBorderWidth = Math.max(0, Math.min(20, Math.round(bw)))
        }
        if (o.frameRadius !== undefined) {
            var fr = Number(o.frameRadius)
            if (isFinite(fr)) Config.frameRadius = Math.max(0, Math.min(50, Math.round(fr)))
        }

}
