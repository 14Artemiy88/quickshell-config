.pragma library

// Stable settings page identities live here rather than in the rendering
// component. Keep these IDs aligned with Config/settings persistence IDs.
// Sidebar groups are presentation-only. Page IDs remain stable and keep their
// existing routes, profiles, reset scopes and user-customized labels.
var NAVIGATION_GROUPS = [
    { id: "appearance", label: "Внешний вид", symbol: "◈", description: "Темы, цвета, типографика и оформление окна настроек." },
    { id: "modules", label: "Модули", symbol: "▦", description: "Настройки и поведение встроенных модулей." },
    { id: "dashboard", label: "Dashboard", symbol: "▣", description: "Состав, порядок и размеры карточек панели." },
    { id: "launcher", label: "Лаунчер", symbol: "⌕", description: "Поиск, вкладки, действия и оформление лаунчера." },
    { id: "bar", label: "Bar", symbol: "▤", description: "Расположение, приложения, индикаторы, системный лоток и пользовательские виджеты." },
    { id: "notifications", label: "Уведомления", symbol: "◉", description: "Уведомления, история и режим Не беспокоить." },
    { id: "general", label: "Общие", symbol: "⚙", description: "Общие параметры, профили, хранение данных, горячие клавиши и питание." }
]

var TAB_DEFINITIONS = [
    { id: "modules", defaultLabel: "Включение модулей", groupId: "modules", description: "Включение и отключение модулей оболочки.", keywords: ["включить модуль", "отключить модуль", "компоненты оболочки", "виджеты", "список модулей"], subTabs: ["Основные", "Порядок"] },
    { id: "time", defaultLabel: "Часы", groupId: "modules", description: "Шрифт, размер, цвет и независимое положение времени, даты и дня недели.", keywords: ["часы", "цифровые часы", "время на рабочем столе", "циферблат", "шрифт часов", "размер времени", "шрифт даты", "цвет часов", "цвет даты", "положение текста часов", "дата", "день недели", "clock"] },
    { id: "dashboard", defaultLabel: "Dashboard", groupId: "dashboard", description: "Состав, порядок, видимость, размеры и анимация панели Dashboard.", keywords: ["панель обзора", "главный экран", "карточки панели", "виджеты панели", "обзор системы", "анимация dashboard", "появление панели", "исчезновение панели"] },
    { id: "themes", defaultLabel: "Темы и цвета", groupId: "appearance", description: "Цветовые схемы, палитры, акцентные и пользовательские цвета.", keywords: ["палитра", "цветовая схема", "тема оформления", "акцентный цвет", "цвета интерфейса", "theme", "color scheme"] },
    { id: "interface", defaultLabel: "Интерфейс", groupId: "appearance", description: "Шрифты, масштаб модулей, размытие фона, рамки и скругления.", keywords: ["масштаб интерфейса", "масштаб шрифта", "шрифты модулей", "рамки", "скругления", "блюр", "размытие фона", "типографика", "внешний вид интерфейса"] },
    { id: "general", defaultLabel: "Общие", groupId: "general", description: "Профили настроек и пути хранения данных.", keywords: ["общие параметры", "настройки оболочки", "профили", "пресеты", "хранилище", "пути файлов", "каталог данных"] },
    { id: "hotkeys", defaultLabel: "Горячие клавиши", groupId: "general", description: "Глобальные и контекстные сочетания для Лаунчера, окна настроек, Dashboard и открытия окна питания.", keywords: ["hotkeys", "hotkey", "shortcuts", "shortcut", "keybinds", "keybindings", "сочетания клавиш", "горячие клавиши", "назначение клавиш", "комбинации клавиш", "вкладки лаунчера", "переключение вкладок", "alt+1", "ctrl+0", "открыть лаунчер", "открыть настройки", "открыть dashboard", "открыть окно питания", "закрыть окно питания", "dnd", "не беспокоить", "переключить режим тишины"] },
    { id: "powerWindow", defaultLabel: "Окно питания", groupId: "general", description: "Настройка действий, порядка и иконок отдельного окна питания.", keywords: ["power window", "power menu", "питание", "окно питания", "кнопки питания", "блокировка", "спящий режим", "сон", "гибернация", "hibernate", "выключение компьютера", "завершение работы", "перезагрузка компьютера", "порядок кнопок", "видимость действий", "иконки действий", "иконка гибернации"] },
    { id: "timers", defaultLabel: "Таймеры", groupId: "modules", description: "Поведение таймеров, оформление, кнопки, подписи и анимации.", keywords: ["обратный отсчет", "отсчет времени", "секундомер", "таймер обратного отсчета", "завершение таймера"] },
    { id: "player", defaultLabel: "Плеер", groupId: "modules", description: "Подключение плеера, метаданные, прогресс, обложка и анимации.", keywords: ["медиаплеер", "музыкальный плеер", "воспроизведение", "трек", "композиция", "музыка", "media player", "обложка трека"] },
    { id: "mopidy", defaultLabel: "Mopidy", groupId: "modules", description: "Настройки Mopidy, отображение состояния, времени и иконок.", keywords: ["музыкальный сервер", "сервер музыки", "управление музыкой", "mopidy server"] },
    { id: "weather", defaultLabel: "Погода", groupId: "modules", description: "Источник погоды, текущие условия, прогноз и оформление.", keywords: ["прогноз погоды", "погодные условия", "метео", "температура воздуха", "forecast", "weather forecast"] },
    { id: "cava", defaultLabel: "CAVA", groupId: "modules", description: "Режим CAVA, количество полос, размеры и анимация.", keywords: ["визуализатор", "аудиовизуализатор", "спектр", "аудиоспектр", "эквалайзер", "музыкальные полосы"] },
    { id: "cpuRam", defaultLabel: "CPU/RAM", groupId: "modules", description: "Мониторинг процессора и памяти, график CPU и Top Apps.", keywords: ["процессор", "загрузка процессора", "оперативная память", "оперативка", "озу", "оперативное запоминающее устройство", "монитор ресурсов", "процессы", "top apps"] },
    { id: "network", defaultLabel: "Сеть", groupId: "modules", description: "Обновление сетевой статистики, подключения и оформление.", keywords: ["интернет", "wifi", "wi fi", "wi-fi", "ethernet", "подключение", "сетевой трафик", "скорость сети", "загрузка и отдача"] },
    { id: "volume", defaultLabel: "Громкость", groupId: "modules", description: "Громкость, аудиопотоки, индикаторы уровня, иконки и адаптивность.", keywords: ["звук", "аудио", "микшер", "громкость динамиков", "выходное устройство", "аудиопотоки", "системная громкость"] },
    { id: "osd", defaultLabel: "OSD", groupId: "modules", description: "Экранные индикаторы громкости, плеера и режима Не беспокоить.", keywords: ["osd", "экранный индикатор", "всплывающий индикатор", "громкость", "mute", "медиа", "плеер", "dnd", "не беспокоить"] },
    { id: "calendar", defaultLabel: "Календарь", groupId: "modules", description: "Разметка календаря, цвета, заметки и метки событий.", keywords: ["даты", "события", "календарные заметки", "расписание", "планировщик", "напоминания"] },
    { id: "launcher", defaultLabel: "Общее", groupId: "launcher", description: "Общее поведение лаунчера, навигация, оформление и поиск.", keywords: ["запуск приложений", "меню приложений", "панель запуска", "запускалка", "поиск приложений"] },
    { id: "bar", defaultLabel: "Общие", groupId: "bar", description: "Расположение панели и порядок элементов.", keywords: ["информационная панель", "ориентация bar", "порядок виджетов", "расположение элементов", "горизонтальная панель", "вертикальная панель"] },
    { id: "barApplications", defaultLabel: "Приложения", groupId: "bar", description: "Список запущенных приложений и поведение окон.", keywords: ["запущенные приложения", "свернутые окна", "свёрнутые окна", "taskbar", "панель задач", "группировка приложений"] },
    { id: "barKeyboard", defaultLabel: "Раскладка", groupId: "bar", description: "Индикатор и оформление раскладки клавиатуры.", keywords: ["раскладка клавиатуры", "язык ввода", "иконки языков", "шрифт раскладки"] },
    { id: "barUpdates", defaultLabel: "Обновления", groupId: "bar", description: "Индикатор обновлений системы.", keywords: ["обновления", "пакеты", "индикатор обновлений"] },
    { id: "barGmail", defaultLabel: "Gmail", groupId: "bar", description: "Индикатор непрочитанных писем Gmail.", keywords: ["gmail", "почта", "непрочитанные письма", "счётчик писем"] },
    { id: "barTray", defaultLabel: "Системный лоток", groupId: "bar", description: "Системный лоток и оформление его меню.", keywords: ["системный лоток", "system tray", "status notifier", "appindicator"] },
    { id: "barWidgets", defaultLabel: "Пользовательские виджеты", groupId: "bar", description: "Пользовательские скрипты и JSON-виджеты Bar.", keywords: ["custom widgets", "пользовательские скрипты", "виджеты bar", "json виджеты"] },
    { id: "launcherSearch", defaultLabel: "Поиск", groupId: "launcher", description: "Источники поиска лаунчера, приложения, действия и схемы.", keywords: ["поиск приложений", "поиск команд", "поиск файлов", "поиск в интернете", "калькулятор", "веб поиск", "nix search"] },
    { id: "launcherTabs", defaultLabel: "Вкладки", groupId: "launcher", description: "Состав, порядок и оформление вкладок лаунчера.", keywords: ["вкладки лаунчера", "разделы лаунчера", "категории лаунчера", "табы"] },
    { id: "launcherProjects", defaultLabel: "Проекты", groupId: "launcher", description: "Проекты и связанные с ними элементы лаунчера.", keywords: ["рабочие проекты", "проекты лаунчера", "наборы проектов"] },
    { id: "launcherActions", defaultLabel: "Действия", groupId: "launcher", description: "Переходы, инструменты и пользовательские действия.", keywords: ["команды", "быстрые действия", "пользовательские команды", "переходы", "запустить действие"] },
    { id: "launcherAnimation", defaultLabel: "Анимация", groupId: "launcher", description: "Анимация появления окна и внутренние переходы лаунчера.", keywords: ["плавность", "скорость анимации", "анимация переходов", "появление окна", "сдвиг", "масштаб", "эффекты движения"] },
    { id: "launcherApplications", defaultLabel: "Приложения", groupId: "launcher", description: "Список приложений и параметры их отображения.", keywords: ["список программ", "установленные программы", "программы в меню", "запуск программ"] },
    { id: "notifications", defaultLabel: "Уведомления", groupId: "notifications", description: "Поведение уведомлений и DND, внешний вид карточек, размещение и анимации.", keywords: ["всплывающие сообщения", "попапы", "баннеры", "уведомления приложений", "не беспокоить", "dnd", "режим тишины", "notification", "popup"] },
    { id: "notificationsDnd", defaultLabel: "Правила и история", groupId: "notifications", description: "Исключения DND для приложений и история подавленных уведомлений.", keywords: ["dnd", "do not disturb", "правила приложений", "исключения уведомлений", "белый список", "черный список", "история подавленных уведомлений"] },
    { id: "settingsWindow", defaultLabel: "Окно настроек", groupId: "appearance", description: "Размеры, поведение, навигация и внешний вид окна настроек.", keywords: ["окно конфигурации", "панель настроек", "размер окна", "боковая панель", "навигация настроек", "окно параметров"] }
]

