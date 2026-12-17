# 路线 C 交付报告：AI 精绘精灵表 + 工业化像素清洗与法线图流水线

## 1. 交付概览

对标《翠湖小筑》原参考图中的白衣侠客风格，通过 **Nano Banana (`image-generator`) 生成 4×4 原稿** + **Python 工业级像素清洗、统一国风调色板量化、脚底锚定与 OpenGL 切线空间法线推导流水线**，产出商业级《逸剑风云决》/《八方旅人》风角色资产与 HD-2D 重照明对比展示板。

```mermaid
flowchart LR
    A["AI 原稿 (832x1248, #FF00FF)"] --> B["四边洪泛抠图 + 溢色净化"]
    B --> C["相位锁定原生网格采样 (5.2px)"]
    C --> D["EPX Scale2x + 全局统一缩放"]
    D --> E["42色国风量化 + 脚底锁 y=92"]
    E --> F["swordsman_ai_sheet.png (256x384)"]
    E --> G["欧氏SDF体积 + 亮度凹凸梯度"]
    G --> H["swordsman_ai_normal.png (256x384)"]
    F & H --> I["预览板 char_route_c_ai_sprite.jpg"]
```

---

## 2. 导出成品与 QA 实测清单

| 交付物 | 文件路径 | 实测规格 | 关键 QA 指标 |
| :--- | :--- | :---: | :--- |
| **AI 角色精灵表** | [`swordsman_ai_sheet.png`](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_ai_sheet.png) | `256×384` RGBA (44.9 KB) | 4×4 格 (`64×96`)；纯二值 Alpha `{0,255}` 且透明区 RGB 全零；42 色全局量化；16 帧身高 `73–74px` (方差 `1px`)；全部脚底锁死 `y=92` |
| **切线空间法线图** | [`swordsman_ai_normal.png`](file:///Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_ai_normal.png) | `256×384` RGB (62.8 KB) | OpenGL 切线空间 (`+X` 右 / `+Y` 上 / `+Z` 朝前)；背景严格中性法线 `(128,128,255)`；体积穹顶 + 衣褶/剑鞘凹凸细节 |
| **对比重照明展示板** | [`char_route_c_ai_sprite.jpg`](file:///Users/kaihe/projects/2dhd/assets_build/previews/char_route_c_ai_sprite.jpg) | `1600×1240` JPG (443.1 KB) | 含 AI 原稿、42 色调色盘、Route A vs C 对比、16 帧 3× 棋盘格 (`y=92` 红线)、法线图及暖灯笼/冷月光/双侧重照明预览 |
| **工程脚本与原稿** | [`clean_and_normalize_sprite.py`](file:///Users/kaihe/projects/2dhd/assets_build/07_char_ai_sprite/clean_and_normalize_sprite.py) | Python 流水线 | 保留 [`ai_raw_1.jpg`](file:///Users/kaihe/projects/2dhd/assets_build/07_char_ai_sprite/ai_raw_1.jpg)（主选品红幕）与 [`ai_raw_2.jpg`](file:///Users/kaihe/projects/2dhd/assets_build/07_char_ai_sprite/ai_raw_2.jpg)（绿幕备选） |

---

## 3. 核心流水线设计与两轮视觉打磨记录

### 3.1 候选原稿比选与像素网格还原
- 对比绿幕版 `ai_raw_2.jpg`（原生像素步长 `3.25px`，局部发带/剑鞘凹槽易沾染绿边且左向 Col 3 摆臂步态未完全交替）与品红幕版 `ai_raw_1.jpg`（原生像素步长 `5.20px`，丸子发髻、素白交领、深棕束腰、腰间小行囊与 16 帧斜背长剑朝向高度统一，零品红内渗），选定 **`ai_raw_1.jpg`** 作为主源。
- **第 1 轮迭代（解决 Mixels 与眼部偏色）**：
  1. 改用 **四边洪泛填充 + 1px 轮廓溢色净化**（不误伤任何内部色彩，保留 1px 暖棕深色外描边）；
  2. 为避免 `5.2px` 原生格子放大至 `74px` 产生参差 Mixels，先以 **梯度的子像素相位锁定采样** 还原原生像素栅格，再经 **EPX (Scale2x)** 解析 45° 斜线轮廓后以 **全表统一缩放系数** 重采样至 `73–74px`，彻底消除第 1 版放大检验中右眼发灰偏色问题，并保持 16 帧头身比零抖动。

### 3.2 切线空间法线生成与第 2 轮展示板打磨
- **法线合成公式**：将掩膜内部欧氏距离场开方（`sqrt(EDT) * 4.4`）形成饱满的躯干/头部宏观体积隆起，叠加 Rec.709 亮度梯度（`lum * 1.50`）强化交领、腰带、衣褶与长剑凸起；图像 `dy` 取反以严格匹配 OpenGL 切线空间 `+Y` 向上。
- **第 2 轮打磨**：
  1. 提升微观亮度凹凸权重（`1.25 -> 1.50`），增强右侧暖橙灯笼 vs 左侧冷月光的双色边缘高光分离度；
  2. 优化预览板排版，补齐按亮度排序的 **42 色国风调色盘色卡** 并修正底部标签与靴底重叠问题，控制在 **443.1 KB**（`< 500 KB`）。

---

## 4. 路线 A（代码程序化）vs 路线 C（AI + 工业清洗）对比小结

| 对比维度 | 路线 A (`swordsman_sheet.png`) | 路线 C (`swordsman_ai_sheet.png`) |
| :--- | :--- | :--- |
| **美术质感与神态** | 结构规整但像素块面偏硬，衣褶与脸部神态略显程序化 | 商业级手绘像素神韵：自然衣袍垂坠、发丝光影、细腻五官与腰间行囊 |
| **动态与立体光照** | 仅漫反射 Albedo，需靠环境光硬照 | 配套 OpenGL 像素法线图，支持茶楼暖灯笼与竹林冷月光实时立体受光 |
| **引擎接入兼容性** | `256×384` / `64×96` / `y=92` / 二值 Alpha | **100% 契约同构**，Godot 4.7 与 Three.js 可直接零改动热替换并额外挂载 NormalMap |
