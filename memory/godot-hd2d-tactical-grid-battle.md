---
name: godot-hd2d-tactical-grid-battle
description: "Godot 4.7 grid battle on a 15x11 board (was 12x7): shared BattleStage, top-down to 8.5deg eye-level skill camera, hit-flash/hit-stop/3.33s 4-act ult"
type: decision
created: 2026-12-20
updated: 2026-12-21
source_session: "2f778d09-ba6e-4c3b-9277-6c0c078719d3"
---

Godot 4.7 v8/v8.1 在同世界共享底座上建立《逸剑风云决》级棋盘回合制演武系统：探索中岛广场（-0.08, 0.72, 0.86，Layer1_Lower 圆柱半径 0.19m）置可交互练功木桩（[E]/全局 [B] 经 0.4s 上下墨幕转场）；独立同源翠湖演武坪（scripts/battle_stage.gd，Y=0.72 平整 15x11、每格 1.10m 的青石场；3A 试玩后由 12x7 放大，布景仍按 12x7 写、由 _fit_scenery_to_board() 外推，水下基座 Layer 2）与探索共享 WaterSystem 与 AtmosphereSystem；地格（battle_grid.gdshader）无常驻杂线，仅在行动时亮内缩雾蓝/金黄/朱红格并自动挖空占格；战斗由单体金条 ATB 满 1000 暂停回合驱动（同回合先移后打、6 槽武学、正/侧+15%/背+30%）；v8.1 落地电影级打击感与分级切镜契约——普攻严格锁 ~37° 俯视（0 压暗、无泼墨大字、~0.48s 利落闪白顿帧），二式/三式/心法/绝式瞬间隐藏地格并在 0.35s 内骤降至 8.4°–10° 近水平平视 + 浅景深 + 环境压暗 + 右侧泼墨飞白大字 + 前摇慢放，配合 pixel_sprite_normal.gdshader 的 hit_flash 纯白闪白、真实 Hit-Stop 顿帧、0.19–0.32m 方向弹性击退与 battle_cinematic_vfx 抗泛白软压缩（blend_mix 饱和焰柱/绯红水平光盘/翠玉月牙），绝式「翠湖剑阵」按 3.33s 四幕演出且 3 段连爆总伤严格守恒，由 --verify-battle（61/61）守门。

**Why:** 探索地形窄无法直接平铺 12x7 棋盘，同世界共享 Y=0/Y=0.72 底座可保持四季雨雪与倒影一致且零侵入探索门禁；纯俯视战斗缺乏武侠打击感，按用户反馈与《逸剑》实机（紫庭七元剑/达摩武经）实现技能骤切低平视+隐地格+前摇慢放+闪白顿帧+多段连爆与抗过曝软压缩，方可同时兼顾战棋清晰度与大招电影震撼感。
**How to apply:** 扩展新敌人/武学时遵循普攻不切镜、高阶技能切 8.4°–10° 平视隐地格并走 battle_cinematic_vfx 软压缩+Layer 1 规范（参见 [[hd2d-character-sprite-normal-pipeline]]、[[godot-hd2d-collision-and-water]] 与 [[godot-hd2d-atmosphere-wind-season]]）；改动后必须连跑全量 5 套门禁（collision 34 + actions 39 + atmosphere 36 + qi-aura 37 + battle 61 = 207/207）。
