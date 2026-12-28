# 路人行走视频的提示词

Google Flow，图生视频，16:9，4 秒。一张首帧 10 个人，走和跑各三条：左侧、正面、背面，右侧由左侧镜像。跑和走共用首帧；老翁和老妇不用跑，他们那两格不管。
六条都在 2026-12-28 生成，起始帧和一轮长度见 gait.py 的 CLIPS。

上排：斗笠脚夫（civ_01，换色出 07）、布帽行商（civ_02，换色出 04、06）、少年伙计（civ_05）、橙衣妇人、白衣书生。
下排：背包行商、拄杖老翁、挎篮老妇、捕快、宋明远。

## walk_left（首帧 raw/start_left.png）

```
Pixel art sprite sheet of ten separate small characters standing in a grid of two rows and five columns. Every character walks in place on its own spot, like on an invisible treadmill, all facing left, strict side profile the whole time. Locked static camera, no zoom, no pan, no cuts. Each character stays exactly in its own grid cell at the same size, never moves across the screen, never touches or overlaps a neighbour. All ten walk at the same steady even rhythm with a clear walk cycle: the near leg swings forward while the far leg goes back, then they swap, the two legs strictly alternate every step, thighs swing from the hip, heel lands first, free arms swing gently opposite to the legs. No hopping, no bouncing, no sliding. The old man with the cane taps it on the ground as he walks, the old woman keeps holding her basket, the man in the black hat keeps his hand on his sword. Nobody turns toward the viewer, nobody turns around, nobody talks. Every character keeps exactly the same face, hat, clothes, colours, proportions and crisp square pixels as in the first frame. Plain flat pure green background, no shadow, no floor, no grid lines, no dust, no text, no effects. All ten full bodies always completely in frame.
```

## walk_front（首帧 raw/start_front.png）

```
Pixel art sprite sheet of ten separate small characters standing in a grid of two rows and five columns. Every character walks in place on its own spot, like on an invisible treadmill, all facing the viewer, strict front view the whole time. Locked static camera, no zoom, no pan, no cuts. Each character stays exactly in its own grid cell, always the same size, does not come closer, never moves across the screen, never touches or overlaps a neighbour. All ten walk at the same steady even rhythm with a clear walk cycle: one knee lifts and that foot steps forward while the other leg stands, then they swap, left and right legs strictly alternate every step, free arms swing gently opposite to the legs. No hopping, no bouncing, no sliding. The old man walks with his tall curved wooden staff in the same hand, the staff stays the same shape. The old woman keeps holding her basket on the same side, the man in blue with the black hat keeps his sheathed sword at the same hip. Nobody turns to the side, nobody turns around, nobody talks, eyes open, mouths closed. Every character keeps exactly the same face, hat, clothes, colours, proportions and crisp square pixels as in the first frame. Plain flat pure green background, no shadow, no floor, no grid lines, no dust, no text, no effects. All ten full bodies always completely in frame.
```

## walk_back（首帧 raw/start_back.png）

```
Pixel art sprite sheet of ten separate small characters standing in a grid of two rows and five columns. Every character walks in place on its own spot, like on an invisible treadmill, all seen from behind, strict back view the whole time, no face is ever visible. Locked static camera, no zoom, no pan, no cuts. Each character stays exactly in its own grid cell, always the same size, does not move away, never moves across the screen, never touches or overlaps a neighbour. All ten walk at the same steady even rhythm with a clear walk cycle: one heel lifts and that foot steps while the other leg stands, then they swap, left and right legs strictly alternate every step, free arms swing gently opposite to the legs. No hopping, no bouncing, no sliding. The old man walks with his tall curved wooden staff in the same hand, the staff stays the same shape. The old woman keeps holding her basket on the same side, the man in blue with the black hat keeps his sheathed sword at the same hip, the pedlar keeps his bundle on his back. Nobody turns to the side, nobody turns around, nobody talks. Every character keeps exactly the same hat, clothes, colours, proportions and crisp square pixels as in the first frame. Plain flat pure green background, no shadow, no floor, no grid lines, no dust, no text, no effects. All ten full bodies always completely in frame.
```

## run_left（首帧 raw/start_left.png）

这一条是 Kai 直接生成的，当时的原话没留下来。下面照 run_front 改写，留给下一批用，还没试过。

```
Pixel art sprite sheet of ten separate small characters standing in a grid of two rows and five columns. Every character runs in place on its own spot, like on an invisible treadmill, all facing left, strict side profile the whole time. Locked static camera, no zoom, no pan, no cuts. Each character stays exactly in its own grid cell, always the same size, never moves across the screen, never touches or overlaps a neighbour. All ten start running right away and keep the same constant even rhythm with a clear run cycle: the near thigh swings forward while the far leg kicks back, then they swap, left and right legs strictly alternate every step, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, robe hems and hat ribbons bounce. The old man keeps his tall curved wooden staff in the same hand. The old woman keeps her basket on the same arm, the man in blue with the black hat keeps his sheathed sword at the same hip. Nobody turns toward the viewer, nobody turns around, eyes open, mouths closed. Every character keeps exactly the same face, hat, clothes, colours, proportions and crisp square pixels as in the first frame. Plain flat pure green background, no shadow, no floor, no grid lines, no dust, no text, no effects. All ten full bodies always completely in frame.
```

## run_front（首帧 raw/start_front.png）

```
Pixel art sprite sheet of ten separate small characters standing in a grid of two rows and five columns. Every character runs in place on its own spot, like on an invisible treadmill, all facing the viewer, strict front view the whole time. Locked static camera, no zoom, no pan, no cuts. Each character stays exactly in its own grid cell, always the same size, does not come closer, never moves across the screen, never touches or overlaps a neighbour. All ten start running right away and keep the same constant even rhythm with a clear run cycle: knees lift high in front, left and right legs strictly alternate every step, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, robe hems and hat ribbons bounce. The old man keeps his tall curved wooden staff in the same hand. The old woman keeps her basket on the same arm, the man in blue with the black hat keeps his sheathed sword at the same hip. Nobody turns to the side, nobody turns around, eyes open, mouths closed. Every character keeps exactly the same face, hat, clothes, colours, proportions and crisp square pixels as in the first frame. Plain flat pure green background, no shadow, no floor, no grid lines, no dust, no text, no effects. All ten full bodies always completely in frame.
```

## run_back（首帧 raw/start_back.png）

```
Pixel art sprite sheet of ten separate small characters standing in a grid of two rows and five columns. Every character runs in place on its own spot, like on an invisible treadmill, all seen from behind, strict back view the whole time, no face is ever visible. Locked static camera, no zoom, no pan, no cuts. Each character stays exactly in its own grid cell, always the same size, does not move away, never moves across the screen, never touches or overlaps a neighbour. All ten start running right away and keep the same constant even rhythm with a clear run cycle: heels kick up high behind, left and right legs strictly alternate every step, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, robe hems and hat ribbons bounce. The old man keeps his tall curved wooden staff in the same hand. The old woman keeps her basket on the same arm, the man in blue with the black hat keeps his sheathed sword at the same hip, the pedlar keeps his bundle on his back. Nobody turns to the side, nobody turns around. Every character keeps exactly the same hat, clothes, colours, proportions and crisp square pixels as in the first frame. Plain flat pure green background, no shadow, no floor, no grid lines, no dust, no text, no effects. All ten full bodies always completely in frame.
```
