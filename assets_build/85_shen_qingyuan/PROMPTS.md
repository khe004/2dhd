# 沈青鸢原稿和提示词

半身立绘 `raw/bust_npc_wudang_shen*.jpg` 是 Kai 提供的五张图，只做抠图、对齐和底边渐隐（`make_busts.py`）。

像素小人由 agy 照 Kai 的立绘画，再由 `make_sprites.py` 缩到 74 像素高、压色、重画正面的脸。用到的四条提示词：

## raw/talk_raw.jpg

```text
The figures now look like a boy; make her clearly a lively young woman as in face.jpg: thin eyebrows, bigger dark eyes with lashes, tiny pink smile, small soft chin, slender neck. Slimmer body: narrow shoulders, thin arms, narrow waist, flowing long white skirt down to the ankles with navy panels, only the tips of small navy shoes showing. Front hair parted in the middle with curved strands framing the face. Pale cyan tassel on the sword hilt.
```

## raw/walk_raw.jpg

```text
Pixel art walk cycle sheet of exactly the same young woman as in sheet.jpg (same face with thin brows and small smile, black half-up long hair with bun and green hairpin, white and navy robe, black wrist guards, sheathed navy sword at her left hip, same pixel size and body size). Use the leg timing of pose.jpg: column 1 left foot steps forward, column 2 feet together passing, column 3 right foot steps forward, column 4 feet together passing. In side views the stride is clearly open in columns 1 and 3, with opposite legs in front. In front and back views one foot is lifted slightly higher, the other foot in columns 1 and 3. Arms swing a little opposite to the legs, hair and skirt sway slightly. Never holds the sword. Clean square pixels of one size, dark outline, flat pure magenta #FF00FF background, wide magenta gaps, no figure or sword touches or overlaps another, no shadows, no motion trails, no glow, no text, no grid lines. 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back with long hair covering the back.
```

## raw/combat_raw.jpg

```text
Pixel art sword attack sheet of exactly the same young woman as in sheet.jpg (same face, hair, white and navy robe, black wrist guards, same pixel size, empty navy scabbard at her left hip), fighting with one light slender straight steel jian sword with a pale cyan tassel in her right hand. Use the layout and timing of pose.jpg: column 1 ready guard with the sword held low in front, column 2 wind-up with the sword drawn back behind her and knees bent, column 3 long fast lunge thrust with the sword fully stretched forward in the facing direction and the back leg straight, column 4 recover to guard. Left hand makes a sword-finger gesture. Landscape picture, extra wide gaps between columns for the sword. Clean square pixels of one size, dark outline, flat pure magenta #FF00FF background, wide magenta gaps, no figure or sword touches or overlaps another, no shadows, no motion trails, no glow, no text, no grid lines. 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back with long hair covering the back.
```

## raw/casual_raw.jpg

```text
Pixel art sheet of the same young woman as in sheet.jpg but in the disguise from face.jpg: worn grey-blue coarse cloth tunic with small beige patches, torn hem to the knees over dark trousers, beige under-sleeves, brown cloth wrist wraps, dark sash belt, black hair in a low ponytail over one shoulder tied with a navy ribbon, no bun, no hairpin, a small green foxtail grass stalk in her mouth, dark cloth shoes, no sword and no scabbard. Column 1: standing, both feet flat. Column 2: same pose breathing, almost identical. Column 3: holds out an old beige thread-bound booklet with both hands. Column 4: holds the booklet at her waist with one hand and raises the other hand beside her mouth as if whispering a sales pitch. Clean square pixels of one size, dark outline, flat pure magenta #FF00FF background, wide magenta gaps, no figure or sword touches or overlaps another, no shadows, no motion trails, no glow, no text, no grid lines. 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back with long hair covering the back.
```
