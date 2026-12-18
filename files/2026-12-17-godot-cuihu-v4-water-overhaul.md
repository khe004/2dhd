# Godot 4.7 翠湖 HD-2D 商业级水体重构报告（v4-water）

> 日期：2026-12-17 ｜ 引擎：Godot 4.7.2 Forward+（Apple M4 Metal 4.0） ｜ 关联待办：`tasks.md` 第 1 项

## 1. 现状诊断与核心升级对比

以参考蓝本为视觉标杆，针对旧版 `cuihu_water.gdshader` 存在的 `floor(p*12.0)` 粗大马赛克、100% 不透明扁平水面、无真实倒影、昼间泛白假条纹与缺乏入水阴影衔接五大痛点，完成端到端商业级水体管线重构：

| 维度 | 旧版水体（v3 / v4-nav） | 新版商业级水体（v4-water） |
|---|---|---|
| **倒影真实性** | 无场景倒影，仅 5 个假高斯宽条纹 | **实时平面镜像反射**（`SubViewport` + Y=0 正交右手基镜像相机），1:1 对齐茶楼暖窗、匾额、石桥拱洞、红灯笼、木舟、栈桥木桩、垂柳、竹林、荷花与侠客 |
| **水深与透视** | 100% 不透明灰绿平面，无湖床层次 | **Reverse-Z 真实水深**（`hint_depth_texture` + `INV_PROJECTION_MATRIX`）+ **深度门控折射**（零水上鬼影）+ Beer-Lambert 翡翠绿→深黛青渐变 + 浅水柔光焦散 |
| **湖床与水下分层** | 平面单色 `PondBed`；草岸整块下伸至水底遮挡反射 | **Layer 1 / Layer 2 严谨分层**：水下草岸泥石基座（`Y∈[-1.35, 0.02]`）、起伏暗鹅卵石 `PondBed`、水面、前景叶、丁达尔光束、贴水飘雾全部入 Layer 2（仅主相机渲染），倒影零遮挡 |
| **波纹与光影** | `floor(p*12.0)` 大马赛克方块，暮色近景现亮黄瓷砖块 | 彻底废除量化马赛克，改用**双层 + 微细节滚动各向异性横向细波纹**（C1 连续五次梯度噪声），昼间呈克制阳光碎金，暮色将真实灯笼倒影化作紧致横向流金光丝 |
| **入水衔接与氛围** | 建筑/木舟/岸石生硬插入水面 | 船底（随摇晃动态同步）/桥洞/木平台/栈桥/岸石 **Contact AO** + 深度驱动岸边接触涟漪微泡沫 + 瀑布下游蕾丝白沫 + 5 处贴水轻盈半透明飘雾 |

---

## 2. 渲染分层与平面反射管线架构

```mermaid
flowchart LR
    subgraph L1["Layer 1（主相机 + 镜像相机均渲染）"]
        A1["茶楼 / 暖窗 / 匾额 / 红灯笼"]
        A2["石拱桥 / 木平台 / 栈桥 / 系泊木舟"]
        A3["草岸水上层 Y∈[0.02,top] + 湿石水线"]
        A4["垂柳 / 竹林 / 峭壁瀑布 / 荷塘 / 侠客"]
    end

    subgraph L2["Layer 2（仅主相机渲染，零倒影遮挡）"]
        B1["起伏暗鹅卵石湖床 PondBed"]
        B2["水下泥石岸基 Y∈[-1.35,0.02] & 浅水石阶"]
        B3["翠湖水面 CuihuWater (Y=0)"]
        B4["贴水飘雾 WaterSurfaceMist / 瀑布雾 / 光束 / 前景叶"]
    end

    L1 --> RC["PlanarReflectionCamera<br/>(Y镜像正交右手基 det=+1, 无DoF)"]
    RC --> RVP["PlanarReflectionViewport<br/>(0.75x主视口, MSAA 2x)"]
    RVP -- "reflection_tex<br/>(SCREEN_UV.x, 1-SCREEN_UV.y)" --> WS["cuihu_water.gdshader<br/>Reverse-Z水深 + 深度门控折射<br/>+ Beer-Lambert + Contact AO"]
    L1 --> MC["主相机 Camera3D (Layer 1|2, 移轴DoF)"]
    L2 --> MC
    MC -- "hint_depth_texture &<br/>hint_screen_texture" --> WS
    WS --> OUT["Forward+ Metal 4.0 终帧输出"]
```

---

## 3. 核心改动文件清单

