# 主角青锋直刺：一张图画六个姿势

Kai 生成原稿（2026-12-30），做法来自 [agent-sprite-forge](https://github.com/0x0funky/agent-sprite-forge)（MIT）的 `painted_motion.py`，只用了它写提示词和缩像素这两步，没有把它的代码放进仓库。

1. 每个朝向写一份 `plan_<朝向>.json`：战斗架势那一帧、握剑的手和袖子在哪、六个姿势各一句话。
2. `painted_motion.py ask --sheet k` 出提示词和两张参考图（`raw/<朝向>_ref1.png`、`_ref2.png`）。握剑的手和袖子染成粉（或蓝）和紫，免得左右手画混。
3. 参考图按顺序传给画图 AI，贴提示词，3:2 横图，得到 `raw/<朝向>.jpg`。
4. `painted_motion.py read`，再 `ask --sheet a`，它的 `1-rough.png` 已经缩到游戏像素（4×4 一格），存成 `raw/<朝向>_rough.png`。
5. `python3 make_thrust.py [预览图]` 切帧、换回原色、对齐脚、出贴图和法线。

plan 里的 `sprite` 是从 `swordsman_combat_sheet.png` 第 2 列裁出来的那一帧，重跑前先裁好放在旁边。
