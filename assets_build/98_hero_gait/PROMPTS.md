# 主角走跑视频的提示词

Google Flow，图生视频，16:9，4 秒，每条 12 额度。右侧由左侧镜像，不单独生成。
视频放 `clips/<动作>_<朝向>.mp4`，`python3 gait.py <名字>` 列出可循环的片段，填进 `CLIPS`。

| 视频 | 首帧 |
| --- | --- |
| walk_left、run_left | raw/start_walk_left.png |
| walk_front、run_front | raw/start_front.png |
| walk_back、run_back | raw/start_back.png |

## walk_left

Pixel art character walking in place, facing left, strict side profile the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame and does not move across it. Natural steady walk cycle: the two legs clearly alternate, thighs swing from the hip, arms swing opposite to the legs, ponytail and ribbon sway slightly. The body never turns toward the viewer. Keep the same face, clothes, colours and crisp square pixels. Plain flat pure green background, no shadow, no floor, no text, no effects. Full body always in frame.

## run_left

Pixel art character running in place, facing left, strict side profile the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame and does not move across it. Fast energetic run cycle: the body leans slightly forward, the two legs clearly alternate, each thigh drives high to the front and then kicks back, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, ponytail and ribbon stream behind. The body never turns toward the viewer. Eyes open, mouth closed. Keep the same face, clothes, colours and crisp square pixels. Plain flat pure green background, no shadow, no floor, no dust, no text, no effects. Full body always in frame.

## walk_front

Pixel art character walking in place, facing the viewer, strict front view the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame, always the same size, and does not come closer. Natural steady walk cycle: left and right legs clearly alternate, one knee lifts while the other leg stands, arms swing opposite to the legs, scarf and ribbon sway slightly. The body never turns to the side. Eyes open, mouth closed. Keep the same face, clothes, colours and crisp square pixels. Plain flat pure green background, no shadow, no floor, no text, no effects. Full body always in frame.

## walk_back

Pixel art character walking in place, seen from behind, strict back view the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame, always the same size, and does not move away. Natural steady walk cycle: left and right legs clearly alternate, one heel lifts while the other leg stands, arms swing opposite to the legs, ponytail and ribbon sway slightly. The body never turns and the face is never visible. Keep the same clothes, colours and crisp square pixels. Plain flat pure green background, no shadow, no floor, no text, no effects. Full body always in frame.

## run_front

Pixel art character running in place, facing the viewer, strict front view the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame, always the same size, and does not come closer. Fast energetic run cycle: left and right legs clearly alternate, knees lift high, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, scarf and ribbon bounce. The body never turns to the side. Eyes open, mouth closed. Keep the same face, clothes, colours and crisp square pixels. Plain flat pure green background, no shadow, no floor, no dust, no text, no effects. Full body always in frame.

## run_back

Pixel art character running in place, seen from behind, strict back view the whole time. Locked static camera, no zoom, no pan. The character stays in the centre of the frame, always the same size, and does not move away. Fast energetic run cycle: left and right legs clearly alternate, heels kick up behind, both feet leave the ground for a moment, elbows bent and arms pumping opposite to the legs, ponytail and ribbon bounce. The body never turns and the face is never visible. Keep the same clothes, colours and crisp square pixels. Plain flat pure green background, no shadow, no floor, no dust, no text, no effects. Full body always in frame.
