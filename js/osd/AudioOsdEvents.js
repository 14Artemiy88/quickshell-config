.pragma library

function normalizedSinkId(value) {
    if (value === null || value === undefined || String(value).trim() === "")
        return -1
    var id = Number(value)
    return isFinite(id) && id >= 0 ? Math.floor(id) : -1
}

function normalizedVolume(value) {
    if (value === null || value === undefined || String(value).trim() === "")
        return null
    var number = Number(value)
    if (!isFinite(number)) return null
    return Math.max(0, Math.min(100, number * 100))
}

// PipeWire may briefly expose no default sink while the user switches output
// devices. Keep the last stable ID in the caller and compare it with the next
// ready sink instead of treating the temporary null as a fresh startup.
function sinkChanged(previousId, nextId) {
    var previous = normalizedSinkId(previousId)
    var next = normalizedSinkId(nextId)
    return previous >= 0 && next >= 0 && previous !== next
}

function normalizedDeviceText(value) {
    return String(value === null || value === undefined ? "" : value)
        .replace(/[\r\n\t]+/g, " ").trim().toLowerCase()
}

function deviceLabel(sink) {
    var node = sink || ({})
    var candidates = [node.description, node.nickname, node.name]
    for (var i = 0; i < candidates.length; ++i) {
        var label = String(candidates[i] || "").replace(/[\r\n\t]+/g, " ").trim()
        if (label !== "") return label
    }
    return "Выходное устройство"
}

function deviceProfile(sink) {
    var properties = sink && sink.properties && typeof sink.properties === "object"
        ? sink.properties : ({})
    var candidates = [properties["api.bluez5.profile"], properties["device.profile"],
        properties["card.profile.name"], properties["api.acp.profile"]]
    for (var i = 0; i < candidates.length; ++i) {
        var profile = normalizedDeviceText(candidates[i])
        if (profile !== "") return profile
    }
    return ""
}

// BlueZ exposes the same hardware address through more than one property on
// some PipeWire/WirePlumber versions. A reconnect snapshot is trustworthy only
// when those aliases agree with each other and, when present, with the address
// encoded in the bluez_output node name. Do not select the first value when the
// snapshot contains contradictory identity sources.
function normalizedBluetoothAddress(value) {
    var address = normalizedDeviceText(value).replace(/[_-]/g, ":")
    if (/^[0-9a-f]{2}(:[0-9a-f]{2}){5}$/.test(address))
        return address.replace(/:/g, "")
    if (/^[0-9a-f]{12}$/.test(address))
        return address
    return ""
}

function bluetoothNodeAddress(value) {
    var name = normalizedDeviceText(value)
    if (name.indexOf("bluez_output.") !== 0)
        return ""
    var token = name.substring("bluez_output.".length).split(".")[0]
    return normalizedBluetoothAddress(token)
}

function bluetoothAddressMetadata(sink) {
    var properties = sink && sink.properties && typeof sink.properties === "object"
        ? sink.properties : ({})
    var sources = []
    var apiAddress = normalizedDeviceText(properties["api.bluez5.address"])
    var legacyAddress = normalizedDeviceText(properties["bluez5.address"])
    // A single malformed explicit address is not a trustworthy fallback. The
    // previous implementation only detected an invalid value when a second
    // source happened to be present, allowing a lone typo/partial property to
    // pass through as if the Bluetooth identity were simply unavailable.
    if (apiAddress !== "") {
        var normalizedApiAddress = normalizedBluetoothAddress(apiAddress)
        if (normalizedApiAddress === "")
            return { conflict: true, address: "" }
        sources.push(normalizedApiAddress)
    }
    if (legacyAddress !== "") {
        var normalizedLegacyAddress = normalizedBluetoothAddress(legacyAddress)
        if (normalizedLegacyAddress === "")
            return { conflict: true, address: "" }
        sources.push(normalizedLegacyAddress)
    }

    var nodeAddress = bluetoothNodeAddress(sink && sink.name)
    if (nodeAddress !== "")
        sources.push(nodeAddress)

    if (sources.length < 2)
        return { conflict: false, address: sources.length === 1 ? sources[0] : "" }

    var expected = sources[0]
    for (var i = 0; i < sources.length; ++i) {
        if (sources[i] === "" || expected === "" || sources[i] !== expected)
            return { conflict: true, address: "" }
    }
    return { conflict: false, address: expected }
}