// Page IDs are the canonical route identity. Array order is only presentation metadata.
var OTHER_PAGE_DEFINITIONS = [
    { id: "time", saveScope: "clock", subTabs: [] },
    { id: "dashboard", saveScope: "dashboard", subTabs: [] },
    { id: "bar", saveScope: "barGeneral", subTabs: [] },
    { id: "barApplications", saveScope: "barApplications", subTabs: [] },
    { id: "barKeyboard", saveScope: "barKeyboard", subTabs: [] },
    { id: "barUpdates", saveScope: "barUpdates", subTabs: [] },
    { id: "barGmail", saveScope: "barGmail", subTabs: [] },
    { id: "barTray", saveScope: "barTray", subTabs: [] },
    { id: "barWidgets", saveScope: "barWidgets", subTabs: [] },
    { id: "general", saveScope: "", subTabs: ["Профили", "Хранилища"] },
    { id: "hotkeys", saveScope: "hotkeys", subTabs: ["Лаунчер", "Окно настроек", "Dashboard", "Окно питания"] },
    { id: "powerWindow", saveScope: "powerWindow", subTabs: [] },
    { id: "interface", saveScope: "general", subTabs: [] },
    { id: "timers", saveScope: "timer", subTabs: ["Основные", "Окно окончания", "Иконки", "Разметка", "Анимации", "Опции таймера", "Расписание"] },
    { id: "player", saveScope: "player", subTabs: ["Общее", "Тишина", "Оставшееся время", "Метаданные", "Иконки", "Прогресс", "Обложка и фон", "Анимация"] },
    { id: "weather", saveScope: "weather", subTabs: ["Общие", "Сейчас", "По часам", "По дням", "Анимация"] },
    { id: "cava", saveScope: "cava", subTabs: ["Основные", "Полосы", "Анимация"] },
    { id: "cpuRam", saveScope: "cpu", subTabs: ["Общие", "График CPU", "Top Apps", "Анимация CPU"] },
    { id: "network", saveScope: "network", subTabs: ["Обновления", "Сеть", "Анимация"] },
    { id: "volume", saveScope: "volume", subTabs: ["Иконки", "Общие", "Полосы", "Потоки", "Адаптивность", "Анимация"] },
    { id: "osd", saveScope: "osd", subTabs: ["Громкость", "Плеер", "Не беспокоить"] },
    { id: "calendar", saveScope: "calendar", subTabs: ["Разметка", "Цвета", "Метки заметок", "Анимации"] },
    { id: "settingsWindow", saveScope: "settingsWindow", subTabs: ["Интерфейс", "Окно настроек", "Вкладки"] },
    { id: "mopidy", saveScope: "mopidy", subTabs: ["Общее", "Время", "Иконки", "Пусто и недоступен", "Анимация", "Действия мыши"] },
    { id: "launcher", saveScope: "launcher", subTabs: ["Общее", "Навигация", "Оформление", "Поиск"] },
    { id: "launcherSearch", saveScope: "launcher", subTabs: ["Приложения", "Действия", "Схемы", "Обои"] },
    { id: "launcherTabs", saveScope: "launcher", subTabs: [] },
    { id: "launcherProjects", saveScope: "launcher", subTabs: [] },
    { id: "launcherActions", saveScope: "launcher", subTabs: ["Переходы", "Инструменты", "Пользовательские"] },
    { id: "launcherAnimation", saveScope: "launcher", subTabs: [] },
    { id: "launcherApplications", saveScope: "launcher", subTabs: [] },
    { id: "notifications", saveScope: "notifications", subTabs: ["Поведение", "Внешний вид", "Размещение", "Анимация"] },
    { id: "notificationsDnd", saveScope: "notifications", subTabs: ["Приложения", "История"] }
]

