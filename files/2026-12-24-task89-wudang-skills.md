# 任务 #89：武当武功样板

- 武功表（14 门、六格定位、学法、每格动画大小）：https://claude.ai/artifact/7YqMfbv99fviYb65qhqGUp
- 六格由 Kai 2026-12-24 定：普攻、二式、三式、绝式、轻功、心法，冷却和动画大小从普攻到绝式越来越夸张。
- 太极剑是绝式样板，约 4 秒，Kai 已看过动图同意。纯阳功光柱是暖金色。
- 太乙剑、混元掌是补进表里的建议，Kai 没有单独表态。

重录动图：

```bash
godot --path demos/godot-cuihu --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --demo-skill=taiji_sword
```

检查：`scripts/run_checks.sh wudang-skills`，22 项。

![太极剑](2026-12-24-taiji-sword.png)
![纯阳功](2026-12-24-chunyang-pillar.png)
