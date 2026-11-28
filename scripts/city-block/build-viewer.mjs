import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, lstatSync, readFileSync, writeFileSync } from 'node:fs';
import { join, posix } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../..', import.meta.url));
const version = '0.185.1';
const vendor = join(root, 'work', `three-${version}`);
const packageRoot = join(vendor, 'package');
const sourceRoot = fileURLToPath(new URL('.', import.meta.url));
const moduleNames = new Map([
  ['build/three.core.js', 'city-three-core'],
  ['build/three.module.js', 'three'],
  ['examples/jsm/utils/BufferGeometryUtils.js', 'city-buffer-geometry-utils'],
  ['examples/jsm/utils/SkeletonUtils.js', 'city-skeleton-utils'],
  ['examples/jsm/loaders/GLTFLoader.js', 'city-gltf-loader'],
  ['examples/jsm/controls/OrbitControls.js', 'city-orbit-controls'],
]);

const archivePath = join(vendor, `three-${version}.tgz`);
assert.ok(existsSync(archivePath), 'Run Get-ThreePackage.ps1 with the approved registry access first.');
const archive = readFileSync(archivePath);
const integrity = `sha512-${createHash('sha512').update(archive).digest('base64')}`;
assert.equal(integrity, readFileSync(join(vendor, 'integrity.txt'), 'utf8').trim());
const tar = join(process.env.SystemRoot, 'System32', 'tar.exe');
function verifiedEntry(path) {
  const pathname = join(packageRoot, path);
  assert.ok(lstatSync(pathname).isFile(), `Expected a regular package file: ${path}`);
  const bytes = readFileSync(pathname);
  const original = execFileSync(tar, ['-xOf', archivePath, `package/${path}`], { maxBuffer: 4 * 1024 * 1024 });
  assert.ok(bytes.equals(original), `Extracted package file differs from the verified archive: ${path}`);
  return bytes.toString('utf8');
}
const pkg = JSON.parse(verifiedEntry('package.json'));
assert.deepEqual([pkg.name, pkg.version, pkg.license], ['three', version, 'MIT']);

const toModuleUrl = (code) => `data:text/javascript;base64,${Buffer.from(code).toString('base64')}`;
const imports = {};
for (const [path, name] of moduleNames) {
  const code = verifiedEntry(path).replace(/^([ \t]*(?:import[^\r\n'"]*|(?:export[^\r\n'"]*|})[ \t]+from[ \t]*))(['"])([^'"\r\n]+)\2/gm,
    (match, keyword, quote, specifier) => {
      if (specifier === 'three') return match;
      assert.ok(specifier.startsWith('.'), `Unexpected dependency in ${path}: ${specifier}`);
      const resolved = moduleNames.get(posix.normalize(posix.join(posix.dirname(path), specifier)));
      assert.ok(resolved, `Review the additional dependency in ${path}: ${specifier}`);
      return `${keyword}${quote}${resolved}${quote}`;
    });
  imports[name] = toModuleUrl(code);
}
const readSource = (name) => readFileSync(join(sourceRoot, name), 'utf8').replaceAll('\r\n', '\n');
imports['city-export-reader'] = toModuleUrl(readSource('exports.mjs'));
const importMap = JSON.stringify({ imports });
const script = readSource('viewer.mjs');
const style = readSource('viewer.css');
const cspHash = (content) => `'sha256-${createHash('sha256').update(content).digest('base64')}'`;
const policy = `default-src 'none'; base-uri 'none'; form-action 'none'; object-src 'none'; ` +
  `script-src data: ${cspHash(importMap)} ${cspHash(script)}; style-src ${cspHash(style)}; connect-src blob:`;
const license = verifiedEntry('LICENSE');
assert.ok(license.includes('MIT License') && !license.includes('-->'));
assert.ok(!/<\/script/i.test(script) && !/<\/style/i.test(style));
const page = readSource('viewer.html')
  .replace('__CITY_POLICY__', policy)
  .replace('__CITY_IMPORTS__', () => importMap)
  .replace('__CITY_STYLE__', () => style)
  .replace('__CITY_SCRIPT__', () => script);
const result = join(root, 'work', 'city-block-viewer.html');
writeFileSync(result, `${page}\n<!-- Three.js ${version}\n${license}\n-->\n`, 'utf8');
console.log(result);
