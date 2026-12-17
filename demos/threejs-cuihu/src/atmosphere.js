import * as THREE from 'three';

export function createAtmosphere(scene) {
  // 1. Sky Dome Gradient Backdrop (misty mountain sky)
  const skyGeo = new THREE.PlaneGeometry(110, 48);
  const skyMat = new THREE.ShaderMaterial({
    uniforms: {
      uDayMix: { value: 1.0 },
    },
    depthWrite: false,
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
        vec3 dayTop = vec3(0.46, 0.58, 0.57);
        vec3 dayBot = vec3(0.84, 0.87, 0.80);
        vec3 duskTop = vec3(0.08, 0.11, 0.18);
        vec3 duskBot = vec3(0.38, 0.25, 0.20);
        vec3 top = mix(duskTop, dayTop, uDayMix);
        vec3 bot = mix(duskBot, dayBot, uDayMix);
        vec3 col = mix(bot, top, smoothstep(0.0, 0.85, vUv.y));
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
  const skyBackdrop = new THREE.Mesh(skyGeo, skyMat);
  skyBackdrop.position.set(0, 14, -44);
  scene.add(skyBackdrop);

  // 2. Diagonal Upper-Left Tyndall God-Ray Light Shafts (丁达尔光束)
  const godRayGroup = new THREE.Group();
  scene.add(godRayGroup);

  const godRayMat = new THREE.ShaderMaterial({
    uniforms: {
      uTime: { value: 0 },
      uIntensity: { value: 1.0 },
      uColor: { value: new THREE.Color(0xffe19c) },
    },
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    side: THREE.DoubleSide,
    vertexShader: /* glsl */ `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uTime;
      uniform float uIntensity;
      uniform vec3 uColor;
      varying vec2 vUv;

      void main() {
        // Horizontal cross-beam soft falloff + multi-streak ray modulation
        float horiz = sin(vUv.x * 3.14159265);
        horiz = pow(max(horiz, 0.0), 1.65);

        float streaks = 0.62
          + 0.22 * sin(vUv.x * 18.0 + uTime * 0.35)
          + 0.16 * sin(vUv.x * 31.0 - uTime * 0.22);

        // Fade smoothly from upper-left source down toward the bridge & island
        float vertFade = smoothstep(0.0, 0.32, vUv.y) * smoothstep(1.0, 0.14, vUv.y);
        float alpha = horiz * streaks * vertFade * 0.25 * uIntensity;
        gl_FragColor = vec4(uColor, alpha);
      }
    `,
  });

  const rayConfigs = [
    { pos: [-7.2, 6.8, -3.5], rotZ: -0.68, rotY: 0.22, w: 6.2, h: 17.5 },
    { pos: [-4.6, 6.6, -1.2], rotZ: -0.66, rotY: 0.15, w: 4.8, h: 16.5 },
    { pos: [-2.0, 6.4, -2.5], rotZ: -0.64, rotY: 0.08, w: 4.2, h: 15.5 },
  ];
  for (const rc of rayConfigs) {
    const ray = new THREE.Mesh(new THREE.PlaneGeometry(rc.w, rc.h), godRayMat);
    ray.position.set(...rc.pos);
    ray.rotation.z = rc.rotZ;
    ray.rotation.y = rc.rotY;
    godRayGroup.add(ray);
  }

  // 3. Floating Golden Dust Motes & Fireflies (漂浮金色光尘/萤火粒子)
  const dustCount = 180;
  const dustPositions = new Float32Array(dustCount * 3);
  const dustSeeds = new Float32Array(dustCount);

  for (let i = 0; i < dustCount; i++) {
    dustPositions[i * 3] = -14 + Math.random() * 26;
    dustPositions[i * 3 + 1] = 0.4 + Math.random() * 7.5;
    dustPositions[i * 3 + 2] = -8 + Math.random() * 17;
    dustSeeds[i] = Math.random() * 100;
  }

  const dustGeo = new THREE.BufferGeometry();
  dustGeo.setAttribute('position', new THREE.BufferAttribute(dustPositions, 3));
  dustGeo.setAttribute('aSeed', new THREE.BufferAttribute(dustSeeds, 1));

  const dustMat = new THREE.ShaderMaterial({
    uniforms: {
      uTime: { value: 0 },
      uDayMix: { value: 1.0 },
    },
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    vertexShader: /* glsl */ `
      attribute float aSeed;
      uniform float uTime;
      varying float vAlpha;
      void main() {
        vec3 pos = position;
        pos.x += sin(uTime * 0.45 + aSeed) * 0.45;
        pos.y += mod(uTime * 0.18 + aSeed, 3.0) * 0.25 - 0.35;
        pos.z += cos(uTime * 0.38 + aSeed * 1.3) * 0.35;

        float twinkle = 0.45 + 0.55 * sin(uTime * 2.4 + aSeed * 3.1);
        vAlpha = twinkle;

        vec4 mvPosition = modelViewMatrix * vec4(pos, 1.0);
        gl_PointSize = (28.0 / -mvPosition.z) * (0.65 + 0.45 * twinkle);
        gl_Position = projectionMatrix * mvPosition;
      }
    `,
    fragmentShader: /* glsl */ `
      uniform float uDayMix;
      varying float vAlpha;
      void main() {
        vec2 c = gl_PointCoord - vec2(0.5);
        float d = length(c);
        if (d > 0.5) discard;
        float glow = pow(1.0 - d * 2.0, 2.0);
        vec3 dayCol = vec3(1.0, 0.90, 0.58);
        vec3 duskCol = vec3(0.95, 0.85, 0.36);
        vec3 col = mix(duskCol, dayCol, uDayMix);
        gl_FragColor = vec4(col, glow * vAlpha * mix(0.95, 0.68, uDayMix));
      }
    `,
  });

  const dustPoints = new THREE.Points(dustGeo, dustMat);
  scene.add(dustPoints);

  // 4. Low-Lying Lake Water Mist Wisps (湖面微雾)
  const mistMat = new THREE.ShaderMaterial({
    uniforms: {
      uTime: { value: 0 },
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
      uniform float uTime;
      uniform float uDayMix;
      varying vec2 vUv;
      void main() {
        vec2 c = vUv - vec2(0.5);
        float rad = length(c) * 2.0;
        float soft = pow(max(1.0 - rad, 0.0), 2.2);
        float wisp = 0.7 + 0.3 * sin(vUv.x * 8.0 + uTime * 0.6) * cos(vUv.y * 6.0 - uTime * 0.4);
        vec3 col = mix(vec3(0.45, 0.58, 0.62), vec3(0.84, 0.90, 0.86), uDayMix);
        gl_FragColor = vec4(col, soft * wisp * 0.14);
      }
    `,
  });

  const mistLocations = [
    [-6.2, 0.16, -2.5, 6.5, 4.5],
    [-1.2, 0.18, 4.4, 5.5, 3.2],
    [4.4, 0.18, 4.6, 6.0, 3.6],
    [8.2, 0.16, 1.5, 5.0, 3.4],
  ];
  for (const [mx, my, mz, mw, md] of mistLocations) {
    const mist = new THREE.Mesh(new THREE.PlaneGeometry(mw, md), mistMat);
    mist.rotation.x = -Math.PI * 0.5;
    mist.position.set(mx, my, mz);
    scene.add(mist);
  }

  function update(time, dayMix, bloomEnabled = true) {
    skyMat.uniforms.uDayMix.value = dayMix;
    godRayMat.uniforms.uTime.value = time;
    godRayMat.uniforms.uIntensity.value = (bloomEnabled ? 1.0 : 0.22) * THREE.MathUtils.lerp(0.28, 1.0, dayMix);
    dustMat.uniforms.uTime.value = time;
    dustMat.uniforms.uDayMix.value = dayMix;
    mistMat.uniforms.uTime.value = time;
    mistMat.uniforms.uDayMix.value = dayMix;
    godRayGroup.visible = bloomEnabled;
  }

  return { update };
}
