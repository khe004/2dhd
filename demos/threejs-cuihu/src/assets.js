import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { registerExternalTexture } from './textures.js';

const MODEL_FILES = {
  teahouse: '/assets/models/teahouse.glb',
  stone_arch_bridge: '/assets/models/stone_arch_bridge.glb',
  waterside_dock_pier: '/assets/models/waterside_dock_pier.glb',
  wooden_boat: '/assets/models/wooden_boat.glb',
  willow_left: '/assets/models/willow_left.glb',
  willow_right: '/assets/models/willow_right.glb',
  bamboo_cluster: '/assets/models/bamboo_cluster.glb',
  cliff_kit: '/assets/models/cliff_kit.glb',
  shore_rock_kit: '/assets/models/shore_rock_kit.glb',
  shrub_kit: '/assets/models/shrub_kit.glb',
  prop_crate: '/assets/models/prop_crate.glb',
  prop_barrel: '/assets/models/prop_barrel.glb',
  prop_fence_seg: '/assets/models/prop_fence_seg.glb',
};

const TEXTURE_FILES = {
  swordsman_sheet: '/assets/textures/swordsman_sheet.png',
  swordsman_normal: '/assets/textures/swordsman_normal.png',
  lotus_flower: '/assets/textures/lotus_flower.png',
  lotus_bud: '/assets/textures/lotus_bud.png',
  lotus_pad: '/assets/textures/lotus_pad.png',
  bush_fg: '/assets/textures/bush_fg.png',
};

const NON_COLOR_TEXTURES = new Set(['swordsman_normal']);

const TEX_SLOTS = ['map', 'normalMap', 'roughnessMap', 'metalnessMap', 'emissiveMap', 'aoMap'];
const LEAF_MAT_NAMES = new Set(['mat_willow_leaves', 'mat_bamboo_leaves', 'mat_shrub_leaves']);

function configureLoadedModel(root) {
  const seenMats = new Set();
  root.traverse((obj) => {
    if (!obj.isMesh) return;
    obj.castShadow = true;
    obj.receiveShadow = true;

    const mats = Array.isArray(obj.material) ? obj.material : [obj.material];
    for (const mat of mats) {
      if (!mat || seenMats.has(mat)) continue;
      seenMats.add(mat);

      for (const slot of TEX_SLOTS) {
        if (mat[slot]) {
          const isColor = slot === 'map' || slot === 'emissiveMap';
          registerExternalTexture(mat[slot], isColor);
        }
      }

      if (LEAF_MAT_NAMES.has(mat.name) || mat.alphaTest > 0) {
        mat.alphaTest = 0.5;
        mat.side = THREE.DoubleSide;
        mat.transparent = false;
        mat.needsUpdate = true;
      }
    }
  });
}

export async function loadAllAssets(onProgress) {
  const gltfLoader = new GLTFLoader();
  const texLoader = new THREE.TextureLoader();

  const modelEntries = Object.entries(MODEL_FILES);
  const texEntries = Object.entries(TEXTURE_FILES);
  const total = modelEntries.length + texEntries.length;
  let loaded = 0;

  const tick = (label) => {
    loaded += 1;
    if (onProgress) onProgress(loaded, total, label);
  };

  const models = {};
  const textures = {};

  const modelPromises = modelEntries.map(([key, url]) =>
    gltfLoader.loadAsync(url).then((gltf) => {
      configureLoadedModel(gltf.scene);
      models[key] = gltf.scene;
      tick(key);
    })
  );

  const texPromises = texEntries.map(([key, url]) =>
    texLoader.loadAsync(url).then((tex) => {
      const isColor = !NON_COLOR_TEXTURES.has(key);
      tex.wrapS = THREE.ClampToEdgeWrapping;
      tex.wrapT = THREE.ClampToEdgeWrapping;
      registerExternalTexture(tex, isColor);
      textures[key] = tex;
      tick(key);
    })
  );

  await Promise.all([...modelPromises, ...texPromises]);
  return { models, textures };
}
