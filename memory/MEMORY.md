# Memory Index
<!-- Auto-generated from memory/*.md frontmatter. Do NOT edit manually. -->

## decision
- [blender-by-parts-asset-pipeline](blender-by-parts-asset-pipeline.md) (decision, 2026-12-16): Blender 5.3 parts-based HD-2D asset pipeline: uncompressed Y-up GLBs with Closest textures + binary-alpha 2D sprites shared by Godot 4.7 and Three.js
- [dual-engine-hd2d-architecture](dual-engine-hd2d-architecture.md) (decision, 2026-12-17): Godot 4.7 locked as primary engine post-v3 (Three.js frozen at v3 baseline); unified pixel-art PBR, shadow, and inherit-workspace rules
- [godot-hd2d-atmosphere-wind-season](godot-hd2d-atmosphere-wind-season.md) (decision, 2026-12-19): Godot 4.7 v6 runtime wind/season/weather shader pipeline (coupled bamboo/willow sway, indoor snow/rain exclusion box, Layer 2 particles, 36-check verify)
- [godot-hd2d-collision-and-water](godot-hd2d-collision-and-water.md) (decision, 2026-12-17): Godot 4.7 layered 3D collision contract (CharacterBody3D + 34-check verify) and Layer 1/2 Planar Reflection + Reverse-Z water pipeline
- [godot-hd2d-tactical-grid-battle](godot-hd2d-tactical-grid-battle.md) (decision, 2026-12-20): Godot 4.7 v8.1 Wandering-Sword grid battle: shared BattleStage, 37deg-to-8.5deg eye-level skill camera, hit-flash/hit-stop/3.33s 4-act ult, 61-check verify
- [hd2d-character-sprite-normal-pipeline](hd2d-character-sprite-normal-pipeline.md) (decision, 2026-12-19): Route C/1 AI reference-locked multi-action pixel sprites (walk/run/combat/sit/channel; head-locked scale, natural cadence) + OpenGL tangent normals & Layer 1 Qi aura VFX
- [hd2d-explore-follow-camera](hd2d-explore-follow-camera.md) (decision, 2026-12-21): 探索默认跟随镜头：室外 22.8m/19°/正对/FOV26，侠客占画面高 11.5%；小室内 13.2m；景深 0.09，雾按距离减薄，挡人的建筑淡出
- [hd2d-pixel-density-standard](hd2d-pixel-density-standard.md) (decision, 2026-12-20): 全项目像素规范：0.0175 m/px、2 的幂缩放、调色量化管线与 --verify-pixel-density 门禁

## project
- [local-toolchain-godot47](local-toolchain-godot47.md) (project, 2026-12-16): Local macOS Apple Silicon toolchain: Godot 4.7.2 Forward+/Metal capture rules and headless Web verification

## reference
- [hd2d-playbook-toolkit](hd2d-playbook-toolkit.md) (reference, 2026-12-20): HD-2D 可复用工具包：docs/hd2d-playbook 七篇手册 + tools/hd2d 通用脚本 + .claude/skills/hd2d-* 六个技能
