# 04 镜头、景深与后期

HD-2D 的"微缩模型感"来自三件事：**长焦小 FOV + 低俯角**压缩透视，**浅景深**把焦点外的东西虚掉，
**体积雾 + 泛光 + 倒影**把层次拉开。数值都是在 1280×720 实机截图里一轮轮调出来的。

## 1. 探索机位：跟随角色（任务 #2）

原来的全景机位离注视点 23 m，角色在画面里只有约 50 px，看不清动作。改成跟随后：

| 预设 | 距离 | 俯角 | 偏转 | 注视点 | FOV | 用途 |
| :- | :- | :- | :- | :- | :- | :- |
| 跟随（默认） | 14 m | 11° | -7°（偏左） | 脚底上 1.1 m | 26° | 日常探索，角色约 1.7 倍大 |
| 近景跟随 | 8.6 m | 9.5° | -4° | 脚底上 1.5 m | 27° | 对话、交互，约 2.7 倍 |
| 固定风景机位 | — | — | — | 固定点 | 27.5° | 拱桥、栈桥等构图镜头 |
| 全景 | 原主视角 | — | — | — | 26.8° | 看全貌、README 截图 |

- 跟随位置：`look = 角色 + (0, look_h, 0)`；`pos = look + (sin(yaw)cos(pitch), sin(pitch), cos(yaw)cos(pitch)) × dist`。
- 平滑：`lerp(k = delta × 4)`，FOV 同步插值。
- 机位做成数据表（字典数组），每个预设可以单独覆盖景深参数（`dof_amount`、`dof_near_margin`…），没写的用全局默认。
- 通用实现：`tools/hd2d/godot/hd2d_camera_rig.gd`（`follow_pose()`、`update()`）。

## 2. 景深：焦点永远对准角色

Godot `CameraAttributesPractical`，每帧更新：

```
focus = 相机到注视点的距离
far_distance  = focus + 2.6   far_transition  = 5.5
near_distance = max(0.5, focus − 3.2)   near_transition = 2.2
amount = 0.24
```

- 默认开（F 键可关）。全景这类远机位焦点带要宽（near 9 m / far 2.5 m / 强度 0.14），否则前景小舟全糊。
- **倒影相机必须关景深**，否则水面糊成一片。
- 截图检查：角色和脚下地面清楚，前景枝叶和远山明显虚，但建筑轮廓还读得出。

## 3. 战棋机位与技能切镜

- 战棋：俯角 32~42°（默认 ~37°），距离 13~22.5 m，FOV 25.5~29.8°，可平移、缩放；景深很弱（0.08），保证棋盘清楚。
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

出处：任务 #2（PR 4）`main.gd` presets / `_update_dof_focus()`、`memory/hd2d-explore-follow-camera.md`（PR 4 合并后在 master）、
`battle_stage.gd`（`apply_camera`、`_compute_cinematic_camera`）、`water_system.gd`、`shaders/cuihu_water.gdshader`、`scenes/main.tscn`、
`memory/godot-hd2d-collision-and-water.md`。
