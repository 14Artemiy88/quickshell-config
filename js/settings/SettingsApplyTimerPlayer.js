.pragma library

.import "../player/PlayerImage.js" as PlayerImage

.import "../timer/TimerMouseActions.js" as TimerMouseActions

function apply(Config, o, legacyTimerIconOrder) {
        // Configurable mouse actions use stable action IDs so profiles remain
        // independent from translated labels shown in Settings.
        var timerMouseActionFields = [
            ["timerMouseLeftAction", "options"],
            ["timerMouseMiddleAction", "delete"],
            ["timerMouseRightAction", "random_color"]
        ]
        for (var tmai = 0; tmai < timerMouseActionFields.length; ++tmai) {
            var actionKey = timerMouseActionFields[tmai][0]
            if (o[actionKey] !== undefined)
                Config[actionKey] = TimerMouseActions.normalizeAction(o[actionKey], timerMouseActionFields[tmai][1])
        }
        if (o.timerMouseAdjustStep !== undefined)
            Config.timerMouseAdjustStep = TimerMouseActions.normalizeAdjustStep(o.timerMouseAdjustStep)
        var moduleMouseActions = {
            cava: { left: "playback_toggle", middle: "none", right: "mopidy_toggle" },
            volume: { left: "none", middle: "none", right: "streams_toggle" },
            weather: { left: "none", middle: "none", right: "manual_refresh" },
            clock: { left: "calendar", middle: "none", right: "settings" },
            player: { left: "playback_toggle", middle: "none", right: "mopidy_toggle" },
            mopidyQueue: { left: "play_track", middle: "remove_track", right: "none" },
            mopidyAlbum: { left: "none", middle: "remove_album", right: "none" },
            mopidyPlaylistItem: { left: "add_track", middle: "remove_track", right: "add_track" },
            mopidyBrowseItem: { left: "navigate", middle: "none", right: "add_item" },
            mopidyPlaylist: { left: "open_playlist", middle: "delete_playlist", right: "add_playlist" },
            mopidySearchResult: { left: "add_track", middle: "none", right: "add_track" },
            mopidyVolume: { left: "toggle_mute", middle: "none", right: "none" },
            mopidyUnavailable: { left: "start_mopidy", middle: "start_mopidy", right: "start_mopidy" }
        }
        var moduleMouseValid = {
            cava: ["none", "playback_toggle", "mopidy_toggle"],
            volume: ["none", "streams_toggle"],
            weather: ["none", "manual_refresh"],
            clock: ["none", "calendar", "settings"],
            player: ["none", "playback_toggle", "mopidy_toggle"],
            mopidyQueue: ["none", "play_track", "remove_track"],
            mopidyAlbum: ["none", "remove_album"],
            mopidyPlaylistItem: ["none", "add_track", "remove_track"],
            mopidyBrowseItem: ["none", "navigate", "add_item"],
            mopidyPlaylist: ["none", "open_playlist", "add_playlist", "delete_playlist"],
            mopidySearchResult: ["none", "add_track"],
            mopidyVolume: ["none", "toggle_mute"],
            mopidyUnavailable: ["none", "start_mopidy"]
        }
        for (var mm = 0; mm < Object.keys(moduleMouseActions).length; ++mm) {
            var moduleId = Object.keys(moduleMouseActions)[mm]
            var buttons = ["left", "middle", "right"]
            for (var mb = 0; mb < buttons.length; ++mb) {
                var buttonId = buttons[mb]
                var field = moduleId + "Mouse" + buttonId.charAt(0).toUpperCase() + buttonId.slice(1) + "Action"
                if (o[field] !== undefined) {
                    var action = String(o[field])
                    Config[field] = moduleMouseValid[moduleId].indexOf(action) >= 0 ? action : moduleMouseActions[moduleId][buttonId]
                } else {
                    // Sparse profiles from before configurable module clicks do
                    // not contain these keys. Reapply the established defaults
                    // explicitly instead of inheriting a stale/empty runtime value.
                    Config[field] = moduleMouseActions[moduleId][buttonId]
                }
            }
        }

        // Timer tuning
        if (o.timerElapsedFont !== undefined) Config.timerElapsedFont = String(o.timerElapsedFont).replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        if (o.timerCommentFont !== undefined) Config.timerCommentFont = String(o.timerCommentFont).replace(/[\r\n\t]/g, " ").trim().slice(0, 128)
        var timerTextColorFields = ["timerElapsedColor", "timerCommentColor"]
        for (var tcf = 0; tcf < timerTextColorFields.length; ++tcf) {
            var tcname = timerTextColorFields[tcf]
            if (o[tcname] !== undefined) {
                var tcvalue = String(o[tcname]).trim()
                Config[tcname] = tcvalue === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(tcvalue) || tcvalue.toLowerCase() === "transparent" ? tcvalue : ""
            }
        }
        var timerNumberFields = [
            ["timerElapsedFontSize", 8, 60], ["timerElapsedX", -100, 100], ["timerElapsedY", -100, 100],
            ["timerCommentFontSize", 6, 48], ["timerCommentX", -100, 100], ["timerCommentY", -100, 100],
            ["timerWheelStep", 1, 60], ["timerCommentWidth", 40, 300],
            ["timerCommentMaxLength", 1, 30], ["timerCommentGap", 0, 40], ["timerRowSpacing", 0, 50],
            ["timerIconSize", 8, 64], ["timerIconX", -100, 100], ["timerIconY", -100, 100],
            ["timerAlarmIconSize", 8, 64], ["timerAlarmIconX", -100, 100], ["timerAlarmIconY", -100, 100],
            ["timerOptionsCommentIconX", -20, 20], ["timerOptionsCommentIconY", -20, 20], ["timerOptionsDurationIconX", -20, 20], ["timerOptionsDurationIconY", -20, 20], ["timerOptionsRefreshIconX", -20, 20], ["timerOptionsRefreshIconY", -20, 20], ["timerOptionsPauseIconX", -20, 20], ["timerOptionsPauseIconY", -20, 20], ["timerOptionsColorIconX", -20, 20], ["timerOptionsColorIconY", -20, 20],
            ["timerRowTopMargin", 0, 50], ["timerRowRightMargin", 0, 50],
            ["timerButtonFadeDuration", 0, 5000], ["timerButtonSlideDuration", 0, 5000],
            ["timerButtonIconFadeDuration", 0, 5000]
        ]
        for (var tf = 0; tf < timerNumberFields.length; ++tf) {
            var tname = timerNumberFields[tf][0]
            if (o[tname] !== undefined) {
                var tv = Number(o[tname])
                if (isFinite(tv)) Config[tname] = Math.max(timerNumberFields[tf][1], Math.min(timerNumberFields[tf][2], Math.round(tv)))
            }
        }
        if (o.timerCommentAlignFurthest !== undefined) Config.timerCommentAlignFurthest = !!o.timerCommentAlignFurthest
        if (legacyTimerIconOrder && o.timerIconX !== undefined && o.timerAlarmIconX !== undefined) {
            var legacyTimerX = Number(o.timerIconX)
            var legacyAlarmX = Number(o.timerAlarmIconX)
            if (isFinite(legacyTimerX) && isFinite(legacyAlarmX)) {
                Config.timerIconX = legacyAlarmX
                Config.timerAlarmIconX = legacyTimerX
            }
        }

        if (o.timerFinishedNotificationMode !== undefined) {
            var finishedNotificationMode = String(o.timerFinishedNotificationMode)
            Config.timerFinishedNotificationMode = ["popup", "system", "both"].indexOf(finishedNotificationMode) >= 0
                ? finishedNotificationMode : "popup"
        }
        if (o.timerRemainingNotificationEnabled !== undefined)
            Config.timerRemainingNotificationEnabled = o.timerRemainingNotificationEnabled === true
        if (o.timerRemainingIndicatorStyle !== undefined) {
            var remainingStyle = String(o.timerRemainingIndicatorStyle)
            Config.timerRemainingIndicatorStyle = ["bar", "border", "background"].indexOf(remainingStyle) >= 0 ? remainingStyle : "bar"
        }
        if (o.timerRemainingIndicatorColor !== undefined) {
            var remainingColor = String(o.timerRemainingIndicatorColor || "").trim()
            Config.timerRemainingIndicatorColor = remainingColor === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(remainingColor) || remainingColor.toLowerCase() === "transparent"
                ? remainingColor : ""
        }
        if (o.timerRemainingIndicatorDirection !== undefined)
            Config.timerRemainingIndicatorDirection = String(o.timerRemainingIndicatorDirection) === "counterclockwise" ? "counterclockwise" : "clockwise"
        if (o.timerRemainingBackgroundMode !== undefined)
            Config.timerRemainingBackgroundMode = String(o.timerRemainingBackgroundMode) === "fade" ? "fade" : "shrink"
        if (o.timerRemainingBackgroundDirection !== undefined) {
            var remainingBackgroundDirection = String(o.timerRemainingBackgroundDirection)
            Config.timerRemainingBackgroundDirection = ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(remainingBackgroundDirection) >= 0
                ? remainingBackgroundDirection : "left-to-right"
        }
        if (o.timerRemainingNotificationCompact !== undefined)
            Config.timerRemainingNotificationCompact = o.timerRemainingNotificationCompact === true


        // Player tuning
        // This field is persisted like the other Player settings, so restore it on load too.
        if (o.playerTimeFont !== undefined) {
            var playerTimeFontValue = String(o.playerTimeFont).trim()
            if (playerTimeFontValue.length > 0) Config.playerTimeFont = playerTimeFontValue
        }
        var playerNumberFields = [
            ["playerSilenceFontSize", 8, 100], ["playerSilenceLongFontSize", 8, 100],
            ["playerSilenceLineSpacing", 0, 30],
            ["playerSilenceX", -100, 100], ["playerSilenceY", -100, 100],
            ["playerSilenceOutlineWidth", 0, 4],
            ["playerMetaFontSize", 8, 48], ["playerMetaSecondaryFontSize", 8, 48],
            ["playerMetaX", -100, 100], ["playerMetaY", -100, 100],
            ["playerMetaLineSpacing", 0, 100],
            ["playerPlayingIconSize", 8, 64], ["playerPausedIconSize", 8, 64], ["playerNextIconSize", 8, 64],
            ["playerPlayingIconX", -100, 100], ["playerPausedIconX", -100, 100], ["playerNextIconX", -100, 100],
            ["playerPlayingIconY", -100, 100], ["playerPausedIconY", -100, 100], ["playerNextIconY", -100, 100],
            ["playerMetadataXPadding", 0, 100], ["playerMetadataY", 0, 100], ["playerProgressY", 0, 100],
            ["playerProgressTrackHeight", 1, 20], ["playerControlTopMargin", 0, 100],
            ["playerControlGap", 0, 100], ["playerTimeFontSize", 8, 48],
            ["playerTimeY", -100, 100], ["playerTimeX", -100, 100], ["playerSilenceWidth", 100, 600],
            ["playerProgressTrackOffsetY", -10, 20]
        ]
        for (var pf = 0; pf < playerNumberFields.length; ++pf) {
            var pname = playerNumberFields[pf][0]
            if (o[pname] !== undefined) {
                var pv = Number(o[pname])
                if (isFinite(pv)) Config[pname] = Math.max(playerNumberFields[pf][1], Math.min(playerNumberFields[pf][2], Math.round(pv)))
            }
        }
        // Legacy Player snapshots used a separate right-padding value. Fold it
        // into X once so the new full-width text item keeps the same right edge.
        if (o.playerTimeRightPadding !== undefined) {
            var legacyPlayerTimePadding = Number(o.playerTimeRightPadding)
            var legacyPlayerTimeX = o.playerTimeX !== undefined ? Number(o.playerTimeX) : Number(Config.playerTimeX)
            if (isFinite(legacyPlayerTimePadding) && isFinite(legacyPlayerTimeX))
                Config.playerTimeX = Math.max(-100, Math.min(100, Math.round(legacyPlayerTimeX - legacyPlayerTimePadding)))
        }
        var playerTextColorFields = [
            "playerSilenceColor", "playerTimeColor", "playerMetaColor",
            "playerPlayingIconColor", "playerPausedIconColor", "playerNextIconColor"
        ]
        for (var pcf = 0; pcf < playerTextColorFields.length; ++pcf) {
            var pcname = playerTextColorFields[pcf]
            if (o[pcname] !== undefined) {
                var pcvalue = String(o[pcname]).trim()
                Config[pcname] = pcvalue === "" || /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(pcvalue) || pcvalue.toLowerCase() === "transparent"
                    ? pcvalue : ""
            }
        }
        if (o.playerPlayingIconEnabled !== undefined) Config.playerPlayingIconEnabled = !!o.playerPlayingIconEnabled
        if (o.playerPausedIconEnabled !== undefined) Config.playerPausedIconEnabled = !!o.playerPausedIconEnabled
        if (o.playerNextIconEnabled !== undefined) Config.playerNextIconEnabled = !!o.playerNextIconEnabled
        if (o.playerBoldArtist !== undefined) Config.playerBoldArtist = !!o.playerBoldArtist
        if (o.playerShowProgress !== undefined) Config.playerShowProgress = !!o.playerShowProgress
        // Shared compositor blur radius replaces the old Player-only radius.
        var savedBlurRadius = o.backgroundBlurRadius !== undefined ? o.backgroundBlurRadius : o.playerBlurRadius
        if (savedBlurRadius !== undefined) {
            var pbr = Number(savedBlurRadius)
            if (isFinite(pbr)) Config.backgroundBlurRadius = Math.max(0, Math.min(40, Math.round(pbr)))
        }
        Config.playerBlurRadius = Config.backgroundBlurRadius // legacy in-memory alias only
        if (o.playerBlurEnabled !== undefined) Config.playerBlurEnabled = !!o.playerBlurEnabled // migrated to moduleBlurEnabled in State.apply
        if (o.playerCoverOpacity !== undefined) {
            var pco = Number(o.playerCoverOpacity)
            if (isFinite(pco)) Config.playerCoverOpacity = Math.max(0, Math.min(1, pco))
        }

        // Mopidy module queue presentation
        if (o.mopidyShowTrackNumbers !== undefined) Config.mopidyShowTrackNumbers = !!o.mopidyShowTrackNumbers
        if (o.mopidyTopIconOrder !== undefined) {
            var rawTopIconOrder = String(o.mopidyTopIconOrder).split(",")
            var allowedTopIconOrder = ["stop", "shuffle", "repeat", "volume", "refresh", "openAdd", "clear"]
            var cleanedTopIconOrder = []
            for (var tio = 0; tio < rawTopIconOrder.length; ++tio) {
                var topIconId = String(rawTopIconOrder[tio] || "")
                if (allowedTopIconOrder.indexOf(topIconId) >= 0 && cleanedTopIconOrder.indexOf(topIconId) < 0)
                    cleanedTopIconOrder.push(topIconId)
            }
            for (var tai = 0; tai < allowedTopIconOrder.length; ++tai)
                if (cleanedTopIconOrder.indexOf(allowedTopIconOrder[tai]) < 0) cleanedTopIconOrder.push(allowedTopIconOrder[tai])
            Config.mopidyTopIconOrder = cleanedTopIconOrder.join(",")
        }
        if (o.mopidyMoveUpIcon !== undefined) Config.mopidyMoveUpIcon = String(o.mopidyMoveUpIcon)
        if (o.mopidyMoveUpIconSize !== undefined) Config.mopidyMoveUpIconSize = Math.max(6, Math.min(64, Number(o.mopidyMoveUpIconSize) || Config.mopidyMoveUpIconSize))
        if (o.mopidyMoveUpIconX !== undefined) Config.mopidyMoveUpIconX = Math.max(-20, Math.min(20, Number(o.mopidyMoveUpIconX) || 0))
        if (o.mopidyMoveUpIconY !== undefined) Config.mopidyMoveUpIconY = Math.max(-20, Math.min(20, Number(o.mopidyMoveUpIconY) || 0))
        if (o.mopidyShowMoveUpIcon !== undefined) Config.mopidyShowMoveUpIcon = !!o.mopidyShowMoveUpIcon
        if (o.mopidyMoveDownIcon !== undefined) Config.mopidyMoveDownIcon = String(o.mopidyMoveDownIcon)
        if (o.mopidyMoveDownIconSize !== undefined) Config.mopidyMoveDownIconSize = Math.max(6, Math.min(64, Number(o.mopidyMoveDownIconSize) || Config.mopidyMoveDownIconSize))
        if (o.mopidyMoveDownIconX !== undefined) Config.mopidyMoveDownIconX = Math.max(-20, Math.min(20, Number(o.mopidyMoveDownIconX) || 0))
        if (o.mopidyMoveDownIconY !== undefined) Config.mopidyMoveDownIconY = Math.max(-20, Math.min(20, Number(o.mopidyMoveDownIconY) || 0))
        if (o.mopidyShowMoveDownIcon !== undefined) Config.mopidyShowMoveDownIcon = !!o.mopidyShowMoveDownIcon
        // Backward compatibility with the old shared checkbox.
        if (o.mopidyShowMoveUpIcon === undefined && o.mopidyShowMoveDownIcon === undefined && o.mopidyShowMoveButtons !== undefined) {
            Config.mopidyShowMoveUpIcon = !!o.mopidyShowMoveButtons
            Config.mopidyShowMoveDownIcon = !!o.mopidyShowMoveButtons
        }
        if (o.mopidyGroupAlbums !== undefined) Config.mopidyGroupAlbums = !!o.mopidyGroupAlbums
        if (o.mopidyBrowseCoverMode !== undefined) {
            var browseCoverMode = String(o.mopidyBrowseCoverMode)
            if (["off", "selected", "all-visible"].indexOf(browseCoverMode) >= 0)
                Config.mopidyBrowseCoverMode = browseCoverMode
        }
        if (o.mopidyBrowseCoverKeepSelectedVisible !== undefined)
            Config.mopidyBrowseCoverKeepSelectedVisible = !!o.mopidyBrowseCoverKeepSelectedVisible
        var mopidyBrowserAndPlaylistIconRoles = [
            "mopidyBrowseParentIcon", "mopidyBrowseFolderIcon", "mopidyBrowseTrackIcon",
            "mopidyPlaylistRenameIcon", "mopidyPlaylistHeaderDeleteIcon"
        ]
        for (var mbpi = 0; mbpi < mopidyBrowserAndPlaylistIconRoles.length; ++mbpi) {
            var mbpRole = mopidyBrowserAndPlaylistIconRoles[mbpi]
            if (o[mbpRole] !== undefined) Config[mbpRole] = String(o[mbpRole])
            var mbpSizeKey = mbpRole + "Size"
            if (o[mbpSizeKey] !== undefined) Config[mbpSizeKey] = Math.max(6, Math.min(64, Number(o[mbpSizeKey]) || Config[mbpSizeKey]))
            var mbpXKey = mbpRole + "X"
            if (o[mbpXKey] !== undefined) Config[mbpXKey] = Math.max(-20, Math.min(20, Number(o[mbpXKey]) || 0))
            var mbpYKey = mbpRole + "Y"
            if (o[mbpYKey] !== undefined) Config[mbpYKey] = Math.max(-20, Math.min(20, Number(o[mbpYKey]) || 0))
            var mbpShowKey = "mopidyShow" + mbpRole.slice("mopidy".length)
            if (o[mbpShowKey] !== undefined) Config[mbpShowKey] = !!o[mbpShowKey]
        }
        if (o.mopidyAlbumFont !== undefined) Config.mopidyAlbumFont = String(o.mopidyAlbumFont)
        if (o.mopidyAlbumFontSize !== undefined) Config.mopidyAlbumFontSize = Math.max(6, Math.min(40, Number(o.mopidyAlbumFontSize) || Config.mopidyAlbumFontSize))
        if (o.mopidyTrackFont !== undefined) Config.mopidyTrackFont = String(o.mopidyTrackFont)
        if (o.mopidyTrackFontSize !== undefined) Config.mopidyTrackFontSize = Math.max(6, Math.min(40, Number(o.mopidyTrackFontSize) || Config.mopidyTrackFontSize))
        if (o.mopidyTrackRowHeight !== undefined) Config.mopidyTrackRowHeight = Math.max(30, Math.min(80, Number(o.mopidyTrackRowHeight) || Config.mopidyTrackRowHeight))
        if (o.mopidyArtistFont !== undefined) Config.mopidyArtistFont = String(o.mopidyArtistFont)
        if (o.mopidyArtistFontSize !== undefined) Config.mopidyArtistFontSize = Math.max(6, Math.min(40, Number(o.mopidyArtistFontSize) || Config.mopidyArtistFontSize))
        if (o.mopidyArtistBold !== undefined) Config.mopidyArtistBold = !!o.mopidyArtistBold
        if (o.mopidyArtistItalic !== undefined) Config.mopidyArtistItalic = !!o.mopidyArtistItalic
        if (o.mopidyTrackArtistGap !== undefined) Config.mopidyTrackArtistGap = Math.max(0, Math.min(8, Math.round(Number(o.mopidyTrackArtistGap) || 0)))
        if (o.mopidyTrackArtistSeparator !== undefined) Config.mopidyTrackArtistSeparator = String(o.mopidyTrackArtistSeparator)
        if (o.mopidyTrackArtistDisplayMode !== undefined) {
            var trackArtistMode = String(o.mopidyTrackArtistDisplayMode)
            if (["two-lines", "one-line"].indexOf(trackArtistMode) >= 0)
                Config.mopidyTrackArtistDisplayMode = trackArtistMode
        }
        if (o.mopidyDurationFont !== undefined) Config.mopidyDurationFont = String(o.mopidyDurationFont)
        if (o.mopidyDurationFontSize !== undefined) Config.mopidyDurationFontSize = Math.max(6, Math.min(40, Number(o.mopidyDurationFontSize) || Config.mopidyDurationFontSize))
        if (o.mopidyAlbumSeparator !== undefined) {
            var separator = String(o.mopidyAlbumSeparator)
            var legacySeparatorMap = {
                "line": "between-line",
                "dashes": "between-line",
                "dots": "between-line",
                "between-dashes": "between-line",
                "under-dashes": "under-line",
                "between-dots": "between-line",
                "under-dots": "under-line"
            }
            if (legacySeparatorMap[separator] !== undefined)
                separator = legacySeparatorMap[separator]
            if (["none", "between-line", "under-line", "frame"].indexOf(separator) >= 0)
                Config.mopidyAlbumSeparator = separator
        }
        if (o.mopidyAlbumBold !== undefined) Config.mopidyAlbumBold = !!o.mopidyAlbumBold
        if (o.mopidyBackground !== undefined) {
            var mopidyBackground = String(o.mopidyBackground).trim()
            if (/^#[0-9a-fA-F]{6,8}$/.test(mopidyBackground) || mopidyBackground.toLowerCase() === "transparent")
                Config.mopidyBackground = mopidyBackground.toLowerCase() === "transparent" ? "transparent" : mopidyBackground
        }
        if (o.mopidyToggleWithPlayerRightClick !== undefined) Config.mopidyToggleWithPlayerRightClick = !!o.mopidyToggleWithPlayerRightClick
        if (o.mopidyHoverMode !== undefined) {
            var mopidyHoverMode = String(o.mopidyHoverMode)
            if (mopidyHoverMode === "highlight") mopidyHoverMode = "background"
            if (mopidyHoverMode === "text" || mopidyHoverMode === "background" || mopidyHoverMode === "frame")
                Config.mopidyHoverMode = mopidyHoverMode
        }
        if (o.mopidyHoverColor !== undefined) {
            var mopidyHoverColor = String(o.mopidyHoverColor)
            if (/^#[0-9a-fA-F]{6,8}$/.test(mopidyHoverColor) || mopidyHoverColor === "transparent") Config.mopidyHoverColor = mopidyHoverColor
        }
        if (o.mopidyStopIcon !== undefined) Config.mopidyStopIcon = String(o.mopidyStopIcon)
        if (o.mopidyStopIconSize !== undefined) Config.mopidyStopIconSize = Math.max(6, Math.min(64, Number(o.mopidyStopIconSize) || Config.mopidyStopIconSize))
        if (o.mopidyStopIconX !== undefined) Config.mopidyStopIconX = Math.max(-20, Math.min(20, Number(o.mopidyStopIconX) || 0))
        if (o.mopidyStopIconY !== undefined) Config.mopidyStopIconY = Math.max(-20, Math.min(20, Number(o.mopidyStopIconY) || 0))
        if (o.mopidyRefreshIcon !== undefined) Config.mopidyRefreshIcon = String(o.mopidyRefreshIcon)
        if (o.mopidyRefreshIconSize !== undefined) Config.mopidyRefreshIconSize = Math.max(6, Math.min(64, Number(o.mopidyRefreshIconSize) || Config.mopidyRefreshIconSize))
        if (o.mopidyRefreshIconX !== undefined) Config.mopidyRefreshIconX = Math.max(-20, Math.min(20, Number(o.mopidyRefreshIconX) || 0))
        if (o.mopidyRefreshIconY !== undefined) Config.mopidyRefreshIconY = Math.max(-20, Math.min(20, Number(o.mopidyRefreshIconY) || 0))
        if (o.mopidyClearIcon !== undefined) Config.mopidyClearIcon = String(o.mopidyClearIcon)
        if (o.mopidyClearIconSize !== undefined) Config.mopidyClearIconSize = Math.max(6, Math.min(64, Number(o.mopidyClearIconSize) || Config.mopidyClearIconSize))
        if (o.mopidyClearIconX !== undefined) Config.mopidyClearIconX = Math.max(-20, Math.min(20, Number(o.mopidyClearIconX) || 0))
        if (o.mopidyClearIconY !== undefined) Config.mopidyClearIconY = Math.max(-20, Math.min(20, Number(o.mopidyClearIconY) || 0))
        if (o.mopidyControlIconColor !== undefined) {
            var mopidyControlIconColor = String(o.mopidyControlIconColor)
            if (/^#[0-9a-fA-F]{6,8}$/.test(mopidyControlIconColor) || mopidyControlIconColor === "transparent")
                Config.mopidyControlIconColor = mopidyControlIconColor
        }
        var mopidyIconColorKeys = ["mopidyStopIconColor", "mopidyRefreshIconColor", "mopidyClearIconColor", "mopidyShuffleIconColor", "mopidyRepeatIconColor", "mopidyOpenAddIconColor", "mopidyAddIconColor", "mopidySwitchPlaylistIconColor", "mopidyPlaylistDeleteIconColor", "mopidyVolumeIconColor", "mopidyMutedIconColor", "mopidyBrowseParentIconColor", "mopidyBrowseFolderIconColor", "mopidyBrowseTrackIconColor", "mopidyPlaylistRenameIconColor", "mopidyPlaylistHeaderDeleteIconColor"]
        for (var mic = 0; mic < mopidyIconColorKeys.length; ++mic) {
            var mopidyIconColorKey = mopidyIconColorKeys[mic]
            if (o[mopidyIconColorKey] !== undefined) {
                var mopidyIconColorValue = String(o[mopidyIconColorKey] || "").trim()
                if (mopidyIconColorValue === "" || /^#[0-9a-fA-F]{6,8}$/.test(mopidyIconColorValue) || mopidyIconColorValue.toLowerCase() === "transparent")
                    Config[mopidyIconColorKey] = mopidyIconColorValue
            }
        }
        if (o.mopidyHideTopPanel !== undefined) Config.mopidyHideTopPanel = !!o.mopidyHideTopPanel
        if (o.mopidyTopPanelHoverHeight !== undefined) Config.mopidyTopPanelHoverHeight = Math.max(4, Math.min(24, Number(o.mopidyTopPanelHoverHeight) || Config.mopidyTopPanelHoverHeight))
        if (o.mopidyTopPanelOffsetY !== undefined) Config.mopidyTopPanelOffsetY = Math.max(-24, Math.min(24, Number(o.mopidyTopPanelOffsetY) || 0))
        if (o.mopidyTopPanelBackground !== undefined) Config.mopidyTopPanelBackground = String(o.mopidyTopPanelBackground)
        if (o.mopidyShowStopIcon !== undefined) Config.mopidyShowStopIcon = !!o.mopidyShowStopIcon
        if (o.mopidyShowRefreshIcon !== undefined) Config.mopidyShowRefreshIcon = !!o.mopidyShowRefreshIcon
        if (o.mopidyShowClearIcon !== undefined) Config.mopidyShowClearIcon = !!o.mopidyShowClearIcon
        if (o.mopidyShowQueueTotalDuration !== undefined) Config.mopidyShowQueueTotalDuration = !!o.mopidyShowQueueTotalDuration
        if (o.mopidyQueueDurationMode !== undefined) {
            var queueDurationMode = String(o.mopidyQueueDurationMode)
            if (queueDurationMode === "total" || queueDurationMode === "remaining") Config.mopidyQueueDurationMode = queueDurationMode
        }
        if (o.mopidyQueueDurationFont !== undefined) Config.mopidyQueueDurationFont = String(o.mopidyQueueDurationFont)
        if (o.mopidyQueueDurationFontSize !== undefined) Config.mopidyQueueDurationFontSize = Math.max(6, Math.min(40, Number(o.mopidyQueueDurationFontSize) || Config.mopidyQueueDurationFontSize))
        if (o.mopidyQueueDurationColor !== undefined) {
            var queueDurationColor = String(o.mopidyQueueDurationColor)
            if (/^#[0-9a-fA-F]{6,8}$/.test(queueDurationColor) || queueDurationColor === "transparent") Config.mopidyQueueDurationColor = queueDurationColor
        }
        if (o.mopidyQueueDurationX !== undefined) { var queueDurationX = Number(o.mopidyQueueDurationX); if (isFinite(queueDurationX)) Config.mopidyQueueDurationX = Math.round(queueDurationX) }
        if (o.mopidyQueueDurationY !== undefined) Config.mopidyQueueDurationY = Math.max(-20, Math.min(20, Number(o.mopidyQueueDurationY) || 0))
        if (o.mopidyQueueDurationAlignment !== undefined) {
            var queueDurationAlignment = String(o.mopidyQueueDurationAlignment)
            if (queueDurationAlignment === "left" || queueDurationAlignment === "right") Config.mopidyQueueDurationAlignment = queueDurationAlignment
        }
        // The old left-alignment layout required a large negative X because the
        // text slot remained anchored near the right-side icon cluster. With the
        // real left anchor, negative legacy offsets should normalize to the edge.
        if (Config.mopidyQueueDurationAlignment === "left" && Config.mopidyQueueDurationX < 0)
            Config.mopidyQueueDurationX = 0
        if (o.mopidyShowAlbumRemaining !== undefined) Config.mopidyShowAlbumRemaining = !!o.mopidyShowAlbumRemaining
        if (o.mopidyShowTrackRemaining !== undefined) Config.mopidyShowTrackRemaining = !!o.mopidyShowTrackRemaining
        if (o.mopidyShuffleIcon !== undefined) Config.mopidyShuffleIcon = String(o.mopidyShuffleIcon)
        if (o.mopidyShuffleIconSize !== undefined) Config.mopidyShuffleIconSize = Math.max(6, Math.min(64, Number(o.mopidyShuffleIconSize) || Config.mopidyShuffleIconSize))
        if (o.mopidyShuffleIconX !== undefined) Config.mopidyShuffleIconX = Math.max(-20, Math.min(20, Number(o.mopidyShuffleIconX) || 0))
        if (o.mopidyShuffleIconY !== undefined) Config.mopidyShuffleIconY = Math.max(-20, Math.min(20, Number(o.mopidyShuffleIconY) || 0))
        if (o.mopidyShowShuffleIcon !== undefined) Config.mopidyShowShuffleIcon = !!o.mopidyShowShuffleIcon
        if (o.mopidyRepeatIcon !== undefined) Config.mopidyRepeatIcon = String(o.mopidyRepeatIcon)
        if (o.mopidyRepeatIconSize !== undefined) Config.mopidyRepeatIconSize = Math.max(6, Math.min(64, Number(o.mopidyRepeatIconSize) || Config.mopidyRepeatIconSize))
        if (o.mopidyRepeatIconX !== undefined) Config.mopidyRepeatIconX = Math.max(-20, Math.min(20, Number(o.mopidyRepeatIconX) || 0))
        if (o.mopidyRepeatIconY !== undefined) Config.mopidyRepeatIconY = Math.max(-20, Math.min(20, Number(o.mopidyRepeatIconY) || 0))
        if (o.mopidyShowRepeatIcon !== undefined) Config.mopidyShowRepeatIcon = !!o.mopidyShowRepeatIcon
        if (o.mopidyOpenAddIcon !== undefined) Config.mopidyOpenAddIcon = String(o.mopidyOpenAddIcon)
        if (o.mopidyOpenAddIconSize !== undefined) Config.mopidyOpenAddIconSize = Math.max(6, Math.min(64, Number(o.mopidyOpenAddIconSize) || Config.mopidyOpenAddIconSize))
        if (o.mopidyOpenAddIconX !== undefined) Config.mopidyOpenAddIconX = Math.max(-20, Math.min(20, Number(o.mopidyOpenAddIconX) || 0))
        if (o.mopidyOpenAddIconY !== undefined) Config.mopidyOpenAddIconY = Math.max(-20, Math.min(20, Number(o.mopidyOpenAddIconY) || 0))
        if (o.mopidyShowOpenAddIcon !== undefined) Config.mopidyShowOpenAddIcon = !!o.mopidyShowOpenAddIcon
        if (o.mopidyAddIcon !== undefined) Config.mopidyAddIcon = String(o.mopidyAddIcon)
        if (o.mopidyAddIconSize !== undefined) Config.mopidyAddIconSize = Math.max(6, Math.min(64, Number(o.mopidyAddIconSize) || Config.mopidyAddIconSize))
        if (o.mopidyAddIconX !== undefined) Config.mopidyAddIconX = Math.max(-20, Math.min(20, Number(o.mopidyAddIconX) || 0))
        if (o.mopidyAddIconY !== undefined) Config.mopidyAddIconY = Math.max(-20, Math.min(20, Number(o.mopidyAddIconY) || 0))
        if (o.mopidyShowAddIcon !== undefined) Config.mopidyShowAddIcon = !!o.mopidyShowAddIcon
        if (o.mopidySwitchPlaylistIcon !== undefined) Config.mopidySwitchPlaylistIcon = String(o.mopidySwitchPlaylistIcon)
        if (o.mopidySwitchPlaylistIconSize !== undefined) Config.mopidySwitchPlaylistIconSize = Math.max(6, Math.min(64, Number(o.mopidySwitchPlaylistIconSize) || Config.mopidySwitchPlaylistIconSize))
        if (o.mopidySwitchPlaylistIconX !== undefined) Config.mopidySwitchPlaylistIconX = Math.max(-20, Math.min(20, Number(o.mopidySwitchPlaylistIconX) || 0))
        if (o.mopidySwitchPlaylistIconY !== undefined) Config.mopidySwitchPlaylistIconY = Math.max(-20, Math.min(20, Number(o.mopidySwitchPlaylistIconY) || 0))
        if (o.mopidyShowSwitchPlaylistIcon !== undefined) Config.mopidyShowSwitchPlaylistIcon = !!o.mopidyShowSwitchPlaylistIcon
        if (o.mopidyPlaylistDeleteIcon !== undefined) Config.mopidyPlaylistDeleteIcon = String(o.mopidyPlaylistDeleteIcon)
        if (o.mopidyPlaylistDeleteIconSize !== undefined) Config.mopidyPlaylistDeleteIconSize = Math.max(6, Math.min(64, Number(o.mopidyPlaylistDeleteIconSize) || Config.mopidyPlaylistDeleteIconSize))
        if (o.mopidyPlaylistDeleteIconX !== undefined) Config.mopidyPlaylistDeleteIconX = Math.max(-20, Math.min(20, Number(o.mopidyPlaylistDeleteIconX) || 0))
        if (o.mopidyPlaylistDeleteIconY !== undefined) Config.mopidyPlaylistDeleteIconY = Math.max(-20, Math.min(20, Number(o.mopidyPlaylistDeleteIconY) || 0))
        if (o.mopidyShowPlaylistDeleteIcon !== undefined) Config.mopidyShowPlaylistDeleteIcon = !!o.mopidyShowPlaylistDeleteIcon
        if (o.mopidyVolumeIcon !== undefined) Config.mopidyVolumeIcon = String(o.mopidyVolumeIcon)
        if (o.mopidyMutedIcon !== undefined) Config.mopidyMutedIcon = String(o.mopidyMutedIcon)
        if (o.mopidyVolumeIconSize !== undefined) Config.mopidyVolumeIconSize = Math.max(6, Math.min(64, Number(o.mopidyVolumeIconSize) || Config.mopidyVolumeIconSize))
        if (o.mopidyVolumeIconX !== undefined) Config.mopidyVolumeIconX = Math.max(-20, Math.min(20, Number(o.mopidyVolumeIconX) || 0))
        if (o.mopidyVolumeIconY !== undefined) Config.mopidyVolumeIconY = Math.max(-20, Math.min(20, Number(o.mopidyVolumeIconY) || 0))
        if (o.mopidyMutedIconSize !== undefined) Config.mopidyMutedIconSize = Math.max(6, Math.min(64, Number(o.mopidyMutedIconSize) || Config.mopidyMutedIconSize))
        if (o.mopidyMutedIconX !== undefined) Config.mopidyMutedIconX = Math.max(-20, Math.min(20, Number(o.mopidyMutedIconX) || 0))
        if (o.mopidyMutedIconY !== undefined) Config.mopidyMutedIconY = Math.max(-20, Math.min(20, Number(o.mopidyMutedIconY) || 0))
        if (o.mopidyShowVolumeIcon !== undefined) Config.mopidyShowVolumeIcon = !!o.mopidyShowVolumeIcon
        if (o.mopidyShowMutedIcon !== undefined) Config.mopidyShowMutedIcon = !!o.mopidyShowMutedIcon
        if (o.mopidyShowVolumePercent !== undefined) Config.mopidyShowVolumePercent = !!o.mopidyShowVolumePercent
        if (o.mopidyVolumeStep !== undefined) Config.mopidyVolumeStep = Math.max(1, Math.min(20, Number(o.mopidyVolumeStep) || Config.mopidyVolumeStep))
        if (o.mopidyEmptyQueueText !== undefined) Config.mopidyEmptyQueueText = String(o.mopidyEmptyQueueText)
        if (o.mopidyUnavailableText !== undefined) Config.mopidyUnavailableText = String(o.mopidyUnavailableText)
        if (o.mopidyDropAddText !== undefined) Config.mopidyDropAddText = String(o.mopidyDropAddText)
        if (o.mopidyDropReplaceText !== undefined) Config.mopidyDropReplaceText = String(o.mopidyDropReplaceText)
        if (o.mopidyDropAddFont !== undefined) Config.mopidyDropAddFont = String(o.mopidyDropAddFont)
        if (o.mopidyDropAddFontSize !== undefined) Config.mopidyDropAddFontSize = Math.max(6, Math.min(100, Number(o.mopidyDropAddFontSize) || Config.mopidyDropAddFontSize))
        if (o.mopidyDropReplaceFont !== undefined) Config.mopidyDropReplaceFont = String(o.mopidyDropReplaceFont)
        if (o.mopidyDropReplaceFontSize !== undefined) Config.mopidyDropReplaceFontSize = Math.max(6, Math.min(100, Number(o.mopidyDropReplaceFontSize) || Config.mopidyDropReplaceFontSize))
        if (o.mopidyStatusFont !== undefined) Config.mopidyStatusFont = String(o.mopidyStatusFont)
        if (o.mopidyStatusFontSize !== undefined) Config.mopidyStatusFontSize = Math.max(8, Math.min(100, Number(o.mopidyStatusFontSize) || Config.mopidyStatusFontSize))
        if (o.mopidyStatusLongFontSize !== undefined) Config.mopidyStatusLongFontSize = Math.max(6, Math.min(100, Number(o.mopidyStatusLongFontSize) || Config.mopidyStatusLongFontSize))
        if (o.mopidyStatusWidth !== undefined) Config.mopidyStatusWidth = Math.max(80, Math.min(600, Number(o.mopidyStatusWidth) || Config.mopidyStatusWidth))

        if (o.mopidyVolumePercentFont !== undefined) Config.mopidyVolumePercentFont = String(o.mopidyVolumePercentFont)
        if (o.mopidyVolumePercentFontSize !== undefined) Config.mopidyVolumePercentFontSize = Math.max(6, Math.min(40, Number(o.mopidyVolumePercentFontSize) || Config.mopidyVolumePercentFontSize))

        // Shared five-field text styles for Mopidy queue/library labels, state text,
        // external drop captions, and the volume percentage. Empty colors use each
        // consumer's configured fallback color.
        var mopidyTextStyleRoles = ["mopidyAlbum", "mopidyTrack", "mopidyArtist", "mopidyDuration", "mopidyStatus", "mopidyVolumePercent", "mopidyDropAdd", "mopidyDropReplace"]
        for (var mts = 0; mts < mopidyTextStyleRoles.length; ++mts) {
            var mopidyRole = mopidyTextStyleRoles[mts]
            var mopidyColorKey = mopidyRole + "Color"
            var mopidyColor = o[mopidyColorKey]
            if (mopidyColor !== undefined) {
                mopidyColor = String(mopidyColor).trim()
                if (mopidyColor === "" || /^#[0-9a-fA-F]{6,8}$/.test(mopidyColor) || mopidyColor === "transparent")
                    Config[mopidyColorKey] = mopidyColor
            }
            var mopidyXKey = mopidyRole + "X"
            var mopidyYKey = mopidyRole + "Y"
            if (o[mopidyXKey] !== undefined) {
                var mopidyX = Number(o[mopidyXKey])
                if (isFinite(mopidyX)) Config[mopidyXKey] = Math.max(-100, Math.min(100, Math.round(mopidyX)))
            }
            if (o[mopidyYKey] !== undefined) {
                var mopidyY = Number(o[mopidyYKey])
                if (isFinite(mopidyY)) Config[mopidyYKey] = Math.max(-100, Math.min(100, Math.round(mopidyY)))
            }
        }

        // Player backend priority and per-backend artwork visibility. Normalize
        // known IDs only, retain ordering, and default missing legacy showCover
        // values to true so existing profiles keep their previous appearance.
        if (o.playerPriority instanceof Array)
            Config.playerPriority = PlayerImage.normalizePriority(o.playerPriority)

}
