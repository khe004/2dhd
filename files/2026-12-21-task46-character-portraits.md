# 任务 #46 交付报告：主角与武当 4 主要人物国风工笔水墨半身立绘母版与规格门禁

- **任务编号**：看板 `#46`（关联 3A 试玩意见 `#11`）
- **分支 / PR**：`gemini/character-portraits` → [PR #35（draft）](https://github.com/khe004/2dhd/pull/35)（基线 `origin/master` `3ca1517`）
- **工作目录**：`/Users/kaihe/projects/2dhd-portraits`
- **范围控制**：仅产出立绘母版、裁切规格目录、加工管线与独立验收脚本/门禁；**未修改现行对话框 / HUD 代码**（换装留给第四批）。因 `#37` 界面效果图尚未定稿，PR #35 保持 **draft** 待确认尺寸与构图。

## 一、生产管线

```mermaid
flowchart LR
    A["5 张 864x1152 原稿<br/>纯 #FF00FF 背景 · 统一 3/4 朝右"] --> B["process_portraits.py<br/>泛洪抠图 + 封闭暗品红孔洞清理<br/>+ 抗锯齿边缘去品红"]
    B --> C["portrait_overrides.json<br/>瞳孔眼线锁 y=0.280<br/>头顶留白约 7–10% + 底部余弦渐隐"]
    C --> D["768x1024 (3:4) 透明底母版<br/>bust_&lt;id&gt;.png + 无损无 mipmap .import"]
    D --> E["character_portraits_catalog.json<br/>safe_bust / dialogue / sheet_panel / avatar_crop"]
    E --> F["portraits_verify.gd<br/>--verify-portraits (60/60)<br/>+ 4 张 1280x720 实机展板"]
```

## 二、5 套立绘母版规格与质检总表

| 角色 ID | 名称 / 身份 | 朝向 | 尺寸 | 体积 | `head_top_y` | `eye_y` | 品红残像素 | 底边 2 行最大 α | 抗锯齿半透像素 |
| :--- | :--- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| `hero_swordsman` | 白衣少侠（主角） | 3/4 朝右 | 768×1024 | 757.6 KB | 0.067 | **0.280** | **0** | **0** | 106,816 |
| `npc_wudang_qingxu` | 清虚道长（武当掌教） | 3/4 朝右 | 768×1024 | 830.2 KB | 0.082 | **0.280** | **0** | **0** | 113,066 |
| `npc_wudang_song` | 宋明远（执法弟子） | 3/4 朝右 | 768×1024 | 710.8 KB | 0.096 | **0.280** | **0** | **0** | 100,451 |
| `npc_wudang_songhe` | 松鹤（丹房道童） | 3/4 朝右 | 768×1024 | 656.6 KB | 0.088 | **0.280** | **0** | **0** | 65,386 |
| `npc_wudang_disciple` | 武当外门弟子（执役） | 3/4 朝右 | 768×1024 | 724.7 KB | 0.096 | **0.280** | **0** | **0** | 79,924 |

- **跨角色眼线偏差**：`spread = 0.0000`（全部锁定 `eye_y = 0.2803`，即 `y = 287 px`）。
- **单文件体积上限**：严控 `< 2 MB`，实测 `656.6–830.2 KB`（保留真彩 RGBA 无损压缩）。
- **导入参数**：全部 `.png.import` 为 `compress/mode=0`、`mipmaps/generate=false`、`detect_3d/compress_to=0`、`compress/normal_map=0`；UI 展示层使用 `TEXTURE_FILTER_LINEAR`。
- **版权与来源**：100% 本项目原创 AI 辅助国风工笔水墨立绘（纯 `#FF00FF` 底原稿经 `process_portraits.py` 自动化抠图、去品红、对齐与渐隐），符合 `AGENTS.md` §1.1。

## 三、关键细节处理

1. **宋明远右缘剑鞘**：保持 `raw_center_x_norm=0.500` 与 `scale=0.889`（母版等宽 `768 px`），剑鞘自然延伸至右边界并与腰腹处同步柔和渐隐，剑挂细绳与绳间镂空三角全部洁净抠除。
2. **暗品红封闭孔洞清零**：初检放大 `edge_zoom` 发现外门弟子耳后存在 16 px 因 JPEG 色度抽样变暗的封闭品红孔洞；在 `process_portraits.py` 增加头部区域封闭暗品红孔洞清理，同时保护松鹤下半部药草束中天然淡紫花穗（`y > 0.56`）。
3. **缩放后二次去品红**：在 `LANCZOS` 预乘缩放后再次执行低 Alpha 边缘去品红兜底，彻底消除 `a < 64` 量化放大导致的 5–12 px 微量溢边，最终 5 张均达到 `mag = 0`。
4. **零返工裁切锚点**：`demos/godot-cuihu/data/character_portraits_catalog.json` 为每位角色提供归一化 `[x, y, w, h]` 与像素坐标两套锚点：
   - `safe_bust_crop`：完整半身安全框
   - `dialogue_crop`：对话框胸像紧框（眼线约占框高 `34%`）
   - `sheet_panel_crop`：角色页 / 经脉页竖版半身框（对接 `#37`）
   - `avatar_crop`：左上角 HUD 头像 `1:1` 方框（`399×399 px`，对接 `#37`）

## 四、1280×720 实机展板验收截图

| 展板 | 文件 | 验收结论 |
| :--- | :--- | :--- |
| 深水墨背景展板 | `files/task46-portraits-dark-ink.png` | 5 人统一 `eye=0.280` 基准线贯穿瞳孔，无白边/品红边，底边柔和渐隐，附 1:1 头像裁切条 |
| 宣纸底背景展板 | `files/task46-portraits-xuan-paper.png` | 浅底无灰边/粉边，墨线与水彩设色统一和谐，发丝与拂尘边缘自然过渡 |
| 模拟水墨对话框展板 | `files/task46-portraits-dialogue-mock.png` | 实机翠湖背景叠压模拟水墨对话框（清虚道长与镜像白衣少侠对视），未改现行对话框/HUD 代码 |
| 裁切锚点与双底放大检视 | `files/task46-portraits-crops.png` | 四套裁切框覆盖合理；黑/宣纸双底色头部放大检视零品红光晕 |

## 五、自动化门禁结果

- **本地全量回归**：`bash scripts/run_checks.sh` → **24/24 套门禁全部通过（共 1238/1238 checks，0 SCRIPT/Parse/SHADER ERROR）**。
- **新增门禁**：`--verify-portraits` → `[PORTRAITS_VERIFY_PASS] All 60 portraits checks passed!`
- **其余 23 套回归**：`collision` (34) / `actions` (39) / `atmosphere` (36) / `qi-aura` (37) / `battle` (102) / `pixel-density` (44) / `camera` (24) / `audio` (26) / `dialogue-world` (66) / `luoyang` (54) / `luoyang-north` (40) / `luoyang-west` (26) / `luoyang-interiors` (61) / `luoyang-east` (33) / `wudang` (28) / `npc-sprites` (77) / `meridian` (57) / `sect-loop` (79) / `wudang-sect` (112) / `wudang-enemy-sprites` (53) / `sect-panel` (33) / `battle-stages` (48) / `save` (69) 全绿。

## 六、改动清单

- `assets_build/46_character_portraits/`：`process_portraits.py`、`portrait_overrides.json`、`raw/*_raw.jpg`（5 张）、`qa_report.json`、`qa_preview_grid.png`
- `demos/godot-cuihu/assets/textures/portraits/`：`bust_<id>.png` + `.png.import`（各 5 个）
- `demos/godot-cuihu/data/character_portraits_catalog.json`
- `demos/godot-cuihu/scripts/portraits_verify.gd`（+ `.uid`）
- `demos/godot-cuihu/scripts/main.gd`（仅新增 `--verify-portraits` / `--capture-portraits=` 分发）
- `scripts/run_checks.sh`（加入 `portraits`，总计 24 套）
- `docs/PROGRESS.md`（同步 `#46` 状态与门禁总数 24）
- `files/task46-portraits-{dark-ink,xuan-paper,dialogue-mock,crops}.png`
- `files/2026-12-21-task46-character-portraits.md`

## 七、待办与后续衔接

1. 待 **#37 界面效果图** 定稿后，由 Kai 确认最终立绘展示尺寸、压框比例与 `avatar_crop` 是否再微调。
2. 第四批「对话框美化」任务可直接读取 `data/character_portraits_catalog.json` 零返工接入正式半身立绘。
