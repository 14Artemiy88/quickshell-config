import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/dashboard/DashboardCards.js" as DashboardCards
import "../../../js/settings/SettingsThemes.js" as SettingsThemes
import "../../../js/settings/SettingsApplyWeather.js" as SettingsApplyWeather
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../../../js/settings/SettingsResets.js" as SettingsResets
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
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }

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
            var validSpeeds = [[0, "0"], [2.5, "2.5"], ["3,7", "3,7"], [" 4 ", "4"]]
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
            var valid = [[760, "760"], [760.5, "760.5"], ["760", "760"], ["760.5", "760.5"], ["760,5", "760,5"], ["  755.20  ", "755.20"], [".5", ".5"], [",5", ",5"], ["000760", "000760"]]
            for (var i = 0; i < valid.length; ++i)
                Test.same(DashboardCards.normalizeWeatherPressure(valid[i][0]), valid[i][1], "valid pressure " + valid[i][0])
            var invalid = [undefined, null, "", "   ", 0, "0", -1, "-0.1", "NaN", "Infinity", "-Infinity", "760 mmHg", "pressure", "1e3", "0x2f8", "+760", "760.", "1,2.3", "1..2", true, false, [], [760], {}, { value: 760 }]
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
            Test.same(SettingsProfiles.profileSavePathMatches({}, "general", null, ["weatherFont"]), false, "general page excludes Weather font")
            var profile = { weatherFont: "Profile Weather Font" }
            var owner = { activeProfile: "Default", profiles: { Default: profile }, expandedProfileData: function() { return profile }, saveCount: 0,
                          save: function() { this.saveCount++ }, resetUnavailable: function(message) { throw new Error(message) } }
            var resetConfig = { weatherFont: "Edited" }
            SettingsResets.resetWeatherSettings(owner, resetConfig)
            Test.same(resetConfig.weatherFont, profile.weatherFont, "page reset restores active profile value")
            Test.same(owner.saveCount, 1, "page reset persists once")
            var page = weatherSettingsSource.text()
            var currentWeather = weatherNowSource.text()
            var count = currentWeather.split("Config.weatherFont || Config.ledFont").length - 1
            Test.same(count, 7, "seven current-weather text items use the override")
            Test.check(page.indexOf('targetProperty: "weatherFont"') >= 0 && page.indexOf('settingsSearchId: "weather-font"') >= 0,
                       "Weather settings expose a searchable font field")
            Test.check(weatherDefaultsSource.text().indexOf('weatherFont: ""') >= 0 && weatherPersistenceSource.text().indexOf('weatherFont: config.weatherFont') >= 0,
                       "font override is defaulted and persisted")
            Test.check(configSource.text().indexOf('property string weatherFont: SettingsDefaults.value("weatherFont")') >= 0, "Config default keeps inherited font behavior")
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

        Test.finish("weather-now-metadata", 5)
    }
}
