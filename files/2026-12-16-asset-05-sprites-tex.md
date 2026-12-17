# 05_sprites_tex 交付报告：《翠湖小筑》商业级 HD-2D 像素精灵表与植被牌匾贴图

## 1. 交付概览

依据 [`parts.json`](../assets_build/parts.json) 与 [`RULES.md`](../assets_build/RULES.md) 统一契约，已完成 `05_sprites_tex` 全部 **9 张高精透明/像素贴图** 升级与导出，并生成棋盘格总览质检图 [`05_sprites_tex_preview.jpg`](../assets_build/previews/05_sprites_tex_preview.jpg)（330.5 KB）。

所有贴图均严格采用：
- **Nearest 像素网格规范**：无模糊抗锯齿杂边；
- **纯二值透明通道（Binary Alpha `0` / `255`）**，且透明像素 RGB 清零 `(0, 0, 0, 0)`，杜绝 Godot 4.7 `ALPHA_CUT_OPAQUE_PREPASS` / Three.js `alphaTest` 与 3D 实时阴影投射时的白边毛刺。

---

## 2. 导出资产清单与 QA 实测结果

| 文件名 | 导出路径 | 实测尺寸 | Alpha 通道 | 关键规格验收 |
| :--- | :--- | :---: | :---: | :--- |
| `swordsman_sheet.png` | `assets_build/exports/textures/swordsman_sheet.png` | `256×384` | `{0, 255}` | 4×4 网格（每格 `64×96`），16 帧脚底统一锚定 `y=92`，色相偏移描边 |
| `plaque_cuihu.png` | `assets_build/exports/textures/plaque_cuihu.png` | `256×80` | `{255}` | 雕花暗木框 + 鎏金角花内框 + 魏碑体金色浮雕「翠湖小筑」 |
| `lotus_flower.png` | `assets_build/exports/textures/lotus_flower.png` | `128×128` | `{0, 255}` | 多层渐变粉荷花瓣 + 金黄莲蓬花蕊 + 细茎萼片 |
| `lotus_bud.png` | `assets_build/exports/textures/lotus_bud.png` | `96×128` | `{0, 255}` | 含苞粉荷花苞 + 弧形细茎与底托花萼 |
| `lotus_pad.png` | `assets_build/exports/textures/lotus_pad.png` | `128×128` | `{0, 255}` | 俯视波浪叶缘 + 经典 V 形缺口 + 放射分叉叶脉与露珠高光 |
| `willow_leaves.png` | `assets_build/exports/textures/willow_leaves.png` | `128×256` | `{0, 255}` | 顶部自然拱形渐变稀疏（首 12px 仅 2.15% 不透明，无硬平顶），下垂空气感梢头 |
| `bamboo_leaves.png` | `assets_build/exports/textures/bamboo_leaves.png` | `128×128` | `{0, 255}` | 细枝分杈 + 自然下垂弯弧中式竹叶簇，三层明暗调色 |
| `shrub_leaves.png` | `assets_build/exports/textures/shrub_leaves.png` | `128×128` | `{0, 255}` | 多层尖叶丛簇团（非球状色块），顶部暖阳高光与深色暗底 |
| `bush_fg.png` | `assets_build/exports/textures/bush_fg.png` | `256×192` | `{0, 255}` | 深松绿前景景深灌木剪影，镂空尖叶顶冠轮廓 |

---

## 3. 核心资产设计与视觉迭代记录

### 3.1 白衣侠客 4×4 精灵表 (`swordsman_sheet.png`)
- **制作脚本**：[`build_swordsman.py`](../assets_build/05_sprites_tex/build_swordsman.py)
- **结构规范**：
  - `Row 0` 下（正面）、`Row 1` 左、`Row 2` 右、`Row 3` 上（背面）；`Col 0` 待机、`Col 1..3` 四拍交替步态，兼容 Godot `PlayerController` (`int(anim_timer) % 4`)。
  - **细节对齐参考图**：高束发髻 + 金色发冠 + 白色抹额与飘带、五官眉眼高光与面颊阴影、交领右衽分层白袍（暖象牙高光到冷灰蓝褶皱）、深青束腰带 + 金扣 + 碧玉剑穗、斜背长剑。
  - **迭代打磨（v1 -> v3）**：
    1. 修正靴底轮廓线偏移，使全 16 帧脚底像素严格落于 `y=92`；
    2. 统一正面（剑柄在观察者右上）与背面（剑柄在观察者左上）的 3D 空间朝向一致性；
    3. 削斜侧面肩线、强化广袖前后层分离阴影线，并将侧面剑鞘尾端清晰伸出下摆。

### 3.2 「翠湖小筑」书法牌匾 (`plaque_cuihu.png`)
- **制作脚本**：[`build_plaque.py`](../assets_build/05_sprites_tex/build_plaque.py)
- **迭代打磨（v1 -> v2）**：
  - 横评 `WeibeiSC-Bold`、`Kaiti-Bold`、`Baoli`、`Xingkai` 四款传统书法字体后，选用笔画厚重端庄的 **WeibeiSC-Bold 魏碑体**；
  - 将二值化阈值优化至 `0.34` 并微调「小」字号，配合 1px 深铜底刻阴影与顶边金粉高光，确保在 `1280×720` 主视角远距下字字清晰锐利；外框补充雕花圆珠压线、回纹角花与两侧铜钉。

### 3.3 植被与荷塘透明贴图 (`build_nature.py`)
- **制作脚本**：[`build_nature.py`](../assets_build/05_sprites_tex/build_nature.py)
- **迭代打磨（v1 -> v2）**：
  1. 放大 `lotus_flower.png` 花冠占比并增强金蕊明暗对比；
  2. 将 `bamboo_leaves.png` 由上扬扇形改写为自然向两侧拱弯下垂的中式细长竹叶簇；
  3. 将 `shrub_leaves.png` 与 `bush_fg.png` 由圆球叶片替换为分层尖叶簇团并消除内部镂空针孔与底边直切块。

---

## 4. 源码与预览索引

- 生成脚本与中间对比图目录：`assets_build/05_sprites_tex/`
  - `build_swordsman.py` / `build_plaque.py` / `build_nature.py` / `build_preview_and_qa.py`
- 总览预览板：`assets_build/previews/05_sprites_tex_preview.jpg`
- 下游接入建议：
  - `01_teahouse` 可直接读取 `exports/textures/plaque_cuihu.png` 贴附 `mat_plaque_cuihu`（`Closest / Nearest` 采样）；
  - `04_nature` 可直接读取 `exports/textures/willow_leaves.png`、`bamboo_leaves.png`、`shrub_leaves.png`；
  - Godot 4.7 与 Three.js 场景组装阶段可直接替换 `swordsman_sheet.png`、`lotus_*.png` 与 `bush_fg.png`（全部启用 Nearest 过滤与 `alphaTest >= 0.5`）。
