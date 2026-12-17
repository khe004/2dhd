import * as THREE from 'three';

const registeredTextures = [];
const registeredSet = new Set();
let currentNearest = true;

function registerTex(tex, isColor = true) {
  if (isColor !== null && isColor !== undefined) {
    tex.colorSpace = isColor ? THREE.SRGBColorSpace : THREE.NoColorSpace;
  }
  tex.magFilter = currentNearest ? THREE.NearestFilter : THREE.LinearFilter;
  tex.minFilter = currentNearest ? THREE.NearestFilter : THREE.LinearFilter;
  tex.generateMipmaps = false;
  tex.needsUpdate = true;
  if (!registeredSet.has(tex)) {
    registeredSet.add(tex);
    registeredTextures.push(tex);
  }
  return tex;
}

export function registerExternalTexture(tex, isColor = undefined) {
  return registerTex(tex, isColor);
}

export function setGlobalPixelFilter(nearest) {
  currentNearest = nearest;
  for (const tex of registeredTextures) {
    tex.magFilter = nearest ? THREE.NearestFilter : THREE.LinearFilter;
    tex.minFilter = nearest ? THREE.NearestFilter : THREE.LinearFilter;
    tex.needsUpdate = true;
  }
}

// Deterministic hash for pixel noise
function hash2(x, y, seed = 1337) {
  let n = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(seed, 1442695041);
  n = (n ^ (n >>> 13)) * 1274126177;
  return ((n ^ (n >>> 16)) >>> 0) / 4294967295;
}

function clamp(v, min, max) {
  return v < min ? min : v > max ? max : v;
}

function makeCanvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d', { willReadFrequently: true });
  ctx.imageSmoothingEnabled = false;
  return { c, ctx };
}

/**
 * Build Diffuse + Normal + Roughness DataTextures from a pixel callback
 * pixelFn(x, y, w, h) -> { r, g, b, a?, h, rough }
 */
function buildPBRSet(w, h, pixelFn, { repeatX = 1, repeatY = 1, normalStrength = 2.4, wrap = THREE.RepeatWrapping } = {}) {
  const colorData = new Uint8Array(w * h * 4);
  const heightData = new Float32Array(w * h);
  const roughData = new Uint8Array(w * h * 4);

  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const idx = y * w + x;
      const p = pixelFn(x, y, w, h);
      const i4 = idx * 4;
      colorData[i4] = clamp(Math.round(p.r), 0, 255);
      colorData[i4 + 1] = clamp(Math.round(p.g), 0, 255);
      colorData[i4 + 2] = clamp(Math.round(p.b), 0, 255);
      colorData[i4 + 3] = p.a !== undefined ? clamp(Math.round(p.a), 0, 255) : 255;

      heightData[idx] = p.h !== undefined ? p.h : 0.5;
      const rg = clamp(Math.round((p.rough !== undefined ? p.rough : 0.75) * 255), 0, 255);
      roughData[i4] = rg;
      roughData[i4 + 1] = rg;
      roughData[i4 + 2] = rg;
      roughData[i4 + 3] = 255;
    }
  }

  // Sobel-style height -> normal map
  const normalData = new Uint8Array(w * h * 4);
  const sampleH = (x, y) => {
    const wx = ((x % w) + w) % w;
    const wy = ((y % h) + h) % h;
    return heightData[wy * w + wx];
  };

  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const tl = sampleH(x - 1, y - 1);
      const t = sampleH(x, y - 1);
      const tr = sampleH(x + 1, y - 1);
      const l = sampleH(x - 1, y);
      const r = sampleH(x + 1, y);
      const bl = sampleH(x - 1, y + 1);
      const b = sampleH(x, y + 1);
      const br = sampleH(x + 1, y + 1);

      const dx = (tr + 2 * r + br - (tl + 2 * l + bl)) * normalStrength;
      const dy = (bl + 2 * b + br - (tl + 2 * t + tr)) * normalStrength;
      let nx = -dx;
      let ny = -dy;
      let nz = 1.0;
      const len = Math.hypot(nx, ny, nz) || 1;
      nx /= len;
      ny /= len;
      nz /= len;

      const i4 = (y * w + x) * 4;
      normalData[i4] = clamp(Math.round((nx * 0.5 + 0.5) * 255), 0, 255);
      normalData[i4 + 1] = clamp(Math.round((ny * 0.5 + 0.5) * 255), 0, 255);
      normalData[i4 + 2] = clamp(Math.round((nz * 0.5 + 0.5) * 255), 0, 255);
      normalData[i4 + 3] = 255;
    }
  }

  const configure = (tex, isColor) => {
    tex.wrapS = wrap;
    tex.wrapT = wrap;
    tex.repeat.set(repeatX, repeatY);
    return registerTex(tex, isColor);
  };

  const map = configure(new THREE.DataTexture(colorData, w, h, THREE.RGBAFormat), true);
  const normalMap = configure(new THREE.DataTexture(normalData, w, h, THREE.RGBAFormat), false);
  const roughnessMap = configure(new THREE.DataTexture(roughData, w, h, THREE.RGBAFormat), false);
  return { map, normalMap, roughnessMap };
}

function makeCanvasTex(canvas, { isColor = true, wrap = THREE.ClampToEdgeWrapping, repeatX = 1, repeatY = 1 } = {}) {
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = wrap;
  tex.wrapT = wrap;
  tex.repeat.set(repeatX, repeatY);
  return registerTex(tex, isColor);
}

