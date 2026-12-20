# Godot 4.7 v8《逸剑风云决》级棋盘回合制演武战斗系统交付报告

> 关联任务：`tasks.md` 第 1 项 ｜ 引擎：**Godot 4.7.2 Forward+ / Metal**（`/Users/kaihe/projects/2dhd/demos/godot-cuihu/`）｜ 回归门禁：**5 套全绿 192/192**（既有 4 套 146/146 零回归 + 新增 `--verify-battle` **46/46**）

---

## 1. 系统架构总览

```mermaid
flowchart TB
    Main["scripts/main.gd<br/>探索/演武双态切换 & 0.4s 上下墨幕暗角转场"]
    Explore["探索模式<br/>ExploreWoodDummy (Layer 1) + Layer1_Lower 圆柱碰撞<br/>靠近 [E] 演武切磋 / 全局 [B] 键 / HUD 按钮"]
    Shared["全局共享底座<br/>WaterSystem (Y=0 平面倒影) + AtmosphereSystem (四季/天气/微风/昼暮)<br/>CuihuWater + PondBed + DistantInkMountains + WorldEnvironment"]
    BM["scripts/battle_manager.gd<br/>ATB 集气引擎 · 6 槽武学 · 正/侧/背击判定 · AI/反击 · 剑阵/穿云 VFX"]
    Stage["scripts/battle_stage.gd<br/>同源翠湖演武坪 (12×7 Y=0.72 青石场 + 茶楼/垂柳/青竹/湖面 + 3/4 战棋机位)"]
    Grid["scripts/battle_grid.gd + shaders/battle_grid.gdshader<br/>无常驻杂线 · 内缩圆角格板 Y=0.735 · BFS 占格挖空 · A* 光点 · 淡金朝向标"]
    Unit["scripts/battle_unit.gd<br/>清风剑客 (全动作精灵+QiAuraVFX+残影) & 品字阵 3 木桩 (受击/破损/碎木)"]
    HUD["scripts/battle_hud.gd<br/>1:1 古风战棋 HUD (6 倾斜宣纸卡/5×5 AOE 示意图/敌方镜像卡/竖排招式大字/双菱形钮)"]

    Main --> Explore
    Main --> BM
    Main --> Shared
    BM --> Stage
    BM --> Grid
    BM --> Unit
    BM --> HUD
    Stage -.->|world_season_pbr / 灯笼 / 荷花 / 舟| Shared
    Unit -.->|Layer 1 精灵/剑气/五层斗气入湖倒影| Shared
```

---

## 2. 新增与改动文件清单

### 新增核心模块（6 个文件）
| 文件 | 职责与核心特性 |
| :--- | :--- |
| [shaders/battle_grid.gdshader](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/shaders/battle_grid.gdshader) | 基于 `MultiMesh INSTANCE_CUSTOM` 的内缩圆角半透明格板着色器（无常驻全屏网格线），支持雾蓝移动、古金射程、朱红 AOE、冰青轻功、金玉自身五态与冬雪/暮色自适应对比 |
| [scripts/battle_stage.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/battle_stage.gd) | 同源翠湖演武坪：12×7（`1.10m` 格，顶面 `Y=0.72`）青石演武场（复用 `world_season_pbr` 自动雨湿/覆雪）、水下基座严格 Layer 2、后景复用 `teahouse.glb`（4 盏摇曳红灯笼与暖窗）、双垂柳、12 簇青竹、湖岸石阶、系泊木舟与四季荷塘；含 3/4 战棋机位（WASD 平移、滚轮缩放、大招推镜特写与震屏、冬暮前补光） |
| [scripts/battle_grid.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/battle_grid.gd) | 12×7 坐标互转与射线拾取、BFS 曼哈顿可达格（自动挖空敌/友/障碍占格）、A* 绕障寻路与路径发光菱形光点、目标格双环准星、单位脚下 `Y=0.742` 淡金朝向三角标（与木桩前伸木臂 1:1 对齐） |
| [scripts/battle_unit.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/battle_unit.gd) | 战斗单位实体：清风剑客完整复用 walk/run/combat/channel 精灵+切线法线+v7 五层 `QiAuraVFX`+轻功冰青残影；3 具木桩复用 `wood_dummy_{sheet,normal}.png`（`Col 0` 待机/`Col 1` 轻击/`Col 2` 重击/`Col 3` 破损）+ Layer 1 碎木粒子；内置精确正面/侧击/背击几何判定 |
| [scripts/battle_manager.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/battle_manager.gd) | ATB 集气驱动纯回合制总控：同回合先移后打、6 槽武学完整执行与 CD/真气、翠湖剑阵五柄灵剑+八卦法阵 3D 特效、游龙穿云贯穿剑光、`站桩切磋/木人反击` 切换、`手动/自动` AI、`x1/x2` 倍速、`0.4s` 上下墨幕暗角转场及确定性截图钩子 |
| [scripts/battle_hud.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/battle_hud.gd) | 1:1 对照《逸剑风云决》p=70 布局的古风战棋 HUD：左上墨底信息、右上古铜金双菱形 `手动`/`x1(x2)` + 模式/四季天气钮、左下菱形 `portrait_swordsman.png` + 气血/真气/Buff/属性、中下 6 张微斜黑边宣纸招式卡 + 悬停深墨详情卡（内置程序绘制 `5×5` 红格迷你 AOE 示意图）、品字形圆形 `调息(Z)/重开(R)/撤离(X)`、右下动态镜像敌方卡（`portrait_dummy.png` + 朝向 + 实时预估伤害与背击/侧击标签）、头顶双细条与行动者 `◇` 指针、粗黑描边浮动伤害、右侧竖排黑底白字招式大字与红印 |

