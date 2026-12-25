# 任务 #73：主角重画

Kai 2026-12-24 给了男主的一张平时立绘和四张表情图，按这组图替换 demo 时期的主角。

- **立绘**：`bust_hero_swordsman.png` 和 `_laugh`、`_stern`、`_shock`、`_hurt` 四张表情，来自 Kai 的原图，只做抠图和对齐。
- **头像**：左上角和战斗里用 `hero_face.png`；`portrait_swordsman.png` 现在只给离线脚本当菱形框底板。两张都从同一张立绘裁出。
- **像素小人**：走路、跑、出招、运功、坐姿五张表由 agy 照立绘画，格子、帧数、文件名和旧主角一样，已有武功动画直接可用。`assets/textures/swordsman_actions.json` 还是旧主角的逐帧数据，没有代码读它，不要拿来参考。旧出招表画死的剑气去掉了，只留剑。
- **台词表情**：演出里主角六句台词配了表情；败给黑风寨、接师姐三招落败之后各补一句，配 `hurt`。写法见 `docs/CUTSCENES.md`。
- **重做方法**：`python3 assets_build/73_hero_redesign/make_busts.py`、`make_sprites.py`，提示词在同目录 `PROMPTS.md`。

验证：全部门禁通过；实机截图在 `files/task73/`。