// node.name can encode the active profile, not a different physical output.
// Normalize channel-layout variants while retaining the connector family
// (analog vs HDMI vs IEC958) and HDMI port suffixes such as extra1.
function normalizedNodeDiscriminator(value) {
    var name = normalizedDeviceText(value)
    if (name === "") return ""

    // Keep a canonical BlueZ node token even when the MAC address is present.
    // It is a secondary recovery key if address metadata is temporarily absent
    // after a PipeWire reconnect. Profile and recreated numeric suffixes are
    // stripped so A2DP/HFP nodes still resolve to the same physical headset.
    if (name.indexOf("bluez_output.") === 0) {
        name = name.replace(/\.(a2dp-sink|headset-head-unit|handsfree-head-unit|headset-head-unit-msbc)(?:\.[0-9]+)?$/, "")
        return name.replace(/\.[0-9]+$/, "")
    }

    name = name.replace(/\.(analog|hdmi|iec958)-(?:stereo|surround-[0-9]+(?:-[0-9]+)?)(-extra[0-9]+)?$/, ".$1$2")
    name = name.replace(/\.(a2dp-sink|headset-head-unit|handsfree-head-unit|headset-head-unit-msbc)$/, "")
    return name
}

// PipeWire object IDs are scoped to one server connection and may be reused
// after a daemon restart. Prefer hardware/node identity when it is available,
// falling back to a stable node name for minimal virtual sinks. Several
// properties have aliases across PipeWire/BlueZ versions, so normalize those
// aliases before comparing a device after reconnect.
function deviceIdentity(sink) {
    if (!sink) return ""
    if (bluetoothAddressMetadata(sink).conflict) return ""
    var properties = sink.properties && typeof sink.properties === "object" ? sink.properties : ({})
    var stableKeyGroups = [
        { key: "device.serial", aliases: ["device.serial"] },
        { key: "bluez5.address", aliases: ["api.bluez5.address", "bluez5.address"] },
        { key: "device.bus-path", aliases: ["device.bus-path"] },
        { key: "device.sysfs.path", aliases: ["device.sysfs.path"] },
        { key: "device.bus-id", aliases: ["device.bus-id"] },
        { key: "api.alsa.card.id", aliases: ["api.alsa.card.id"] },
        { key: "api.alsa.path", aliases: ["api.alsa.path"] },
        { key: "api.bluez5.path", aliases: ["api.bluez5.path"] },
        { key: "object.path", aliases: ["object.path"] }
    ]
    // device.id is the PipeWire Device object's runtime ID, not a hardware
    // identity. It can change after a daemon reconnect, so never use it here.
    // Keep the normalized node discriminator alongside non-Bluetooth
    // hardware keys: one physical card can expose distinct connectors (analog
    // and HDMI), while channel-layout changes on one connector stay identical.
    // Human-facing description/nickname changes deliberately do not affect it.
    var nodeName = normalizedNodeDiscriminator(sink.name)
    for (var i = 0; i < stableKeyGroups.length; ++i) {
        var group = stableKeyGroups[i]
        for (var j = 0; j < group.aliases.length; ++j) {
            var value = normalizedDeviceText(properties[group.aliases[j]])
            if (value !== "")
                return group.key + ":" + value + (nodeName !== "" ? "|node:" + nodeName : "")
        }
    }
    return nodeName !== "" ? "node:" + nodeName : ""
}

function identityParts(identity) {
    var text = normalizedDeviceText(identity)
    if (text === "") return { primaryKey: "", primaryValue: "", node: "" }

    if (text.indexOf("node:") === 0)
        return { primaryKey: "", primaryValue: "", node: text.substring(5) }

    var nodeMarker = "|node:"
    var nodeIndex = text.indexOf(nodeMarker)
    var primary = nodeIndex >= 0 ? text.substring(0, nodeIndex) : text
    var node = nodeIndex >= 0 ? text.substring(nodeIndex + nodeMarker.length) : ""
    var separator = primary.indexOf(":")
    return {
        primaryKey: separator >= 0 ? primary.substring(0, separator) : "",
        primaryValue: separator >= 0 ? primary.substring(separator + 1) : primary,
        node: node
    }
}

