# Godot 4.7 侠客动作状态机(FSM)、落座饮茶与「翠湖一剑」3D 剑气交付报告

- **任务编号**：`w19-godot-action-fsm`（关联 `tasks.md` 第 1 项）
- **工程范围**：`demos/godot-cuihu/`（未改动 `demos/threejs-cuihu/`、`project.json`、`memory/MEMORY.md`，未执行 `git commit`）
- **引擎实测**：Godot Engine `4.7.2.stable.official`（Apple M4 Metal 4.0 Forward+）

---

## 一、核心交付清单

| 模块 | 文件路径 | 变更要点 |
|---|---|---|
| 无损贴图导入 | `demos/godot-cuihu/assets/textures/swordsman_{run,combat,sit}_{sheet,normal}.png.import` | 6 张新增 PNG 全部配置 `compress/mode=0`、`mipmaps/generate=false`、`detect_3d/compress_to=0`（法线图 `compress/normal_map=1`、`fix_alpha_border=false`），通过 `--headless --import` 生成唯一 UID |
| 输入映射 | `demos/godot-cuihu/project.godot` | 新增 `sprint` (`Shift`)、`interact` (`E`)、`toggle_sword` (`Q`)、`attack_skill` (`J`) 输入动作 |
| 3D 剑气 Shader | `demos/godot-cuihu/shaders/sword_slash_vfx.gdshader` | `blend_add` + `unshaded` + `cull_disabled`；UV 像素量化（`60x20`）+ 三段 HDR 色阶（外缘蓝光 → 中层翠青 → 刃锋炽白）+ 前锋扫掠与像素消散 |
| 3D 剑气控制器 | `demos/godot-cuihu/scripts/sword_vfx.gd` | 双层弧形 `ArrayMesh` 剑气（主弧 `r=0.58..1.96` + 同面微偏副弧 `r=0.84..1.72`，严控不切脸）、飞溅剑花 `CPUParticles3D`、远置青白 `OmniLight3D` 侧打侠客法线；**网格与粒子全部严格置于 Layer 1**，确保湖面平面倒影同步映出剑芒 |
| 侠客动作 FSM | `demos/godot-cuihu/scripts/player_controller.gd` | 完整 8 态 FSM（`IDLE / WALK / RUN / SIT / DRAWING / SWORD_IDLE / SHEATHING / SKILL_SLASH`）；动态切换 `QuadMesh`（`64x96` ↔ `128x96`，`y=92` 锁底零跳帧，`mesh.position.y=0.7875`）；`RUN`（4.6m/s, 10.5fps）脚底像素尘烟粒子；3 处茶饮落座点（左茶凳 `(3.50,1.40,-1.35)` Row0 / 右茶凳 `(4.90,1.40,-1.35)` Row1 / 栈桥临水前沿 `(5.42,0.72,4.95)` Row2），坐姿精准标定（方凳 `y=1.55` 对齐 `1.76` 凳面），落座暂缓茶凳碰撞并记录安全起立点，支持 `E` 或 `WASD` 丝滑起身；`Q` 拔/收剑、`J` 或非 UI 左键连斩「翠湖一剑」并支持自动收剑 |
| 国风交互 HUD | `demos/godot-cuihu/scripts/hud.gd` | 升级底部操作提示条（含 `Shift 疾跑` / `E 落座饮茶` / `Q 拔/收剑` / `J/左键 翠湖一剑`）；新增居中墨金交互浮标（`[E] 落座饮茶` / `[E] 临水品茶` / `[E / WASD] 起身`）；UI 按钮保持 `MOUSE_FILTER_STOP` + 悬停双守卫杜绝误触发左键挥剑 |
| 场景接入与验收 | `demos/godot-cuihu/scripts/main.gd` | 挂载 `SwordVFX` 并同步昼昏强度；新增 `--verify-actions` 无头状态机校验与 `--capture-action-{run,sit,slash-day,slash-dusk}` 实机截屏参数 |

---

