---
name: hd2d-character-sprite
description: 为 HD-2D 游戏制作或新增 2D 像素角色/敌人精灵动作表（走、跑、出招、坐、运功、受击等）：AI 品红底原稿清洗、统一缩放与脚底锁线、锁调色板、生成法线贴图并接入 Godot 精灵着色器。新增角色、新动作、修精灵边缘发粉/大头/脚底跳动时使用。
---

# HD-2D 角色像素精灵

规范全文：`docs/hd2d-playbook/03-character-sprites.md`。工具：`tools/hd2d/sprite/sprite_tool.py`，着色器：`tools/hd2d/godot/pixel_sprite_normal.gdshader`。

## 步骤

1. **原稿**：用图像生成，参考已定稿的角色原图，**纯 `#FF00FF` 背景**，4 行（前、左、右、后）× 4 帧，写清体态，
   **不要画任何发光特效**。存 `assets_build/<NN>/raw/<角色>_<动作>_raw.jpg`。
2. **定格子**：走路 64×96，跑 / 运功 / 宽袖 80×96，出招 128×96；脚底线 `foot_y=92`。
3. **清洗**：
   ```bash
   T=tools/hd2d/sprite/sprite_tool.py
   python3 $T key raw.jpg -o work/keyed.png
   python3 $T split work/keyed.png -o work/frames
   python3 $T pack work/frames/r{0,1,2,3}_c{0,1,2,3}.png -o out/<动作>_sheet.png --cell 80x96 --cols 4 --scale <S>
   python3 $T palette out/<动作>_sheet.png --ref out/walk_sheet.png [--extra #RRGGBB ...] -o out/<动作>_sheet.png
   python3 $T normal out/<动作>_sheet.png --cell 80x96 -o out/<动作>_normal.png
   ```
   `--scale` 同一角色**所有动作用同一个值**：先用走路表把头宽对上，再沿用。`split` 得到的帧数不是 16 时调 `--merge-gap` / `--min-area`。
4. **自查预览板**：棋盘格背景上并排看精灵和法线（放大 2~4 倍最近邻），检查：边缘没有粉色、头身比例各动作一致、
   脚底都在第 92 行、剑和飘带没被裁、没有残留噪点。
5. **接入 Godot**：`MeshInstance3D` + `QuadMesh(cell × PIXEL_SIZE)` + `pixel_sprite_normal.gdshader`（`grid_size`、`frame_coords` 选帧），
   网格上移到脚底对齐节点原点；切动作表时同步改 quad 尺寸。加门禁：quad 尺寸、脚底零跳动（切表前后网格 y 不变）。
6. 1280×720 实机截图（白天 + 黄昏各一张，看法线受光）。

## 必守

- 二值 alpha、alpha=0 处 RGB=0；调色板以走路表为锚，新颜色只给真正新出现的部位。
- 不按 W/4 硬切帧；不让每帧各自撑满格子（会大头）；居中用躯干，不用包含剑的整体包围盒。
- 特效（剑气、斗气、光晕）一律引擎实时做，放视觉 Layer 1；受击闪白用着色器 `hit_flash`，运功轮廓用 `qi_glow_strength`。
- 休闲动作（喝茶、打坐）用长停顿分段调度，不要固定帧率循环。
