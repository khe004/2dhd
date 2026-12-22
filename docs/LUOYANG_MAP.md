# 洛阳城平面规划（第二版，重做用）

状态：布局图待 Kai 确认（看板 #60）。确认之前不建模，**游戏里现在还是第一版**（一整张图，`region_luoyang_city.gd` 加北、东、西三块）。
第一版平面见 [`images/luoyang_map.png`](images/luoyang_map.png)，文字说明在本文件的 git 历史里。

重做的原因是试玩意见 17、26、27：太荒太方正、像水泥地；能进的建筑门要朝屏幕、门牌要醒目；城里要有小的高低层次。

![洛阳总图](../files/2026-12-22-luoyang-layout-0-overview.jpg)

## 1. 拆成五张地图

| 图 | 区域 id | 内容 | 任务 |
| :- | :- | :- | :- |
| [定鼎门外](../files/2026-12-22-luoyang-layout-1-south.jpg) | `C01_ly_south_gate`（新） | 护城河、石桥、城门楼、歇脚茶棚、等着进城的货车 | #62 |
| [中央广场和南大街](../files/2026-12-22-luoyang-layout-2-city.jpg) | `C01_luoyang_city`（不变） | 客栈、书院、武馆、布告栏、古井、牌坊 | #62 |
| [北街](../files/2026-12-22-luoyang-layout-3-north.jpg) | `C01_ly_north`（新） | 布庄、药铺、镖局、六扇门、铁匠铺、北邙门 | #63 |
| [东市](../files/2026-12-22-luoyang-layout-4-east.jpg) | `C01_ly_east`（新） | 茶楼、四个摊子、漕渠码头、嵩阳门 | #64 |
| [西坊](../files/2026-12-22-luoyang-layout-5-west.jpg) | `C01_ly_west`（新） | 当铺、杂货铺、民居、窄巷、暗市的门 | #64 |

每张图各用自己的原点，x 向东、z 向南、单位米。尺寸、台阶、站位、出入口都在
`assets_build/60_luoyang_layout/layout_data.py`，建模时直接从那里取数。

## 2. 布局规矩

- 镜头固定朝北，所以有用的铺面都在街道北侧、门朝屏幕；朝侧面的房子只当街景。
- 街道南侧只放矮东西：石栏、花坛、石灯、货推车、水面。
- 匾额挂在檐口外面，不贴在檐下的墙上，不然会被屋檐挡住。
- 每家铺子有 0.3 到 1.2 米高的台基和踏步；广场比街面低 0.45 米，南大街再低 0.6 米，码头比街面低 1.2 米。
- 地面分浅暖的主路和灰冷的路边两种，墙根、栏杆脚、路边成簇种植物，不留大片空草皮。复用 `PlantBeds`、`GroundBlend` 和武当的瓦、墙、木料贴图；铺面的门窗用洛阳自己的 `shop_door`、`shop_window`。
- 街两头的街景、地面和植物要再往外铺约 14 米，人走到头时屏幕边上不露底。
- 每个摊子必须有摊主；没有摊主的地方只放货箱、推车、酒坛。

## 3. 交互点（id 全部不变）

坐标是所在新图里的 (x, z)。

| id | 名称 | 新图 | 位置 |
| :- | :- | :- | :- |
| `inn` | 洛水客栈 | 中央广场 | (-20.0, -5.9) |
| `shuyuan` | 洛邑书院 | 中央广场 | (-9.0, -6.6) |
| `notice_board` | 布告栏 | 中央广场 | (5.7, -3.8) |
| `wuguan` | 中州武馆 | 中央广场 | (13.2, -6.0) |
| `cloth_shop` | 织锦布庄 | 北街 | (-30.9, -5.0) |
| `apothecary` | 回春药铺 | 北街 | (-21.6, -5.0) |
| `escort_bureau` | 威远镖局 | 北街 | (-10.1, -5.1) |
| `north_gate` | 北邙门 | 北街 | (0.0, -12.2) |
| `liushanmen` | 六扇门衙署 | 北街 | (11.0, -6.2) |
| `blacksmith` | 百炼铁匠铺 | 北街 | (24.4, -5.0) |
| `stall_fruit` | 果蔬摊 | 东市 | (-26.6, -3.0) |
| `stall_snack` | 点心摊 | 东市 | (-21.6, -3.0) |
| `teahouse` | 清茗茶楼 | 东市 | (-10.7, -5.6) |
| `stall_curio` | 古玩字画摊 | 东市 | (4.6, -3.0) |
| `stall_silk` | 绸布香囊摊 | 东市 | (9.8, -3.0) |
| `east_gate_locked` | 嵩阳门 | 东市 | (21.0, -7.6) |
| `west_pawnshop` | 恒通当铺 | 西坊 | (20.5, -5.0) |
| `west_grocer` | 西坊杂货铺 | 西坊 | (9.6, -5.0) |
| `west_lane_arch` | 窄巷口 | 西坊 | (0.0, -3.8) |
| `west_courtyard` | 民居院门 | 西坊 | (-11.0, -5.0) |
| `dark_market_gate` | 暗市的门 | 西坊 | (0.0, -20.2) |

