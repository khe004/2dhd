# 看板 #19 交付报告：洛阳第一批内景（武馆演武院 / 客栈大堂 / 书院讲堂）

> **任务**：Phase 3A 看板 `#19`（关联 `docs/LUOYANG_MAP.md` 第 3 节、`docs/SYSTEMS_PLAN.md` 2.1、`docs/PROGRESS.md`）
> **分支 / PR**：`gemini/luoyang-interiors` · [PR #18](https://github.com/khe004/2dhd/pull/18)（Ready for Review，未合入）
> **独立 Worktree**：`/Users/kaihe/projects/2dhd-ly-int`（基于 `origin/master` `6af2f36`，与并行 `#17` `_build_backdrop` 零冲突）
> **门禁总览**：14 / 14 套无头门禁 **654 / 654 全绿**，0 SCRIPT/Parse/SHADER ERROR

---

## 1. 系统架构与切图闭环

```mermaid
flowchart LR
    C01["C01_luoyang_city\n洛阳中央广场"] -- "portal_enter_wuguan / [1]推门" --> WG["C01_ly_wuguan_yard\n中州武馆·演武院\n周铁拳 + 木桩试手"]
    C01 -- "portal_enter_inn / [1]推门" --> INN["C01_ly_inn_hall\n洛水客栈·大堂\n洛水掌柜 + 住店歇息"]
    C01 -- "portal_enter_shuyuan / [1]推门" --> SY["C01_ly_shuyuan_hall\n洛邑书院·讲堂\n洛邑学正 + 诵经/抄书"]

    WG -- "portal_wuguan_exit\n-> from_wuguan" --> C01
    INN -- "portal_inn_exit\n-> from_inn" --> C01
    SY -- "portal_shuyuan_exit\n-> from_shuyuan" --> C01

    WG -- "木桩[E] / 周铁拳选项\nENCOUNTER_TRAINING" --> BAT["BattleManager\n12x7 棋盘木桩试手"]
    BAT -- "战后原位返回 +15 武学点" --> WG

    WG -. "武学点写入" .-> GS["/root/GameState\nAutoload 唯一真理源"]
    INN -. "银两/满精力/江湖年历+4时辰" .-> GS
    SY -. "精力/学识+1/银两+25" .-> GS
```

---

## 2. 专属 3D 资产与数值 QA（`assets_build/15_luoyang_interiors/`）

全部 6 件 `ly_int_*.glb` 按 Blender 5.3 + `assets_build/RULES.md`（正面 `-Y` / 导出 Y-Up `+Z`、底贴 `Z=0`、无 Draco 压缩、Closest 采样、sRGB/Non-Color 分离、`0.0175 m/px` 世界 UV 投影、中原低饱和色板）原创生成；Godot 导入后 137 个提取贴图 `.import` 全部锁定无损且 `mipmaps/generate=false`。

| GLB 资产 | 用途与包含细节 | 三角面 | `z_min` | QA 错误 / 退化面 / 严格非流形 | 文件体积 |
| :--- | :--- | :-: | :-: | :-: | :-: |
| `ly_int_wuguan_yard.glb` | 半室外青石演武院、演武石台与歇山敞廊「演武堂」、东墙月亮门、夯土瓦顶、木桩石座、练功石锁 | 1,622 | 0.0000 | 0 / 0 / 0 | 212 KB |
| `ly_int_weapon_rack.glb` | 双层中式兵器架（3 杆红缨长枪、2 口精铁朴刀、2 根齐眉棍与底部托槽） | 540 | 0.0000 | 0 / 0 / 0 | 55 KB |
| `ly_int_inn_hall.glb` | 暖木客栈大堂、L 形朱漆柜台、18 只红封酒坛墙与「洛水佳酿」匾、9 级二楼楼梯与「二楼修葺」封梯牌、暖光格窗与红灯笼 | 4,002 | 0.0000 | 0 / 0 / 0 | 356 KB |
| `ly_int_inn_table_set.glb` | 八仙木方桌 + 四只长方凳 + 青瓷茶壶碗盏与小酒坛 | 568 | 0.0000 | 0 / 0 / 0 | 64 KB |
| `ly_int_shuyuan_hall.glb` | 浅檀木讲堂、高台讲席、四扇墨竹山水屏风、讲案笔架、「明德笃学」匾、6 座古籍书架与格窗纸灯 | 2,046 | 0.0000 | 0 / 0 / 0 | 234 KB |
| `ly_int_scholar_desk.glb` | 书院双人木书案 + 长条坐凳 + 宣纸、线装经卷、砚台 | 156 | 0.0000 | 0 / 0 / 0 | 53 KB |

- **Blender 多视角预览图**：`assets_build/previews/luoyang_interiors_preview.jpg`（306 KB，< 500 KB），完成一轮审图几何打磨（抬高「演武堂」屋檐、去除遮挡匾额的中横梁、压低南剖切门柱消除镜头遮挡、补齐兵器架底托与调柔灯笼/窗格自发光）。
- **资产复用**：院内外复用 `prop_barrel.glb`、`prop_crate.glb`、`bamboo_cluster.glb`、木桩精灵 `wood_dummy_sheet/normal.png`，以及 `#14` 正式 NPC 精灵、法线与 64×64 头像。

---

## 3. 内景相机、景深、光照与可玩交互明细

| 内景区域 (`region_id`) | 跟随相机参数（对比室外 14.0m/11°/FOV26） | 独立景深 (`camera_dof`) | 环境光照与防雪罩 | 正式 NPC 与核心玩法（直连 `/root/GameState`） |
| :--- | :--- | :--- | :--- | :--- |
| `C01_ly_wuguan_yard`<br>中州武馆·演武院 | `dist=11.2m` / `pitch=17.0°` / `yaw=-4.5°` / `FOV=28.5°` | `amount=0.14` / `near=3.8m` / `far=6.5m` | 半室外秋日暖阳 + 敞廊防雪盒 + 灯笼暖光 | **周铁拳**（`npc_zhou` / `portrait_npc_zhou.png`）：对木桩按 `E` 或对话选「木桩试手演武」切入 `BattleManager` 战棋，胜利返回演武院原位并获 `+15` 武学点；请教拳脚首领 `+10` 武学点 |
| `C01_ly_inn_hall`<br>洛水客栈·大堂 | `dist=9.8m` / `pitch=16.5°` / `yaw=-2.0°` / `FOV=29.5°` | `amount=0.16` / `near=3.2m` / `far=5.6m` | 封闭室内暖琥珀灯群 + 暗墨微缩背景 + 屏蔽室外粒子 | **洛水掌柜**（`npc_luoyang_innkeeper` / `portrait_npc_luoyang_innkeeper.png`）：「住店歇息」扣 `10` 银两回满精力并推进年历 `+4` 时辰；「大堂茶水小憩」免费满精推 `+2` 时辰；楼梯口按 `E` 弹出二楼修葺提示 |
| `C01_ly_shuyuan_hall`<br>洛邑书院·讲堂 | `dist=9.4m` / `pitch=15.0°` / `yaw=-2.5°` / `FOV=28.5°` | `amount=0.15` / `near=3.4m` / `far=5.8m` | 封闭室内清雅象牙天光 + 纸灯补光 + 屏蔽室外粒子 | **洛邑学正**（`npc_luoyang_scholar` / `portrait_npc_luoyang_scholar.png`）：「诵读经史」耗 `15` 精力升学识 `+1`（满级转 `+15` 武学点）；「代抄古籍」耗 `15` 精力获 `+25` 银两并推 `+1` 时辰 |

- **向后兼容与冲突隔离**：
  - `region_luoyang_city.gd` 严禁触碰 `_build_backdrop`（0 行改动），仅在门前对白框增补 `[1] 推门入内` 按钮与信号；并在 `world_regions.json` 紧贴三扇门扉设 `portal_enter_wuguan/inn/shuyuan` 与返回点 `from_wuguan/inn/shuyuan`，既支持走近门扉按 `E` 直接切图，也 100% 保留原有 `luoyang_verify.gd` 46/46 门前对白断言。
  - 离开任意内景返回洛阳广场或翠湖驿站时，`WorldRouter` 自动卸载区域节点、`AtmosphereSystem.clear_interior_override()` 恢复室外天空/雾/阳光/粒子，室外跟随相机 `14.0m / 11° / FOV 26°`、默认景深与水面 100% 干净还原。

---

## 4. 自动化回归门禁结果（14 / 14 全绿，654 / 654）

执行命令：`bash scripts/run_checks.sh`（Godot 4.7.2 Forward+，0 SCRIPT/Parse/SHADER ERROR）：

| 门禁名称 | 状态 | 通过断言数 | 关键校验覆盖 |
| :--- | :-: | :-: | :--- |
| `import` | ✓ | — | 含全部 6 个 `ly_int_*.glb` 与 `.uid` 零报错导入 |
| `verify-collision` | ✓ | 34 / 34 | 翠湖既有分层碰撞零回归 |
| `verify-actions` | ✓ | 39 / 39 | 动作状态机零回归 |
| `verify-atmosphere` | ✓ | 36 / 36 | 四季天气与防雪系统零回归 |
| `verify-qi-aura` | ✓ | 37 / 37 | 五脉斗气特效零回归 |
| `verify-battle` | ✓ | 94 / 94 | 棋盘战棋系统零回归 |
| `verify-pixel-density` | ✓ | 44 / 44 | 全项目 `0.0175 m/px` 与 Nearest 零违规 |
| `verify-camera` | ✓ | 24 / 24 | 探索/战斗相机与景深零回归 |
| `verify-audio` | ✓ | 26 / 26 | 声景与 BGM/SFX 零回归 |
| `verify-dialogue-world` | ✓ | 66 / 66 | `world_regions.json`/`dialogues.json`（含新 3 NPC 与 `<=45` 字）及 T01↔T02 零回归 |
| `verify-luoyang` | ✓ | 46 / 46 | 洛阳城广场、布告栏、门口对白与南门出城 100% 向后兼容 |
| **`verify-luoyang-interiors`** | **✓** | **46 / 46** | **三内景进出往返、精确门口坐标、近景相机/景深切换与室外恢复、3D 碰撞与坡度、3 名正式 NPC 64×64 头像、木桩战棋试手返回、客栈歇息/书院诵经抄书写 `GameState`、全内景像素密度与 Nearest 0 违规、零节点/材质泄漏** |
| `verify-wudang` | ✓ | 28 / 28 | 武当山门零回归 |
| `verify-npc-sprites` | ✓ | 77 / 77 | 9 名正式 NPC 精灵与头像零回归 |
| `verify-meridian` | ✓ | 57 / 57 | `/root/GameState` 与经脉系统零回归 |

---

## 5. 1280×720 实机截图（全部 < 5 MB，逐张自审打磨通过）

| 场景实机图 | 截图文件 | 视觉自查与打磨项 |
| :--- | :--- | :--- |
| 中州武馆·演武院 | `files/2026-12-20-ly-int-wuguan.png`（1.1 MB） | 「演武堂」匾额清晰完整、周铁拳立于演武石台、左右兵器架与东墙月亮门竹影、演武木桩与 `[E] 木桩试手` 提示无重叠 |
| 洛水客栈·大堂 | `files/2026-12-20-ly-int-inn.png`（892 KB） | 洛水掌柜全身迎客与 64×64 正式头像、18 坛「洛水佳酿」酒墙与朱漆柜台、4 组木桌凳、二楼木楼梯、暖灯不过曝、住店/茶憩交互选项清晰 |
| 洛邑书院·讲堂 | `files/2026-12-20-ly-int-shuyuan.png`（827 KB） | 「明德笃学」匾、墨竹山水四扇屏风、讲案笔架、6 座古籍书架与书案、洛邑学正 64×64 头像与诵经/抄书选项 |
| 武馆木桩试手战棋 | `files/2026-12-20-ly-int-wuguan-spar.png`（1.4 MB） | 由演武院木桩切入现有 12×7 战棋棋盘，水面/秋柳/行动顺序条正常渲染，战后原位返回演武院 |
| 洛阳广场武馆门口进门 | `files/2026-12-20-ly-int-city-door.png`（1.1 MB） | 侠客稳立于武馆门阶前无穿阶剪影，`[E] 推门入内 · 中州武馆演武院` 与秋日树影衔接自然 |
