# 武当重做：要出图的清单（给 Gemini）

场景先用占位图，正式图同名替换即可，不用改代码。布局见 `files/2026-12-22-wudang-layout-{gate,main,back}.png`。

## 通用要求

- 像素密度 0.0175 米/像素（1 米约 57 像素），PNG，点采样，不带 mipmap，无损导入。
- 低饱和国风色调，饱和度不超过 0.62；带透明的图只用全透明或不透明，云和远山除外。
- 标"平铺"的图四方连续，明暗均匀，不画死光影方向。
- 有法线的另出一张同尺寸 `_normal.png`（OpenGL 方向）。
- 全部原创。逸剑截图只看气氛，不能描、不能裁。

## A. 通用件（最先要，三张地图都用）

放 `assets_build/51_wudang_mountain/textures/`，已有同名占位图。替换后重跑 `build_kit.py`，再更新 `demos/godot-cuihu/assets/models/wd_kit_wk_*.png`。

| 文件 | 尺寸 | 画什么 |
| :- | :- | :- |
| `wk_stone_albedo` + `_normal` | 128×128 平铺 | 石阶、石栏用的旧青白石：细麻点、水渍、淡青苔。**不要画砖缝**，缝已经在模型里 |
| `wk_rock_albedo` + `_normal` | 128×128 平铺 | 崖壁：横向层理加竖向裂隙，灰褐色。不要像一块块砌起来的石头 |
| `wk_grass_albedo` + `_normal` | 128×128 平铺 | 岩顶苔草，橄榄绿 |

## B. 地面和墙

放 `demos/godot-cuihu/assets/textures/`，每张都要 `_albedo` 和 `_normal`。

| 文件 | 尺寸 | 画什么 |
| :- | :- | :- |
| `wd2_paving` | 256×256 平铺 | 广场和院子的大方砖，每块约 0.55 米，个别缺角，缝里有草 |
| `wd2_path_stone` | 128×128 平铺 | 中轴甬道的横条石，磨得发亮，比方砖浅 |
| `wd2_wall_brick` | 128×128 平铺 | 高台挡土墙的旧砖石，带青苔。已有同名占位图，代码已接好 |
| `wd2_plaster` | 128×128 平铺 | 院墙和厢房的旧白灰墙，有雨痕 |
| `wd2_taiji` | 512×512，透明底 | 太极图，圆的直径正好 457 像素（8 米），黑白石拼成，外圈一道素石边，不要八卦字 |

## C. 建筑

同样放 `assets/textures/`，每张都要 `_albedo` 和 `_normal`。

| 文件 | 尺寸 | 画什么 |
| :- | :- | :- |
| `wd2_roof_tile` | 128×128 平铺 | 黛灰筒瓦，竖向成垄，个别瓦有苔 |
| `wd2_timber` | 128×128 平铺 | 暗朱红的柱子和梁枋，漆面有旧痕 |
| `wd2_door_lattice` | 74×149 | 一扇格扇门：上半棂条透纸，下半裙板 |
| `wd2_window_lattice` | 74×80 | 一扇槛窗，和门同一套棂条 |
| `wd2_bronze` | 128×128 平铺 | 香炉和丹炉的旧铜，暗金带绿锈 |

## D. 远景和小物

放 `demos/godot-cuihu/assets/textures/`。

| 文件 | 尺寸 | 画什么 |
| :- | :- | :- |
| `wd2_far_ridge_a`、`_b` | 1024×256，透明底，左右连续 | 远山剪影两层，水墨皴擦，下缘渐隐进雾。只要 albedo |
| `wd2_cloud_sea_a`、`_b` | 512×256，透明底，左右连续 | 崖下云海，可以半透明。只要 albedo |
| `wd2_herb_a`、`_b`、`_c` | 各 32×48，透明底 | 药圃里的三种草药，一丛一张。只要 albedo |

## E. 人物

放 `demos/godot-cuihu/assets/textures/`，原稿放 `assets_build/08_char_actions_v5/`。

| 文件 | 尺寸 | 画什么 |
| :- | :- | :- |
| `npc_wudang_drill_sheet` + `_normal` | 256×384，每格 64×96，4 列 4 行 | 外门弟子列队练剑：四行依次是正、左、右、背，每行 4 帧循环。长相、衣服、身高和 `npc_wudang_disciple_sheet.png` 一致，脚底 `foot_y=92`，按 `assets_build/08_char_actions_v5/` 的管线做 |

## 不用画的

- 匾额和路牌的字：仓库里已有 `assets_build/22_scene_signs/build_signs.py`，用书法字体出图，由场景这边做。
- 树、灌木、花草：用任务 #41 的植物库。
- 清虚道长的战斗精灵：已经是任务 #59。
