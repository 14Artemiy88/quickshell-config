#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = process.argv[2];
const read = file => fs.readFileSync(path.join(root, file), 'utf8');
const expect = (file, token, description) => {
  assert.ok(read(file).includes(token), `${description}: ${file}`);
};
const count = (source, token) => source.split(token).length - 1;

// Custom Settings controls own their backgrounds, so they must explicitly use
// the shared radius helper rather than silently inheriting a fixed value.
expect('components/settings/sections/SettingsWeatherSection.qml',
  'radius: Config.scaledCornerRadius(Config.radius)', 'weather token field radius follows global scale');
expect('components/settings/sections/SettingsColorsSection.qml',
  'height: 42\n                                radius: Config.scaledCornerRadius(5)', 'selectable theme rows follow global scale');

// Modal editors are independent surfaces and need the same corner contract.
expect('components/CalendarWidget.qml',
  'border.width: 1\n                    radius: Config.scaledCornerRadius(4)', 'calendar note editor input follows global scale');
expect('components/Dashboard.qml',
  'height: 24\n        radius: Config.scaledCornerRadius(6)', 'Dashboard card-reorder handle follows global scale');

// Mopidy owns several hover/action surfaces outside the shared button
// primitive. Preserve each component's 100% baseline while scaling it.
const mopidyExpectations = [
  ['components/mopidy/MopidyTopPanel.qml', 'radius: Config.scaledCornerRadius(4)', 'volume hover surface'],
  ['components/mopidy/MopidyFileBrowser.qml', 'radius: Config.scaledCornerRadius(4)', 'browse row and hover frame'],
  ['components/mopidy/MopidyFileBrowser.qml', 'radius: Config.scaledCornerRadius(3)', 'browse add action'],
  ['components/mopidy/MopidyLibraryView.qml', 'radius: Config.scaledCornerRadius(4)', 'playlist, empty-state and search surfaces'],
  ['components/mopidy/MopidyPlaylistContents.qml', 'radius: Config.scaledCornerRadius(4)', 'playlist row surface'],
  ['components/mopidy/MopidyQueueTrackRow.qml', 'radius: Config.scaledCornerRadius(4)', 'queue row surface'],
  ['components/mopidy/MopidyAlbumHeader.qml', '? Config.scaledCornerRadius(3) : 0', 'album hover/frame surface'],
  ['components/mopidy/Mopidy.qml', 'radius: Config.scaledCornerRadius(4)', 'transient add-notice popup']
];
for (const [file, token, description] of mopidyExpectations) expect(file, token, description);
assert.equal(count(read('components/mopidy/MopidyLibraryView.qml'), 'radius: Config.scaledCornerRadius(4)'), 4,
  'all four custom Library view surfaces use the shared radius helper');
assert.equal(count(read('components/mopidy/MopidyFileBrowser.qml'), 'radius: Config.scaledCornerRadius(4)'), 2,
  'both browse row and hover-frame surfaces use the shared radius helper');

// The three wallpaper scope controls and its favorite action are buttons,
// not decorative icons, so their radii follow the same setting.
const launcher = read('components/launcher/Launcher.qml');
assert.equal(count(launcher, 'Accessible.name: "Область обоев:'), 3, 'all wallpaper scope controls remain present');
for (const label of ['Все', 'Избранное', 'Недавние']) {
  const marker = `Accessible.name: "Область обоев: ${label}"`;
  const index = launcher.indexOf(marker);
  assert.ok(index >= 0 && launcher.slice(index, index + 500).includes('radius: Config.scaledCornerRadius(7)'),
    `wallpaper scope ${label} follows global radius scale`);
}
expect('components/launcher/Launcher.qml',
  'height: 30\n                            radius: Config.scaledCornerRadius(8)\n                            color: theme.surfaceAlt',
  'wallpaper favorite action follows global radius scale');

console.log('PASS: remaining Settings, Calendar, Dashboard, Launcher and Mopidy interactive surfaces use global corner-radius scaling.');
NODE
