# Player per-backend cover visibility — manual KDE tests

## Settings location

Open **Settings → Player → General → Player priority**. Each backend row has two independent checkboxes: the left checkbox enables/disables the source, and the right checkbox controls whether artwork from that backend is displayed.

## Manual acceptance

1. **Defaults:** open a profile that predates `showCover` or create a fresh profile. All backend cover checkboxes should be enabled, preserving the previous appearance.
2. **Main Player:** play a track in Spotify, disable only Spotify's cover checkbox, and confirm the Player module uses its existing no-cover fallback while title/artist, playback controls, progress and backend selection remain unchanged.
3. **Dashboard Media:** with the same Spotify track, open Dashboard and confirm the media card also uses its existing fallback. Re-enable Spotify's cover and confirm the artwork returns.
4. **Player OSD:** trigger a track-change OSD from a backend with artwork. With that backend's cover checkbox disabled, the OSD should use its configured fallback glyph in both standalone and notification-integrated presentation modes. Also toggle the checkbox while the media OSD is already visible; its image should switch immediately to/from the fallback without waiting for another track event.
5. **Isolation:** disable Spotify's cover, then play media from Mopidy or mpv. Their covers must remain visible until their own checkboxes are disabled.
6. **Backend switching:** change the active backend while the Player widget is visible. The cover policy must follow the active backend ID, not the previous source or list position.
7. **Priority independence:** disable a backend in the left checkbox and re-enable it. Its cover checkbox must retain its own value.
8. **Persistence:** save a profile with one hidden cover, switch profiles and return. The exact per-backend cover choice must be restored.
9. **Reset:** change multiple cover checkboxes, then reset the Player General page. Values from the active profile must return. A legacy profile with no `showCover` fields must show all covers by default.
10. **Malformed/sparse entries:** when testing a hand-edited profile, missing `showCover` values should default to visible; duplicate or unknown backend IDs must not create extra settings rows.

## Acceptance boundary

Shell/source tests validate the helper, settings wiring, profile normalization and the three artwork rendering routes. The actual QML rendering and visual fallback need confirmation in a live Quickshell/KDE session; registration or delimiter checks are not a substitute for that check.