function sameIdentityNode(left, right) {
    var a = identityParts(left).node
    var b = identityParts(right).node
    return a !== "" && b !== "" && a === b
}

function sinkIdentityChanged(previousId, nextId, previousIdentity, nextIdentity, previousName, nextName) {
    var previous = normalizedSinkId(previousId)
    var next = normalizedSinkId(nextId)
    if (previous < 0 || next < 0) return false

    var oldIdentity = normalizedDeviceText(previousIdentity)
    var newIdentity = normalizedDeviceText(nextIdentity)
    if (oldIdentity !== "" && newIdentity !== "") {
        if (oldIdentity === newIdentity) return false

        var oldParts = identityParts(oldIdentity)
        var newParts = identityParts(newIdentity)
        var sameNode = sameIdentityNode(oldIdentity, newIdentity)
        var oldHasPrimary = oldParts.primaryKey !== ""
        var newHasPrimary = newParts.primaryKey !== ""

        // A stable key changing value is strong evidence of a physical device
        // replacement, even when the connector/node name is reused.
        if (oldHasPrimary && newHasPrimary
                && oldParts.primaryKey === newParts.primaryKey
                && oldParts.primaryValue !== newParts.primaryValue)
            return true

        // Metadata sources may change across a PipeWire server restart (for
        // example serial -> bus path, or serial -> node-only fallback). A
        // matching normalized connector is the continuity key in that case.
        if (sameNode && (oldHasPrimary !== newHasPrimary
                || oldParts.primaryKey !== newParts.primaryKey))
            return false

        // A matching primary key with no node on one side is still the same
        // physical device; the missing node metadata must not create an OSD.
        if (oldHasPrimary && newHasPrimary
                && oldParts.primaryKey === newParts.primaryKey
                && oldParts.primaryValue === newParts.primaryValue)
            return !(oldParts.node === "" || newParts.node === ""
                || oldParts.node === newParts.node)

        if (sameNode) return false
        return true
    }

    if (previous !== next) return true
    var oldName = normalizedDeviceText(previousName)
    var newName = normalizedDeviceText(nextName)
    return oldName !== "" && newName !== "" && oldName !== newName
}

function mergeDeviceIdentity(previousIdentity, nextIdentity, deviceChanged) {
    var previous = normalizedDeviceText(previousIdentity)
    var next = normalizedDeviceText(nextIdentity)
    if (deviceChanged || previous === "") return next
    if (next === "") return previous

    var oldParts = identityParts(previous)
    var newParts = identityParts(next)
    var sameNode = sameIdentityNode(previous, next)

    // Do not throw away a stronger hardware key just because one reconnect
    // snapshot exposes only the node fallback. Conversely, upgrade a previous
    // node-only snapshot when a serial/address becomes available again.
    if (sameNode && oldParts.primaryKey !== "" && newParts.primaryKey === "")
        return previous
    if (sameNode && oldParts.primaryKey === "" && newParts.primaryKey !== "")
        return next

    // When PipeWire swaps metadata sources but the connector remains stable,
    // retain the existing key instead of oscillating identity on every refresh.
    if (sameNode && oldParts.primaryKey !== "" && newParts.primaryKey !== ""
            && oldParts.primaryKey !== newParts.primaryKey)
        return previous

    return next
}

function audioStateChanged(previousVolume, previousMuted, nextVolume, nextMuted) {
    var previous = Number(previousVolume)
    var next = Number(nextVolume)
    var volumeChanged = isFinite(previous) && isFinite(next) && Math.abs(next - previous) >= 0.5
    var muteChanged = Boolean(previousMuted) !== Boolean(nextMuted)
    return {
        volumeChanged: volumeChanged,
        muteChanged: muteChanged,
        changed: volumeChanged || muteChanged
    }
}

// A PipeWire reconnect or system wake invalidates the last audio snapshot, but
// must not discard the stable sink identity. The next snapshot can then tell a
// real output change from a same-device refresh without flashing a false level OSD.
function invalidateSinkSnapshot(previousState) {
    var previous = previousState || ({})
    var volume = Number(previous.volume)
    return {
        initialized: false,
        trackedSinkId: normalizedSinkId(previous.trackedSinkId),
        volume: isFinite(volume) ? Math.max(0, Math.min(100, volume)) : 0,
        muted: Boolean(previous.muted),
        deviceName: String(previous.deviceName || ""),
        deviceIdentity: String(previous.deviceIdentity || ""),
        deviceProfile: String(previous.deviceProfile || "")
    }
}

