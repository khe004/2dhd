---
name: hd2d-pixel-art
description: HD-2D 像素美术统一规范与检查。新增或修改任何场景贴图、道具、植被、地形、敌人贴图，发现画面里像素颗粒粗细不一、贴图发糊、颜色过艳，或要跑像素密度门禁 / pixel_unify 时使用。
---

# HD-2D 像素美术

规范全文：`docs/hd2d-playbook/01-pixel-art-rules.md`。核心只有一条：**全场 1 贴图像素 = 0.0175 m**（和角色精灵 `PIXEL_SIZE` 相同），允许 0.7x~1.45x。

## 步骤

1. **先确认基准**：读项目 `AGENTS.md` / `memory/` 里的像素密度（默认 0.0175）。新项目还没定的话，按"角色身高米数 ÷ 身高像素"算出来，写进去再开工。
2. **采样检查**：新贴图 `.import` 关 mipmap、无损；材质 `texture_filter = NEAREST`；着色器采样器带 `filter_nearest`；叶片用 alpha scissor（0.42~0.5）+ 二值 alpha，不要半透明。
3. **测密度**：
   ```bash
   godot --headless --path <proj> -- --dump-pixel-density=/tmp/density.json
   ```
   工程里还没有这个模式，就把 `tools/hd2d/godot/pixel_density_audit.gd` 复制进去，在 `main.gd` 加 `--dump-pixel-density=<路径>`
   （`PixelDensityAudit.collect(self)` → `to_json()` 写文件）和 `--verify-pixel-density`（`out_of_range()` 为空才通过）。
4. **统一**（先 dry-run 看计划，确认没有误伤招牌文字之类再正式跑）：
   ```bash
   python3 tools/hd2d/pixel/pixel_unify.py /tmp/density.json --root <proj> \
       --manifest assets_build/pixel_unify_processed.json --skip <招牌贴图> --dry-run
   python3 tools/hd2d/pixel/pixel_unify.py /tmp/density.json --root <proj> \
       --manifest assets_build/pixel_unify_processed.json --skip <招牌贴图>
   ```
   三平面地形不改贴图，改 `uv1_scale = 1 / (贴图宽 × 0.0175)`。
5. **门禁 + 截图**：`scripts/run_checks.sh pixel-density`；再 `--windowed --resolution 1280x720` 截改前改后对比，
   看角色和身边地面、栏杆颗粒是否一致、有没有一块特别艳。

## 规则

- 只按 2 的整数次幂缩放（图集分区和平铺才对齐）。
- 调色：黄绿推青绿、饱和度 ≤ 0.62、绿色 ×0.78，12/20/28 色无抖动量化。换题材只改 `grade()` 的参数。
- 场景里的字（匾额、招牌、路牌）用 `tools/hd2d/pixel/plaque_tool.py` 出毛笔字贴图，做成实体牌子，不用系统字体和悬空 `Label3D`。
- 豁免名单在审计脚本 `EXEMPT` 和 `--skip` 两边保持一致；角色、敌人、UI 图标不参与场景审计。
- manifest 记录 sha256，重复跑会跳过已处理的贴图；要重做先 git 还原原图并删 manifest 对应条目。
- 别在 Blender 源 `.glb` 上修密度：新资产在建模时就按 57 px/m 出 UV（见技能 `hd2d-blender-asset`）。
