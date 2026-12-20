# 《翠湖小筑》v5.1 侠客前倾疾跑重洗与悠闲慢品茶精修报告

> **日期**：2026-12-19  
> **范围**：`assets_build/08_char_actions_v5/`、`assets_build/exports/char_actions_v5/`、`assets_build/previews/char_v5_actions_board.jpg`、`demos/godot-cuihu/`、`files/`  
> **未改动**：`demos/threejs-cuihu/`、`project.json`、`memory/MEMORY.md`（未执行 `git commit`）

---

## 一、核心改动总览

```mermaid
flowchart LR
    A["新前倾原稿 run_v2_wuxia (832x1248)"] --> B["备份旧原稿 v1 + 重跑 process_action_sheets.py"]
    B --> C["Run 320x384 (80x96) + OpenGL 法线 + 44色锚定"]
    C --> D["Godot 4.7 无损重导入 (compress/mode=0, normal_map=1)"]
    D --> E["player_controller.gd 动态 QuadMesh + 克制轻尘"]
    D --> F["State.SIT 慢品茶状态机 + Layer 1 青烟 + Space 轻啜"]
    E --> G["门禁全绿: 34/34 碰撞 + 39/39 动作 FSM"]
    F --> G
    G --> H["3 张 Metal 1280x720 实机审图通过"]
```

---

## 二、前倾疾跑资产重洗与法线质检

