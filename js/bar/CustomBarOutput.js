.pragma library

function utf8ByteLength(value) {
    var source = String(value === undefined || value === null ? "" : value)
    try {
        return encodeURIComponent(source).replace(/%[0-9A-F]{2}/g, "x").length
    } catch (error) {
        return -1
    }
}

// Append only after the incoming chunk has passed the byte-budget check. The
// returned text therefore never grows beyond maxBytes, even for unterminated
// output where a line-oriented parser would otherwise keep buffering forever.
function appendChunk(current, chunk, currentBytes, maxBytes) {
    var text = String(current === undefined || current === null ? "" : current)
    var addition = String(chunk === undefined || chunk === null ? "" : chunk)
    var used = Number(currentBytes)
    var limit = Number(maxBytes)
    used = Number.isFinite(used) && used > 0 ? Math.floor(used) : 0
    limit = Number.isFinite(limit) && limit >= 0 ? Math.floor(limit) : 0

    var addedBytes = utf8ByteLength(addition)
    if (addedBytes < 0) {
        return { accepted: false, error: "invalid_unicode", text: text, bytes: used }
    }
    if (used + addedBytes > limit) {
        return { accepted: false, error: "output_limit", text: text, bytes: used }
    }
    return { accepted: true, error: "", text: text + addition, bytes: used + addedBytes }
}
