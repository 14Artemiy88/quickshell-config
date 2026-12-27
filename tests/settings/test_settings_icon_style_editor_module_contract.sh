#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTIONS="$ROOT/components/settings/sections"
EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"
VARIANT_ROW="$ROOT/components/settings/groups/SettingsIconVariantRow.qml"
LAUNCHER="$SECTIONS/SettingsLauncherSection.qml"
WEATHER="$SECTIONS/SettingsWeatherSection.qml"

[[ -s "$EDITOR" && -s "$VARIANT_ROW" && -s "$LAUNCHER" && -s "$WEATHER" ]] || {
    echo 'Shared icon editor module contract sources are missing' >&2
    exit 1
}

mapfile -t consumers < <(grep -RIlF --include='*.qml' 'SettingsIconStyleEditor {' "$SECTIONS" | sort)
((${#consumers[@]} >= 10)) || {
    printf 'Expected at least 30 shared icon editor instances, found %s\n' "${#consumers[@]}" >&2
    exit 1
}

for file in "${consumers[@]}"; do
    if [[ "$file" == "$WEATHER" ]]; then
        # Weather has nine independent direction Glyph/font rows. The dynamic
        # family replaces the single iconProperty, while all six style fields
        # remain shared by the whole direction family.
        for property in iconVariants sizeProperty colorProperty offsetXProperty offsetYProperty enabledProperty; do
            qsw_assert_all_brace_blocks_contain "$file" 'SettingsIconStyleEditor {' "$property:" "Weather direction-family editor exposes $property"
        done
        qsw_assert_count "$file" 'SettingsIconStyleEditor {' 1 'Weather has one shared dynamic direction-family editor'
    elif [[ "${file##*/}" == "SettingsBarSection.qml" ]]; then
        # Bar dynamically builds icon/font variants from KDE's configured
        # layouts, while Gmail remains a normal icon role.
        qsw_assert_contains "$file" 'iconVariants: root.keyboardIconVariants' 'Bar keyboard editor is supplied with dynamic layout variants'
        qsw_assert_contains "$file" 'iconVariantValueWriter: function(variant, glyph)' 'Bar writes a keyboard glyph through the shared variant primitive'
        qsw_assert_contains "$file" 'fontVariantValueWriter: function(variant, fontFamily)' 'Bar writes a per-layout font through the shared variant primitive'
        qsw_assert_all_brace_blocks_contain "$file" 'SettingsIconStyleEditor {' 'targetObject:' 'Bar editors have an explicit style target'
        qsw_assert_all_brace_blocks_contain "$file" 'SettingsIconStyleEditor {' 'settingsObject:' 'Bar editors have an explicit persistence owner'
        qsw_assert_count "$file" 'SettingsIconStyleEditor {' 3 'Bar has dynamic keyboard, Updates, and Gmail icon editors'
    elif [[ "${file##*/}" == "SettingsWindowSection.qml" ]]; then
        # The help marker is shown/hidden by the global comments toggle, so it
        # deliberately has no second per-icon enabled checkbox.
        for property in iconProperty sizeProperty colorProperty offsetXProperty offsetYProperty; do
            qsw_assert_all_brace_blocks_contain "$file" 'SettingsIconStyleEditor {' "$property:" "Help-marker editor exposes $property"
        done
        qsw_assert_not_contains "$file" 'enabledProperty:' 'Help-marker visibility remains controlled by the global comments preference'
    elif [[ "${file##*/}" == "SettingsCalendarSection.qml" ]]; then
        # The date-mark icon is the actual action affordance; hiding its glyph
        # would leave an invisible button, so only that editor intentionally
        # omits the per-icon enabled checkbox. The other three calendar glyphs
        # retain their existing independent visibility controls.
        for property in iconProperty sizeProperty colorProperty offsetXProperty offsetYProperty; do
            qsw_assert_all_brace_blocks_contain "$file" 'SettingsIconStyleEditor {' "$property:" "Calendar editors expose $property"
        done
        qsw_assert_count "$file" 'enabledProperty:' 3 'only the three optional Calendar glyph roles expose a per-icon enabled checkbox'
    else
        for property in iconProperty sizeProperty colorProperty offsetXProperty offsetYProperty enabledProperty; do
            qsw_assert_all_brace_blocks_contain "$file" 'SettingsIconStyleEditor {' "$property:" "${file##*/} editors expose $property"
        done
    fi
    qsw_assert_all_brace_blocks_contain "$file" 'SettingsIconStyleEditor {' 'targetObject:' "${file##*/} editors have an explicit Config target"
    qsw_assert_all_brace_blocks_contain "$file" 'SettingsIconStyleEditor {' 'settingsObject:' "${file##*/} editors have an explicit persistence owner"
done

# Glyph families keep per-variant Glyph/font values, and the same profile/reset
# revision token must refresh both controls after external profile changes.
for token in \
    'property string iconProperty:' \
    'property string fontProperty:' \
    'root.targetObject[root.iconProperty] = next' \
    'typeof root.iconValueReader === "function"' \
    'root.iconValueWriter(root.variant, next)' \
    'typeof root.fontValueReader === "function"' \
    'root.fontValueWriter(root.variant, value)' \
    'externalValueRevision: root.externalValueRevision' \
    'root.settingsObject.save()'; do
    qsw_assert_contains "$VARIANT_ROW" "$token" "Weather variant row contract: $token"
done

# Launcher is deliberately outside the module migration scope.
qsw_assert_not_contains "$LAUNCHER" 'SettingsIconStyleEditor {' 'Launcher remains outside the module icon primitive migration'
qsw_assert_not_contains "$LAUNCHER" 'launcherTabIconStyles' 'Launcher does not carry module icon-style configuration'

# The color field width is owned by the shared primitive. Any explicit local
# width is permitted only when it matches the shared 104px column.
qsw_assert_contains "$EDITOR" 'property int colorWidth: 104' 'shared color column remains at the accepted width'
qsw_assert_contains "$EDITOR" 'property int colorFieldWidth: 58' 'shared non-compact color field keeps the accepted width'
if grep -RhoE 'colorWidth:[[:space:]]*[0-9]+' "$SECTIONS" --include='*.qml' | grep -Ev '^colorWidth:[[:space:]]*104$' >/dev/null; then
    echo 'A module overrides the shared icon color-column width with a divergent value' >&2
    exit 1
fi
if grep -RhoE 'colorFieldWidth:[[:space:]]*[0-9]+' "$SECTIONS" --include='*.qml' | grep -Ev '^colorFieldWidth:[[:space:]]*58$' >/dev/null; then
    echo 'A module overrides the shared icon color-field width with a divergent value' >&2
    exit 1
fi

qsw_assert_delimiter_balance "$EDITOR" 'shared icon editor delimiter balance'
qsw_assert_delimiter_balance "$VARIANT_ROW" 'shared icon variant row delimiter balance'
printf 'Module icon editor contract: %s consumer files / all six parameters / Launcher excluded: PASS\n' "${#consumers[@]}"
