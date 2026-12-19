import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/dashboard/DashboardCards.js" as DashboardCards
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: dashboardSource; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: forecastSource; path: Qt.resolvedUrl("../../../components/WeatherForecastItem.qml"); blockLoading: true; printErrors: false }
    FileView { id: listSource; path: Qt.resolvedUrl("../../../components/WeatherList.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherNowSource; path: Qt.resolvedUrl("../../../components/WeatherNow.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_dashboard_media_remaining_time_validation.sh.
        Test.runCase("dashboard media remaining time", function() {
            var valid = [
                ["-03:47", "03:47"], ["-01:00:51", "01:00:51"],
                ["-00:00", "00:00"], ["  -00:09  ", "00:09"],
                ["999:59", "999:59"], ["123:59:59", "123:59:59"], ["0:05", "0:05"]
            ]
            for (var i = 0; i < valid.length; ++i)
                Test.same(DashboardCards.normalizeRemainingTime(valid[i][0]), valid[i][1], "valid remaining time " + valid[i][0])
            var invalid = [undefined, null, "", "   ", "1:99", "01:60:00", "01:00:60", "01:0:00", "1:7", "1000:00", "1:02:03:04", "--01:00", "+01:00", "01:00junk", "-00:09\tremaining"]
            for (var j = 0; j < invalid.length; ++j)
                Test.same(DashboardCards.normalizeRemainingTime(invalid[j]), "", "invalid remaining time " + String(invalid[j]))
            var dashboard = dashboardSource.text()
            Test.check(dashboard.indexOf("readonly property string mediaRemainingTime: DashboardCards.normalizeRemainingTime(root.playerData.timeleft)") >= 0,
                       "Dashboard uses the tested remaining-time normalizer")
            Test.check(dashboard.indexOf('mediaRemainingTime !== ""') >= 0,
                       "invalid remaining time remains omitted from visual and accessibility summaries")
        })

        // Port of test_dashboard_weather_wind_direction_validation.sh.
        Test.runCase("dashboard weather wind direction", function() {
            var valid = [[0,0],[1,1],[2,2],[3,3],[4,4],[5,5],[6,6],[7,7],[8,8],["0",0],["1",1],[" 2 ",2],["08",8]]
            for (var i = 0; i < valid.length; ++i)
                Test.same(DashboardCards.normalizeWeatherWindScale(valid[i][0]), valid[i][1], "valid wind scale " + String(valid[i][0]))
            var invalid = [undefined,null,""," ",-1,9,1.5,"1.0","1.5","-0","-1","1e0","0x3","+3","3.0","3,0","NaN","Infinity",true,false,[],[3],{}, {value:3}]
            for (var j = 0; j < invalid.length; ++j)
                Test.same(DashboardCards.normalizeWeatherWindScale(invalid[j]), -1, "invalid wind scale " + String(invalid[j]))
            var dashboard = dashboardSource.text()
            Test.check(dashboard.indexOf("DashboardCards.normalizeWeatherWindScale(direction)") >= 0,
                       "Dashboard routes direction through strict normalizer")
            Test.check(!/Math\.round\(scale\).*scale >= 0/.test(dashboard),
                       "old permissive Number coercion is absent")
        })

        // Port of test_dashboard_weather_wind_speed_validation.sh.
        Test.runCase("dashboard weather wind speed", function() {
            var valid = [[0,"0"],[2,"2"],[2.5,"2.5"],["  3.7  ","3.7"],["3,7","3,7"],[".5","0.5"],[",5","0,5"],["0004.20","4.2"],[8.56,"8.6"]]
            for (var i = 0; i < valid.length; ++i)
                Test.same(DashboardCards.normalizeWeatherWindSpeed(valid[i][0]), valid[i][1], "valid wind speed " + String(valid[i][0]))
            var invalid = [undefined,null,""," ",-1,"-0.1","NaN","Infinity","-Infinity","3 m/s","windy","1e2","0x10","1,2.3","1..2",{},[],true]
            for (var j = 0; j < invalid.length; ++j)
                Test.same(DashboardCards.normalizeWeatherWindSpeed(invalid[j]), "", "invalid wind speed " + String(invalid[j]))
            var dashboard = dashboardSource.text()
            Test.check(dashboard.indexOf("DashboardCards.normalizeWeatherWindSpeed(speed)") >= 0,
                       "Dashboard uses shared wind-speed normalizer")
            Test.check(dashboard.indexOf('normalized !== "" ? normalized + " м/с" : ""') >= 0,
                       "invalid speed remains omitted rather than rendered")
            Test.check(dashboard.indexOf("infoCard.windText") >= 0,
                       "compact and expanded layouts share normalized wind text")
        })

        // Port of test_weather_forecast_temperature_validation.sh.
        Test.runCase("weather forecast temperature", function() {
            function number(value) {
                var normalized = DashboardCards.normalizeWeatherTemperature(value)
                return normalized !== "" ? Number(normalized.replace(",", ".")) : NaN
            }
            var valid = [[-25,-25],[-25.75,-25.75],[0,0],[38,38],["-3,8",-3.8],[" 21.00 ",21],[".5",0.5],["+,5",0.5]]
            for (var i = 0; i < valid.length; ++i)
                Test.same(number(valid[i][0]), valid[i][1], "valid temperature " + String(valid[i][0]))
            var invalid = [undefined,null,"","NaN","Infinity","1e2","0x10","--2","warm",true,false,[],[21],{}, {C:21},NaN,Infinity,-Infinity]
            for (var j = 0; j < invalid.length; ++j)
                Test.check(isNaN(number(invalid[j])), "invalid temperature " + String(invalid[j]) + " is omitted")
            var forecast = forecastSource.text()
            Test.check(forecast.indexOf('DashboardCards.normalizeWeatherTemperature(value)') >= 0,
                       "forecast item imports and uses shared temperature normalizer")
            Test.check(forecast.indexOf("function normalizedTemperatureNumber(value)") >= 0,
                       "forecast converts numbers only after validation")
            Test.check(forecast.indexOf("return normalizedTemperatureNumber(value)") >= 0,
                       "hourly and daily high temperatures use normalized values")
            Test.check(forecast.indexOf("return normalizedTemperatureNumber(e.temperature?.air?.min?.C)") >= 0,
                       "daily lows use normalized values")
            Test.check(forecast.indexOf("return Number(hourly ? e.temperature") < 0,
                       "raw hourly/daily high coercion is absent")
            Test.check(forecast.indexOf("return Number(e.temperature?.air?.min?.C)") < 0,
                       "raw daily low coercion is absent")
        })

        // Port of test_weather_forecast_timestamp_validation.sh.
        Test.runCase("weather forecast timestamp", function() {
            var valid = [1,1785000000,"1785000000"," 1785000000 ",8640000000000]
            for (var i = 0; i < valid.length; ++i) {
                var timestamp = DashboardCards.normalizeWeatherUnixTimestamp(valid[i])
                Test.check(isFinite(timestamp), "valid timestamp is retained")
                Test.same(timestamp, Number(String(valid[i]).trim()), "timestamp retains exact Unix seconds")
                Test.check(isFinite(new Date(timestamp * 1000).getTime()), "timestamp produces a valid Date")
            }
            var invalid = [undefined,null,""," ","NaN","Infinity","-Infinity","1e9","0x10","-1","+1","1.5","1,5","tomorrow",true,false,[],[1785000000],{}, {unix:1785000000},0,-1,1.5,NaN,Infinity,-Infinity,8640000000001,"999999999999999999999999999999999999999999"]
            for (var j = 0; j < invalid.length; ++j)
                Test.check(isNaN(DashboardCards.normalizeWeatherUnixTimestamp(invalid[j])), "invalid Unix timestamp rejected: " + String(invalid[j]))
            var forecast = forecastSource.text()
            var list = listSource.text()
            Test.check(forecast.indexOf("DashboardCards.normalizeWeatherUnixTimestamp(e && e.date ? e.date.unix : null)") >= 0,
                       "forecast labels validate timestamp before Date construction")
            Test.check(forecast.indexOf('if (!Number.isFinite(timestamp)) return ""') >= 0,
                       "invalid forecast dates produce no misleading label")
            Test.check(forecast.indexOf("if (!Number.isFinite(d.getTime())) return \"\"") >= 0,
                       "converted Date range is checked")
            Test.check(list.indexOf('return Number.isFinite(timestamp) && timestamp > now') >= 0,
                       "forecast list filters malformed and non-future dates")
            Test.check(list.indexOf("Number(e.date?.unix ?? 0) > now") < 0,
                       "coercive timestamp comparison is absent")
        })

        // Provider-neutral monochrome SVG weather icon mapping and identifier validation.
        Test.runCase("weather icon code", function() {
            var valid = [["d_4","d_4"],["n_3","n_3"],["day-cloudy","day-cloudy"],["0","0"],[0,"0"],[4,"4"],["  d_4  ","d_4"],["A_B-9","A_B-9"]]
            for (var i = 0; i < valid.length; ++i)
                Test.same(DashboardCards.normalizeWeatherIconCode(valid[i][0]), valid[i][1], "valid icon code " + String(valid[i][0]))
            var invalid = [undefined,null,""," ","../d_4","..","/etc/passwd","d_4/../../x","d\\\\4",".hidden","-d_4","_d_4","d_4.png","d_4?x","d 4",Array(34).join("x"),true,false,[],["d_4"],{}, {code:"d_4"},-1,1.5,NaN,Infinity,-Infinity]
            for (var j = 0; j < invalid.length; ++j)
                Test.same(DashboardCards.normalizeWeatherIconCode(invalid[j]), "", "unsafe icon code rejected: " + String(invalid[j]))
            var dashboard = dashboardSource.text()
            var weatherNow = weatherNowSource.text()
            var forecast = forecastSource.text()
            Test.check(dashboard.indexOf("weatherIconCode: modelData.id === \"weather\"") >= 0,
                       "Dashboard passes provider icon identifiers to the shared component")
            Test.check(weatherNow.indexOf("DashboardCards.normalizeWeatherIconCode(root.weather && root.weather.icon)") >= 0,
                       "Weather Now uses the shared icon normalizer")
            Test.check(forecast.indexOf("DashboardCards.normalizeWeatherIconCode(root.entry && root.entry.icon)") >= 0,
                       "forecast uses the same icon normalizer")
            Test.check(dashboard.indexOf("WeatherIcon {") >= 0 && weatherNow.indexOf("WeatherIcon {") >= 0
                       && forecast.indexOf("WeatherIcon {") >= 0,
                       "all weather surfaces use the same monochrome SVG component")
            Test.check(forecast.indexOf("forecastIconImage") < 0 && weatherNow.indexOf("weatherNowIconImage") < 0,
                       "provider-specific image/fallback pairs are removed")
            Test.same(DashboardCards.weatherIconAssetName("wmo-61", ""), "rain",
                      "Open-Meteo light rain maps to the shared rain SVG")
            Test.same(DashboardCards.weatherIconAssetName("d_2", ""), "partly-cloudy-day",
                      "Gismeteo daytime partly cloudy maps to the shared SVG")
            Test.same(DashboardCards.weatherIconAssetName("n_2", ""), "cloudy",
                      "Gismeteo nighttime cloud code maps to the shared cloud SVG")
            Test.same(DashboardCards.weatherIconAssetName("n_0", ""), "clear-night",
                      "Gismeteo night icons retain night semantics")
        })

        Test.finish("dashboard-validators", 6)
    }
}
