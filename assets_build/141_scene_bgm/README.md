# 141_scene_bgm：每个场景自己的配乐

Kai 用 Google Lyria 4 生成原稿，这里把原稿剪成循环曲，接进游戏。原稿和提示词不进仓库。
这些曲子是 AI 生成的，不属于 `11_audio_synth` 的 CC0 合成素材，来源逐条写在 `audio_manifest.json` 的 `license` 里。

## 加一首曲子

1. `id` 用新名字，不要沿用 `11_audio_synth` 里合成曲的名字，否则那边重跑会盖掉。`python3 build_bgm.py find <原稿>` 列出候选循环点。挑循环长、位置靠后的，再把 `loop_a` 挪到一个新乐句起音之前。
2. 在 `tracks.json` 加一行，然后 `python3 build_bgm.py build <原稿目录> <id>`。
3. 在 `audio_manager.gd` 的 `AUDIO_PATHS` 和 `BGM_IDS` 各加一行，在 `data/world_regions.json` 里把那张图的 `bgm_id` 改成它。
4. 跑一次 `godot --headless --import` 生成 `.import`，再跑一遍第 2 步，把循环起点写进去。
5. `scripts/run_checks.sh audio`。

## 播放规则

- 第一遍从头放，放到结尾跳回 `loop_offset`，前奏只出现一次。
- 地图没有自己的曲子（或文件还没做）就放所在地区的曲子。
- 打完仗接着开打前的位置放，不从头来。
- 探索曲统一到 -16 LUFS，战斗曲 -13.5 LUFS，真峰值不超过 -1.5 dBTP。战斗曲鼓点峰值高，在 `tracks.json` 里加 `"limit": true` 限幅。