function shouldResyncAfterTickGap(elapsedMs, thresholdMs) {
    var elapsed = Number(elapsedMs)
    var threshold = Number(thresholdMs)
    if (!isFinite(elapsed))
        return false
    if (!isFinite(threshold) || threshold <= 0)
        threshold = 5000
    // Date.now() is wall-clock time, not monotonic. A backward clock step
    // during suspend is also evidence that the timer missed an interval; the
    // shared resync cooldown prevents duplicate recovery requests.
    return elapsed < 0 || elapsed > threshold
}

// Qt's application-state signal and the wall-clock health timer can observe the
// same wake. Admit only one wake-driven resync inside the cooldown window. A
// backwards wall-clock step starts a new timing epoch instead of suppressing
// recovery until the clock catches up.
function shouldRequestAudioResync(lastResyncAt, now, cooldownMs) {
    var previous = Number(lastResyncAt)
    var current = Number(now)
    var cooldown = Number(cooldownMs)
    if (!isFinite(current))
        return false
    if (!isFinite(previous) || previous <= 0)
        return true
    if (!isFinite(cooldown) || cooldown < 0)
        cooldown = 2500
    if (current < previous)
        return true
    return current - previous >= cooldown
}

// PipeWire can tear down and recreate its global service several times in a
// short period. Give every readiness transition a bounded epoch so deferred
// callbacks from an earlier service instance cannot publish into the new one.
// Keep the value inside Qt's signed-int range because the caller stores it in
// a QML `int` property.
function nextPipewireServiceGeneration(currentGeneration) {
    var current = Number(currentGeneration)
    if (!isFinite(current) || current < 0)
        return 1
    var next = Math.floor(current) + 1
    return next > 2147483646 ? 1 : next
}

function isCurrentPipewireServiceGeneration(callbackGeneration, currentGeneration) {
    var callback = Number(callbackGeneration)
    var current = Number(currentGeneration)
    return isFinite(callback) && isFinite(current)
        && callback >= 0 && current >= 0
        && Math.floor(callback) === Math.floor(current)
}

// Resolve a complete stable-sink snapshot in one pure operation. This keeps
// rapid USB/Bluetooth/HDMI switches and ordinary level/mute changes on the
// same decision path, making it possible to verify every transition without
// depending on a live PipeWire daemon.
// Build the current Volume OSD payload directly instead of enqueueing it
// behind unrelated modes. A visible device-switch treatment survives later
// level/mute updates until that same Volume card expires.
function volumePresentationPayload(previousPayload, nextState, deviceChanged) {
    var previous = previousPayload && typeof previousPayload === "object" ? previousPayload : ({})
    var next = nextState && typeof nextState === "object" ? nextState : ({})
    var preserveDeviceChange = deviceChanged === true || previous.outputDeviceChanged === true
    var outputName = String(next.deviceName || "").trim()
    if (outputName === "") outputName = String(previous.outputDeviceName || "").trim()
    return {
        outputDeviceChanged: preserveDeviceChange,
        outputDeviceName: preserveDeviceChange ? outputName : "",
        volume: Math.max(0, Math.min(100, Number(next.volume) || 0)),
        muted: next.muted === true
    }
}

