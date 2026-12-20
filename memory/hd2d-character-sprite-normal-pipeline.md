---
name: hd2d-character-sprite-normal-pipeline
description: "Route C/1 AI reference-locked multi-action pixel sprites (80x96 forward-lean run, 128x96 combat, 64x96 sit; head-locked scale, natural cadence) + OpenGL tangent normals for Godot 4.7"
type: decision
created: 2026-12-16
updated: 2026-12-19
source_session: "ab463409-a0fc-403b-b130-4b08b622ecde"
---

角色与多动作资产选定**路线 C / 路线 1（内置 `image-generator` 参考现行 `ai_raw_1.jpg` 生成纯品红幕 `#FF00FF` 原稿 → Python 工业清洗与法线推导）**为主力方案；已在 `assets_build/08_char_actions_v5/process_action_sheets.py` 跑通 Walk (`256×384`, `64×96`) + 前倾 Run (`320×384`, `80×96`, 自然重心 `66-70px`) + Combat (`512×384`, `128×96`) + Sit (`256×288`, `4×3`, `64×96`) 共 44 帧扩展与元数据 `swordsman_actions.json`；同时在 `assets_build/06_char_3d2px/swordsman_3d.blend` 保留路线 B 30 骨 3D 转 2D 管线备用于未来大规模连招/纸娃娃换装。

**Why:** AI 参考图生图保持与原画 100% 统一的手绘像素神韵，纯品红幕杜绝绿幕误抠与溢色；前倾疾跑与坐姿必须用 Walk 头部尺寸（`head_h`/`head_w`/`face_w`）联合缩放而非强拉至 74px，既保留真实压低重心感又防止变大头，且疾跑宽幅采用 `80×96` 避免前探头与后飘发带裁边；休闲交互动作（如喝茶）若用固定帧率循环会变成机械狂灌，必须改用“长静坐停顿 + 偶发慢动作阶段状态机”；此外 Worker 线程无 `invoke_subagent` 且 shell `GEMINI_API_KEY` 返回 HTTP 402，原稿须由 Coordinator 接力生成。
**How to apply:** 新增角色或动作时由 Coordinator 调 `image-generator`（参考原角色图 + 纯 `#FF00FF` 背景 + 明确体态倾角 + 宽边距）产出原稿交 Worker 复用 `assets_build/08_char_actions_v5/process_action_sheets.py` 清洗；Godot 4.7 统一挂载 `shaders/pixel_sprite_normal.gdshader`（`QuadMesh` + Y-Billboard + `hint_normal, filter_nearest` + 无损关闭 mipmap），切换 `64×96`/`80×96`/`128×96` 动作图集时按实际单格宽度动态同步 `QuadMesh.size` 并锁定 `foot_y=92` 零跳帧；坐姿饮茶等休闲动作采用长静坐（4–6.5s）+ 缓端杯/轻啜/落杯阶段调度，参见 [[blender-by-parts-asset-pipeline]]、[[godot-hd2d-collision-and-water]] 与 [[local-toolchain-godot47]]。
