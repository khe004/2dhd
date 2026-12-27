# 生图提示词（#108）

都用 agy 的 `gemini-4-neon-high` 生成，原稿在 `raw/`。命令格式见 AGENTS.md 第 7 节，参考图用 `--add-dir` 加目录，再在提示词里写绝对路径。

## 叶从安

face.jpg 是选定的乙稿立绘，sheet.png 是现有角色的走路图，pose.png 是现有角色的出剑图。
```text
[W] the young man from face.jpg: black hair in a messy topknot with a wooden hairpin, worn blue-grey Taoist robe with torn short sleeves, short straw rain-cape over both shoulders, conical straw hat hanging on his back, dark grey sash, dark trousers, straw sandals; his LEFT forearm is wrapped in grey bandages and that arm always hangs limp and useless at his side

[C] Same head-to-body ratio and same pixel size as the reference sheet. Clean square pixels of one size, dark outline, muted colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure touches another, no shadows, no motion trails, no glow, no text, no grid lines. 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back with the straw hat covering the upper back.

[T] Pixel art sprite sheet of $W. Follow the layout and proportions of sheet.png but draw this new person. No sword in any frame. Column 1: standing calmly. Column 2: same pose breathing, almost identical. Column 3: talking, right hand raised in front of the chest. Column 4: talking, right hand open to the side. $C

[F] Pixel art sword attack sheet of $W. He fights with one plain slender straight steel sword held in his RIGHT hand only. Follow the layout and timing of pose.png: column 1 low guard, column 2 wind-up with the sword raised, column 3 long lunge thrust with the sword fully stretched forward, column 4 recover with the sword pointing down in front. The left arm never helps. Extra wide gaps between columns for the sword. $C

```

T 是说话图，F 是出剑图，里面的 $W、$C 换成上面的人物描述和画法要求。