function tabDefinitions() {
    return pageMetadataCatalog()
}

// Build the concrete sidebar row model from the same canonical page metadata
// used by search. Keeping this loop in the pure registry avoids QML property
// bindings accidentally placing row creation outside the loop body.
function navigationItemsForOrder(order, labels) {
    var source = Array.isArray(order) ? order : []
    var labelMap = labels && typeof labels === "object" ? labels : {}
    var result = []
    for (var i = 0; i < source.length; ++i) {
        var pageId = String(source[i] === undefined || source[i] === null ? "" : source[i])
        var metadata = pageMetadataForId(pageId)
        if (!metadata)
            continue
        var configuredLabel = labelMap[pageId]
        var label = configuredLabel === undefined || configuredLabel === null
            ? "" : String(configuredLabel).trim()
        // Older profiles stored the default Bar page label as "Bar". It is
        // now a folder whose first child is General; treat that legacy default
        // as unset while preserving any genuinely customized label.
        if (pageId === "bar" && label === "Bar") label = ""
        result.push({
            id: pageId,
            label: label || metadata.defaultLabel,
            groupId: metadata.groupId
        })
    }
    return result
}

function navigationGroupDefinitions() {
    return NAVIGATION_GROUPS.slice()
}

// Build sidebar groups from the fully customizable page membership/order.
// Canonical metadata supplies stable identity and defaults only; the configured
// pagesByGroup object is authoritative after a page has been moved by the user.
function navigationGroupsForOrder(source, labels) {
    var normalized = normalizeNavigationOrder(source)
    var labelMap = labels && typeof labels === "object" ? labels : {}
    var result = []
    for (var orderIndex = 0; orderIndex < normalized.groupOrder.length; ++orderIndex) {
        var groupId = normalized.groupOrder[orderIndex]
        if (groupId.indexOf("standalone:") === 0) {
            var standalonePageId = groupId.slice("standalone:".length)
            if (normalized.standalonePages.indexOf(standalonePageId) < 0)
                continue
            var standaloneMetadata = pageMetadataForId(standalonePageId)
            if (!standaloneMetadata) continue
            var standaloneConfiguredLabel = labelMap[standalonePageId]
            var standaloneLabel = standaloneConfiguredLabel === undefined || standaloneConfiguredLabel === null
                ? "" : String(standaloneConfiguredLabel).trim()
            result.push({
                id: "standalone:" + standalonePageId,
                label: "Вне папки",
                symbol: "◦",
                description: "Отдельная вкладка без папки.",
                standalone: true,
                items: [{
                    id: standalonePageId,
                    label: standaloneLabel || standaloneMetadata.defaultLabel,
                    groupId: "standalone:" + standalonePageId,
                    canonicalGroupId: standaloneMetadata.groupId
                }]
            })
            continue
        }

        var definition = null
        for (var definitionIndex = 0; definitionIndex < NAVIGATION_GROUPS.length; ++definitionIndex) {
            if (NAVIGATION_GROUPS[definitionIndex].id === groupId) {
                definition = NAVIGATION_GROUPS[definitionIndex]
                break
            }
        }
        if (!definition) continue
        var groupItems = []
        var pageIds = normalized.pagesByGroup[groupId] || []
        for (var itemIndex = 0; itemIndex < pageIds.length; ++itemIndex) {
            var pageId = pageIds[itemIndex]
            var metadata = pageMetadataForId(pageId)
            if (!metadata) continue
            var configuredLabel = labelMap[pageId]
            var label = configuredLabel === undefined || configuredLabel === null
                ? "" : String(configuredLabel).trim()
            groupItems.push({
                id: pageId,
                label: label || metadata.defaultLabel,
                groupId: groupId,
                canonicalGroupId: metadata.groupId
            })
        }
        result.push({
            id: definition.id,
            label: definition.label,
            symbol: definition.symbol,
            description: definition.description,
            standalone: false,
            items: groupItems
        })
    }
    return result
}

