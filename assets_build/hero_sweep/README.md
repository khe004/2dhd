# 主角的“扫”：一张图画六个姿势

剑法只分刺、扫、运剑三种动作，招式之间靠快慢、停顿和特效区分（Kai 2026-12-30 看过样片同意）。
“扫”给两仪剑、翠湖横扫用。做法同 `assets_build/hero_thrust/PROMPTS.md`。
侧面用 agy 画的 `raw/agy_side_2.jpg`；`raw/side.jpg` 是 Kai 用网页版画的，第 4 个姿势剑换了手，留作对比。

挑中的原稿：侧 `agy_side_2`，正 `agy_front_1`，背 `agy_back_2`；运剑是侧 `agy_side_2`，正 `agy_front_3`，背 `agy_back_2`。
切好的格子是 `raw/*_rough.png`，`python3 assets_build/hero_sweep/make_motions.py` 把“扫”和“运剑”都拼成贴图，小毛病也在里面修。
agy 画出来大约一半有错（剑换手、剑挡脸），每个方向至少画两张再挑。
