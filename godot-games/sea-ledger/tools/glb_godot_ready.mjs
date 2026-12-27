// 고도 4.3은 EXT_meshopt_compression(압축)·KHR_mesh_quantization(정수 좌표)을 못 연다. 로블록스판 공용 자산 중 압축본을 풀어서 고도용으로 쓴다.
// 내용(메시·뼈·동작·재질)은 그대로, 압축과 양자화만 푼다. 사용: node glb_godot_ready.mjs <입력.glb> <출력.glb>
// 필요: npm i @gltf-transform/core@4.1.1 @gltf-transform/extensions@4.1.1 meshoptimizer@0.22.0 @gltf-transform/functions@4.1.1
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { MeshoptDecoder } from 'meshoptimizer';
import { dequantize } from '@gltf-transform/functions';
await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const [src, dst] = process.argv.slice(2);
const doc = await io.read(src);
await doc.transform(dequantize());
for (const ext of doc.getRoot().listExtensionsUsed()) {
  if (['EXT_meshopt_compression', 'KHR_mesh_quantization'].includes(ext.extensionName)) ext.dispose();
}
await io.write(dst, doc);
console.log('GODOT_READY', dst);
