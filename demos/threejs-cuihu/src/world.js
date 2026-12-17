import * as THREE from 'three';

function cloneMatTex(pbr, rx = 1, ry = 1, roughness = 0.85) {
  const map = pbr.map.clone();
  const normalMap = pbr.normalMap.clone();
  const roughnessMap = pbr.roughnessMap.clone();
  for (const t of [map, normalMap, roughnessMap]) {
    t.repeat.set(rx, ry);
    t.needsUpdate = true;
  }
  return new THREE.MeshStandardMaterial({
    map,
    normalMap,
    roughnessMap,
    roughness,
    metalness: 0.03,
  });
}

function sr(seed) {
  const x = Math.sin(seed * 127.1 + 311.7) * 43758.5453;
  return x - Math.floor(x);
}

function cloneKitPart(kitScene, partName) {
  const src = kitScene.getObjectByName(partName);
  if (!src) {
    throw new Error(`Missing kit part "${partName}" in GLB`);
  }
  const obj = src.clone(true);
  obj.position.set(0, 0, 0);
  obj.rotation.set(0, 0, 0);
  obj.scale.set(1, 1, 1);
  return obj;
}

function collectEmissiveMaterials(root, buckets) {
  const seen = new Set();
  root.traverse((obj) => {
    if (!obj.isMesh) return;
    const mats = Array.isArray(obj.material) ? obj.material : [obj.material];
    for (const mat of mats) {
      if (!mat || seen.has(mat)) continue;
      seen.add(mat);
      if (mat.name === 'mat_lantern_emissive') {
        mat.userData.baseEmissive ??= mat.emissiveIntensity || 2.25;
        buckets.lanterns.push(mat);
      } else if (mat.name === 'mat_lattice_emissive') {
        mat.userData.baseEmissive ??= mat.emissiveIntensity || 1.85;
        buckets.lattices.push(mat);
      } else if (mat.name === 'mat_plaque_cuihu') {
        mat.userData.baseEmissive ??= mat.emissiveIntensity || 1.1;
        buckets.plaques.push(mat);
      }
    }
  });
}