### 既有文件最小化集成（5 个文件，零破坏既有契约）
| 文件 | 改动摘要 |
| :--- | :--- |
| [scripts/collision_builder.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/collision_builder.gd) | 在中岛青石广场空位 `Vector3(-0.08, 0.72, 0.86)` 注册 `Layer1_Lower/ExploreWoodDummyCol` 圆柱碰撞（半径 `0.19m`），经核验完全避开 `--verify-collision` 全路线与 `--verify-actions` 疾跑段 |
| [scripts/atmosphere_system.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/atmosphere_system.gd) | 新增 `register_battle_stage()`、`register_battle_vfx()` 与 `set_battle_mode()`，同步演武坪地面覆雪/雨湿、屋檐灯笼摇曳、木舟、四季荷花与防雪遮罩，同时保持探索数组原封不动 |
| [scripts/player_controller.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/player_controller.gd) | 新增 `battle_interact_requested` 信号、`is_near_explore_dummy()` 靠近触发 `[E] 演武切磋` 及战时 `controls_locked` 输入锁 |
| [scripts/hud.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/hud.gd) | 右上控制栏增设金色 `B 演武` 按钮（`MOUSE_FILTER_STOP`），底栏补充 `B 演武` 与 `E 饮茶/木桩` 提示 |
| [scripts/main.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/main.gd) | 放置探索木桩（Layer 1）、挂载 `BattleManager`、接入 `B`/`E` 双入口与完整退战状态恢复、新增 `--verify-battle`（46 项断言）与 5 组 CLI 截图钩子 |

---

## 3. 战斗数值、6 槽武学与操作按键表

### 单位配置（我方 vs 品字阵 3 具木桩）
| 单位 | 初始格 | 朝向 | 气血 | 真气 | 攻 / 防 / 速 / 移 | 定位特性 |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **清风剑客** | `(3, 3)` | 东 → | `1200` | `300` | `148 / 58 / 135 / 4` | 主控侠客，支持 6 招 + 三色斗气继承 |
| **青木练功桩** | `(7, 3)` | 西 ← | `600` | — | `85 / 32 / 96 / 0` | 品字前锋中坚桩 |
| **铁箍重木桩** | `(9, 1)` | 西 ← | `950` | — | `108 / 66 / 72 / 0` | 右上高防重型桩（体型 1.08× + 寒铁微光） |
| **疾风转木桩** | `(9, 5)` | 西 ← | `520` | — | `94 / 28 / 144 / 0` | 右下高速旋击桩（反击射程 3 格） |

### 6 槽武学与方位倍率
- **方位伤害判定**：正面 `100%`（`1.00×`）｜ **侧击 `+15%`**（`1.15×`）｜ **背击 `+30%`**（`1.30×`）
- **真气护体增伤**：开启「运功聚气」后 3 回合内全体伤害 **`+25%`**，且剑招与剑阵自动继承 `V` 键切换的三色功法（碧海青莲 / 紫霄玄功 / 纯阳金罡）。

