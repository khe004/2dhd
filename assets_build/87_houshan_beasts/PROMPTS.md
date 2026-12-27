# 后山野兽造型候选的提示词（agy）

`candidates/` 里是原稿。第一轮按下面的描述画，参考图是现有小人放大 6 倍；像素太粗的几张再照原稿重画细一档：老虎 B、狼 A 直接照原稿重画，老虎 C、巨蟒 A 和 B、狼 B 和 C 用模糊过的原稿加一张画得细的成品当参考才画细。

## 共用

```text
Style reference: open style.png in the added directory. It shows the existing characters of the game at 6x size. Match its pixel art exactly: same big square pixels, same dark brown-black outline, same number of shades, same muted low-saturation ancient Chinese wuxia colours. The animal must look like it lives in the same game and fights those people. Do not draw any people. Real animal anatomy with a strong readable silhouette, serious and dangerous, not cute, not chibi, not a western fantasy monster, no armour, no glow, no magic effects. Layout: landscape picture, exactly two drawings of the same animal side by side at the same scale on a flat pure magenta #FF00FF background: left drawing is a calm battle stance in side view facing left, right drawing is its attack in side view facing left. Wide magenta gap between them, nothing touches the picture edge, no shadows, no ground, no text, no border.
```

## tiger_a

```text
pixel art of an old scarred man-eating South China tiger, king of the forest: faded ochre-orange coat with broad broken black stripes, gaunt powerful shoulders standing higher than the hips, one torn ear, a pale scar across one blind white eye, ragged white cheek fur, long heavy tail. About two and a half times as long as a man is wide and as tall as a man's chest. Attack: leaping forward with both front paws and claws spread and jaws wide open.
```

## tiger_b

```text
pixel art of a rare ink-black tiger of the deep fir forest: dark charcoal grey coat with even darker black stripes and thin dull-gold lines between them, pale grey belly, amber eyes, moss-green tint and a few fir needles in the thick fur along its back, low stalking body, very broad head. As long as two men lying down and as tall as a man's chest. Attack: rearing up on its hind legs, huge front paw swiping, jaws open.
```

## tiger_c

```text
pixel art of a massive white-browed mountain tiger like the guardian tigers in old Chinese ink paintings: pale straw-gold coat, bold curved brush-stroke black stripes, very large white forehead with long drooping white eyebrows, big white mane-like ruff around the neck, thick round forelegs, tail raised in an S curve. Very bulky, as tall as a man's chest. Attack: body pressed low, pouncing forward, claws out, roaring.
```

## python_a

```text
pixel art of a giant old python of a cold mountain pool: dark moss-green and black-brown body with large pale-edged diamond patches, cream belly plates, water weed hanging from its back, blunt heavy head with small amber eyes and heat pits, body as thick as a man's waist, lower body coiled in two loops, neck raised in an S curve to a little above a man's height. Attack: neck shot forward horizontally, jaws gaping, long curved teeth.
```

## python_b

```text
pixel art of a giant pale python that never sees the sun: cold jade-white and pale grey-blue scales with faint grey-green bands, ink-dark ridge along the spine, dull red eyes, long slender wedge head, black forked tongue, body as thick as a man's waist, lower body coiled in loops, neck raised in an elegant S curve a little above a man's height. Attack: neck shot forward horizontally, jaws gaping, long curved teeth.
```

## python_c

```text
pixel art of a giant ancient python almost turning into a flood dragon of Chinese legend: dark bronze and rust-brown scales with worn golden edges, two short blunt bony bumps on the brow, a row of raised rough scales down the spine, torn old scars, ochre belly plates, thick heavy neck, body as thick as a man's waist, lower body coiled in loops, neck raised in an S curve a little above a man's height. Attack: neck shot forward and down, jaws gaping, long curved teeth.
```

## wolf_a

```text
pixel art of a lean grey mountain wolf: blue-grey and dusty brown fur, black saddle on the back, pale legs and muzzle, long thin legs, ribs slightly visible, bristling neck fur, yellow eyes, head carried lower than the shoulders, bushy hanging tail. Shoulder as high as a man's hip. Attack: lunging bite, front legs off the ground, teeth bared.
```

## wolf_b

```text
pixel art of a shaggy yellow-brown Chinese highland wolf: thick ragged straw-brown and dark brown winter fur in big spiky clumps, wide neck mane, cream cheeks and chest, dark tail tip, short broad muzzle with bared teeth, sturdy legs. Shoulder as high as a man's hip. Attack: lunging bite, front legs off the ground, jaws open.
```

## wolf_c

