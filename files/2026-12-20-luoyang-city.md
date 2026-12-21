# 洛阳城枢纽场景（任务 #12）

分支 `claude/luoyang-city`。Phase 3A 首座枢纽城的第一版：秋日白昼的城中广场，四座地标、布告栏、古井、出城官道，
可以走动、有碰撞、地标前按 E 交互，南门留了通往黑风官道（W01）的出城锚点。

## 运行

```bash
cd demos/godot-cuihu
godot --path . -- --luoyang                      # 直接进洛阳城
godot --headless --path . -- --verify-luoyang     # 门禁
godot --path . --windowed --resolution 1280x720 -- --capture-luoyang=out.png,overview   # 视角：overview / board / wuguan / inn / plaza
```

`main.gd` 只加了 5 行：带上面任一参数启动时切到 `scenes/luoyang_city.tscn`，翠湖原流程不变。

## 布局

北侧沿街自西向东：洛水客栈（x=-10.5）、洛邑书院（x=-3）、北街牌坊（x=4）、中州武馆（x=11.5）；
布告栏在客栈和书院之间，古井在广场中央；广场 30×16 m 青石板，南面 4.4 m 宽石板官道出城。
地标配色按 `WORLD_MAP.md` 中原腹地色板：夯土褐、古瓦灰、朱门、深木。

## 资产（Blender 5.3 无头）

| 文件 | 内容 | 三角面 | 材质 |
|---|---|---|---|
| ly_paifang.glb | 三间四柱牌坊，「洛阳」匾 | 600 | 5 |
| ly_wuguan.glb | 夯土院墙 + 朱门门楼「中州武馆」+ 院内正厅 | 1070 | 8 |
| ly_shuyuan.glb | 粉墙格窗厅堂「洛邑书院」 | 412 | 7 |
| ly_inn.glb | 两层客栈「洛水客栈」，回廊、腰檐、酒旗「客栈」 | 878 | 8 |
| ly_notice_board.glb | 带披檐的布告栏 | 180 | 4 |
| ly_well.glb | 八角井栏 + 辘轳架 | 202 | 3 |
| ly_ground.glb | 广场、官道、夯土地、路缘 | 72 | 3 |

- 脚本：`assets_build/12_luoyang/gen_textures.py`（程序化像素贴图，匾额文字用系统宋体二值化，不引入外部素材）、
  `build_luoyang.py`（建模 + 导出）、`render_preview.py`（预览图 `assets_build/previews/luoyang_preview.jpg`）。
- UV 全部按 0.0175 m/px 投影，匾额 / 告示贴图按实物尺寸 × 57 px/m 出图；7 个 GLB 全部 `[GLB_QA_PASS]`。
- Godot 里所有世界材质走 `world_season_pbr`，推成秋季权重；灯笼、格窗走发光材质，点采样、关 mipmap。
- 复用翠湖的木桶、木箱、柳树、竹丛点缀街面。

## 门禁 `--verify-luoyang`（31 项）

地标齐全、5 块匾额材质、像素密度（37 张贴图全在 0.7~1.45 倍）、点采样、秋季权重、5 个交互点、布告栏提示和内容、
空地不出提示、出城锚点和信号、出生点有地面、6 处碰撞（客栈 / 书院 / 武馆 / 布告栏 / 古井 / 牌坊柱，要求先走动再被挡）、
广场东界、官道尽头、空地可走、镜头跟随。全套 `scripts/run_checks.sh` 9 项全部通过。

## 和其他任务的衔接

- **#5 WorldRouter（PR #12）**：侠客在洛阳需要换一张可走高度表、关掉翠湖的座位和木桩交互。PR #12 给 `player_controller.gd`
  加了 `walkable_height_provider` 和 `t01_native_interacts_enabled` 两个钩子，本分支逐行照搬了它对这个文件的改动，
  两个 PR 谁先合都不会冲突。接入路由时连 `LuoyangCity.portal_requested(route_id, spawn_id)`，出生点用 `Spawn_south_gate` / `Spawn_plaza`。
- **拜师、书院、客栈、悬赏玩法**：交互点现在只弹占位对白，后续任务接 `interaction_triggered(point_id)`。

## 已知不足

- 牌坊后面的北街和远景还是空地，天空被雾压成暖灰；下一步可以补远景城墙、街巷剪影和行人 NPC。
- 灯笼点光白天很弱，夜景要等昼夜系统接入。

## 截图（1280×720）

- `files/2026-12-20-luoyang-overview.png` 全景
- `files/2026-12-20-luoyang-board.png` 布告栏交互
- `files/2026-12-20-luoyang-wuguan.png` 武馆门楼
- `files/2026-12-20-luoyang-inn.png` 客栈
