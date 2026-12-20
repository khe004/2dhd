# Godot 4.7 翠湖小筑 v8.1 演武打击感与电影级平视切镜交付报告

- **日期**：2026-12-20
- **工程目录**：`demos/godot-cuihu/`
- **引擎版本**：Godot `4.7.2.stable.official`（Apple Silicon Forward+ / Metal）
- **门禁结果**：`--import` 0 报错；全量 5 套自动化门禁 **207/207 零回归**（探索 146/146 + 扩展战斗 61/61）
- **资产红线**：严守未改动任何 `.glb` 与 `swordsman_*.png`，未执行 `git commit`

---

## 一、核心架构总览（俯视↔平视双机位状态流）

```mermaid
flowchart LR
    A["战棋回合（俯角 ~37°）\n显示可移动/射程/AOE 地格"] -->|"1 普攻·青锋直刺"| B["保持 ~37° 原俯视角\n无慢放/无泼墨/无压暗\n~0.48s 跨步斩+纯白闪白+0.05s顿帧"]
    A -->|"2 二式 / 3 三式 / 4 绝式 / 6 心法"| C["瞬间隐藏全部地格/路径/朝向箭\n右侧豪放泼墨飞白大字滑入"]
    C --> D["0.35s 骤降至平视低机位\n俯角 8.4°-10.0° / 相机 Y≈2.45-2.55m\n浅景深 DOF=0.22 + 环境聚光压暗"]
    D --> E["前摇慢放蓄势 → 分级 Layer 1 3D VFX 爆发\n纯白闪白 + 真实 Hit-Stop + 方向弹性击退\n分级超大金橙描边弹字（伤害严格守恒）"]
    E --> F["0.45-0.48s 丝滑抬回 ~37° 俯视角\n亮度还原 0.0 + 恢复地格"]
    B --> A
    F --> A
```

---

## 二、参考图 1:1 对标拆解与视觉精修

| 对标参考 | 原版核心视觉特征 | v8.1 翠湖演武实装方案 | 最终实机验证图 |
| --- | --- | --- | --- |
| **图 1：达摩武经（心法）** | ~9° 低平视、地格全隐、冲破画顶的炽烈旋转火焰光柱、贴地与中段旋转风暴气环、右侧地面横飞像素火星、豪放黑墨飞白竖排大字 | `spawn_qi_sky_pillar()`：`blend_mix` 炽红橙旋转焰柱（8.6m 直贯画顶）+ 细长炽白内芯 + 4.9m 中段/5.2m 贴地风暴气环 + 110 颗地面横飞发光火星 + 右侧泼墨动态显示当前 V 功法名（`纯阳金罡`/`碧海青莲`/`紫霄玄功`）+ 34px 绿字回血 | `files/godot-cuihu-v8-cinematic-qi-pillar.png` |
| **图 3：紫庭七元剑·前摇（幕 1）** | ~8.5° 低平视浅景深、地格全隐、侠客举剑慢放立于耀眼白金光柱中、径向扩散透明球形气浪穹顶、右侧泼墨大字已滑入 | `spawn_ult_act1_windup()`：0.35s 骤降 8.5° 低平视，侠客 `combat` 举剑帧慢放定格，8.6m 白金聚气柱（略微偏后保证人物轮廓清晰可读）+ 菲涅尔边缘透明球形气浪穹顶 + 地面聚气环 + 右侧泼墨「翠湖剑阵」 | `files/godot-cuihu-v8-cinematic-windup.png` |
| **图 2：紫庭七元剑·高潮（幕 2/3）** | 压暗环境对比、上半屏密布纵横交错白芯紫晕剑雷与通天光柱、腰部 6.8m 高速旋转绯红水平冲击光盘、超大金橙描边多段错峰跳字 | `spawn_ult_act2_sky_lightning()` + `spawn_ult_act3_shockwave_disc()`：环境压暗 `0.62` + 7 道 10.4m 纤细通天光剑柱 + 34 道高锐度分支剑雷电弧天幕 + `blend_mix` 7.05m 绯红洋红旋转水平光盘 + 八卦地阵 + 52px 主爆发金橙大字与 46px 错峰追击红橙大字 | `files/godot-cuihu-v8-cinematic-ult-peak.png` |
| **三式梯度：翠湖横扫** | 平视电影机位 + 0.45s 前摇蓄势 + 宽幅双层厚重月牙剑气 + 二段连斩爆裂 | `spawn_cuihu_sweep_wave()`：9.6° 低平视 + `blend_mix` 翠玉底纹与白金刃脊双层 4.8m 月牙狂浪（18°/26° 立体倾角）+ 0.18s 二段追斩 + 双桩纯白闪白弹性击退 | `files/godot-cuihu-v8-cinematic-sweep.png` |
| **普攻对照：青锋直刺** | 保持原战棋俯视角、不切镜、不压暗、无右侧泼墨、干脆利落打击感 | 严格锁定 ~37° 俯视角、0 压暗、无泼墨横幅，~0.48s 跨步突刺 + 青色月牙剑气 + 纯白 `hit_flash=1.0` + 0.05s Hit-Stop + 0.19m 方向弹性击退 + 24px 跳字 | `files/godot-cuihu-v8-battle-basic-topdown.png` |