// The sidebar keeps every standalone page as an independent top-level tab.
// The order editor, however, must expose all standalone pages through one
// Repeater so the shared DragReorderHandle can sort them with its normal list
// algorithm. Treating each page as a one-item list made drag sorting impossible.
function navigationEditorGroupsForOrder(source, labels) {
    var groups = navigationGroupsForOrder(source, labels)
    var result = []
    var standaloneItems = []
    for (var groupIndex = 0; groupIndex < groups.length; ++groupIndex) {
        var group = groups[groupIndex]
        if (group && group.standalone === true) {
            var items = Array.isArray(group.items) ? group.items : []
            for (var itemIndex = 0; itemIndex < items.length; ++itemIndex) {
                var item = items[itemIndex]
                if (!item) continue
                standaloneItems.push({
                    id: item.id,
                    label: item.label,
                    groupId: "standalone-pages",
                    canonicalGroupId: item.canonicalGroupId
                })
            }
        } else if (group) {
            result.push(group)
        }
    }
    if (standaloneItems.length > 0) {
        result.push({
            id: "standalone-pages",
            label: "Вне папок",
            symbol: "◦",
            description: "Отдельные вкладки без папок. Их порядок можно менять перетаскиванием.",
            standalone: true,
            items: standaloneItems
        })
    }
    return result
}

// Hierarchical navigation order. Folder/frame order and page membership/order
// are independently customizable. TAB_DEFINITIONS remains the canonical list
// of valid stable page IDs and their initial/default group assignments.
function defaultNavigationOrder() {
    var groupOrder = []
    var pagesByGroup = {}
    for (var groupIndex = 0; groupIndex < NAVIGATION_GROUPS.length; ++groupIndex) {
        var groupId = NAVIGATION_GROUPS[groupIndex].id
        groupOrder.push(groupId)
        pagesByGroup[groupId] = []
    }
    for (var pageIndex = 0; pageIndex < TAB_DEFINITIONS.length; ++pageIndex) {
        var page = TAB_DEFINITIONS[pageIndex]
        if (pagesByGroup[page.groupId])
            pagesByGroup[page.groupId].push(page.id)
    }
    return { groupOrder: groupOrder, pagesByGroup: pagesByGroup, standalonePages: [] }
}

