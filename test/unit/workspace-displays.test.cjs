const test = require('node:test');
const assert = require('node:assert/strict');
const { runtimeSource, qmlFunction } = require('../helpers/runtime-source.cjs');
const G = require('../../lib/stations/Grid.js');
const Model = require('../../lib/displays/Model.js');
const Store = require('../../lib/platform/Store.js');
const source = runtimeSource();

const laptop = name => ({ name, model: '0x07C6', description: 'LG Display 0x07C6', serial: '' });
const studio = name => ({ name, model: 'StudioDisplay', description: 'Apple StudioDisplay 0xB6', serial: '0xB6' });
const strip = name => ({ name, model: '12.3FHD', description: 'RTK 12.3FHD L56', serial: 'L56' });

// The Service functions that own the saved layout, over a fake desktop.
function desktop(config) {
  const c = { Grid: G, Model, Store, state: 'idle', monitors: [], lanes: {}, unmanaged: [], omarchyBlocks: null,
    previewApplied: null, observedMonitorSignature: '', config: Store.loadConfig(config),
    workspaceData: { pending: null }, removalGrace: { running: false }, workspaceMap: null,
    displayController: { validConnector: () => true, syncDisplayDraft() {} }, monitorSignature: () => '',
    store: { saveConfig() {} }, workspace: { reconcile() { c.workspaceMap = c.targetMapping(); } } };
  for (const name of ['targetMapping', 'updateAssignments', 'setWorkspaceSetting']) c[name] = qmlFunction(source, name, c);
  c.plug = (...monitors) => {
    c.monitors = monitors;
    c.updateAssignments();
    c.workspaceMap = c.targetMapping();
    return Object.fromEntries(c.workspaceMap.outputs.map((name, i) => [name, c.workspaceMap.owned && [...c.workspaceMap.owned[i]]]));
  };
  // A shell restart keeps only what was written.
  c.restart = () => desktop(JSON.parse(JSON.stringify(c.config)));
  c.assign = lists => c.setWorkspaceSetting('workspaces', { workspaceMode: 'nonrepetitive',
    workspaceLayout: { repetitive: {}, nonrepetitive: lists } });
  return c;
}

test('Non-repetitive workspaces follow the display when its connector changes', () => {
  let c = desktop({});
  c.plug(laptop('eDP-1'), studio('DP-2'), strip('DP-3'));
  assert.equal(c.assign({ 'eDP-1': [5], 'DP-2': [1, 2, 3, 4], 'DP-3': [6] }), 'ok');
  c = c.restart();
  assert.deepEqual(c.plug(laptop('eDP-1'), strip('DP-1'), studio('DP-2')), { 'eDP-1': [5], 'DP-1': [6], 'DP-2': [1, 2, 3, 4] });
  // The two externals trade connectors.
  c = c.restart();
  assert.deepEqual(c.plug(laptop('eDP-1'), studio('DP-1'), strip('DP-2')), { 'eDP-1': [5], 'DP-1': [1, 2, 3, 4], 'DP-2': [6] });
});

test('disconnecting every external and connecting them elsewhere restores the assignment', () => {
  const c = desktop({});
  c.plug(laptop('eDP-1'), studio('DP-2'), strip('DP-3'));
  c.assign({ 'eDP-1': [5], 'DP-2': [1, 2, 3, 4], 'DP-3': [6] });
  c.plug(laptop('eDP-1'));
  c.plug(laptop('eDP-1'), strip('DP-2'));
  assert.deepEqual(c.plug(laptop('eDP-1'), studio('DP-3'), strip('DP-2')), { 'eDP-1': [5], 'DP-3': [1, 2, 3, 4], 'DP-2': [6] });
});

test('Repetitive counts follow the display too', () => {
  let c = desktop({});
  c.plug(studio('DP-1'), strip('DP-2'));
  c.setWorkspaceSetting('workspaces', { workspaceMode: 'repetitive',
    workspaceLayout: { repetitive: { 'DP-1': 7, 'DP-2': 2 }, nonrepetitive: {} } });
  c = c.restart();
  c.plug(strip('DP-1'), studio('DP-2'));
  const counts = Object.fromEntries(c.workspaceMap.outputs.map((name, i) => [name, c.workspaceMap.counts[i]]));
  assert.deepEqual(counts, { 'DP-1': 2, 'DP-2': 7 });
});