export function createTextureLibrary() {
  // 1. Cobblestone / Flagstone Path (64x64)
  const cobble = buildPBRSet(64, 64, (x, y) => {
    // Organic Voronoi-like cell stones
    const cellSize = 16;
    const gx = Math.floor(x / cellSize);
    const gy = Math.floor(y / cellSize);
    let minD = 999;
    let secD = 999;
    let bestId = 0;

    for (let oy = -1; oy <= 1; oy++) {
      for (let ox = -1; ox <= 1; ox++) {
        const cx = ((gx + ox) % 4 + 4) % 4;
        const cy = ((gy + oy) % 4 + 4) % 4;
        const jx = (gx + ox) * cellSize + (0.25 + 0.5 * hash2(cx, cy, 11)) * cellSize;
        const jy = (gy + oy) * cellSize + (0.25 + 0.5 * hash2(cx, cy, 29)) * cellSize;
        const d = Math.hypot(x - jx, y - jy);
        if (d < minD) {
          secD = minD;
          minD = d;
          bestId = cx * 7 + cy * 13;
        } else if (d < secD) {
          secD = d;
        }
      }
    }

    const edge = secD - minD;
    const n = hash2(x, y, 71);
    const tone = hash2(bestId, 3, 91);
    if (edge < 1.8) {
      // Mortar / moss seam
      const moss = n > 0.62;
      return moss
        ? { r: 62 + n * 24, g: 82 + n * 26, b: 48, h: 0.12, rough: 0.94 }
        : { r: 58 + n * 16, g: 56 + n * 14, b: 50 + n * 12, h: 0.1, rough: 0.95 };
    }
    const bevel = clamp((edge - 1.8) / 2.2, 0, 1);
    const base = 118 + tone * 34 + (n - 0.5) * 18;
    const warm = (tone - 0.5) * 16;
    return {
      r: base + warm,
      g: base + warm * 0.5,
      b: base - warm * 0.4,
      h: 0.45 + bevel * 0.45 + (n - 0.5) * 0.08,
      rough: 0.72 + n * 0.16,
    };
  }, { normalStrength: 3.0 });

  // 2. Lush Mossy Grass (64x64)
  const grass = buildPBRSet(64, 64, (x, y) => {
    const n1 = hash2(x, y, 101);
    const n2 = hash2(Math.floor(x / 2), Math.floor(y / 2), 202);
    const tuft = hash2(Math.floor(x / 4), Math.floor(y / 4), 303);
    const blade = ((x * 3 + y * 5) % 7 === 0) && n1 > 0.42;
    let r = 56 + n2 * 24 + tuft * 18;
    let g = 104 + n2 * 30 + tuft * 22;
    let b = 44 + n2 * 12;
    if (blade) {
      r += 24;
      g += 32;
      b += 8;
    }
    // Tiny occasional wildflower pixel
    if (n1 > 0.992) {
      r = 235;
      g = 224;
      b = 148;
    }
    return {
      r,
      g,
      b,
      h: 0.4 + (blade ? 0.35 : n1 * 0.25),
      rough: 0.88 + n1 * 0.1,
    };
  }, { normalStrength: 2.0 });

  // 3. Weathered Ashlar Stone (bridge & steps, 64x64)
  const stoneArch = buildPBRSet(64, 64, (x, y) => {
    const row = Math.floor(y / 16);
    const offset = (row % 2) * 16;
    const bx = (x + offset) % 32;
    const by = y % 16;
    const mortar = bx < 2 || by < 2;
    const n = hash2(x, y, 401);
    const blockTone = hash2(Math.floor((x + offset) / 32), row, 409);
    if (mortar) {
      return { r: 64, g: 66, b: 60, h: 0.12, rough: 0.95 };
    }
    const base = 132 + blockTone * 28 + (n - 0.5) * 16;
    const damp = y > 48 ? 0.86 : 1.0;
    return {
      r: base * damp,
      g: (base + 3) * damp,
      b: (base - 4) * damp,
      h: 0.65 + (n - 0.5) * 0.14,
      rough: 0.78 + n * 0.14,
    };
  }, { normalStrength: 2.8 });

  // 4. Stratified Cliff Rock (64x64)
  const cliffRock = buildPBRSet(64, 64, (x, y) => {
    const strata = Math.sin(y * 0.28 + Math.sin(x * 0.15) * 1.4) * 0.5 + 0.5;
    const crack = (x + Math.floor(y * 0.4)) % 19 === 0 && hash2(x, y, 511) > 0.35;
    const n = hash2(x, y, 523);
    const moss = y < 14 && n > 0.35;
    if (moss) {
      return { r: 58 + n * 20, g: 92 + n * 24, b: 48, h: 0.72, rough: 0.9 };
    }
    if (crack) {
      return { r: 42, g: 46, b: 44, h: 0.15, rough: 0.96 };
    }
    const v = 78 + strata * 34 + (n - 0.5) * 20;
    return {
      r: v * 0.96,
      g: v * 1.0,
      b: v * 0.95,
      h: 0.4 + strata * 0.45 + n * 0.12,
      rough: 0.85 + n * 0.12,
    };
  }, { normalStrength: 3.2 });

  // 5. Dark Timber / Pillars / Boat (64x64)
  const woodDark = buildPBRSet(64, 64, (x, y) => {
    const plank = Math.floor(x / 16);
    const seam = x % 16 === 0;
    const grain = Math.sin(y * 0.45 + plank * 3.1 + hash2(x, 1, 601) * 1.2) * 0.5 + 0.5;
    const n = hash2(x, y, 613);
    if (seam) {
      return { r: 34, g: 22, b: 15, h: 0.18, rough: 0.92 };
    }
    const tone = 0.85 + hash2(plank, 2, 619) * 0.28;
    return {
      r: (86 + grain * 24 + n * 10) * tone,
      g: (52 + grain * 15 + n * 7) * tone,
      b: (33 + grain * 10 + n * 5) * tone,
      h: 0.5 + grain * 0.28,
      rough: 0.74 + n * 0.15,
    };
  }, { normalStrength: 2.2 });

  // 6. Warm Weathered Deck Planks (64x64)
  const woodDeck = buildPBRSet(64, 64, (x, y) => {
    const plank = Math.floor(y / 12);
    const seam = y % 12 === 0 || (x + plank * 23) % 48 === 0;
    const grain = Math.sin(x * 0.35 + plank * 2.7 + hash2(1, y, 701) * 1.5) * 0.5 + 0.5;
    const n = hash2(x, y, 709);
    if (seam) {
      return { r: 42, g: 29, b: 19, h: 0.15, rough: 0.93 };
    }
    const tone = 0.88 + hash2(plank, 5, 719) * 0.24;
    return {
      r: (122 + grain * 24 + n * 10) * tone,
      g: (84 + grain * 17 + n * 8) * tone,
      b: (51 + grain * 11 + n * 6) * tone,
      h: 0.55 + grain * 0.25,
      rough: 0.72 + n * 0.15,
    };
  }, { normalStrength: 2.3 });

  // 7. Curved Qing Roof Tiles (青瓦 64x64)
  const roofTile = buildPBRSet(64, 64, (x, y) => {
    const col = x % 8;
    const row = y % 12;
    const arc = Math.sin((col / 8) * Math.PI); // cylindrical ridge profile
    const step = 1.0 - row / 12;
    const n = hash2(x, y, 809);
    const overlapShadow = row === 0 || row === 11 ? 0.62 : 1.0;
    const ridgeHighlight = col === 3 || col === 4 ? 1.15 : 0.92;
    const baseR = 54;
    const baseG = 63;
    const baseB = 72;
    return {
      r: (baseR + arc * 32 + n * 8) * overlapShadow * ridgeHighlight,
      g: (baseG + arc * 36 + n * 8) * overlapShadow * ridgeHighlight,
      b: (baseB + arc * 42 + n * 10) * overlapShadow * ridgeHighlight,
      h: 0.25 + arc * 0.55 + step * 0.2,
      rough: 0.42 + (1 - arc) * 0.24 + n * 0.1,
    };
  }, { normalStrength: 3.4 });

  // 8. Cream Plaster Wall (64x64)
  const plasterWall = buildPBRSet(64, 64, (x, y) => {
    const n = hash2(x, y, 907);
    const smudge = hash2(Math.floor(x / 4), Math.floor(y / 4), 911);
    const base = 212 + smudge * 16 + (n - 0.5) * 12;
    return {
      r: base,
      g: base - 8,
      b: base - 24,
      h: 0.5 + n * 0.12,
      rough: 0.88 + n * 0.08,
    };
  }, { normalStrength: 1.2 });

  // 9. Warm Glowing Lattice Window (64x64 diffuse + emissive)
  const latticeWin = buildPBRSet(64, 64, (x, y) => {
    const border = x < 4 || x >= 60 || y < 4 || y >= 60;
    const mullionV = x % 15 === 0 || x % 15 === 1;
    const mullionH = y % 15 === 0 || y % 15 === 1;
    const innerDiamond = Math.abs((x % 15) - 7) + Math.abs((y % 15) - 7) === 6;
    const isWood = border || mullionV || mullionH || innerDiamond;
    const n = hash2(x, y, 1009);
    if (isWood) {
      return { r: 78 + n * 12, g: 46 + n * 8, b: 28, h: 0.82, rough: 0.72 };
    }
    // Warm sunlit glowing rice paper
    const glow = 1.0 - Math.hypot(x - 32, y - 32) / 56;
    return {
      r: 252,
      g: 196 + glow * 34,
      b: 108 + glow * 30,
      h: 0.3,
      rough: 0.55,
    };
  }, { normalStrength: 2.2, wrap: THREE.ClampToEdgeWrapping });

  const { c: winEmissiveC, ctx: winEmissiveCtx } = makeCanvas(64, 64);
  for (let y = 0; y < 64; y++) {
    for (let x = 0; x < 64; x++) {
      const border = x < 4 || x >= 60 || y < 4 || y >= 60;
      const mullionV = x % 15 === 0 || x % 15 === 1;
      const mullionH = y % 15 === 0 || y % 15 === 1;
      const innerDiamond = Math.abs((x % 15) - 7) + Math.abs((y % 15) - 7) === 6;
      if (border || mullionV || mullionH || innerDiamond) {
        winEmissiveCtx.fillStyle = '#000000';
      } else {
        const glow = 1.0 - Math.hypot(x - 32, y - 32) / 54;
        const g = Math.round(165 + glow * 55);
        const b = Math.round(62 + glow * 45);
        winEmissiveCtx.fillStyle = `rgb(255,${g},${b})`;
      }
      winEmissiveCtx.fillRect(x, y, 1, 1);
    }
  }
  const latticeEmissive = makeCanvasTex(winEmissiveC);

  // 10. 「翠湖小筑」Signboard (160x44 crisp pixel plaque)
  const { c: signC, ctx: signCtx } = makeCanvas(160, 44);
  const { c: signEmC, ctx: signEmCtx } = makeCanvas(160, 44);
  // Dark lacquered wood background
  signCtx.fillStyle = '#241610';
  signCtx.fillRect(0, 0, 160, 44);
  // Gold pixel frame
  signCtx.fillStyle = '#d4a64a';
  signCtx.fillRect(2, 2, 156, 2);
  signCtx.fillRect(2, 40, 156, 2);
  signCtx.fillRect(2, 2, 2, 40);
  signCtx.fillRect(156, 2, 2, 40);
  signCtx.fillStyle = '#4a2b1a';
  signCtx.fillRect(5, 5, 150, 34);
  signCtx.fillStyle = '#1b110c';
  signCtx.fillRect(6, 6, 148, 32);

  // Render crisp quantized pixel calligraphy for 「翠湖小筑」
  const { c: textMaskC, ctx: textMaskCtx } = makeCanvas(160, 44);
  textMaskCtx.fillStyle = '#000';
  textMaskCtx.fillRect(0, 0, 160, 44);
  textMaskCtx.fillStyle = '#fff';
  textMaskCtx.font = 'bold 26px "Songti SC", "STSong", "Noto Serif SC", "PingFang SC", serif';
  textMaskCtx.textAlign = 'center';
  textMaskCtx.textBaseline = 'middle';
  textMaskCtx.fillText('翠湖小筑', 80, 23);

  const maskPixels = textMaskCtx.getImageData(0, 0, 160, 44).data;
  signEmCtx.fillStyle = '#000';
  signEmCtx.fillRect(0, 0, 160, 44);
  for (let y = 0; y < 44; y++) {
    for (let x = 0; x < 160; x++) {
      const v = maskPixels[(y * 160 + x) * 4];
      if (v > 95) {
        // Drop shadow 1px down-right
        signCtx.fillStyle = '#120804';
        signCtx.fillRect(x + 1, y + 1, 1, 1);
      }
    }
  }
  for (let y = 0; y < 44; y++) {
    for (let x = 0; x < 160; x++) {
      const v = maskPixels[(y * 160 + x) * 4];
      if (v > 95) {
        const hi = y < 20 ? '#ffe794' : '#e6b850';
        signCtx.fillStyle = hi;
        signCtx.fillRect(x, y, 1, 1);
        signEmCtx.fillStyle = '#b88226';
        signEmCtx.fillRect(x, y, 1, 1);
      }
    }
  }
  const signboard = {
    map: makeCanvasTex(signC),
    emissiveMap: makeCanvasTex(signEmC),
  };

  // 11. Ribbed Red-Orange Paper Lantern (64x64)
  const lantern = buildPBRSet(64, 64, (x, y) => {
    const cap = y < 7 || y >= 57;
    if (cap) return { r: 44, g: 24, b: 14, h: 0.7, rough: 0.7 };
    const rib = y % 7 === 0;
    const centerGlow = 1.0 - Math.abs(y - 32) / 28;
    if (rib) return { r: 165, g: 48, b: 18, h: 0.4, rough: 0.65 };
    return {
      r: 255,
      g: 105 + centerGlow * 85,
      b: 28 + centerGlow * 45,
      h: 0.65,
      rough: 0.5,
    };
  }, { normalStrength: 2.0, wrap: THREE.ClampToEdgeWrapping });

  // 12. Bamboo Stalk (32x64)
  const bambooStalk = buildPBRSet(32, 64, (x, y) => {
    const node = y % 20 <= 1;
    const shade = Math.sin((x / 32) * Math.PI);
    const n = hash2(x, y, 1201);
    if (node) {
      return {
        r: 145 * (0.65 + shade * 0.45),
        g: 175 * (0.65 + shade * 0.45),
        b: 88 * (0.65 + shade * 0.45),
        h: 0.85,
        rough: 0.5,
      };
    }
    return {
      r: (56 + shade * 38 + n * 8),
      g: (116 + shade * 48 + n * 10),
      b: (48 + shade * 20 + n * 6),
      h: 0.45 + shade * 0.3,
      rough: 0.48 + n * 0.12,
    };
  }, { normalStrength: 2.0 });

  // 13. Bamboo Leaf Cluster (64x64 alpha cutout)
  const { c: bLeafC, ctx: bLeafCtx } = makeCanvas(64, 64);
  const drawLeafBlade = (ctx, x0, y0, ang, len, wid, col) => {
    ctx.fillStyle = col;
    for (let t = 0; t <= len; t += 0.7) {
      const u = t / len;
      const w = Math.sin(u * Math.PI) * wid;
      const cx = x0 + Math.cos(ang) * t;
      const cy = y0 + Math.sin(ang) * t + u * u * 3.5;
      for (let s = -w; s <= w; s += 0.8) {
        const px = Math.round(cx - Math.sin(ang) * s);
        const py = Math.round(cy + Math.cos(ang) * s);
        if (px >= 0 && px < 64 && py >= 0 && py < 64) {
          ctx.fillRect(px, py, 1, 1);
        }
      }
    }
  };
  const leafColors = ['#2d6332', '#3f833e', '#5ca647', '#7ac154'];
  for (let i = 0; i < 18; i++) {
    const cx = 14 + hash2(i, 1, 1301) * 36;
    const cy = 12 + hash2(i, 2, 1301) * 28;
    const ang = (hash2(i, 3, 1301) - 0.5) * 2.4 + Math.PI * 0.45;
    const len = 14 + hash2(i, 4, 1301) * 14;
    const col = leafColors[i % leafColors.length];
    drawLeafBlade(bLeafCtx, cx, cy, ang, len, 2.3, col);
  }
  const bambooLeaf = makeCanvasTex(bLeafC);

  // 14. Drooping Weeping Willow Fronds (64x96 alpha cutout)
  const { c: wFrondC, ctx: wFrondCtx } = makeCanvas(64, 96);
  for (let strand = 0; strand < 14; strand++) {
    const sx = 6 + strand * 4 + (hash2(strand, 1, 1409) - 0.5) * 2;
    const len = 52 + hash2(strand, 2, 1409) * 40;
    const sway = (hash2(strand, 3, 1409) - 0.5) * 8;
    for (let y = 2; y < len && y < 95; y++) {
      const u = y / len;
      const px = Math.round(sx + Math.sin(u * Math.PI) * sway);
      // Twig pixel
      wFrondCtx.fillStyle = u < 0.35 ? '#355f2e' : '#5b8f38';
      wFrondCtx.fillRect(px, y, 1, 1);
      // Alternating tiny willow leaves along the strand
      if (y % 3 === 0) {
        const side = (y + strand) % 2 === 0 ? 1 : -1;
        wFrondCtx.fillStyle = u > 0.65 ? '#86be4f' : u > 0.3 ? '#629d3f' : '#3d7434';
        wFrondCtx.fillRect(px + side, y, 1, 2);
        wFrondCtx.fillRect(px + side * 2, y + 1, 1, 2);
      }
    }
  }
  const willowFrond = makeCanvasTex(wFrondC);

  // 15. Lotus Pad (64x64 notched round pad with crisp veins)
  const { c: lPadC, ctx: lPadCtx } = makeCanvas(64, 64);
  for (let y = 0; y < 64; y++) {
    for (let x = 0; x < 64; x++) {
      const dx = x - 32;
      const dy = y - 32;
      const r = Math.hypot(dx, dy);
      const ang = Math.atan2(dy, dx);
      if (r < 27 && !(ang > 0.14 && ang < 0.62)) {
        const n = hash2(x, y, 1501);
        const rim = r > 24.8;
        const vein = Math.abs(Math.sin(ang * 8)) > 0.965 && r > 4;
        const center = r < 4;
        lPadCtx.fillStyle = rim
          ? '#376f34'
          : center
            ? '#9cd06b'
            : vein
              ? '#88c159'
              : n > 0.5
                ? '#5ca046'
                : '#4d8a3c';
        lPadCtx.fillRect(x, y, 1, 1);
      }
    }
  }
  const lotusPad = makeCanvasTex(lPadC);

  // 16. Blooming Pink Lotus Flower (48x48)
  const { c: lFlowerC, ctx: lFlowerCtx } = makeCanvas(48, 48);
  const drawPetal = (ctx, cx, cy, ang, rx, ry, col) => {
    for (let py = -ry; py <= ry; py += 0.5) {
      for (let px = -rx; px <= rx; px += 0.5) {
        if ((px * px) / (rx * rx) + (py * py) / (ry * ry) <= 1) {
          const x = Math.round(cx + px * Math.cos(ang) - py * Math.sin(ang));
          const y = Math.round(cy + px * Math.sin(ang) + py * Math.cos(ang));
          if (x >= 0 && x < 48 && y >= 0 && y < 48) {
            ctx.fillStyle = col;
            ctx.fillRect(x, y, 1, 1);
          }
        }
      }
    }
  };
  // Stem hint
  lFlowerCtx.fillStyle = '#3b6f36';
  lFlowerCtx.fillRect(23, 33, 2, 13);
  // Outer & inner layered petals
  drawPetal(lFlowerCtx, 24, 22, -0.58, 5, 11.5, '#d46386');
  drawPetal(lFlowerCtx, 24, 22, 0.58, 5, 11.5, '#d46386');
  drawPetal(lFlowerCtx, 24, 20, 0, 5.2, 12.5, '#e882a2');
  drawPetal(lFlowerCtx, 15, 25, -0.95, 4.4, 10, '#f2a1ba');
  drawPetal(lFlowerCtx, 33, 25, 0.95, 4.4, 10, '#f2a1ba');
  drawPetal(lFlowerCtx, 19, 27, -0.36, 4.2, 9.5, '#fac6d6');
  drawPetal(lFlowerCtx, 29, 27, 0.36, 4.2, 9.5, '#fac6d6');
  drawPetal(lFlowerCtx, 24, 28, 0, 4.4, 8.8, '#ffe6ee');
  lFlowerCtx.fillStyle = '#f5cc4c';
  lFlowerCtx.fillRect(22, 20, 4, 3);
  const lotusFlower = makeCanvasTex(lFlowerC);

  // 16b. Pink Lotus Bud (32x40)
  const { c: lBudC, ctx: lBudCtx } = makeCanvas(32, 40);
  lBudCtx.fillStyle = '#3b6f36';
  lBudCtx.fillRect(15, 22, 2, 17);
  drawPetal(lBudCtx, 16, 16, -0.18, 3.2, 7.5, '#d66789');
  drawPetal(lBudCtx, 16, 16, 0.18, 3.2, 7.5, '#e88aa6');
  drawPetal(lBudCtx, 16, 15, 0, 2.8, 8.2, '#f9bfd0');
  lBudCtx.fillStyle = '#ffe5ee';
  lBudCtx.fillRect(15, 9, 2, 3);
  const lotusBud = makeCanvasTex(lBudC);

  // 17. Shrub / Bush Foliage Card (64x64)
  const { c: bushC, ctx: bushCtx } = makeCanvas(64, 64);
  for (let y = 0; y < 64; y++) {
    for (let x = 0; x < 64; x++) {
      const dx = (x - 32) / 26;
      const dy = (y - 36) / 22;
      const dist = Math.hypot(dx, dy) + (hash2(Math.floor(x / 3), Math.floor(y / 3), 1701) - 0.5) * 0.42;
      if (dist < 0.96) {
        const n = hash2(x, y, 1709);
        const top = 1.0 - y / 64;
        const c =
          top > 0.58 && n > 0.35
            ? '#5c9142'
            : top > 0.35
              ? '#3b6a32'
              : '#1f3e21';
        bushCtx.fillStyle = c;
        bushCtx.fillRect(x, y, 1, 1);
      }
    }
  }
  const bushFoliage = makeCanvasTex(bushC);

  // 18. Waterfall Cascade (64x128 tileable)
  const { c: wfC, ctx: wfCtx } = makeCanvas(64, 128);
  for (let y = 0; y < 128; y++) {
    for (let x = 0; x < 64; x++) {
      const edgeFade = Math.sin((x / 64) * Math.PI);
      const streak = hash2(Math.floor(x / 2), Math.floor(y / 6), 1801);
      const foam = hash2(x, y, 1811);
      const alpha = clamp(edgeFade * (0.55 + streak * 0.45), 0, 1);
      if (alpha > 0.12) {
        const bright = streak > 0.58 || foam > 0.78;
        wfCtx.fillStyle = bright
          ? `rgba(235, 248, 246, ${alpha.toFixed(2)})`
          : `rgba(128, 198, 192, ${(alpha * 0.85).toFixed(2)})`;
        wfCtx.fillRect(x, y, 1, 1);
      }
    }
  }
  const waterfall = makeCanvasTex(wfC, { wrap: THREE.RepeatWrapping });

  // 19. Distant Ink-Wash Mountain Silhouette (256x96)
  const { c: mtnC, ctx: mtnCtx } = makeCanvas(256, 96);
  for (let x = 0; x < 256; x++) {
    const u = x / 256;
    const h =
      28 +
      Math.sin(u * Math.PI * 3.2 + 0.4) * 18 +
      Math.sin(u * Math.PI * 7.5 + 1.1) * 9 +
      Math.cos(u * Math.PI * 15) * 4;
    const topY = Math.round(96 - h);
    for (let y = topY; y < 96; y++) {
      const fade = (y - topY) / Math.max(1, 96 - topY);
      const mist = clamp(fade * 0.85, 0, 1);
      const r = Math.round(98 + mist * 88);
      const g = Math.round(126 + mist * 72);
      const b = Math.round(122 + mist * 70);
      const a = clamp(1.0 - mist * 0.72, 0.18, 0.92);
      mtnCtx.fillStyle = `rgba(${r},${g},${b},${a.toFixed(2)})`;
      mtnCtx.fillRect(x, y, 1, 1);
    }
  }
  const inkMountain = makeCanvasTex(mtnC);

  // 20. White-Robed Wuxia Swordsman 4x4 Spritesheet (128x192 => 32x48 refined pixel art)
  // Rows: 0=Down, 1=Up, 2=Left, 3=Right
  // Cols: 0=Idle, 1=StepA, 2=IdleB, 3=StepB
  const { c: charC, ctx: charCtx } = makeCanvas(128, 192);
  const drawCharFrame = (col, row) => {
    const ox = col * 32;
    const oy = row * 48;
    const stride = col === 1 ? 1 : col === 3 ? -1 : 0;
    const bob = col === 1 || col === 3 ? -1 : 0;

    const p = (x, y, color) => {
      if (x < 0 || x >= 32 || y < 0 || y >= 48) return;
      charCtx.fillStyle = color;
      charCtx.fillRect(ox + x, oy + y, 1, 1);
    };
    const span = (x, y, w, color) => {
      for (let i = 0; i < w; i++) p(x + i, y, color);
    };

    const OL = '#261f1a';
    const HAIR = '#2c231f';
    const HAIR_HI = '#4e3f38';
    const SKIN = '#f1c9a5';
    const SKIN_SH = '#d2a179';
    const ROBE = '#f3ede0';
    const ROBE_HI = '#fcfaf2';
    const ROBE_SH = '#cbc0ab';
    const ROBE_DEEP = '#a39783';
    const SASH = '#2f4552';
    const SASH_HI = '#476678';
    const GOLD = '#d7aa4e';
    const BOOT = '#2b2522';
    const SCAB = '#3b2e28';
    const SCAB_HI = '#5b473e';

    const y0 = 3 + bob;

    // 1. Diagonal Longsword slung across back (behind body for Front/Sides, across back for Up)
    if (row === 0) {
      // Sword hilt over left shoulder + lower scabbard tip bottom-right
      for (let i = 0; i < 6; i++) {
        p(9 - Math.floor(i * 0.45), y0 + 11 - i, OL);
        p(10 - Math.floor(i * 0.45), y0 + 11 - i, SCAB_HI);
      }
      p(7, y0 + 5, GOLD);
      p(8, y0 + 5, GOLD);
      p(6, y0 + 4, '#f2d072');
      for (let i = 0; i < 8; i++) {
        p(20 + Math.floor(i * 0.45), y0 + 27 + i, OL);
        p(21 + Math.floor(i * 0.45), y0 + 27 + i, SCAB);
      }
      p(24, y0 + 35, GOLD);
    } else if (row === 2) {
      for (let i = 0; i < 20; i++) {
        p(18 + Math.floor(i * 0.4), y0 + 10 + i, OL);
        p(19 + Math.floor(i * 0.4), y0 + 10 + i, SCAB_HI);
      }
      p(17, y0 + 8, GOLD);
      p(16, y0 + 7, '#f2d072');
    } else if (row === 3) {
      for (let i = 0; i < 20; i++) {
        p(13 - Math.floor(i * 0.4), y0 + 10 + i, OL);
        p(12 - Math.floor(i * 0.4), y0 + 10 + i, SCAB_HI);
      }
      p(14, y0 + 8, GOLD);
      p(15, y0 + 7, '#f2d072');
    }

    // 2. Boots / Feet (tapered organic stance)
    const lFootY = y0 + 36 + (stride > 0 ? -1 : 0);
    const rFootY = y0 + 36 + (stride < 0 ? -1 : 0);
    if (row === 0 || row === 1) {
      span(11, lFootY, 4, OL);
      span(12, lFootY + 1, 2, BOOT);
      span(11, lFootY + 2, 4, OL);
      span(12, lFootY + 3, 3, BOOT);
      span(11, lFootY + 4, 4, OL);

      span(17, rFootY, 4, OL);
      span(18, rFootY + 1, 2, BOOT);
      span(17, rFootY + 2, 4, OL);
      span(17, rFootY + 3, 3, BOOT);
      span(17, rFootY + 4, 4, OL);
    } else {
      const f = stride * 2;
      span(13 + f, y0 + 37, 4, OL);
      span(14 + f, y0 + 38, 2, BOOT);
      span(13 + f, y0 + 39, 4, OL);
      span(15 - f, y0 + 37, 4, OL);
      span(16 - f, y0 + 38, 2, BOOT);
      span(15 - f, y0 + 39, 4, OL);
    }

    // 3. Flowing Layered Lower Robe Skirt (飘逸下摆 - curved flare)
    for (let dy = 0; dy < 12; dy++) {
      const flare = Math.floor(dy / 4); // widens gracefully toward hem
      const w = (row === 2 || row === 3 ? 8 : 10) + flare * 2;
      const sx = 16 - Math.floor(w / 2);
      p(sx - 1, y0 + 25 + dy, OL);
      p(sx + w, y0 + 25 + dy, OL);
      for (let ix = 0; ix < w; ix++) {
        let c = ROBE;
        if (ix === 0 || ix === w - 1) c = ROBE_SH;
        else if (ix === 1 && row !== 1) c = ROBE_HI;
        else if (dy > 9) c = ROBE_SH;
        if (row === 0 && ix === Math.floor(w / 2)) c = ROBE_DEEP; // center split fold
        p(sx + ix, y0 + 25 + dy, c);
      }
      if (dy === 11) span(sx, y0 + 25 + dy + 1, w, OL);
    }

    // 4. Dark Indigo Waist Sash + Jade Tassel (腰带玉佩)
    const sashW = row === 2 || row === 3 ? 9 : 11;
    const sashX = 16 - Math.floor(sashW / 2);
    span(sashX - 1, y0 + 22, sashW + 2, OL);
    span(sashX, y0 + 23, sashW, SASH);
    span(sashX + 1, y0 + 22, sashW - 2, SASH_HI);
    span(sashX, y0 + 24, sashW, SASH);
    p(15, y0 + 23, GOLD);
    p(16, y0 + 24, '#7ac6b4'); // jade pendant
    p(16, y0 + 25, SASH);
    p(16, y0 + 26, SASH);

    // 5. Upper Torso & Flowing Wide Sleeves
    if (row === 0 || row === 1) {
      const aL = stride;
      const aR = -stride;
      // Left Sleeve
      for (let dy = 0; dy < 9; dy++) {
        p(8, y0 + 14 + dy + aL, OL);
        p(9, y0 + 14 + dy + aL, dy < 6 ? ROBE : ROBE_SH);
        p(10, y0 + 14 + dy + aL, ROBE_SH);
      }
      p(9, y0 + 22 + aL, SKIN);
      p(9, y0 + 23 + aL, OL);
      // Right Sleeve
      for (let dy = 0; dy < 9; dy++) {
        p(23, y0 + 14 + dy + aR, OL);
        p(22, y0 + 14 + dy + aR, dy < 6 ? ROBE : ROBE_SH);
        p(21, y0 + 14 + dy + aR, ROBE_SH);
      }
      p(22, y0 + 22 + aR, SKIN);
      p(22, y0 + 23 + aR, OL);

      // Torso with curved shoulders
      for (let dy = 0; dy < 9; dy++) {
        const w = dy === 0 ? 8 : 10;
        const sx = 16 - Math.floor(w / 2);
        p(sx - 1, y0 + 13 + dy, OL);
        p(sx + w, y0 + 13 + dy, OL);
        for (let ix = 0; ix < w; ix++) {
          let c = row === 1 ? ROBE_SH : ROBE;
          if (row === 0 && ix >= 3 && ix <= 5 && dy < 3) c = ROBE_HI;
          p(sx + ix, y0 + 13 + dy, c);
        }
      }
      if (row === 0) {
        // Crossed V-Collar (交领右衽)
        p(14, y0 + 13, SKIN);
        p(15, y0 + 13, SKIN);
        p(16, y0 + 13, SKIN_SH);
        p(13, y0 + 14, SASH_HI);
        p(14, y0 + 15, SASH_HI);
        p(15, y0 + 16, SASH_HI);
        p(16, y0 + 17, SASH_HI);
        p(17, y0 + 15, ROBE_SH);
        p(18, y0 + 14, SASH_HI);
      }
    } else {
      // Side profile torso + swinging wide sleeve
      for (let dy = 0; dy < 9; dy++) {
        const w = dy === 0 ? 7 : 9;
        const sx = 16 - Math.floor(w / 2);
        p(sx - 1, y0 + 13 + dy, OL);
        p(sx + w, y0 + 13 + dy, OL);
        for (let ix = 0; ix < w; ix++) {
          p(sx + ix, y0 + 13 + dy, ix < 2 ? ROBE_HI : ROBE);
        }
      }
      const armX = 14 + stride;
      for (let dy = 0; dy < 8; dy++) {
        p(armX, y0 + 15 + dy, OL);
        p(armX + 1, y0 + 15 + dy, ROBE_HI);
        p(armX + 2, y0 + 15 + dy, ROBE_SH);
        p(armX + 3, y0 + 15 + dy, OL);
      }
      p(armX + 1, y0 + 22, SKIN);
      p(armX + 2, y0 + 22, SKIN_SH);
    }

    // 6. Head, Hair Topknot (发冠发髻), Flowing Bangs & Face
    // Topknot crown + jade hairpin
    span(14, y0 - 1, 4, OL);
    p(13, y0, OL);
    span(14, y0, 4, HAIR);
    p(18, y0, OL);
    span(15, y0, 2, HAIR_HI);
    span(13, y0 + 1, 6, GOLD); // hair crown band
    p(12, y0 + 1, OL);
    p(19, y0 + 1, OL);

    // Flowing hair ribbon
    if (row === 1 || row === 2) {
      p(19, y0 + 2, SASH_HI);
      p(20, y0 + 3, SASH);
      p(21, y0 + 4, SASH);
    } else if (row === 3) {
      p(12, y0 + 2, SASH_HI);
      p(11, y0 + 3, SASH);
      p(10, y0 + 4, SASH);
    }

    // Rounded head silhouette (rows y0+2 .. y0+12)
    for (let dy = 0; dy < 11; dy++) {
      const w = dy === 0 || dy === 10 ? 6 : dy === 1 || dy === 9 ? 8 : 9;
      const sx = 16 - Math.floor(w / 2);
      p(sx - 1, y0 + 2 + dy, OL);
      p(sx + w, y0 + 2 + dy, OL);
      for (let ix = 0; ix < w; ix++) {
        let c = SKIN;
        if (dy <= 2) c = HAIR;
        else if (row === 1) c = HAIR;
        else if (row === 2 && ix >= w - 3) c = HAIR;
        else if (row === 3 && ix <= 2) c = HAIR;
        else if (dy >= 9) c = SKIN_SH;
        p(sx + ix, y0 + 2 + dy, c);
      }
    }

    // Facial details & side hair locks
    if (row === 0) {
      p(15, y0 + 3, HAIR_HI);
      p(16, y0 + 3, HAIR_HI);
      // Side locks framing face
      p(12, y0 + 5, HAIR);
      p(12, y0 + 6, HAIR);
      p(12, y0 + 7, HAIR);
      p(19, y0 + 5, HAIR);
      p(19, y0 + 6, HAIR);
      p(19, y0 + 7, HAIR);
      // Expressive pixel eyes
      p(13, y0 + 7, '#221a16');
      p(14, y0 + 7, '#3c2e26');
      p(17, y0 + 7, '#3c2e26');
      p(18, y0 + 7, '#221a16');
      p(15, y0 + 10, SKIN_SH);
      p(16, y0 + 10, SKIN_SH);
    } else if (row === 1) {
      // Diagonal sword scabbard over back hair/robe
      for (let i = 0; i < 24; i++) {
        const sx = 8 + Math.floor(i * 0.62);
        const sy = y0 + 8 + i;
        p(sx, sy, OL);
        p(sx + 1, sy, SCAB_HI);
      }
      p(7, y0 + 6, GOLD);
      p(6, y0 + 5, '#f2d072');
      span(14, y0 + 4, 4, HAIR_HI);
    } else if (row === 2) {
      p(13, y0 + 7, '#221a16');
      p(15, y0 + 5, HAIR);
      p(15, y0 + 6, HAIR);
    } else if (row === 3) {
      p(18, y0 + 7, '#221a16');
      p(16, y0 + 5, HAIR);
      p(16, y0 + 6, HAIR);
    }
  };

  for (let row = 0; row < 4; row++) {
    for (let col = 0; col < 4; col++) {
      drawCharFrame(col, row);
    }
  }
  const swordsmanTex = makeCanvasTex(charC);

  return {
    cobble,
    grass,
    stoneArch,
    cliffRock,
    woodDark,
    woodDeck,
    roofTile,
    plasterWall,
    latticeWin,
    latticeEmissive,
    signboard,
    lantern,
    bambooStalk,
    bambooLeaf,
    willowFrond,
    lotusPad,
    lotusFlower,
    lotusBud,
    bushFoliage,
    waterfall,
    inkMountain,
    swordsmanTex,
  };
}
