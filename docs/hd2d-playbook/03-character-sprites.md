# 03 角色像素精灵

翠湖 Demo 试过三条路线做角色：A 程序画、B Blender 3D 骨骼渲成 2D（`assets_build/06_char_3d2px/`）、
C AI 参考图生图 + Python 清洗（`07_char_ai_sprite/` → `08_char_actions_v5/`）。**主力是路线 C**：
保持原画手绘像素的神韵，产出最快；路线 B 留作以后纸娃娃换装备用。

## 1. 规格

| 项 | 值 |
| :- | :- |
| 格子 | 走路 64×96；跑步 / 运功 / 宽袖动作 80×96（零裁边）；出招 128×96；坐姿 64×96 4×3 |
| 行 | 4 行 = 前、左、右、后 |
| 脚底线 | `foot_y = 92`（格子里第 92 行是脚底），所有动作同一条线 |
| 像素尺寸 | 1 px = 0.0175 m（Godot `QuadMesh.size = 格子 × PIXEL_SIZE`） |
| alpha | 纯二值 {0, 255}；alpha=0 处 RGB 也置 0 |
| 调色板 | 走路表定稿的 42 色为锚；其他动作只允许极少量专用强调色（剑刃钢色、剑气青、瓷杯青） |
| 法线 | OpenGL 切线空间：+X 右、+Y 上、+Z 朝外，背景 (128,128,255) |

## 2. 原稿：AI 生图

- 提示词要点：**参考已定稿的角色原图**（锁五官、发型、服装）+ **纯 `#FF00FF` 品红背景** + 明确体态和朝向 + 4×4 排版 +
  **不要画任何发光特效**（剑气、斗气、光晕全部由引擎实时做）。
- 品红背景的原因：角色身上不会有这个颜色，抠图零误伤；绿幕在国风青绿衣服上会出事。
- 一次生成一个动作的整张表，保存 JPG 到 `assets_build/<NN>/raw/`。

### 2.1 走和跑：用视频，不用一张 4×4 图（2026-12-25 起，主角已换）

生图模型画不出连贯的腿部交替，走跑改从图生视频里取帧：首帧是定稿像素图放在纯绿底上（角色衣服里没有这种绿），
提示词写明固定镜头、原地走、朝向不变。脚本和提示词见 `assets_build/98_hero_gait/`。

- 一轮取 12 帧，走 15 帧/秒，跑 22 帧/秒；走路表 13 列（第 0 列站姿），每格 64×96；跑步表 12 列，每格 96×96。
- 从视频里挑首尾最接近的一轮，避开开头起步那十几帧和眨眼。
- 走路按脚底中位数定地面，跑步会腾空，按整轮最低点定地面。
- 朝右由朝左镜像；视频里漏掉的佩剑从旧表贴回。
- 列数一律从 `PlayerController.sheet_cols()` 和 `gait_col()` 取。NPC 和敌人的表仍是 4×4。

## 3. 清洗管线（`tools/hd2d/sprite/sprite_tool.py`）

```bash
T=tools/hd2d/sprite/sprite_tool.py
python3 $T key   raw/run.jpg -o work/run_keyed.png              # 抠品红
python3 $T split work/run_keyed.png -o work/run_frames           # 按连通块切帧（r<行>_c<列>.png）
python3 $T pack  work/run_frames/r{0,1,2,3}_c{0,1,2,3}.png -o out/run_sheet.png \
       --cell 80x96 --cols 4 --foot-y 92 --scale 0.192           # 统一缩放 + 脚底锁线 + 躯干居中
python3 $T palette out/run_sheet.png --ref out/walk_sheet.png -o out/run_sheet.png   # 锁调色板
python3 $T normal  out/run_sheet.png --cell 80x96 -o out/run_normal.png              # 法线
```

每一步为什么这样做：

- **抠图**：四条边洪水填充品红候选（不是全图按颜色删，否则衣服上偏粉的像素也被删）；再单独删被包住的纯品红洞（腋下、两腿间、剑弧里）；
  小于 120 px 的孤岛当 JPEG 噪点删掉。
