// Shared reader for the two narrow, texture-free Phase 6 export formats.
export const artifactNames = ['city-block.glb', 'city-block.gltf', 'city-block.bin'];

function requireExport(valid, message) {
  if (!valid) throw new Error(message);
}

export function readExport(source, externalBuffer) {
  const binary = externalBuffer === undefined;
  const decoder = new TextDecoder('utf-8', { fatal: true });
  requireExport(source.byteLength <= 1024 * 1024, 'The city export exceeds 1 MiB.');
  let document;
  let buffer = externalBuffer;
  if (binary) {
    const header = new DataView(source);
    requireExport(source.byteLength >= 28 && header.getUint32(0, true) === 0x46546c67 &&
      header.getUint32(4, true) === 2 && header.getUint32(8, true) === source.byteLength,
    'Invalid GLB 2 header.');
    const jsonLength = header.getUint32(12, true);
    const binaryHeader = 20 + jsonLength;
    requireExport(jsonLength % 4 === 0 && binaryHeader + 8 <= source.byteLength &&
      header.getUint32(16, true) === 0x4e4f534a && header.getUint32(binaryHeader + 4, true) === 0x004e4942 &&
      header.getUint32(binaryHeader, true) % 4 === 0 &&
      binaryHeader + 8 + header.getUint32(binaryHeader, true) === source.byteLength,
    'Expected JSON and BIN chunks consuming the GLB.');
    document = JSON.parse(decoder.decode(new Uint8Array(source, 20, jsonLength)));
    buffer = source.slice(binaryHeader + 8);
  } else {
    document = JSON.parse(decoder.decode(source));
  }

  requireExport(document.asset?.version === '2.0' && document.buffers?.length === 1,
    'Expected a glTF 2.0 scene with one geometry buffer.');
  const declared = document.buffers[0];
  requireExport(binary ? !Object.hasOwn(declared, 'uri') : declared.uri === artifactNames[2],
    'Expected an embedded GLB buffer or the local city-block.bin sibling.');
  requireExport(Number.isInteger(declared.byteLength) && declared.byteLength > 0 &&
    declared.byteLength <= 1024 * 1024 && buffer.byteLength >= declared.byteLength &&
    buffer.byteLength - declared.byteLength <= (binary ? 3 : 0),
  'The buffer byte count differs from the glTF declaration.');
  for (const key of ['images', 'textures', 'samplers', 'extensions', 'extensionsRequired', 'extensionsUsed',
    'animations', 'skins', 'cameras']) {
    requireExport(!Object.hasOwn(document, key), `Unexpected glTF ${key}.`);
  }
  requireExport(document.bufferViews?.length && document.accessors?.length, 'Missing city geometry.');
  for (const view of document.bufferViews) {
    const offset = view.byteOffset ?? 0;
    requireExport(view.buffer === 0 && Number.isInteger(offset) && offset >= 0 &&
      Number.isInteger(view.byteLength) && view.byteLength > 0 && offset + view.byteLength <= declared.byteLength,
    'A buffer view extends outside its geometry buffer.');
  }
  return { document, buffer };
}
