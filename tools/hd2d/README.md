# tools/hd2d：HD-2D 可复用工具

不依赖本项目路径和资产名，复制到别的仓库就能用。每个工具的原理和数值见 [`docs/hd2d-playbook/`](../../docs/hd2d-playbook/README.md)。

| 路径 | 是什么 | 在哪跑 |
| :- | :- | :- |
| `pixel/pixel_unify.py` | 场景贴图统一到 0.0175 m/px（2 的幂缩放）+ 国风调色 + 无抖动量化，幂等 | Python 3（numpy、Pillow） |
| `pixel/plaque_tool.py` | 毛笔字匾额 / 招牌 / 路牌贴图，按实物尺寸出图，字体（SIL OFL）在 `pixel/fonts/` | Python 3（numpy、Pillow） |
| `sprite/sprite_tool.py` | 角色精灵：品红抠图、切帧、统一缩放与脚底锁线、锁调色板、OpenGL 法线、Scale2x | Python 3（numpy、Pillow、scipy） |
| `blender/hd2d_blender.py` | Blender 建模辅助：引擎坐标转换、按像素密度出 UV、像素 PBR 材质、贴图写入顺序、GLB 导出参数 | Blender 5.3 里 `import` |
| `blender/glb_qa.py` | GLB 数值质检：面数、材质数、非流形、接地、Closest 采样、色彩空间、**像素密度** | `blender --background --python` |
| `godot/pixel_sprite_normal.gdshader` | 角色精灵着色器：Y 轴公告板、法线、帧格、1px 轮廓辉光、受击闪白 | Godot 4.7 |
| `godot/pixel_density_audit.gd` | 场景像素密度审计（门禁 + 给 pixel_unify.py 导出 JSON） | Godot 4.7 |
| `godot/hd2d_camera_rig.gd` | 探索跟随机位 + 景深跟焦 + 技能骤降平视切镜 + 方向震屏 | Godot 4.7 |
| `godot/planar_reflection.gd` | 水面实时平面倒影 + Layer 1/2 视觉层约定 | Godot 4.7 |
| `godot/verify_gate.gd` | 无头门禁模板（`[XXX_OK]` / `[XXX_VERIFY_PASS]` 约定） | Godot 4.7 |
| `selftest/run_selftest.sh` | 上面所有工具的自测（找不到 Blender / Godot 就跳过那一段） | bash |

```bash
tools/hd2d/selftest/run_selftest.sh          # 改了工具之后跑一遍
python3 tools/hd2d/pixel/pixel_unify.py -h
python3 tools/hd2d/sprite/sprite_tool.py -h
```

Godot 脚本复制进工程后让编辑器生成 `.uid` 一起提交。这些脚本是从 `demos/godot-cuihu/` 里抽出来的通用版，
本项目自己的 `scripts/` 没有改成引用它们（避免动已有系统），新项目直接用这里的版本。