- 旧原稿备份：[swordsman_run_raw_v1.jpg](file:///Users/kaihe/projects/2dhd/assets_build/08_char_actions_v5/raw/swordsman_run_raw_v1.jpg)
- 新前倾原稿落位：[swordsman_run_raw.jpg](file:///Users/kaihe/projects/2dhd/assets_build/08_char_actions_v5/raw/swordsman_run_raw.jpg)（来源：`run_v2_wuxia_1797703188343.jpg`，`832×1248`，原生像素步长实测 `5.20`）
- 清洗脚本更新：[process_action_sheets.py](file:///Users/kaihe/projects/2dhd/assets_build/08_char_actions_v5/process_action_sheets.py)
  - 单元格规格由 `64×96` 升级为 **`80×96`**（`320×384`），保证前倾探头、后飘发带、后蹬靴子零裁边。
  - **Walk 头身比联合缩放**（放弃强行拉高 74px）：取 Row 0 四帧中位 `head_h` / `head_w` / `face_w` 按权重 `0.40 / 0.35 / 0.25` 对齐 Walk 基准（`{'tot_h': 74, 'head_h': 31, 'head_w': 22, 'face_w': 11, 'face_h': 14}`），前倾疾跑自然压低重心落在 `66–70px`。

| 指标 | Run（新 v5.1 前倾） | Combat（零回归） | Sit（零回归） |
|---|---|---|---|
| 图集尺寸 | **`320×384`**（4×4） | `512×384`（4×4） | `256×288`（4×3） |
| 单格尺寸 | **`80×96`** | `128×96` | `64×96` |
| 颜色数 / 上限 | **`44 / 44`** | `50 / 50` | `47 / 47` |
| 溢色 / 非二值 Alpha | **0 / 0** | 0 / 0 | 0 / 0 |
| 身高范围 | **`66–70 px`** | `71–74 px` | `66–67 px` |
| 参考帧头身实测 | `head_h=30, head_w=23, face_w=11, face_h=13` | `head_h=30, head_w=24, face_w=11, face_h=13` | `head_h=29, head_w=21, face_w=13, face_h=13` |
| 单行重心 X 抖动 | **`0.56 / 0.94 / 0.64 / 0.30 px`** | `0.46 / 0.79 / 0.58 / 1.00 px` | `0.38 / 0.78 / 0.40 px` |
| 最小左/右边距 | **`8 px / 9 px`**（`y_min>=23`, `foot_y=92`） | 零裁边（`foot_y=92`） | 零裁边（`foot_y=92`） |

- 导出与质检展板：
  - [swordsman_run_sheet.png](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_actions_v5/swordsman_run_sheet.png) / [swordsman_run_normal.png](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_actions_v5/swordsman_run_normal.png)
  - [swordsman_actions.json](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_actions_v5/swordsman_actions.json)
  - [char_v5_actions_board.jpg](file:///Users/kaihe/projects/2dhd/assets_build/previews/char_v5_actions_board.jpg)（`630.7 KB`）
- Godot 4.7 导入校验：`swordsman_run_sheet.png` 与 `swordsman_run_normal.png` 已执行 `--headless --import` 刷新，均维持 `compress/mode=0`、`mipmaps/generate=false`，法线维持 `compress/normal_map=1`。

---

## 三、Godot 4.7 疾跑轻尘与慢品茶重构

主要改动文件：[player_controller.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/player_controller.gd)、[hud.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/hud.gd)、[main.gd](file:///Users/kaihe/projects/2dhd/demos/godot-cuihu/scripts/main.gd)

1. **动态 Run `QuadMesh` 宽度与零跳帧锚定**
   - `_apply_sheet()` 改为动态读取贴图宽度（`run` = `320/4 = 80.0`，`QuadMesh.size = Vector2(1.40, 1.68)`；`walk/sit` = `1.12×1.68`；`combat` = `2.24×1.68`）。
   - `sprite_mesh.position.y` 严格锁定 `0.7875 m`（`foot_y=92`），切动作零跳帧。
2. **克制细腻的低饱和暖灰像素轻尘 (`RunDustParticles`)**
   - 替换原 `dust_mote.png` 发亮大金泡，改用程序化 `4×4` 像素尘块 + `TEXTURE_FILTER_NEAREST`。
   - 贴地 `y=0.05`、`quad.size=0.105`、`amount=14`、`lifetime=0.42`，低饱和暖灰渐变（`Color(0.74,0.72,0.67,0.62) -> 0.32 -> 0.0`）。
3. **悠闲慢品茶阶段状态机 (`State.SIT`) + 热茶青烟 + `Space` 主动轻啜**
   - 废弃 `SIT_FPS = 4.0` 机械匀速狂灌，改用 `TeaPhase` 四阶段状态机：

| 阶段 | 帧列 | 时长 | 热茶青烟 (`TeaSteamParticles`) | 说明 |
|---|---|---|---|---|
| `REST` | Col 0 | 首次 `1.4s`，后续随机 `4.2–6.5s` | 关 | 安坐赏景，不催促不狂灌 |
| `LIFT` | Col 1 | `0.55s` | 开 | 缓缓端起青瓷茶盏 |
| `SIP` | Col 2 | `0.95s` | 开 | 闭目轻啜，杯口斜上方袅袅青烟 |
| `LOWER` | Col 3 | `0.60s` | 关 | 缓缓落杯回味，随后回到 `REST` |

   - 完整后续周期：`[4.2, 6.5] + 2.10 = 6.3–8.6s`（严格 `>= 5.0s`）。
   - 新增 `action_sip_tea()` 绑定 **`Space`**（与现有 `WASD`/`Shift`/`E`/`Q`/`J`/`L`/`F`/`H` 零冲突），仅在 `State.SIT && TeaPhase.REST` 时可提前触发一轮轻啜。
   - 坐姿浮动提示更新为：`[Space] 品茶 · [E / WASD] 起身`（提示栏加宽至 `276px` 居中无换行）。
   - `TeaSteamParticles` 严格挂载 `WaterSystem.LAYER_ABOVE_WATER`（Layer 1），按朝向偏移至茶杯外侧并向斜上方轻轻飘散（避开脸庞/额头），程序化 `4×4` 淡雅青白像素轻烟，极稀疏（`amount=6`、`lifetime=1.75`）。

---

## 四、门禁校验与 Metal 实机审图

### 自动化门禁结果
- `--verify-collision`：**`[VERIFY_PASS] All 34 route & collision checks passed with zero clipping!`**
- `--verify-actions`：**`[ACTIONS_VERIFY_PASS] All 39 action FSM checks passed!`**
  - 关键新增断言：`run_quad_80x96 (1.4, 1.68)`、`run_feet_lock_zero_jump`、`sprint_dust_ground_low y=0.050`、`tea_holds_rest_no_chugging (0.8s 后仍在 Col 0)`、`tea_space_triggers_lift`、`tea_steam_layer1_reflection`、`tea_reaches_sip_col2_with_steam`、`tea_reaches_lower_col3_no_steam`、`tea_cycle_ge_5s (full_cycle=7.39s)`。

### Metal 4.0 Forward+ 实机 1280×720 审图
- [godot-cuihu-v5-action-run.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v5-action-run.png)：侠客定格于拱桥最高点正中，自然前倾大步幅 + 双发带后飘 + 零裁边 + 无发光大金泡。
- [godot-cuihu-v5-action-sit-rest.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v5-action-sit-rest.png)：茶楼左凳安坐赏景（Col 0），发髻完整舒展，无茶烟，提示栏居中清晰。
- [godot-cuihu-v5-action-sit.png](file:///Users/kaihe/projects/2dhd/files/godot-cuihu-v5-action-sit.png)：茶楼闭目轻啜（Col 2），茶杯右上方飘出淡雅轻柔像素青烟，完全避开面部与额头，无穿模与遮挡。
- 审图过程中发现并修复 2 处细节：
  1. 调整 `action_run` 拍摄起始点至 `x=-4.85`，使定格位置避开右侧桥栏杆遮挡并居于桥顶正中。
  2. 将 `TeaSteamParticles` 从面部正前 `(+0.11, 0.74, +0.15)` 外移至茶杯右外侧 `(+0.20, 0.72, +0.12)` 并改用淡青白色向斜上方飘散，彻底消除首拍灰点飘过额头的问题。
