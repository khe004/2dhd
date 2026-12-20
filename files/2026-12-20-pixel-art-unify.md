# 2026-12-20 统一像素美术（任务 #1）

## 结论

场景贴图的像素密度原来从 0.0008 到 0.037 米/像素不等（差 40 多倍）：木箱绳子、栈桥栏杆细到看不出像素，
拱桥、崖壁、岸石又比角色粗一倍。现在全部统一到角色精灵的 **0.0175 m/px**（允许 0.7x~1.45x，即最多差半档），
并做了一轮国风低饱和调色。翠湖小筑全场景 41 个带贴图材质全部通过新门禁。

## 做了什么

1. **像素密度审计** `scripts/pixel_density_audit.gd`：遍历场景所有 MeshInstance3D，按三角形世界面积 / UV 像素面积
   算"一个贴图像素 = 多少米"，按面积加权取中位数（避免小零件把大面带偏）；三平面材质直接按 `uv1_scale` 算。
   - `--verify-pixel-density`：新门禁，已加入 `scripts/run_checks.sh`（41 项）。
   - `--dump-pixel-density=<json>`：导出实测报告给离线脚本用。
2. **离线重采样 + 调色** `assets_build/10_pixel_unify/pixel_unify.py`：
   - 只按 2 的整数次幂缩放（贴图里有按行分区的图集，整数块才不会让分区漂移、平铺不出接缝）。
   - 缩小：整块平均 + 按原图亮度标准差拉回对比（木纹、石缝暗线不被平均掉）；叶片类预乘 alpha、二值化边缘。
   - 放大（拱桥、崖壁、岸石、码头木板）：最近邻 + 1px 确定性颗粒，避免 Lanczos 放大后的糊块。
   - 同名 `_normal / _roughness / _emission` 一起缩放，像素对齐。
   - 调色：黄绿往青绿推 2~14°、绿色饱和度 ×0.78、整体饱和度 ≤0.62，再按 12/20/28 色无抖动量化。
3. **三平面地形**（草地、鹅卵石、崖壁，探索和战斗场景都用）：`TextureLoader.pixel_uv_scale()` 统一换算平铺，
   64px 贴图 = 0.893 次/米。
4. 所有像素贴图 `.import` 关闭 mipmap（AGENTS.md 第 3 节）。
5. 规范写入 `memory/hd2d-pixel-density-standard.md`，AGENTS.md 补了使用说明。

## 豁免

- 牌匾 `teahouse_plaque_cuihu`：按角色密度只剩 25px 高，"翠湖小筑"四个字会糊，保持原样。

## 已知问题 / 后续

- 战斗演武坪的鹅卵石按统一密度变小了，配上半透明地格显得有点碎。更好的做法是给演武坪单独画一张大块青石板贴图（任务 #3 可顺手做）。
- 木箱的 UV 映射比较特殊，缩小后颜色偏浅（原来暗面采到的是一像素宽的木缝），看起来像浅色松木箱，不影响统一性。
- GLB 重新从 Blender 导出后，Godot 不会覆盖 `assets/models/` 下已提取的 PNG；万一被覆盖，重跑一次 dump + pixel_unify 即可。

## 验证

- `scripts/run_checks.sh`：import + 6 套门禁全部通过（collision 34 / actions 39 / atmosphere 36 / qi-aura 37 / battle 61 / pixel-density 41）。
- 1280×720 实机截图（改前 / 改后）：`files/pixel-unify-{before,after}-{nav-main,walk,nav-entry,battle}.png`。
