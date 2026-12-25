# 主角原稿和提示词

半身立绘 `raw/bust_hero_swordsman*.jpg` 是 Kai 提供的五张图，`make_busts.py` 只做抠图、对齐和底边渐隐，头像也从这里裁。

像素小人由 agy 画：走路照 Kai 的立绘（hero.jpg）和旧主角的走路表（pose_walk.png，只学体型和步子）；其余四张照画好的走路表（sheet.jpg）和旧主角对应的动作表（pose_*.png，只学动作）。`make_sprites.py` 按脸宽对齐大小，统一颜色。

## raw/walk_raw.jpg

```text
Pixel art walk cycle sheet of exactly the young man in hero.jpg: messy black hair with parted bangs, high ponytail with a dark ribbon, bright friendly dark eyes and slight smile, big soft grey-green scarf around the neck with one end hanging on the chest, olive-grey sleeveless vest with brown leather edges over a cream robe with cream short over-sleeves, brown wrapped leather bracers, dark sash and brown leather belt, small beige pouch at his right hip, dark charcoal trousers, brown boots, brown wooden scabbard sword at his left hip. Take the body proportions, pixel size, layout and leg timing from pose_walk.png but NOT its face, hair or clothes. 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back with the ponytail hanging down over the scarf. Column 1 left foot steps forward, column 2 feet together passing, column 3 right foot steps forward, column 4 feet together passing; in side views the stride is clearly open in columns 1 and 3 with opposite legs in front; arms swing a little; he never holds the sword. Clean square pixels of one size, dark brown outline, low-saturation colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure touches another, no shadows, no motion trails, no glow, no text, no grid lines.
```

## raw/run_raw.jpg

```text
Pixel art run cycle sheet of exactly the same young man as in sheet.jpg (same face, messy black hair with high ponytail and dark ribbon, grey-green scarf, olive-grey sleeveless vest with brown edges over cream robe, brown bracers, sash and belt, beige pouch at right hip, charcoal trousers, brown boots, same pixel size and body size). Copy the poses, leg timing and layout of pose_run.png exactly (body leaning forward, bent elbows pumping, wide leaping stride in columns 1 and 3 with opposite legs, one leg tucked in columns 2 and 4), but with this man's face, hair and clothes. Ponytail, ribbon and scarf end stream slightly behind. Sword stays in the brown scabbard at his left hip, never in the hand. 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back. Clean square pixels of one size, dark brown outline, low-saturation colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure or sword touches or overlaps another, no shadows, no motion trails, no slash arcs, no glow, no text, no grid lines.
```

## raw/combat_raw.jpg

```text
Pixel art sword attack sheet of exactly the same young man as in sheet.jpg (same face, messy black hair with high ponytail and dark ribbon, grey-green scarf, olive-grey sleeveless vest with brown edges over cream robe, brown bracers, sash and belt, beige pouch at right hip, charcoal trousers, brown boots, same pixel size and body size), serious focused eyes, holding a slender straight steel double-edged jian sword in his right hand, the empty brown scabbard stays at his left hip. Copy the poses and layout of pose_combat.png exactly, but with this man's face, hair and clothes: column 1 upright gathering stance with left sword-finger gesture raised and the sword held behind him, column 2 low stance with the sword drawn and pointing up forward, column 3 full slash with the arm fully stretched and the plain straight blade in the facing direction, column 4 follow-through lunge with the sword pointing low forward and the other arm stretched back. Do not draw the pale crescent arcs seen in pose_combat.png, only the straight blade. Landscape picture, extra wide gaps between columns for the sword. 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back. Clean square pixels of one size, dark brown outline, low-saturation colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure or sword touches or overlaps another, no shadows, no motion trails, no slash arcs, no glow, no text, no grid lines.
```

## raw/channel_raw.jpg

```text
Pixel art internal-energy breathing sheet of exactly the same young man as in sheet.jpg (same face, messy black hair with high ponytail and dark ribbon, grey-green scarf, olive-grey sleeveless vest with brown edges over cream robe, brown bracers, sash and belt, beige pouch at right hip, charcoal trousers, brown boots, same pixel size and body size). Copy the poses and layout of pose_channel.png exactly, but with this man's face, hair and clothes: steady wide horse stance with feet planted at the same spot in all columns, both hands held in front of the chest and belly as if holding a ball. Column 1 eyes calm, columns 2 and 3 eyes closed with the elbows, sleeves, vest hem and scarf end lifted outward by inner wind, column 4 settling back. Sword stays in the brown scabbard at his left hip. 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back. Clean square pixels of one size, dark brown outline, low-saturation colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure or sword touches or overlaps another, no shadows, no motion trails, no slash arcs, no glow, no text, no grid lines.
```

