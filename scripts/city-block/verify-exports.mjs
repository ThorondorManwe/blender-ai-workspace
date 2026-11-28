import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { lstatSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { artifactNames, readExport } from './exports.mjs';

const root = fileURLToPath(new URL('../..', import.meta.url));
const names = ['Library', 'Market', 'Studio'];
const fixture = { building_heights_m: [8, 12, 6] };
const source = readFileSync(join(root, 'scripts/examples/city_block.py'));
const hash = (data) => createHash('sha256').update(data).digest('hex');
const json = (bytes) => JSON.parse(bytes.toString('utf8').replace(/^\uFEFF/, ''));
const expectedNames = [...artifactNames].sort();

function near(actual, expected) {
  assert.equal(actual.length, expected.length);
  actual.forEach((value, i) => assert.ok(Number.isFinite(value) && Math.abs(value - expected[i]) < 0.00002,
    `Expected ${expected.join(', ')}, got ${actual.join(', ')}`));
}

function readAccessor(document, buffer, index, type, formats) {
  const accessor = document.accessors[index];
  assert.ok(accessor && !accessor.sparse && accessor.type === type && !accessor.normalized);
  const view = document.bufferViews[accessor.bufferView];
  const decoder = formats[accessor.componentType];
  assert.ok(view && decoder && Number.isInteger(accessor.count) && accessor.count > 0);
  const [size, read] = decoder;
  const width = type === 'VEC3' ? 3 : 1;
  const offset = accessor.byteOffset ?? 0;
  const stride = view.byteStride ?? size * width;
  assert.ok(Number.isInteger(offset) && offset >= 0 && Number.isInteger(stride) && stride >= size * width);
  assert.ok(offset + stride * (accessor.count - 1) + size * width <= view.byteLength);
  const bytes = new DataView(buffer, (view.byteOffset ?? 0) + offset);
  return Array.from({ length: accessor.count }, (_, i) => {
    const components = Array.from({ length: width }, (_, axis) => bytes[read](i * stride + axis * size, true));
    assert.ok(components.every(Number.isFinite));
    return width === 1 ? components[0] : components;
  });
}

function verifyScene({ document, buffer }, details) {
  const scene = document.scenes[document.scene ?? 0];
  assert.equal(scene.name, 'CityBlock');
  assert.equal(document.scenes.length, 1);
  assert.equal(scene.nodes.length, 22);
  assert.equal(document.nodes.length, scene.nodes.length);
  assert.equal(document.meshes.length, scene.nodes.length);
  const geom = {};
  const usedMaterials = new Set();
  for (const index of scene.nodes) {
    const node = document.nodes[index];
    const expected = details.objects[node.name];
    assert.ok(expected && !Object.hasOwn(geom, node.name), `Unexpected city object ${node.name}`);
    assert.equal(node.children, undefined);
    assert.equal(node.matrix, undefined);
    near(node.rotation ?? [0, 0, 0, 1], [0, 0, 0, 1]);
    near(node.scale ?? [1, 1, 1], [1, 1, 1]);
    const mesh = document.meshes[node.mesh];
    assert.equal(mesh.primitives.length, 1);
    const [primitive] = mesh.primitives;
    assert.equal(primitive.mode ?? 4, 4);
    assert.equal(node.extras?.building ?? null, expected.building);
    const material = document.materials[primitive.material];
    assert.equal(material.name, expected.material);
    usedMaterials.add(material.name);
    const factors = material.pbrMetallicRoughness;
    const actualPbr = [...factors.baseColorFactor, factors.metallicFactor ?? 1, factors.roughnessFactor ?? 1];
    const expectedPbr = details.materials[expected.material];
    near(actualPbr, [...expectedPbr.baseColorFactor, expectedPbr.metallicFactor, expectedPbr.roughnessFactor]);

    const floats = { 5126: [4, 'getFloat32'] };
    const positions = readAccessor(document, buffer, primitive.attributes.POSITION, 'VEC3', floats);
    const normals = readAccessor(document, buffer, primitive.attributes.NORMAL, 'VEC3', floats);
    const indices = readAccessor(document, buffer, primitive.indices, 'SCALAR', {
      5121: [1, 'getUint8'], 5123: [2, 'getUint16'], 5125: [4, 'getUint32'],
    });
    assert.equal(indices.length, expected.triangles * 3);
    assert.equal(positions.length, normals.length);
    assert.ok(indices.every((position) => position < positions.length));
    assert.ok(normals.every((normal) => Math.abs(Math.hypot(...normal) - 1) < 0.00002));
    const [tx, ty, tz] = node.translation ?? [0, 0, 0];
    const world = positions.map(([x, y, z]) => [x + tx, -(z + tz), y + ty]);
    const axes = [0, 1, 2].map((axis) => world.map((point) => point[axis]));
    near(axes.map((values) => Math.min(...values)), expected.min);
    near(axes.map((values) => Math.max(...values)), expected.max);
    geom[node.name] = { world, normals, indices, material: material.name, pbr: actualPbr };
  }
  assert.deepEqual([...usedMaterials].sort(), Object.keys(details.materials).sort());
  assert.equal(document.materials.length, usedMaterials.size);
  return geom;
}

function verifyRun(runId) {
  assert.match(runId, /^[a-f0-9]{32}$/);
  const folder = join(root, 'work', `phase3-${runId}`);
  const input = (name) => readFileSync(join(folder, 'input', name));
  const output = join(folder, 'output');
  const artifacts = join(output, 'artifacts');
  const manifest = json(input('job.json'));
  const report = json(readFileSync(join(output, 'job-report.json')));
  const probe = report.blender;
  assert.equal(report.status, 'passed');
  assert.equal(report.stage, 'complete');
  for (const record of [manifest, report, probe, report.job]) assert.equal(record.run_id, runId);
  assert.equal(manifest.job_sha256, hash(source));
  assert.equal(report.job_sha256, manifest.job_sha256);
  assert.equal(hash(input('job.py')), manifest.job_sha256);
  assert.deepEqual(json(input('input.json')), fixture);
  assert.deepEqual(manifest.expected_outputs.slice().sort(), expectedNames);
  assert.deepEqual(report.expected_outputs.slice().sort(), expectedNames);
  assert.equal(manifest.timeout_seconds, 300);
  assert.equal(report.timeout_seconds, manifest.timeout_seconds);
  assert.equal(report.mapped_input_write_denied, true);
  for (const key of ['active_adapters', 'default_routes', 'blender_exit_code', 'job_exit_code']) {
    assert.equal(report[key], 0, key);
  }
  assert.equal(probe.status, 'passed');
  assert.equal(report.job.status, 'passed');
  assert.equal(probe.blender_version, '5.1.2');
  assert.equal(probe.python_version, '3.13.9');
  assert.equal(probe.online_access, false);
  assert.equal(probe.auto_run_scripts, false);
  for (const key of ['standard_user', 'ipv4_route_blocked', 'ipv6_route_blocked', 'guest_input_write_denied',
    'host_canary_inaccessible']) assert.equal(probe[key], true, key);
  assert.equal(readFileSync(join(folder, 'host-only.txt'), 'utf8'), runId);
  assert.ok(!readdirSync(join(folder, 'input')).includes('write-probe.txt'));
  assert.deepEqual(readdirSync(output).sort(), ['artifacts', 'job-report.json']);
  assert.ok(lstatSync(artifacts).isDirectory());
  assert.deepEqual(readdirSync(artifacts).sort(), expectedNames);
  assert.deepEqual(report.artifacts.map(({ name }) => name).sort(), expectedNames);
  const files = new Map();
  for (const artifact of report.artifacts) {
    const path = join(artifacts, artifact.name);
    const file = lstatSync(path);
    assert.ok(file.isFile() && file.size > 0 && file.size <= 1024 * 1024);
    const bytes = readFileSync(path);
    assert.equal(bytes.length, artifact.bytes);
    assert.equal(hash(bytes), artifact.sha256);
    files.set(artifact.name, Uint8Array.from(bytes).buffer);
  }
  const details = report.job.details;
  assert.equal(details.blender_build, 'ec6e62d40fa9');
  assert.deepEqual(details.building_heights_m, fixture.building_heights_m);
  assert.equal(Object.keys(details.objects).length, 22);
  assert.equal(Object.keys(details.materials).length, 12);
  near(details.objects.Base.min, [-22, -18, -0.55]);
  near(details.objects.Base.max, [22, 18, 0]);
  for (const [name, x, y, width, depth, height, material] of [
    ['Market', -9, -6, 8, 7, 8, 'Brick'], ['Studio', 9, -6, 9, 8, 12, 'Ochre'],
    ['Library', -9, 6, 10, 7, 6, 'Teal'],
  ]) {
    const body = details.objects[name];
    near(body.min, [x - width / 2, y - depth / 2, 0.2]);
    near(body.max, [x + width / 2, y + depth / 2, 0.2 + height]);
    assert.equal(body.material, material);
    assert.equal(body.building, name);
    assert.equal(body.triangles, 12);
  }
  assert.equal(details.objects.Plaza.material, 'PlazaStone');
  assert.deepEqual(Object.values(details.objects).map(({ building }) => building).filter(Boolean)
    .filter((name, index, all) => all.indexOf(name) === index).sort(), [...names, 'Plaza'].sort());
  const glb = verifyScene(readExport(files.get(artifactNames[0])), details);
  const gltf = verifyScene(readExport(files.get(artifactNames[1]), files.get(artifactNames[2])), details);
  assert.deepEqual(glb, gltf, 'GLB and glTF geometry or materials differ');
  console.log(JSON.stringify({ runId, job: manifest.job_sha256, input: hash(input('input.json')),
    objects: Object.keys(glb).length, materials: Object.keys(details.materials).length,
    triangles: Object.values(glb).reduce((sum, { indices }) => sum + indices.length / 3, 0),
    artifacts: report.artifacts }, null, 2));
  return glb;
}

const runIds = process.argv.slice(2);
assert.ok(runIds.length > 0, 'Supply at least one staged Phase 6 run ID.');
const [baseline, ...repeatRuns] = runIds.map(verifyRun);
for (const run of repeatRuns) assert.deepEqual(run, baseline, 'Repeat export changed scene properties');