| 文件 | 变更类型 | 关键职责 |
|---|---|---|
| `demos/godot-cuihu/scripts/water_system.gd` | **新建** | `WaterSystem`：管理 `PlanarReflectionViewport` 与镜像 `Camera3D`（正交右手基 `det=+1`、无负缩放、关闭 DoF、自动跟踪主视口比例、每帧同步 1–4 机位 / 右键微调 / 昼暮光照 / 木舟姿态；无头模式自动禁用 `SubViewport` 更新确保零报错） |
| `demos/godot-cuihu/shaders/cuihu_water.gdshader` | **重写** | C1 五次梯度噪声双层各向异性横向细波纹、Godot 4.7 Reverse-Z 真实水深（射线光程 + 垂直水深双指标）、严格深度门控水下折射、Beer-Lambert 翡翠绿→深黛青吸收、浅水焦散、3-tap 各向异性倒影与严格暖色自发光门控流金光丝、Contact AO、深度接触涟漪与瀑布下游泡沫、丁达尔方向阳光碎金 |
| `demos/godot-cuihu/shaders/pond_bed.gdshader` | **新建** | 湿润深色河床鹅卵石 + 苔藓淤泥材质，随水深与烘焙顶点 AO 自然过渡 |
| `demos/godot-cuihu/shaders/water_mist.gdshader` | **新建** | 柔边椭圆形多倍频 FBM 贴水飘雾着色器（`depth_draw_never`、`render_priority=1`、昼暮颜色/透明度联动） |
| `demos/godot-cuihu/scripts/environment_builder.gd` | **修改** | 96×72 程序化起伏湖床 `PondBed`（含溪流浅滩/近岸斜坡/深湖盆与顶点 AO）；4 块草岸在 `Y=0.02` 严格拆分水上草岸+湿石水线（Layer 1）与水下泥石基座/浅水石阶（Layer 2）；将 `CuihuWater`、`PondBed`、`WaterSurfaceMist`、`WaterfallMist`、`ForegroundFoliage`、`GodRays`、`GoldenDustMotes` 迁入 Layer 2 |
| `demos/godot-cuihu/scripts/main.gd` | **修改** | 洁净挂接 `WaterSystem`，每帧同步相机/木舟/昼暮状态；新增 `--capture-water-close=<path>` 特写采图参数；**未触碰 `CollisionBuilder` 与 `PlayerController`** |

---

## 4. 三轮实机审图迭代调优记录

| 轮次 | 审图发现的问题 | 精准调优措施 |
|---|---|---|
| **Round 1** | 1) 倒影 1:1 几何对齐成功、暮色惊艳，但昼间水面偏亮偏乳白；2) 旧 `warm_gate` 误把昼间受光白墙/石阶当灯笼增亮；3) 岸边泡沫偏厚呈白边；4) 湖岸绿草底边在 `Y=0.02` 处直接撞水面偏硬 | 1) 深化昼间 Beer-Lambert 吸收与暗湿鹅卵石湖床；2) 严格收紧 `warm_gate` 暖色饱和度与 `r - b*1.56` 门槛并降低昼间反射增益至 `0.78`；3) 收薄岸边接触涟漪/微泡沫、增强船底与岸石 Contact AO；4) 为 4 块草岸增加 `Y∈[0.02, 0.16]` 湿石水线领口（Layer 1） |
| **Round 2** | 1) 昼间清透度与暮色流金光丝质变，但昼间远景水色受雾色反射影响仍略偏淡；2) 主平行光在相机后上方导致 `half_sun` 偏斜、昼间阳光碎金不够显眼；3) `--capture-water-close` 右侧差 10px 没把栈桥落地灯收进画面 | 1) 昼间反射加入 `pow(1.22)` 对比曲线与翡翠绿倾向染色，呈现参考图级深邃翠黛对比；2) 阳光碎金对齐左上丁达尔光束方向 `(-0.34, 0.54, -0.77)`，形成克制清脆碎金点光；3) 微调 `--capture-water-close` 机位将石拱桥、岸石、荷花、木舟、栈桥木桩与栈桥落地灯全部收框 |
| **Round 3（终版）** | 4 张 1280×720 Metal 实机图全部通过人工逐项核验：倒影方向与对齐 1:1 严丝合缝、浅水鹅卵石与水深过渡通透自然、接触阴影与微涟漪克制真实、昼间碎金与暮色流金光丝无马赛克/无鬼影/零报错 | 锁定终版参数并执行完整 `--verify-collision` 回归 |

---

## 5. 验证结果与实机截图验收

### 5.1 自动化回归与无头检查
- **导入与类注册**：`/opt/homebrew/bin/godot --headless --path demos/godot-cuihu --import` — **零报错**（`WaterSystem` 正常注册）。
- **34 项路线与碰撞断言**：`/opt/homebrew/bin/godot --headless --path demos/godot-cuihu -- --verify-collision` — **`[VERIFY_PASS] All 34 route & collision checks passed with zero clipping!`**（无头零报错、零警告）。

### 5.2 四视角 Metal 4.0（Apple M4）实机验收图

| 视图 | 实机截图 | 关键验收项 |
|---|---|---|
| **昼间全景** | `files/godot-cuihu-v4-water-day.png` | 翠绿→深黛青渐变贴合参考图；石拱桥/茶楼/红灯笼/栈桥落地灯/荷花 1:1 倒影；克制阳光碎金；瀑布下游白沫与轻雾自然 |
| **暮色全景** | `files/godot-cuihu-v4-water-dusk.png` | 深黛夜水高对比；茶楼暖窗与落地灯真实倒影化作紧致横向流金光丝；桥洞月色瀑布倒影通透；零马赛克 |
| **水面特写** | `files/godot-cuihu-v4-water-close.png` | 浅水暗鹅卵石清晰透出；茶楼暖窗/匾额/木桩/落地灯/石桥 1:1 丝滑倒影；木舟船底 Contact AO 稳重入水；零折射边缘鬼影 |
| **暮色落地灯与侠客近景** | `files/godot-cuihu-v4-water-lantern.png` | 旧版方块亮黄瓷砖彻底消失；木舟与栈桥间暗黛水波细腻流畅并映出柔暖横向金光；草岸湿石水线自然衔接 |
