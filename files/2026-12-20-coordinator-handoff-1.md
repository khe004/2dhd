# `2dhd` Coordinator 亲笔交接文档（Handoff #3 · 2026-12-20）

- **交接日期**：2026-12-20
- **前任 Coordinator**：`ab463409-a0fc-403b-b130-4b08b622ecde`
- **项目目录**：`/Users/kaihe/projects/2dhd`
- **唯一主力引擎**：**Godot 4.7（`/Users/kaihe/projects/2dhd/demos/godot-cuihu/`）**（`demos/threejs-cuihu/` 冻结在 `v3` 快照基线）

---

## 1. 总体里程碑与当前阶段

| 阶段 | 核心产出 | 自动化门禁 / Git 快照状态 |
| :--- | :--- | :--- |
| **v1–v3** | 双引擎原型 → Blender 5.3 拆分 12 GLB + 路线 C 白衣侠客 + OpenGL 像素法线受光 | 本地 Commit `cca6dcc` / Tag `v3-cuihu-hd2d`（`w1`–`w14` 全部 `resolved`） |
| **v4** | Godot 4.7 锁定主力：西侧 `1.08m` 入口通道 + 三层 `StaticBody3D` / `CharacterBody3D` 零穿模物理碰撞 + Y=0 正交平面镜像反射/Reverse-Z 水深折射商业水体 | 本地 Commit `090dd0e` / Tag `v4-cuihu-godot-nav-water`（`w15`–`w17` 全部 `resolved`） |
| **v5 & v5.1** | 路线 C/1 侠客动作包（60 帧总体系前 44 帧）与精修：<br>• `w18`/`w19`：疾跑、落座饮茶、拔收剑、「翠湖一剑」Layer 1 3D 剑气。<br>• `w20`（响应用户反馈）：重绘并重洗上身自然前倾 ~22° 的轻功疾跑精灵（`80×96`, `320×384`，头身比锁 Walk 自然重心 `66-70px`）；轻量化贴地暖灰像素脚尘；彻底重构慢品茶节奏（安坐 `4.2–6.5s` 偶发轻啜 + `Space` 主动轻啜 + Layer 1 淡青白茶烟）。 | 已随 v6 一并归档 Commit `2481ae3` / Tag `v6-cuihu-godot-actions-weather`（`w18`–`w20` 全部 `resolved`） |
| **v6** | 全场景「默认微风 × 四季 × 天气」正交氛围系统（`w21`）：<br>• **默认微风**：运行时自动将 53 个植被 GLB 表面升级为 `nature_wind_season.gdshader`（青竹竿叶耦合弯移零脱节、垂柳 `UV.y` 飘拂、灌木摇曳），屋檐 `LanternPivot_0..3` 单摆、木舟起伏、水面波浪全联动，**零修改原始 `.glb`**。<br>• **四季 (`C`) × 天气 (`T`) × 昼暮 (`L`)**：夏·翠荷(默认) / 秋·金枫(金柳红枫+残荷+枫叶) / 冬·踏雪(青瓦/拱桥/岩块/竹柳覆雪+寒潭+飘雪) / 春·烟柳(嫩柳+落英柳絮)；晴·微风 / 烟·轻岚 / 细雨或飞雪(湖面 3 层雨滴涟漪) / 疾风骤雨或暴雪(强风+远雷)；内置 **茶楼室内防雪防湿空间遮罩** 保证室内干爽温暖。 | 本地 Commit `2481ae3` / Tag `v6-cuihu-godot-actions-weather`（69 files, `+9789/-255`, 未 push；`w21`–`w22` 全部 `resolved`） |
| **v7（已验收交付，待用户实机反馈 & 未打 Git Tag）** | 响应用户上传的《逸剑风云决》雪巅运功斗气参考图（`/Users/kaihe/.gemini/antigravity/brain/ab463409-a0fc-403b-b130-4b08b622ecde/.user_uploaded/media_1797749938397_e4fc2eb0.jpg`），由 `w23-godot-qi-aura` 完整交付：<br>• **运功聚气精灵**：重绘并清洗 `swordsman_channel_{sheet,normal}.png`（`80×96`, `320×384`，闭目凝神+双宽袖/白袍/发带猎猎上扬，零死特效，头身比锁 Walk，`run/combat/sit` SHA-256 零回归）。<br>• **五层 Layer 1 动态 3D 斗气（`qi_aura_vfx.gd`）**：① 贴地旋转流体气旋 + 雪地深色底釉防过曝 + 爆发冲击波环；② 背后偏移立体气焰幕 + 身前腰脚低位轻薄气丝（绝不糊脸）；③ 3D 三螺旋上升真气丝带；④ `pixel_sprite_normal.gdshader` cell 钳制 4 邻域 1px 像素真气轮廓辉光 + 低位动态 `OmniLight3D`；⑤ 升腾像素火星 + 爆发十字碎芒。<br>• **交互与联动**：`K` 键运功爆发（`0.25s` 微震屏 + 向 `AtmosphereSystem` 注入 `qi_gust_impulse` 吹动周边竹柳，移动/出剑维持 `72%` 精炼护体斗气，再按 `K` 或坐下平滑 `0.35s` 收功）；`V` 键实时渐变切换 **碧海青莲（冰青蓝）/ 紫霄玄功（霓紫）/ 纯阳金罡（鎏金）**；护体下出剑自动继承真气三色并强化 `1.18×`「翠湖一剑」；全部 Layer 1 同步映入湖面实时倒影。 | **4 套门禁 146/146 全绿**（碰撞 `34/34` + 动作 `39/39` + 氛围 `36/36` + 斗气 `37/37`）；4 张 Metal 验收图（`files/godot-cuihu-v7-qi-{snow-cyan,snow-purple,pier-dusk,slash-purple}.png`）与交付报告 `files/2026-12-19-godot-cuihu-v7-qi-aura.md` 均已验收并 `resolve`，**工作区有 v7 变更尚未 commit（待用户试玩确认后再决定是否打 `v7` 本地快照）**。 |