test('an assignment saved by connector keeps working and moves to the displays present', () => {
  let c = desktop({ workspaceMode: 'nonrepetitive',
    workspaceLayout: { repetitive: {}, nonrepetitive: { 'eDP-1': [5], 'DP-2': [1, 2, 3, 4], 'DP-3': [6] } } });
  // The strip arrives after the others, as at login.
  c.plug(laptop('eDP-1'), studio('DP-2'));
  assert.deepEqual(c.plug(laptop('eDP-1'), studio('DP-2'), strip('DP-3')), { 'eDP-1': [5], 'DP-2': [1, 2, 3, 4], 'DP-3': [6] });
  c = c.restart();
  assert.deepEqual(c.plug(laptop('eDP-1'), strip('DP-1'), studio('DP-2')), { 'eDP-1': [5], 'DP-1': [6], 'DP-2': [1, 2, 3, 4] });
});

test('a stale connector list that clashes is not taken for a display, and the next apply replaces it', () => {
  let c = desktop({ workspaceMode: 'nonrepetitive', workspaceLayout: { repetitive: {},
    nonrepetitive: { 'eDP-1': [5], 'DP-1': [1, 2, 3, 4], 'DP-3': [6], 'DP-2': [1, 2, 3, 4] } } });
  c.plug(laptop('eDP-1'), strip('DP-1'), studio('DP-2'));
  assert.deepEqual(c.config.workspaceDisplays.nonrepetitive, {});
  assert.equal(c.setWorkspaceSetting('workspaces', { indicatorStyle: 'kanji', workspaceLayout: c.config.workspaceLayout }), 'ok');
  assert.deepEqual(c.config.workspaceDisplays.nonrepetitive, {}, 'a bar option saves no assignment');
  c.assign({ ...c.config.workspaceLayout.nonrepetitive, 'eDP-1': [5], 'DP-1': [6], 'DP-2': [1, 2, 3, 4] });
  c = c.restart();
  assert.deepEqual(c.plug(laptop('eDP-1'), studio('DP-1'), strip('DP-3')), { 'eDP-1': [5], 'DP-1': [1, 2, 3, 4], 'DP-3': [6] });
});

test('a new display does not inherit the list of the display that used its connector', () => {
  const c = desktop({});
  c.plug(laptop('eDP-1'), studio('DP-1'));
  c.assign({ 'eDP-1': [5], 'DP-1': [1, 2, 3, 4] });
  const other = { name: 'DP-1', model: 'Other', description: 'Other 1', serial: '1' };
  c.plug(laptop('eDP-1'), other);
  assert.equal(c.config.workspaceDisplays.nonrepetitive['Other 1'], undefined);
  assert.deepEqual(c.plug(laptop('eDP-1'), studio('DP-3')), { 'eDP-1': [5], 'DP-3': [1, 2, 3, 4] });
});

test('a switched-off display does not stop the active ones from being remembered', () => {
  let c = desktop({});
  c.plug(laptop('eDP-1'), studio('DP-1'), { ...strip('DP-2'), disabled: true });
  c.assign({ 'eDP-1': [5], 'DP-1': [1, 2, 3, 4] });
  c = c.restart();
  assert.deepEqual(c.plug(laptop('eDP-1'), studio('DP-3')), { 'eDP-1': [5], 'DP-3': [1, 2, 3, 4] });
});

test('saved display assignments are validated on load', () => {
  const saved = Store.loadConfig(JSON.parse(`{"workspaceDisplays": {"repetitive": {"Apple 5K": 4, "B": 11, "": 2},
    "nonrepetitive": {"Apple 5K": [3, 1], "B": [2, 2], "C": [21], "__proto__": [1]}}}`));
  assert.deepEqual(saved.workspaceDisplays, { repetitive: { 'Apple 5K': 4 }, nonrepetitive: { 'Apple 5K': [1, 3] } });
  assert.deepEqual(Store.loadConfig({ workspaceDisplays: [] }).workspaceDisplays, { repetitive: {}, nonrepetitive: {} });
});
