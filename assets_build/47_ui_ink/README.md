# 47_ui_ink：水墨界面占位图的来源

`demos/godot-cuihu/assets/ui/` 里的占位图都由这里的脚本画出来，没有外部素材。
`art.py` 画墨环、纸底、墨条和按钮，`sil.py` 画人形剪影，`icons.js` 是线框图标，`index.src.html` 是 2026-12-22 定稿的效果图页面。
正式图按 `docs/UI_ART_SPEC.md` 覆盖同名文件，换完后这里只留作参考。

`skill_icons.js` 画战斗武学栏的六个招式图标（看板 #50），只画白色形状，颜色在 `battle_skill_slot.gd` 里定。