| 键位 | 招式 | 消耗 / 回复 | CD | 射程 | AOE 形态 | 效果说明 |
| :---: | :--- | :---: | :---: | :---: | :---: | :--- |
| `1` | **青锋直刺** | `0` / `+25 真气` | `0` | 1 格 | 单体 1×1 | `1.00×` 精准直刺并回气 |
| `2` | **游龙穿云** | `35 真气` | `1` | 3 格 | 直线 1×3 穿透 | `1.32×` 穿透长虹剑光，部分破防 |
| `3` | **翠湖横扫** | `50 真气` | `2` | 2 格 | 前方 3×2 扇面 | `1.45×` 强化宽幅月牙剑气横扫 6 格 |
| `4` | **翠湖剑阵** | `90 真气` | `3` | 3 格 | 3×3 九宫格 | `1.95×` 绝式：微推镜 + 八卦法阵 + 五柄灵剑齐落 + 震屏 |
| `5` | **踏雪无痕** | `30 真气` | `2` | 4 格空地 | 单格瞬跃 | 冰青残影瞬跃绕背，获「轻身 移+2」(2 回合)，**不结束本回合行动** |
| `6` | **运功聚气** | `0` / `+80 真气` | `2` | 自身 | 自身 1×1 | 催动 v7 五层斗气，回血 `220` + 增伤 `+25%`(3 回合) |

### 完整按键表
| 场景 | 按键 / 交互 | 功能 |
| :--- | :--- | :--- |
| **探索模式** | `E`（靠近广场木桩）/ `B` / 点击 `B 演武` | 触发 `0.4s` 上下墨幕暗角转场进入翠湖演武坪 |
| **演武棋盘** | `左键` 蓝格 / `左键` 目标格 | 沿 A* 路径疾步走位 / 释放选中招式（支持同回合先移后打） |
| **演武棋盘** | `1`–`6` 或点击倾斜招式卡 | 选招进入金黄射程 + 朱红 AOE 预览（悬停弹深墨 5×5 AOE 详情卡） |
| **演武棋盘** | `右键` / `Esc` | 取消选招返回蓝格走位（未选招时右键/中键拖动平移镜头） |
| **演武镜头** | `WASD` / `滚轮` / `F` | 平移镜头 / 俯角缩放 / 景深开关 |
| **演武功能** | `Z` / `R` / `X`（或 `B`） | 调息回血气结束回合 / 重开演武 / 撤离返回翠湖探索 |
| **实时联动** | `V` / `C` / `T` / `L` / 右上菱形钮 | 切三色功法 / 四季 / 天气 / 昼暮 / 切换 `手动↔自动`、`x1↔x2`、`站桩↔反击` |

---

## 4. 全量回归门禁验证日志（192 / 192 全绿）

执行命令：
```bash
GODOT=/opt/homebrew/bin/godot
PROJ=/Users/kaihe/projects/2dhd/demos/godot-cuihu
$GODOT --headless --path "$PROJ" --import
$GODOT --headless --path "$PROJ" -- --verify-collision
$GODOT --headless --path "$PROJ" -- --verify-actions
$GODOT --headless --path "$PROJ" -- --verify-atmosphere
$GODOT --headless --path "$PROJ" -- --verify-qi-aura
$GODOT --headless --path "$PROJ" -- --verify-battle
```

| 门禁套件 | 通过数 / 总数 | 核心覆盖内容 | 状态 |
| :--- | :---: | :--- | :---: |
| `--import` | `0` 报错 | 全工程场景、脚本、着色器与 v8 美术资产无损导入 | **PASS** |
| `--verify-collision` | **34 / 34** | 既有全路线连通 + 14 项零穿模推挤（探索木桩零阻挡） | **PASS** |
| `--verify-actions` | **39 / 39** | 疾跑、拔收剑、连招剑气、慢品茶、安全起身零回归 | **PASS** |
| `--verify-atmosphere` | **36 / 36** | 默认微风、四季 × 天气正交、防雪遮罩、Layer 2 粒子零回归 | **PASS** |
| `--verify-qi-aura` | **37 / 37** | 五层 Layer 1 斗气、三色切功法、1.18× 强化剑气、平滑收功零回归 | **PASS** |
| `--verify-battle`（新增） | **46 / 46** | 探索木桩碰撞与提示、进退战 100% 还原、共享四季/雨雪/昼暮同步、12×7 坐标/Y=0.735、BFS 占格挖空、A* 绕障光点、同回合移+打、6 招射程/AOE/CD、轻功不耗行动、正/侧/背击倍率(`130 < 150 < 170`)、运功回血+25%增伤(`130->163`)+V 切三色、5×5 迷你 AOE 卡、手动/x2 菱形钮、木人反击扣血、破损 `Col 3`、胜负判定与重开 | **PASS** |

---

## 5. Metal 1280×720 实机审图与视觉精修记录

全部 5 张实机验收图已通过 `--windowed --resolution 1280x720` Metal Forward+ 渲染输出，并逐张经 `read_file` 人工审图完成 1 轮针对性视觉精修：

