import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { createTextureLibrary, setGlobalPixelFilter } from './textures.js';
import { loadAllAssets } from './assets.js';
import { createWorld } from './world.js';
import { createPlayer } from './player.js';
import { createAtmosphere } from './atmosphere.js';
import { createPostProcessing } from './postprocessing.js';

const container = document.getElementById('app');
const loadingOverlay = document.getElementById('loading-overlay');
const loadingBar = document.getElementById('loading-bar');
const loadingStatus = document.getElementById('loading-status');

// 1. Renderer with ACES Filmic Tone Mapping & Soft Shadows
const renderer = new THREE.WebGLRenderer({
  antialias: true,
  powerPreference: 'high-performance',
  preserveDrawingBuffer: true,
});
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
container.appendChild(renderer.domElement);

// 2. Scene & Exponential Atmospheric Mist
const scene = new THREE.Scene();
const dayFogColor = new THREE.Color(0x9fb5aa);
const duskFogColor = new THREE.Color(0x1b2634);
scene.background = dayFogColor.clone();
const fog = new THREE.FogExp2(dayFogColor.getHex(), 0.014);
scene.fog = fog;

// 3. Low-FOV Telephoto HD-2D Camera (aligned to parts.json main_camera)
const camera = new THREE.PerspectiveCamera(26.8, window.innerWidth / window.innerHeight, 0.5, 130);
camera.position.set(-1.85, 8.35, 22.8);

const controls = new OrbitControls(camera, renderer.domElement);
controls.target.set(1.8, 1.9, -0.5);
controls.enableDamping = true;
controls.dampingFactor = 0.08;
controls.minDistance = 7;
controls.maxDistance = 34;
controls.minPolarAngle = 0.28;
controls.maxPolarAngle = Math.PI * 0.44;
controls.update();

// 4. Lighting Setup (Upper-Left Diagonal Sun + Sky/Ground Bounce)
const hemiLight = new THREE.HemisphereLight(0xaad0d4, 0x2c4a38, 0.85);
scene.add(hemiLight);

const sunLight = new THREE.DirectionalLight(0xffe1ae, 2.75);
sunLight.position.set(-15, 18, 9.5);
sunLight.target.position.set(1.0, 1.0, -0.5);
scene.add(sunLight.target);
sunLight.castShadow = true;
sunLight.shadow.mapSize.set(2048, 2048);
sunLight.shadow.camera.near = 2;
sunLight.shadow.camera.far = 54;
const d = 18;
sunLight.shadow.camera.left = -d;
sunLight.shadow.camera.right = d;
sunLight.shadow.camera.top = d;
sunLight.shadow.camera.bottom = -d;
sunLight.shadow.bias = -0.0005;
sunLight.shadow.normalBias = 0.025;
scene.add(sunLight);

// Subtle cool rim fill from right-rear
const rimLight = new THREE.DirectionalLight(0x88b8c8, 0.45);
rimLight.position.set(14, 10, -12);
scene.add(rimLight);

// 5. Camera Presets & State
const presets = {
  main: {
    pos: new THREE.Vector3(-1.85, 8.35, 22.8),
    target: new THREE.Vector3(1.8, 1.9, -0.5),
  },
  bridge: {
    pos: new THREE.Vector3(-7.4, 5.2, 9.8),
    target: new THREE.Vector3(-3.2, 1.35, 1.6),
  },
  dock: {
    pos: new THREE.Vector3(0.8, 5.4, 12.8),
    target: new THREE.Vector3(4.8, 1.2, 2.5),
  },
  follow: {
    offset: new THREE.Vector3(-3.8, 5.8, 11.5),
  },
};

const state = {
  ready: false,
  preset: 'main',
  targetDayMix: 1.0,
  dayMix: 1.0,
  dofEnabled: true,
  pixelFilter: true,
  bloomEnabled: true,
  transitioning: false,
};

let desiredCamPos = presets.main.pos.clone();
let desiredTarget = presets.main.target.clone();

function applyPreset(name) {
  state.preset = name;
  if (name !== 'follow') {
    desiredCamPos.copy(presets[name].pos);
    desiredTarget.copy(presets[name].target);
    state.transitioning = true;
  }
}

controls.addEventListener('start', () => {
  state.transitioning = false;
});

// 6. HUD Interactions
const hud = document.getElementById('hud');
const collapseBtn = document.getElementById('hud-collapse');
const hudHeader = document.getElementById('hud-header');

const toggleHudCollapse = () => {
  const collapsed = hud.classList.toggle('collapsed');
  collapseBtn.textContent = collapsed ? '展开' : '收起';
};
hudHeader.addEventListener('click', toggleHudCollapse);

document.querySelectorAll('#camera-presets .hud-btn').forEach((btn) => {
  btn.addEventListener('click', () => {
    document.querySelectorAll('#camera-presets .hud-btn').forEach((b) => b.classList.remove('active'));
    btn.classList.add('active');
    applyPreset(btn.dataset.preset);
  });
});

document.querySelectorAll('#time-presets .hud-btn').forEach((btn) => {
  btn.addEventListener('click', () => {
    document.querySelectorAll('#time-presets .hud-btn').forEach((b) => b.classList.remove('active'));
    btn.classList.add('active');
    state.targetDayMix = btn.dataset.time === 'day' ? 1.0 : 0.0;
  });
});