---

## 2. 活跃 Worker 进度与卡点

- **活跃 Worker**：**无**（0 running）。
- **历史线程**：`w1`–`w23` 共 23 条 Worker 线程 **全部已验收并 `resolve`**，0 遗留未关线程。
- **待办看板（`tasks.md`）**：0 pending / 24 completed。
- **Pending Decisions**：无。

---

## 3. 未尽用户承诺与待确认决策

- **当前等待用户输入**：已向用户交付 v7《逸剑风云决》级运功聚气与动态斗气实机试玩命令、4 张 Metal 验收图及按键表（`K` 运功/护体、`V` 切三色功法、`J`/左键三色强化剑气），正等待用户实机体验反馈。
- **待确认方向**：
  1. 若用户试玩满意并说「git 吧」，派 `light` 档 Worker 执行 **v7 本地 Git 快照归档**（建议 Tag：`v7-cuihu-godot-qi-aura`，仅本地提交不 push）；
  2. 若用户对斗气表现提出微调（如范围、透明度、粒子形状、功法颜色、运功动画速度等），直接针对 `qi_aura_vfx.gd` 与 3 个斗气 Shader 派 Worker 精修；
  3. 若用户想继续测试更多《逸剑风云决》式演出，已抛出的自然承接选项包括：**大招过场镜头特写 / 剑阵从天而降**、**轻功踏水而行（水上轻功涟漪）**、**茶楼 NPC 切磋对峙 / 对话气泡**、或**环境/武侠音效声景**。

---

## 4. 技术避坑与关键上下文（全部 6 条已入库 `memory/MEMORY.md`，`sweep` 全绿）