### 视觉精修对比记录（Round 1 -> Final）
1. **冬暮木桩剪影偏暗修复**（`battle-winter-dusk.png`）：首轮审图发现冬暮环境下背光侧 3 具木桩偏暗近黑；新增前排低位暖光石灯（`BattleSouthLanternL/R`）与暮色自适应前补光（`BattleDuskFrontFill`），复审后 3 具木桩木纹、麻绳与红靶心在雪夜中清晰温润，且右上灯笼移至 `x=5.35` 彻底避开铁箍重木桩头顶。
2. **翠湖剑阵五柄灵剑重塑防裁切**（`battle-ult-cast.png`）：首轮审图发现外侧灵剑剑柄触顶裁切且光柱过宽泛白；重塑修长古剑刃 + 独立古铜金莲瓣护手/剑柄/菱形剑首网格（高 `1.92m`），调优法阵发光增益，复审后 5 柄灵剑从剑尖到剑首 100% 完整落框、八卦阵纹清晰锐利。
3. **青石演武坪底色与地格对比度优化**（`battle-move.png` / `battle-aim-hover.png`）：将演武场青石砖基色调深为古朴黛青石并柔化法线强度，使雾蓝移动格、金黄射程格、朱红 AOE 格、A* 白色菱形光点与淡金朝向三角标清晰度显著跃升；微调默认 3/4 战棋机位俯角与距深，使上方完整露出「翠湖小筑」牌匾与摇曳红灯笼、左右露出翠湖碧水与湖石。
4. **右下敌方镜像卡与竖排招式横幅留白微调**（`battle-aim-hover.png` / `battle-ult-cast.png`）：扩大敌方血条/集气条右侧安全边距至 `58px` 杜绝贴近菱形头像金框，左移技能栏与品字按钮 `6px` 留出干净间隔，略抬竖排黑底白字「翠湖剑阵」横幅留足底部呼吸空间。

### 5 张验收图索引
| 验收图 | 覆盖验收项 |
| :--- | :--- |
| [godot-cuihu-v8-explore-dummy.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v8-explore-dummy.png) | 探索模式中岛青石广场木桩（1:1 头身比、OpenGL 法线受光与地面投影）、`[E] 演武切磋` 提示、右上金色 `B 演武` 按钮 |
| [godot-cuihu-v8-battle-move.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v8-battle-move.png) | 同源翠湖演武坪（牌匾/灯笼/青竹/垂柳/翠湖碧水）、雾蓝内缩圆角移动格与占格挖空、A* 发光菱形路径点、淡金朝向三角标、1:1 底栏 6 倾斜招式卡 + 右上双菱形钮 |
| [godot-cuihu-v8-battle-aim-hover.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v8-battle-aim-hover.png) | 碧海青莲护体绕背瞄准「翠湖横扫」：金黄射程 + 朱红 3×2 扇面 AOE、悬停深墨详情卡内置 `5×5` 红格迷你 AOE 示意图、右下敌方镜像卡实时显示 `预估伤害: 320 【背击 +30%】` |
| [godot-cuihu-v8-battle-ult-cast.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v8-battle-ult-cast.png) | 纯阳金罡「翠湖剑阵」绝式演出：五柄修长灵剑全框齐落、八卦剑阵气浪、强化鎏金剑气、木桩重击后仰帧、粗黑描边 `重击 -312` / `侧击 -246`、右侧竖排狂草风「翠湖剑阵」黑底白字横幅与红印 |
| [godot-cuihu-v8-battle-winter-dusk.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v8-battle-winter-dusk.png) | 共享四季天气与昼暮同步：冬·踏雪 + 漫天飞雪 + 暮色华灯、青石场地积雪覆白、紫霄玄功五层运功斗气、木桩暖光补亮细节清晰、雪地上雾蓝地格与 A* 路径清晰可读 |

---

## 6. 实机试玩启动命令

```bash
/opt/homebrew/bin/godot --windowed --resolution 1280x720 --path /Users/kaihe/projects/2dhd/demos/godot-cuihu
```
- 进场后向左走近中岛广场练功木桩按 **`E`**，或任意时刻直接按 **`B`**（或点击右上角 `B 演武`）即可墨幕转场进入翠湖演武坪开战！

---

## 7. 约束合规核验
- 未修改任何原始 `.glb` 文件与 `swordsman_*.png`。
- 未修改 `project.json` 与 `memory/MEMORY.md`。
- 未执行任何 `git commit` 或 `git push`。