## 二、动作状态机流转图

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> WALK: WASD (2.6m/s, 8fps)
    IDLE --> RUN: Shift+WASD (4.6m/s, 10.5fps + 尘烟)
    WALK --> RUN: 按住 Shift
    RUN --> WALK: 松开 Shift
    WALK --> IDLE: 松开移动
    RUN --> IDLE: 松开移动

    IDLE --> SIT: 靠近茶凳/栈桥按 E (禁用凳体碰撞)
    WALK --> SIT: 靠近茶凳/栈桥按 E
    SIT --> IDLE: E 或 WASD (安全点起身恢复分层 Mask)

    IDLE --> DRAWING: 按 Q (切 128x96)
    DRAWING --> SWORD_IDLE: 0.12s
    SWORD_IDLE --> SHEATHING: 按 Q 或闲置 5.5s
    SHEATHING --> IDLE: 0.14s (回 64x96)
    SWORD_IDLE --> WALK: 移动自然收剑

    IDLE --> SKILL_SLASH: J / 非UI左键 (Col 0→1→2爆发→3)
    WALK --> SKILL_SLASH: J / 非UI左键
    RUN --> SKILL_SLASH: J / 非UI左键
    SWORD_IDLE --> SKILL_SLASH: J / 非UI左键 (Col 1→2→3)
    SKILL_SLASH --> SKILL_SLASH: Col 2/3 连按 J 丝滑连斩
    SKILL_SLASH --> SWORD_IDLE: 收势结束 (Col 2 触发 Layer 1 3D剑气)
```

---

## 三、门禁校验结果

| 门禁命令 | 结果 | 关键断言摘要 |
|---|---|---|
| `godot --headless --import` | ✅ PASS | 6 张新 PNG 无损导入、`CuihuHUD / PlayerController / SwordVFX` 全局类注册零报错 |
| `--verify-collision` | ✅ **34/34 PASS** | 左岸→拱桥→广场→西口→平台→石阶→茶楼室内→下阶→栈桥全连通且零穿模回归 |
| `--verify-actions` | ✅ **26/26 PASS** | `RUN` 速度 `1.226 > WALK 0.780` 且尘烟发射；`Q` 拔/收剑切换 `64x96 ↔ 128x96` 且 `feet_lock y=0.7875` 零跳帧；`J` 连斩触发 `SwordVFX` 2 次且 `layers=1`（平面倒影合规）；左/右茶凳 `y=1.550`（Row 0/1）+ 栈桥前沿 `y=0.720`（Row 2）落座/起身（`E` 与 `WASD`）不卡碰撞体 |

---

## 四、Metal 4.0 1280×720 实机验收与精修记录

已完成 3 轮目视审图与精修（修复了初版栈桥疾跑被栏杆遮挡、茶楼特写发髻轻微裁边、副剑气弧斜切面部与近距光源过曝、挥斩位置触发落座提示浮标等瑕疵），最终 4 张验收图如下：

1. **疾跑 + 脚底尘烟**：`files/godot-cuihu-v5-action-run.png` — 侠客飞驰拱桥顶点，金色像素尘烟拖尾清晰，瀑布翠竹远景层次通透。
2. **茶楼落座品茶特写**：`files/godot-cuihu-v5-action-sit.png` — 双扇格栅门完整框景，侠客闭目啜茶、臀部严合木凳顶面 `Y=1.76`（零穿模零浮空），居中 `[E / WASD] 起身` 浮标雅致醒目。
3. **昼间「翠湖一剑」**：`files/godot-cuihu-v5-action-slash-day.png` — 栈桥出剑 `128x96` 宽幅剑势与 3D 翠青弧光无缝衔接，向开阔荷塘横扫爆发。
4. **暮色「翠湖一剑」+ 法线刀光 + 湖面剑芒倒影**：`files/godot-cuihu-v5-action-slash-dusk.png` — 暖橙落地灯与远置青白 `OmniLight3D` 双向勾勒侠客法线立体褶皱，层 1 像素剑气与湖面实时倒影中的青白剑芒交相辉映。

---

## 五、已知细节说明

- 所有修改均严格保持在 `demos/godot-cuihu/` 范围内；`demos/threejs-cuihu/` 维持 v3 基线未改动。
- 实机截屏采用短时 `--windowed --resolution 1280x720` 渲染稳定 16 帧后自动保存退出，符合 Apple Silicon Metal 4.0 规范。