function resolveSinkUpdate(previousState, sink) {
    var previous = previousState || ({})
    var previousId = normalizedSinkId(previous.trackedSinkId)
    var initialized = previous.initialized === true
    var previousVolume = Number(previous.volume)
    var previousMuted = Boolean(previous.muted)

    var audio = sink && sink.audio ? sink.audio : null
    var nextVolume = audio ? normalizedVolume(audio.volume) : null
    var audioStateValid = audio !== null && nextVolume !== null && typeof audio.muted === "boolean"

    // A ready node may still expose a partial snapshot during a hotplug or
    // rebind. Never turn missing volume into 0% or missing mute into false;
    // keep the last complete values until both properties are valid.
    if (!sink || sink.ready !== true || sink.isSink === false || !audioStateValid) {
        return {
            ready: false,
            initialized: false,
            trackedSinkId: previousId,
            volume: isFinite(previousVolume) ? previousVolume : 0,
            muted: previousMuted,
            deviceName: String(previous.deviceName || ""),
            deviceIdentity: String(previous.deviceIdentity || ""),
            deviceProfile: String(previous.deviceProfile || ""),
            profileChanged: false,
            profileMetadataIncomplete: false,
            identityMetadataConflict: false,
            deviceChanged: false,
            audioChanged: false,
            volumeChanged: false,
            muteChanged: false
        }
    }

    var nextId = normalizedSinkId(sink.id)
    if (nextId < 0) {
        return {
            ready: false,
            initialized: false,
            trackedSinkId: previousId,
            volume: isFinite(previousVolume) ? previousVolume : 0,
            muted: previousMuted,
            deviceName: String(previous.deviceName || ""),
            deviceIdentity: String(previous.deviceIdentity || ""),
            deviceProfile: String(previous.deviceProfile || ""),
            profileChanged: false,
            profileMetadataIncomplete: false,
            identityMetadataConflict: false,
            deviceChanged: false,
            audioChanged: false,
            volumeChanged: false,
            muteChanged: false
        }
    }

    var identityMetadata = bluetoothAddressMetadata(sink)
    if (identityMetadata.conflict) {
        return {
            ready: false,
            initialized: false,
            trackedSinkId: previousId,
            volume: isFinite(previousVolume) ? previousVolume : 0,
            muted: previousMuted,
            deviceName: String(previous.deviceName || ""),
            deviceIdentity: String(previous.deviceIdentity || ""),
            deviceProfile: String(previous.deviceProfile || ""),
            profileChanged: false,
            profileMetadataIncomplete: false,
            identityMetadataConflict: true,
            deviceChanged: false,
            audioChanged: false,
            volumeChanged: false,
            muteChanged: false
        }
    }

    var nextMuted = audio.muted
    var nextName = deviceLabel(sink)
    var rawNextIdentity = deviceIdentity(sink)
    var previousProfile = normalizedDeviceText(previous.deviceProfile)
    var reportedProfile = deviceProfile(sink)
    var changedDevice = sinkIdentityChanged(
        previousId,
        nextId,
        previous.deviceIdentity,
        rawNextIdentity,
        previous.deviceName,
        nextName
    )
    var nextIdentity = mergeDeviceIdentity(previous.deviceIdentity, rawNextIdentity, changedDevice)
    // Profile metadata can disappear briefly while PipeWire tears down and
    // recreates a profile node. Treat a one-sided metadata gap as an uncertain
    // profile transition: the new level/mute snapshot is authoritative, but it
    // must not be mistaken for a user action. Preserve the last known profile
    // until the replacement node reports its profile again.
    var profileMetadataIncomplete = initialized && !changedDevice
        && ((previousProfile !== "" && reportedProfile === "")
            || (previousProfile === "" && reportedProfile !== ""))
    var nextProfile = reportedProfile !== "" ? reportedProfile
        : (!changedDevice ? previousProfile : "")
    var profileChanged = initialized && !changedDevice
        && previousProfile !== "" && nextProfile !== "" && previousProfile !== nextProfile
    // Profile changes and one-sided metadata gaps can legitimately refresh a
    // device's volume/mute values (for example Bluetooth A2DP <-> HFP) without
    // being user volume actions.
    // Volume/mute are snapshots of the currently selected PwNode, not a
    // shared cache. A device switch adopts that sink's own PipeWire values and
    // deliberately skips comparison with the previous sink's values. Per-device
    // persistence remains PipeWire's responsibility; this helper only compares
    // successive snapshots while the same physical output stays active.
    var audioChanges = initialized && !changedDevice && !profileChanged && !profileMetadataIncomplete
        ? audioStateChanged(previousVolume, previousMuted, nextVolume, nextMuted)
        : { volumeChanged: false, muteChanged: false, changed: false }

    return {
        ready: true,
        initialized: true,
        trackedSinkId: nextId,
        volume: nextVolume,
        muted: nextMuted,
        deviceName: nextName,
        deviceIdentity: nextIdentity,
        deviceProfile: nextProfile,
        profileChanged: profileChanged,
        profileMetadataIncomplete: profileMetadataIncomplete,
        identityMetadataConflict: false,
        deviceChanged: changedDevice,
        audioChanged: audioChanges.changed,
        volumeChanged: audioChanges.volumeChanged,
        muteChanged: audioChanges.muteChanged
    }
}
