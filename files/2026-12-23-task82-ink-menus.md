# 任务 #82：武学、门派、任务、系统换成水墨整页

六个菜单现在是同一套全屏水墨页，右上角一排图标随时能切。旧的武学面板、门派面板、存档菜单和任务卷已经删掉。

## 改了什么

- **武学（K）**：心法、招式两个分页。能升重、换主修副修、存取三组常用搭配；没学会的招式写明谁教、要什么。
- **门派（G）**：声望画成山路，小人站在当前位置。两边是身份、差事、特权、大事、出师、门规；散人看到能拜哪些门。
- **任务（O）**：每件事一条路，标出现在该做哪步；可以选右上角追踪哪一件。见闻页列出听说过的门派和城镇。
- **系统（Esc）**：四幅存档挂轴、更早的自动存档、声音开关。启动时有存档，先问要不要继续上次。
- **人物（P）**：五种处世立场和“换出身”从旧武学面板搬过来，加了学识。
- **美术**：七张经脉人体图、门派山、底图、墨环、物品和图标，加周铁拳、清风使、雷彪、赵镖头四张立绘。

## 代码

- `menu_pages.gd` 管六页的开关、快捷键和锁操作；页面都继承 `ink_page.gd`，数据一变就整页重建，一帧只建一次。
- 新文件：`martial_page.gd`、`sect_page.gd`、`quest_page.gd`、`system_page.gd`、`shaders/ui_tint.gdshader`。
- 原稿和抠图脚本在 `assets_build/82_ink_menus/`：`figures.py` 出人体图和剪影，`menu_art.py` 出其余的图。
- 招式升重目前只给经脉点，不增加战斗伤害（`rank_mult_step` 没有被战斗用到），页面按战斗里的实际数字显示。

## 验证

- 39 套门禁全部通过。`ink-ui` 从 50 项加到 97 项，`sect-panel` 36 项、`save` 84 项、`meridian` 55 项改到新页面上。
- 截图命令：`--capture-ink-ui=<png>,<view>`、`--capture-sect-panel=<png>,<none|member|confined|graduated|hunted|capped>`。

## 1280×720 实机截图

| | |
| :- | :- |
| ![](2026-12-23-task82-martial.jpg) | ![](2026-12-23-task82-skills.jpg) |
| ![](2026-12-23-task82-sect.jpg) | ![](2026-12-23-task82-sect-none.jpg) |
| ![](2026-12-23-task82-quest.jpg) | ![](2026-12-23-task82-places.jpg) |
| ![](2026-12-23-task82-system.jpg) | ![](2026-12-23-task82-start.jpg) |
| ![](2026-12-23-task82-character.jpg) | ![](2026-12-23-task82-hud.jpg) |
| ![](2026-12-23-task82-meridian.jpg) | ![](2026-12-23-task82-meridians.jpg) |
