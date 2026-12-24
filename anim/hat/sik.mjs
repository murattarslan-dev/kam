import { NodeIO } from '@gltf-transform/core'; import { ALL_EXTENSIONS, EXTMeshoptCompression } from '@gltf-transform/extensions'; import { reorder } from '@gltf-transform/functions'; import { MeshoptEncoder, MeshoptDecoder } from 'meshoptimizer'; import fs from 'fs';
await MeshoptEncoder.ready; await MeshoptDecoder.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.encoder': MeshoptEncoder, 'meshopt.decoder': MeshoptDecoder });
let a = 0, b = 0;
for (const f of process.argv.slice(3)) { const d = await io.read(f); await d.transform(reorder({ encoder: MeshoptEncoder, target: 'size' }));
  d.createExtension(EXTMeshoptCompression).setRequired(true).setEncoderOptions({ method: EXTMeshoptCompression.EncoderMethod.FILTER });
  const o = process.argv[2] + '/' + f.split('/').pop(); await io.write(o, d); a += fs.statSync(f).size; b += fs.statSync(o).size; }
console.log(a, b);