export function createWorld(scene, procTextures, loadedAssets) {
  const { models, textures } = loadedAssets;
  const worldGroup = new THREE.Group();
  scene.add(worldGroup);

  const grassMat = cloneMatTex(procTextures.grass, 5, 5, 0.92);
  const cobbleMat = cloneMatTex(procTextures.cobble, 4, 2, 0.82);
  const cliffMat = cloneMatTex(procTextures.cliffRock, 3, 3, 0.9);

  const emissiveBuckets = {
    lanterns: [],
    lattices: [],
    plaques: [],
  };

  // =========================================================
  // 1. Hero GLB Assemblies (Exact parts.json World Coordinates)
  // =========================================================

  // 1a. Teahouse at (4.2, 0.71, -1.4)
  const teahouse = models.teahouse;
  teahouse.position.set(4.2, 0.71, -1.4);
  teahouse.rotation.set(0, 0, 0);
  worldGroup.add(teahouse);
  collectEmissiveMaterials(teahouse, emissiveBuckets);

  // Bind warm PointLights to Lantern_0..3 inside teahouse.glb
  const lanternLights = [];
  const lanternNodes = [];
  const lanternNames = ['Lantern_0', 'Lantern_1', 'Lantern_2', 'Lantern_3'];
  for (const lName of lanternNames) {
    const node = teahouse.getObjectByName(lName);
    if (node) {
      const pl = new THREE.PointLight(0xffa43b, 3.6, 10.5, 1.55);
      pl.position.set(0, -0.12, 0);
      node.add(pl);
      lanternLights.push(pl);
      lanternNodes.push(node);
    }
  }

  // Interior warm tea-room light shining through open lattice doors
  const interiorLight = new THREE.PointLight(0xffae4a, 3.8, 9.0, 1.5);
  interiorLight.position.set(0.0, 2.05, 0.2);
  teahouse.add(interiorLight);

  // 1b. Waterside Dock & Pier at (4.2, 0.0, 1.4)
  const dockPier = models.waterside_dock_pier;
  dockPier.position.set(4.2, 0.0, 1.4);
  dockPier.rotation.set(0, 0, 0);
  worldGroup.add(dockPier);
  collectEmissiveMaterials(dockPier, emissiveBuckets);

  const pierLanternNode = dockPier.getObjectByName('PierLantern');
  const pierPointLight = new THREE.PointLight(0xffa43b, 4.6, 10.5, 1.55);
  pierPointLight.position.set(0, 0.24, 0);
  if (pierLanternNode) {
    pierLanternNode.add(pierPointLight);
  } else {
    pierPointLight.position.set(5.96, 0.96, 5.14);
    worldGroup.add(pierPointLight);
  }

  // 1c. Stone Arch Bridge at (-3.2, 0.0, 1.6)
  const bridge = models.stone_arch_bridge;
  bridge.position.set(-3.2, 0.0, 1.6);
  bridge.rotation.set(0, 0, 0);
  worldGroup.add(bridge);

  // 1d. Wooden Boat at (3.45, 0.05, 4.15) rotY -24 deg
  const boat = models.wooden_boat;
  const boatBaseY = 0.05;
  const boatBaseRotY = THREE.MathUtils.degToRad(-24);
  boat.position.set(3.45, boatBaseY, 4.15);
  boat.rotation.set(0, boatBaseRotY, 0);
  worldGroup.add(boat);

  // 1e. Signature Weeping Willows
  const willowLeft = models.willow_left;
  willowLeft.position.set(-1.35, 0.68, -2.05);
  willowLeft.rotation.set(0, 0, 0);
  worldGroup.add(willowLeft);

  const willowRight = models.willow_right;
  willowRight.position.set(8.75, 0.68, -1.25);
  willowRight.rotation.set(0, 0, 0);
  worldGroup.add(willowRight);

  const swayFoliage = [];
  const willowLeftFoliage = willowLeft.getObjectByName('Willow_Left_Foliage');
  if (willowLeftFoliage) swayFoliage.push({ mesh: willowLeftFoliage, baseRotZ: 0, phase: 0.4, amp: 0.008 });
  const willowRightFoliage = willowRight.getObjectByName('Willow_Right_Foliage');
  if (willowRightFoliage) swayFoliage.push({ mesh: willowRightFoliage, baseRotZ: 0, phase: 2.1, amp: 0.008 });

  // =========================================================
  // 2. Left Bank, Island Terrain & Cobblestone Pathways
  // =========================================================
  // Left Bank (top at left_bank_grass_y = 0.65, ends cleanly at x = -5.75 for bridge abutment)
  const leftBank = new THREE.Mesh(new THREE.CylinderGeometry(5.0, 6.4, 1.30, 24), grassMat);
  leftBank.scale.set(1.12, 1.0, 0.84);
  leftBank.position.set(-11.35, 0.0, 1.95);
  leftBank.receiveShadow = true;
  worldGroup.add(leftBank);

  // Left Bank Cobblestone Path (top at left_bank_path_y = 0.67, joining bridge at x=-5.80, z=1.60)
  const leftPath = new THREE.Mesh(new THREE.BoxGeometry(9.7, 0.05, 1.68), cobbleMat);
  leftPath.position.set(-10.6, 0.645, 2.125);
  leftPath.rotation.y = Math.atan2(1.05, 9.6);
  leftPath.receiveShadow = true;
  worldGroup.add(leftPath);

  // Central Island Landmass (top at central_island_grass_y = 0.71)
  const islandMain = new THREE.Mesh(new THREE.CylinderGeometry(5.0, 6.4, 1.42, 28), grassMat);
  islandMain.scale.set(1.26, 1.0, 0.72);
  islandMain.position.set(3.8, 0.0, -1.4);
  islandMain.receiveShadow = true;
  worldGroup.add(islandMain);

  // Front-left Island Lobe connecting Bridge Exit (-0.55, 1.6) to Dock & Teahouse Courtyard
  const islandLobe = new THREE.Mesh(new THREE.CylinderGeometry(1.68, 2.35, 1.42, 20), grassMat);
  islandLobe.scale.set(1.12, 1.0, 0.88);
  islandLobe.position.set(0.55, 0.0, 1.25);
  islandLobe.receiveShadow = true;
  worldGroup.add(islandLobe);

  // Island Courtyard Cobble Plaza (top at central_island_plaza_y = 0.72)
  const islandCobble = new THREE.Mesh(new THREE.BoxGeometry(2.45, 0.04, 1.85), cobbleMat);
  islandCobble.position.set(0.45, 0.70, 1.48);
  islandCobble.rotation.y = 0.08;
  islandCobble.receiveShadow = true;
  worldGroup.add(islandCobble);

  // Secondary Courtyard Cobble Spur leading to dock left-back entry & teahouse left side
  const islandCobbleSpur = new THREE.Mesh(new THREE.BoxGeometry(1.85, 0.04, 1.45), cobbleMat);
  islandCobbleSpur.position.set(1.95, 0.70, 0.75);
  islandCobbleSpur.rotation.y = 0.04;
  islandCobbleSpur.receiveShadow = true;
  worldGroup.add(islandCobbleSpur);

  // Rear Earthen Banks for Bamboo Groves (so bamboo never stands in water)
  const leftBambooBank = new THREE.Mesh(new THREE.CylinderGeometry(4.6, 5.8, 1.28, 18), grassMat);
  leftBambooBank.scale.set(1.18, 1.0, 1.15);
  leftBambooBank.position.set(-11.4, -0.02, -4.6);
  leftBambooBank.receiveShadow = true;
  worldGroup.add(leftBambooBank);

  const rearBambooBank = new THREE.Mesh(new THREE.CylinderGeometry(5.6, 6.8, 1.28, 20), grassMat);
  rearBambooBank.scale.set(1.85, 1.0, 0.85);
  rearBambooBank.position.set(5.2, -0.02, -6.1);
  rearBambooBank.receiveShadow = true;
  worldGroup.add(rearBambooBank);

  // =========================================================
  // 3. Kit Instances: Cliffs, Shore Rocks, Bamboo, Shrubs, Props
  // =========================================================

  // 3a. Cliff Kit (Cliff_Left, Cliff_Gorge, Cliff_Right)
  const cliffPlacements = [
    ['Cliff_Left', -14.0, 0.0, -12.4, 0.22, 1.22],
    ['Cliff_Left', -10.3, 0.0, -14.6, -0.18, 1.18],
    ['Cliff_Gorge', -5.5, 0.0, -14.4, 0.06, 1.38],
    ['Cliff_Gorge', -5.6, 2.0, -15.4, -0.08, 1.22],
    ['Cliff_Right', 11.8, 0.0, -13.4, -0.30, 1.18],
    ['Cliff_Right', 15.4, 0.0, -10.8, 0.24, 1.26],
  ];
  for (const [partName, cx, cy, cz, rotY, sc] of cliffPlacements) {
    const cliff = cloneKitPart(models.cliff_kit, partName);
    cliff.position.set(cx, cy, cz);
    cliff.rotation.y = rotY;
    cliff.scale.setScalar(sc);
    worldGroup.add(cliff);
  }

  // 3b. Shore Rock Kit (ShoreRock_01..05 grounded along shorelines & bridge abutments)
  const shoreRockPlacements = [
    // Island front-left & bridge right shore
    ['ShoreRock_03', -1.85, -0.06, 0.25, 0.35, 0.92],
    ['ShoreRock_01', -1.55, -0.06, 2.55, -0.4, 0.95],
    ['ShoreRock_05', -0.75, -0.06, 2.85, 0.8, 0.88],
    ['ShoreRock_02', 0.25, -0.06, 2.95, 1.2, 0.90],
    ['ShoreRock_04', 1.05, -0.06, 2.75, -0.7, 0.88],
    // Island left-rear & back shore
    ['ShoreRock_05', -2.45, -0.06, -0.95, 0.5, 1.0],
    ['ShoreRock_03', -2.35, -0.06, -2.35, -0.8, 0.95],
    ['ShoreRock_01', -1.50, -0.06, -3.65, 1.4, 1.05],
    ['ShoreRock_04', 0.15, -0.06, -4.35, 2.1, 1.0],
    // Island right shore near right willow & dock
    ['ShoreRock_02', 8.15, -0.06, 1.45, -0.5, 0.95],
    ['ShoreRock_05', 9.05, -0.06, 0.45, 0.4, 1.02],
    ['ShoreRock_03', 9.65, -0.06, -0.85, 1.1, 0.98],
    ['ShoreRock_01', 9.25, -0.06, -2.35, -1.3, 1.05],
    // Left bank & bridge left abutment
    ['ShoreRock_04', -5.85, -0.06, 0.25, 0.2, 1.05],
    ['ShoreRock_02', -5.95, -0.06, 2.90, -0.6, 1.0],
    ['ShoreRock_05', -6.65, -0.06, 3.85, 0.9, 1.05],
    ['ShoreRock_03', -7.85, -0.06, 4.65, -0.3, 1.1],
    ['ShoreRock_01', -9.45, -0.06, 5.15, 1.6, 1.12],
    // Waterfall gorge rocks
    ['ShoreRock_05', -7.25, -0.06, -9.85, 0.7, 1.25],
    ['ShoreRock_03', -3.85, -0.06, -10.3, -0.4, 1.15],
  ];
  for (const [partName, rx, ry, rz, rotY, sc] of shoreRockPlacements) {
    const rock = cloneKitPart(models.shore_rock_kit, partName);
    rock.position.set(rx, ry, rz);
    rock.rotation.y = rotY;
    rock.scale.setScalar(sc);
    worldGroup.add(rock);
  }

  // 3c. Bamboo Clusters on Earthen Banks
  const bambooPlacements = [
    // Left bank bamboo grove (including lush foreground-left behind path & fence)
    [-12.2, 0.62, 0.1, 0.5, 1.04],
    [-10.4, 0.62, 0.2, 1.1, 0.96],
    [-8.8, 0.62, 0.1, 2.4, 0.92],
    [-14.8, 0.62, -1.2, 0.2, 1.02],
    [-13.4, 0.62, -2.6, 1.4, 0.96],
    [-11.8, 0.62, -1.4, 2.5, 1.05],
    [-10.2, 0.62, -2.4, 0.8, 0.94],
    [-8.6, 0.62, -1.6, 3.7, 0.90],
    [-13.8, 0.62, -5.2, 1.9, 1.08],
    [-11.5, 0.62, -5.8, 4.2, 1.12],
    [-9.2, 0.62, -4.8, 2.9, 1.04],
    [-12.4, 0.62, -7.6, 0.5, 1.10],
    [-9.8, 0.62, -7.4, 5.1, 1.02],
    // Rear island bank bamboo grove behind teahouse & right willow
    [0.6, 0.62, -5.6, 0.7, 0.96],
    [2.4, 0.62, -6.5, 2.2, 1.04],
    [4.4, 0.62, -6.9, 3.8, 1.08],
    [6.4, 0.62, -6.6, 1.1, 1.02],
    [8.4, 0.62, -5.8, 4.5, 0.98],
    [10.2, 0.62, -5.2, 2.7, 1.06],
    [11.2, 0.62, -3.8, 0.4, 1.02],
    [10.8, 0.62, -2.6, 1.6, 1.02],
    [11.8, 0.62, -4.8, 3.3, 1.08],
    [1.6, 0.62, -7.9, 5.4, 1.05],
    [7.2, 0.62, -7.8, 3.1, 1.06],
  ];
  for (let i = 0; i < bambooPlacements.length; i++) {
    const [bx, by, bz, rotY, sc] = bambooPlacements[i];
    const cluster = models.bamboo_cluster.clone(true);
    cluster.position.set(bx, by, bz);
    cluster.rotation.y = rotY;
    cluster.scale.setScalar(sc);
    worldGroup.add(cluster);

    const leaves = cluster.getObjectByName('Bamboo_Leaves');
    if (leaves) {
      swayFoliage.push({ mesh: leaves, baseRotZ: 0, phase: i * 0.75, amp: 0.011 });
    }
  }

  // 3d. Shrub Kit (Shrub_01..03)
  const shrubPlacements = [
    // Left bank near path & bridge
    ['Shrub_02', -7.25, 0.64, 0.35, 0.4, 1.15],
    ['Shrub_01', -8.65, 0.64, 3.05, 1.8, 1.08],
    ['Shrub_03', -10.9, 0.64, 0.45, -0.5, 1.22],
    ['Shrub_02', -13.1, 0.64, 0.55, 2.4, 1.12],
    // Island courtyard & willow edges
    ['Shrub_03', -1.55, 0.70, 0.25, 0.6, 1.12],
    ['Shrub_01', -0.25, 0.70, -0.75, 2.1, 1.02],
    ['Shrub_02', 0.55, 0.70, 2.40, -1.1, 0.95],
    ['Shrub_03', 8.15, 0.70, -2.35, 1.2, 1.18],
    ['Shrub_01', 9.35, 0.70, -0.20, 0.3, 1.05],
  ];
  for (const [partName, sx, sy, sz, rotY, sc] of shrubPlacements) {
    const shrub = cloneKitPart(models.shrub_kit, partName);
    shrub.position.set(sx, sy, sz);
    shrub.rotation.y = rotY;
    shrub.scale.setScalar(sc);
    worldGroup.add(shrub);
  }

  // 3e. Crates, Barrels & Rustic Timber Fences
  const cratePlacements = [
    // Dock right wing stacked crates (deck top Y=0.75)
    [6.78, 0.75, 1.32, 0.16, 1.0],
    [7.24, 0.75, 1.62, -0.28, 0.88],
    [6.90, 1.25, 1.40, 0.42, 0.76],
    // Island courtyard lawn crates left of teahouse (Y=0.71)
    [0.68, 0.71, -0.45, 0.20, 1.0],
    [0.70, 1.21, -0.45, -0.14, 0.74],
  ];
  for (const [px, py, pz, rotY, sc] of cratePlacements) {
    const crate = models.prop_crate.clone(true);
    crate.position.set(px, py, pz);
    crate.rotation.y = rotY;
    crate.scale.setScalar(sc);
    worldGroup.add(crate);
  }

  const barrelPlacements = [
    // Dock left wing barrels (deck top Y=0.75)
    [2.05, 0.75, 1.90, 0.35, 1.0],
    [1.62, 0.75, 2.02, -0.45, 0.92],
  ];
  for (const [px, py, pz, rotY, sc] of barrelPlacements) {
    const barrel = models.prop_barrel.clone(true);
    barrel.position.set(px, py, pz);
    barrel.rotation.y = rotY;
    barrel.scale.setScalar(sc);
    worldGroup.add(barrel);
  }

  const fencePlacements = [
    // Left bank cobble road front fence (Y=0.65)
    [-13.5, 0.65, 3.35, 0.11],
    [-12.0, 0.65, 3.19, 0.11],
    [-10.5, 0.65, 3.02, 0.11],
    [-9.0, 0.65, 2.86, 0.11],
    [-7.5, 0.65, 2.70, 0.11],
    // Island courtyard rear fence beside crates (Y=0.71)
    [0.25, 0.71, -1.05, 0.16],
    [-1.18, 0.71, -1.28, 0.12],
  ];
  for (const [fx, fy, fz, rotY] of fencePlacements) {
    const fence = models.prop_fence_seg.clone(true);
    fence.position.set(fx, fy, fz);
    fence.rotation.y = rotY;
    worldGroup.add(fence);
  }

  // =========================================================
  // 4. Emerald Lake Shader with Golden Reflections & Ripples
  // =========================================================
  const waterGeo = new THREE.PlaneGeometry(78, 60, 1, 1);
  waterGeo.rotateX(-Math.PI * 0.5);

  worldGroup.updateMatrixWorld(true);
  const lightReflectPositions = [];
  if (pierLanternNode) {
    const p = new THREE.Vector3();
    pierLanternNode.getWorldPosition(p);
    lightReflectPositions.push(p);
  } else {
    lightReflectPositions.push(new THREE.Vector3(5.96, 0.96, 5.14));
  }
  for (const idx of [1, 2]) {
    const node = teahouse.getObjectByName(`Lantern_${idx}`);
    if (node) {
      const p = new THREE.Vector3();
      node.getWorldPosition(p);
      lightReflectPositions.push(p);
    }
  }
  while (lightReflectPositions.length < 3) {
    lightReflectPositions.push(new THREE.Vector3(4.2, 3.2, 0.65));
  }
  // Teahouse front door reflection anchor
  lightReflectPositions.push(new THREE.Vector3(4.2, 1.85, -0.18));

  const pierLanternWorld = lightReflectPositions[0].clone();

  const waterMat = new THREE.ShaderMaterial({
    uniforms: {
      uTime: { value: 0 },
      uDayMix: { value: 1.0 },
      uLightPositions: { value: lightReflectPositions },
      uSunDir: { value: new THREE.Vector3(-0.6, 0.72, 0.35).normalize() },
    },
    vertexShader: /* glsl */ `
      varying vec3 vWorldPos;
      void main() {
        vec4 wp = modelMatrix * vec4(position, 1.0);
        vWorldPos = wp.xyz;
        gl_Position = projectionMatrix * viewMatrix * wp;
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform float uDayMix;
      uniform vec3 uLightPositions[4];
      uniform vec3 uSunDir;
      varying vec3 vWorldPos;

      float hash(vec2 p) {
        return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
      }

      float noise(vec2 p) {
        vec2 i = floor(p);
        vec2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        return mix(
          mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
          mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
          f.y
        );
      }

      void main() {
        vec2 p = vWorldPos.xz;
        vec2 hp = vec2(p.x * 0.65, p.y * 4.4);
        vec2 qp = vec2(floor(p.x * 10.0) / 10.0, floor(p.y * 24.0) / 24.0);

        float n1 = noise(hp * 0.75 + vec2(uTime * 0.18, -uTime * 0.28));
        float n2 = noise(hp * 1.55 + vec2(-uTime * 0.14, uTime * 0.34));
        float rippleH = sin(hp.y * 2.1 + n1 * 4.5 + uTime * 1.65) * 0.55
                      + cos(hp.y * 3.4 - n2 * 3.8 - uTime * 1.35) * 0.45;

        vec3 n = normalize(vec3((n2 - 0.5) * 0.12, 1.0, rippleH * 0.16));
        vec3 viewDir = normalize(cameraPosition - vWorldPos);

        vec3 deepDay = vec3(0.016, 0.082, 0.072);
        vec3 shallowDay = vec3(0.055, 0.215, 0.162);
        vec3 deepDusk = vec3(0.010, 0.044, 0.064);
        vec3 shallowDusk = vec3(0.032, 0.128, 0.135);

        vec3 deepCol = mix(deepDusk, deepDay, uDayMix);
        vec3 shallowCol = mix(shallowDusk, shallowDay, uDayMix);

        float dIsland = exp(-length((p - vec2(3.2, -0.6)) * vec2(0.14, 0.22)));
        float dLeft = exp(-length((p - vec2(-10.8, 1.6)) * vec2(0.13, 0.16)));
        float dStream = exp(-pow((p.x + 3.8 + p.y * 0.14) * 0.38, 2.0)) * smoothstep(4.0, -9.5, p.y);
        float shallowMix = clamp(dIsland * 0.65 + dLeft * 0.52 + dStream * 0.45 + (n1 - 0.5) * 0.15, 0.0, 1.0);
        vec3 col = mix(deepCol, shallowCol, shallowMix);

        float qRip = sin(qp.y * 12.5 + noise(qp * vec2(1.4, 3.2)) * 5.0 - uTime * 2.1);
        float dash = smoothstep(0.80, 0.98, qRip * 0.5 + 0.5) * smoothstep(0.25, 0.78, n2);
        col += vec3(0.07, 0.22, 0.17) * dash * mix(0.45, 0.95, uDayMix);

        float fresnel = pow(1.0 - max(dot(viewDir, n), 0.0), 4.0);
        vec3 skyTint = mix(vec3(0.06, 0.10, 0.16), vec3(0.16, 0.28, 0.26), uDayMix);
        col = mix(col, skyTint, fresnel * 0.16);

        vec3 halfSun = normalize(uSunDir + viewDir);
        float sunSpec = pow(max(dot(n, halfSun), 0.0), 72.0);
        col += vec3(1.0, 0.90, 0.65) * sunSpec * 0.32 * uDayMix;

        vec3 lanternGlow = vec3(0.0);
        for (int i = 0; i < 4; i++) {
          vec3 lp = uLightPositions[i];
          float dx = (vWorldPos.x - lp.x) + (n1 - 0.5) * 0.42;
          float dz = vWorldPos.z - lp.z;
          if (dz > -0.2) {
            float colWidth = (i == 0 ? 0.24 : 0.36) + dz * 0.065;
            float horiz = exp(-(dx * dx) / (colWidth * colWidth));
            float vertFade = exp(-max(0.0, dz) * 0.32);
            float broken = smoothstep(0.12, 0.78, sin(qp.y * 14.0 - uTime * 3.8 + n2 * 4.0 + float(i) * 1.7) * 0.5 + 0.5);
            float strength = (i == 0 ? 1.48 : 0.92) * mix(1.75, 0.95, uDayMix);
            lanternGlow += vec3(1.0, 0.58, 0.16) * horiz * vertFade * (0.22 + broken * 0.95) * strength;
          }
        }
        col += lanternGlow;

        float poolFoam = exp(-pow((p.x + 5.5) * 0.45, 2.0)) * exp(-pow((p.y + 10.4) * 0.32, 2.0));
        float foamNoise = smoothstep(0.35, 0.88, n2);
        col += vec3(0.45, 0.66, 0.62) * poolFoam * foamNoise * 0.28;

        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });

  const waterPlane = new THREE.Mesh(waterGeo, waterMat);
  waterPlane.position.y = 0.0;
  waterPlane.receiveShadow = true;
  worldGroup.add(waterPlane);

  // =========================================================
  // 5. Two-Tier Stepped Waterfall & Ink-Wash Distant Mountains
  // =========================================================
  const wfTex = procTextures.waterfall.clone();
  wfTex.repeat.set(1.4, 1.8);
  wfTex.needsUpdate = true;
  const wfMat = new THREE.ShaderMaterial({
    uniforms: {
      uMap: { value: wfTex },
      uOffsetY: { value: 0 },
      uDayMix: { value: 1.0 },
    },
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    vertexShader: /* glsl */ `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform sampler2D uMap;
      uniform float uOffsetY;
      uniform float uDayMix;
      varying vec2 vUv;
      void main() {
        vec2 uv1 = vec2(vUv.x * 2.2, vUv.y * 2.8 + uOffsetY);
        vec2 uv2 = vec2(vUv.x * 3.4 + 0.3, vUv.y * 4.2 + uOffsetY * 1.35);
        vec4 tex1 = texture2D(uMap, uv1);
        vec4 tex2 = texture2D(uMap, uv2);
        float edgeX = sin(vUv.x * 3.14159265);
        float edgeY = smoothstep(0.0, 0.16, vUv.y) * smoothstep(1.0, 0.86, vUv.y);
        float foam = mix(tex1.r, tex2.r, 0.45);
        vec3 waterCol = mix(vec3(0.55, 0.72, 0.76), vec3(0.84, 0.94, 0.92), foam);
        float alpha = clamp(0.35 + tex1.a * 0.52, 0.0, 0.88) * pow(edgeX, 0.85) * edgeY;
        vec3 tint = mix(vec3(0.42, 0.56, 0.66), vec3(0.95, 1.0, 0.98), uDayMix);
        gl_FragColor = vec4(waterCol * tint, alpha);
      }
    `,
  });

  const wfUpper = new THREE.Mesh(new THREE.PlaneGeometry(2.2, 5.2), wfMat);
  wfUpper.position.set(-5.6, 5.7, -12.3);
  wfUpper.rotation.x = -0.10;
  wfUpper.rotation.y = 0.14;
  worldGroup.add(wfUpper);

  const wfLower = new THREE.Mesh(new THREE.PlaneGeometry(2.6, 4.8), wfMat);
  wfLower.position.set(-5.45, 2.1, -11.55);
  wfLower.rotation.x = -0.15;
  wfLower.rotation.y = 0.14;
  worldGroup.add(wfLower);

  const splashMat = new THREE.ShaderMaterial({
    uniforms: { uDayMix: { value: 1.0 } },
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    vertexShader: /* glsl */ `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uDayMix;
      varying vec2 vUv;
      void main() {
        float d = length((vUv - vec2(0.5)) * 2.0);
        float alpha = pow(max(1.0 - d, 0.0), 2.1) * mix(0.22, 0.48, uDayMix);
        vec3 col = mix(vec3(0.42, 0.54, 0.60), vec3(0.88, 0.96, 0.93), uDayMix);
        gl_FragColor = vec4(col, alpha);
      }
    `,
  });
  const splashGroup = new THREE.Group();
  splashGroup.position.set(-5.45, 0.72, -10.5);
  for (let i = 0; i < 4; i++) {
    const puff = new THREE.Mesh(new THREE.PlaneGeometry(3.6 + i * 0.5, 2.1), splashMat);
    puff.position.set((i - 1.5) * 0.6, (i % 2) * 0.25, (i % 3) * 0.35);
    splashGroup.add(puff);
  }
  worldGroup.add(splashGroup);

  // Layered Distant Ink-Wash Mountain Silhouettes
  const mtnMat1 = new THREE.MeshBasicMaterial({
    map: procTextures.inkMountain,
    transparent: true,
    opacity: 0.72,
    color: 0x7fa299,
    fog: false,
    depthWrite: false,
  });
  const mtnMat2 = new THREE.MeshBasicMaterial({
    map: procTextures.inkMountain,
    transparent: true,
    opacity: 0.52,
    color: 0x9db8b0,
    fog: false,
    depthWrite: false,
  });
  const mtn1 = new THREE.Mesh(new THREE.PlaneGeometry(40, 13), mtnMat1);
  mtn1.position.set(1.5, 5.1, -22);
  worldGroup.add(mtn1);

  const mtn2 = new THREE.Mesh(new THREE.PlaneGeometry(54, 17), mtnMat2);
  mtn2.position.set(-2.0, 6.8, -30);
  worldGroup.add(mtn2);

  // =========================================================
  // 6. Lotus Pond (New PNGs) & Foreground Framing Bushes (bush_fg.png)
  // =========================================================
  const padMat = new THREE.MeshStandardMaterial({
    map: textures.lotus_pad,
    alphaTest: 0.5,
    roughness: 0.72,
    side: THREE.DoubleSide,
  });
  const lotusMat = new THREE.MeshStandardMaterial({
    map: textures.lotus_flower,
    alphaTest: 0.5,
    roughness: 0.68,
    side: THREE.DoubleSide,
  });
  const lotusBudMat = new THREE.MeshStandardMaterial({
    map: textures.lotus_bud,
    alphaTest: 0.5,
    roughness: 0.68,
    side: THREE.DoubleSide,
  });

  const lotusClusters = [
    // Foreground-left near stone bridge
    { x: -3.2, z: 5.2, r: 1.75, pads: 9, flowers: 3, buds: 2 },
    // Mid-island front cluster
    { x: 0.1, z: 4.1, r: 1.45, pads: 7, flowers: 3, buds: 2 },
    // Foreground-right lush cluster in front of pier & boat
    { x: 6.4, z: 6.0, r: 2.1, pads: 11, flowers: 4, buds: 3 },
    // Right bank edge cluster
    { x: 8.8, z: 2.8, r: 1.35, pads: 6, flowers: 2, buds: 1 },
  ];

  const floatingLotus = [];
  for (let c = 0; c < lotusClusters.length; c++) {
    const cl = lotusClusters[c];
    for (let i = 0; i < cl.pads; i++) {
      const ang = (i / cl.pads) * Math.PI * 2 + sr(c * 20 + i) * 0.8;
      const dist = (0.2 + sr(c * 30 + i) * 0.88) * cl.r;
      const px = cl.x + Math.cos(ang) * dist;
      const pz = cl.z + Math.sin(ang) * dist;
      const sz = 0.72 + sr(c * 40 + i) * 0.44;
      const elevated = i % 3 === 0 ? 0.08 : 0.0;

      const pad = new THREE.Mesh(new THREE.PlaneGeometry(sz, sz), padMat);
      pad.rotation.x = -Math.PI * 0.5 + elevated * 0.35;
      pad.rotation.z = sr(c * 50 + i) * Math.PI * 2;
      pad.position.set(px, 0.025 + elevated, pz);
      pad.receiveShadow = true;
      worldGroup.add(pad);
      floatingLotus.push({ mesh: pad, baseY: pad.position.y, phase: px + pz });

      if (i < cl.flowers) {
        const fs = 0.62 + sr(c * 60 + i) * 0.16;
        const flowerGeo = new THREE.PlaneGeometry(fs, fs);
        flowerGeo.translate(0, fs * 0.48, 0);
        const flower = new THREE.Mesh(flowerGeo, lotusMat);
        flower.position.set(px + 0.05, 0.02 + elevated * 0.5, pz + 0.06);
        flower.rotation.y = -0.15;
        flower.castShadow = true;
        worldGroup.add(flower);
        floatingLotus.push({ mesh: flower, baseY: flower.position.y, phase: px + pz + 0.5 });
      } else if (i < cl.flowers + cl.buds) {
        const bh = 0.58 + sr(c * 70 + i) * 0.14;
        const bw = bh * (96 / 128);
        const budGeo = new THREE.PlaneGeometry(bw, bh);
        budGeo.translate(0, bh * 0.48, 0);
        const bud = new THREE.Mesh(budGeo, lotusBudMat);
        bud.position.set(px - 0.05, 0.02 + elevated * 0.4, pz + 0.04);
        bud.rotation.y = -0.15;
        bud.castShadow = true;
        worldGroup.add(bud);
        floatingLotus.push({ mesh: bud, baseY: bud.position.y, phase: px + pz + 0.9 });
      }
    }
  }

  // Foreground Framing Bushes (bush_fg.png 256x192, bottom-left of main camera view)
  const fgBushMat = new THREE.MeshStandardMaterial({
    map: textures.bush_fg,
    alphaTest: 0.5,
    roughness: 0.92,
    side: THREE.DoubleSide,
  });
  // Grounded mossy promontory & layered dark foreground shrub silhouettes framing bottom-left DoF
  const fgBank = new THREE.Mesh(new THREE.CylinderGeometry(1.75, 2.45, 1.15, 14), grassMat);
  fgBank.scale.set(1.25, 1.0, 0.88);
  fgBank.position.set(-6.5, -0.06, 4.35);
  fgBank.receiveShadow = true;
  worldGroup.add(fgBank);

  const fgBushPlacements = [
    [-5.85, 0.42, 4.85, 2.4, 0.08],
    [-4.95, 0.34, 5.55, 2.6, 0.02],
    [-4.15, 0.30, 6.15, 2.2, -0.05],
  ];
  for (const [bx, by, bz, bw, ry] of fgBushPlacements) {
    const bh = bw * (192 / 256);
    const bGeo = new THREE.PlaneGeometry(bw, bh);
    bGeo.translate(0, bh * 0.46, 0);
    const bush = new THREE.Mesh(bGeo, fgBushMat);
    bush.position.set(bx, by, bz);
    bush.rotation.y = ry;
    bush.castShadow = true;
    worldGroup.add(bush);
  }

  // =========================================================
  // 7. Walkable Surface Query (Aligned to parts.json & Bridge Curve)
  // =========================================================
  function queryWalkableHeight(wx, wz) {
    // 1. Stone Arch Bridge at (-3.2, 0.0, 1.6)
    //    local lx in [-2.65, 2.65], inner walkway lz in [-0.70, 0.70] -> wz in [0.90, 2.30]
    const bridgeLx = wx + 3.2;
    const bridgeLz = wz - 1.6;
    if (bridgeLx >= -2.65 && bridgeLx <= 2.65 && bridgeLz >= -0.70 && bridgeLz <= 0.70) {
      const clx = THREE.MathUtils.clamp(bridgeLx, -2.60, 2.60);
      return 0.67 + 0.94 * (1.0 - (clx / 2.60) * (clx / 2.60));
    }

    // 2. Left Bank Cobblestone Path & Grass Verge (connects cleanly at wx = -5.80)
    if (wx >= -15.5 && wx <= -5.75 && wz >= 0.75 && wz <= 3.35) {
      return 0.67;
    }

    // 3. Teahouse Front Stone Steps & Veranda / Interior (teahouse at 4.2, 0.71, -1.4)
    //    steps world X [3.10, 5.30], Z [0.60, 1.55] climbing from deck Y=0.75 to plinth Y=1.38
    if (wx >= 3.15 && wx <= 5.25 && wz >= 0.60 && wz <= 1.55) {
      const t = THREE.MathUtils.clamp((1.55 - wz) / (1.55 - 0.60), 0, 1);
      return 0.75 + t * (1.38 - 0.75);
    }
    //    Teahouse front veranda / plinth porch (world X [1.80, 6.60], Z [-0.15, 0.60])
    if (wx >= 1.80 && wx <= 6.60 && wz >= -0.15 && wz <= 0.60) {
      return 1.38;
    }
    //    Teahouse open doorway & interior floor (world X [3.55, 4.85], Z [-0.90, -0.15])
    if (wx >= 3.55 && wx <= 4.85 && wz >= -0.90 && wz <= -0.15) {
      return 1.40;
    }

    // 4. Waterside Dock & Wooden Pier (exact world coords from parts.json)
    //    4a. Wooden Pier: world X [4.80, 6.06], Z [2.35, 5.20], pier top Y = 0.72
    if (wx >= 4.80 && wx <= 6.06 && wz >= 2.35 && wz <= 5.20) {
      return 0.72;
    }
    //    4b. Left Wing: world X [1.35, 3.05], Z [0.55, 2.32], deck top Y = 0.75
    if (wx >= 1.35 && wx <= 3.05 && wz >= 0.55 && wz <= 2.32) {
      return 0.75;
    }
    //    4c. Center Apron: world X [3.05, 5.35], Z [1.52, 2.35], deck top Y = 0.75
    if (wx >= 3.05 && wx <= 5.35 && wz >= 1.52 && wz <= 2.35) {
      return 0.75;
    }
    //    4d. Right Wing: world X [5.35, 7.45], Z [-0.75, 2.32] (excluding stacked crates corner)
    if (wx >= 5.35 && wx <= 7.45 && wz >= -0.75 && wz <= 2.32) {
      if (!(wx >= 6.45 && wz >= 1.0)) {
        return 0.75;
      }
    }

    // 5. Central Island Courtyard Plaza (connects bridge exit wx=-0.55 to dock left-back entry Z=0.55 & teahouse)
    if (wx >= -0.75 && wx <= 3.05 && wz >= 0.05 && wz <= 2.45) {
      // Keep outside dock left railing at wx=1.25 for wz > 0.60 so player enters via open back edge wz <= 0.60
      if (wx < 1.18 || wz <= 0.62) {
        return 0.72;
      }
    }

    return null;
  }

  function update(time, dayMix) {
    waterMat.uniforms.uTime.value = time;
    waterMat.uniforms.uDayMix.value = dayMix;
    splashMat.uniforms.uDayMix.value = dayMix;
    wfMat.uniforms.uOffsetY.value = (time * 0.95) % 1;
    wfMat.uniforms.uDayMix.value = dayMix;
    mtnMat1.color.setHex(dayMix > 0.5 ? 0x7fa299 : 0x3b4d5a);
    mtnMat2.color.setHex(dayMix > 0.5 ? 0x9db8b0 : 0x2c3c48);

    // Boat bobbing & gentle pitch/roll on lake ripples
    boat.position.y = boatBaseY + Math.sin(time * 1.6) * 0.028;
    boat.rotation.z = Math.sin(time * 1.3 + 0.5) * 0.035;
    boat.rotation.x = Math.cos(time * 1.1) * 0.02;
    boat.rotation.y = boatBaseRotY + Math.sin(time * 0.7) * 0.015;

    // Gentle wind sway for willow & bamboo foliage
    for (const item of swayFoliage) {
      item.mesh.rotation.z = item.baseRotZ + Math.sin(time * 1.4 + item.phase) * item.amp;
    }

    // Subtle lotus pad & bloom ripple bob
    for (const fl of floatingLotus) {
      fl.mesh.position.y = fl.baseY + Math.sin(time * 1.8 + fl.phase) * 0.012;
    }

    // Lantern & lattice emissive / PointLight day-dusk linkage
    const duskBoost = THREE.MathUtils.lerp(1.65, 1.0, dayMix);
    for (let i = 0; i < lanternLights.length; i++) {
      const flicker = 0.92 + Math.sin(time * 6.2 + i * 2.1) * 0.08;
      lanternLights[i].intensity = 3.6 * duskBoost * flicker;
      lanternNodes[i].rotation.z = Math.sin(time * 1.5 + i) * 0.03;
    }
    interiorLight.intensity = 3.8 * duskBoost;
    pierPointLight.intensity = 4.6 * duskBoost * (0.94 + Math.sin(time * 5.1) * 0.06);

    for (const mat of emissiveBuckets.lanterns) {
      mat.emissiveIntensity = mat.userData.baseEmissive * duskBoost;
    }
    for (const mat of emissiveBuckets.lattices) {
      mat.emissiveIntensity = mat.userData.baseEmissive * THREE.MathUtils.lerp(1.55, 0.9, dayMix);
    }
    for (const mat of emissiveBuckets.plaques) {
      mat.emissiveIntensity = mat.userData.baseEmissive * THREE.MathUtils.lerp(1.1, 0.65, dayMix);
    }
  }

  return {
    teahouse,
    pierLanternWorld,
    queryWalkableHeight,
    update,
  };
}