## raw/sit_raw.jpg

第一次画成了旧主角的衣服，拿那张当姿势参考（sit_poses.jpg）再画一遍。

```text
Redraw sit_poses.jpg with a different man. Keep only its 12 sitting poses, the tea cup, the layout (4 columns by 3 rows: row 1 sits facing right, row 2 sits facing left, row 3 sits facing the viewer) and its pixel size. Replace the person completely by the young man of sheet.jpg and hero.jpg: messy near-black hair with loose parted bangs and spiky ends, a high ponytail with loose hanging hair (NOT a round bun) and dark ribbon, a thick grey-green scarf wrapped around the neck with one end hanging on the chest, an olive-grey sleeveless vest with brown leather edges worn over a cream robe, brown wrapped bracers, dark sash and brown belt, small beige pouch at his right hip, dark charcoal trousers (NOT light grey), brown boots, brown scabbard at his left hip. No diagonal chest strap. Column 1 cup held at belly, column 2 cup raised to the mouth, column 3 sipping with eyes closed, column 4 lowering the cup. No stool or chair. Clean square pixels of one size, dark brown outline, low-saturation colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure touches another, no shadows, no glow, no text, no grid lines.
```

空手的拳、掌两张（任务 #94）：人照走路表（sheet.jpg），排版和步法照出招表（layout.jpg）。

## raw/fist_raw.jpg

```text
Pixel art bare-handed boxing attack sheet of exactly the same young man as in sheet.jpg (same face, messy black hair with high ponytail and dark ribbon, grey-green scarf, olive-grey sleeveless vest with brown edges over cream robe, brown bracers, sash and belt, beige pouch at right hip, charcoal trousers, brown boots, same pixel size and body size), serious focused eyes. Take the layout, body size and wide low stances from layout.jpg, but he NEVER holds a sword: both hands are empty and clearly visible, the sword stays completely inside the brown scabbard at his left hip. Column 1 upright guard, both fists closed in front of the chest. Column 2 low horse stance winding up, right fist pulled back at the waist, left palm forward. Column 3 long bow stance, right fist punched straight out at chest height with the arm fully stretched, left fist pulled to the waist. Column 4 the same bow stance settling, right forearm raised in a block, left fist punching low forward. Landscape picture, extra wide gaps between columns. 4 columns by 4 rows, 16 figures: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back. In rows 2 and 3 the attacking arm points exactly sideways in the facing direction. Clean square pixels of one size, dark brown outline, low-saturation colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure touches another, no shadows, no motion trails, no slash arcs, no glow, no text, no grid lines.
```

## raw/palm_raw.jpg

```text
Pixel art bare-handed tai chi palm sheet of exactly the same young man as in sheet.jpg (same face, messy black hair with high ponytail and dark ribbon, grey-green scarf, olive-grey sleeveless vest with brown edges over cream robe, brown bracers, sash and belt, beige pouch at right hip, charcoal trousers, brown boots, same pixel size and body size), serious focused eyes. Take the layout, body size and wide low stances from layout.jpg, but he NEVER holds a sword: both hands are empty and clearly visible, the sword stays completely inside the brown scabbard at his left hip. Column 1 standing relaxed, both open palms held in front of the belly as if holding a ball. Column 2 weight on the back leg, both open palms drawn back to the chest, elbows sunk. Column 3 long bow stance, both open palms with fingers up pushed straight forward at chest height with the arms stretched. Column 4 low stance, one open palm pressing down at the hip and the other open palm raised in front of the face, body turned. Landscape picture, extra wide gaps between columns. 4 columns by 4 rows, 16 figures: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back. In rows 2 and 3 the attacking arm points exactly sideways in the facing direction. Clean square pixels of one size, dark brown outline, low-saturation colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure touches another, no shadows, no motion trails, no slash arcs, no glow, no text, no grid lines.
```
