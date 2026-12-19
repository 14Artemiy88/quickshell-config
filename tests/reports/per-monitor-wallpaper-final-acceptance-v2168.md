# Per-monitor wallpaper — final acceptance and workstream closure (v2168)

## Closure decision

The per-monitor wallpaper directory and physical target-indicator workstream is
closed in v2168. The user explicitly accepted v2167 with “всё ок”; v2167 is
the accepted production baseline. This closure adds documentation and coverage
provenance only. No production code or runtime behavior changed.

## Acceptance history

- **v2165:** The user confirmed that searching for `Обои` exposed the Launcher
  → Search → Wallpapers subtab and that the accent frame appeared and followed
  the selected physical monitor.
- **v2166:** The user reported “всё ок” after the Process.onExited warning fix
  and the frame inset adjustment from 8px to 4px. This release became the
  accepted stable base.
- **v2167:** The user again explicitly confirmed “всё ок” after the connector
  lifecycle audit. v2168 records this as aggregate target-machine acceptance
  and promotes v2167 as the accepted stable base.

The user did not provide a per-case checklist with connector names, individual
pass/fail marks, Plasma logs, or a screen recording. Therefore this report does
not claim independently evidenced results for each physical scenario. The
aggregate user acceptance is recorded as such rather than fabricating a
per-test transcript.

## Final implementation contract

- `launcherWallpaperDirectoryOverrides` maps exact, case-sensitive connector
  names to paths. The global `launcherWallpaperDirectory` remains fallback.
- Only a unique, connected connector can resolve an override or be targeted.
  Disconnected entries remain stored and become eligible again only when the
  same exact connector returns.
- The wallpaper picker uses one catalogue process and generation checks.
  Stale responses and stale process exits are rejected before catalogue state
  mutation. A broken per-monitor directory reports an error rather than
  silently substituting the global catalogue.
- The Settings editor remains in Launcher → Search → Wallpapers. Search results
  retain the subtab breadcrumb and highlight.
- The target indicator is a click-through, non-focusable accent frame on the
  selected physical output. The accepted inset is 4px; the border remains 4px.
- Plasma application resolves the selected output by connector at apply time.
  A connector that disappears before apply is rejected; no positional or
  all-screen fallback is used.
- Favorites remain keyed by full image path. Recent/applied/restore state
  remains connector-scoped. Settings schema remains v7; wallpaper preference
  data schema remains v1.

## Evidence matrix

| Area | Automated evidence | Acceptance status |
|---|---|---|
| Settings search route and subtab highlighting | Settings search source/UI guards and QML suite registration | User confirmed v2165 behavior; QML runtime unavailable in build environment |
| Physical target frame | Source/registration guards for exact connector, overlay lifecycle, click-through/focus contract and 4px inset | User confirmed v2165/v2166 behavior; aggregate v2167 acceptance |
| Catalogue selection and generation | Wallpaper preference suite source guards and JS helper tests | Automated PASS; QML runtime SKIP |
| Connector identity and screen reorder | Screen identity tests and simulated QML lifecycle case | Automated PASS; aggregate user acceptance v2167 |
| Disconnect/reconnect | Simulated QML lifecycle case verifies global fallback, retained override and reactivation | Automated simulation PASS; aggregate user acceptance v2167; no itemized hotplug log supplied |
| Apply-time output disappearance | Mocked Plasma backend test requires safe failure if connector is missing | Automated PASS; aggregate user acceptance v2167 |
| Plasma restore persistence | Restore/migration tests and connector-scoped applied-state coverage | Automated PASS; aggregate user acceptance v2167; no itemized restart log supplied |
| Profiles and Settings persistence | Profile snapshot/apply/reset, legacy default, sparse replacement and dirty-scope tests | Automated PASS |
| Backend/process boundary | Single catalogue worker, Plasma connector targeting, swww output targeting | Automated PASS |

## Remaining evidence limitations

- The build environment does not contain `quickshell`/`qs`; actual QML suite
  execution is SKIP. Static source and registration checks are not a substitute
  for running the UI.
- No itemized user-provided KDE checklist/logs were attached to the v2167
  acceptance. This report therefore preserves aggregate user acceptance
  without attributing individual results or exact connector names.
- Full CHECK is deferred to v2200 under the project's milestone rule.

## Next project item

The next unresolved acceptance item is the v2155 notification sender-activation
change. On KDE/Plasma, verify notification default-action activation and the
DesktopEntry fallback, including whether the intended application and
conversation/tab are opened when the payload supports it. Do not reimplement
the flow absent a reproducible failure.