```text
pixel art of a wolf pack leader and one ordinary wolf of the same pack, in this case the left drawing is the leader standing and the right drawing is the ordinary wolf attacking with a lunging bite: the leader is a big nearly black wolf with a silver-white mane and a white scarred muzzle, one notched ear and cold pale eyes, one quarter larger; the ordinary wolf is slimmer, dark slate grey with a light grey belly. Leader's shoulder is a little above a man's hip.
```

## 重画细一档（以狼 C 为例）

```text
base.jpg in the added directory is a blurred design sketch of a nearly black pack leader with silver-white mane and scarred muzzle on the left, slimmer slate-grey ordinary wolf attacking on the right. style.jpg is a finished sprite of a different animal from the same game. Draw the animals of base.jpg as a finished sprite picture: keep the design, colours, poses, positions and side view facing left from base.jpg, but use exactly the pixel size, amount of fine detail and shading style of style.jpg. Each animal is more than one hundred small square pixels long. Sharp detailed face, teeth, eyes and claws, fur strands or scales. Crisp small square pixels all of one size, no blur, dark brown-black outline, muted low-saturation colours, no people. Flat pure magenta #FF00FF background, wide magenta gap between the two drawings, no shadows, no text.
```

# 整套动作（三种都用 C，Kai 2026-12-24 定）

`raw/` 里是原稿，参考图是选中的候选原稿。`_side` 是照 `_walk` 第一行单独重画的侧面走路，agy 画的后腿仍然几乎不动，由 `make_beasts.py` 的 `step_hind()` 把后腿推开、收拢。

## tiger_walk

```text
Pixel art of a massive pale straw-gold white-browed tiger with a big white ruff, bold black stripes and a long ringed tail. Animation sprite sheet, a stalking walk cycle on four legs: column 1 left front leg reaches forward, column 2 legs passing close together under the body, column 3 right front leg reaches forward, column 4 legs passing close together again. Body and head stay at the same height, mouth closed, tail position almost the same. Exactly 12 separate drawings arranged in 4 columns and 3 rows, all of the same animal at exactly the same scale, evenly spaced, wide magenta gaps, nothing touches or overlaps another drawing or the picture edge. Keep exactly the design, colours, markings, pixel size and shading style of the animal in ref.jpg in the added directory. Crisp small square pixels all of one size, dark brown-black outline, muted colours, no blur. Flat pure magenta #FF00FF background, no ground, no shadows, no motion trails, no glow, no blood, no text, no grid lines, no people. Row 1 is the side view facing left. Row 2 is the front view, the animal faces the viewer directly, body foreshortened behind the head. Row 3 is the back view, seen from directly behind, walking away, the face is not visible.
```

## tiger_combat

```text
Pixel art of a massive pale straw-gold white-browed tiger with a big white ruff, bold black stripes and a long ringed tail. Attack sprite sheet: column 1 calm standing guard on four legs, mouth closed; column 2 wind-up, crouched low on bent hind legs, ears back, teeth bared; column 3 full pounce, front legs reaching forward with claws out, jaws wide open; column 4 defeated, lying on its side flat on the ground, legs stretched out, eyes closed. Exactly 12 separate drawings arranged in 4 columns and 3 rows, all of the same animal at exactly the same scale, evenly spaced, wide magenta gaps, nothing touches or overlaps another drawing or the picture edge. Keep exactly the design, colours, markings, pixel size and shading style of the animal in ref.jpg in the added directory. Crisp small square pixels all of one size, dark brown-black outline, muted colours, no blur. Flat pure magenta #FF00FF background, no ground, no shadows, no motion trails, no glow, no blood, no text, no grid lines, no people. Row 1 is the side view facing left. Row 2 is the front view, the animal faces the viewer directly, body foreshortened behind the head. Row 3 is the back view, seen from directly behind, walking away, the face is not visible.
```

## python_walk

```text
Pixel art of a giant rust-bronze python with two short blunt brow horns, a row of raised spines down the back, pale scars and ochre belly plates, coiled body with raised S-shaped neck. Animation sprite sheet, slithering forward: column 1 to 4 are four steps of one smooth loop, the coils shift along and the raised neck sways gently, head held high, mouth closed. Exactly 12 separate drawings arranged in 4 columns and 3 rows, all of the same animal at exactly the same scale, evenly spaced, wide magenta gaps, nothing touches or overlaps another drawing or the picture edge. Keep exactly the design, colours, markings, pixel size and shading style of the animal in ref.jpg in the added directory. Crisp small square pixels all of one size, dark brown-black outline, muted colours, no blur. Flat pure magenta #FF00FF background, no ground, no shadows, no motion trails, no glow, no blood, no text, no grid lines, no people. Row 1 is the side view facing left. Row 2 is the front view, the animal faces the viewer directly, body foreshortened behind the head. Row 3 is the back view, seen from directly behind, walking away, the face is not visible.
```