function bindSwitch(id, onChange) {
  const el = document.getElementById(id);
  el.addEventListener('click', () => {
    const next = !el.classList.contains('on');
    el.classList.toggle('on', next);
    el.setAttribute('aria-checked', String(next));
    onChange(next);
  });
}

bindSwitch('toggle-dof', (v) => {
  state.dofEnabled = v;
});
bindSwitch('toggle-pixel', (v) => {
  state.pixelFilter = v;
  setGlobalPixelFilter(v);
});
bindSwitch('toggle-bloom', (v) => {
  state.bloomEnabled = v;
});

const post = createPostProcessing(renderer, scene, camera);

window.addEventListener('resize', () => {
  const w = window.innerWidth;
  const h = window.innerHeight;
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
  const pr = Math.min(window.devicePixelRatio, 2);
  renderer.setPixelRatio(pr);
  renderer.setSize(w, h);
  post.setSize(w, h, pr);
});

// 7. Async Load GLBs & PNGs, Assemble World, Start Loop
async function init() {
  const procTextures = createTextureLibrary();
  const loadedAssets = await loadAllAssets((loaded, total, label) => {
    const pct = Math.round((loaded / total) * 100);
    if (loadingBar) loadingBar.style.width = `${pct}%`;
    if (loadingStatus) loadingStatus.textContent = `已载入 ${loaded}/${total}：${label}`;
  });

  const world = createWorld(scene, procTextures, loadedAssets);
  const player = createPlayer(
    scene,
    loadedAssets.textures.swordsman_sheet,
    loadedAssets.textures.swordsman_normal,
    world.queryWalkableHeight
  );
  const atmosphere = createAtmosphere(scene);

  setGlobalPixelFilter(state.pixelFilter);
  state.ready = true;

  if (loadingOverlay) {
    loadingOverlay.classList.add('hidden');
  }

  window.__CUIHU__ = {
    state,
    player,
    world,
    camera,
    controls,
    applyPreset,
    setTimeInstant(mode) {
      state.targetDayMix = mode === 'day' ? 1.0 : 0.0;
      state.dayMix = state.targetDayMix;
    },
  };

  const clock = new THREE.Clock();
  const daySunColor = new THREE.Color(0xffe1ae);
  const duskSunColor = new THREE.Color(0xff7e3e);
  const dayHemiSky = new THREE.Color(0xaad0d4);
  const duskHemiSky = new THREE.Color(0x3a4d74);
  const dayHemiGround = new THREE.Color(0x2c4a38);
  const duskHemiGround = new THREE.Color(0x162226);

  function animate() {
    requestAnimationFrame(animate);
    const dt = Math.min(clock.getDelta(), 0.05);
    const elapsed = clock.elapsedTime;

    state.dayMix = THREE.MathUtils.lerp(state.dayMix, state.targetDayMix, Math.min(1, dt * 3.5));
    const dm = state.dayMix;

    fog.color.lerpColors(duskFogColor, dayFogColor, dm);
    fog.density = THREE.MathUtils.lerp(0.018, 0.013, dm);
    scene.background.copy(fog.color);

    sunLight.color.lerpColors(duskSunColor, daySunColor, dm);
    sunLight.intensity = THREE.MathUtils.lerp(1.18, 2.75, dm);
    sunLight.position.set(
      THREE.MathUtils.lerp(-19, -15, dm),
      THREE.MathUtils.lerp(11, 18, dm),
      THREE.MathUtils.lerp(6, 9.5, dm)
    );

    hemiLight.color.lerpColors(duskHemiSky, dayHemiSky, dm);
    hemiLight.groundColor.lerpColors(duskHemiGround, dayHemiGround, dm);
    hemiLight.intensity = THREE.MathUtils.lerp(0.62, 0.85, dm);
    rimLight.intensity = THREE.MathUtils.lerp(0.55, 0.45, dm);
    renderer.toneMappingExposure = THREE.MathUtils.lerp(1.16, 1.05, dm);

    player.update(dt, camera, dm);
    world.update(elapsed, dm);
    atmosphere.update(elapsed, dm, state.bloomEnabled);

    if (state.preset === 'follow') {
      const p = player.mesh.position;
      desiredTarget.set(p.x, p.y + 0.7, p.z);
      desiredCamPos.copy(desiredTarget).add(presets.follow.offset);
      camera.position.lerp(desiredCamPos, Math.min(1, dt * 4.5));
      controls.target.lerp(desiredTarget, Math.min(1, dt * 5.5));
    } else if (state.transitioning) {
      camera.position.lerp(desiredCamPos, Math.min(1, dt * 4.5));
      controls.target.lerp(desiredTarget, Math.min(1, dt * 5.0));
      if (camera.position.distanceTo(desiredCamPos) < 0.03) {
        camera.position.copy(desiredCamPos);
        controls.target.copy(desiredTarget);
        state.transitioning = false;
      }
    }

    controls.update();
    post.updateOptions({
      dofEnabled: state.dofEnabled,
      bloomEnabled: state.bloomEnabled,
      dayMix: dm,
    });
    post.composer.render();
  }

  animate();
}

init().catch((err) => {
  console.error('Failed to initialize Cuihu scene:', err);
  if (loadingStatus) {
    loadingStatus.textContent = `加载失败：${err.message}`;
  }
});
