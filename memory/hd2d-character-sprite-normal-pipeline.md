---
name: hd2d-character-sprite-normal-pipeline
description: "Route C/1 AI reference-locked multi-action pixel sprites (walk/run/combat/sit/channel; head-locked scale, natural cadence) + OpenGL tangent normals & Layer 1 Qi aura VFX"
type: decision
created: 2026-12-16
updated: 2026-12-19
source_session: "ab463409-a0fc-403b-b130-4b08b622ecde"
---

角色与多动作资产选定**路线 C / 路线 1（内置 `image-generator` 参考现行 `ai_raw_1.jpg` 生成纯品红幕 `#FF00FF` 原稿 → Python 工业清洗与法线推导）**为主力方案；已在 `assets_build/08_char_actions_v5/process_action_sheets.py` 跑通 Walk (`256×384`, `64×96`) + 前倾 Run (`320×384`, `80×96`) + Combat (`512×384`, `128×96`) + Sit (`256×288`, `4×3`, `64×96`) + 运功 Channel (`320×384`, `80×96`, 无死特效) 共 60 帧动作包与 `swordsman_actions.json`；同时在 `assets_build/06_char_3d2px/swordsman_3d.blend` 保留路线 B 30 骨 3D 转 2D 管线备用于未来纸娃娃换装。

**Why:** AI 参考图生图保持与原画 100% 统一的手绘像素神韵，纯品红幕杜绝溢色；前倾疾跑、坐姿与扎马运功必须用 Walk 头部尺寸联合缩放防变大头，宽袖/大步幅动作采用 `80×96` 零裁边；运功精灵严禁把发光特效画死在 2D 贴图中，必须由 Godot 4.7 实时 5 层 Layer 1 斗气（`qi_aura_vfx.gd`：贴地流体气旋+雪地底釉防过曝、背后偏移气焰幕、3D 螺旋丝带、精灵单元格边界内 4 邻域 1px 轮廓辉光与低位点光、像素火星）呈现才能动态切换功法配色、保持五官清晰并映入湖面实时倒影；休闲交互动作（如喝茶）必须采用长停顿阶段调度而非固定帧率狂循环。
**How to apply:** 新增角色或动作时由 Coordinator 调 `image-generator`（参考原角色图 + 纯 `#FF00FF` 背景 + 明确体态 + 零画死特效）产出原稿交 Worker 复用 `process_action_sheets.py` 清洗；Godot 4.7 统一挂载 `shaders/pixel_sprite_normal.gdshader`（`QuadMesh` + Y-Billboard + `hint_normal, filter_nearest` + 无损关闭 mipmap + cell 内钳制 1px 轮廓辉光），动态同步 `QuadMesh.size` 并锁定 `foot_y=92`；全部战斗/运功 3D 特效（`SwordVFX` / `QiAuraVFX`）置于 Layer 1 并通过 `--verify-actions`（39/39）与 `--verify-qi-aura`（37/37）回归门禁；参见 [[blender-by-parts-asset-pipeline]]、[[godot-hd2d-collision-and-water]] 与 [[godot-hd2d-atmosphere-wind-season]]。
