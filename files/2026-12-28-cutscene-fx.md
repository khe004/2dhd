# 演出样板：会动的光影（看板 #128）

把真武大典「黑袍撒寒雾」（`wd_bout3_win`）重排了一遍，台词没改。

- 四周压暗，火盆和两股对撞的气是光源，照亮人和地面；说话时一直在动，还会被推来推去。
- 黑袍出手时气浪贴地扩开，十个弟子拄剑跪地、跌坐、挡风、咳嗽。
- 镜头按 Kai 的意见拉远（8.8 米改到 14 米），整圈人、气浪和背景都进画面；只在黑袍聚气时推近一下。
- 都做成了演出步骤：`dim` `fire` `gather` `clash` `ring`，写法见 `docs/CUTSCENES.md`。

帧数（Kai 的 Mac，1920×1080，关垂直同步）：对撞时最低 69，其余 72 到 106。
门禁：cutscene 181、wudang-story 125、npc-sprites 146、atmosphere 36、pixel-density 84，全过。

对比图 `2026-12-28-cutscene-fx-before-after.jpg`，气浪那一刻 `2026-12-28-cutscene-fx-burst.jpg`；录像超过 5MB，没进仓库。
弟子姿势原稿由 agy 生成，提示词在 `assets_build/128_drama/PROMPTS.md`；火盆用的是已有模型。
