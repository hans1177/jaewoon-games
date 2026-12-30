import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';
import { test } from 'node:test';

const devloop = fileURLToPath(new URL('../roblox-games/mare-essentia/tools/devloop/', import.meta.url));
const generator = fs.readFileSync(path.join(devloop, 'generate_studio_survey.cjs'), 'utf8');
function generated(batch, source = generator) {
  let raw, log;
  const finished = Symbol('written');
  const proc = { argv: ['node', 'script', path.join(devloop, 'studio-scripts'), ':memory:', String(batch)],
    exit(code) { assert.equal(code, 0); throw finished; } };
  const files = { readFileSync: fs.readFileSync, writeFileSync(out, contents) {
    assert.equal(out, ':memory:'); assert.equal(raw, undefined); raw = contents;
  } };
  try {
    vm.runInNewContext(source, { require(mod) {
      if (mod === 'node:fs') return files;
      if (mod === 'node:path') return path;
      throw Error('Unexpected generator import: ' + mod);
    }, process: proc, console: { log(msg) { log = msg; } } }, { filename: 'generate_studio_survey.cjs' });
  } catch (err) { if (err !== finished) throw err; }
  assert.ok(raw);
  return { steps: JSON.parse(raw), log };
}

test('all 181 real tier-one port fixtures mark the economy photo not run, and check residents first', () => {
  let total = 0;
  for (let batch = 1; batch <= 19; batch++) {
    const { steps, log } = generated(batch);
    const marked = steps.filter(step => step.label?.endsWith('_economy'));
    const photos = steps.filter(step => step.type === 'capture');
    assert.equal(marked.length, batch < 19 ? 10 : 1);
    assert.equal(photos.length, marked.length * 10);
    assert.match(log, new RegExp('PLANNED_FRAMES=' + photos.length + '$'));
    for (const step of marked) {
      const fixture = step.label.slice(0, -'_economy'.length);
      const inventory = steps.findIndex(s => s.label === fixture + '_inventory');
      const motion = steps.findIndex(s => s.label === fixture + '_motion');
      const outfit = steps.findIndex(s => s.label === fixture + '_job_outfits_10');
      const front = steps.findIndex(s => s.name === fixture + '_11_npc_front');
      const hair = steps.findIndex(s => s.name === fixture + '_12_npc_hair');
      const plaza = steps.findIndex(s => s.name === fixture + '_02_plaza');
      const buildingAudit = steps.findIndex(s => s.label === fixture + '_audit');
      assert.ok(0 < inventory && inventory < motion && motion < outfit && outfit < front && front < hair
        && hair < plaza && plaza < buildingAudit && buildingAudit < steps.indexOf(step));
      assert.match(step.code, /NOT_RUN locked_at_tier_1/);
      assert.match(step.code, /CityEconomicSiteCount"\)==0/);
      assert.doesNotMatch(step.code, /ShotCF|CFrame|CAPTURE_OBSERVED/);
      assert.ok(!photos.some(s => s.name === fixture + '_10_economy'));
      total += 1;
    }
  }
  assert.equal(total, 181);
});

test('genuine eligible economy fixtures keep the strict source lens after independent resident/structure evidence', () => {
  const tierTwoSource = generator.replace("] : [{key:'',level:1,season:0", "] : [{key:'',level:2,season:0");
  assert.notEqual(tierTwoSource, generator);
  const { steps, log } = generated(1, tierTwoSource);
  const screenshots = steps.filter(s => s.name?.endsWith('_10_economy'));
  assert.equal(screenshots.length, 10);
  assert.match(log, /PLANNED_FRAMES=110$/);
  for (const snap of screenshots) {
    const at = steps.indexOf(snap);
    const code = steps[at - 2].code;
    assert.match(code, /TOWN_ECONOMY_CAPTURE_MISSING/);
    for (const proof of ['m:GetAttribute("PortId")==id', 'm:GetAttribute("DevelopmentTier")==2',
      'm:GetAttribute("BuildState")=="complete"', 'p.MeshId~=""', 'sites[1]:GetPivot()']) assert.ok(code.includes(proof));
    assert.doesNotMatch(code, /NOT_RUN/);
    assert.equal(steps[at - 1].type, 'wait');
  }
});

test('generic town feature and higher-tier variant retain the existing evidence route', () => {
  const raw = JSON.parse(fs.readFileSync(path.join(devloop, 'studio-scripts/mare-town.json'), 'utf8'));
  const generic = generated(107).steps;
  assert.deepEqual(generic, raw.map(row => row.type === 'capture' ? { ...row, name: 'town_' + row.name } : row));
  const variant = generated(147);
  assert.match(variant.log, /CONDITIONS=14 PLANNED_FRAMES=56$/);
  assert.equal(variant.steps.filter(step => step.type === 'capture').length, 56);
  assert.ok(!variant.steps.some(step => step.label?.endsWith('_economy')));
});