- **去溢色**：轮廓外圈 2 圈里品红污染重的剥掉，剩下最外 2px 把 R、B 压向 G，**深色描边保持深棕、不变粉**；亮青 / 白像素（剑气）不剥。
- **切帧**：先膨胀 3px 再找连通块，剑穗、飘带这种离身体 1~2px 的碎片会并进同一帧；**不要按 W/4 硬切**，AI 排版不严格对齐。
- **统一缩放**：同一角色**所有动作用同一个缩放系数**，按头部尺寸定（参考走路表头宽 / 头高）。
  不能每帧各自"撑满格子"——蹲下、坐下的帧会被拉成大头娃娃。2dhd 的 v5 原管线还做了原生像素网格相位锁定 + EPX 放大（`scale2x` 子命令），AI 原稿像素格明显时可以用。
- **居中**：用上半身（头 + 躯干）最粗那段的列质心居中，伸出去的剑和剑气不把人拉偏。
- **锁调色板**：redmean 感知距离吸附到走路表的颜色，无抖动。新颜色只给真正需要的部位（用 `--extra #RRGGBB` 加）。
- **法线**：每个格子单独算（不跨帧）；距离变换做"圆柱鼓包"（躯干、头有体积）+ 亮度做衣褶起伏，梯度转法线。
  2dhd 出招表里剑气像素用更平的法线（发光件不要有暗缝），需要时照 `process_action_sheets.py` 的 `is_qi` 分支加。

处理完每张表要出一张**预览板**（棋盘格背景 + 法线 + 侧光重打光），亲自看：边缘有没有粉、头身比例是否一致、脚底是否齐、动作有没有跳帧。

## 4. Godot 接入

- 精灵节点：`MeshInstance3D` + `QuadMesh`，挂 `tools/hd2d/godot/pixel_sprite_normal.gdshader`（2dhd 里是 `shaders/pixel_sprite_normal.gdshader`）。
- 着色器做了什么：
  - **Y 轴锁定公告板**：只绕竖直轴朝向相机（阴影 pass 里朝向光源），人不会随俯角"躺倒"；
  - 显式 OpenGL 切线基，法线贴图直接用，`invert_normal_y` 默认关；
  - `grid_size` + `frame_coords` 选帧，采样夹在当前格子里，**永远不跨帧采样**；
  - alpha scissor 0.5，`cull_disabled`，投射实时阴影；
  - `qi_glow_strength`：只在当前格子内做 4 邻域判断的 **1px 轮廓辉光**（运功时用），脸和衣服内部保持锐利；
  - `hit_flash`：受击纯白闪（0 时零开销）。
- 换动作表时同步改 `QuadMesh.size = Vector2(cell_w, 96) × PIXEL_SIZE`；精灵网格上移 `FEET_OFFSET_PX × PIXEL_SIZE`（2dhd 是 45 px，格子中心到脚底线的距离），让脚底正好落在角色节点原点上。
- 动作节奏：走 / 跑循环帧率按步幅定；喝茶、打坐这类休闲动作用**长停顿分段调度**（端杯 → 停 → 抿 → 停），不要固定帧率狂循环。

## 5. 特效不画死在贴图里

运功、剑气、斗气全部在引擎里实时做（2dhd 的 `qi_aura_vfx.gd` 是 5 层：贴地气旋 + 背后气焰幕 + 3D 螺旋丝带 +
精灵 1px 轮廓辉光与低位点光 + 像素火星）。好处：可以随功法切换配色、五官不被光糊掉、还能映进水面倒影。
这些特效节点放视觉 **Layer 1**（倒影里也看得到），见 [04 篇](04-camera-and-post.md)。

出处：`assets_build/08_char_actions_v5/process_action_sheets.py`、`assets_build/09_battle_v8/process_battle_assets.py`、
`demos/godot-cuihu/shaders/pixel_sprite_normal.gdshader`、`player_controller.gd`、`battle_unit.gd`、
`memory/hd2d-character-sprite-normal-pipeline.md`、`files/2026-12-19-char-v5-actions-cleanup.md`。