---

## 三、通用打击感与分级招式时间轴参数

### 1. 底层通用打击感系统

| 模块 | 实现文件 | 核心参数与特性 |
| --- | --- | --- |
| **精灵纯白受击闪白** | `shaders/pixel_sprite_normal.gdshader` + `scripts/battle_unit.gd` | 新增向后兼容 `uniform float hit_flash = 0.0`（默认 0.0 零侵入）；受击瞬间 `hit_flash = 1.0` 保持 ~0.08s 后极速衰减（总 ~0.095-0.11s），配 `EMISSION` 提亮 |
| **真实 Hit-Stop 顿帧** | `scripts/battle_manager.gd` + `scripts/battle_unit.gd` + `scripts/sword_vfx.gd` | 冻结单位受击状态、剑气推进与电影特效时间倍率（0.04×），仅保留受击单位高频微颤与震屏：普攻 **0.05s**、二/三式 **0.07s**、绝式三段 **0.08s / 0.06s / 0.07s** |
| **弹性击退回弹与爆溅** | `scripts/battle_unit.gd` | 沿受击向量前 18% 瞬退 **0.19-0.32m** + 微浮空，后 82% 弹性回位伴高频衰减抖颤；强化方向性木屑（26-44 粒）+ 新增 Layer 1 加法发光剑花火星（28-48 粒） |
| **豪放泼墨飞白大字** | `scripts/battle_hud.gd`（`VerticalCalligraphyBanner`） | 启动一次性程序化生成 `204×490` 不规则浓墨枯笔纹理（主笔粗细起伏 + 纵向飞白丝纹 + 95 处细碎边缘墨点 + 26 道锋利甩笔飞丝），配 66px 粗黑描边（16px）大白行楷 |
| **分级超大金橙弹字** | `scripts/battle_hud.gd`（`StylizedDamagePopup`） | 五档分层：状态 19px / 普攻 **24px** / 二三式与回血 **34px** / 绝式主伤 **52px**（金黄→炽橙双层斜角厚黑描边）/ 绝式追击 **46px**（错峰红橙大字） |
| **环境聚光压暗** | `scripts/atmosphere_system.gd` | 新增 `set_cinematic_dim(amount)`（探索与普攻恒为 `0.0`），技能期平滑压暗太阳/环境光并微抬 Bloom（`glow_bloom: 0.18→0.23`），结束自动归 `0.0` |

### 2. 分级武学时间轴与伤害守恒表（×1 倍速）

| 键位 / 招式 | 机位与景深 | 压暗 | 泼墨大字 | 总时长（×1） | 演出分段与伤害守恒 |
| --- | --- | --- | --- | --- | --- |
| **1 青锋直刺** | 保持 ~37° 俯视（DOF 0.08） | `0.00` | 无 | **~0.48s** | 0.10s 跨步起手 → 命中闪白+0.05s 顿帧+0.19m 击退 → 0.33s 收招 |
| **2 游龙穿云** | 0.35s 骤降 10.0° 平视（DOF 0.21） | `0.38` | `游龙穿云` | **~1.55s** | 0.30s 慢放剑尖星芒聚气 → 4.4m 螺旋龙焰长枪 + 3 道穿透冲击环 + 沿线依次闪白/0.07s 顿帧/0.25m 击退 → 0.45s 抬回 |
| **3 翠湖横扫** | 0.35s 骤降 9.8° 平视（DOF 0.22） | `0.42` | `翠湖横扫` | **~1.95s** | 0.45s 慢放蓄势 → 4.8m 双层月牙狂浪 1 段（55% 伤+0.07s 顿帧）→ +0.18s 反手 2 段爆裂（45% 伤守恒+0.07s 顿帧）→ 0.45s 抬回 |
| **6 运功聚气** | 0.35s 骤降 9.0° 平视（DOF 0.22） | `0.44` | 当前功法名 | **~1.95s** | 0.38s 运功起势 → 8.6m 通天旋转焰柱 + 贴地/中段风暴环 + 漫天火星 + 绿字 +220 / 蓝字 +80 + v7 五层护体 → 0.45s 抬回 |
| **4 翠湖剑阵** | 0.35s 骤降 8.4°-8.5° 平视（DOF 0.23） | `0.32 → 0.62` | `翠湖剑阵` | **~3.33s** | **幕1(0-1.05s)** 举剑白金聚气柱+透明穹顶 → **幕2(1.05-1.85s)** 7道10m通天剑柱+34道满屏剑雷+Wave1(46%, 0.08s顿帧, 52px金橙) → **幕3(1.85-2.65s)** 6.8m绯红水平光盘+二次穹顶+Wave2(30%, 0.06s)+Wave3(24%, 0.07s, 严格 `w1+w2+w3==est_dmg`) → **幕4(2.65-3.33s)** 余烬消散/亮度归零/0.48s 抬回 |

