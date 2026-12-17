import * as THREE from 'three';
import { registerExternalTexture } from './textures.js';

// Row indices in 256x384 swordsman_sheet.png (64x96 per frame, 4x4 grid):
// Row 0: Front/Down, Row 1: Left, Row 2: Right, Row 3: Back/Up
const ROW_DOWN = 0;
const ROW_LEFT = 1;
const ROW_RIGHT = 2;
const ROW_UP = 3;

export function createPlayer(scene, swordsmanSheetTex, swordsmanNormalTex, queryWalkableHeight) {
  const spriteTex = swordsmanSheetTex.clone();
  spriteTex.wrapS = THREE.ClampToEdgeWrapping;
  spriteTex.wrapT = THREE.ClampToEdgeWrapping;
  spriteTex.repeat.set(0.25, 0.25);
  spriteTex.offset.set(0, 0.75);
  registerExternalTexture(spriteTex, true);

  const normalTex = swordsmanNormalTex ? swordsmanNormalTex.clone() : null;
  if (normalTex) {
    normalTex.wrapS = THREE.ClampToEdgeWrapping;
    normalTex.wrapT = THREE.ClampToEdgeWrapping;
    normalTex.repeat.set(0.25, 0.25);
    normalTex.offset.set(0, 0.75);
    registerExternalTexture(normalTex, false);
  }

  const mat = new THREE.MeshStandardMaterial({
    map: spriteTex,
    normalMap: normalTex,
    normalScale: new THREE.Vector2(1.35, 1.35),
    alphaTest: 0.5,
    roughness: 0.74,
    metalness: 0.02,
    emissive: new THREE.Color(0xffe6c4),
    emissiveMap: spriteTex,
    emissiveIntensity: 0.0,
    side: THREE.DoubleSide,
  });

  // Custom depth material so the 2D sprite billboard casts an accurate 3D pixel-silhouette shadow
  const depthMat = new THREE.MeshDepthMaterial({
    depthPacking: THREE.RGBADepthPacking,
    map: spriteTex,
    alphaTest: 0.5,
    side: THREE.DoubleSide,
  });

  // 64x96 cell aspect (2:3), character occupies y=19..92 in 96px cell (bottom edge at y=93 -> 3px margin)
  const height = 1.48;
  const width = height * (64 / 96);
  const footMarginRatio = (96 - 93) / 96;
  const geo = new THREE.PlaneGeometry(width, height);
  geo.translate(0, height * (0.5 - footMarginRatio), 0);

  const mesh = new THREE.Mesh(geo, mat);
  mesh.castShadow = true;
  mesh.receiveShadow = false;
  mesh.customDepthMaterial = depthMat;

  // Initial position: island courtyard just past stone bridge exit
  const startX = -0.35;
  const startZ = 1.65;
  const startY = queryWalkableHeight(startX, startZ) ?? 0.72;
  mesh.position.set(startX, startY, startZ);
  scene.add(mesh);

  const keys = {
    w: false,
    s: false,
    a: false,
    d: false,
    arrowup: false,
    arrowdown: false,
    arrowleft: false,
    arrowright: false,
  };

  window.addEventListener('keydown', (e) => {
    const k = e.key.toLowerCase();
    if (k in keys) keys[k] = true;
  });
  window.addEventListener('keyup', (e) => {
    const k = e.key.toLowerCase();
    if (k in keys) keys[k] = false;
  });

  let facingRow = ROW_DOWN;
  let animTimer = 0;
  let frameCol = 0;

  const camForward = new THREE.Vector3();
  const camRight = new THREE.Vector3();
  const upVec = new THREE.Vector3(0, 1, 0);
  const moveVec = new THREE.Vector3();

  function setPose(row, col) {
    facingRow = row;
    frameCol = col;
    const offX = col * 0.25;
    // TextureLoader uses flipY = true: row 0 is top (v=0.75), row 3 is bottom (v=0.0)
    const offY = (3 - row) * 0.25;
    spriteTex.offset.set(offX, offY);
    if (normalTex) {
      normalTex.offset.set(offX, offY);
    }
  }

  setPose(ROW_DOWN, 0);

  function update(dt, camera, dayMix = 1.0) {
    mat.emissiveIntensity = THREE.MathUtils.lerp(0.04, 0.0, dayMix);

    // Cylindrical Y-axis billboard facing camera
    const dxCam = camera.position.x - mesh.position.x;
    const dzCam = camera.position.z - mesh.position.z;
    mesh.rotation.y = Math.atan2(dxCam, dzCam);

    let inX = 0;
    let inZ = 0;
    if (keys.w || keys.arrowup) inZ += 1;
    if (keys.s || keys.arrowdown) inZ -= 1;
    if (keys.a || keys.arrowleft) inX -= 1;
    if (keys.d || keys.arrowright) inX += 1;

    if (inX !== 0 || inZ !== 0) {
      camera.getWorldDirection(camForward);
      camForward.y = 0;
      camForward.normalize();
      camRight.crossVectors(camForward, upVec).normalize();

      moveVec.set(0, 0, 0).addScaledVector(camForward, inZ).addScaledVector(camRight, inX).normalize();
      const speed = 2.95;
      const stepX = moveVec.x * speed * dt;
      const stepZ = moveVec.z * speed * dt;

      const curX = mesh.position.x;
      const curZ = mesh.position.z;

      let nextX = curX;
      let nextZ = curZ;
      const hBoth = queryWalkableHeight(curX + stepX, curZ + stepZ);
      if (hBoth !== null) {
        nextX = curX + stepX;
        nextZ = curZ + stepZ;
      } else {
        const hX = queryWalkableHeight(curX + stepX, curZ);
        if (hX !== null) nextX = curX + stepX;
        const hZ = queryWalkableHeight(curX, curZ + stepZ);
        if (hZ !== null) nextZ = curZ + stepZ;
      }

      const finalH = queryWalkableHeight(nextX, nextZ);
      if (finalH !== null) {
        mesh.position.x = nextX;
        mesh.position.z = nextZ;
        mesh.position.y = THREE.MathUtils.lerp(mesh.position.y, finalH, Math.min(1, dt * 18));
      }

      if (Math.abs(inX) >= Math.abs(inZ)) {
        facingRow = inX > 0 ? ROW_RIGHT : ROW_LEFT;
      } else {
        facingRow = inZ > 0 ? ROW_UP : ROW_DOWN;
      }

      // Col 1..3 walk cycle (or 0..3 smooth cycle)
      animTimer += dt * 8.5;
      frameCol = 1 + (Math.floor(animTimer) % 3);
      setPose(facingRow, frameCol);
    } else {
      animTimer = 0;
      setPose(facingRow, 0);
    }
  }

  function teleport(x, z, row = ROW_DOWN) {
    const h = queryWalkableHeight(x, z);
    if (h !== null) {
      mesh.position.set(x, h, z);
      setPose(row, 0);
      return true;
    }
    return false;
  }

  return {
    mesh,
    setPose,
    teleport,
    update,
  };
}
