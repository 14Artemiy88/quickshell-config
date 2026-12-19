#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"
SHELL_FILE="$ROOT/shell.qml"
README="$ROOT/README.md"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"

for token in \
  'PanelWindow {' \
  'WlrLayershell.layer: root.layoutEditMode ? WlrLayer.Top : WlrLayer.Overlay' \
  'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.dashboardTargetScreen) && Settings.loaded && Settings.dashboard && (root.open || root.keepWindowDuringClose || root.layoutEditMode)' \
  'property bool keepWindowDuringClose: false' \
  'id: closeWindowTimer' \
  'interval: DashboardAnimation.transitionDuration(drawer.visibilityStyle, Config.animationDashboardVisibilityDuration) + 24' \
  'root.keepWindowDuringClose = false' \
  'root.visibilityAnimationReady = false' \
  'readonly property real targetHeight:' \
  'Math.min(600, Math.max(420, cards.implicitHeight + 280))' \
  'exclusionMode: ExclusionMode.Ignore' \
  'mask: Region { item: root.layoutEditMode ? dashboardEditInputRegion : (root.open ? fullInputRegion : null) }' \
  'focusable: root.open && !root.layoutEditMode' \
  'WlrLayershell.keyboardFocus: root.open && !root.layoutEditMode ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None' \
  'root.clock.time' 'root.cpuSource.stats.cpu' 'readonly property var ramCapacity:' \
  'readonly property var systemUptime:' 'readonly property var dashboardTopResourceApp:' \
  'Settings.topAppsCpu' 'if (Settings.topAppsCpu)' 'if (Settings.topAppsRam)' \
  'root.monitorSource.data.top_apps' 'root.cpuSource.stats.uptime_seconds' \
  'text: "Лог. CPU: " + infoCard.cpuCoreCount' 'horizontalAlignment: Text.AlignRight' \
  'function russianCountUnit(value, one, few, many)' 'else if (days > 0 && minutes > 0)' \
  'return root.systemUptime.text !== "" ? root.systemUptime.text : "Данные модуля CPU"' \
  'details.push(infoCard.systemUptimeAccessibleText)' 'details.push(infoCard.topResourceAppAccessibleText)' \
  'root.monitorSource.data.net_stat' 'readonly property var networkConnectionNames:' \
  'String(connection.status || "").trim() !== "on"' \
  'var device = String(connection.device || "").trim()' 'var icon = String(connection.type || "").trim()' \
  'var kind = String(connection.kind || "").trim()' 'names[j].name === name && names[j].device === device' \
  'device: device' 'icon: icon' 'kind: kind' 'item.icon + " " + label' \
  'item.name + " (" + item.device + ")"' 'var heading = names.length === 1' \
  '"Подключения (" + names.length + ")"' 'return heading + " · " + visibleNames.join(" · ")' \
  'function networkConnectionTypeLabel(connectionType)' 'var typeLabel = root.networkConnectionTypeLabel(item.kind)' \
  'details.push("тип " + typeLabel)' 'details.push("устройство " + item.device)' \
  '? "Активное сетевое подключение"' '"Активные сетевые подключения (" + names.length + ")"' \
  'return heading + ": " + descriptions.join("; ")' 'readonly property string networkConnectionText:' \
  'readonly property string networkConnectionAccessibleText:' 'property string systemUptimeAccessibleText: ""' \
  'root.weatherSource.now' 'root.playerData.player' 'return source.player || ({})' 'id: settingsButton' 'text: "󰒓"' 'settingsRequested()' \
  'title: modelData.label' \
  'property var orderedCards: DashboardCards.orderedVisible(Config.dashboardCardOrder, Config.dashboardVisibleCards)' \
  'DashboardCards.resolveDashboardLayout(' 'DashboardCards.clampScrollPosition(' 'property string navigationCardId: ""' \
  'function scheduleDashboardLayoutSync()' 'function restoreNavigationCardFocus()' \
  'onOrderedCardsChanged: root.scheduleDashboardLayoutSync()' 'onLayoutStateChanged: root.scheduleDashboardLayoutSync()' \
  'onContentHeightChanged: root.scheduleDashboardLayoutSync()' 'delegate: InfoCard' 'property bool wideLead: false' \
  'wideLead: true' 'columns: infoCard.wideLead ? 2 : 1' \
  'columnSpacing: infoCard.wideLead ? DashboardCards.WIDE_LEAD_GROUP_GAP : 0'; do
  qsw_assert_contains "$DASH" "$token" "Dashboard is missing expected feature: ${token:0:80}"