function normalizeNavigationOrder(source) {
    var defaults = defaultNavigationOrder()
    var input = source && typeof source === "object" && !Array.isArray(source) ? source : {}
    var result = { groupOrder: [], pagesByGroup: {}, standalonePages: [] }
    var seenGroups = {}
    var validPages = {}
    for (var definitionIndex = 0; definitionIndex < TAB_DEFINITIONS.length; ++definitionIndex)
        validPages[TAB_DEFINITIONS[definitionIndex].id] = true
    var candidateStandalone = Array.isArray(input.standalonePages) ? input.standalonePages : []
    var candidateStandaloneSet = {}
    for (var candidateStandaloneIndex = 0; candidateStandaloneIndex < candidateStandalone.length; ++candidateStandaloneIndex) {
        var candidateStandaloneId = candidateStandalone[candidateStandaloneIndex]
        if (typeof candidateStandaloneId === "string" && Object.prototype.hasOwnProperty.call(validPages, candidateStandaloneId))
            candidateStandaloneSet[candidateStandaloneId] = true
    }
    var savedGroupOrder = Array.isArray(input.groupOrder) ? input.groupOrder : []
    for (var groupIndex = 0; groupIndex < savedGroupOrder.length; ++groupIndex) {
        var groupId = savedGroupOrder[groupIndex]
        if (typeof groupId !== "string" || seenGroups[groupId])
            continue
        var isFolderGroup = Object.prototype.hasOwnProperty.call(defaults.pagesByGroup, groupId)
        var standalonePageIdForGroup = groupId.indexOf("standalone:") === 0 ? groupId.slice("standalone:".length) : ""
        var isStandaloneGroup = standalonePageIdForGroup !== "" && candidateStandaloneSet[standalonePageIdForGroup] === true
        if (!isFolderGroup && !isStandaloneGroup)
            continue
        seenGroups[groupId] = true
        result.groupOrder.push(groupId)
    }
    for (var defaultGroupIndex = 0; defaultGroupIndex < defaults.groupOrder.length; ++defaultGroupIndex) {
        var fallbackGroupId = defaults.groupOrder[defaultGroupIndex]
        if (!seenGroups[fallbackGroupId]) result.groupOrder.push(fallbackGroupId)
    }

    var savedPages = input.pagesByGroup && typeof input.pagesByGroup === "object" && !Array.isArray(input.pagesByGroup)
        ? input.pagesByGroup : {}
    // Bar is now a folder containing several stable child pages. Keep the
    // folder while at least one child remains there or a newly introduced child
    // is absent from an older snapshot and will be restored to its default slot.
    // Only remove the folder when every Bar page was explicitly moved elsewhere.
    var barPageIds = ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"]
    var savedBarItems = Array.isArray(savedPages.bar) ? savedPages.bar : []
    var barHasDefaultMembers = false
    for (var barPageIndex = 0; barPageIndex < barPageIds.length; ++barPageIndex) {
        var barPageId = barPageIds[barPageIndex]
        if (savedBarItems.indexOf(barPageId) >= 0) {
            barHasDefaultMembers = true
            break
        }
        var assignedElsewhere = candidateStandaloneSet[barPageId] === true
        for (var savedPageGroupId in savedPages) {
            if (savedPageGroupId === "bar" || !Object.prototype.hasOwnProperty.call(savedPages, savedPageGroupId))
                continue
            var savedPageGroupItems = Array.isArray(savedPages[savedPageGroupId]) ? savedPages[savedPageGroupId] : []
            if (savedPageGroupItems.indexOf(barPageId) >= 0) {
                assignedElsewhere = true
                break
            }
        }
        if (!assignedElsewhere) {
            barHasDefaultMembers = true
            break
        }
    }

    // v2268 stored Bar preferences inside Modules. Preserve the user's existing
    // group order, inserting the Bar folder beside Launcher when it is missing.
    // A folder is omitted only when all seven child pages were explicitly moved.
    if (savedGroupOrder.indexOf("bar") < 0) {
        var missingBarIndex = result.groupOrder.indexOf("bar")
        if (missingBarIndex >= 0) {
            result.groupOrder.splice(missingBarIndex, 1)
            if (barHasDefaultMembers) {
                var launcherGroupIndex = result.groupOrder.indexOf("launcher")
                result.groupOrder.splice(launcherGroupIndex >= 0 ? launcherGroupIndex + 1 : result.groupOrder.length, 0, "bar")
            }
        }
    } else if (!barHasDefaultMembers) {
        var emptyBarGroupIndex = result.groupOrder.indexOf("bar")
        if (emptyBarGroupIndex >= 0) result.groupOrder.splice(emptyBarGroupIndex, 1)
    }
    var seenPages = {}
    for (var pageGroupIndex = 0; pageGroupIndex < defaults.groupOrder.length; ++pageGroupIndex) {
        var pageGroupId = defaults.groupOrder[pageGroupIndex]
        var pages = []
        var candidatePages = Array.isArray(savedPages[pageGroupId]) ? savedPages[pageGroupId] : []
        for (var candidateIndex = 0; candidateIndex < candidatePages.length; ++candidateIndex) {
            var pageId = candidatePages[candidateIndex]
            if (typeof pageId !== "string" || !Object.prototype.hasOwnProperty.call(validPages, pageId)
                    || Object.prototype.hasOwnProperty.call(seenPages, pageId))
                continue
            seenPages[pageId] = true
            pages.push(pageId)
        }
        result.pagesByGroup[pageGroupId] = pages
    }

    // Standalone pages are explicit top-level items, not one-page folders.
    // Prefer an already accepted folder membership if a stale/corrupt snapshot
    // lists the same page in both places.
    for (var standaloneIndex = 0; standaloneIndex < candidateStandalone.length; ++standaloneIndex) {
        var standalonePageId = candidateStandalone[standaloneIndex]
        if (typeof standalonePageId !== "string"
                || !Object.prototype.hasOwnProperty.call(validPages, standalonePageId)
                || Object.prototype.hasOwnProperty.call(seenPages, standalonePageId))
            continue
        seenPages[standalonePageId] = true
        result.standalonePages.push(standalonePageId)
    }

    // Any page omitted by a partial/old profile returns to its canonical
    // default group. This preserves forward compatibility and guarantees that
    // every registered page appears exactly once after normalization.
    for (var fallbackPageIndex = 0; fallbackPageIndex < TAB_DEFINITIONS.length; ++fallbackPageIndex) {
        var fallbackPage = TAB_DEFINITIONS[fallbackPageIndex]
        if (!seenPages[fallbackPage.id]) {
            result.pagesByGroup[fallbackPage.groupId].push(fallbackPage.id)
            seenPages[fallbackPage.id] = true
        }
    }

    // Each extracted page occupies its own sortable top-level slot beside
    // folders. Older profiles have standalonePages but no matching groupOrder
    // token, so append only those missing tokens after the legacy folder order.
    var normalizedTopLevelOrder = []
    var seenStandaloneTokens = {}
    for (var topLevelIndex = 0; topLevelIndex < result.groupOrder.length; ++topLevelIndex) {
        var topLevelId = result.groupOrder[topLevelIndex]
        if (topLevelId.indexOf("standalone:") === 0) {
            var standaloneId = topLevelId.slice("standalone:".length)
            if (result.standalonePages.indexOf(standaloneId) < 0 || seenStandaloneTokens[standaloneId])
                continue
            seenStandaloneTokens[standaloneId] = true
        }
        normalizedTopLevelOrder.push(topLevelId)
    }
    for (var standaloneTokenIndex = 0; standaloneTokenIndex < result.standalonePages.length; ++standaloneTokenIndex) {
        var missingStandaloneId = result.standalonePages[standaloneTokenIndex]
        if (!seenStandaloneTokens[missingStandaloneId]) {
            normalizedTopLevelOrder.push("standalone:" + missingStandaloneId)
            seenStandaloneTokens[missingStandaloneId] = true
        }
    }
    result.groupOrder = normalizedTopLevelOrder
    return result
}

// Convert the former flat order into the new object. Legacy ordering only
// represented per-page order because frame order was fixed, so frame order
// starts with the historic default and page order is retained within groups.
function navigationOrderFromLegacyTabOrder(source) {
    var defaults = defaultNavigationOrder()
    var result = { groupOrder: defaults.groupOrder.slice(), pagesByGroup: {} }
    var seen = {}
    for (var groupIndex = 0; groupIndex < defaults.groupOrder.length; ++groupIndex)
        result.pagesByGroup[defaults.groupOrder[groupIndex]] = []

    var candidateIds = Array.isArray(source) ? source : []
    for (var candidateIndex = 0; candidateIndex < candidateIds.length; ++candidateIndex) {
        var pageId = candidateIds[candidateIndex]
        if (typeof pageId !== "string" || seen[pageId]) continue
        var groupId = navigationGroupIdForTabId(pageId)
        if (!result.pagesByGroup[groupId]) continue
        seen[pageId] = true
        result.pagesByGroup[groupId].push(pageId)
    }
    for (var fallbackGroupIndex = 0; fallbackGroupIndex < defaults.groupOrder.length; ++fallbackGroupIndex) {
        var fallbackGroupId = defaults.groupOrder[fallbackGroupIndex]
        var allowed = defaults.pagesByGroup[fallbackGroupId]
        for (var fallbackIndex = 0; fallbackIndex < allowed.length; ++fallbackIndex) {
            var fallbackPageId = allowed[fallbackIndex]
            if (!seen[fallbackPageId]) result.pagesByGroup[fallbackGroupId].push(fallbackPageId)
        }
    }
    return normalizeNavigationOrder(result)
}