## python_combat

```text
Pixel art of a giant rust-bronze python with two short blunt brow horns, a row of raised spines down the back, pale scars and ochre belly plates, coiled body with raised S-shaped neck. Attack sprite sheet: column 1 calm guard with raised neck and closed mouth; column 2 wind-up, neck pulled far back and head drawn in, mouth slightly open; column 3 full strike, neck shot forward in the facing direction, jaws gaping with long fangs; column 4 defeated, the whole body lies flat and limp on the ground, head down, eyes closed. Exactly 12 separate drawings arranged in 4 columns and 3 rows, all of the same animal at exactly the same scale, evenly spaced, wide magenta gaps, nothing touches or overlaps another drawing or the picture edge. Keep exactly the design, colours, markings, pixel size and shading style of the animal in ref.jpg in the added directory. Crisp small square pixels all of one size, dark brown-black outline, muted colours, no blur. Flat pure magenta #FF00FF background, no ground, no shadows, no motion trails, no glow, no blood, no text, no grid lines, no people. Row 1 is the side view facing left. Row 2 is the front view, the animal faces the viewer directly, body foreshortened behind the head. Row 3 is the back view, seen from directly behind, walking away, the face is not visible.
```

## alpha_walk

```text
Pixel art of a big nearly black pack-leader wolf with a silver-white mane, white scarred muzzle and one notched ear. Animation sprite sheet, a stalking walk cycle on four legs: column 1 left front leg reaches forward, column 2 legs passing close together under the body, column 3 right front leg reaches forward, column 4 legs passing close together again. Body and head stay at the same height, mouth closed, tail position almost the same. Exactly 12 separate drawings arranged in 4 columns and 3 rows, all of the same animal at exactly the same scale, evenly spaced, wide magenta gaps, nothing touches or overlaps another drawing or the picture edge. Keep exactly the design, colours, markings, pixel size and shading style of the animal in ref.jpg in the added directory. Crisp small square pixels all of one size, dark brown-black outline, muted colours, no blur. Flat pure magenta #FF00FF background, no ground, no shadows, no motion trails, no glow, no blood, no text, no grid lines, no people. Row 1 is the side view facing left. Row 2 is the front view, the animal faces the viewer directly, body foreshortened behind the head. Row 3 is the back view, seen from directly behind, walking away, the face is not visible.
```

## alpha_combat

```text
Pixel art of a big nearly black pack-leader wolf with a silver-white mane, white scarred muzzle and one notched ear. Attack sprite sheet: column 1 calm standing guard on four legs, mouth closed; column 2 wind-up, crouched low on bent hind legs, ears back, teeth bared; column 3 full pounce, front legs reaching forward with claws out, jaws wide open; column 4 defeated, lying on its side flat on the ground, legs stretched out, eyes closed. Exactly 12 separate drawings arranged in 4 columns and 3 rows, all of the same animal at exactly the same scale, evenly spaced, wide magenta gaps, nothing touches or overlaps another drawing or the picture edge. Keep exactly the design, colours, markings, pixel size and shading style of the animal in ref.jpg in the added directory. Crisp small square pixels all of one size, dark brown-black outline, muted colours, no blur. Flat pure magenta #FF00FF background, no ground, no shadows, no motion trails, no glow, no blood, no text, no grid lines, no people. Row 1 is the side view facing left. Row 2 is the front view, the animal faces the viewer directly, body foreshortened behind the head. Row 3 is the back view, seen from directly behind, walking away, the face is not visible.
```

## wolf_walk

```text
Pixel art of a slim dark slate-grey mountain wolf with a light grey belly and muzzle, without any white mane. Animation sprite sheet, a stalking walk cycle on four legs: column 1 left front leg reaches forward, column 2 legs passing close together under the body, column 3 right front leg reaches forward, column 4 legs passing close together again. Body and head stay at the same height, mouth closed, tail position almost the same. Exactly 12 separate drawings arranged in 4 columns and 3 rows, all of the same animal at exactly the same scale, evenly spaced, wide magenta gaps, nothing touches or overlaps another drawing or the picture edge. Keep exactly the design, colours, markings, pixel size and shading style of the animal in ref.jpg in the added directory. Crisp small square pixels all of one size, dark brown-black outline, muted colours, no blur. Flat pure magenta #FF00FF background, no ground, no shadows, no motion trails, no glow, no blood, no text, no grid lines, no people. Row 1 is the side view facing left. Row 2 is the front view, the animal faces the viewer directly, body foreshortened behind the head. Row 3 is the back view, seen from directly behind, walking away, the face is not visible.
```