done
qsw_assert_contains "$MANAGER" 'dashboard.backOrClose' 'Dashboard Escape behavior is centrally registered'
qsw_assert_contains "$DASH" 'sequence: root.backOrCloseSequence' 'Dashboard Escape is scoped to its own window'
qsw_assert_contains "$DASH" 'context: Qt.WindowShortcut' 'Dashboard Escape works while a child control owns focus'
qsw_assert_contains "$DASH" 'onActivated: root.backOrCloseRequested()' 'Dashboard Escape forwards to centralized routing'
qsw_assert_contains "$MANAGER" 'case "dashboard.backOrClose":' 'Dashboard Escape action remains centrally dispatched'
qsw_assert_count "$DASH" 'usedGiB.toFixed(1)' 2 'RAM and swap capacity values retain decimal formatting'
qsw_assert_count "$DASH" 'totalGiB.toFixed(1)' 2 'RAM and swap total values retain decimal formatting'
qsw_assert_contains "$DASH" 'values.push(value.toFixed(2))' 'system load averages retain decimal-point formatting'
for token in 'cpuName === systemRemainderLabel' 'displayedPercent <= 0' 'Array.isArray(topApps.mem)' 'memoryRatio <= 0' 'Number(memoryValueMatch[1]) <= 0'; do
  qsw_assert_contains "$DASH" "$token" "Top Apps leader filtering/fallback: $token"
done
for token in \
  'text: "Топ RAM · " + memoryName + " · " + memoryValue' \
  'Приложение с наибольшим использованием оперативной памяти: ' \
  'var cpuProcessCount = Number(cpuItem.processCount)' 'количество процессов в группе — ' ; do
  qsw_assert_contains "$DASH" "$token" "Top Apps accessible leader: ${token:0:72}"
done
qsw_assert_count "$DASH" 'return ({ text: "", label: "", name: "", processCount: "", value: "", accessible: "" })' 2 'empty Top Apps states define every InfoCard string field'
for token in 'var cpuDisplayProcessCount = hasCpuProcessGroup ? "×" + cpuProcessCount : ""' 'name: cpuName' 'processCount: cpuDisplayProcessCount' \
  'var memoryProcessCount = Number(memoryItem.processCount)' 'var memoryUnitAccessible = memoryValueMatch[3] === "Gb" ? "гигабайта"' \
  'memoryValueMatch[3] === "Mb" ? "мегабайта" : "килобайта"' 'memoryValueMatch[1] + " "' 'оперативной памяти, ' \
  'var memorySharePercent = (memoryRatio * 100).toFixed(1)' 'value: memoryValue + " · " + memorySharePercent + "%"' \
  'процента от общего объёма физической памяти' 'memoryGroupDescription' \
  'var memoryDisplayProcessCount = hasMemoryProcessGroup ? "×" + memoryProcessCount : ""' 'name: memoryName' 'processCount: memoryDisplayProcessCount'; do
  qsw_assert_contains "$DASH" "$token" "Top Apps process-group/memory presentation: ${token:0:80}"
done
qsw_assert_section_before "$DASH" 'readonly property var dashboardTopResourceApp:' 'readonly property var systemUptime:' 'if (Settings.topAppsCpu)' 'if (Settings.topAppsRam)' 'CPU ranking remains preferred before RAM fallback'
for token in 'accessible: "Средняя системная нагрузка: за 1 минуту — " + values[0]' '"; за 5 минут — " + values[1]' '"; за 15 минут — " + values[2]'; do
  qsw_assert_contains "$DASH" "$token" 'screen-reader load average announces 1/5/15-minute intervals'
done
qsw_assert_not_contains "$DASH" 'values.push(value.toFixed(2).replace(".", ","))' 'system load averages do not switch to decimal commas'
qsw_assert_contains "$DASH" 'function cardPrimaryText(cardId)' 'ordered cards keep primary text mapping'
qsw_assert_contains "$DASH" 'function cardSecondaryText(cardId)' 'ordered cards keep secondary text mapping'