function flattenNavigationOrder(source) {
    var normalized = normalizeNavigationOrder(source)
    var result = []
    for (var groupIndex = 0; groupIndex < normalized.groupOrder.length; ++groupIndex) {
        var groupId = normalized.groupOrder[groupIndex]
        if (groupId.indexOf("standalone:") === 0) {
            var standalonePageId = groupId.slice("standalone:".length)
            if (normalized.standalonePages.indexOf(standalonePageId) >= 0)
                result.push(standalonePageId)
            continue
        }
        var pages = normalized.pagesByGroup[groupId] || []
        for (var pageIndex = 0; pageIndex < pages.length; ++pageIndex)
            result.push(pages[pageIndex])
    }
    return result
}

function navigationGroupIdForTabIdInOrder(source, id) {
    var pageId = String(id === undefined || id === null ? "" : id)
    var normalized = normalizeNavigationOrder(source)
    if (normalized.standalonePages.indexOf(pageId) >= 0)
        return "standalone:" + pageId
    for (var groupIndex = 0; groupIndex < normalized.groupOrder.length; ++groupIndex) {
        var groupId = normalized.groupOrder[groupIndex]
        var pages = normalized.pagesByGroup[groupId] || []
        if (pages.indexOf(pageId) >= 0)
            return groupId
    }
    return navigationGroupIdForTabId(pageId)
}

// Keep the individual standalone tokens in the top-level groupOrder slots
// while matching their identity order to standalonePages. This is used when
// standalone pages are reordered inside their dedicated page-order list.
function syncStandaloneTokensToPageOrder(order) {
    if (!order || !Array.isArray(order.groupOrder) || !Array.isArray(order.standalonePages))
        return order
    var positions = []
    for (var i = 0; i < order.groupOrder.length; ++i) {
        var id = order.groupOrder[i]
        if (typeof id === "string" && id.indexOf("standalone:") === 0)
            positions.push(i)
    }
    var groupOrder = order.groupOrder.slice()
    for (var slot = 0; slot < positions.length; ++slot) {
        if (slot < order.standalonePages.length)
            groupOrder[positions[slot]] = "standalone:" + order.standalonePages[slot]
    }
    for (var missing = positions.length; missing < order.standalonePages.length; ++missing)
        groupOrder.push("standalone:" + order.standalonePages[missing])
    order.groupOrder = groupOrder
    return order
}

// Move a page into the top-level standalone list immediately before or after
// another standalone page. This also reorders two already-extracted pages.
// Returning null signals an invalid target or a no-op drag.
function movePageToStandaloneRelativeTo(source, pageIdValue, targetPageIdValue, afterTarget) {
    var pageId = String(pageIdValue === undefined || pageIdValue === null ? "" : pageIdValue)
    var targetPageId = String(targetPageIdValue === undefined || targetPageIdValue === null ? "" : targetPageIdValue)
    if (!pageMetadataForId(pageId) || !pageMetadataForId(targetPageId) || pageId === targetPageId)
        return null

    var order = normalizeNavigationOrder(source)
    var standalonePages = order.standalonePages.slice()
    var targetIndex = standalonePages.indexOf(targetPageId)
    if (targetIndex < 0)
        return null

    var sourceGroupId = navigationGroupIdForTabIdInOrder(order, pageId)
    if (sourceGroupId === "standalone:" + pageId) {
        var sourceIndex = standalonePages.indexOf(pageId)
        if (sourceIndex < 0)
            return null
        var insertion = targetIndex + (afterTarget === true ? 1 : 0)
        if (sourceIndex < insertion)
            insertion -= 1
        insertion = Math.max(0, Math.min(standalonePages.length - 1, insertion))
        if (insertion === sourceIndex)
            return null
        var movedPage = standalonePages.splice(sourceIndex, 1)[0]
        standalonePages.splice(insertion, 0, movedPage)
        order.standalonePages = standalonePages
        syncStandaloneTokensToPageOrder(order)
    } else {
        var sourcePages = (order.pagesByGroup[sourceGroupId] || []).slice()
        var sourceIndexInGroup = sourcePages.indexOf(pageId)
        if (sourceIndexInGroup < 0)
            return null
        sourcePages.splice(sourceIndexInGroup, 1)
        order.pagesByGroup[sourceGroupId] = sourcePages
        var destination = targetIndex + (afterTarget === true ? 1 : 0)
        standalonePages.splice(destination, 0, pageId)
        var targetToken = "standalone:" + targetPageId
        var targetTokenIndex = order.groupOrder.indexOf(targetToken)
        if (targetTokenIndex < 0)
            return null
        order.groupOrder.splice(targetTokenIndex + (afterTarget === true ? 1 : 0), 0, "standalone:" + pageId)
    }

    order.standalonePages = standalonePages
    return normalizeNavigationOrder(order)
}

// Reorder an already-standalone page by its final index after drag removal.
// Returning null signals an invalid source, destination, or no-op move.
function moveStandalonePageToIndex(source, pageIdValue, toIndexValue) {
    var pageId = String(pageIdValue === undefined || pageIdValue === null ? "" : pageIdValue)
    var order = normalizeNavigationOrder(source)
    if (navigationGroupIdForTabIdInOrder(order, pageId) !== "standalone:" + pageId)
        return null
    var standalonePages = order.standalonePages.slice()
    var fromIndex = standalonePages.indexOf(pageId)
    var toIndex = Number(toIndexValue)
    if (fromIndex < 0 || !isFinite(toIndex) || Math.floor(toIndex) !== toIndex
            || toIndex < 0 || toIndex >= standalonePages.length || fromIndex === toIndex)
        return null
    var moved = standalonePages.splice(fromIndex, 1)[0]
    standalonePages.splice(toIndex, 0, moved)
    order.standalonePages = standalonePages
    syncStandaloneTokensToPageOrder(order)
    return normalizeNavigationOrder(order)
}

function navigationGroupIdForTabId(id) {
    var pageId = String(id === undefined || id === null ? "" : id)
    for (var i = 0; i < TAB_DEFINITIONS.length; ++i) {
        if (TAB_DEFINITIONS[i].id === pageId)
            return TAB_DEFINITIONS[i].groupId
    }
    return "general"
}

