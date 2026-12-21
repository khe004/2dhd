# 洛阳城第一版（任务 #12）

分支 `claude/luoyang-city`。Phase 3A 首座枢纽城的第一版：秋日白昼的城中广场，四座地标、布告栏、古井、出城官道，
可以走动、有碰撞、地标前按 E 交互，南门留了通往黑风官道（W01）的出城锚点。

## 运行

```bash
cd demos/godot-cuihu
godot --path . -- --luoyang                      # 直接进洛阳城
godot --headless --path . -- --verify-luoyang     # 门禁
godot --path . --windowed --resolution 1280x720 -- --capture-luoyang=out.png,overview   # 视角：overview / board / wuguan / inn / plaza
```

（第一版最初是独立场景，按审查意见已改成主场景里的 WorldRouter 区域，见下文「接入 WorldRouter」。）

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

## 门禁 `--verify-luoyang`（39 项）

地标齐全、5 块匾额材质、像素密度（54 张贴图全在 0.7~1.45 倍）、点采样、秋季权重、5 个交互点、布告栏提示和内容、
空地不出提示、出城锚点和信号、出生点有地面、6 处碰撞（客栈 / 书院 / 武馆 / 布告栏 / 古井 / 牌坊柱，要求先走动再被挡）、
广场东界、官道尽头、空地可走、镜头跟随。全套 `scripts/run_checks.sh` 9 项全部通过。

## 和其他任务的衔接

- **#22 接入 WorldRouter（依赖 #5 / PR #12）**：侠客在洛阳需要换一张可走高度表、关掉翠湖的座位和木桩交互。PR #12 给 `player_controller.gd`
  加了 `walkable_height_provider` 和 `t01_native_interacts_enabled` 两个钩子，本分支逐行照搬了它对这个文件的改动，
  两个 PR 谁先合都不会冲突。
- **拜师、书院、客栈、悬赏玩法**：交互点现在只弹占位对白，后续任务接 `interaction_triggered(point_id)`。

## 试玩反馈与修正

- 按 E 没有对白：侠客脚本的 `_unhandled_input` 先收到 E 并吃掉了它（翠湖的落座 / 木桩交互）。洛阳改用 `_input` 处理 E，门禁改成模拟真实按键（`key_e_opens_dialog_*`）。
- 景深太浅、能看清的范围太小：城里焦点带改成侠客前 7 m 到后 12 m，虚化强度从 0.24 降到 0.12，加了门禁 `dof_focus_band_wide_enough`。

## 周边补景（Kai：广场周围太荒）

广场以外按 `docs/LUOYANG_MAP.md` 摆满了景，侠客仍只能在广场和南大街里走：
- 新增 4 个 GLB：`ly_house_a`（平房民居）、`ly_house_b`（两层铺面）、`ly_wall_seg`（10 m 城墙段）、`ly_city_gate`（城门楼），全部 `[GLB_QA_PASS]`。
- 地面扩到全城，十字主街铺到城门；9 m 网格摆约 42 座民居，朝向最近的主街；城墙一圈 + 南 / 北 / 东三座城门；行道树、城外竹柳；南大街两侧铺面和灌木。
- 镜头所在的广场南侧不放高物体，避免挡住侠客。新门禁 `backdrop_city_dressing`（luoyang 共 36 项）。

## 角色透视（Kai：主角被房子挡住看不见）

- 原因是南大街第一排铺面离广场太近，侠客在广场两侧时，铺面正好挡在镜头和侠客之间。现在铺面整栋挪到相机身后（z ≥ 21.5），
  并加了门禁 `backdrop_houses_never_block_camera`，会扫描整个可走区，检查补景不挡视线。
- 井、牌坊柱、布告栏这类必须挡的，侠客被挡住的部分显示半透明青色剪影和亮描边，做成了通用件：
  `scripts/occlusion_silhouette.gd` + `shaders/occlusion_silhouette.gdshader`（门禁 `hero_occlusion_silhouette`）。
  截图见 `files/2026-12-20-luoyang-occluded.png`。

## 交叉审查修正（PR #9 评论）

