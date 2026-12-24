#!/usr/bin/env node
'use strict';
// Stage exact existing Britain resident vests with one rigid mesh per original
// material. No welding, simplification, recolour, baking, skin, or cage changes.
const widths = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4};
const sizes = {5123: 2, 5125: 4, 5126: 4};
function requireState(value, detail) { if (!value) throw Error(detail); }
const pad = n => (4 - n % 4) % 4;
function fromText(text) {
  const s = unescape(encodeURIComponent(text));
  return Uint8Array.from(s, v => v.charCodeAt(0));
}
function toText(data) { return decodeURIComponent(escape(String.fromCharCode(...data))); }
function join(list) {
  const out = new Uint8Array(list.reduce((n, p) => n + p.length, 0));
  let at = 0;
  for (const p of list) { out.set(p, at); at += p.length; }
  return out;
}
function parse(data) {
  const d = new DataView(data.buffer, data.byteOffset, data.byteLength);
  requireState(data.length >= 28 && d.getUint32(0, true) === 0x46546c67
    && d.getUint32(4, true) === 2 && d.getUint32(8, true) === data.length, 'BAD_GLB_HEADER');
  const jsonSize = d.getUint32(12, true);
  requireState(d.getUint32(16, true) === 0x4e4f534a && jsonSize % 4 === 0
    && 28 + jsonSize <= data.length && d.getUint32(24 + jsonSize, true) === 0x004e4942
    && d.getUint32(20 + jsonSize, true) + 28 + jsonSize === data.length, 'BAD_GLB_CHUNKS');
  const json = JSON.parse(toText(data.subarray(20, 20 + jsonSize)));
  const bin = data.subarray(28 + jsonSize);
  requireState(json.buffers?.length === 1 && !json.buffers[0].uri
    && json.buffers[0].byteLength <= bin.length && bin.length - json.buffers[0].byteLength < 4, 'EXTERNAL_OR_BAD_BUFFER');
  return {json, bin};
}
function encode(json, bin) {
  const j = fromText(JSON.stringify(json));
  const jp = pad(j.length), bp = pad(bin.length);
  const head = new Uint8Array(20), mid = new Uint8Array(8);
  const hd = new DataView(head.buffer), md = new DataView(mid.buffer);
  [0x46546c67, 2, 28+j.length+jp+bin.length+bp, j.length+jp, 0x4e4f534a].forEach((v,i) => hd.setUint32(i*4,v,true));
  [bin.length+bp, 0x004e4942].forEach((v,i) => md.setUint32(i*4,v,true));
  return join([head, j, new Uint8Array(jp).fill(0x20), mid, bin, new Uint8Array(bp)]);
}
function rows(doc, accessorId) {
  const a = doc.json.accessors[accessorId], v = doc.json.bufferViews[a.bufferView];
  requireState(v.buffer === 0 && Number.isInteger(a.count) && a.count > 0 && !a.sparse && !a.normalized
    && sizes[a.componentType] && widths[a.type], 'BAD_ACCESSOR');
  const width = sizes[a.componentType] * widths[a.type], stride = v.byteStride || width;
  const offset = a.byteOffset || 0, start = v.byteOffset || 0;
  requireState(offset >= 0 && start >= 0 && stride >= width
    && offset + (a.count - 1) * stride + width <= v.byteLength && start + v.byteLength <= doc.bin.length, 'OUTSIDE_BUFFER');
  return [a, Array.from({length: a.count}, (_, i) => doc.bin.subarray(start + offset + i * stride, start + offset + i * stride + width))];
}
function index(row) {
  const d = new DataView(row.buffer, row.byteOffset, row.length);
  return row.length === 4 ? d.getUint32(0, true) : d.getUint16(0, true);
}
function visualGroups(doc) {
  const j = doc.json, root = j.nodes?.[0];
  requireState(j.scenes?.length === 1 && (j.scene || 0) === 0 && j.scenes[0].nodes?.join(',') === '0'
    && root && root.children?.length === j.nodes.length - 1
    && !j.skins?.length && !j.animations?.length && !j.extensionsRequired?.length, 'NOT_EXACT_STATIC_SOURCE');
  const isIdentity = node => !node.matrix && !node.rotation && !node.scale && !node.translation && node.skin === undefined && !node.weights;
  requireState(isIdentity(root) && root.mesh === undefined, 'SOURCE_TRANSFORM_NOT_BAKED');
  const seen = new Set(), groups = new Map();
  for (const id of root.children) {
    requireState(Number.isInteger(id) && id > 0 && !seen.has(id), 'BAD_STATIC_NODE_ORDER');
    seen.add(id);
    const n = j.nodes[id], mesh = n && j.meshes[n.mesh];
    requireState(n && isIdentity(n) && !n.children?.length && mesh?.primitives.length === 1, 'NOT_EXACT_STATIC_NODE');
    const p = mesh.primitives[0];
    const names = Object.keys(p.attributes).sort();
    requireState(p.mode === 4 && !p.targets && !p.extensions && j.materials[p.material]
      && names.includes('POSITION') && names.includes('TEXCOORD_0')
      && names.every(k => ['POSITION','TEXCOORD_0','NORMAL','TANGENT'].includes(k)), 'UNSUPPORTED_STATIC_PRIMITIVE');
    const values = Object.fromEntries(names.map(k => [k, rows(doc, p.attributes[k])]));
    const count = values.POSITION[0].count;
    requireState(names.every(k => values[k][0].componentType === 5126 && values[k][0].count === count), 'ATTRIBUTES_MISMATCH');
    const [ind, indRows] = rows(doc, p.indices);
    requireState([5123,5125].includes(ind.componentType) && ind.type === 'SCALAR' && ind.count % 3 === 0, 'INDICES_MISMATCH');
    const ix = indRows.map(index);
    requireState(ix.every(i => i < count), 'BAD_INDEX');
    if (!groups.has(p.material)) groups.set(p.material, {types: names.map(k => [k, values[k][0].type]),
      attributes: Object.fromEntries(names.map(k => [k, []])), indices: [], count: 0, names: []});
    const g = groups.get(p.material);
    requireState(JSON.stringify(g.types) === JSON.stringify(names.map(k => [k,values[k][0].type])), 'MATERIAL_SCHEMA_MISMATCH');
    for (const k of names) g.attributes[k].push(...values[k][1]);
    for (const i of ix) g.indices.push(i+g.count);
    g.count += count;
    g.names.push(n.name);
  }
  return groups;
}
function image(doc, i) {
  const spec = doc.json.images[i], v = doc.json.bufferViews[spec.bufferView], start = v.byteOffset || 0;
  requireState(v.buffer === 0 && !spec.uri && /^image\/(?:png|jpeg)$/.test(spec.mimeType)
    && start >= 0 && start + v.byteLength <= doc.bin.length, 'BAD_IMAGE_DATA');
  return doc.bin.subarray(start, start + v.byteLength);
}
function bounds(seq, dim) {
  const min = Array(dim).fill(Infinity), max = Array(dim).fill(-Infinity);
  for (const row of seq) {
    const v = new DataView(row.buffer, row.byteOffset, row.length);
    for (let i = 0; i < dim; i++) {
      const value = v.getFloat32(i*4,true);
      requireState(Number.isFinite(value), 'NONFINITE_VERTEX');
      min[i] = Math.min(min[i], value); max[i] = Math.max(max[i], value);
    }
  }
  return { min, max };
}
function compact(source) {
  const src = parse(source), j = src.json;
  const known = new Set(['asset','scene','scenes','nodes','meshes','materials','images','textures','samplers','buffers','bufferViews','accessors','extensionsUsed','extras']);
  requireState(Object.keys(j).every(k => known.has(k)), 'UNKNOWN_SOURCE_SCHEMA');
  const groups = visualGroups(src);
  requireState(groups.size === j.materials.length && groups.size <= 12, 'MATERIAL_NODE_BUDGET');
  const out = {...j, nodes: [{ name:'world', children:[] }], meshes:[], accessors:[], bufferViews:[], buffers:[]};
  let offset = 0; const binary = [];
  function put(bytes, target) {
    const align = pad(offset);
    if (align) { binary.push(new Uint8Array(align)); offset += align; }
    const def = {buffer:0, byteOffset:offset, byteLength:bytes.length};
    if (target) def.target = target;
    out.bufferViews.push(def); binary.push(bytes); offset += bytes.length;
    return out.bufferViews.length - 1;
  }
  function accessor(data, type, componentType, count, range, target) {
    out.accessors.push({ bufferView:put(data,target), componentType, count, type, ...range });
    return out.accessors.length - 1;
  }
  out.images = j.images.map((spec,i)=>({...spec, bufferView:put(image(src,i))}));
  for (const [material,g] of [...groups.entries()].sort(([a],[b])=>a-b)) {
    requireState(g.count <= 65535, 'MESH_INDEX_RANGE');
    const attrs={};
    for (const [name,type] of g.types) attrs[name] = accessor(join(g.attributes[name]), type, 5126, g.count,
      name === 'POSITION' ? bounds(g.attributes[name], 3) : {}, 34962);
    const inds = new Uint8Array(g.indices.length*2), view=new DataView(inds.buffer);
    g.indices.forEach((v,i)=>view.setUint16(i*2,v,true));
    const ix = accessor(inds,'SCALAR',5123,g.indices.length,{min:[Math.min(...g.indices)],max:[Math.max(...g.indices)]},34963);
    // Keep the existing runtime metal-trim name hint if an importer drops maps.
    const materialName = j.materials[material].name;
    const name = materialName === 'aged_brass' ? 'aged_brass_button' : materialName;
    out.nodes[0].children.push(out.nodes.length);
    out.nodes.push({ name, mesh:out.meshes.length });
    out.meshes.push({ name, primitives:[{ attributes:attrs, indices:ix, material, mode:4 }] });
  }
  out.buffers.push({ byteLength:offset });
  return encode(out,join(binary));
}
function equalBytes(a,b) { return a.length === b.length && a.every((v,i)=>v===b[i]); }
function verify(source, output) {
  const inDoc=parse(source), outDoc=parse(output), src=inDoc.json, dst=outDoc.json;
  const a=visualGroups(inDoc), b=visualGroups(outDoc);
  requireState(a.size===b.size && dst.nodes.length-1 === a.size && a.size <= 12, 'DERIVATIVE_PART_COUNT');
  for (const k of ['materials','textures','samplers','extensionsUsed'])
    requireState(JSON.stringify(src[k]) === JSON.stringify(dst[k]), 'PBR_CHANGE:' + k);
  requireState(src.images.length === dst.images.length, 'IMAGE_COUNT');
  for (let i=0;i<src.images.length;i++) requireState(equalBytes(image(inDoc,i),image(outDoc,i)), 'TEXTURE_BYTES_CHANGED:' + i);
  let triangles=0;
  for (const [material,g] of a) {
    const out=b.get(material);
    requireState(out && out.count===g.count && out.indices.length===g.indices.length
      && out.indices.every((v,i)=>v===g.indices[i]) && JSON.stringify(g.types)===JSON.stringify(out.types),'GEOMETRY_INDEX_CHANGE');
    triangles += g.indices.length/3;
    for (const [name] of g.types)
      requireState(equalBytes(join(g.attributes[name]),join(out.attributes[name])), 'VERTEX_STREAM_CHANGE:' + name);
  }
  return {fromParts:src.nodes.length-1, toParts:dst.nodes.length-1, triangles, pbrImages:src.images.length};
}
module.exports={parse, compact, verify};
if (require.main === module) {
  const fs = require('node:fs');
  const path = require('node:path');
  const crypto = require('node:crypto');
  const root = path.resolve(__dirname,'../../..');
  const manifest = JSON.parse(fs.readFileSync(path.join(__dirname,'source-proof.json'),'utf8'));
  const hash = bytes => crypto.createHash('sha256').update(bytes).digest('hex');
  for (const row of manifest.rows) {
    const original = fs.readFileSync(path.join(root,row.input));
    requireState(hash(original)===row.inputSha256,'SOURCE_SHA256_MISMATCH:' + row.gender);
    const result = compact(original);
    requireState(hash(result)===row.outputSha256,'DERIVATIVE_SHA256_MISMATCH:' + row.gender);
    const proof = verify(original,result);
    requireState(JSON.stringify(proof)===JSON.stringify(row.proof),'DERIVATIVE_PROOF_MISMATCH:' + row.gender);
    const file=path.join(__dirname,row.output);
    if (process.argv.includes('--write')) fs.writeFileSync(file,result);
    else requireState(equalBytes(result,fs.readFileSync(file)),'TRACKED_DERIVATIVE_MISMATCH:' + row.gender);
    console.log(JSON.stringify({gender:row.gender,...proof}));
  }
}