## wolf_combat

```text
Pixel art of a slim dark slate-grey mountain wolf with a light grey belly and muzzle, without any white mane. Attack sprite sheet: column 1 calm standing guard on four legs, mouth closed; column 2 wind-up, crouched low on bent hind legs, ears back, teeth bared; column 3 full pounce, front legs reaching forward with claws out, jaws wide open; column 4 defeated, lying on its side flat on the ground, legs stretched out, eyes closed. Exactly 12 separate drawings arranged in 4 columns and 3 rows, all of the same animal at exactly the same scale, evenly spaced, wide magenta gaps, nothing touches or overlaps another drawing or the picture edge. Keep exactly the design, colours, markings, pixel size and shading style of the animal in ref.jpg in the added directory. Crisp small square pixels all of one size, dark brown-black outline, muted colours, no blur. Flat pure magenta #FF00FF background, no ground, no shadows, no motion trails, no glow, no blood, no text, no grid lines, no people. Row 1 is the side view facing left. Row 2 is the front view, the animal faces the viewer directly, body foreshortened behind the head. Row 3 is the back view, seen from directly behind, walking away, the face is not visible.
```

## tiger_side

```text
ref.jpg in the added directory shows a pixel art walk cycle of a tiger in side view facing left, but the hind legs hardly move. Redraw the same four drawings with a correct four-legged walk where the hind legs step as clearly as the front legs. Column 1: near front leg stretched far forward, far front leg back, near hind leg stretched far back, far hind leg stepping far forward under the belly. Column 2: all four legs passing, near legs straight and vertical, far legs lifted and bent. Column 3: the opposite of column 1, far front leg stretched far forward, near front leg back, near hind leg stepping far forward under the belly, far hind leg stretched far back. Column 4: legs passing again, far legs straight and vertical, near legs lifted and bent. Head, body, tail, colours, markings, pixel size and shading stay exactly as in ref.jpg, and the body stays at the same height in all four. Exactly four drawings in one row, evenly spaced, wide magenta gaps, nothing touches. Crisp small square pixels, no blur, dark outline, flat pure magenta #FF00FF background, no ground, no shadows, no text, no people.
```

## alpha_side

```text
ref.jpg in the added directory shows a pixel art walk cycle of a black wolf with silver-white mane in side view facing left, but the hind legs hardly move. Redraw the same four drawings with a correct four-legged walk where the hind legs step as clearly as the front legs. Column 1: near front leg stretched far forward, far front leg back, near hind leg stretched far back, far hind leg stepping far forward under the belly. Column 2: all four legs passing, near legs straight and vertical, far legs lifted and bent. Column 3: the opposite of column 1, far front leg stretched far forward, near front leg back, near hind leg stepping far forward under the belly, far hind leg stretched far back. Column 4: legs passing again, far legs straight and vertical, near legs lifted and bent. Head, body, tail, colours, markings, pixel size and shading stay exactly as in ref.jpg, and the body stays at the same height in all four. Exactly four drawings in one row, evenly spaced, wide magenta gaps, nothing touches. Crisp small square pixels, no blur, dark outline, flat pure magenta #FF00FF background, no ground, no shadows, no text, no people.
```

## wolf_side

```text
ref.jpg in the added directory shows a pixel art walk cycle of a slate-grey wolf in side view facing left, but the hind legs hardly move. Redraw the same four drawings with a correct four-legged walk where the hind legs step as clearly as the front legs. Column 1: near front leg stretched far forward, far front leg back, near hind leg stretched far back, far hind leg stepping far forward under the belly. Column 2: all four legs passing, near legs straight and vertical, far legs lifted and bent. Column 3: the opposite of column 1, far front leg stretched far forward, near front leg back, near hind leg stepping far forward under the belly, far hind leg stretched far back. Column 4: legs passing again, far legs straight and vertical, near legs lifted and bent. Head, body, tail, colours, markings, pixel size and shading stay exactly as in ref.jpg, and the body stays at the same height in all four. Exactly four drawings in one row, evenly spaced, wide magenta gaps, nothing touches. Crisp small square pixels, no blur, dark outline, flat pure magenta #FF00FF background, no ground, no shadows, no text, no people.
```
