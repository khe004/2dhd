# 武当地面、建筑、远景贴图，练剑弟子和清虚道长（#72、#70、#59）

原稿由 agy（Gemini Neon）按文字生成；两个人物只用本项目自己的精灵表当参考图，锁长相。脚本可重跑，提示词在各目录的 `PROMPTS.md`。

| 任务 | 脚本 | 成品 |
| :- | :- | :- |
| #72 | `assets_build/72_wudang_scene_art/make_scene_art.py` | `wd2_*`：方砖、条石、墙砖、灰墙、瓦、木、铜、门、窗、太极图、草药三种、远山两层、云海两层 |
| #70 | `assets_build/70_wudang_drill/make_drill.py` | `npc_wudang_drill_sheet/_normal.png` |
| #59 | `assets_build/59_qingxu_combat/make_qingxu.py` | `enemy_wudang_qingxu_{walk,combat}_*`、两张头像、`wudang_enemy_sprites.json` 一条 |
| #45 补 | `assets_build/45_luoyang_citizens/process_citizen_sprites.py` | 行脚武者、大妈背面立正帧两脚放平 |

看效果：`godot --windowed --resolution 1280x720 --path . -- --capture-mountain-kit=out.png,court`，视角可换 `herbs`、`vista`、`drill`、`qingxu`。
样板院用方块搭，只给看贴图；正式场景由 #53、#54 建模接入。远景要放在离镜头 50 米以上，景深会自然虚掉。

截图：`2026-12-22-task72-{court,herbs,vista}.jpg`、`2026-12-22-wudang-{drill,qingxu,qingxu-battle}.jpg`。
