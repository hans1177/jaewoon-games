// Optional, local-only adapter for goods3d diagnostic HOLDs. No persistence or XP.
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { createVibeExperienceRecord, createVibeLearningContext } from '../../../assets/vibe-experience-memory.js';

const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const isHash = value => typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);
const isGit = value => typeof value === 'string' && /^[a-f0-9]{40}$/.test(value);
const canonical = value => Array.isArray(value) ? '[' + value.map(canonical).join(',') + ']' :
  value !== null && typeof value === 'object' ? '{' + Object.keys(value).sort().map(k => JSON.stringify(k) + ':' + canonical(value[k])).join(',') + '}' : JSON.stringify(value);
export const recipeDigest = recipe => sha(canonical(recipe));

function rawCounts(b) {
  if (!Buffer.isBuffer(b) || b.length < 20 || b.toString('ascii',0,4) !== 'glTF' ||
      b.readUInt32LE(4) !== 2 || b.readUInt32LE(8) !== b.length ||
      b.toString('ascii',16,20) !== 'JSON') throw Error('invalid raw GLB header');
  const n = b.readUInt32LE(12);
  if (20+n+8 > b.length || n%4 || b.readUInt32LE(24+n) !== 0x004e4942 ||
      28+n+b.readUInt32LE(20+n) !== b.length) throw Error('invalid raw GLB chunks');
  const doc = JSON.parse(b.toString('utf8',20,20+n));
  let vertices=0,triangles=0,count=0;
  for (const mesh of doc.meshes || []) for (const p of mesh.primitives || []) {
    const v=doc.accessors?.[p.attributes?.POSITION], i=doc.accessors?.[p.indices];
    if ((p.mode ?? 4)!==4 || !v || v.type!=='VEC3' || !i || i.type!=='SCALAR' ||
        !Number.isInteger(v.count) || v.count<3 || !Number.isInteger(i.count) ||
        i.count<3 || i.count%3) throw Error('unsupported raw primitive');
    vertices+=v.count; triangles+=i.count/3; count++;
  }
  if (count!==1) throw Error('diagnostic expects one indexed TRIANGLES primitive');
  return {vertices,triangles};
}

