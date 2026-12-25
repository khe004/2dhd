# 师姐重做的提示词

## 定稿 A 和四张精灵表（agy）

`front_a.jpg` 照 Kai 给的立绘画，Kai 从四张候选里选的。`left_a.jpg`、`back_a.jpg` 以它为参考补画左侧和背面。
四张表都以这三张图定长相，另给一张旧原稿只取姿势和排布，共同要求：

> Pixel art sheet of exactly the young woman of front.jpg, left.jpg and back.jpg: same pretty face with big dark eyes, thin brows, small pink mouth, soft chin, black hair in a high bun with jade hairpin and navy ribbon, long loose black hair, white robe with navy collar and sash, jade pendant, black wrist guards, dark boots, same head to body ratio. Take ONLY the poses and grid layout from layout.jpg, NOT its face, hair or body proportions. Clean square pixels of one size, dark outline, low-saturation colours, flat pure magenta #FF00FF background, wide magenta gaps, no shadows, no motion trails, no glow, no text, no grid lines. 4 columns by 4 rows: row 1 faces the viewer, row 2 left, row 3 right, row 4 from the back.

- `talk_raw`：站立、同一站姿、抬手说话、双手合在腰前，不带剑。
- `combat_raw`：持剑起势、蓄力、长刺、收势。
- `palm_raw`：空手抱球、收掌、弓步双推、低势一按一挡。
- `casual_raw`：打补丁的灰蓝短褐、低马尾、嘴里叼狗尾草；站立、同一站姿、双手递册子、捂嘴说悄悄话。

## 走和跑（Google Flow）

图生视频，16:9，4 秒，每条 12 额度，共 6 条。右侧由左侧镜像，不单独生成。
首帧由 `start_frames.py` 从定稿 A 抠出，放在纯品红底上（她的玉簪是绿的，不能用绿底）。
取帧跑 `gait.py`。侧面跑的视频里有一段连着两步是同一边，取的是 30 帧起、27 帧一轮的那段，两腿交替。

| 视频 | 首帧 |
| --- | --- |
| walk_left、run_left | raw/start_left.png |
| walk_front、run_front | raw/start_front.png |
| walk_back、run_back | raw/start_back.png |

### walk_left

Pixel art young woman in a white robe walking in place, facing left, strict side profile the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame and does not move across it. Light, graceful, steady walk cycle: the two legs clearly alternate, thighs swing from the hip, arms swing opposite to the legs, long loose hair, ribbon and robe hem sway slightly. The body never turns toward the viewer. The hair bun and jade hairpin stay in place. Keep the same face, clothes, colours and crisp square pixels. Plain flat pure magenta background, no shadow, no floor, no text, no effects. Full body always in frame.

### run_left

Pixel art young woman in a white robe running in place, facing left, strict side profile the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame and does not move across it. Fast light run cycle: the body leans slightly forward, the two legs clearly alternate, each knee drives to the front under the robe and then kicks back, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, long loose hair, ribbon and robe hem stream behind. The body never turns toward the viewer. Eyes open, mouth closed. The hair bun and jade hairpin stay in place. Keep the same face, clothes, colours and crisp square pixels. Plain flat pure magenta background, no shadow, no floor, no dust, no text, no effects. Full body always in frame.

### walk_front

Pixel art young woman in a white robe walking in place, facing the viewer, strict front view the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame, always the same size, and does not come closer. Light, graceful, steady walk cycle: left and right legs clearly alternate, one knee lifts while the other leg stands, arms swing opposite to the legs, long loose hair, ribbon and robe hem sway slightly. The body never turns to the side. Eyes open, mouth closed. The hair bun and jade hairpin stay in place. Keep the same face, clothes, colours and crisp square pixels. Plain flat pure magenta background, no shadow, no floor, no text, no effects. Full body always in frame.

### run_front

Pixel art young woman in a white robe running in place, facing the viewer, strict front view the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame, always the same size, and does not come closer. Fast light run cycle: left and right legs clearly alternate, knees lift high, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, long loose hair, ribbon and robe hem bounce. The body never turns to the side. Eyes open, mouth closed. The hair bun and jade hairpin stay in place. Keep the same face, clothes, colours and crisp square pixels. Plain flat pure magenta background, no shadow, no floor, no dust, no text, no effects. Full body always in frame.

### walk_back

Pixel art young woman in a white robe walking in place, seen from behind, strict back view the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame, always the same size, and does not move away. Light, graceful, steady walk cycle: left and right legs clearly alternate, one heel lifts while the other leg stands, arms swing opposite to the legs, long loose hair, ribbon and robe hem sway slightly. The body never turns and the face is never visible. The hair bun and jade hairpin stay in place. Keep the same clothes, colours and crisp square pixels. Plain flat pure magenta background, no shadow, no floor, no text, no effects. Full body always in frame.

### run_back

Pixel art young woman in a white robe running in place, seen from behind, strict back view the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame, always the same size, and does not move away. Fast light run cycle: left and right legs clearly alternate, heels kick up behind, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, long loose hair, ribbon and robe hem bounce. The body never turns and the face is never visible. The hair bun and jade hairpin stay in place. Keep the same clothes, colours and crisp square pixels. Plain flat pure magenta background, no shadow, no floor, no dust, no text, no effects. Full body always in frame.
