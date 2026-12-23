# 沈青鸢美术（任务 #86）

立绘是 Kai 提供的五张图，像素小人照立绘画。这次只交美术和登记，把她写进剧情由任务 #85 做。

## 交付的文件

都在 `demos/godot-cuihu/assets/textures/`。

| 用途 | 文件 |
| :--- | :--- |
| 对话半身立绘 | `portraits/bust_npc_wudang_shen.png`（默认）、`_casual`（小贩）、`_laugh`（大笑）、`_stern`（严肃）、`_fierce`（怒目，大典挡毒用） |
| 说话的像素小人 | `npc_wudang_shen_sheet.png`、`npc_wudang_shen_casual_sheet.png`，各带法线 |
| 走路、出剑 | `enemy_wudang_shen_walk_sheet.png`、`enemy_wudang_shen_combat_sheet.png`，各带法线 |
| 像素头像 | `portrait_npc_wudang_shen.png`、`portrait_npc_wudang_shen_casual.png`、`_laugh`、`_stern`、`_fierce`、`portrait_dlg_wudang_shen.png`、战斗菱形 `portrait_wudang_shen.png` |

- 战斗和演出里的精灵名是 `wudang_shen`。人物编号是 `npc_wudang_shen` 和 `npc_wudang_shen_casual`。
- 对话要换表情时，头像文件名写成 `portrait_npc_wudang_shen_laugh.png` 这样，对话框会自动换成同名立绘。对话和演出要先找到同名像素头像才会换，所以三个表情也各有一张像素头像，内容和默认的一样。
- 普通对话现在按人物编号取头像，一段对话里不能逐句换表情。要逐句换，由 #85 在对话数据里加字段。
- 小贩只有说话的表，没有走路的表。

## 做法

- 五张立绘抠掉纸底，眼睛对到同一高度，底边渐隐：`make_busts.py`。
- 穿道袍的站立高 74 到 75 像素，小贩没有发髻，高 68 像素，脚底在第 92 行：`make_sprites.py`。
- 直接缩小后眉毛太粗、嘴看不清，像个男孩，所以正面的脸按 14×14 的小图重画。侧面只清掉脸上的白斑。
- 待机第二帧用第一帧压低 1 像素做呼吸。

## 实机截图（1280×720）

![对话](2026-12-23-shen-dialogue.png)
![小贩](2026-12-23-shen-dialogue-casual.png)
![像素小人](2026-12-23-shen-stage.png)
![战斗](2026-12-23-shen-battle.png)

重拍：`--capture-dialogue=<png>,shen`（另有 `shen_casual`、`shen_laugh`、`shen_stern`、`shen_fierce`）、`--capture-mountain-kit=<png>,shen`、`--capture-wudang-enemies=<png>,shen`。

## 门禁

- `npc-sprites` 和 `citizen-sprites` 的具名人物从 9 个改成 11 个。
- `wudang-enemy-sprites` 加上 `wudang_shen`。
- `speech` 检查五张立绘的尺寸，以及各自有没有同名像素头像。