function navigationGroupLabelForTabId(id) {
    var groupId = navigationGroupIdForTabId(id)
    var group = navigationGroupForId(groupId)
    return group ? group.label : "Общие"
}

function navigationGroupLabelForTabIdInOrder(source, id) {
    var groupId = navigationGroupIdForTabIdInOrder(source, id)
    var group = navigationGroupForId(groupId)
    return group ? group.label : (String(groupId).indexOf("standalone:") === 0 ? "Вне папки" : "Общие")
}

function navigationGroupForId(id) {
    var groupId = String(id === undefined || id === null ? "" : id)
    for (var i = 0; i < NAVIGATION_GROUPS.length; ++i) {
        if (NAVIGATION_GROUPS[i].id === groupId) {
            return {
                id: NAVIGATION_GROUPS[i].id,
                label: NAVIGATION_GROUPS[i].label,
                symbol: NAVIGATION_GROUPS[i].symbol,
                description: NAVIGATION_GROUPS[i].description || ""
            }
        }
    }
    return null
}

function groupedTabOrder(order) {
    var source = Array.isArray(order) ? order : []
    var result = []
    for (var groupIndex = 0; groupIndex < NAVIGATION_GROUPS.length; ++groupIndex) {
        var groupId = NAVIGATION_GROUPS[groupIndex].id
        for (var itemIndex = 0; itemIndex < source.length; ++itemIndex) {
            var pageId = String(source[itemIndex])
            if (navigationGroupIdForTabId(pageId) === groupId)
                result.push(pageId)
        }
    }
    return result
}

function otherPageDefinitions() {
    return OTHER_PAGE_DEFINITIONS.slice()
}

function pageForId(id) {
    var pageId = String(id === undefined || id === null ? "" : id)
    for (var i = 0; i < OTHER_PAGE_DEFINITIONS.length; ++i) {
        if (OTHER_PAGE_DEFINITIONS[i].id === pageId)
            return OTHER_PAGE_DEFINITIONS[i]
    }
    return null
}

function hasOtherPageId(id) {
    return pageForId(id) !== null
}

// Alternate user wording for each settings subsection. Arrays follow the
// canonical subtab order below; keep aliases narrow enough to avoid making
// unrelated controls match generic words such as "время" or "цвет".
var SUBTAB_KEYWORDS = {
    modules: [
        ["включение и отключение модулей", "видимость виджетов", "настройки встроенных модулей"],
        ["порядок наложения", "слои bottom", "z-order", "порядок сверху вниз", "перетаскивание модулей", "какой виджет поверх другого"]
    ],
    bar: [],
    barApplications: [],
    barKeyboard: [],
    barUpdates: [],
    barGmail: [],
    barTray: [],
    barWidgets: [],
    hotkeys: [
        ["показать или скрыть лаунчер", "открыть лаунчер", "переключение вкладок лаунчера", "избранное эмодзи", "команда nix", "добавить пакет"],
        ["открыть настройки", "закрыть окно настроек", "поиск настроек", "следующее совпадение", "перемещение окна настроек"],
        ["открыть dashboard", "панель dashboard", "история уведомлений", "открыть историю уведомлений", "открыть историю", "вернуться из истории", "закрыть dashboard", "редактирование карточек", "режим редактирования карточек", "не беспокоить", "dnd", "режим тишины", "переключить уведомления"],
        ["открыть окно питания", "закрыть окно питания", "показать меню питания"]
    ],
    general: [
        ["наборы настроек", "предустановки", "переключить профиль", "presets"],
        ["файлы настроек", "каталог конфигурации", "пути хранения", "директории данных"]
    ],
    timers: [
        ["настройки таймера", "длительность отсчета", "запуск и пауза", "действия мыши", "лкм", "скм", "пкм", "левая кнопка мыши", "средняя кнопка мыши", "правая кнопка мыши", "пауза по клику", "ничего не делать", "увеличить время", "уменьшить время"],
        ["окно завершения", "таймер закончился", "сигнал завершения"],
        ["значки таймера", "символы таймера"],
        ["расположение элементов", "порядок элементов", "разметка таймера"],
        ["эффекты таймера", "движение элементов"],
        ["дополнительные режимы", "действия таймера", "опции обратного отсчета"],
        ["расписание таймеров", "запланированный таймер", "повторяющийся таймер", "будни", "дни недели", "одноразовый таймер", "отложенный таймер", "таймер по дате"]
    ],
    player: [
        ["музыкальный плеер", "воспроизведение трека", "медиаплеер"],
        ["пауза при тишине", "беззвучный режим", "тишина"],
        ["остаток трека", "время до конца", "сколько осталось играть"],
        ["название трека", "исполнитель", "альбом", "обложка метаданных"],
        ["значки плеера", "кнопки управления музыкой"],
        ["полоса воспроизведения", "позиция трека", "seek bar"],
        ["обложка альбома", "album art", "изображение трека"],
        ["эффекты плеера", "анимация воспроизведения"]
    ],
    weather: [
        ["источник прогноза", "местоположение погоды", "город погоды"],
        ["текущая температура", "сейчас на улице", "ощущается как", "ветер и давление"],
        ["почасовой прогноз", "погода по часам", "температура каждый час"],
        ["прогноз на несколько дней", "погода на неделю", "дневной прогноз"],
        ["погодные эффекты", "анимация погоды"]
    ],
    cava: [
        ["визуализатор звука", "аудиоспектр", "режим спектра"],
        ["число полос", "частотные полосы", "столбики эквалайзера"],
        ["анимация спектра", "плавность полос"]
    ],
    cpuRam: [
        ["процессор и оперативная память", "нагрузка системы", "монитор ресурсов"],
        ["график процессора", "история загрузки cpu", "линия нагрузки"],
        ["топ процессов", "самые прожорливые приложения", "нагрузка приложений", "список процессов"],
        ["эффекты графика cpu", "анимация процессора"]
    ],
    network: [
        ["частота обновления сети", "интервал опроса", "скорость обновления статистики"],
        ["интернет и подключения", "сетевые интерфейсы", "wifi и ethernet"],
        ["анимация сетевых индикаторов", "движение скорости сети"]
    ],
    volume: [
        ["значки звука", "иконки громкости"],
        ["общий уровень звука", "устройство вывода", "динамики и наушники"],
        ["индикаторы уровня", "полоса громкости", "звуковые полосы"],
        ["аудиопотоки", "приложения со звуком", "громкость отдельных программ"],
        ["адаптивный размер звука", "подстройка громкости"],
        ["анимация громкости", "эффекты аудио"]
    ],
    calendar: [
        ["расположение календаря", "сетка дат", "вид календаря"],
        ["цвета календаря", "выделение дат", "цвет событий"],
        ["метки заметок", "значки событий", "маркеры дат"],
        ["анимация календаря", "переходы между месяцами"]
    ],
    settingsWindow: [
        ["интерфейс окна", "внешний вид настроек", "размеры панели"],
        ["размер и поведение окна", "позиция окна", "геометрия настроек"],
        ["вкладки настроек", "группы навигации", "свернуть разделы"]
    ],
    mopidy: [
        ["подключение к mopidy", "музыкальный сервер", "адрес сервера"],
        ["время воспроизведения", "длительность трека"],
        ["иконки mopidy", "значки состояния"],
        ["пустой плеер", "сервер недоступен", "нет музыки"],
        ["анимация mopidy", "эффекты музыкального сервера"],
        ["действия мыши mopidy", "действия мыши", "настройки кликов mopidy", "лкм скм пкм"]
    ],
    launcher: [
        ["общие настройки лаунчера", "запускалка", "поведение меню"],
        ["навигация по лаунчеру", "переключение разделов", "клавиши перемещения"],
        ["оформление лаунчера", "внешний вид меню"],
        ["поиск в лаунчере", "поисковая строка меню"]
    ],
    launcherSearch: [
        ["поиск программ", "список приложений для поиска"],
        ["поиск команд", "действия в поиске"],
        ["внешний вид результатов", "схемы поиска"],
        ["поиск фоновых изображений", "обои в поиске"]
    ],
    launcherActions: [
        ["переходы лаунчера", "переключение страниц"],
        ["инструменты лаунчера", "калькулятор", "командные инструменты"],
        ["пользовательские команды", "свои действия", "кастомные действия"]
    ],
    notifications: [
        ["поведение всплывающих сообщений", "таймаут уведомлений", "очередь уведомлений"],
        ["внешний вид уведомлений", "карточки сообщений", "иконки и изображения уведомлений"],
        ["позиция уведомлений", "координаты уведомлений", "размер и отступы уведомлений"],
        ["анимация всплывающих окон", "появление уведомлений"]
    ],
    notificationsDnd: [
        ["исключения приложений", "правила приложений", "разрешить уведомления", "блокировать приложения", "поиск установленных приложений", "не беспокоить", "dnd"],
        ["история уведомлений", "срок хранения", "лимит записей", "очистка истории", "игнорировать историю", "хранение уведомлений"]
    ],
    osd: [
        ["экранный индикатор громкости", "osd звука", "mute и процент громкости"],
        ["экранный индикатор плеера", "смена трека", "обложка и исполнитель"],
        ["osd не беспокоить", "индикатор dnd", "состояние режима тишины"]
    ]
}