1. **`memory/local-toolchain-godot47.md`**：本机 Apple Silicon macOS + Godot `4.7.2` (`/opt/homebrew/bin/godot`，Forward+/Metal 4.0)；无头模式仅跑 `--import` 和 4 套 `--verify-*`；视觉验收必须用短时 `--windowed --resolution 1280x720`。
2. **`memory/dual-engine-hd2d-architecture.md`**：Godot 4.7 为唯一主力引擎（Three.js 冻结 v3）；项目无 active IDE workspace，Worker 统一使用 `workspace: "inherit"`，严禁并发 `git commit`。
3. **`memory/godot-hd2d-collision-and-water.md`**：任何改动都必须守住 `--verify-collision` (34/34) 与 **Layer 1 / Layer 2 分层契约**（水上实景、角色、剑气、斗气、茶烟放 Layer 1 入湖面倒影；湖面、湖床、水下基座、飘雾、天气降水/落叶粒子放 Layer 2 防遮挡与污染倒影）。
4. **`memory/hd2d-character-sprite-normal-pipeline.md`**：路线 C/1 60 帧全动作管线（`Walk` / `Run 80×96` / `Combat 128×96` / `Sit 64×96` / `Channel 80×96`）统一由 Coordinator 调 `image-generator` 产出纯品红幕无死特效原稿 → Worker 跑 `assets_build/08_char_actions_v5/process_action_sheets.py` 清洗（Walk 头身比锁缩放防大头、`foot_y=92` 锁底、OpenGL 切线法线）；精灵着色器 `pixel_sprite_normal.gdshader` 1px 真气轮廓光严格在当前 cell 内钳制采样，绝不跨格串采。
5. **`memory/godot-hd2d-atmosphere-wind-season.md`**：v6 运行时材质升级不改原始 `.glb`；青竹竿叶共用主弯移公式零脱竿；垂柳利用 glTF `UV.y` 锁枝梢飘末梢；茶楼室内共享 `x∈[1.85,6.55], z∈[-3.35,0.25], y<3.4` 防雪防湿与粒子剔除遮罩。
6. **当前模型配额提醒**：最近检查 Gemini 系列余量约 **`22%`**（Claude 系列 `100%`）。后续派发 Worker 前务必先查 `swarm{action:"models"}`，如遇配额/容量报错**绝不 `swarm kill`**，按同档顺位用 `swarm{action:"model"}` 原地切模并发送 `@<worker> resume from plan.md`。
7. **当前全量 4 套回归门禁（共 146 项断言）**：
   - `--verify-collision` (**34/34**)
   - `--verify-actions` (**39/39**)
   - `--verify-atmosphere` (**36/36**)
   - `--verify-qi-aura` (**37/37**)
   - 任何涉及 `demos/godot-cuihu/` 的后续改动都应连跑这 4 套门禁确保零回归！

---

## 5. 推荐给下任 Coordinator 的第 1 / 2 / 3 步行动

1. **第 1 步（平稳承接并等待用户试玩反馈）**：接手确认后简明呈现项目 v1–v7 现状（全部 `w1`–`w23` 已 `resolve`、6 条长期记忆干净入库、v7 动态运功斗气 146/146 门禁过检待用户实机反馈），切勿擅自提交 Git 或改动场景代码。
2. **第 2 步（响应用户下一步指令）**：
   - 若用户要求归档 Git：派 `light` 档 Worker 提交本地 `v7-cuihu-godot-qi-aura` 快照与回滚报告（严禁 `git push`）；
   - 若用户反馈 v7 斗气细节需调整：按反馈定向派 Worker 修改 `qi_aura_vfx.gd` / 斗气 Shader 并重跑 4 套门禁与 Metal 实机图对比验收；
   - 若用户开启下一项《逸剑风云决》式演出（如剑阵大招过场、轻功踏水、茶楼 NPC 切磋或武侠声景）：若涉及新角色/新动作原稿，先由 Coordinator 调 `image-generator` 生成纯品红幕无死特效原稿并审图择优，再派 Worker 落地。
3. **第 3 步（严守闭环规范）**：每个新 Worker 完成后务必亲自 `read_file` 审阅全部 Metal 实机截图与报告，确认 4 套门禁零回归后再执行 `proj thread 2dhd resolve <id>`，并把新增架构约束沉淀入 `memory/`。
