---
name: hd2d-playbook-toolkit
description: "HD-2D 可复用工具包：docs/hd2d-playbook 七篇手册 + tools/hd2d 通用脚本 + .claude/skills/hd2d-* 六个技能"
type: reference
created: 2026-12-20
updated: 2026-12-20
source_session: "cli"
---

HD-2D 的可复用经验已沉淀成三部分，换项目直接复制：`docs/hd2d-playbook/`（README 总览 + 01 像素规范、02 Blender 建模、03 角色精灵、04 镜头景深后期与倒影、05 战斗技能演出、06 Godot 技巧、07 质检与协作）、`tools/hd2d/`（`pixel_unify.py` 通用版、`sprite_tool.py`、`hd2d_blender.py` + `glb_qa.py`、Godot 的 `hd2d_camera_rig.gd` / `planar_reflection.gd` / `pixel_density_audit.gd` / `verify_gate.gd` / `pixel_sprite_normal.gdshader`，`selftest/run_selftest.sh` 自测）、`.claude/skills/hd2d-*`（pixel-art、blender-asset、character-sprite、camera-post、combat-skill、verify-gate 六个技能）。本项目 `demos/godot-cuihu/` 自己的脚本没有改成引用 tools/hd2d，两边是复制关系。

**Why:** 用户要求把 Blender 建模、像素美术、技能演出等做法沉淀下来，方便以后做别的 HD-2D 游戏（2026-12-20）。
**How to apply:** 改了像素密度、机位、打击感数值或管线脚本这类"规范级"东西时，同步更新对应 playbook 篇和 tools/hd2d 通用版，并跑 `tools/hd2d/selftest/run_selftest.sh`；新项目开工先读 `docs/hd2d-playbook/README.md`。
