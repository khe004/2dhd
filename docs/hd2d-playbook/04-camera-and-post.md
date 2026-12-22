# 04 镜头、景深与后期

HD-2D 的"微缩模型感"来自三件事：**长焦小 FOV + 低俯角**压缩透视，**浅景深**把焦点外的东西虚掉，
**体积雾 + 泛光 + 倒影**把层次拉开。数值都是在 1280×720 实机截图里一轮轮调出来的。

## 1. 探索机位：跟随角色

任务 #2 先从固定全景改成 14 m / 11° / 偏左 7° 的跟随镜头，侠客占画面高 19%。3A 试玩后觉得太近：场地显得小，
高大建筑一挡就是整屏。对照同类 HD-2D 游戏（侠客约占 11%）拍了四档，选定 C 档：

| 预设 | 距离 | 俯角 | 偏转 | 注视点 | FOV | 用途 |
| :- | :- | :- | :- | :- | :- | :- |
| 跟随（默认，室外） | 22.8 m | 19° | 0°（正对） | 脚底上 1.1 m | 26° | 日常探索，侠客约占画面高 11.5% |
| 跟随（小室内） | 13.2 m | 16.5° | 0° | 脚底上 1.4 m | 28.5° | 客栈、书院、武馆内院，写在 `world_regions.json` 的 `camera_follow` |
| 近景跟随 | 8.6 m | 9.5° | -4° | 脚底上 1.5 m | 27° | 对话、交互，约 2.7 倍 |
| 固定风景机位 | — | — | — | 固定点 | 27.5° | 拱桥、栈桥等构图镜头 |
| 全景 | 原主视角 | — | — | — | 26.8° | 看全貌、README 截图 |

- 跟随位置：`look = 角色 + (0, look_h, 0)`；`pos = look + (sin(yaw)cos(pitch), sin(pitch), cos(yaw)cos(pitch)) × dist`。
- 区域可以用 `camera_follow` 覆盖距离、俯角，并用 `target_clamp_x/y/z` 夹住注视点，防止相机退到城墙、院墙外面。
- 扫遮挡的门禁一律用 `main.gd` 的 `follow_pose_at(preset, hero_pos)`，它带区域覆盖和夹取，不要自己另算机位。
- 平滑：`lerp(k = delta × 4)`，FOV 同步插值。
- 机位做成数据表（字典数组），每个预设可以单独覆盖景深参数（`dof_amount`、`dof_near_margin`…），没写的用全局默认。
- 通用实现：`tools/hd2d/godot/hd2d_camera_rig.gd`（`follow_pose()`、`update()`）。

## 2. 景深：焦点永远对准角色

Godot `CameraAttributesPractical`，每帧更新：

```
focus = 相机到注视点的距离
              默认跟随        近景跟随
far_distance   = focus + 11     focus + 2.6     far_transition  = 16 / 5.5
near_distance  = focus − 9      focus − 3.2     near_transition = 6 / 2.2   （不小于 0.5）
amount         = 0.09           0.24
```

- 镜头拉远后景深要变轻：可玩的街道、院落都要清楚，只虚掉远山和贴近镜头的前景。
- **雾要跟着距离减薄**：指数雾按距离累积，镜头拉远整屏会发灰。雾的浓度是在 14 m 下调的，
  跟随镜头更远时乘 `14 / 距离`（`main.gd` 的 `_follow_fog_scale()` → `AtmosphereSystem.fog_distance_scale`）。

- 默认开（F 键可关）。全景这类远机位焦点带要宽（near 9 m / far 2.5 m / 强度 0.14），否则前景小舟全糊。
- **倒影相机必须关景深**，否则水面糊成一片。
- 截图检查：角色和脚下地面清楚，前景枝叶和远山明显虚，但建筑轮廓还读得出。

## 3. 战棋机位与技能切镜

