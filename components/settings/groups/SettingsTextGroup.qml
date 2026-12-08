import QtQuick
import "../../.."
import "../primitives"

// Semantic fieldset for text-related settings. Consumers compose one or more
// SettingsTextStyleEditor editors inside it so typography controls share a stable
// visual frame, reset scope, and search location.
SettingsGroup {
    id: root

    showFrame: true
    padding: 8
    contentSpacing: 3
    headingContentGap: 8
}
