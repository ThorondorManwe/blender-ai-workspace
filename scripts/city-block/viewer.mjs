import * as THREE from 'three';
import { OrbitControls } from 'city-orbit-controls';
import { GLTFLoader } from 'city-gltf-loader';
import { artifactNames, readExport } from 'city-export-reader';

const viewport = document.querySelector('#viewport');
const status = document.querySelector('#status');
const files = document.querySelector('#files');
const locations = document.querySelector('#locations');
const reset = document.querySelector('#reset');

function startViewer() {
  const renderer = new THREE.WebGLRenderer({ antialias: true });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  renderer.shadowMap.enabled = true;
  viewport.prepend(renderer.domElement);
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x293538);
  const camera = new THREE.PerspectiveCamera(40, 1, 0.1, 260);
  const controls = new OrbitControls(camera, renderer.domElement);
  controls.maxPolarAngle = Math.PI / 2 - 0.04;
  controls.minDistance = 9;
  controls.maxDistance = 145;
  camera.position.set(41, 32, 38);
  controls.target.set(0, 2.5, 0);
  controls.update();
  controls.saveState();

  const resize = () => {
    const { clientWidth: width, clientHeight: height } = viewport;
    if (width === 0 || height === 0) return;
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
    renderer.setSize(width, height, false);
    renderer.render(scene, camera);
  };
  const render = () => renderer.render(scene, camera);
  controls.addEventListener('change', render);
  new ResizeObserver(resize).observe(viewport);
  scene.add(new THREE.HemisphereLight(0xf3f6ff, 0x9d8065, 2.05));
  const sun = new THREE.DirectionalLight(0xffecd1, 2.75);
  sun.position.set(-22, 36, 24);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  Object.assign(sun.shadow.camera, { left: -32, right: 32, bottom: -28, top: 28, near: 1, far: 85 });
  sun.shadow.camera.updateProjectionMatrix();
  sun.shadow.normalBias = 0.025;
  scene.add(sun);

  const selectable = new Set(['Library', 'Market', 'Studio', 'Plaza']);
  const groups = new Map();
  const ray = new THREE.Raycaster();
  let model;
  let box;
  let down;

  function select(name) {
    if (box) {
      scene.remove(box);
      box.dispose();
      box = undefined;
    }
    locations.value = name;
    if (groups.has(name)) {
      const bounds = new THREE.Box3();
      for (const mesh of groups.get(name)) bounds.expandByObject(mesh);
      box = new THREE.Box3Helper(bounds.expandByScalar(0.075), 0xffcc6e);
      scene.add(box);
    }
    render();
  }

  renderer.domElement.addEventListener('pointerdown', (event) => {
    down = event.button === 0 ? [event.clientX, event.clientY] : undefined;
  });
  renderer.domElement.addEventListener('pointerup', (event) => {
    if (!down || !model) return;
    const [x, y] = down;
    down = undefined;
    if (Math.hypot(event.clientX - x, event.clientY - y) > 5) return;
    const bounds = renderer.domElement.getBoundingClientRect();
    ray.setFromCamera(new THREE.Vector2(
      (event.clientX - bounds.left) / bounds.width * 2 - 1,
      (event.clientY - bounds.top) / bounds.height * -2 + 1,
    ), camera);
    const hit = ray.intersectObject(model, true)[0];
    const name = hit?.object.userData.building;
    select(groups.has(name) ? name : '');
  });
  renderer.domElement.addEventListener('pointercancel', () => { down = undefined; });
  locations.addEventListener('change', () => select(locations.value));
  reset.addEventListener('click', () => controls.reset());

  files.addEventListener('change', async () => {
    const selection = new Map(Array.from(files.files, (file) => [file.name, file]));
    const [glb, gltf, bin] = artifactNames.map((name) => selection.get(name));
    const binary = files.files.length === 1 && glb;
    const separate = files.files.length === 2 && gltf && bin;
    files.value = '';
    if (!binary && !separate) {
      status.textContent = 'Choose city-block.glb or the city-block.gltf and city-block.bin pair.';
      return;
    }
    if ([glb, gltf, bin].some((file) => file && file.size > 1024 * 1024)) {
      status.textContent = 'Each city export file must be at most 1 MiB.';
      return;
    }

    files.disabled = true;
    status.textContent = 'Loading export…';
    let bufferUrl;
    try {
      const array = await (glb || gltf).arrayBuffer();
      const { document: gltfDocument } = readExport(array, bin ? await bin.arrayBuffer() : undefined);
      const manager = new THREE.LoadingManager();
      manager.setURLModifier((url) => {
        if (url !== bufferUrl) throw new Error('The export requested an unexpected resource.');
        return url;
      });
      if (bin) {
        bufferUrl = URL.createObjectURL(bin);
        gltfDocument.buffers[0].uri = bufferUrl;
      }
      const asset = await new GLTFLoader(manager).parseAsync(bin ? JSON.stringify(gltfDocument) : array, '');

      select('');
      if (model) {
        scene.remove(model);
        model.traverse((child) => {
          if (!child.isMesh) return;
          child.geometry.dispose();
          child.material.dispose();
        });
      }
      groups.clear();
      model = asset.scene;
      model.traverse((child) => {
        if (!child.isMesh) return;
        child.castShadow = true;
        child.receiveShadow = true;
        const name = child.userData.building;
        if (!selectable.has(name)) return;
        if (!groups.has(name)) groups.set(name, []);
        groups.get(name).push(child);
      });
      scene.add(model);
      locations.replaceChildren(new Option('None', ''), ...Array.from(groups.keys()).sort().map((name) => new Option(name)));
      locations.disabled = false;
      reset.disabled = false;
      controls.reset();
      render();
      status.textContent = `Loaded ${glb ? 'GLB' : 'glTF + BIN'}`;
    } catch (error) {
      status.textContent = `Could not load the export. ${error.message}`;
    } finally {
      if (bufferUrl) URL.revokeObjectURL(bufferUrl);
      files.disabled = false;
    }
  });
}

try {
  startViewer();
} catch {
  files.disabled = true;
  status.textContent = 'WebGL is unavailable in this browser session.';
}