// Supply receipt and source/mask pins from an independently reviewed source,
// not a newly invented checksum. A hash proves bytes, not review authorship.
export function verifyGoodsDiagnosticHold(input) {
  const { goodId, receiptBytes, rawGlbBytes, trustedReceiptSha256, sourceSha256,
    maskSha256, rgbaPixelSha256 } = input;
  if (!/^[a-z0-9_]+$/.test(goodId || '') || !isHash(trustedReceiptSha256) ||
      sha(receiptBytes)!==trustedReceiptSha256) throw Error('trusted HOLD receipt mismatch');
  const r=JSON.parse(receiptBytes.toString('utf8'));
  if (r.status!=='DIAGNOSTIC_HOLD' || r.decision!=='HOLD' ||
      r.source_sha256!==sourceSha256 || r.mask_sha256!==maskSha256 ||
      r.rgba_pixel_sha256!==rgbaPixelSha256 ||
      ![sourceSha256,maskSha256,rgbaPixelSha256,r.input_rgba_sha256,
        r.raw_glb_sha256,r.model_weight_sha256,r.numeric_checkpoint_sha256].every(isHash) ||
      !isGit(r.producer_git) || sha(rawGlbBytes)!==r.raw_glb_sha256)
    throw Error('non-HOLD or source / raw output mismatch');
  const counts=rawCounts(rawGlbBytes), m=r.official_sources||{}, f=r.failure_recovery||{}, c=r.candidate||{};
  if (counts.vertices!==r.raw_vertices || counts.triangles!==r.raw_faces || counts.triangles!==r.tris_raw ||
      !isGit(m.triposr_commit) || !isGit(m.weights_revision) || !isGit(m.dino_config_revision) ||
      !isGit(m.dino_config_git) || !isGit(m.torchmcubes_commit) || !isHash(m.torch_wheel_sha256) ||
      typeof m.torch_cpu!=='string' || !Number.isInteger(r.resolution) || r.resolution<1 ||
      !Number.isInteger(r.smooth) || r.smooth<0 || !Number.isFinite(c.fg) || c.fg<=0 || c.fg>1 ||
      typeof c.strip!=='boolean' || !isGit(f.first_script_git) || !isGit(f.retry_script_git) ||
      ![f.first_run_numpy,f.first_run_trimesh,f.retry_numpy].every(v=>typeof v==='string'&&v.length))
    throw Error('incomplete diagnostic recipe / count mismatch');
  const recipe={goodId,sourceSha256,maskSha256,rgbaPixelSha256,
    inputRgbaSha256:r.input_rgba_sha256,producerGit:r.producer_git,
    modelWeightSha256:r.model_weight_sha256,triposrCommit:m.triposr_commit,
    weightsRevision:m.weights_revision,dinoConfigRevision:m.dino_config_revision,
    dinoConfigGit:m.dino_config_git,torchmcubesCommit:m.torchmcubes_commit,
    torchCpu:m.torch_cpu,torchWheelSha256:m.torch_wheel_sha256,
    resolution:r.resolution,smooth:r.smooth,fg:c.fg,strip:c.strip,
    firstScriptGit:f.first_script_git,retryScriptGit:f.retry_script_git,
    firstNumpy:f.first_run_numpy,firstTrimesh:f.first_run_trimesh,retryNumpy:f.retry_numpy};
  const recipeSha256=recipeDigest(recipe), tags=[], measured=[], avoid=[];
  if (counts.triangles>12000) {
    tags.push('raw_triangle_budget_exceeded');
    measured.push('raw mesh '+counts.triangles+' triangles > 12000 review budget (not a final decimated candidate)');
    avoid.push('Do not adopt this raw diagnostic output; reduce triangle count in a separate candidate and remeasure shape and all views.');
  }
  if (f.same_candidate===true && f.preexport_numeric_checkpoint===true &&
      String(f.failure).includes('ndarray.ptp') && String(f.failure).includes('no GLB output') &&
      f.first_run_numpy==='2.3.5' && f.first_run_trimesh==='4.0.5' && f.retry_numpy==='1.26.4') {
    tags.push('numpy_trimesh_export_compatibility');
    measured.push('review receipt reports NumPy 2.3.5 / trimesh 4.0.5 ndarray.ptp export failure; same candidate retry NumPy 1.26.4 produced raw GLB');
    avoid.push('Do not repeat the recorded incompatible dependency tuple for this recipe; verify a compatible private environment before retrying.');
  }
  const native=r.native||{}, names=['front','side','back'], nf=native.files||{};
  const reviewedViews=native.exit===0 && native.captures===6 && native.front_side_back===true &&
    names.every(v=>isHash(nf[goodId+'_raw_HOLD_'+v+'.png']) && isHash(nf['old_'+goodId+'_'+v+'.png']));
  const visualObservations=[];
  if (reviewedViews) for (const [pattern,tag,label] of [
    ['side/back distorted guessed volume','side_back_swell','reviewer observed distorted inferred side/back volume'],
    ['sack bottom floats','floating_base','reviewer observed apparent floating sack base'],
    ['bright fabric clips','fabric_clipping','reviewer observed bright fabric clipping']
  ]) if (String(r.reason).includes(pattern)) { tags.push(tag); visualObservations.push(label); }
  if (!tags.length) throw Error('no supported negative evidence');
  if (visualObservations.length) avoid.push('Recheck reviewer-observed side/back shape, contact and fabric appearance with fresh actual views; observations are not numeric measurements or proof of a universal failure.');
  const evidenceId=recipeDigest({recipeSha256,rawGlbSha256:r.raw_glb_sha256,tags:[...tags].sort()});
  const record=createVibeExperienceRecord({
    id:'goods3d-hold-'+evidenceId,gameId:'sea-ledger',engine:'godot',
    departments:['graphics'],taskType:'goods3d-diagnostic-hold',
    problem:'goods3d '+goodId+' exact diagnostic recipe '+recipeSha256,
    goal:'Revise and independently remeasure a separate 3D candidate; never adopt the diagnostic raw output.',
    change:'Observed diagnostic only. raw SHA256 '+r.raw_glb_sha256+'; evidence identity '+evidenceId,
    outcome:'REVISE',failureCause:[...measured,...visualObservations].join('; '),
    qa:['HOLD','raw GLB hash/count verified','visual observations from pinned reviewer receipt only'],
    verified:true,evidence:['receipt-sha256:'+trustedReceiptSha256,'source-sha256:'+sourceSha256,
      'mask-sha256:'+maskSha256,'raw-glb-sha256:'+r.raw_glb_sha256],
    reusablePatterns:[],avoidPatterns:avoid,confirmations:1
  });
  return {recipe,recipeSha256,evidenceId,tags,measured,visualObservations,record,
    currentRawCounts:counts,receiptSha256:trustedReceiptSha256,
    outcome:'HOLD',trainingWinnerAllowed:false,experienceCreditAwarded:false};
}

// Exact current recipe only; caller must construct it from actual current inputs.
// Repeated receipt copies never increment canonical confirmation counts.
export function exactNegativeContext(inputs,currentRecipe) {
  const wanted=recipeDigest(currentRecipe), unique=new Map();
  for (const input of inputs) {
    const v=verifyGoodsDiagnosticHold(input);
    if (v.recipeSha256===wanted && !unique.has(v.evidenceId)) unique.set(v.evidenceId,v);
  }
  const rows=[...unique.values()];
  const context=createVibeLearningContext(rows.map(v=>v.record),{
    gameId:'sea-ledger',engine:'godot',taskType:'goods3d-diagnostic-hold',departments:['graphics'],
    problem:'goods3d exact diagnostic recipe '+wanted
  },{limit:Math.max(1,rows.length)});
  return {outcome:rows.length?'REVISE_EXACT_RECIPE':'NO_EXACT_EVIDENCE',
    rows,context,trainingWinnerAllowed:false,experienceCreditAwarded:false,productionWrites:0};
}

if (process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) {
  const [receipt,raw,expected,goodId,sourceSha256,maskSha256,rgbaPixelSha256,current] = process.argv.slice(2);
  try {
    if (!current) throw Error('usage: receipt.json raw.glb trusted_receipt_sha256 good_id source_sha256 mask_sha256 rgba_pixel_sha256 actual_current_recipe.json');
    const input={receiptBytes:readFileSync(receipt),rawGlbBytes:readFileSync(raw),trustedReceiptSha256:expected,
      goodId,sourceSha256,maskSha256,rgbaPixelSha256};
    console.log(JSON.stringify(exactNegativeContext([input],JSON.parse(readFileSync(current,'utf8'))),null,2));
  } catch(error) { console.error(error.message); process.exitCode=1; }
}
