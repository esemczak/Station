const {test} = require('node:test');
const assert = require('node:assert/strict');
const saver = require('../../lib/displays/Screensaver.js');

const laptop = {name: 'eDP-1', x: 0, y: 0, width: 1600, height: 1000};
const studio = {name: 'DP-1', x: -2560, y: 0, width: 2560, height: 1440};

test('preferences default off at the lowest step and clamp the level', () => {
  assert.deepEqual(saver.settings(undefined), {enabled: false, brightness: 0});
  assert.deepEqual(saver.settings({enabled: true, brightness: 12.6}), {enabled: true, brightness: 13});
  assert.equal(saver.settings({enabled: 'true'}).enabled, false);
  assert.equal(saver.settings({brightness: -5}).brightness, 0);
  assert.equal(saver.settings({brightness: 120}).brightness, 100);
  assert.equal(saver.settings({brightness: 'bad'}).brightness, 0);
});

test('only an active laptop with an active external display is covered', () => {
  assert.equal(saver.target(true, [studio, laptop]), 'eDP-1');
  assert.equal(saver.target(false, [studio, laptop]), '');
  assert.equal(saver.target(true, [laptop]), '');
  assert.equal(saver.target(true, [studio]), '');
  assert.equal(saver.target(true, [laptop, {...studio, disabled: true}]), '');
  assert.equal(saver.target(true, [{...laptop, disabled: true}, studio]), '');
  assert.equal(saver.target(true, null), '');
  assert.equal(saver.target(true, {0: studio, 1: laptop, length: 2}), 'eDP-1');
});

test('it waits for the pointer and focus to leave the laptop and the panel to close', () => {
  assert.equal(saver.mayShow(laptop, {x: -20, y: 150}, 'DP-1', false), true);
  assert.equal(saver.mayShow(laptop, {x: 20, y: 150}, 'DP-1', false), false);
  assert.equal(saver.mayShow(laptop, {x: -20, y: 150}, 'eDP-1', false), false);
  assert.equal(saver.mayShow(laptop, {x: -20, y: 150}, 'DP-1', true), false);
  assert.equal(saver.mayShow(laptop, null, 'DP-1', false), false);
  assert.equal(saver.mayShow(null, {x: -20, y: 150}, 'DP-1', false), false);
});

test('cursor and weather output are parsed defensively', () => {
  assert.deepEqual(saver.cursor('{"x": -10.5, "y": 4}'), {x: -10.5, y: 4});
  assert.equal(saver.cursor('nope'), null);
  assert.equal(saver.cursor('{"x": "1", "y": 2}'), null);
  assert.equal(saver.weather('  21°C  ☀\n wind 5 km/h '), '21°C ☀ wind 5 km/h');
  assert.equal(saver.weather('Weather unavailable\n'), '');
  assert.equal(saver.weather('x'.repeat(5000)), '');
  assert.equal(saver.weather('y'.repeat(300)).length, 180);
});

test('the calendar is six Monday-first weeks with today marked', () => {
  const days = saver.calendarDays(2026, 11, 7);
  assert.equal(days.length, 42);
  assert.deepEqual(days[0], {day: 30, currentMonth: false, today: false});
  assert.equal(days.filter(d => d.today).length, 1);
  assert.equal(days.find(d => d.today).day, 7);
  assert.equal(days.filter(d => d.currentMonth).length, 31);
});

test('the overlay stays black on any theme, so an OLED laptop panel is mostly off', () => {
  const overlay = require('node:fs').readFileSync(require('node:path').join(__dirname, '../../lib/displays/ScreensaverOverlay.qml'), 'utf8');
  assert.match(overlay, /^  color: "black"$/m);
  assert.doesNotMatch(overlay, /Color\.popups/);
});