- 战棋（任务 #6 起采用三锚点分段缩放，`zt` ∈ [0, 1]，默认 0.50）：
  - 特写 `zt=0.0`：10.6 m / 俯角 29° / FOV 25.0° / 景深 0.18（焦点前 3.0 m、后 3.2 m）；
  - 默认 `zt=0.50`：21.25 m / 俯角 32.5° / FOV 31.5° / 注视点 `(0.0, 0.72, 0.45)` / 景深 0.15（焦点前 5.4 m、后 5.8 m，过渡 5.0 m）。
    15×11 整个盘面入镜，最南一行不被武学栏盖住，最北一行的血条和飘字不碰顶边的行动顺序条；人物约占画面高 9.4%；
  - 全盘 `zt=1.0`：27.0 m / 俯角 42° / FOV 32.0° / 景深放宽回 0.08（前 7.5 m、后 11.5 m），整个盘面 + 茶楼 + 翠湖前景完整入镜。
- 战斗雾按 `16.6 / 21.25` 减薄，理由同探索镜头。
- 布景坐标都按 12×7 布局写，`BattleStage._fit_scenery_to_board()` 搭好后统一推到盘面外：盘内按比例铺开，盘外整体外推，台面和栏板伸长，
  其余只挪位置不缩放，像素密度不变。新棋盘照这个布局写就行。
- 技能切镜（详见 [05 篇](05-combat-skills.md)）：0.35 s 内**骤降到俯角 8.4~10° 的近平视**，相机高度夹在 2.25~2.65 m，
  FOV 31~33.5°，景深 0.21~0.23（焦点前 2.45 m / 后 2.65 m），注视点高 1.08 m；收招 0.45 s 抬回。
  插值用 smoothstep，跟随速度切镜时 `delta × 14`、平时 `delta × 6.8`。
- 震屏：方向"顶一下"（`sin(decay·π) × amp × 0.75` 沿出手方向）+ 衰减振动（78 Hz，`amp × decay²`）；注视点只跟 0.28 倍，画面不会乱晃。
- 通用实现同样在 `hd2d_camera_rig.gd`（`enter_cinematic()`、`exit_cinematic()`、`shake()`）。

## 4. 环境与后期（WorldEnvironment）

| 项 | 值 | 说明 |
| :- | :- | :- |
| Tonemap | ACES（`tonemap_mode = 3`），曝光 0.96 | 配合低饱和贴图，高光不会冲白 |
| Glow | intensity 0.52、strength 0.80、bloom 0.18、HDR 阈值 0.95 | 只让灯笼、剑气这些 HDR 亮部泛光 |
| 雾 | 密度 0.011、颜色 (0.62, 0.72, 0.68)、空气透视 0.65 | 远山自然褪色；天气切换时调密度（雾天明显加密、风变小） |
| 环境光 | 颜色源，(0.45, 0.56, 0.52) × 0.58 | 偏青的暗部，国风味 |
| 天空 | ProceduralSky，顶 (0.42,0.54,0.53)、地平 (0.72,0.80,0.76) | |
| 阳光 | 暖色 (1, 0.91, 0.72) × 2.05，左上方斜射 | 投影 bias 0.04、normal bias 1.2、PSSM 4 级、最远 45 m |
| 工程设置 | MSAA 3D 2x，软阴影质量 3，2D 默认过滤 Nearest | MSAA 只抗几何边，不糊像素贴图 |

- 暗角（vignette）：Demo 目前没有常驻暗角，靠雾和景深压四周；如果要加，用 CanvasLayer 上的全屏 `ColorRect` 着色器，强度要很轻。战斗转场用上下墨幕（0.4 s）。
- 丁达尔光束（`god_ray.gdshader`）和漂浮光尘放 Layer 2（只进主相机，不进倒影）。
- 昼 / 暮切换：同时改阳光、环境光、雾色、水面颜色和灯笼能量；黄昏给角色加一盏正面补光，不然剪影太黑。

## 5. 平面倒影水面

HD-2D 的水面"镜子一样"倒映建筑和灯笼，是氛围最出彩的部分。做法（`tools/hd2d/godot/planar_reflection.gd`）：

