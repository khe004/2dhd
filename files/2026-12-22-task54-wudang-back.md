# 武当后院（任务 #54）

新地图 `S05_wudang_back`：从玉虚宫高台东边的月洞门走进来 → 石板院子、厢房、药圃 → 北边石阶上丹房 → 东边崖路到悬崖静室。

截图（1280×720 实机）：`2026-12-22-wudang-back-{enter,yard,alchemy,herbs,pavilion,dusk,moon-gate}.jpg`

## 做法

- **布局**按 `assets_build/51_wudang_mountain/layout/` 的 BACK。
- **模型**：`assets_build/54_wudang_back/build_back.py` 出丹房（面宽 9 米，脊上有散烟的气楼）、厢房、攒尖亭、水井、水缸、柴堆、药圃木框、晒药架。公用的屋顶、斗栱函数拆到 `53_wudang_taiji/taiji_kit.py`。
- **地图脚本**：`scripts/region_wudang_back.gd`，用 `MountainRegion` 底子。瀑布和云海都在崖下。
- **搬家**：丹房炼丹炉、悬崖静室两个交互点和松鹤从玉虚宫搬到这里，**id 都没改**；`sect_content.json` 的 `region_ids` 加了这张图。
- **玉虚宫**：月洞门打开，旁边立「后院」路牌，铺了石板小路。

## 验证

- 新增 `--verify-wudang-back`：交互点和松鹤站位、到丹房和静室的路、13 处碰撞、镜头不挡人、换季积雪、植被贴地、月洞门来回切图、不漏节点。
- 本地 36 套门禁全部通过。
- 帧率（Kai 的 Mac，1280×720，不锁帧）：院子 103、丹房 110、静室 120。

## 还没做

- 厢房、丹房不能进。
- 药圃只是布景，采药差事以后再接。
- 彩画、铜器仍是占位贴图。

## 换正式贴图（#72，Kai 同意的方案）

- 山门、玉虚宫、后院的灰瓦、灰墙，和木柱、门窗，换成 `wd2_roof_tile`、`wd2_plaster`、`wd2_timber`、`wd2_door_lattice`、`wd2_window_lattice`。
- 大殿前高台、廊下和后院铺 `wd2_paving` 青灰方砖（`MountainKit.pave_brick`，砖缝和贴图对齐）；太极图和广场的浅色石板不变。
- 广场上站着的弟子换成练剑弟子，四式一轮，齐着练。
- 材质改名，屋瓦、白墙、铜器、木头都对上了四季配色和积雪的分类；冬天见 `2026-12-22-wudang-main-winter.jpg`。
