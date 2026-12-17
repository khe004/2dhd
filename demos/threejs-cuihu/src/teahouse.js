import * as THREE from 'three';

function makePBRMat(pbr, { repeatX = 1, repeatY = 1, roughness = 1.0, metalness = 0.04 } = {}) {
  const mat = new THREE.MeshStandardMaterial({
    map: pbr.map,
    normalMap: pbr.normalMap,
    roughnessMap: pbr.roughnessMap,
    roughness,
    metalness,
  });
  if (repeatX !== 1 || repeatY !== 1) {
    // Clone texture handles for independent UV repeats while keeping shared image & filter
    mat.map = pbr.map.clone();
    mat.normalMap = pbr.normalMap.clone();
    mat.roughnessMap = pbr.roughnessMap.clone();
    for (const t of [mat.map, mat.normalMap, mat.roughnessMap]) {
      t.repeat.set(repeatX, repeatY);
      t.needsUpdate = true;
    }
  }
  return mat;
}

/**
 * Create a curved roof slope panel with upturned flying corners (翘角)
 */
function buildCurvedRoofSkirt(halfW, halfD, innerW, innerD, height, flare = 0.36) {
  const segU = 14;
  const segV = 8;
  const positions = [];
  const uvs = [];
  const indices = [];

  // 4 skirt sides: front (+Z), back (-Z), left (-X), right (+X)
  const buildSide = (p0Inner, p1Inner, p0Outer, p1Outer, tileRepeatU) => {
    const baseIdx = positions.length / 3;
    for (let iv = 0; iv <= segV; iv++) {
      const v = iv / segV; // 0=top inner, 1=bottom outer eave
      // Concave Chinese roof sag + upturned tip
      const sag = Math.sin(v * Math.PI * 0.88) * 0.24;
      for (let iu = 0; iu <= segU; iu++) {
        const u = iu / segU;
        const edgeDist = Math.abs(u - 0.5) * 2.0; // 0 at center, 1 at corner
        // Corner upturned flying eave (翘角)
        const cornerLift = Math.pow(edgeDist, 2.2) * Math.pow(v, 1.5) * flare;

        const ix = THREE.MathUtils.lerp(p0Inner[0], p1Inner[0], u);
        const iz = THREE.MathUtils.lerp(p0Inner[1], p1Inner[1], u);
        const ox = THREE.MathUtils.lerp(p0Outer[0], p1Outer[0], u);
        const oz = THREE.MathUtils.lerp(p0Outer[1], p1Outer[1], u);

        const x = THREE.MathUtils.lerp(ix, ox, v);
        const z = THREE.MathUtils.lerp(iz, oz, v);
        const y = height * (1 - v) - sag + cornerLift;

        positions.push(x, y, z);
        uvs.push(u * tileRepeatU, (1 - v) * 2.0);
      }
    }
    for (let iv = 0; iv < segV; iv++) {
      for (let iu = 0; iu < segU; iu++) {
        const a = baseIdx + iv * (segU + 1) + iu;
        const b = a + 1;
        const c = a + (segU + 1);
        const d = c + 1;
        indices.push(a, c, b, b, c, d);
      }
    }
  };

  // Front (+Z), Right (+X), Back (-Z), Left (-X)
  buildSide([-innerW, innerD], [innerW, innerD], [-halfW, halfD], [halfW, halfD], 5.5);
  buildSide([innerW, innerD], [innerW, -innerD], [halfW, halfD], [halfW, -halfD], 4.0);
  buildSide([innerW, -innerD], [-innerW, -innerD], [halfW, -halfD], [-halfW, -halfD], 5.5);
  buildSide([-innerW, -innerD], [-innerW, innerD], [-halfW, -halfD], [-halfW, halfD], 4.0);

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

/**
 * Build upper gabled roof (歇山顶上层双坡顶)
 */
function buildUpperGableRoof(halfW, halfD, ridgeHalfW, height) {
  const segU = 12;
  const segV = 7;
  const positions = [];
  const uvs = [];
  const indices = [];

  const buildSlope = (zSign) => {
    const baseIdx = positions.length / 3;
    for (let iv = 0; iv <= segV; iv++) {
      const v = iv / segV; // 0=ridge, 1=eave
      const sag = Math.sin(v * Math.PI * 0.85) * 0.16;
      for (let iu = 0; iu <= segU; iu++) {
        const u = iu / segU;
        const x = THREE.MathUtils.lerp(-halfW, halfW, u);
        // Subtle saddle dip in center of ridge
        const endLift = Math.pow(Math.abs(u - 0.5) * 2.0, 2.4) * 0.16 * (1 - v * 0.5);
        const z = zSign * THREE.MathUtils.lerp(0.02, halfD, v);
        const y = height * (1 - v) - sag + endLift;
        positions.push(x, y, z);
        uvs.push(u * 4.5, (1 - v) * 1.6);
      }
    }
    for (let iv = 0; iv < segV; iv++) {
      for (let iu = 0; iu < segU; iu++) {
        const a = baseIdx + iv * (segU + 1) + iu;
        const b = a + 1;
        const c = a + (segU + 1);
        const d = c + 1;
        if (zSign > 0) {
          indices.push(a, c, b, b, c, d);
        } else {
          indices.push(a, b, c, b, d, c);
        }
      }
    }
  };

  buildSlope(1);
  buildSlope(-1);

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

export function createTeahouse(textures) {
  const group = new THREE.Group();
  group.name = 'CuihuTeahouse';

  const stoneMat = makePBRMat(textures.stoneArch, { repeatX: 3, repeatY: 1, roughness: 0.85 });
  const woodMat = makePBRMat(textures.woodDark, { repeatX: 2, repeatY: 2, roughness: 0.72 });
  const deckMat = makePBRMat(textures.woodDeck, { repeatX: 3, repeatY: 2, roughness: 0.74 });
  const plasterMat = makePBRMat(textures.plasterWall, { repeatX: 2, repeatY: 2, roughness: 0.9 });
  const roofMat = makePBRMat(textures.roofTile, { roughness: 0.72, metalness: 0.06 });
  roofMat.color.setHex(0xb8c2cc);
  roofMat.side = THREE.DoubleSide;

  const ridgeMat = new THREE.MeshStandardMaterial({
    color: 0x3b444d,
    roughness: 0.55,
    metalness: 0.15,
  });

  const latticeMat = new THREE.MeshStandardMaterial({
    map: textures.latticeWin.map,
    normalMap: textures.latticeWin.normalMap,
    emissive: new THREE.Color(0xff9d3b),
    emissiveMap: textures.latticeEmissive,
    emissiveIntensity: 1.55,
    roughness: 0.65,
  });

  const lanternMat = new THREE.MeshStandardMaterial({
    map: textures.lantern.map,
    normalMap: textures.lantern.normalMap,
    emissive: new THREE.Color(0xff5a18),
    emissiveMap: textures.lantern.map,
    emissiveIntensity: 2.1,
    roughness: 0.5,
  });

  // 1. Stone Foundation Plinth (base y = 0 inside group, placed at y = 0.68 in world)
  const baseW = 6.2;
  const baseD = 4.4;
  const baseH = 0.56;
  const plinth = new THREE.Mesh(new THREE.BoxGeometry(baseW, baseH, baseD), stoneMat);
  plinth.position.set(0, baseH * 0.5, 0);
  plinth.castShadow = true;
  plinth.receiveShadow = true;
  group.add(plinth);

  // Dark wooden interior floor slab
  const floorTop = new THREE.Mesh(new THREE.BoxGeometry(baseW - 0.12, 0.08, baseD - 0.12), deckMat);
  floorTop.position.set(0, baseH + 0.02, 0);
  floorTop.receiveShadow = true;
  group.add(floorTop);

  // Front Wide Stone Steps (4 steps leading down onto deck)
  for (let i = 0; i < 4; i++) {
    const stepH = baseH / 4;
    const step = new THREE.Mesh(new THREE.BoxGeometry(2.3, stepH, 0.28 + i * 0.24), stoneMat);
    step.position.set(0, stepH * (3.5 - i), baseD * 0.5 + 0.14 + i * 0.22);
    step.castShadow = true;
    step.receiveShadow = true;
    group.add(step);
  }

  // 2. Pillars & Stone Column Bases (柱础)
  const pillarY0 = baseH + 0.06;
  const pillarH = 2.25;
  const frontZ = baseD * 0.5 - 0.22;
  const backZ = -baseD * 0.5 + 0.22;
  const wallZ = frontZ - 0.68; // Recessed facade behind front veranda
  const xCols = [-2.75, -1.05, 1.05, 2.75];

  const addPillar = (x, z, h = pillarH) => {
    const colBase = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.17, 0.14, 8), stoneMat);
    colBase.position.set(x, pillarY0 + 0.07, z);
    colBase.castShadow = true;
    colBase.receiveShadow = true;
    group.add(colBase);

    const pillar = new THREE.Mesh(new THREE.CylinderGeometry(0.095, 0.105, h, 8), woodMat);
    pillar.position.set(x, pillarY0 + h * 0.5 + 0.05, z);
    pillar.castShadow = true;
    pillar.receiveShadow = true;
    group.add(pillar);
  };

  for (const x of xCols) {
    addPillar(x, frontZ);
    addPillar(x, backZ);
  }
  addPillar(-2.75, 0.0);
  addPillar(2.75, 0.0);

  // Porch Railings (left & right front veranda bays, leaving center open for steps)
  const addPorchRailing = (x1, z1, x2, z2) => {
    const len = Math.hypot(x2 - x1, z2 - z1);
    const ang = Math.atan2(x2 - x1, z2 - z1);
    const railGroup = new THREE.Group();
    railGroup.position.set((x1 + x2) * 0.5, pillarY0, (z1 + z2) * 0.5);
    railGroup.rotation.y = ang + Math.PI * 0.5;

    const topRail = new THREE.Mesh(new THREE.BoxGeometry(len, 0.07, 0.08), woodMat);
    topRail.position.y = 0.58;
    topRail.castShadow = true;
    railGroup.add(topRail);

    const botRail = new THREE.Mesh(new THREE.BoxGeometry(len, 0.06, 0.07), woodMat);
    botRail.position.y = 0.16;
    railGroup.add(botRail);

    const count = Math.max(3, Math.floor(len / 0.28));
    for (let i = 1; i < count; i++) {
      const baluster = new THREE.Mesh(new THREE.BoxGeometry(0.04, 0.42, 0.04), woodMat);
      baluster.position.set(-len * 0.5 + (len * i) / count, 0.37, 0);
      baluster.castShadow = true;
      railGroup.add(baluster);
    }
    group.add(railGroup);
  };

  addPorchRailing(-2.75, frontZ, -1.05, frontZ);
  addPorchRailing(1.05, frontZ, 2.75, frontZ);
  addPorchRailing(-2.75, frontZ, -2.75, wallZ);
  addPorchRailing(2.75, frontZ, 2.75, wallZ);

  // 3. Recessed Exterior Walls & Warm Interior Room
  const wallH = 2.2;
  const wallCenterY = pillarY0 + wallH * 0.5;
  const sideX = 2.65;

  // Back wall
  const backWall = new THREE.Mesh(new THREE.BoxGeometry(5.3, wallH, 0.14), plasterMat);
  backWall.position.set(0, wallCenterY, backZ + 0.06);
  backWall.castShadow = true;
  backWall.receiveShadow = true;
  group.add(backWall);

  // Left & Right side walls (with glowing lattice windows!)
  for (const s of [-1, 1]) {
    const sWall = new THREE.Mesh(new THREE.BoxGeometry(0.14, wallH, wallZ - backZ), plasterMat);
    sWall.position.set(s * sideX, wallCenterY, (wallZ + backZ) * 0.5);
    sWall.castShadow = true;
    sWall.receiveShadow = true;
    group.add(sWall);

    // Side Lattice Window
    const sWin = new THREE.Mesh(new THREE.BoxGeometry(0.18, 1.25, 1.35), latticeMat);
    sWin.position.set(s * sideX, pillarY0 + 1.22, (wallZ + backZ) * 0.5);
    group.add(sWin);

    // Dark timber lintel/sill frame
    const sFrame = new THREE.Mesh(new THREE.BoxGeometry(0.21, 0.09, 1.46), woodMat);
    sFrame.position.set(s * sideX, pillarY0 + 1.88, (wallZ + backZ) * 0.5);
    group.add(sFrame);
  }

  // Front facade left & right bays (plaster wainscot + glowing lattice windows)
  for (const sx of [-1.88, 1.88]) {
    const lowerWall = new THREE.Mesh(new THREE.BoxGeometry(1.62, 0.72, 0.14), plasterMat);
    lowerWall.position.set(sx, pillarY0 + 0.36, wallZ);
    lowerWall.castShadow = true;
    lowerWall.receiveShadow = true;
    group.add(lowerWall);

    const upperWall = new THREE.Mesh(new THREE.BoxGeometry(1.62, 0.36, 0.14), plasterMat);
    upperWall.position.set(sx, pillarY0 + wallH - 0.18, wallZ);
    group.add(upperWall);

    const fWin = new THREE.Mesh(new THREE.BoxGeometry(1.22, 1.18, 0.16), latticeMat);
    fWin.position.set(sx, pillarY0 + 1.28, wallZ);
    group.add(fWin);

    // Window trim beams
    const fSill = new THREE.Mesh(new THREE.BoxGeometry(1.52, 0.08, 0.2), woodMat);
    fSill.position.set(sx, pillarY0 + 0.7, wallZ);
    group.add(fSill);
  }

  // Front Central Doorway Header + Half-Open Double Lattice Doors
  const doorHeader = new THREE.Mesh(new THREE.BoxGeometry(2.15, 0.42, 0.16), woodMat);
  doorHeader.position.set(0, pillarY0 + wallH - 0.21, wallZ);
  group.add(doorHeader);

  for (const side of [-1, 1]) {
    const doorLeaf = new THREE.Mesh(new THREE.BoxGeometry(0.56, 1.78, 0.07), latticeMat);
    doorLeaf.position.set(side * 0.88, pillarY0 + 0.9, wallZ + 0.18);
    doorLeaf.rotation.y = side * 0.65; // swung open invitingly!
    doorLeaf.castShadow = true;
    group.add(doorLeaf);
  }

  // 4. Warm Illuminated Interior Furniture (Table, Chairs, Teapot)
  const interiorLight = new THREE.PointLight(0xffa444, 3.8, 7.5, 1.6);
  interiorLight.position.set(0, pillarY0 + 1.65, -0.35);
  group.add(interiorLight);

  const interiorBackGlow = new THREE.Mesh(
    new THREE.PlaneGeometry(2.4, 1.8),
    new THREE.MeshBasicMaterial({ color: 0x5c3416 })
  );
  interiorBackGlow.position.set(0, pillarY0 + 1.0, backZ + 0.16);
  group.add(interiorBackGlow);

  // Tea Table
  const tableTop = new THREE.Mesh(new THREE.BoxGeometry(1.05, 0.07, 0.72), woodMat);
  tableTop.position.set(0, pillarY0 + 0.68, -0.25);
  tableTop.castShadow = true;
  group.add(tableTop);
  for (const lx of [-0.42, 0.42]) {
    for (const lz of [-0.26, 0.26]) {
      const leg = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.66, 0.06), woodMat);
      leg.position.set(lx, pillarY0 + 0.33, -0.25 + lz);
      group.add(leg);
    }
  }

  // Two wooden stools
  for (const sx of [-0.78, 0.78]) {
    const stool = new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.16, 0.42, 8), woodMat);
    stool.position.set(sx, pillarY0 + 0.21, -0.25);
    group.add(stool);
  }

  // Ceramic Teapot + Teacup on Table
  const ceramicMat = new THREE.MeshStandardMaterial({
    color: 0xd8d1be,
    roughness: 0.35,
    metalness: 0.05,
  });
  const teapot = new THREE.Mesh(new THREE.SphereGeometry(0.12, 8, 6), ceramicMat);
  teapot.scale.set(1.1, 0.85, 1.1);
  teapot.position.set(-0.08, pillarY0 + 0.8, -0.22);
  group.add(teapot);
  const teacup = new THREE.Mesh(new THREE.CylinderGeometry(0.045, 0.035, 0.06, 8), ceramicMat);
  teacup.position.set(0.18, pillarY0 + 0.74, -0.18);
  group.add(teacup);

  // 5. Eave Beams & 「翠湖小筑」 Signboard
  const eaveBeamY = pillarY0 + pillarH + 0.05;
  const frontBeam = new THREE.Mesh(new THREE.BoxGeometry(5.85, 0.18, 0.18), woodMat);
  frontBeam.position.set(0, eaveBeamY, frontZ);
  frontBeam.castShadow = true;
  group.add(frontBeam);

  const backBeam = new THREE.Mesh(new THREE.BoxGeometry(5.85, 0.18, 0.18), woodMat);
  backBeam.position.set(0, eaveBeamY, backZ);
  group.add(backBeam);

  for (const sx of [-2.75, 2.75]) {
    const sideBeam = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.18, baseD - 0.3), woodMat);
    sideBeam.position.set(sx, eaveBeamY, 0);
    group.add(sideBeam);
  }

  // 「翠湖小筑」 Plaque centered above the front porch (clearly below eave overhang)
  const signMat = new THREE.MeshStandardMaterial({
    map: textures.signboard.map,
    emissive: new THREE.Color(0xffcf66),
    emissiveMap: textures.signboard.emissiveMap,
    emissiveIntensity: 0.95,
    roughness: 0.45,
  });
  const signMesh = new THREE.Mesh(new THREE.BoxGeometry(1.88, 0.52, 0.08), [
    woodMat,
    woodMat,
    woodMat,
    woodMat,
    signMat,
    woodMat,
  ]);
  signMesh.position.set(0, eaveBeamY - 0.32, frontZ + 0.22);
  signMesh.rotation.x = 0.12; // tilted slightly down toward viewer
  signMesh.castShadow = true;
  group.add(signMesh);

  // 6. Authentic Xieshan (歇山顶) Curved-Eave Qing-Tile Roof
  const roofBaseY = eaveBeamY + 0.16;
  const skirtH = 1.08;
  const lowerRoofGeo = buildCurvedRoofSkirt(3.75, 2.95, 2.15, 1.32, skirtH, 0.38);
  const lowerRoof = new THREE.Mesh(lowerRoofGeo, roofMat);
  lowerRoof.position.y = roofBaseY;
  lowerRoof.castShadow = true;
  lowerRoof.receiveShadow = true;
  group.add(lowerRoof);

  // Dark wooden under-eave soffit slab so camera never sees hollow roof gaps
  const soffit = new THREE.Mesh(new THREE.BoxGeometry(6.1, 0.12, 4.5), woodMat);
  soffit.position.y = roofBaseY + 0.04;
  group.add(soffit);

  // Upper Gable Triangles (山花) + Circular Lattice Vent
  const upperRoofBaseY = roofBaseY + skirtH - 0.05;
  const upperH = 1.02;
  const upperHalfW = 2.45;
  const upperHalfD = 1.48;

  const gableShape = new THREE.Shape();
  gableShape.moveTo(-upperHalfD * 0.9, 0);
  gableShape.lineTo(0, upperH * 0.95);
  gableShape.lineTo(upperHalfD * 0.9, 0);
  gableShape.closePath();

  const gableGeo = new THREE.ExtrudeGeometry(gableShape, { depth: 0.12, bevelEnabled: false });
  gableGeo.rotateY(Math.PI * 0.5);
  for (const s of [-1, 1]) {
    const gable = new THREE.Mesh(gableGeo, plasterMat);
    gable.position.set(s * 2.12 - (s > 0 ? 0.12 : 0), upperRoofBaseY, 0);
    gable.castShadow = true;
    group.add(gable);

    // Circular gable vent window
    const vent = new THREE.Mesh(new THREE.CylinderGeometry(0.24, 0.24, 0.16, 12), latticeMat);
    vent.rotation.z = Math.PI * 0.5;
    vent.position.set(s * 2.13, upperRoofBaseY + 0.42, 0);
    group.add(vent);
  }

  // Upper Gabled Roof Slopes
  const upperRoofGeo = buildUpperGableRoof(upperHalfW, upperHalfD, upperHalfW, upperH);
  const upperRoof = new THREE.Mesh(upperRoofGeo, roofMat);
  upperRoof.position.y = upperRoofBaseY;
  upperRoof.castShadow = true;
  upperRoof.receiveShadow = true;
  group.add(upperRoof);

  // Main Roof Ridge (正脊) + Upturned End Finials (翘脊)
  const mainRidge = new THREE.Mesh(new THREE.BoxGeometry(upperHalfW * 2.02, 0.14, 0.18), ridgeMat);
  mainRidge.position.set(0, upperRoofBaseY + upperH + 0.03, 0);
  mainRidge.castShadow = true;
  group.add(mainRidge);

  for (const sx of [-1, 1]) {
    const finial = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.26, 0.2), ridgeMat);
    finial.position.set(sx * (upperHalfW + 0.05), upperRoofBaseY + upperH + 0.22, 0);
    finial.rotation.z = -sx * 0.35;
    finial.castShadow = true;
    group.add(finial);
  }

  // 4 Diagonal Lower Hip Ridges (垂脊) with upturned tips
  const hipCorners = [
    [-1, 1],
    [1, 1],
    [-1, -1],
    [1, -1],
  ];
  for (const [sx, sz] of hipCorners) {
    const start = new THREE.Vector3(sx * 2.15, roofBaseY + skirtH, sz * 1.32);
    const end = new THREE.Vector3(sx * 3.72, roofBaseY + 0.34, sz * 2.92);
    const dir = end.clone().sub(start);
    const len = dir.length();
    const hipRidge = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.11, len), ridgeMat);
    hipRidge.position.copy(start).addScaledVector(dir, 0.5);
    hipRidge.lookAt(end);
    hipRidge.castShadow = true;
    group.add(hipRidge);
  }

  // 7. Hanging Glowing Red-Orange Lanterns (檐下红灯笼)
  const lanternCoords = [
    [-3.12, roofBaseY - 0.08, frontZ + 0.44], // Front-left corner
    [-3.12, roofBaseY - 0.08, -0.75], // Left-side eave
    [3.12, roofBaseY - 0.08, frontZ + 0.44], // Front-right corner
  ];

  const lanternLights = [];
  const lanternMeshes = [];

  for (let i = 0; i < lanternCoords.length; i++) {
    const [lx, ly, lz] = lanternCoords[i];
    const lGroup = new THREE.Group();
    lGroup.position.set(lx, ly, lz);

    const cord = new THREE.Mesh(new THREE.CylinderGeometry(0.015, 0.015, 0.24, 4), woodMat);
    cord.position.y = 0.05;
    lGroup.add(cord);

    const body = new THREE.Mesh(new THREE.SphereGeometry(0.22, 10, 8), lanternMat);
    body.scale.set(0.92, 1.25, 0.92);
    body.position.y = -0.2;
    lGroup.add(body);

    const tassel = new THREE.Mesh(new THREE.CylinderGeometry(0.02, 0.03, 0.18, 5), lanternMat);
    tassel.position.y = -0.45;
    lGroup.add(tassel);

    const pLight = new THREE.PointLight(0xff7728, 3.6, 8.5, 1.7);
    pLight.position.set(0, -0.2, 0);
    lGroup.add(pLight);

    lanternLights.push(pLight);
    lanternMeshes.push(lGroup);
    group.add(lGroup);
  }

  return {
    group,
    lanternLights,
    lanternMeshes,
    interiorLight,
    emissiveMaterials: [latticeMat, lanternMat, signMat],
  };
}
