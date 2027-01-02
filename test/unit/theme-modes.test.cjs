const {test} = require('node:test');
const assert = require('node:assert/strict');
const modes = require('../../lib/thememodes/ThemeModes.js');

const at = (h, m) => new Date(2026, 11, 7, h, m, 0, 0);
const themes = [
  {name: 'flexoki-light', label: 'Flexoki Light', backgrounds: [
    {path: '/b/flexoki-light/1.png', omarchy: '/b/flexoki-light/1.png'},
    {path: '/b/flexoki-light/2.png', omarchy: '/b/flexoki-light/2.png'}]},
  {name: 'tokyo-night', label: 'Tokyo Night', backgrounds: [
    {path: '/b/tokyo-night/1.png', omarchy: '/b/tokyo-night/1.png'}]}];

test('settings check every field and fall back to safe defaults', () => {
  assert.deepEqual(modes.settings(null), {mode: 'dark', automatic: false, source: 'schedule',
    lightStart: '07:00', darkStart: '19:00', lightTheme: '', darkTheme: '', lightBackground: '', darkBackground: ''});
  const bad = modes.settings({mode: 'x', automatic: 'yes', source: 'moon', lightStart: '25:00', darkStart: '7:5',
    lightTheme: '../etc', darkTheme: '-rf', lightBackground: 'relative.png', darkBackground: '/a/../b.png'});
  assert.equal(bad.mode, 'dark'); assert.equal(bad.automatic, false); assert.equal(bad.source, 'schedule');
  assert.equal(bad.lightStart, '07:00'); assert.equal(bad.darkStart, '19:00');
  assert.equal(bad.lightTheme, ''); assert.equal(bad.darkTheme, '');
  assert.equal(bad.lightBackground, ''); assert.equal(bad.darkBackground, '');
  assert.equal(modes.settings({lightStart: '6:30'}).lightStart, '06:30');
  assert.equal(modes.settings({darkTheme: 'Tokyo Night'}).darkTheme, '');
});

test('schedule picks light between the start times, also across midnight', () => {
  const p = modes.settings({automatic: true, lightStart: '07:00', darkStart: '19:00'});
  assert.equal(modes.automaticMode(p, false, at(6, 59)), 'dark');
  assert.equal(modes.automaticMode(p, false, at(7, 0)), 'light');
  assert.equal(modes.automaticMode(p, false, at(18, 59)), 'light');
  assert.equal(modes.automaticMode(p, false, at(19, 0)), 'dark');
  const night = modes.settings({automatic: true, lightStart: '22:00', darkStart: '06:00'});
  assert.equal(modes.automaticMode(night, false, at(23, 0)), 'light');
  assert.equal(modes.automaticMode(night, false, at(3, 0)), 'light');
  assert.equal(modes.automaticMode(night, false, at(12, 0)), 'dark');
  const same = modes.settings({automatic: true, mode: 'light', lightStart: '08:00', darkStart: '08:00'});
  assert.equal(modes.automaticMode(same, false, at(12, 0)), 'light');
});

test('battery source is dark on battery and light on power', () => {
  const p = modes.settings({automatic: true, source: 'battery'});
  assert.equal(modes.automaticMode(p, true, at(12, 0)), 'dark');
  assert.equal(modes.automaticMode(p, false, at(12, 0)), 'light');
});

test('the next check lands just past the next switch and never waits past the cap', () => {
  const p = modes.settings({automatic: true, lightStart: '07:00', darkStart: '19:00'});
  assert.equal(modes.nextCheck(p, at(6, 55)), 5 * 60 * 1000 + 1000);
  assert.equal(modes.nextCheck(p, at(12, 0)), modes.MAX_SCHEDULE_WAIT_MS);
  assert.equal(modes.nextCheck(modes.settings({automatic: false}), at(6, 55)), modes.MAX_SCHEDULE_WAIT_MS);
  assert.equal(modes.nextCheck(modes.settings({automatic: true, source: 'battery'}), at(6, 55)), modes.MAX_SCHEDULE_WAIT_MS);
});

test('plan switches theme, then background, and only with listed choices', () => {
  const p = modes.settings({lightTheme: 'flexoki-light', lightBackground: '/b/flexoki-light/2.png', darkTheme: 'tokyo-night'});
  let r = modes.plan(p, 'light', themes, 'tokyo-night', '/b/tokyo-night/1.png');
  assert.equal(r.kind, 'theme'); assert.equal(r.theme.name, 'flexoki-light'); assert.equal(r.background.path, '/b/flexoki-light/2.png');
  r = modes.plan(p, 'light', themes, 'flexoki-light', '/b/flexoki-light/1.png');
  assert.equal(r.kind, 'background');
  r = modes.plan(p, 'light', themes, 'flexoki-light', '/b/flexoki-light/2.png');
  assert.equal(r.kind, 'none');
  r = modes.plan(modes.settings({lightTheme: 'flexoki-light', lightBackground: '/elsewhere.png'}), 'light', themes, 'x', '');
  assert.equal(r.kind, 'theme'); assert.equal(r.background, null);
  assert.equal(modes.plan(modes.settings({lightTheme: 'gone'}), 'light', themes, 'x', '').kind, 'none');
  assert.equal(modes.plan(modes.settings({}), 'dark', themes, 'x', '').kind, 'none');
});

test('a resolved bundled background counts as the same file within the theme', () => {
  const bg = {path: '/usr/share/omarchy/themes/x/backgrounds/1.png', omarchy: '/s/current/theme/backgrounds/1.png', file: '1.png'};
  assert.equal(modes.sameBackground(bg, '/home/u/.config/omarchy/current/theme/backgrounds/1.png'), true);
  assert.equal(modes.sameBackground(bg, '/s/current/theme/backgrounds/2.png'), false);
  assert.equal(modes.sameBackground(bg, ''), false);
});

test('the theme on screen is captured with its background, only when the lists hold them', () => {
  const list = [{name: 'x', label: 'X', default: '/usr/x/1.png', backgrounds: [
    {path: '/usr/x/1.png', omarchy: '/state/theme/backgrounds/1.png', file: '1.png'},
    {path: '/home/u/x/2.png', omarchy: '/home/u/x/2.png', file: '2.png'}]}];
  assert.deepEqual(modes.captured(list, 'x', '/state/theme/backgrounds/1.png'), {theme: 'x', background: '/usr/x/1.png'});
  assert.deepEqual(modes.captured(list, 'x', '/home/u/x/2.png'), {theme: 'x', background: '/home/u/x/2.png'});
  // A custom image or video is never mistaken for a theme background with the same file name.
  assert.deepEqual(modes.captured(list, 'x', '/home/u/Pictures/1.png'), {theme: 'x', background: ''});
  assert.deepEqual(modes.captured(list, 'x', ''), {theme: 'x', background: ''});
  assert.equal(modes.captured(list, 'gone', '/usr/x/1.png'), null);
  assert.equal(modes.captured([], 'x', ''), null);
  assert.equal(modes.captured(list, '', ''), null);
});

test('a preset matches the capture only when its theme and background both do', () => {
  const p = modes.settings({lightTheme: 'x', lightBackground: '/usr/x/1.png', darkTheme: 'x'});
  const capture = {theme: 'x', background: '/usr/x/1.png'};
  assert.equal(modes.holds(p, 'light', capture), true);
  assert.equal(modes.holds(p, 'dark', capture), false);
  assert.equal(modes.holds(p, 'dark', {theme: 'x', background: ''}), true);
  assert.equal(modes.holds(p, 'light', null), false);
});
