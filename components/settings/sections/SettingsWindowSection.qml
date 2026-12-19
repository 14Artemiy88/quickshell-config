import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../../primitives"
import "../groups"

Column {
    id: settingsWindowColumn

    property var host
    property var settings: Settings
    property string pageGroupDropTargetId: ""
    property int pageGroupDropTargetIndex: -1
    property string pageGroupDropTargetStandalonePageId: ""
    property bool pageGroupDropTargetAfterStandalone: false

    function clearPageGroupDropTarget() {
        pageGroupDropTargetId = ""
        pageGroupDropTargetIndex = -1
        pageGroupDropTargetStandalonePageId = ""
        pageGroupDropTargetAfterStandalone = false
    }

    function updatePageGroupDropTarget(pageId, sourceGroupId, sceneX, sceneY) {
        var groups = settingsNavigationPageGroupsRepeater
        if (!groups) {
            clearPageGroupDropTarget()
            return false
        }
        for (var i = 0; i < groups.count; ++i) {
            var groupItem = groups.itemAt(i)
            if (!groupItem || !groupItem.groupData)
                continue

            // Same-list moves (including the unified standalone list) are
            // handled by DragReorderHandle itself. Only detect cross-list drops
            // here, so a source never competes with its own list insertion slot.
            if (groupItem.groupData.id === sourceGroupId)
                continue

            // The order editor combines standalone pages into one real Repeater.
            // A folder page dropped on one of these rows joins the top-level list
            // immediately before/after the hovered standalone page.
            if (groupItem.groupData.standalone === true) {
                var standaloneRepeater = groupItem.pageOrderRepeater
                if (!standaloneRepeater)
                    continue
                for (var standaloneIndex = 0; standaloneIndex < standaloneRepeater.count; ++standaloneIndex) {
                    var standaloneRow = standaloneRepeater.itemAt(standaloneIndex)
                    if (!standaloneRow || !standaloneRow.mapFromItem)
                        continue
                    var targetPageId = String(standaloneRow.modelData.id)
                    if (!targetPageId || targetPageId === String(pageId))
                        continue
                    var standalonePoint = standaloneRow.mapFromItem(null, sceneX, sceneY)
                    if (standalonePoint.x < 0 || standalonePoint.y < 0
                            || standalonePoint.x > standaloneRow.width || standalonePoint.y > standaloneRow.height)
                        continue
                    pageGroupDropTargetId = String(groupItem.groupData.id)
                    pageGroupDropTargetIndex = -1
                    pageGroupDropTargetStandalonePageId = targetPageId
                    pageGroupDropTargetAfterStandalone = standalonePoint.y >= standaloneRow.height / 2
                    return true
                }
                continue
            }
            var point = groupItem.mapFromItem(null, sceneX, sceneY)
            if (point.x < 0 || point.y < 0 || point.x > groupItem.width || point.y > groupItem.height)
                continue

            var pages = groupItem.pageOrderRepeater
            var destination = pages ? pages.count : 0
            if (pages) {
                for (var rowIndex = 0; rowIndex < pages.count; ++rowIndex) {
                    var row = pages.itemAt(rowIndex)
                    if (!row) continue
                    var rowPoint = row.mapFromItem(null, sceneX, sceneY)
                    if (rowPoint.y < row.height / 2) {
                        destination = rowIndex
                        break
                    }
                    if (rowPoint.y <= row.height) {
                        destination = rowIndex + 1
                        break
                    }
                }
            }
            pageGroupDropTargetId = String(groupItem.groupData.id)
            pageGroupDropTargetIndex = destination
            pageGroupDropTargetStandalonePageId = ""
            pageGroupDropTargetAfterStandalone = false
            return true
        }
        clearPageGroupDropTarget()
        return false
    }

    function finishPageGroupDrag(pageId, sourceGroupId) {
        var targetGroupId = pageGroupDropTargetId
        var targetIndex = pageGroupDropTargetIndex
        var targetStandalonePageId = pageGroupDropTargetStandalonePageId
        var afterStandaloneTarget = pageGroupDropTargetAfterStandalone
        clearPageGroupDropTarget()
        if (!targetGroupId || !host)
            return false
        if (targetStandalonePageId)
            return host.moveSettingsTabToStandaloneAt(pageId, targetStandalonePageId, afterStandaloneTarget)
        if (targetGroupId === sourceGroupId)
            return false
        return host.moveSettingsTabToGroup(pageId, targetGroupId, targetIndex)
    }

    width: parent ? parent.width : 0
    spacing: 10
    SettingsGroup {
                visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["settingsFont", "settingsFontSize", "settingsFontScale", "settingsUiScale", "settingsSidebarActiveTabStyle", "settingsSubTabActiveTabStyle", "settingsActiveTabColor", "settingsPadding", "settingsSpacing"] })
        padding: 8
        contentSpacing: 6

        Text {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                text: "Интерфейс настроек"
                                color: Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.settingsUiSize(10)
                                wrapMode: Text.WordWrap
                                width: parent.width
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Шрифт настроек"
                                spacing: 8
                                
                                SettingsFontField {
                                    width: parent.width
                                    height: 30
                                    compact: true
                                    fieldWidth: 160
                                    fieldFontSize: 11
                                    value: Config.settingsFont
                                    targetObject: Config
                                    targetProperty: "settingsFont"
                                    settingsObject: settings
                                    saveOnEdit: true
                                }
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Базовый размер шрифта настроек"
                                spacing: 8
                                
                                SettingsNumberField {
            id: settingsFontSizeField
            width: 100
            height: 30
            value: Config.settingsFontSize
            minimum: 6
            maximum: 32
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 100
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "settingsFontSize"
            settingsObject: settingsWindowColumn.settings
            saveOnEdit: true
        }
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Масштаб окна настроек (%)"
                                spacing: 8
                                SettingsNumberField {
                                    width: 100; height: 30
                                    value: Config.settingsUiScale
                                    minimum: 75; maximum: 150; step: 5; wheelStep: 5; decimals: 0
                                    compact: true; fieldWidth: 100; fieldFontSize: 11
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    targetObject: Config; targetProperty: "settingsUiScale"
                                    settingsObject: settingsWindowColumn.settings; saveOnEdit: true
                                }
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Масштаб шрифтов настроек (%)"
                                spacing: 8
                                SettingsNumberField {
                                    width: 100; height: 30
                                    value: Config.settingsFontScale
                                    minimum: 75; maximum: 150; step: 5; wheelStep: 5; decimals: 0
                                    compact: true; fieldWidth: 100; fieldFontSize: 11
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    targetObject: Config; targetProperty: "settingsFontScale"
                                    settingsObject: settingsWindowColumn.settings; saveOnEdit: true
                                }
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Активная вкладка слева"
                                spacing: 8

                                SettingsComboBox {
                                    id: settingsSidebarActiveTabStyleBox
                                    width: 190
                                    height: 30
                                    model: ["Рамка и текст", "Рамка", "Текст", "Фон", "Подчёркивание"]
                                    property var values: ["border_text", "border", "text", "background", "underline"]
                                    currentIndex: Math.max(0, values.indexOf(Config.settingsSidebarActiveTabStyle))
                                    onItemChosen: function(index) {
                                        Config.settingsSidebarActiveTabStyle = values[index] || "border_text"
                                        settingsWindowColumn.settings.save()
                                    }
                                    settingsSearchLabel: "Вид активной вкладки слева"
                                    settingsSearchKeywords: "активная вкладка боковая панель слева рамка и текст рамка текст фон подчёркивание"
                                }
                                Connections {
                                    target: Config
                                    function onSettingsSidebarActiveTabStyleChanged() {
                                        settingsSidebarActiveTabStyleBox.currentIndex = Math.max(0,
                                            settingsSidebarActiveTabStyleBox.values.indexOf(Config.settingsSidebarActiveTabStyle))
                                    }
                                }
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Активная подвкладка сверху"
                                spacing: 8

                                SettingsComboBox {
                                    id: settingsSubTabActiveTabStyleBox
                                    width: 190
                                    height: 30
                                    model: ["Рамка и текст", "Рамка", "Текст", "Фон", "Подчёркивание"]
                                    property var values: ["border_text", "border", "text", "background", "underline"]
                                    currentIndex: Math.max(0, values.indexOf(Config.settingsSubTabActiveTabStyle))
                                    onItemChosen: function(index) {
                                        Config.settingsSubTabActiveTabStyle = values[index] || "border_text"
                                        settingsWindowColumn.settings.save()
                                    }
                                    settingsSearchLabel: "Вид активной подвкладки сверху"
                                    settingsSearchKeywords: "активная подвкладка сверху горизонтальная панель рамка и текст рамка текст фон подчёркивание"
                                }
                                Connections {
                                    target: Config
                                    function onSettingsSubTabActiveTabStyleChanged() {
                                        settingsSubTabActiveTabStyleBox.currentIndex = Math.max(0,
                                            settingsSubTabActiveTabStyleBox.values.indexOf(Config.settingsSubTabActiveTabStyle))
                                    }
                                }
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Цвет активного элемента"
                                spacing: 8
                                controlSpacing: 8

                                SettingsColorField {
                                    width: 167
                                    height: 30
                                    compact: true
                                    fieldWidth: 135
                                    value: String(Config.settingsActiveTabColor || Config.accent)
                                    targetObject: Config
                                    targetProperty: "settingsActiveTabColor"
                                    settingsObject: settingsWindowColumn.settings
                                    saveOnEdit: true
                                    allowAlpha: true
                                    allowTransparent: false
                                    fieldFontSize: 10
                                    settingsSearchLabel: "Цвет активного элемента"
                                    settingsSearchKeywords: "цвет активной вкладки боковой панели подвкладки сверху акцент выбранный элемент рамка текст фон"
                                }

                                SettingsButton {
                                    width: 104
                                    height: 30
                                    text: "Цвет темы"
                                    tooltip: "Использовать текущий акцент темы"
                                    fontSize: 9
                                    onClicked: {
                                        Config.settingsActiveTabColor = ""
                                        settingsWindowColumn.settings.save()
                                    }
                                }
                            }

                            SettingsDescription {
                                descriptionConditionVisible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                text: "Формат #AARRGGBB: AA задаёт прозрачность фона. Для рамки и текста используется RGB. Пустое значение — цвет темы."
                                color: Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.settingsUiSize(9)
                                wrapMode: Text.WordWrap
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Внутренний отступ"
                                spacing: 8
                                
                                SettingsNumberField {
            id: settingsPaddingField
            width: 100
            height: 30
            value: Config.settingsPadding
            minimum: 0
            maximum: 40
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 100
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "settingsPadding"
            settingsObject: settingsWindowColumn.settings
            saveOnEdit: true
        }
                            }

                            SettingsRow {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 34
                                labelWidth: 210
                                labelFontSize: 11
                                label: "Расстояние между элементами"
                                spacing: 8
                                
                                SettingsNumberField {
            id: settingsSpacingField
            width: 100
            height: 30
            value: Config.settingsSpacing
            minimum: 0
            maximum: 40
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 100
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "settingsSpacing"
            settingsObject: settingsWindowColumn.settings
            saveOnEdit: true
        }
                            }

    }
    SettingsGroup {
        visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Отображение комментариев"
        settings: settingsWindowColumn.settings
        changeKeys: ({ keys: ["settingsShowDescriptions", "settingsDescriptionIcon", "settingsDescriptionIconSize", "settingsDescriptionIconColor", "settingsDescriptionIconX", "settingsDescriptionIconY"] })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            width: parent.width
            height: 30
            text: "Показывать все пояснения сразу"
            checked: Config.settingsShowDescriptions
            onToggled: {
                Config.settingsShowDescriptions = checked
                settingsWindowColumn.settings.save()
            }
            settingsSearchId: "settings-show-descriptions"
            settingsSearchLabel: "Показывать все пояснения сразу"
            settingsSearchKeywords: "описания пояснения комментарии помощь подсказки информация info маркер значок справка скрыть показать интерфейс настроек"
        }

        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Индикатор пояснения"
            targetObject: Config
            settingsObject: settingsWindowColumn.settings
            iconProperty: "settingsDescriptionIcon"
            sizeProperty: "settingsDescriptionIconSize"
            colorProperty: "settingsDescriptionIconColor"
            offsetXProperty: "settingsDescriptionIconX"
            offsetYProperty: "settingsDescriptionIconY"
            iconFallback: ""
            colorFallback: Config.textMuted
            sizeMinimum: 6
            sizeMaximum: 16
            offsetMinimum: -20
            offsetMaximum: 20
            colorAllowTransparent: false
            searchPrefix: "settings-description-icon"
            searchKeywords: "пояснение комментарий справка info information индикатор значок иконка marker help"
        }
    }
    SettingsGroup {
        visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Поиск"
        changeKeys: ({ keys: ["settingsSearchVisible", "settingsSearchHighlightColor", "settingsSearchHighlightBorderWidth", "settingsSearchMatchCountFontSize"] })
        padding: 8
        contentSpacing: 6

        Row {
            visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
            width: parent.width
            height: 34
            spacing: 8
            SettingsCheckBox {
                width: parent.width
                height: 30
                text: "Показывать поиск в боковой панели"
                checked: Config.settingsSearchVisible
                onToggled: {
                    Config.settingsSearchVisible = checked
                    if (!checked && host && host.clearSettingsSearchQuery)
                        host.clearSettingsSearchQuery()
                    settings.save()
                }
                settingsSearchLabel: "Показывать строку поиска настроек"
                settingsSearchKeywords: "поиск строка поле навигация боковая панель показать скрыть отображение"
            }
        }

        Column {
            id: searchAppearanceOptions
            width: parent.width
            height: Config.settingsSearchVisible ? implicitHeight : 0
            spacing: 6
            clip: true
            opacity: Config.settingsSearchVisible ? 1 : 0
            enabled: Config.settingsSearchVisible

            Behavior on height {
                NumberAnimation {
                    duration: Config.animationDuration(180, "size")
                    easing.type: Config.easingType()
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Config.animationDuration(140, "appearance")
                    easing.type: Config.easingType()
                }
            }

            SettingsRow {
                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                width: parent.width
                height: 34
                labelWidth: 210
                labelFontSize: 11
                label: "Цвет рамки совпадений поиска"
                spacing: 8
                
                SettingsColorField {
                    width: parent.width
                    height: 30
                    compact: true
                    fieldWidth: 120
                    fieldFontSize: 11
                    value: String(Config.settingsSearchHighlightColor)
                    targetObject: Config
                    targetProperty: "settingsSearchHighlightColor"
                    settingsObject: settingsWindowColumn.settings
                    saveOnEdit: true
                    settingsSearchLabel: "Цвет рамки совпадений поиска"
                    settingsSearchKeywords: "поиск подсветка совпадения контур рамка найденные результаты"
                }
            }

            SettingsRow {
                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                width: parent.width
                height: 34
                labelWidth: 210
                labelFontSize: 11
                label: "Толщина рамки совпадений"
                spacing: 8
                
                SettingsNumberField {
                    width: 100
                    height: 30
                    value: Config.settingsSearchHighlightBorderWidth
                    minimum: 1
                    maximum: 5
                    step: 1
                    wheelStep: 1
                    decimals: 0
                    compact: true
                    fieldWidth: 100
                    fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    targetObject: Config
                    targetProperty: "settingsSearchHighlightBorderWidth"
                    settingsObject: settingsWindowColumn.settings
                    saveOnEdit: true
                    settingsSearchLabel: "Толщина рамки совпадений поиска"
                    settingsSearchKeywords: "поиск подсветка рамка контур толщина обводка ширина"
                }
            }
            SettingsRow {
                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 0
                width: parent.width
                height: 34
                labelWidth: 210
                labelFontSize: 11
                label: "Размер шрифта счётчиков"
                spacing: 8
                
                SettingsNumberField {
                    width: 100
                    height: 30
                    value: Config.settingsSearchMatchCountFontSize
                    minimum: 6
                    maximum: 12
                    step: 1
                    wheelStep: 1
                    decimals: 0
                    compact: true
                    fieldWidth: 100
                    fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    targetObject: Config
                    targetProperty: "settingsSearchMatchCountFontSize"
                    settingsObject: settingsWindowColumn.settings
                    saveOnEdit: true
                    settingsSearchLabel: "Размер шрифта счётчиков поиска"
                    settingsSearchKeywords: "поиск счетчик счётчик совпадения размер шрифт число количество навигация"
                }
            }
        }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Положение и размер окна"
        changeKeys: ({ keys: ["settingsGeometry", "settingsMonitorName"] })
        padding: 8
        contentSpacing: 6

                            Row {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
                                width: parent.width
                                height: 18
                                spacing: 6

                                Item { width: 0; height: 18 }

                                Repeater {
                                    model: ["X", "Y", "Width", "Height"]
                                    delegate: Text {
                                        width: 76
                                        height: 18
                                        text: modelData
                                        color: Config.textMuted
                                        font.family: Config.settingsFontFamily
                                        font.pixelSize: Config.settingsUiSize(10)
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }

                            Row {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
                                width: parent.width
                                height: 30
                                spacing: 6

                                Repeater {
                                    model: [0, 1, 2, 3]
                                    delegate: SettingsNumberField {
                                        id: settingsGeometryField
                                        width: 76
                                        height: 30
                                        property int fieldIndex: modelData
                                        settingsSearchId: "settings-window.geometry." + ["x", "y", "width", "height"][fieldIndex]
                                        settingsSearchLabel: "Окно настроек · " + ["X", "Y", "Ширина", "Высота"][fieldIndex]
                                        settingsSearchKeywords: "окно настроек геометрия положение размер координаты"
                                        value: Number(settings.settingsGeometry[fieldIndex])
                                        minimum: fieldIndex === 2 ? 320 : fieldIndex === 3 ? 240 : -Infinity
                                        maximum: Infinity
                                        step: 1
                                        wheelStep: 1
                                        compact: true
                                        fieldWidth: 76
                                        fieldFontSize: 10
                                        inputMethodHints: Qt.ImhFormattedNumbersOnly
                                        valueWriter: function(n) {
                                            var a = (settings.settingsGeometry || [640, 40, 560, 850]).slice()
                                            a[fieldIndex] = Math.round(n)
                                            settings.settingsGeometry = a
                                            settings.save()
                                        }
                                    }
                                }
                            }

                            SettingsDescription {
                                descriptionConditionVisible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
                                text: "Изменения применяются и сохраняются сразу. Для X/Y/Width/Height можно использовать колесо мыши с шагом 1."
                                color: Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.settingsUiSize(9)
                                wrapMode: Text.WordWrap
                                width: parent.width
                            }

                            Row {
                                visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
                                width: parent.width
                                height: Math.max(46, settingsMoveHelp.implicitHeight)
                                spacing: 10

                                SettingsButton {
                                    width: 270
                                    height: 46
                                    text: "УМНОЕ ПЕРЕМЕЩЕНИЕ"
                                    fontSize: 11
                                    fontBold: true
                                    fillOnHover: false
                                    borderOnHover: true
                                    accentColor: Config.accent
                                    backgroundColor: "transparent"
                                    textColor: Config.accent
                                    onClicked: host.settingsMoveRequested()
                                }

                                SettingsDescription {
                                    id: settingsMoveHelp
                                    width: parent.width - 280
                                    text: "Скрывает окно настроек и позволяет перемещать его мышью.\nEsc — завершить перемещение и вернуться сюда."
                                    color: Config.textMuted
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(10)
                                    wrapMode: Text.WordWrap
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Фон и рамка окна настроек"
        changeKeys: ({ keys: ["settingsBackground", "settingsBorder"], nested: { colors: ["settingsBackground", "settingsBorder"], moduleBlurEnabled: ["settings"] } })
        padding: 8
        contentSpacing: 6

        SettingsColorField {
            width: parent.width
            label: "Фон окна настроек"
            value: String(Config.settingsBackground)
            targetObject: Config
            targetProperty: "settingsBackground"
            settingsObject: settingsWindowColumn.settings
            saveOnEdit: true
            allowAlpha: true
            allowTransparent: true
            labelWidth: 210
            fieldWidth: 120
        }

        SettingsColorField {
            width: parent.width
            label: "Цвет рамки окна настроек"
            value: String(Config.settingsBorder)
            targetObject: Config
            targetProperty: "settingsBorder"
            settingsObject: settingsWindowColumn.settings
            saveOnEdit: true
            allowAlpha: true
            allowTransparent: false
            labelWidth: 210
            fieldWidth: 120
        }

        Row {
            width: parent.width
            height: 30
            spacing: 8
            SettingsCheckBox {
                width: parent.width
                height: 30
                text: "Блюр окна настроек"
                checked: settings.moduleBlurEnabled.settings === true
                onToggled: settings.setModuleBlurEnabled("settings", checked)
            }
        }
    }
    SettingsGroup {
        id: settingsNavigationGroupOrderFrame
        visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2
        width: parent.width
        showFrame: true
        heading: "Порядок рамок"
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Перетаскивайте папки и отдельные вкладки панели настроек за маркер ⠿. Dashboard и Общие тоже можно переставлять. Порядок страниц внутри папок не меняется. С клавиатуры: Alt + ↑/↓."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        Column {
            id: settingsNavigationGroupsOrderColumn
            width: parent.width
            spacing: 5

            Repeater {
                id: settingsNavigationGroupsOrderRepeater
                model: host ? host.settingsNavigationGroups : []

                delegate: Row {
                    id: settingsGroupOrderRow
                    required property var modelData
                    required property int index
                    property Item reorderTargetItem: settingsGroupOrderRow
                    Behavior on y {
                        NumberAnimation {
                            duration: Config.animationDuration(160, "appearance")
                            easing.type: Easing.OutCubic
                        }
                    }
                    width: parent.width
                    height: 30
                    readonly property int orderSpacing: 5
                    readonly property int indexWidth: width < 220 ? 14 : 19
                    readonly property int handleWidth: width < 220 ? 24 : 26
                    spacing: orderSpacing

                    Text {
                        width: settingsGroupOrderRow.indexWidth
                        height: 30
                        text: String(settingsGroupOrderRow.index + 1)
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        id: settingsGroupOrderLabel
                        width: Math.max(42, parent.width - settingsGroupOrderRow.indexWidth
                            - settingsGroupOrderRow.handleWidth - settingsGroupOrderRow.spacing * 2)
                        height: 30
                        text: settingsGroupOrderRow.modelData.items.length === 1
                            ? settingsGroupOrderRow.modelData.items[0].label : settingsGroupOrderRow.modelData.label
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(11)
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        HoverHandler { id: settingsGroupOrderLabelHover }
                        SettingsToolTip {
                            parent: settingsGroupOrderLabel
                            visible: settingsGroupOrderLabelHover.hovered
                                && settingsGroupOrderLabel.implicitWidth > settingsGroupOrderLabel.width + 1
                            text: settingsGroupOrderRow.modelData.items.length === 1
                                ? settingsGroupOrderRow.modelData.items[0].label : settingsGroupOrderRow.modelData.label
                        }
                    }

                    DragReorderHandle {
                        width: settingsGroupOrderRow.handleWidth
                        height: 26
                        listRepeater: settingsNavigationGroupsOrderRepeater
                        dropIndicatorHost: settingsNavigationGroupOrderFrame
                        itemIndex: settingsGroupOrderRow.index
                        accessibleLabel: settingsGroupOrderRow.modelData.items.length === 1
                            ? settingsGroupOrderRow.modelData.items[0].label : settingsGroupOrderRow.modelData.label
                        onReorderRequested: function(fromIndex, toIndex) {
                            if (settingsWindowColumn.host)
                                settingsWindowColumn.host.moveSettingsNavigationGroupTo(
                                    settingsGroupOrderRow.modelData.id, toIndex)
                        }
                    }
                }
            }
        }
    }

    Row {
        visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 2
        width: parent.width
        height: 18
        spacing: 6

        Text {
            width: parent.width - 14
            height: parent.height
            text: "Вкладки панели настроек"
            color: Config.settingsSubheading
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(11)
            verticalAlignment: Text.AlignVCenter
        }

        Rectangle {
            width: 6
            height: 6
            radius: 3
            anchors.verticalCenter: parent.verticalCenter
            visible: settingsWindowColumn.settings.hasResetChanges("keys", ({ keys: ["settingsNavigationOrder", "settingsTabLabels"] }))
            color: Config.accent
            border.width: 0
        }
    }

    SettingsDescription {
        descriptionConditionVisible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 2
        width: parent.width
        text: "Переименовывайте страницы и перетаскивайте их за маркер ⠿. Кнопка ↗ извлекает страницу из папки в отдельную вкладку. Все отдельные вкладки сортируются как единый список: перетаскивайте маркер на нужную строку, чтобы поставить вкладку на её место. Перетаскивание отдельной вкладки в рамку или страницы на другую рамку перемещает её в папку; так можно объединять страницы в одной папке. Перетаскивание на заголовок или пустое место добавляет страницу в конец папки. Порядок самих рамок настраивается отдельно выше. Внутри папки также доступны Alt + ↑/↓."
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
        wrapMode: Text.WordWrap
    }

    Column {
        visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 2
        width: parent.width
        spacing: 8

        Repeater {
            id: settingsNavigationPageGroupsRepeater
            model: host ? host.settingsNavigationEditorGroups : []

            delegate: SettingsGroup {
                id: settingsNavigationPageGroup
                required property var modelData
                property var groupData: modelData
                property var pageOrderRepeater: settingsNavigationPagesOrderRepeater

                visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 2
                width: parent.width
                showFrame: true
                forceFrameBorder: settingsWindowColumn.pageGroupDropTargetId === groupData.id
                borderColor: forceFrameBorder ? Config.accent : Config.baseColor
                borderWidth: forceFrameBorder ? 2 : 1
                heading: groupData.label
                settingsSearchSubTabIndex: 2
                padding: 8
                contentSpacing: 5

                Repeater {
                    id: settingsNavigationPagesOrderRepeater
                    model: settingsNavigationPageGroup.groupData.items

                    delegate: Row {
                        id: settingsNavigationPageOrderRow
                        required property var modelData
                        required property int index
                        property Item reorderTargetItem: settingsNavigationPageOrderRow
                        Behavior on y {
                            NumberAnimation {
                                duration: Config.animationDuration(160, "appearance")
                                easing.type: Easing.OutCubic
                            }
                        }
                        width: parent.width
                        height: 30
                        readonly property int orderSpacing: width < 220 ? 3 : 5
                        readonly property int indexWidth: width < 220 ? 14 : 19
                        readonly property int handleWidth: width < 220 ? 24 : 26
                        spacing: orderSpacing

                        Text {
                            width: settingsNavigationPageOrderRow.indexWidth
                            height: 30
                            text: String(index + 1)
                            color: Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(10)
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                        }

                        SettingsTextField {
                            width: Math.max(42, parent.width - settingsNavigationPageOrderRow.indexWidth
                                - settingsNavigationPageOrderRow.handleWidth - 24
                                - settingsNavigationPageOrderRow.spacing * 3)
                            height: 30
                            settingsSearchId: "settings-navigation.page-label." + String(modelData.id)
                            settingsSearchLabel: "Название страницы " + String(modelData.label || host.defaultSettingsTabLabel(modelData.id))
                            settingsSearchKeywords: "навигация страница вкладка переименовать подпись"
                            text: modelData.label
                            maximumLength: 32
                            selectByMouse: true
                            color: Config.text
                            selectionColor: Config.accent
                            selectedTextColor: Config.black
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(10)
                            placeholderText: host.defaultSettingsTabLabel(modelData.id)
                            Accessible.name: "Название вкладки «" + host.defaultSettingsTabLabel(modelData.id) + "»"
                            Accessible.description: "Изменяет подпись страницы в разделе «" + settingsNavigationPageGroup.groupData.label + "»."
                            onEditingFinished: {
                                if (host) host.setSettingsTabLabel(modelData.id, text)
                            }
                        }

                        HoverIconButton {
                            width: 22
                            height: 26
                            visible: !settingsNavigationPageGroup.groupData.standalone
                                && settingsNavigationPageGroup.groupData.items.length > 1
                            iconText: "↗"
                            iconSize: 11
                            baseColor: Config.textMuted
                            hoverMode: "text"
                            hoverColor: Config.accent
                            toolTipText: "Переместить вкладку вне папки"
                            accessibleName: "Переместить «" + settingsNavigationPageOrderRow.modelData.label + "» вне папки"
                            onClicked: {
                                if (host) host.moveSettingsTabToStandalone(settingsNavigationPageOrderRow.modelData.id)
                            }
                        }

                        DragReorderHandle {
                            width: settingsNavigationPageOrderRow.handleWidth
                            height: 26
                            listRepeater: settingsNavigationPagesOrderRepeater
                            dropIndicatorHost: settingsNavigationPageGroup
                            itemIndex: settingsNavigationPageOrderRow.index
                            allowSingleItemDrag: true
                            // Standalone tabs are one shared list in this editor:
                            // dropping directly on another row must select that row,
                            // not the no-op gap adjacent to the source row.
                            dropOnRowTarget: settingsNavigationPageGroup.groupData.standalone === true
                            accessibleLabel: settingsNavigationPageOrderRow.modelData.label
                            onDragPositionChanged: function(sceneX, sceneY) {
                                settingsWindowColumn.updatePageGroupDropTarget(
                                    settingsNavigationPageOrderRow.modelData.id,
                                    settingsNavigationPageGroup.groupData.id,
                                    sceneX, sceneY)
                            }
                            onReorderRequested: function(fromIndex, toIndex) {
                                if (!settingsWindowColumn.host || settingsWindowColumn.pageGroupDropTargetId)
                                    return
                                if (settingsNavigationPageGroup.groupData.standalone === true) {
                                    settingsWindowColumn.host.moveSettingsTabWithinStandaloneTo(
                                        settingsNavigationPageOrderRow.modelData.id, toIndex)
                                } else {
                                    settingsWindowColumn.host.moveSettingsTabWithinGroupTo(
                                        settingsNavigationPageGroup.groupData.id,
                                        settingsNavigationPageOrderRow.modelData.id, toIndex)
                                }
                            }
                            onDragSessionFinished: function(fromIndex, toIndex) {
                                settingsWindowColumn.finishPageGroupDrag(
                                    settingsNavigationPageOrderRow.modelData.id,
                                    settingsNavigationPageGroup.groupData.id)
                            }
                        }
                    }
                }
            }
        }
    }



    SettingsGroup {
                visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["animationSettingsVisibilityStyle", "animationSettingsVisibilityProfile"] })
        padding: 8
        contentSpacing: 6

        Text {
            visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
            text: "Анимация"
            color: Config.accent
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(13)
        }

        SettingsRow {
            visible: host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1
            width: parent.width
            height: 30
            labelWidth: 210
            labelFontSize: 11
            label: "Стиль"
            spacing: 8
            
            SettingsComboBox {
                id: settingsWindowAnimationVisibilityBox
                width: 180; height: 30
                property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
                model: ["Нет", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]
                currentIndex: Math.max(0, values.indexOf(Config.animationSettingsVisibilityStyle))
                onItemChosen: function(index) { Config.animationSettingsVisibilityStyle = values[index]; settings.save() }
                Connections { target: Config; function onAnimationSettingsVisibilityStyleChanged() { settingsWindowAnimationVisibilityBox.currentIndex = Math.max(0, settingsWindowAnimationVisibilityBox.values.indexOf(Config.animationSettingsVisibilityStyle)) } }
                background: Rectangle { color: "transparent"; border.color: (settingsWindowAnimationVisibilityBox.activeFocus || settingsWindowAnimationVisibilityBox.pointerHovered) ? Config.accent : Config.baseColor; border.width: (Config.inputBordersEnabled || settingsWindowAnimationVisibilityBox.activeFocus) ? 1 : 0; radius: Config.scaledCornerRadius(Config.settingsUiSize(4)) }
                contentItem: Text { text: settingsWindowAnimationVisibilityBox.currentText; color: Config.text; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11); verticalAlignment: Text.AlignVCenter; leftPadding: 8 }
            }
        }

        SettingsAnimationCurveControl {
            profile: Config.animationSettingsVisibilityProfile
            searchId: "settings-window-visibility-animation-curve"
            searchLabel: "CSS-кривая появления окна настроек"
            searchKeywords: "окно настроек settings появление закрытие bezier"
            onProfileEdited: function(value) {
                Config.animationSettingsVisibilityProfile = value
                settings.save()
            }
        }
    }

}
