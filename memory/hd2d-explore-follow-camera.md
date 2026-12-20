---
name: hd2d-explore-follow-camera
description: "探索相机改为跟随侠客：14m/11°/FOV26，角色放大 1.70 倍，景深默认开 0.24 且对焦侠客，全景保留宽景深"
type: decision
created: 2026-12-20
updated: 2026-12-20
source_session: "cli"
---


探索默认机位改为**跟随侠客**（`main.gd` presets[0]，`"follow": true`）：距注视点 14 m、俯角 11°、水平偏左 7°、注视点脚底上 1.1 m、FOV 26°，侠客屏幕高度是原全景主视角的 1.70 倍（原 94px → 160px 精灵 quad 高度）。2 侠客近景也是跟随（8.6 m / 9.5° / FOV 27，约 2.7 倍）；3 拱桥、4 栈桥两个固定风景机位推近 1.15~1.26 倍并重新构图；原全景主视角保留在 5 号键，且保留原宽景深带（每个预设可写 dof_* 覆盖）。景深默认开启，强度 0.24（原 0.14），焦点实时对准侠客：近处模糊从焦点前 3.2 m 开始（过渡 2.2 m），远处从焦点后 2.6 m 开始（过渡 5.5 m）。门禁 `--verify-camera`（16 项）。战斗相机不在这次范围内。

**Why:** 原全景机位距离 23m，角色在画面里只有约 50px，和《逸剑风云决》探索视角差距大
**How to apply:** 改相机参数后跑 scripts/run_checks.sh camera；新增截图用 --capture-preset=<0-4>:<png>