三处内景（`C01_ly_wuguan_yard`、`C01_ly_inn_hall`、`C01_ly_shuyuan_hall`）不动，只改广场这边的门口位置，
出生点名字 `from_wuguan`、`from_inn`、`from_shuyuan` 不变。

## 4. 人物站位

- #45 的十个人物都有位置：四个摊主在东市各守各的摊；大爷、大妈、读书人、武者、行商、妇人在广场和东市，定鼎门外的茶棚也有一位行商。
- 旧的七个路人（`npc_civ_*`）分到五张图里走动。图上的位置是首版，同一屏不出现两个一样的人。
- 守城兵丁和捕快现在用 `npc_civ_06` 占位，同一屏会重样，要新画（见 [`SCENE_ART_SPEC.md`](SCENE_ART_SPEC.md) 第 5 节）。
- 暗市接引人照旧只在夜里出现。

## 5. 旧存档和出入口

- 旧存档里的洛阳都记成 `C01_luoyang_city` 加旧坐标，直接读的话人会落到新地图别的地方。所以换图时**给洛阳存档记布局版本，旧的先换算一次**：
  1. **先判东西，再判北**：旧坐标 x < -15 送西坊入口，x > 15 送东市入口，剩下的 z < -9 送北街入口，其余送广场 `plaza`。
     顺序不能反，西坊窄巷和暗市门口的 z 也小于 -9，先判北会把人送错。
  2. 换算要在 `WorldRouter.restore_region` 之前做，并且**删掉旧的 `pos`**。不然 `SaveManager._apply_world` 发现旧坐标在新图里也站得住，
     会把人从入口又挪过去。
  3. 目标新图还没进 `PLAYABLE_REGIONS` 时先不换算到那里，否则读档会被退回翠湖驿站。没做完的方向先送 `plaza`，那块合并时再改过去。
  4. 门禁里广场、北街、东市、西坊街面、暗市门口各放一份旧存档。
- `from_east_road` 保留，放在南大街南端，改由定鼎门外进城时使用。
- 要改的旧出入口：黑风官道的 `portal_west_worldmap` 改去 `C01_ly_south_gate` 的 `from_road`；
  洛阳的 `portal_south_gate_to_heifeng` 改去 `C01_ly_south_gate` 的 `from_city`，再由定鼎门外南口回黑风官道的 `from_west`。
  `luoyang_verify.gd` 和 `dialogue_world_verify.gd` 里写死“官道直通洛阳城”的断言要一起改。
- 新出生点的名字：

  | 图 | 出生点 |
  | :- | :- |
  | 定鼎门外 | `from_road`、`from_city` |
  | 中央广场 | `plaza`、`from_east_road`、`from_wuguan`、`from_inn`、`from_shuyuan`（都是旧名），新加 `from_north_street`、`from_east_market`、`from_west_quarter` |
  | 北街、东市、西坊 | 各一个 `from_city` |
- 三块街区分几次合并。没做完的方向先接旧场景，等那块合并再切过去，保证每次合并后都走得通。
- 头一次走到定鼎门外，镜头抬起看一眼城楼，用现有的演出系统。

## 6. 以后要进的建筑

镖局（接镖、后院镖车）、六扇门（公堂、悬赏榜）、茶楼（说书）、暗市（地下集市）、西坊民居小院。门口都留了地方，这次不做内景。

## 7. 改布局怎么做

```bash
cd assets_build/60_luoyang_layout
python3 layout_data.py      # 改完数据先写出 layout.json
python3 check_layout.py     # 默认镜头下有没有东西挡住人、每个交互点和出入口走不走得到
godot --path <空工程> -s graybox.gd --resolution 1280x720 -- <layout.json 绝对路径> <仓库根目录> <灰模输出目录>
python3 draw_plan.py <灰模输出目录> ../../files
```

`check_layout.py` 用盒子近似房子和树，查三件事：脸有没有被挡、交互点和出入口走不走得到、有没有断缝和走不进去的孤岛。
花坛里的灌木没算进去。正式模型进游戏后仍要在默认镜头下重扫遮挡。