---

## 四、三轮 Metal 1280×720 实机审图精修记录

1. **Round 1（初版审图发现 6 项核心问题）**：
   - `blend_add` 着色器未做软压缩且 `intensity=3.0~4.6` + `glow_bloom=0.38`，导致 ACES 过曝泛白（前摇球罩遮盖主角、绝式高潮中央化为白雾、心法火焰柱偏白、横扫底环泛白）。
   - `BattleUnit.set_deterministic_hit_state()` 未冻结 `_process()` 衰减循环，导致静态截图等待 32 帧期间纯白 `hit_flash` 被清空。
   - `BattleSouthLanternR` 位于 `(2.55, 0.72, 4.24)`，低平视机位下在前景偏中下产生橙色虚化光团遮挡。
   - 泼墨底纹外围墨滴半径偏大（最大 8.2px）略显规整椭圆。
2. **Round 2（抗泛白重铸与 `blend_mix` 饱和层）**：
   - 全部 6 模式加入 `raw_e / (1.0 + raw_e * 0.65)` 软压缩曲线并将 `glow_bloom` 控在 `0.23` 内；新增 `blend_mix` 饱和火焰柱、绯红水平光盘、翠玉月牙底纹着色器。
   - 前摇光柱略微后移 `-0.22m` 且球形穹顶改为纯边缘菲涅尔轻纱，主角举剑立姿与翠湖小筑清晰可读。
   - 修复 `_deterministic_hit_frozen` 锁，纯白受击闪白在普攻/横扫/绝式截图上 100% 锐利显现；将 `BattleSouthLanternR` 移至东侧台阶外沿 `(6.35, 0.72, 3.85)`；重绘 95 处细碎墨雾与 26 道锋利飞丝。
3. **Round 3（绝式绯红光盘与横扫立体倾角终调）**：
   - 调深绝式 6.8m 水平光盘为高饱和血绯洋红（`disc_outer=(0.56,0.02,0.20)`、`disc_mid=(0.90,0.09,0.36)`）并降低上层加法过曝（`0.82→0.42`），剑雷增密至 34 道锐利分支电弧，彻底贴合参考图 2。
   - 横扫双层 4.8m 翠玉月牙增加 `18°/26°` 立体倾角，平视视角下厚重月牙弧面饱满可读。

### 5 张最终 1280×720 Metal 实机图清单
- `files/godot-cuihu-v8-cinematic-windup.png`（绝式幕 1 前摇慢放平视举剑光柱与透明穹顶）
- `files/godot-cuihu-v8-cinematic-ult-peak.png`（绝式幕 2/3 高潮 7 道通天剑柱 + 满屏剑雷 + 6.8m 绯红水平光盘 + 超大叠加弹字）
- `files/godot-cuihu-v8-cinematic-qi-pillar.png`（心法低平视 8.6m 通天旋转焰柱 + 风暴环 + 漫天火星 + 泼墨「纯阳金罡」）
- `files/godot-cuihu-v8-cinematic-sweep.png`（三式翠湖横扫低平视 + 4.8m 双层翠玉月牙狂浪 + 双桩闪白顿退）
- `files/godot-cuihu-v8-battle-basic-topdown.png`（一式普攻青锋直刺严格保持 ~37° 俯视角 + 纯白闪白击退 + 无泼墨无压暗）

---

## 五、全量 5 套自动化门禁实测日志（207 / 207 PASS）

