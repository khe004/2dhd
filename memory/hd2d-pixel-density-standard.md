---
name: hd2d-pixel-density-standard
description: "全项目像素规范：0.0175 m/px、2 的幂缩放、调色量化管线与 --verify-pixel-density 门禁"
type: decision
created: 2026-12-20
updated: 2026-12-20
source_session: "cli"
---

全项目统一像素密度 **0.0175 米/贴图像素**（= 角色精灵 `PIXEL_SIZE`，`TextureLoader.WORLD_PIXEL_SIZE`）。场景、道具、植被、荷花等所有 UV 贴图按实测密度以 2 的整数次幂缩放，最终落在目标的 0.7x~1.45x；三平面地形（grass/cobble/cliff）用 `TextureLoader.pixel_uv_scale(64)` = 0.893 平铺。门禁 `--verify-pixel-density`（`scripts/pixel_density_audit.gd`，按三角形面积加权中位数统计）。离线管线 `assets_build/10_pixel_unify/pixel_unify.py`：缩小 = 整块平均 + 拉回对比；放大 = 最近邻 + 1px 颗粒（强度 0.07）；albedo 统一调色（黄绿推青绿、饱和度 ≤0.62、绿色 ×0.78）后按 12/20/28 色无抖动量化。处理记录在 `processed.json`（sha256），重复运行跳过已处理贴图；调色板和对比统计只用可见像素。豁免：牌匾 `teahouse_plaque_cuihu`（文字会糊）。所有像素贴图 `.import` 关闭 mipmap。

**Why:** 场景贴图密度原来差 40 多倍（0.0008~0.037 m/px），角色和场景像素颗粒不统一
**How to apply:** 新增或改美术资产后跑 Godot --dump-pixel-density 再跑 pixel_unify.py，最后 scripts/run_checks.sh pixel-density 必须通过