// Subtab IDs mirror the existing stable page + local index route. They are
// metadata identifiers only: persistence and navigation still use page IDs
// plus the established subtab index, so no stored settings are migrated.
function subTabMetadataForPageId(id) {
    var page = pageForId(id)
    if (!page) {
        var pageId = String(id === undefined || id === null ? "" : id)
        for (var tabIndex = 0; tabIndex < TAB_DEFINITIONS.length; ++tabIndex) {
            if (TAB_DEFINITIONS[tabIndex].id === pageId) {
                page = TAB_DEFINITIONS[tabIndex]
                break
            }
        }
    }
    if (!page || !Array.isArray(page.subTabs))
        return []
    var result = []
    for (var i = 0; i < page.subTabs.length; ++i) {
        var label = String(page.subTabs[i])
        var slug = label.toLocaleLowerCase().replace(/ё/g, "е")
            .replace(/[^a-zа-я0-9]+/g, "-").replace(/^-+|-+$/g, "")
        var pageKeywords = SUBTAB_KEYWORDS[page.id]
        var aliases = pageKeywords && Array.isArray(pageKeywords[i]) ? pageKeywords[i].slice() : []
        result.push({
            id: page.id + "." + (slug || ("subtab-" + String(i))),
            index: i,
            label: label,
            keywords: aliases
        })
    }
    return result
}

function subtabsForPageId(id) {
    var metadata = subTabMetadataForPageId(id)
    var labels = []
    for (var i = 0; i < metadata.length; ++i)
        labels.push(metadata[i].label)
    return labels
}

function pageMetadataForId(id) {
    var pageId = String(id === undefined || id === null ? "" : id)
    var tab = null
    for (var i = 0; i < TAB_DEFINITIONS.length; ++i) {
        if (TAB_DEFINITIONS[i].id === pageId) {
            tab = TAB_DEFINITIONS[i]
            break
        }
    }
    if (!tab)
        return null

    var route = pageForId(pageId)
    var group = navigationGroupForId(tab.groupId)
    return {
        id: tab.id,
        defaultLabel: tab.defaultLabel,
        label: tab.defaultLabel,
        groupId: tab.groupId,
        navigationGroupLabel: group ? group.label : "Общие",
        navigationGroupDescription: group ? group.description : "",
        description: tab.description || "",
        keywords: Array.isArray(tab.keywords) ? tab.keywords.slice() : [],
        saveScope: route ? (route.saveScope || "") : "",
        subTabs: subTabMetadataForPageId(pageId),
        hasSharedPageRoute: route !== null
    }
}

function pageMetadataCatalog() {
    var result = []
    for (var i = 0; i < TAB_DEFINITIONS.length; ++i) {
        var metadata = pageMetadataForId(TAB_DEFINITIONS[i].id)
        if (metadata)
            result.push(metadata)
    }
    return result
}

function saveScopeForPageId(id, subIndex) {
    var metadata = pageMetadataForId(id)
    if (!metadata || !metadata.hasSharedPageRoute)
        return ""
    return metadata.saveScope || ""
}