for pair in \
  'networkConnectionText: modelData.id === "network" ? root.networkConnectionText : ""|3' \
  'systemUptimeAccessibleText: modelData.id === "system" ? root.systemUptime.accessible : ""|3' \
  'topResourceAppText: modelData.id === "system" ? root.dashboardTopResourceApp.text : ""|3' \
  'topResourceAppAccessibleText: modelData.id === "system" ? root.dashboardTopResourceApp.accessible : ""|3' \
  'topResourceAppLabel: modelData.id === "system" ? root.dashboardTopResourceApp.label : ""|3' \
  'topResourceAppName: modelData.id === "system" ? root.dashboardTopResourceApp.name : ""|3' \
  'topResourceAppProcessCount: modelData.id === "system" ? String(root.dashboardTopResourceApp.processCount || "") : ""|3' \
  'topResourceAppValue: modelData.id === "system" ? root.dashboardTopResourceApp.value : ""|3'; do
  token=${pair%|*}; expected=${pair##*|}; qsw_assert_count "$DASH" "$token" "$expected" "three vertical delegates assign $token"
done
for token in \
  'networkConnectionText: horizontalLeadSlot.modelData.id === "network" ? root.networkConnectionText : ""' \
  'systemUptimeAccessibleText: horizontalLeadSlot.modelData.id === "system" ? root.systemUptime.accessible : ""' \
  'topResourceAppText: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.text : ""' \
  'topResourceAppAccessibleText: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.accessible : ""' \
  'topResourceAppLabel: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.label : ""' \
  'topResourceAppName: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.name : ""' \
  'topResourceAppProcessCount: horizontalLeadSlot.modelData.id === "system" ? String(root.dashboardTopResourceApp.processCount || "") : ""' \
  'topResourceAppValue: horizontalLeadSlot.modelData.id === "system" ? root.dashboardTopResourceApp.value : ""' \
  'model: cards.horizontalLeadCards'; do qsw_assert_contains "$DASH" "$token" "horizontal lead delegate assignment: $token"; done
qsw_assert_count "$DASH" 'String(root.dashboardTopResourceApp.processCount || "")' 4 'all card delegates assign a string process count'

WIDE_SYS_START=$'GridLayout {\n                visible: infoCard.expanded && infoCard.cardId === "system" && infoCard.wideLead'
WIDE_SYS_END='            // Standard expanded System cards retain'
for token in 'label: "CPU"' 'label: "RAM"' 'columns: 2' 'columnSpacing: DashboardCards.WIDE_LEAD_GROUP_GAP' \
  'text: "Память · " + infoCard.ramCapacityText' 'text: "Подкачка · " + infoCard.swapCapacityText' \
  'text: "Лог. CPU: " + infoCard.cpuCoreCount' 'text: infoCard.cpuLoadAverageText' 'text: "Пик CPU" +' \
  'Layout.columnSpan: 2' 'text: infoCard.topResourceAppName'; do
  qsw_assert_section_contains "$DASH" "$WIDE_SYS_START" "$WIDE_SYS_END" "$token" "wide System lead: $token"
done
qsw_assert_section_count "$DASH" "$WIDE_SYS_START" "$WIDE_SYS_END" 'UsageMeter {' 2 'wide System lead has separate CPU/RAM usage meters'
qsw_assert_section_count "$DASH" "$WIDE_SYS_START" "$WIDE_SYS_END" 'Layout.alignment: Qt.AlignTop' 2 'wide System resource groups share the same top edge'

NORMAL_SYS_START=$'GridLayout {\n                visible: infoCard.expanded && infoCard.cardId === "system" && !infoCard.wideLead'
NORMAL_SYS_END='            // Network expansion shows both live rate'
qsw_assert_section_contains "$DASH" "$NORMAL_SYS_START" "$NORMAL_SYS_END" 'columns: 1' 'ordinary expanded System uses one column'
qsw_assert_section_contains "$DASH" "$NORMAL_SYS_START" "$NORMAL_SYS_END" 'UsageMeter {' 'ordinary expanded System retains usage meter'
qsw_assert_contains "$DASH" "$NORMAL_SYS_START" 'ordinary System renderer retains its wideLead exclusion'
qsw_assert_section_count "$DASH" "$NORMAL_SYS_START" "$NORMAL_SYS_END" 'infoCard.wideLead' 0 'ordinary System renderer has no wide-lead cross references'

WEATHER_START=$'GridLayout {\n                visible: infoCard.expanded && infoCard.cardId === "weather"'
WEATHER_END='            // Wide Media lead separates track identity'
NETWORK_START='// Network expansion shows both live rate'
NETWORK_END='// Weather keeps the current sample intact'
MEDIA_START=$'GridLayout {\n                visible: infoCard.expanded && infoCard.cardId === "media"'
MEDIA_END=$'            Rectangle {\n                Layout.fillWidth: true\n                height: 1'
for token in 'spacing: infoCard.wideLead ? DashboardCards.WIDE_LEAD_GROUP_GAP : 12' \
  'infoCard.primaryText.replace("↓", "").trim()' 'infoCard.secondaryText.replace("↑", "").trim()'; do
  qsw_assert_section_contains "$DASH" "$NETWORK_START" "$NETWORK_END" "$token" "wide Network direction: $token"
done
qsw_assert_section_count "$DASH" "$NETWORK_START" "$NETWORK_END" 'spacing: infoCard.wideLead ? 6 : 4' 2 'wide Network direction groups use balanced internal spacing'
for token in 'columns: infoCard.wideLead ? 2 : 1' 'columnSpacing: infoCard.wideLead ? DashboardCards.WIDE_LEAD_GROUP_GAP : 0' \
  'text: infoCard.primaryText' 'text: "Ощущается " + infoCard.comfortText' 'text: "Давление " + infoCard.pressureText + " мм рт. ст."' \
  'columns: 2' 'Layout.horizontalStretchFactor: infoCard.wideLead ? 42 : 1' 'Layout.horizontalStretchFactor: infoCard.wideLead ? 58 : 1'; do
  qsw_assert_section_contains "$DASH" "$WEATHER_START" "$WEATHER_END" "$token" "expanded Weather layout: $token"
done
qsw_assert_section_count "$DASH" "$WEATHER_START" "$WEATHER_END" 'ColumnLayout {' 2 'Weather separates primary and supporting groups'
qsw_assert_section_count "$DASH" "$WEATHER_START" "$WEATHER_END" 'Layout.alignment: infoCard.wideLead ? Qt.AlignVCenter : Qt.AlignTop' 2 'Weather groups vertically balance wide leads'
qsw_assert_section_before "$DASH" "$WEATHER_START" "$WEATHER_END" 'text: infoCard.primaryText' 'text: "Ощущается " + infoCard.comfortText' 'Weather primary conditions precede feels-like details'

for token in 'columns: infoCard.wideLead ? 2 : 1' 'Layout.horizontalStretchFactor: infoCard.wideLead ? 56 : 1' \
  'Layout.horizontalStretchFactor: infoCard.wideLead ? 44 : 1' 'columnSpacing: DashboardCards.WIDE_LEAD_GROUP_GAP' \
  'text: infoCard.primaryText' 'text: infoCard.secondaryText' \
  'visible: infoCard.wideLead && infoCard.tertiaryText.trim() !== ""' \
  'visible: !infoCard.wideLead && infoCard.tertiaryText.trim() !== ""' \
  'visible: infoCard.mediaProgressPercent >= 0' 'infoCard.mediaRemainingTime !== ""'; do
  qsw_assert_section_contains "$DASH" "$MEDIA_START" "$MEDIA_END" "$token" "expanded Media layout: $token"
done
qsw_assert_section_count "$DASH" "$MEDIA_START" "$MEDIA_END" 'ColumnLayout {' 2 'Media separates track identity from album/progress group'
qsw_assert_section_count "$DASH" "$MEDIA_START" "$MEDIA_END" 'Layout.alignment: infoCard.wideLead ? Qt.AlignVCenter : Qt.AlignTop' 2 'Media groups vertically balance wide leads'
qsw_assert_section_before "$DASH" "$MEDIA_START" "$MEDIA_END" 'text: infoCard.primaryText' 'text: infoCard.secondaryText' 'Media track title precedes artist'

UPTIME_START='readonly property var systemUptime:'
UPTIME_END='readonly property var networkData:'
qsw_assert_section_count "$DASH" "$UPTIME_START" "$UPTIME_END" 'spoken.push(root.russianCountUnit(minutes, "минута", "минуты", "минут"))' 2 'screen-reader uptime announces minutes both below and above one day'
CORE_START="$WIDE_SYS_START"; CORE_END="$WIDE_SYS_END"
qsw_assert_section_contains "$DASH" "$CORE_START" "$CORE_END" 'text: "Лог. CPU: " + infoCard.cpuCoreCount' 'logical CPU count stays visible'
qsw_assert_section_contains "$DASH" "$CORE_START" "$CORE_END" 'text: "Пик CPU" +' 'hottest-core peak has explicit CPU label'
qsw_assert_section_contains "$DASH" "$CORE_START" "$CORE_END" 'Layout.fillWidth: true' 'hottest-core peak receives remaining row width'
qsw_assert_section_contains "$DASH" "$CORE_START" "$CORE_END" 'infoCard.cpuCorePeakId !== "" ? " " + infoCard.cpuCorePeakId : ""' 'logical CPU id follows explicit CPU label'
qsw_assert_section_not_contains "$DASH" "$CORE_START" "$CORE_END" ': "одного CPU"' 'missing logical CPU id is not described as one CPU'
qsw_assert_section_contains "$DASH" "$CORE_START" "$CORE_END" 'horizontalAlignment: Text.AlignRight' 'hottest-core peak is right-aligned'
# The natural-width CPU count label and its following peak label must share the compact summary row.
qsw_assert_section_contains "$DASH" "$CORE_START" "$CORE_END" 'Layout.fillWidth: false' 'logical CPU count label keeps natural width'
qsw_assert_section_contains "$DASH" "$CORE_START" "$CORE_END" 'Layout.preferredWidth: implicitWidth' 'logical CPU count label keeps its preferred width'
for token in 'details.push("Количество логических CPU " + infoCard.cpuCoreCount)' \
  '"Максимальная загрузка логического процессора " + infoCard.cpuCorePeakId' \
  '"Максимальная загрузка наиболее загруженного логического процессора: "'; do
  qsw_assert_contains "$DASH" "$token" 'screen-reader CPU wording remains explicit'
done
for token in 'visible: infoCard.topResourceAppText !== ""' 'text: infoCard.topResourceAppName' \
  'text: infoCard.topResourceAppProcessCount' 'visible: infoCard.topResourceAppProcessCount !== ""' \
  'text: infoCard.topResourceAppValue' 'elide: Text.ElideRight'; do
  qsw_assert_contains "$DASH" "$token" "Top Apps row slots: $token"
done
CONNECTION_START=$'visible: infoCard.expanded && infoCard.cardId === "network"\n                         && !infoCard.wideLead && infoCard.networkConnectionText !== ""'
CONNECTION_END='            // Weather keeps the current sample intact'
qsw_assert_section_contains "$DASH" "$CONNECTION_START" "$CONNECTION_END" 'wrapMode: Text.WrapAtWordBoundaryOrAnywhere' 'active connection names wrap before eliding'
qsw_assert_section_contains "$DASH" "$CONNECTION_START" "$CONNECTION_END" 'maximumLineCount: 2' 'active connection names have bounded line count'
qsw_assert_section_contains "$DASH" "$CONNECTION_START" "$CONNECTION_END" 'textFormat: Text.PlainText' 'connection names stay plain text'
qsw_assert_not_contains "$DASH" $'visible: Settings.loaded\n' 'Dashboard does not retain fullscreen visibility while closed'
qsw_assert_not_contains "$DASH" 'Process {' 'Dashboard does not start its own polling process'
qsw_assert_count "$DASH" 'Timer {' 3 'Dashboard keeps only three geometry/close/removal timers'
for token in 'id: visibilityAnimationReadyTimer' 'id: closeWindowTimer' 'id: dashboardCardRemovalTimer'; do qsw_assert_contains "$DASH" "$token" "Dashboard timer inventory: $token"; done
qsw_assert_min_count "$DASH" 'repeat: false' 2 'Dashboard timers do not repeat'
qsw_assert_code_not_contains "$DASH" 'cpu_stats_once' 'Dashboard uses shared CPU source rather than one-shot script'
qsw_assert_code_not_contains "$DASH" 'scripts/player' 'Dashboard uses shared player source'
qsw_assert_code_not_contains "$DASH" 'scripts/weather' 'Dashboard uses shared weather source'

for token in 'property bool dashboardVisible: false' 'target: "dashboard"' 'function toggle(): void {' 'if (Settings.dashboard)' \
  'if (shell.dashboardVisible) shell.dashboardVisible = false' 'else shell.showDashboard()' 'function show(): void {' 'dashboardVisible = true' \
  'function hide(): void { shell.dashboardVisible = false }' 'clock: clock' 'cpuSource: cpuWidget' 'playerSource: playerWidget' \
  'weatherSource: weatherLoader.item' 'monitorSource: monitor' 'id: cpuWidget; anchors.fill: parent' \
  'shell.dashboardVisible || ((shell.calendarVisible || Config.calendarAlwaysVisible)'; do
  qsw_assert_contains "$SHELL_FILE" "$token" "shell.qml is missing Dashboard wiring: $token"
done
qsw_assert_contains "$README" 'qs -c <путь-к-конфигурации> ipc call dashboard toggle' 'README documents the Dashboard IPC entry point'
qsw_assert_not_contains "$DASH" 'Hyprland' 'Dashboard has no Hyprland-specific dependency'
qsw_assert_not_contains "$DASH" 'hyprctl' 'Dashboard has no hyprctl dependency'
echo 'Dashboard overview panel, shared data sources, IPC, focus, and documentation: OK'
