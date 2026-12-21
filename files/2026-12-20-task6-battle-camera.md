# 看板 #6 交付报告：战斗默认机位拉近与景深对齐

- **任务**：看板 #6（战斗默认机位拉近：演武坪战斗相机更近，角色占比与 #2 探索镜头一致）
- **负责人**：`gemini`
- **分支 / Worktree**：`gemini/battle-camera-closer` / `/Users/kaihe/projects/2dhd-battle-cam`
- **PR**：[PR #11](https://github.com/khe004/2dhd/pull/11)（待 review，未 merge）
- **日期**：2026-12-20

## 1. 改动摘要

严控修改面，**未改动** `battle_manager.gd`、`battle_unit.gd`、`battle_hud.gd`（零冲突避开并行中的 #3）：

1. **`demos/godot-cuihu/scripts/battle_stage.gd`**
   - 将战术相机线性缩放改为 **三锚点分段插值**（`zt=0.0` 特写 ↔ `zt=0.50` 默认 ↔ `zt=1.0` 全盘俯瞰），保持 `cam_zoom_t = 0.50` 为默认值，外部契约完全兼容：

     | 档位 | `zt` | 距离 | 俯角 | FOV | 注视点偏移 | 景深（强度 / 前界 / 后界） |
     | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
     | 特写 | 0.00 | 10.6 m | 29.0° | 25.0° | `(+0.18, 0, +0.36)` | 0.18 / -3.0 m / +3.2 m |
     | **默认（改前）** | 0.50 | 17.75 m | 37.0° | 27.65° | `(0, 0.72, -0.22)` | 0.08 / -7.2 m / +13.5 m |
     | **默认（改后）** | **0.50** | **14.8 m** | **33.2°** | **27.8°** | **`(0.12, 0.72, 0.14)`** | **0.15 / -4.2 m / +4.8 m（过渡 5.0 m）** |
     | 全盘 | 1.00 | 21.8 m | 42.0° | 30.2° | `(-0.12, 0, -0.36)` | 0.08 / -7.5 m / +11.5 m |

   - 补充只读 helper：`get_camera_distance()`、`get_current_fov()`、`get_tactical_camera_pose_at(zt)`。
   - 保持 8.4°~10° 技能/绝式电影平视切镜不变，俯角落差达 **24.7°~24.8°**（默认 33.2° → 绝式 8.4°~8.5°），过渡与浅景深（0.21~0.23）层次分明。

2. **`demos/godot-cuihu/scripts/main.gd`**
   - 新增 CLI 截图参数 `--capture-battle-zoom=<0.0~1.0>:<png>`，便于复核三档缩放构图。
   - 在 `--verify-camera` 中新增 **6 项战斗相机门禁断言**（16 → 22 项），使用纯数学 `_project_720p()` / `_screen_span_720p()` 确保无头 CI 与窗口模式结果一致。

3. **规范手册同步**（按 `AGENTS.md` 第 1 节）
   - 同步更新 `docs/hd2d-playbook/README.md` 与 `docs/hd2d-playbook/04-camera-and-post.md` 中的战棋机位与景深基准数值。

4. **看板更新**
   - `docs/PROGRESS.md`：#6 更新为 `负责人=gemini`、`状态=待 review`、附 PR #11 与验证结果。

## 2. 量化对比（@1280×720）

| 指标 | 改前默认 | 改后默认 | 变化 / 目标 |
| :--- | :---: | :---: | :--- |
| 相机距离 | 17.75 m | **14.80 m** | 拉近 2.95 m |
| 俯角 | 37.0° | **33.2°** | 降低 3.8°，角色更挺拔，满足门禁 ≥32° |
| 侠客 `(3,3)` 精灵 quad 屏高 | 118.5 px | **148.0 px** | **1.25×**（目标区间 140–175 px） |
| 特写 `zt=0.0` 屏高 | — | **241 px** | 显著大于默认 |
| 全盘 `zt=1.0` 12×7 四角 | — | 全部入镜（21.8 m） | 无裁切，茶楼+垂柳+荷塘+木船同框 |
| 后排木桩 `(9,1)` 血条顶 Y | 164 px | **120 px** | 完全脱开右上角按钮（≤96 px） |
| 南侧木桩 `(9,5)` 脚底 Y | 502 px | **493 px** | 远离底部技能卡（≥610 px） |
| 战术景深强度 / 后界 | 0.08 / +13.5 m | **0.15 / +4.8 m** | 棋盘清晰，茶楼竹林自然移轴虚化 |
| 绝式平视落差 / 景深 | 28.5° / 0.23 | **24.7° / 0.23** | 落差 ≥22°，层次感更连贯 |

## 3. 自动化门禁与自测

- `bash scripts/run_checks.sh`：**全部通过（270/270，0 错）**
  - `import`: ✓
  - `verify-collision`: 34/34
  - `verify-actions`: 39/39
  - `verify-atmosphere`: 36/36
  - `verify-qi-aura`: 37/37
  - `verify-battle`: 61/61（`v81_basic_thrust_stays_topdown`、`v81_ult_eye_level_drop_and_lift_restore restored_pitch=33.0` 全过）
  - `verify-pixel-density`: 41/41
  - `verify-camera`: **22/22**（原 16 项 + 新增战斗机位 6 项）
- `bash tools/hd2d/selftest/run_selftest.sh`：**全部通过**（`pixel_unify` / `sprite_tool` / `blender glb_qa` / `godot tools` 10/10）。

## 4. 实机 1280×720 截图与审图结论

全部由 `--windowed --resolution 1280x720`（Metal 4.0 / Apple M4）实机截取，单图 0.9–1.6 MB（远小于 5 MB）：

- `files/battle-cam-after-default.png`（1.3 MB）：默认战术机位（移动相），角色显著放大、核心区清晰、后排木桩血条已完全脱开右上角按钮、右侧微露翠湖水面呼吸感、茶楼与竹林呈自然 HD-2D 移轴虚化。
- `files/battle-cam-after-aim-hover.png`（1.3 MB）：瞄准 + 悬停技能卡，扇面红/金格清晰，无 HUD 冲突。
- `files/battle-cam-after-closeup.png`（1.0 MB）：滚轮拉近特写 `zt=0.0`，侠客像素细节锐利，背景虚化柔和。
- `files/battle-cam-after-overview.png`（1.6 MB）：滚轮拉远全盘 `zt=1.0`，完整 12×7 演武坪、茶楼牌匾、垂柳、荷塘与木船尽收眼底且景深自动放宽。
- `files/battle-cam-after-basic-topdown.png`（1.3 MB）：普攻保持 33.2° 俯视不切镜，剑弧与纯白闪白更贴身有力。
- `files/battle-cam-after-cinematic-ult.png`（919 KB）：绝式 8.4° 电影平视切镜保持零回归，视觉落差震撼。

审图迭代说明：首版 `dist=14.4m / pitch=33.0° / target=(0.20, 0.72, 0.35)` 下后排铁木桩 `(9,1)` 血条顶贴近右上角 `C 夏·翠荷` 按钮（y≈104 px）；微调为 `dist=14.8m / pitch=33.2° / fov=27.8° / target=(0.12, 0.72, 0.14)` 与 `tac_far=dist+4.8m` 后，血条下移至 y=120 px 完全脱开，北沿石灯笼与栅栏更清晰，右侧露出水面呼吸感，构图平衡度最佳。

## 5. 风险与后续

- 与 #3（`battle_manager.gd` / `battle_unit.gd` / `battle_grid.gdshader`）无代码文件冲突，仅 `docs/PROGRESS.md` 修改各自任务行（#6 第 17 行）。
- 保留 `/Users/kaihe/projects/2dhd-battle-cam` worktree 待交叉 review；未执行 merge 或触发 Claude Review。
