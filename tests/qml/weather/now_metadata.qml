import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/dashboard/DashboardCards.js" as DashboardCards
import "../../../js/settings/SettingsThemes.js" as SettingsThemes
import "../../../js/settings/SettingsApplyWeather.js" as SettingsApplyWeather
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../../../js/settings/SettingsResets.js" as SettingsResets
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: weatherNowSource; path: Qt.resolvedUrl("../../../components/WeatherNow.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherForecastSource; path: Qt.resolvedUrl("../../../components/WeatherForecastItem.qml"); blockLoading: true; printErrors: false }
    FileView { id: cpuWidgetSource; path: Qt.resolvedUrl("../../../components/CpuWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: cpuSettingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCpuRamSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: colorsSettingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsColorsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherSettingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWeatherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherDefaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: weatherPersistenceSource; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: weatherSchemaSource; path: Qt.resolvedUrl("../../../js/settings/SettingsSchema.js"); blockLoading: true; printErrors: false }
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherIconSource; path: Qt.resolvedUrl("../../../components/WeatherIcon.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherAttributionSource; path: Qt.resolvedUrl("../../../components/WeatherAttributionLink.qml"); blockLoading: true; printErrors: false }
    FileView { id: dashboardWeatherSource; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherListSource; path: Qt.resolvedUrl("../../../components/WeatherList.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherShellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsWidgetSource; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_weather_now_wind_metadata_validation.sh.
        Test.runCase("Weather Now wind scale and speed reject malformed metadata", function() {
            var validScales = [[0, 0], ["0", 0], [1, 1], ["2", 2], [8, 8], ["08", 8]]
            for (var i = 0; i < validScales.length; ++i)
                Test.same(DashboardCards.normalizeWeatherWindScale(validScales[i][0]), validScales[i][1], "valid wind scale " + validScales[i][0])
            var invalidScales = [undefined, null, "", "  ", -1, 9, 1.5, "1.0", "1e0", "0x3", true, false, [], {}, "NaN"]
            for (var j = 0; j < invalidScales.length; ++j)
                Test.same(DashboardCards.normalizeWeatherWindScale(invalidScales[j]), -1, "invalid wind scale index " + j)
            var validSpeeds = [[0, "0"], [2.5, "2.5"], ["3,7", "3,7"], [" 4 ", "4"], [8.56, "8.6"], ["0004.20", "4.2"], [0.04, "0"]]
            for (var k = 0; k < validSpeeds.length; ++k)
                Test.same(DashboardCards.normalizeWeatherWindSpeed(validSpeeds[k][0]), validSpeeds[k][1], "valid wind speed " + validSpeeds[k][0])
            var invalidSpeeds = [undefined, null, "", -1, "NaN", "Infinity", "1e2", "3 m/s", true, [], {}]
            for (var n = 0; n < invalidSpeeds.length; ++n)
                Test.same(DashboardCards.normalizeWeatherWindSpeed(invalidSpeeds[n]), "", "invalid wind speed index " + n)
            var qml = weatherNowSource.text()
            Test.check(qml.indexOf("DashboardCards.normalizeWeatherWindScale(scale)") >= 0, "Weather Now uses the shared strict scale normalizer")
            Test.check(qml.indexOf("DashboardCards.normalizeWeatherWindSpeed(speed)") >= 0, "Weather Now uses the shared strict speed normalizer")
            Test.check(qml.indexOf("text: root.normalizedWindSpeed") >= 0 && qml.indexOf("visible: root.normalizedWindSpeed !== \"\"") >= 0,
                       "invalid speed and its unit are hidden")
            Test.check(weatherForecastSource.text().indexOf("Config.weatherFont || Config.ledFont") < 0,
                       "current-weather font override does not leak into forecast typography")
        })

        // Port of test_weather_pressure_metadata_validation.sh.
        Test.runCase("Weather pressure accepts positive decimal strings only", function() {
            var valid = [[760, "760"], [760.5, "760.5"], ["760", "760"], ["760.5", "760.5"], ["760,5", "760,5"], ["  755.20  ", "755.2"], [".5", "0.5"], [",5", "0,5"], ["000760", "760"], [779.6771177102001, "779.7"]]
            for (var i = 0; i < valid.length; ++i)
                Test.same(DashboardCards.normalizeWeatherPressure(valid[i][0]), valid[i][1], "valid pressure " + valid[i][0])
            var invalid = [undefined, null, "", "   ", 0, "0", -1, "-0.1", "NaN", "Infinity", "-Infinity", "760 mmHg", "pressure", "1e3", "0x2f8", 900.1, 7796771177102001, "+760", "760.", "1,2.3", "1..2", true, false, [], [760], {}, { value: 760 }]
            for (var j = 0; j < invalid.length; ++j)
                Test.same(DashboardCards.normalizeWeatherPressure(invalid[j]), "", "invalid pressure index " + j)
            var qml = weatherNowSource.text()
            Test.check(qml.indexOf("DashboardCards.normalizeWeatherPressure(pressure)") >= 0, "Weather Now uses shared pressure validation")
            Test.check(qml.indexOf("text: root.normalizedPressure") >= 0 && qml.indexOf("visible: root.normalizedPressure !== \"\"") >= 0,
                       "pressure value and unit hide together")
        })

        // Port of test_weather_temperature_metadata_validation.sh.
        Test.runCase("Weather temperature preserves valid signed decimal samples", function() {
            var valid = [[-25, "-25"], [-25.75, "-25.75"], [0, "0"], [38, "38"], [38.4, "38.4"], ["-12", "-12"], ["+7.5", "+7.5"], ["-3,8", "-3,8"], ["  21.00  ", "21.00"], [".5", ".5"], ["-,5", "-,5"], ["0002.40", "0002.40"]]
            for (var i = 0; i < valid.length; ++i)
                Test.same(DashboardCards.normalizeWeatherTemperature(valid[i][0]), valid[i][1], "valid temperature " + valid[i][0])
            var invalid = [undefined, null, "", "   ", "NaN", "Infinity", "-Infinity", "1e2", "0x20", "--2", "2-", "12 C", true, false, [], {}, { value: 22 }]
            for (var j = 0; j < invalid.length; ++j)
                Test.same(DashboardCards.normalizeWeatherTemperature(invalid[j]), "", "invalid temperature index " + j)
            Test.check(weatherNowSource.text().indexOf("DashboardCards.normalizeWeatherTemperature") >= 0,
                       "Weather Now consumes validated temperature data")
        })

        // Port of test_weather_font_override.sh.
        Test.runCase("current Weather font override validates, scopes and resets", function() {
            var config = { weatherFont: "" }
            SettingsApplyWeather.apply(config, { weatherFont: "  Weather\nFont\tFamily  " })
            Test.same(config.weatherFont, "Weather Font Family", "control whitespace is flattened")
            SettingsApplyWeather.apply(config, { weatherFont: "x".repeat(200) })
            Test.same(config.weatherFont.length, 128, "font family is bounded")
            SettingsApplyWeather.apply(config, { weatherFont: null })
            Test.same(config.weatherFont, "", "non-string value restores inherited default")
            Test.same(SettingsProfiles.modulePathMatches(["weatherFont"], "weatherNow"), true, "Weather Now module scope includes override")
            Test.same(SettingsProfiles.modulePathMatches(["weatherFont"], "weatherHourly"), true, "Weather hourly scope includes shared current font")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "weather", null, ["weatherFont"]), true, "Weather page Save scope includes font")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "weather", null, ["weatherProvider"]), true, "Weather page Save scope includes provider selection")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "weather", null, ["weatherFallbackLatitude"]), true, "Weather page Save scope includes Open-Meteo latitude")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "weather", null, ["weatherFallbackLongitude"]), true, "Weather page Save scope includes Open-Meteo longitude")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "general", null, ["weatherFont"]), false, "general page excludes Weather font")
            var profile = {
                weatherFont: "Profile Weather Font", weatherProvider: "openmeteo",
                weatherFallbackLatitude: 55.75556, weatherFallbackLongitude: 37.61778
            }
            var owner = { activeProfile: "Default", profiles: { Default: profile }, expandedProfileData: function() { return profile }, saveCount: 0,
                          save: function() { this.saveCount++ }, resetUnavailable: function(message) { throw new Error(message) } }
            var resetConfig = {
                weatherFont: "Edited", weatherProvider: "auto",
                weatherFallbackLatitude: 0, weatherFallbackLongitude: 0
            }
            SettingsResets.resetWeatherSettings(owner, resetConfig)
            Test.same(resetConfig.weatherFont, profile.weatherFont, "page reset restores active profile value")
            Test.same(resetConfig.weatherProvider, profile.weatherProvider, "page reset restores the selected weather provider")
            Test.same(resetConfig.weatherFallbackLatitude, profile.weatherFallbackLatitude, "page reset restores Open-Meteo latitude")
            Test.same(resetConfig.weatherFallbackLongitude, profile.weatherFallbackLongitude, "page reset restores Open-Meteo longitude")
            Test.same(owner.saveCount, 1, "page reset persists once")
            var page = weatherSettingsSource.text()
            var currentWeather = weatherNowSource.text()
            var count = currentWeather.split("Config.weatherFont || Config.ledFont").length - 1
            Test.same(count, 6, "six current-weather text items use the override")
            Test.check(page.indexOf('targetProperty: "weatherFont"') >= 0 && page.indexOf('settingsSearchId: "weather-font"') >= 0,
                       "Weather settings expose a searchable font field")
            Test.check(weatherDefaultsSource.text().indexOf('weatherFont: ""') >= 0 && weatherPersistenceSource.text().indexOf('weatherFont: config.weatherFont') >= 0,
                       "font override is defaulted and persisted")
            Test.check(configSource.text().indexOf('property string weatherFont: SettingsDefaults.value("weatherFont")') >= 0, "Config default keeps inherited font behavior")
        })

        Test.runCase("weather provider selection and explicit Open-Meteo coordinates normalize and persist", function() {
            var config = { weatherProvider: "gismeteo", weatherFallbackLatitude: 0, weatherFallbackLongitude: 0 }
            SettingsApplyWeather.apply(config, {
                weatherProvider: "openmeteo",
                weatherFallbackLatitude: 55.7555555,
                weatherFallbackLongitude: 37.6177777
            })
            Test.same(config.weatherProvider, "openmeteo", "manual Open-Meteo source is applied")
            Test.same(config.weatherFallbackLatitude, 55.75556, "latitude is rounded to five decimal places")
            Test.same(config.weatherFallbackLongitude, 37.61778, "longitude is rounded to five decimal places")

            SettingsApplyWeather.apply(config, { weatherProvider: "auto" })
            Test.same(config.weatherProvider, "auto", "automatic Gismeteo-to-Open-Meteo mode is applied")
            SettingsApplyWeather.apply(config, { weatherProvider: "unsupported" })
            Test.same(config.weatherProvider, "gismeteo", "unknown provider values safely normalize to Gismeteo")

            var sparse = SettingsSchema.normalizeProfile({
                weatherProvider: "auto", weatherFallbackLatitude: 91, weatherFallbackLongitude: -181
            }, true)
            Test.same(sparse.weatherProvider, "auto", "sparse profiles preserve explicit provider selection")
            Test.same(sparse.weatherFallbackLatitude, 90, "sparse profile latitude is clamped")
            Test.same(sparse.weatherFallbackLongitude, -180, "sparse profile longitude is clamped")
            var legacy = SettingsSchema.normalizeProfile({}, false)
            Test.same(legacy.weatherProvider, "gismeteo", "legacy profiles keep the original Gismeteo source")
            Test.same(legacy.weatherFallbackLatitude, 0, "legacy profile receives unconfigured latitude")
            Test.same(legacy.weatherFallbackLongitude, 0, "legacy profile receives unconfigured longitude")
            var legacyAuto = SettingsSchema.normalizeProfile({ weatherFallbackEnabled: true }, true)
            Test.same(legacyAuto.weatherProvider, "auto", "early fallback profiles migrate to automatic provider mode")
            var legacyPrimary = SettingsSchema.normalizeProfile({ weatherFallbackEnabled: false }, true)
            Test.same(legacyPrimary.weatherProvider, "gismeteo", "legacy fallback-disabled profiles migrate to the original Gismeteo source")
            Test.check(!Object.prototype.hasOwnProperty.call(legacyAuto, "weatherFallbackEnabled"), "obsolete boolean is removed after migration")

            Test.check(weatherDefaultsSource.text().indexOf('weatherProvider: "gismeteo"') >= 0,
                       "existing installations retain Gismeteo as the default")
            Test.check(weatherPersistenceSource.text().indexOf('weatherProvider: String(config.weatherProvider || "gismeteo")') >= 0,
                       "provider selection is included in the effective Settings snapshot")
            Test.check(weatherSchemaSource.text().indexOf('"gismeteo", "openmeteo", "auto"') >= 0,
                       "profile normalization restricts provider values to the supported modes")
            var page = weatherSettingsSource.text()
            Test.check(page.indexOf('heading: "Источник данных"') >= 0
                       && page.indexOf('["Gismeteo", "Open-Meteo", "Автоматически"]') >= 0,
                       "Weather settings expose all three provider choices")
            Test.check(page.indexOf('Config.weatherProvider === "openmeteo" || Config.weatherProvider === "auto"') >= 0
                       && page.indexOf('targetProperty: "weatherFallbackLatitude"') >= 0
                       && page.indexOf('targetProperty: "weatherFallbackLongitude"') >= 0,
                       "coordinates are editable only for modes that can use Open-Meteo")
            Test.check(page.indexOf('Config.weatherProvider !== "openmeteo"') >= 0,
                       "Gismeteo token is visible for Gismeteo and Auto, not manual Open-Meteo")
        })

        Test.runCase("Weather icon color is shared, profile-backed and provider-placeholder settings navigation selects General", function() {
            var config = { weatherIconColor: "" }
            SettingsApplyWeather.apply(config, { weatherIconColor: "#3DAEE9" })
            Test.same(config.weatherIconColor, "#3DAEE9", "custom weather icon color is applied")
            SettingsApplyWeather.apply(config, { weatherIconColor: "invalid" })
            Test.same(config.weatherIconColor, "#3DAEE9", "invalid custom color does not replace a valid color")
            SettingsApplyWeather.apply(config, { weatherIconColor: "" })
            Test.same(config.weatherIconColor, "", "empty value restores active theme tint")

            var normalized = SettingsSchema.normalizeProfile({ weatherIconColor: "#AABBCC" }, true)
            Test.same(normalized.weatherIconColor, "#aabbcc", "sparse profile stores a canonical custom icon color")
            var legacy = SettingsSchema.normalizeProfile({}, false)
            Test.same(legacy.weatherIconColor, "", "legacy profiles inherit the theme accent")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "weather", null, ["weatherIconColor"]), true,
                       "Weather profile save scope includes the shared icon color")
            var generalSpec = SettingsSubTabScopes.changeSpec("weather", 0)
            Test.check(generalSpec && generalSpec.keys.indexOf("weatherIconColor") >= 0,
                       "Weather Общие subtab dirty scope includes shared weather icon color")
            var nowSpec = SettingsSubTabScopes.changeSpec("weather", 1)
            Test.check(nowSpec && nowSpec.prefixes.indexOf("weatherIcon") >= 0
                       && nowSpec.exclude.indexOf("weatherIconColor") >= 0,
                       "Weather Сейчас subtab keeps icon geometry but excludes the global icon color")

            var profile = { weatherIconColor: "#123456" }
            var owner = {
                activeProfile: "Default", profiles: { Default: profile },
                expandedProfileData: function() { return profile },
                saveCount: 0, save: function() { this.saveCount++ },
                resetUnavailable: function(message) { throw new Error(message) }
            }
            var resetConfig = { weatherIconColor: "#abcdef" }
            SettingsResets.resetWeatherSettings(owner, resetConfig)
            Test.same(resetConfig.weatherIconColor, profile.weatherIconColor, "Weather Reset restores the active profile color")
            Test.same(owner.saveCount, 1, "Weather Reset persists the restored color once")

            var icon = weatherIconSource.text()
            Test.check(icon.indexOf("Config.weatherIconColor") >= 0 && icon.indexOf(": Config.accent") >= 0,
                       "shared WeatherIcon uses custom color or follows the theme accent")
            var consumers = [weatherNowSource.text(), weatherForecastSource.text(), dashboardWeatherSource.text()]
            for (var consumerIndex = 0; consumerIndex < consumers.length; ++consumerIndex)
                Test.check(consumers[consumerIndex].indexOf("tintColor: Config.accent") < 0,
                           "Weather consumer " + consumerIndex + " does not override the shared icon-color setting")
            var defaultsSource = weatherDefaultsSource.text()
            var weatherSettingsText = weatherSettingsSource.text()
            var colorGroupStart = weatherSettingsText.indexOf('heading: "Цвет погодных иконок"')
            var colorGroupEnd = weatherSettingsText.indexOf('heading:', colorGroupStart + 1)
            var colorGroupText = colorGroupStart >= 0
                ? weatherSettingsText.slice(colorGroupStart, colorGroupEnd >= 0 ? colorGroupEnd : undefined) : ""
            Test.check(colorGroupText.indexOf('host.currentPageSubTabIndex === 0') >= 0
                       && colorGroupText.indexOf('settingsSearchSubTabIndex: 0') >= 0
                       && colorGroupText.indexOf('text: "Следовать цвету темы"') >= 0
                       && colorGroupText.indexOf('targetProperty: "weatherIconColor"') >= 0,
                       "Weather icon color controls live in Общие for every weather surface")
            Test.check(weatherPersistenceSource.text().indexOf('weatherIconColor: config.weatherIconColor') >= 0
                       && configSource.text().indexOf('property string weatherIconColor: SettingsDefaults.value("weatherIconColor")') >= 0,
                       "custom icon color is configured and persisted")
            var attribution = weatherAttributionSource.text()
            Test.check(attribution.indexOf('Weather data by Open-Meteo.com') >= 0
                       && attribution.indexOf('CC BY 4.0') >= 0
                       && attribution.indexOf('SettingsPrimitives.SettingsToolTip {') >= 0
                       && attribution.indexOf('delay: 450') >= 0,
                       "compact info marker carries the required Open-Meteo credit and license")
            Test.check(attribution.indexOf('font.pixelSize: Config.uiFontSize(8)') >= 0
                       && attribution.indexOf('opacity: attributionMouse.containsMouse || attributionMouse.activeFocus ? 1.0 : 0.38') >= 0
                       && attribution.indexOf('implicitWidth: available ? 12 : 0') >= 0,
                       "provider link is visually quiet while preserving a usable 12px pointer target")
            Test.check(attribution.indexOf('Accessible.description:') >= 0
                       && attribution.indexOf('visible: root.available && (attributionMouse.containsMouse || attributionMouse.activeFocus)') >= 0,
                       "provider attribution remains discoverable by keyboard and assistive technology")
            Test.check(weatherNowSource.text().indexOf('Источник: Open-Meteo') < 0
                       && weatherListSource.text().indexOf('Источник: Open-Meteo') < 0
                       && dashboardWeatherSource.text().indexOf('Источник: Open-Meteo') < 0,
                       "visible source signature text is removed from all weather surfaces")
            var list = weatherListSource.text()
            Test.check(list.indexOf('signal settingsRequested()') >= 0
                       && list.indexOf('onSettingsRequested: root.settingsRequested()') >= 0,
                       "forecast placeholder forwards the settings action")
            var shell = weatherShellSource.text()
            Test.check(shell.split('settingsWidget.openWeatherSettings()').length - 1 >= 3,
                       "Weather Now, hourly and daily surfaces open the provider settings")
            var settingsWidget = settingsWidgetSource.text()
            Test.check(settingsWidget.indexOf('root.currentPageId = "weather"') >= 0
                       && settingsWidget.indexOf('root.currentPageSubTabIndex = 0') >= 0
                       && settingsWidget.indexOf('root.resetSettingsPageScroll()') >= 0,
                       "settings shortcut opens the Weather General subtab at its top")
            Test.check(defaultsSource.indexOf('weatherIconColor: ""') >= 0,
                       "theme-following icon color remains the default")
        })

        // Port of test_cpu_track_colors.sh.
        Test.runCase("each built-in theme supplies eight CPU track colors", function() {
            var names = SettingsThemes.builtinThemeNames
            Test.check(names.length >= 8, "built-in theme catalog is populated")
            for (var i = 0; i < names.length; ++i) {
                var palette = SettingsThemes.palette(names[i], {})
                for (var core = 1; core <= 8; ++core)
                    Test.check(typeof palette["cpu" + core + "Track"] === "string" && palette["cpu" + core + "Track"] !== "",
                               names[i] + " has CPU " + core + " track color")
            }
            var widget = cpuWidgetSource.text()
            Test.check(widget.indexOf("property var trackColors: [Config.cpu1Track, Config.cpu2Track, Config.cpu3Track, Config.cpu4Track, Config.cpu5Track, Config.cpu6Track, Config.cpu7Track, Config.cpu8Track]") >= 0,
                       "CPU widget consumes per-core palette colors")
            Test.same(widget.split("trackColor: index === 8 ? Config.ramTrack : root.trackColors[index % root.trackColors.length]").length - 1, 2,
                      "horizontal and vertical CPU layouts share per-core mapping")
            Test.check(cpuSettingsSource.text().indexOf('heading: "Цвета фона дорожек"') < 0,
                       "per-core palette colors are not duplicated as CPU settings")
            Test.check(colorsSettingsSource.text().indexOf('cpu1Track: "CPU 1: неактивный фон"') >= 0,
                       "theme editor labels per-core track colors")
        })

        Test.finish("weather-now-metadata", 7)
    }
}
