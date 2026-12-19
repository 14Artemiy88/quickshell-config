# Settings tooltip primitive — KDE manual acceptance

## Purpose

Verify that the shared `SettingsToolTip` component visually matches the Settings design and that existing hover/search explanations remain usable. This is a visual/runtime check; source guards do not replace it.

## Cases

1. Open Settings and search for `Обои`. Hover the matching Launcher subtab, section heading and highlighted controls. The search breadcrumb/match explanation should appear in the same styled popup.
2. Hover a tab with an elided label. Its full label should remain available in the shared popup.
3. Hover a navigation folder with a search match. The match hint should take priority over the generic folder/page label.
4. Hover Settings action buttons and icon-only controls. Their existing action text should remain unchanged.
5. Hover the DND sender controls, Player cover checkbox and module geometry fields. The explanatory text should wrap and remain readable.
6. Check short and multi-line text. The popup should stay compact for short text and grow vertically for longer text without clipping.
7. Check light and dark Settings palettes. Background, border and text must follow Config colors; no platform-native tooltip surface should show through.
8. Use Tab/Shift+Tab, Enter and Space through the affected controls. Focus order and activation must remain unchanged; the tooltip popup must not steal focus.
9. Move the pointer away or close Settings while a tooltip is visible. The popup should disappear without remaining orphaned.

## Expected contract

- One consistent Settings surface, outline, Settings font and text padding across all migrated tooltips, without a decorative vertical accent stripe.
- Text wraps at the shared maximum width and uses plain text formatting.
- Existing caller-specific text, hover conditions, delay and anchor parent are preserved.
- Search-match explanations and F3/Shift+F3 guidance remain intact.
- No global preference, persistence key, dependency or non-Settings tooltip behavior is introduced.