- 变基到最新 master（含 #4 音频、#5 对话与 WorldRouter、#6 战斗机位），`ALL_CHECKS` 合并为 10 套。
- WorldRouter 契约：`C01_luoyang_city` 段补了出生点 `from_east_road`（南门内）/ `plaza` 和出城口 `portal_south_gate_to_heifeng` → `T02_heifeng_road_proto` 的 `from_west`，门禁 `world_regions_contract` 校验两边一致。
- E 键只在有交互点或对白时才吃掉，侠客 `controls_locked` 时不响应；字体回退链改用主干 `CuihuHUD.CJK_FONT_NAMES`。
- 剪影：描边只在当前帧格采样、颜色降饱和、节点移除时摘掉 next_pass；手册注明翠湖倒影相机的注意事项。
- 模型：客栈西移让出酒旗和书院檐口的空隙；书院匾挂到前檐外侧，正常视角不被挡；武馆匾挂在朱柱前面，后厅柱顶压到瓦下；
  客栈门洞补深色板壁；城墙按实际长度铺满并包住转角；标题加半透明底卡。

## 后续拆分（Kai：洛阳太大，这一版算第一版）

全城规划和内景分批见 [`docs/LUOYANG_MAP.md`](../docs/LUOYANG_MAP.md)。

| # | 内容 |
|---|---|
| 17 | 远景细化：更多民居样式、城楼细节、远山天际线、天空与雾色 |
| 18 | 北街：威远镖局、六扇门、布庄、药铺、铁匠铺门面 |
| 19 | 第一批内景：武馆演武院、客栈大堂、书院讲堂 |
| 20 | 东市与街市生活：摊贩街、茶楼门面、行人、秋叶、环境声（依赖 #14、#4） |
| 21 | 西坊与夜间暗市：民居巷、昼夜光照、暗市入口 |
| 22 | 接入 WorldRouter，南门出城到黑风官道（依赖 #5） |

## 截图（1280×720）

- `files/2026-12-20-luoyang-overview.png` 全景
- `files/2026-12-20-luoyang-board.png` 布告栏交互
- `files/2026-12-20-luoyang-wuguan.png` 武馆门楼
- `files/2026-12-20-luoyang-inn.png` 客栈
- `files/2026-12-20-luoyang-south-gate.png` 南大街
- `files/2026-12-20-luoyang-occluded.png` 侠客站在井后，被挡部分显示剪影

## 接入 WorldRouter（协调决定：统一走主场景区域切换）

武当（PR #13）和 GameState（PR #14）都挂在主场景里，`change_scene_to_file` 会把它们丢掉，所以洛阳改成和黑风官道一样的动态区域：

- `scripts/region_luoyang_city.gd`（`RegionLuoyangCity`）：`build(player)` 搭地标、补景、碰撞、灯笼和对白框，返回世界 / 植被材质交给 `AtmosphereSystem`；
  离开时整棵释放，剪影节点挂在区域下，跟着释放并摘掉 `next_pass`。
- `world_router.gd`：`C01_luoyang_city` 可进入；进城时藏起翠湖水面、池底、远山和荷塘（洛阳地面和水面同在 y = 0）；
  新增 `get_nearby_region_point` / `interact_region_point` / `region_point_triggered`，`active_region_script_ref` 不再绑死 T02 类型。
- `dialogue_quest_manager.gd`：[E] 仲裁多一类 `region_point`，武馆 / 书院 / 布告栏 / 客栈的提示和按键都走对话管理器，`luoyang_city` 不再自己拦 E。
- `world_regions.json`：C01 的 `scene_path` 指向区域脚本；南门出城口和 T02 西端路碑都打开，两边互通；新增区域级 `camera_dof`，
  `main.gd` 的跟随机位读它（洛阳焦点带更宽）。
- `main.gd`：去掉换场景；`--luoyang` 启动后直接进城（调试捷径），`--verify-luoyang` / `--capture-luoyang=` 由 `scripts/luoyang_verify.gd` 实现。
- `dialogue_world_verify.gd`：西端路碑从“提示未开放”改成“进城再回来”。
- 门禁 46 项：新增进城 / 出城 / 回城、离城释放剪影、战斗藏城、来回切零节点泄漏。截图里的 HUD 现在是主场景的正式 HUD。
