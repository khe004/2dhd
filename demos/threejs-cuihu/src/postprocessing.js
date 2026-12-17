import * as THREE from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';

const TiltShiftVignetteShader = {
  uniforms: {
    tDiffuse: { value: null },
    uResolution: { value: new THREE.Vector2(1280, 720) },
    uFocusY: { value: 0.49 },
    uFocusBand: { value: 0.16 },
    uBlurAmount: { value: 4.6 },
    uDofEnabled: { value: 1.0 },
    uVignette: { value: 0.34 },
  },
  vertexShader: /* glsl */ `
    varying vec2 vUv;
    void main() {
      vUv = uv;
      gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
    }
  `,
  fragmentShader: /* glsl */ `
    uniform sampler2D tDiffuse;
    uniform vec2 uResolution;
    uniform float uFocusY;
    uniform float uFocusBand;
    uniform float uBlurAmount;
    uniform float uDofEnabled;
    uniform float uVignette;
    varying vec2 vUv;

    void main() {
      vec2 texel = 1.0 / uResolution;
      float distFromBand = max(0.0, abs(vUv.y - uFocusY) - uFocusBand);
      float coc = smoothstep(0.0, 0.38, distFromBand) * uDofEnabled;

      vec4 col = texture2D(tDiffuse, vUv);
      if (coc > 0.01) {
        vec4 acc = col;
        float total = 1.0;
        // 12-tap Golden-Angle disc bokeh kernel
        float angleStep = 2.39996323;
        float radius = coc * uBlurAmount;
        for (int i = 1; i <= 12; i++) {
          float fi = float(i);
          float r = sqrt(fi / 12.0) * radius;
          float a = fi * angleStep;
          vec2 offset = vec2(cos(a), sin(a)) * texel * r;
          vec2 suv = clamp(vUv + offset, vec2(0.001), vec2(0.999));
          acc += texture2D(tDiffuse, suv);
          total += 1.0;
        }
        col = acc / total;
      }

      // Soft cinematic vignette
      vec2 centered = vUv - vec2(0.5);
      float vig = dot(centered, centered);
      col.rgb *= 1.0 - vig * uVignette;

      gl_FragColor = col;
    }
  `,
};

export function createPostProcessing(renderer, scene, camera) {
  const size = new THREE.Vector2();
  renderer.getSize(size);
  const pr = renderer.getPixelRatio();

  const composer = new EffectComposer(renderer);
  const renderPass = new RenderPass(scene, camera);
  composer.addPass(renderPass);

  const bloomPass = new UnrealBloomPass(
    new THREE.Vector2(size.x * pr, size.y * pr),
    0.36, // strength
    0.58, // radius
    0.82  // threshold
  );
  composer.addPass(bloomPass);

  const tiltShiftPass = new ShaderPass(TiltShiftVignetteShader);
  tiltShiftPass.uniforms.uResolution.value.set(size.x * pr, size.y * pr);
  composer.addPass(tiltShiftPass);

  const outputPass = new OutputPass();
  composer.addPass(outputPass);

  function setSize(w, h, pixelRatio) {
    composer.setPixelRatio(pixelRatio);
    composer.setSize(w, h);
    bloomPass.resolution.set(w * pixelRatio, h * pixelRatio);
    tiltShiftPass.uniforms.uResolution.value.set(w * pixelRatio, h * pixelRatio);
  }

  function updateOptions({ dofEnabled, bloomEnabled, dayMix }) {
    tiltShiftPass.uniforms.uDofEnabled.value = dofEnabled ? 1.0 : 0.0;
    bloomPass.enabled = bloomEnabled;
    bloomPass.strength = THREE.MathUtils.lerp(0.55, 0.34, dayMix);
    bloomPass.threshold = THREE.MathUtils.lerp(0.72, 0.84, dayMix);
  }

  return {
    composer,
    setSize,
    updateOptions,
  };
}
