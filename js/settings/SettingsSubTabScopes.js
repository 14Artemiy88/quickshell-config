.pragma library

// Exact sparse-key selectors for visible Settings subtabs and standalone page sections.
// The shared helper keeps the production selectors directly testable in QML.
function changeSpec(pageId, sub) {
        var specs = {
            "modules": [
                null,
                { keys: ["moduleBottomOrder"] }
            ],
            "bar": [
                { nested: { barSettings: ["orientation", "widgetOrder"] } }
            ],
            "barApplications": [
                { nested: { barSettings: ["showApplications", "showMinimized", "currentDesktopOnly", "groupApplications", "applicationIconSize", "showWindowCount", "showActiveIndicator"] } }
            ],
            "barKeyboard": [
                { nested: { barSettings: ["showKeyboardLayout", "keyboardIcons", "keyboardIconFonts", "keyboardIconSize", "keyboardIconColor", "keyboardIconX", "keyboardIconY"] } }
            ],
            "barUpdates": [
                { nested: { barSettings: ["showUpdates", "updatesIcon", "updatesIconEnabled", "updatesIconSize", "updatesIconColor", "updatesIconX", "updatesIconY"] } }
            ],
            "barGmail": [
                { keys: ["gmailCountFont"], nested: {
                    barSettings: ["showGmail", "gmailIcon", "gmailIconEnabled", "gmailIconSize", "gmailIconColor", "gmailIconX", "gmailIconY", "gmailCountFont", "gmailCountFontSize", "gmailCountTextColor", "gmailCountTextX", "gmailCountTextY"],
                    textStyleOutlineSettings: ["gmailCountFont"]
                } }
            ],
            "barTray": [
                { nested: { barSettings: ["showSystemTray", "systemTrayMenuFont", "systemTrayMenuFontSize", "systemTrayMenuHorizontalPadding", "systemTrayMenuVerticalPadding", "systemTrayMenuOffset"] } }
            ],
            "barWidgets": [
                { nested: { barSettings: ["showCustomWidgets", "customWidgets"] } }
            ],
            "hotkeys": [
                { nested: { hotkeyBindings: ["shell.toggleLauncher", "launcher.tab.1", "launcher.tab.2", "launcher.tab.3", "launcher.tab.4", "launcher.tab.5", "launcher.tab.6", "launcher.tab.7", "launcher.tab.8", "launcher.tab.9", "launcher.tab.0", "launcher.showApps", "launcher.emoji.toggleFavorite", "launcher.nix.openAddCommand"] } },
                { nested: { hotkeyBindings: ["shell.openSettings", "settings.exitMoveMode", "settings.close", "settings.search.next", "settings.search.previous"] } },
                { nested: { hotkeyBindings: ["shell.openDashboard", "dashboard.openNotificationHistory", "dashboard.backOrClose", "dashboard.toggleCardEditMode", "shell.toggleDnd"] } },
                { nested: { hotkeyBindings: ["shell.togglePowerWindow", "powerWindow.close"] } }
            ],
            "time": [
                { keys: ["clockMouseLeftAction", "clockMouseMiddleAction", "clockMouseRightAction"] }
            ],
            "timers": [
                { keys: ["timerPresetDefaults", "timerRandomColorMode", "timerRandomColorMin", "timerRandomColorMax", "timerMouseLeftAction", "timerMouseMiddleAction", "timerMouseRightAction", "timerMouseAdjustStep"] },
                { prefixes: ["timerFinished"], keys: ["timerRemainingNotificationEnabled", "timerRemainingIndicatorStyle", "timerRemainingIndicatorColor", "timerRemainingIndicatorDirection", "timerRemainingBackgroundMode", "timerRemainingBackgroundDirection", "timerRemainingNotificationCompact"] },
                { prefixes: ["timerIcon", "timerAlarmIcon"], keys: ["timerIconOrder"] },
                { keys: ["timerElapsedFont", "timerElapsedFontSize", "timerElapsedColor", "timerElapsedX", "timerElapsedY", "timerCommentFont", "timerCommentFontSize", "timerCommentColor", "timerCommentX", "timerCommentY", "timerMinHeight", "timerRowRightMargin", "timerRowSpacing", "timerRowTopMargin", "timerWheelStep", "timerCommentAlignFurthest", "timerCommentGap", "timerCommentMaxLength", "timerCommentWidth"] },
                { prefixes: ["animationTimer", "timerButton"], exclude: ["animationTimerMorphEnabled", "animationTimerOptionsVisibilityStyle", "animationTimerOptionsVisibilityProfile", "animationTimerOptionsDuration"] },
                { prefixes: ["timerOptionsCommentIcon", "timerOptionsDurationIcon", "timerOptionsRefreshIcon", "timerOptionsPauseIcon", "timerOptionsColorIcon"], keys: ["timerOptionsActionIconOrder", "animationTimerOptionsVisibilityStyle", "animationTimerOptionsVisibilityProfile", "animationTimerOptionsDuration"] },
                null
            ],
            "player": [
                { keys: ["playerMouseLeftAction", "playerMouseMiddleAction", "playerMouseRightAction", "playerPriority", "playerUpdateInterval"] },
                { prefixes: ["playerSilence"], keys: ["playerFont"] },
                { prefixes: ["playerTime"] },
                { prefixes: ["playerMeta", "playerMetadata"], keys: ["playerBoldArtist", "playerTextOutlineColor", "playerTextOutlineWidth", "playerTextOutlineEnabled"] },
                { prefixes: ["playerNextIcon", "playerPausedIcon", "playerPlayingIcon"] },
                { prefixes: ["playerProgress"], keys: ["playerShowProgress"], nested: { colors: ["playerProgressFill", "playerProgressTrack"] } },
                { prefixes: ["playerCover"], nested: { colors: ["playerOverlay"] } },
                { keys: ["animationPlayerMorphDuration", "animationPlayerMorphProfile"] }
            ],
            "weather": [
                { keys: ["weatherMouseLeftAction", "weatherMouseMiddleAction", "weatherMouseRightAction", "weatherNowIntervalMinutes", "weatherHourlyIntervalMinutes", "weatherDailyIntervalMinutes", "weatherRetryDelayMinutes", "weatherManualRefreshCooldownSeconds", "weatherIconColor"] },
                { prefixes: ["weatherIcon", "weatherWind", "weatherArrow", "weatherTemp", "weatherPressure", "weatherDescription", "weatherNowTemperature", "weatherNowComfort", "weatherNowWindSpeed", "weatherNowWindUnit", "weatherNowPressure", "weatherNowPressureUnit", "weatherNowDescription", "weatherPlaceholder"], exclude: ["weatherIconColor"], keys: ["weatherComfortOffsetX", "weatherComfortOffsetY", "weatherComfortOutlineColor", "weatherComfortOutlineWidth", "weatherComfortY", "weatherMiddleBlockWidth", "weatherLeftBlockAlignment", "weatherMiddleBlockAlignment", "weatherRightBlockAlignment", "weatherShowComfort"] },
                { prefixes: ["weatherHourly"], exclude: ["weatherHourlyIntervalMinutes"] },
                { prefixes: ["weatherDaily"], exclude: ["weatherDailyIntervalMinutes"] },
                { keys: ["animationWeatherMorphDuration", "animationWeatherHourlyDuration", "animationWeatherMorphProfile"] }
            ],
            "cava": [
                { keys: ["cavaMouseLeftAction", "cavaMouseMiddleAction", "cavaMouseRightAction", "cavaMode", "cavaFramerate", "cavaHideWhenSilent", "cavaHideZeroBars"] },
                { keys: ["cavaBars", "cavaRowSpacing", "cavaBarWidthRatio", "cavaBarColor", "cavaBarOutlineColor", "cavaBarOutlineWidth"] },
                { keys: ["animationCavaMorphDuration", "animationCavaMorphProfile"] }
            ],
            "cpuRam": [
                { keys: ["cpuUpdateInterval", "cpuShowRam", "cpuBarDirection", "cpuBarLeftOffset", "cpuBarRadius", "cpuBarThickness", "cpuBarWidth", "cpuLabelLeftPadding", "cpuRowHeight", "cpuRowSpacing", "cpuCoreIcon", "cpuCoreIconSize", "cpuCoreIconColor", "cpuCoreIconX", "cpuCoreIconY", "cpuCoreIconEnabled", "cpuRamIcon", "cpuRamIconSize", "cpuRamIconColor", "cpuRamIconX", "cpuRamIconY", "cpuRamIconEnabled"] },
                { prefixes: ["cpuGraph"] },
                { prefixes: ["topApps"], nested: { colors: ["topAppsCpuBarColor", "topAppsCpuBarTrackColor", "topAppsRamBarColor", "topAppsRamBarTrackColor"] } },
                { keys: ["animationCpuMorphDuration", "animationCpuMorphProfile"] }
            ],
            "network": [
                { keys: ["systemMonitorInterval", "networkPersistTotalsAcrossReboots"] },
                { prefixes: ["network"], keys: ["networksAlwaysVisible"], nested: { colors: ["networkUpload", "networkDownload"] } },
                { keys: ["animationNetworkVisibilityStyle", "animationNetworkVisibilityProfile", "animationNetworkVisibilityDuration", "animationNetworkMorphDuration", "animationNetworkMorphProfile"] }
            ],
            "volume": [
                { keys: [
                    "volumeMouseLeftAction", "volumeMouseMiddleAction", "volumeMouseRightAction", "volumeIcon", "volumeIconSize", "volumeIconColor", "volumeIconX", "volumeIconY", "volumeIconEnabled",
                    "volumeMutedIcon", "volumeMutedIconSize", "volumeMutedIconColor", "volumeMutedIconX", "volumeMutedIconY", "volumeMutedIconEnabled"
                ] },
                { keys: ["volumeUpdateInterval", "volumeShowStreams", "volumeMaxHeight", "volumeMinHeight"] },
                { prefixes: ["volumeMainTrack", "volumeStreamTrack", "volumeTrack"], keys: ["volumeMainIconWidth", "volumeMainRowHeight", "volumeStreamRowHeight", "volumeStreamSpacing", "volumeStreamLabelFont", "volumeStreamLabelFontSize", "volumeStreamLabelColor", "volumeStreamLabelX", "volumeStreamLabelY"], nested: { colors: ["volumeTrack", "volumeFill"] } },
                { prefixes: ["volumeStream"] , keys: ["volumeShowStreams"] },
                { keys: ["volumeMinHeight", "volumeMaxHeight", "volumeHorizontalPadding", "volumeVerticalPadding"] },
                { keys: ["animationVolumeStreamsVisibilityStyle", "animationVolumeStreamsVisibilityProfile", "animationVolumeMorphProfile", "volumeStreamsAnimationDuration"] }
            ],
            "osd": [
                { keys: ["volumeOsdCompactMode", "volumeOsdIntegrateWithNotifications", "volumeOsdEnabled", "volumeOsdHideDelay", "volumeOsdAnimationDuration", "volumeOsdShowAnimationStyle", "volumeOsdHideAnimationStyle", "animationVolumeOsdMorphProfile", "volumeOsdShowTimeoutIndicator", "volumeOsdTimeoutIndicatorColor", "volumeOsdTimeoutIndicatorStyle", "volumeOsdTimeoutIndicatorDirection", "volumeOsdTimeoutBackgroundMode", "volumeOsdTimeoutBackgroundDirection"] },
                { keys: ["playerOsdCompactMode", "playerOsdIntegrateWithNotifications", "playerOsdEnabled", "playerOsdHideDelay", "playerOsdAnimationDuration", "playerOsdShowAnimationStyle", "playerOsdHideAnimationStyle", "animationPlayerOsdMorphProfile", "playerOsdFallbackIcon", "playerOsdFallbackIconSize", "playerOsdFallbackIconColor", "playerOsdFallbackIconX", "playerOsdFallbackIconY", "playerOsdFallbackIconEnabled", "playerOsdShowTimeoutIndicator", "playerOsdTimeoutIndicatorColor", "playerOsdTimeoutIndicatorStyle", "playerOsdTimeoutIndicatorDirection", "playerOsdTimeoutBackgroundMode", "playerOsdTimeoutBackgroundDirection"] },
                { keys: ["notificationsDndOsdCompactMode", "notificationsDndOsdIntegrateWithNotifications", "notificationsDndOsdEnabled", "notificationsDndOsdHideDelay", "notificationsDndOsdAnimationDuration", "notificationsDndOsdShowAnimationStyle", "notificationsDndOsdHideAnimationStyle", "animationNotificationsDndOsdMorphProfile", "notificationsDndOsdShowTimeoutIndicator", "notificationsDndOsdTimeoutIndicatorColor", "notificationsDndOsdTimeoutIndicatorStyle", "notificationsDndOsdTimeoutIndicatorDirection", "notificationsDndOsdTimeoutBackgroundMode", "notificationsDndOsdTimeoutBackgroundDirection"] }
            ],
            "calendar": [
                { keys: ["calendarAlwaysVisible", "calendarNextIcon", "calendarNextSize", "calendarNextColor", "calendarNextX", "calendarNextY", "calendarNextEnabled", "calendarPreviousIcon", "calendarPreviousSize", "calendarPreviousColor", "calendarPreviousX", "calendarPreviousY", "calendarPreviousEnabled", "calendarTitleColor", "calendarTitleFont", "calendarTitleFontSize", "calendarTitleX", "calendarTitleY", "calendarDayColor", "calendarDayFont", "calendarDayFontSize", "calendarDayX", "calendarDayY", "calendarWeekdayColor", "calendarWeekdayFont", "calendarWeekdayFontSize", "calendarWeekdayX", "calendarWeekdayY"] },
                { keys: ["calendarAdjacentDaysColor", "calendarPastDaysColor", "calendarPastDaysColorEnabled", "calendarWeekendColor", "calendarNoteFrameColor"], nested: { colors: ["calendarBackground"] } },
                { prefixes: ["calendarNote"], keys: ["calendarNoteMarkerPosition", "calendarNoteMarkerStyle", "calendarNoteMarkerIcon", "calendarNoteMarkerIconSize", "calendarNoteMarkerIconColor", "calendarNoteMarkerIconX", "calendarNoteMarkerIconY", "calendarNoteMarkerIconEnabled", "calendarNoteFrameColor"] },
                { prefixes: ["calendarMarkDayIcon"], keys: ["calendarMarkDayIcon", "calendarMarkDayIconSize", "calendarMarkDayIconColor", "calendarMarkDayIconX", "calendarMarkDayIconY"] },
                { prefixes: ["animationCalendar"] }
            ],
            "settingsWindow": [
                { keys: ["settingsFont", "settingsFontSize", "settingsFontScale", "settingsUiScale", "settingsShowDescriptions", "settingsDescriptionIcon", "settingsDescriptionIconSize", "settingsDescriptionIconColor", "settingsDescriptionIconX", "settingsDescriptionIconY", "settingsSidebarActiveTabStyle", "settingsSubTabActiveTabStyle", "settingsActiveTabColor", "settingsPadding", "settingsSpacing", "settingsSearchHighlightColor", "settingsSearchHighlightBorderWidth", "settingsSearchMatchCountFontSize"] },
                { keys: ["settingsGeometry", "settingsMonitorName", "settingsBackground", "settingsBorder", "animationSettingsVisibilityStyle", "animationSettingsVisibilityProfile"], nested: { colors: ["settingsBackground", "settingsBorder"], moduleBlurEnabled: ["settings"] } },
                { keys: ["settingsNavigationOrder", "settingsTabLabels"] }
            ],
            "mopidy": [
                { keys: ["mopidyAlbumBold", "mopidyAlbumSeparator", "mopidyBackground", "mopidyGroupAlbums", "mopidyHoverColor", "mopidyHoverMode", "mopidyShowTrackNumbers", "mopidyShowVolumePercent", "mopidyToggleWithPlayerRightClick", "mopidyVolumeStep", "mopidyBrowseCoverMode", "mopidyBrowseCoverKeepSelectedVisible"] },
                { prefixes: ["mopidyTrack", "mopidyArtist", "mopidyAlbum", "mopidyDuration", "mopidyQueueDuration", "mopidyVolumePercent"], keys: ["mopidyShowAlbumRemaining", "mopidyShowQueueTotalDuration", "mopidyShowTrackRemaining"] },
                { prefixes: ["mopidyAddIcon", "mopidyBrowseFolderIcon", "mopidyBrowseParentIcon", "mopidyBrowseTrackIcon", "mopidyClearIcon", "mopidyOpenAddIcon", "mopidyPlaylistDeleteIcon", "mopidyPlaylistHeaderDeleteIcon", "mopidyPlaylistRenameIcon", "mopidyRefreshIcon", "mopidyRepeatIcon", "mopidyShuffleIcon", "mopidyStopIcon", "mopidySwitchPlaylistIcon", "mopidyVolumeIcon"], keys: ["mopidyTopIconOrder", "mopidyHideTopPanel", "mopidyTopPanelHoverHeight", "mopidyTopPanelOffsetY", "mopidyControlIconColor", "mopidyShowBrowseParentIcon", "mopidyShowBrowseFolderIcon", "mopidyShowBrowseTrackIcon", "mopidyShowPlaylistRenameIcon", "mopidyShowPlaylistHeaderDeleteIcon"] },
                { prefixes: ["mopidyStatus", "mopidyDropAdd", "mopidyDropReplace"], keys: ["mopidyEmptyQueueText", "mopidyUnavailableText", "mopidyUnavailableMouseLeftAction", "mopidyUnavailableMouseMiddleAction", "mopidyUnavailableMouseRightAction", "mopidyDropAddText", "mopidyDropReplaceText"] },
                { keys: ["animationMopidyVisibilityStyle", "animationMopidyVisibilityProfile", "animationMopidyMorphDuration", "animationMopidyMorphProfile"] },
                { keys: ["mopidyQueueMouseLeftAction", "mopidyQueueMouseMiddleAction", "mopidyQueueMouseRightAction", "mopidyAlbumMouseLeftAction", "mopidyAlbumMouseMiddleAction", "mopidyAlbumMouseRightAction", "mopidyPlaylistItemMouseLeftAction", "mopidyPlaylistItemMouseMiddleAction", "mopidyPlaylistItemMouseRightAction", "mopidyBrowseItemMouseLeftAction", "mopidyBrowseItemMouseMiddleAction", "mopidyBrowseItemMouseRightAction", "mopidyPlaylistMouseLeftAction", "mopidyPlaylistMouseMiddleAction", "mopidyPlaylistMouseRightAction", "mopidySearchResultMouseLeftAction", "mopidySearchResultMouseMiddleAction", "mopidySearchResultMouseRightAction", "mopidyVolumeMouseLeftAction", "mopidyVolumeMouseMiddleAction", "mopidyVolumeMouseRightAction"] }
            ],
            "launcher": [
                { keys: ["launcherDefaultMode", "launcherShowResultCount"] },
                { keys: ["launcherVimKeybinds", "launcherShowNavigationHints", "launcherNavigationHintsHeight", "launcherNavigationHintsFont", "launcherNavigationHintsFontSize", "launcherNavigationHintsColor", "launcherNavigationHintsTextX", "launcherNavigationHintsTextY"] },
                { keys: ["launcherBackdropOpacity", "launcherBackground", "launcherItemHeight", "launcherItemRadius", "launcherRadius", "launcherSearchBackground", "launcherSearchFont", "launcherSearchFontSize", "launcherSearchTextColor", "launcherSearchTextX", "launcherSearchTextY", "launcherSearchHeight", "launcherSearchPlaceholder", "launcherSearchRadius", "launcherTitleBold", "launcherTitleColor", "launcherTitleFont", "launcherTitleFontSize", "launcherTitleX", "launcherTitleLetterSpacing", "launcherTitleText", "launcherTitleY"] },
                { keys: ["launcherCrossSearchCalculator", "launcherCrossSearchProjects", "launcherCrossSearchRunHistory"] }
            ],
            "launcherSearch": [
                { keys: ["launcherFuzzySearchApps"] },
                { keys: ["launcherFuzzySearchActions"] },
                { keys: ["launcherFuzzySearchSchemes", "launcherDynamicSchemeVariant"] },
                { keys: ["launcherFuzzySearchWallpapers", "launcherWallpaperDirectory", "launcherWallpaperDirectoryOverrides"] }
            ],
            "launcherActions": [
                { arrayContains: { launcherDisabledBuiltinActions: [
                    "tab.apps", "tab.run", "tab.windows", "tab.clipboard", "tab.power",
                    "tab.network", "tab.packages", "tab.pass", "tab.projects", "tab.calculator"
                ] } },
                { arrayContains: { launcherDisabledBuiltinActions: [
                    "tool.colorSchemes", "tool.schemeVariants", "tool.wallpapers", "tool.emoji", "tool.unicode", "tool.wallpaperDynamic", "tool.dashboard"
                ] } },
                { keys: ["launcherCustomActions"] }
            ],
            "notificationsDnd": [
                { keys: ["notificationsDndAllowedApps", "notificationsDndBlockedApps", "notificationsHistoryIgnoredApps"] },
                { keys: ["notificationsHistoryLimit", "notificationsHistoryRetentionDays"] }
            ],
            "notifications": [
                { keys: ["notificationsDoNotDisturb", "notificationsDefaultTimeout", "notificationsCriticalTimeout", "notificationsShowTimeoutIndicator", "notificationsTimeoutIndicatorColor", "notificationsTimeoutIndicatorStyle", "notificationsTimeoutIndicatorDirection", "notificationsTimeoutBackgroundMode", "notificationsTimeoutBackgroundDirection"] },
                { keys: ["notificationsCardSpacing", "notificationsImageHeight", "notificationsBackgroundColor", "notificationsSummaryFont", "notificationsSummaryFontSize", "notificationsSummaryColor", "notificationsSummaryX", "notificationsSummaryY", "notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameX", "notificationsAppNameY", "notificationsAppNameBold", "notificationsShowAppName", "notificationsLeadingVisualSize", "notificationsLeadingVisualRadius", "notificationsCardPadding", "notificationsCloseIcon", "notificationsCloseIconSize", "notificationsCloseIconColor", "notificationsCloseIconX", "notificationsCloseIconY", "notificationsCloseIconEnabled", "notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY", "notificationsShowAppIcon", "notificationsShowAppIconBackground", "notificationsShowBodyImages", "notificationsShowProgress"] },
                { keys: ["notificationsVerticalAnchor"] },
                { keys: ["animationNotificationsMorphDuration", "animationNotificationsMorphProfile", "animationNotificationsVisibilityStyle", "animationNotificationsVisibilityProfile"] }
            ]
        }
        var row = specs[String(pageId)]
        if (!row || Number(sub) < 0 || Number(sub) >= row.length) return null
        return row[Number(sub)]
    }

