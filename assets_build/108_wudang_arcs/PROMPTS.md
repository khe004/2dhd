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

## 小道具（`make_items.py`）

```text
Pixel art item sheet for a muted ancient-China wuxia RPG, chunky clean square pixels, dark brown outline, low-saturation colours (teal, grey-ink, warm wood, a little cinnabar). 12 separate small items in a strict grid of 4 columns and 3 rows, wide empty gaps, each item centred in its cell and about the same size. Row 1: (1) a two-tier dark lacquered wooden food carrier box with a carrying handle, (2) a small brown clay teapot, (3) a whole round green striped watermelon, (4) one slice of red watermelon. Row 2: (5) a messy pile of eaten green watermelon rinds, (6) a diamond-shaped paper kite with a simple childish ink drawing of a stern frowning black face with thick eyebrows and a short paper tail, (7) a teal silk sword tassel with a small jade bead, (8) a bowl of dark overcooked noodles with a poached egg. Row 3: (9) a small white porcelain medicine bottle with a red cloth stopper, (10) a pale grey Taoist robe spread out as a blanket, seen from the front, wider than tall, (11) one sheet of paper covered in columns of illegible tiny ink strokes, (12) a rolled-up bundle of straw used to plug a gap. Flat pure magenta #FF00FF background, no shadows, no text, no labels, no grid lines.
```

外袍在脚本里改成披着的样子，染成宋明远那身藏青。胡子是脚本里点的几笔，没有生图。

## 幼虎（`make_items.py`）

参考图是 `assets_build/87_houshan_beasts/raw/` 的 `tiger_side.jpg`、`tiger_walk.jpg`。

```text
Pixel art sprite sheet of one TIGER CUB, the baby of the tiger in tiger_side.jpg and tiger_walk.jpg: same orange fur, black stripes, cream belly, but small and round, big head, short legs, short tail. Same clean square pixel size, same dark outline and same muted colours as the reference. Side view facing RIGHT. 4 poses in one row with wide gaps: standing still looking ahead, crying with the head lifted and the mouth open, trotting step one, trotting step two. Flat pure magenta #FF00FF background, no shadow, no text, no grid lines, nothing else.
```

## 师姐滑倒（`make_prone_disciple.py`）

```text
Pixel art game sprite in chunky chibi HD-2D style, one young woman swordswoman of a Chinese Taoist sect who slipped on snow and fell flat, lying face down on her stomach, full body seen exactly from the side, horizontal, head at the right, feet at the left, arms stretched forward to the right, face hidden against the ground. Long straight black hair with a small top bun and pale jade hairpin, hair falling over her back; white long robe with dark indigo blue vest, dark indigo sash, dark boots. No sword, no blood, no text, no shadow, no ground. Body forms one low flat horizontal shape. Plain solid pure magenta #FF00FF background, even flat lighting.
```
