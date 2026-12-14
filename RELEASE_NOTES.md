# v2116

## Keep Timer Options anchored to the selected row during close

- Capture the selected timer row's vertical center before a same-row toggle or close-before-switch clears `selectedFile`.
- Keep the captured anchor through the full exit animation so first-row and third-row options cards cannot jump toward the fallback/second-row position.
- Outside-click dismissal captures the same anchor; deletion captures it before removing the selected row.
- Retain the frozen anchor through a queued switch and clear it only after the next timer is committed or the overlay has fully closed.
- Added QML cases for first/third-row anchor stability and structural guards that capture happens before selection changes.

## Validation

- Timer options selection state, vertical anchor, close animation, clipped slide, and QML suite registration: PASS.
- Live Timer Options QML rendering requires Quickshell and must be verified on KDE.

# v2114

## Correct Breeze Dark palette to match KDE upstream

- Replaced approximate/legacy gray values with the current KDE `BreezeDark.colors` roles and the QPalette derived from that scheme.
- Window surfaces use `#202326`, View surfaces `#141618`, normal foreground `#fcfcfc`, inactive foreground `#a1a9b1`, disabled Text `#606263`, Plasma selection `#3daee9`, and links `#1d99f3`.
- UI outlines/tracks use the derived KDE QPalette Light (`#393e43`), Midlight (`#2e3337`), and AlternateBase (`#1d1f22`) shade instead of unrelated generic grays.
- Preserved the project's translucent surfaces by adapting alpha only; RGB source colors follow the upstream KDE scheme.
- Expanded the palette QML assertions to cover the actual KDE role mapping, and updated the coverage matrix.

## Validation

- Breeze Dark core roles match KDE's upstream `colors/BreezeDark.colors` values: PASS.
- Full 51-color palette schema, preview/apply, and independent component-color preservation: covered by the existing palette QML suite.
- Live QML/theme rendering requires Quickshell and must be verified on KDE.

## Add KDE Breeze Dark theme

- Added a separate built-in `Breeze Dark` palette alongside the existing light `Breeze` theme.
- Based dark surfaces and foregrounds on KDE Breeze Dark foundations: charcoal window/view surfaces, light foregrounds, muted inactive text, and the standard Plasma blue accent.
- Adapted translucent widget, calendar, Settings, player overlay, volume track, metric track, and Top Apps track colors for the existing widget presentation model.
- Integrated Breeze Dark with the shared theme selector, preview, Theme Editor, profile persistence, apply lifecycle, and user-scoped independent color preservation.
- Expanded the theme palette QML coverage to validate both variants and updated the built-in theme palette count in Top Apps coverage.

## Validation

- Breeze Light and Breeze Dark palette schema (51 colors each), preview, apply, and independent color preservation: PASS.
- Theme palette structural and QML suite registration checks: PASS.
- Top Apps built-in palette coverage: updated for the additional built-in theme.
- Live QML rendering requires Quickshell and must be verified on KDE.

# v2112

## Add KDE Breeze light theme

- Added the built-in `Breeze` palette based on KDE Plasma's Breeze light color scheme: neutral light surfaces, charcoal foregrounds, and the standard Plasma blue accent.
- Adapted the palette's surface alpha values for the translucent quickshell-widgets module and calendar backgrounds.
- Added a localized theme description and integrated the palette with the existing preview, theme editor, profile, and apply lifecycle.
- Preserved user-scoped independent colors (Settings background, Player progress colors, and Top Apps bar colors) when switching to Breeze, matching the existing theme-manager contract.
- Added a registered QML theme palette suite covering built-in registration, core KDE colors, complete managed-color coverage, preview, application, and preservation of independent colors.

## Validation

- Breeze palette smoke (51 color entries, apply, independent color preservation, modified-state check): PASS.
- Settings theme editor/list checks: PASS.
- Theme palette QML suite is registered in `CHECK.sh`; it is skipped in this build environment because Quickshell runtime is unavailable and must execute on KDE.
- Test inventory audit: 724 registrations / 724 categorized test files; no missing, unregistered, repeated, or exact duplicate tests.
