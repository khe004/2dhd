---
name: hd2d-explore-follow-camera
description: "探索默认跟随镜头：室外 22.8m/19°/正对/FOV26，侠客占画面高 11.5%；小室内 13.2m；景深 0.09，雾按距离减薄，挡人的建筑淡出"
type: decision
created: 2026-12-20
updated: 2026-12-21
source_session: "cli"
---

室外默认机位是**跟随侠客**（`main.gd` presets[0]）：距注视点 22.8 m、俯角 19°、正对不偏、注视点脚底上 1.1 m、FOV 26°，侠客占画面高 11.5%。小室内（客栈、书院、武馆内院）用 13.2 m / 16.5° / 1.4 m / FOV 28.5，写在 `world_regions.json` 的 `camera_follow`；客栈改成两层以后室内也换到和室外同一档。景深 0.09，焦点前 9 m、后 11 m 才开始虚。雾按 `14 / 镜头距离` 减薄。近景（2 号键）和固定风景机位不变。战斗相机另算。

武当山门、亭子、丹房、竹子、松树挡住侠客时由 `OccluderFader` 淡出。

历史：任务 #2 用过 14 m / 11° / 偏左 7°、景深 0.24，侠客占 19%。

**Why:** Kai 在 3A 试玩后觉得镜头太近，场地显得小，走到武当太极图时山门牌子挡住整个屏幕。对比四档后选了 C 档（约 11%，和《逸剑风云决》室外接近）
**How to apply:** 场景按这个取景重做；扫遮挡的门禁用 `follow_pose_at()`；改相机后跑 `scripts/run_checks.sh camera wudang luoyang`，截图用 `--capture-follow=<png>,<站位>`
