'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const expected = Object.freeze({
  coast: ['coastal_quake_tsunami', 'coastal_levee_overtopping', 'channel_shoaling'],
  waterway: ['river_flood_ferry_loss', 'river_freeze', 'canal_lock_failure'],
  land_climate: ['slope_landslide', 'local_volcanic_ash', 'distant_summer_cooling'],
  food_land: ['local_drought', 'late_crop_frost', 'locust_crop_damage', 'pasture_exhaustion', 'grain_storage_damage'],
  civic: ['urban_fire', 'public_water_point_closure'],
  mine: ['mine_flooding', 'mine_collapse'],
});
const expectedNames = Object.values(expected).flat();
const readonlyPilot = 'existing_grain_pressure_observer';
const topKeys = ['schemaVersion','mode','live','sourceRevision','groupOrder','signalRegistry','pilots','events'];
const rowKeys = ['id','name','group','scope','readable','missing','warning','impact','resolution','cooldown','overlap','pilot','status'];
const pilotKeys = ['firstCandidate','inputs','output','live'];
const own = (object, key) => Object.hasOwn(object, key);
const nonempty = value => typeof value === 'string' && value.trim() === value && value.length > 0;
const namesFromSource = source => new Set([...source.matchAll(/\bid\s*=\s*"([a-z0-9_]+)"/g)].map(match=>match[1]));

function stringArray(values, context, minimum = 1) {
  assert.ok(Array.isArray(values) && values.length >= minimum &&
    values.every(nonempty) && new Set(values).size === values.length, context);
}
function exactKeys(actual, keys, context) {
  assert.ok(actual && typeof actual === 'object' && !Array.isArray(actual), context);
  assert.deepEqual(Object.keys(actual).sort(), [...keys].sort(), context);
}

function validate(catalogue, sources) {
  exactKeys(catalogue, topKeys, 'unknown or missing top-level field');
  assert.equal(catalogue.schemaVersion, 1);
  assert.equal(catalogue.mode, 'design_only');
  assert.equal(catalogue.live, false, 'draft must not enable live behavior');
  assert.match(catalogue.sourceRevision, /^[a-f0-9]{40}$/);
  assert.deepEqual(catalogue.groupOrder, Object.keys(expected));
  assert.ok(catalogue.signalRegistry && typeof catalogue.signalRegistry === 'object' &&
    !Array.isArray(catalogue.signalRegistry) &&
    Object.keys(catalogue.signalRegistry).length > 0 &&
    Object.values(catalogue.signalRegistry).every(nonempty), 'readable signal catalogue invalid');
  exactKeys(catalogue.pilots, [readonlyPilot], 'one read-only pilot only');
  const pilot = catalogue.pilots[readonlyPilot];
  exactKeys(pilot, pilotKeys, 'pilot has no effect configuration');
  assert.equal(pilot.live, false);
  assert.ok(nonempty(pilot.firstCandidate) && nonempty(pilot.output), 'pilot must explain its limit');
  stringArray(pilot.inputs, 'pilot must use real readable sources');

  assert.ok(Array.isArray(catalogue.events), 'events must be an array');
  assert.equal(catalogue.events.length, 18, 'exactly eighteen approved designs');
  assert.deepEqual(catalogue.events.map(event=>event.id).sort(), [...expectedNames].sort(), 'missing, duplicate or extra event');
  for (const event of catalogue.events) {
    exactKeys(event, rowKeys, 'event is a design record, not executable configuration');
    assert.ok(own(expected, event.group) && expected[event.group].includes(event.id), 'wrong hazard group');
    assert.equal(event.status, 'draft', 'every hazard stays inactive');
    assert.ok(nonempty(event.name) && /^[a-z][a-z_]+$/.test(event.scope), 'event needs named scope');
    stringArray(event.readable, 'separate existing context from injury evidence');
    for (const signal of event.readable) assert.ok(own(catalogue.signalRegistry, signal), 'unknown source ' + signal);
    stringArray(event.missing, 'confirmation still requires missing authority', 2);
    for (const field of ['warning','impact','resolution','cooldown']) {
      assert.ok(nonempty(event[field]), 'event needs ' + field + ' for ' + event.id);
    }
    stringArray(event.overlap, 'duplicate overlap or malformed legacy tag', 0);
    for (const tag of event.overlap) {
      const ref=tag.match(/^(alternate|history):([a-z0-9_]+)$/);
      const exists=ref ? sources[ref[1]].has(ref[2]) : sources.legacy.has(tag);
      assert.ok(exists, 'overlap does not match live catalogue: ' + tag);
    }
    assert.equal(event.pilot, event.id === 'grain_storage_damage' ? readonlyPilot : null, 'no active hazard pilot');
  }
  return {draft:catalogue.events.length,live:0,readonlyPilots:1};
}

const read = filename=>fs.readFileSync(filename, 'utf8');
if (require.main === module) {
  const args=process.argv.slice(2);
  assert.ok(args.length===0 || (args.length===1 && args[0]==='--self-test'), 'use --self-test or no flags');
  const shared=path.resolve(__dirname,'../../src/ReplicatedStorage/Shared');
  const catalogue=JSON.parse(read(path.join(__dirname,'catalogue.json')));
  const sources={
    legacy:namesFromSource(read(path.join(shared,'WorldEvents.luau'))),
    alternate:namesFromSource(read(path.join(shared,'AlternateHistoryEvents.luau'))),
    history:namesFromSource(read(path.join(shared,'HistoryEvents.luau'))),
  };
  const r=validate(catalogue,sources);
  const cases=[
    ['enabled', c=>{c.live=true;}, /must not enable live/],
    ['missing hazard', c=>{c.events.pop();}, /eighteen/],
    ['duplicate hazard', c=>{c.events[1].id=c.events[0].id;}, /missing, duplicate or extra/],
    ['made-up authority', c=>{c.events[0].readable.push('unverified_sounding');}, /unknown source/],
    ['no missing confirmation', c=>{c.events[0].missing=[];}, /requires missing authority/],
    ['no resolution', c=>{c.events[0].resolution='';}, /needs resolution/],
    ['invented legacy ID', c=>{c.events[0].overlap.push('unproven_flood');}, /does not match live/],
    ['second pilot', c=>{c.events[0].pilot=readonlyPilot;}, /no active hazard pilot/],
    ['hidden threshold', c=>{c.events[0].chance=1;}, /not executable configuration/],
    ['live row', c=>{c.events[0].status='active';}, /stays inactive/],
  ];
  if(args.length) for(const [label, modify, re] of cases) {
    const bad=JSON.parse(JSON.stringify(catalogue));
    modify(bad);
    assert.throws(()=>validate(bad,sources),re,label);
  }
  console.log('MARE_DISASTER_CATALOGUE_OK drafts='+r.draft+' live='+r.live+' readonlyPilots='+r.readonlyPilots+
    (args.length ? ' rejectedFixtures='+cases.length : ''));
}
module.exports={validate};