```text
=== --import ===
[IMPORT_PASS] 0 errors
=== --verify-collision ===
[VERIFY_PASS] All 34 route & collision checks passed with zero clipping!
=== --verify-actions ===
[ACTIONS_VERIFY_PASS] All 39 action FSM checks passed!
=== --verify-atmosphere ===
[ATMO_VERIFY_PASS] All 36 atmosphere checks passed!
=== --verify-qi-aura ===
[QI_VERIFY_PASS] All 37 Qi Aura checks passed!
=== --verify-battle ===
[BTL_OK] v81_basic_thrust_stays_topdown pre=37.0 min=37.0
[BTL_OK] v81_basic_thrust_no_banner_no_dim banner=false dim=0.000
[BTL_OK] v81_basic_thrust_hitstop_and_white_flash hs=1 flash=1.00
[BTL_OK] v81_basic_thrust_knockback_and_snappy_dur kb=0.194 dur=0.48s
[BTL_OK] v81_hit_flash_and_knockback_recover_cleanly flash=0.000 kb=0.000
[BTL_OK] v81_qi_channel_eye_level_camera min_pitch=9.00 min_y=2.55
[BTL_OK] v81_qi_channel_hides_and_restores_grid mid_hidden=true after_hidden=false
[BTL_OK] v81_qi_channel_style_banner_and_layer1_vfx banner=纯阳金罡 layer1=true
[BTL_OK] v81_ult_x1_duration_ge_3s exec=true dur=3.33s
[BTL_OK] v81_ult_eye_level_drop_and_lift_restore min_pitch=8.40 min_y=2.51 restored_pitch=36.8
[BTL_OK] v81_ult_hides_and_restores_grid mid=true after=false
[BTL_OK] v81_ult_ambient_dim_and_clean_restore peak_dim=0.62 after_dim=0.000
[BTL_OK] v81_ult_3x_hitstop_flash_and_heavy_knockback hs=3 flash=1.00 kb=0.327
[BTL_OK] v81_ult_3wave_damage_strictly_conserved expected=523 waves=523 hp_lost=523
[BTL_OK] v81_ult_layer1_vfx_and_ink_banner layer1=true banner=翠湖剑阵
[BATTLE_VERIFY_PASS] All 61 battle system checks passed!
```

---

## 六、修改与新增文件清单

| 类型 | 路径 | 说明 |
| --- | --- | --- |
| 新增着色器 | `demos/godot-cuihu/shaders/battle_cinematic_vfx.gdshader` | 6 模式抗泛白电影级 3D VFX 着色器（通天光柱 / 水平光盘 / 菲涅尔穹顶 / 满屏剑雷 / 龙焰长枪 / 月牙狂浪） |
| 新增脚本 | `demos/godot-cuihu/scripts/battle_cinematic_vfx.gd` | Layer 1 电影级 3D VFX 工厂与实时动画器（含 `blend_mix` 饱和焰柱/绯红光盘/翠玉月牙层） |
| 修改着色器 | `demos/godot-cuihu/shaders/pixel_sprite_normal.gdshader` | 新增向后兼容 `uniform float hit_flash = 0.0` 纯白受击闪白 |
| 修改脚本 | `demos/godot-cuihu/scripts/battle_stage.gd` | 俯视（~37°）↔低平视（8.4°-10.0°，Y≈2.25-2.65m）电影切镜、浅景深 DOF、方向震屏与东侧南灯微移 |
| 修改脚本 | `demos/godot-cuihu/scripts/battle_grid.gd` | 新增 `set_cinematic_hidden()` 施放技能瞬间全隐地格/路径点/朝向箭 |
| 修改脚本 | `demos/godot-cuihu/scripts/battle_unit.gd` | 纯白闪白、0.19-0.32m 方向弹性击退回弹、Hit-Stop 冻结微颤、方向木屑与 Layer 1 剑花火星 |
| 修改脚本 | `demos/godot-cuihu/scripts/battle_hud.gd` | 重绘豪放泼墨飞白大字横幅（204×490 程序化墨溅纹理）+ 五档分级金橙/红橙描边弹字 |
| 修改脚本 | `demos/godot-cuihu/scripts/battle_manager.gd` | 真实 Hit-Stop、分级前摇慢放、3.33s 四幕绝式与 3 段伤害守恒、实时遥测、5 套电影截图预设 |
| 修改脚本 | `demos/godot-cuihu/scripts/atmosphere_system.gd` | 新增可控环境聚光压暗与自动还原（探索与普攻恒为 0.0） |
| 修改脚本 | `demos/godot-cuihu/scripts/sword_vfx.gd` | 新增 `set_paused()` 配合 Hit-Stop 冻结斩击弧 |
| 修改脚本 | `demos/godot-cuihu/scripts/main.gd` | 新增 5 个电影截图 CLI 钩子与 15 项 v8.1 实时动画门禁断言（总 61/61） |
