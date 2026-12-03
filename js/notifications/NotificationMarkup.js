.pragma library

// Convert the deliberately small Pango/KDE notification markup subset into
// safe RichText. Body typography belongs to the Notifications setting, so
// sender-provided font_family attributes are intentionally ignored.
function formatTag(root, tag, linkStyle) {
    const parsed = /^<(\/?)\s*(b|strong|i|em|u|a|br|html|tt|span)\b([^>]*)>$/i.exec(tag)
    if (!parsed) return root.escapeNotificationText(tag)

    const isClosing = parsed[1] === "/"
    const name = String(parsed[2] || "").toLowerCase()
    const attributes = String(parsed[3] || "")

    // KDE/Qt applications commonly wrap notification bodies in <html> and
    // use <tt> for executable paths. Strip the outer wrapper and translate
    // <tt> into a controlled monospace span.
    if (name === "html") return ""
    if (name === "tt")
        return isClosing ? "</span>" : '<span style="font-family: monospace;">'

    if (name === "span") {
        if (isClosing) return "</span>"

        // Translate only the supported Pango attributes. Never forward an
        // arbitrary style string or a sender-supplied font family to RichText.
        const styles = []
        const foregroundMatch = /\bforeground\s*=\s*(["'])(.*?)\1/i.exec(attributes)
        const backgroundMatch = /\bbackground\s*=\s*(["'])(.*?)\1/i.exec(attributes)
        const weightMatch = /\bweight\s*=\s*(["'])(.*?)\1/i.exec(attributes)
        const styleMatch = /\bstyle\s*=\s*(["'])(.*?)\1/i.exec(attributes)
        const underlineMatch = /\bunderline\s*=\s*(["'])(.*?)\1/i.exec(attributes)
        const strikeMatch = /\bstrikethrough\s*=\s*(["'])(.*?)\1/i.exec(attributes)

        const foreground = foregroundMatch ? root.safeNotificationColor(foregroundMatch[2]) : ""
        const background = backgroundMatch ? root.safeNotificationColor(backgroundMatch[2]) : ""
        if (foreground) styles.push("color: " + foreground + ";")
        if (background) styles.push("background-color: " + background + ";")

        if (weightMatch) {
            const weight = String(weightMatch[2] || "").trim().toLowerCase()
            if (/^(?:normal|bold|bolder|lighter|[1-9]00)$/.test(weight))
                styles.push("font-weight: " + weight + ";")
        }
        if (styleMatch) {
            const fontStyle = String(styleMatch[2] || "").trim().toLowerCase()
            if (/^(?:normal|italic|oblique)$/.test(fontStyle))
                styles.push("font-style: " + fontStyle + ";")
        }

        const decorations = []
        if (underlineMatch) {
            const underline = String(underlineMatch[2] || "").trim().toLowerCase()
            if (underline === "double") decorations.push("underline double")
            else if (/^(?:single|low|error)$/.test(underline)) decorations.push("underline")
        }
        if (strikeMatch && /^(?:true|yes|1)$/i.test(String(strikeMatch[2] || "").trim()))
            decorations.push("line-through")
        if (decorations.length > 0) styles.push("text-decoration: " + decorations.join(" ") + ";")

        return styles.length > 0
            ? '<span style="' + root.escapeNotificationAttribute(styles.join(" ")) + '">'
            : "<span>"
    }

    if (isClosing) {
        if (name === "strong") return "</b>"
        if (name === "em") return "</i>"
        if (name === "b" || name === "i" || name === "u" || name === "a")
            return "</" + name + ">"
        return ""
    }

    if (name === "br") return "<br>"
    if (name === "b" || name === "strong") return "<b>"
    if (name === "i" || name === "em") return "<i>"
    if (name === "u") return "<u>"

    // Rebuild links only from a safe href and the caller-provided trusted style.
    const hrefMatch = /\bhref\s*=\s*(["'])(.*?)\1/i.exec(attributes)
    if (!hrefMatch) return root.escapeNotificationText(tag)

    const href = String(hrefMatch[2] || "")
    const safeHref = root.escapeNotificationAttribute(href)
    const safeStyle = root.escapeNotificationAttribute(linkStyle)
    return '<a href="' + safeHref + '" style="' + safeStyle + '">'
}