1. `SubViewport` 共享主世界（灯光、天空、雾自动同步），分辨率 = 主视口 × 0.75，MSAA 2x，关 TAA。
2. 镜像相机：位置 `y → 2·water_y − y`，基向量 x、z 的 y 分量取反再**重新正交化成右手基（det = +1）**。
   绝对不要用负缩放做镜像：背面剔除和阴影会全反。
3. 水面着色器用屏幕 UV 采样 `reflection_tex`，叠法线扰动、菲涅尔、深浅色、灯笼辉光增强、阳光闪烁、焦散。
4. 深度：Godot 4 是 **Reverse-Z**，用 `INV_PROJECTION_MATRIX` 从深度纹理还原线性深度算水深，做深度门控折射和岸边泡沫。
5. 无头模式下关掉 SubViewport 更新（`UPDATE_DISABLED`），门禁才跑得动。

**视觉层约定**（倒影干不干净全看这个）：

| 层 | 放什么 | 谁看得见 |
| :- | :- | :- |
| Layer 1 | 水面以上的实景：建筑、植被、角色、灯笼、特效（剑气、斗气） | 主相机 + 倒影相机 |
| Layer 2 | 水面、水底、水下基座（y ≤ 0.02）、贴水雾、前景遮挡叶、光束、天气粒子 | 只有主相机 |

漏放会出事：水下的岸体盒子挡住镜像相机 → 倒影缺一块；前景叶进了倒影 → 水里出现一片奇怪的黑影；雨雪进倒影 → 粒子翻倍。

出处：任务 #2（PR 4）`main.gd` presets / `_update_dof_focus()`、`memory/hd2d-explore-follow-camera.md`、
`battle_stage.gd`（`apply_camera`、`_compute_cinematic_camera`）、`water_system.gd`、`shaders/cuihu_water.gdshader`、`scenes/main.tscn`、
`memory/godot-hd2d-collision-and-water.md`。

## 6. 角色被建筑挡住：透视剪影（任务 #12）

低俯角跟随镜头下，角色走到井、牌坊、布告栏后面会被挡住。做法分三层：

1. **摆景时避开镜头线**：相机在角色正后方约 23 m。补景的民居、城墙要整栋落在相机后面，或离镜头线足够远。
   洛阳的门禁 `backdrop_houses_never_block_camera` 会扫一遍可走区，检查镜头到角色的视线不被补景挡住。
2. **挡不掉的用剪影**：`OcclusionSilhouette.attach(sprite_mesh, sprite_mat)` 在精灵材质的 `next_pass` 上挂
   `shaders/occlusion_silhouette.gdshader`。它用 `depth_test_inverted`，只在被挡住的像素上画半透明青色剪影和 1px 亮描边，
   没被挡的部分完全不画，平时看不出来。帧号和贴图每帧从本体材质同步。

3. **高大建筑淡出**：`OccluderFader` 让挡住镜头线的建筑整栋让位，影子用替身保留，走开后恢复。遮挡判断用
   `OccluderFader.build_entry()` 和 `ray_hits_entry()`。采样点分两种：山门这类空心的大门连脚边地面一起采样，太极图不会被柱子切碎；
   亭子、丹房这类人能走进去的只采样上半身，否则栏杆挡到脚，整间房就没了。武当门禁 `follow_cam_hero_visible_everywhere` 会扫全山。

任何用 `pixel_sprite_normal.gdshader` 的精灵都能挂，翠湖和战斗场景需要时直接复用。
注意：翠湖的平面倒影相机（`PlanarReflectionCamera`）会把 Layer 1 的精灵也渲染进湖面，剪影的 next_pass 会跟着进倒影；
在翠湖复用时，要么给倒影相机单独关掉剪影（倒影渲染前把 `silhouette_mat` 的 `silhouette_color.a` 设 0），要么把角色放到倒影不渲染的层。
节点移除时 `_exit_tree()` 会自动把 next_pass 摘掉。
