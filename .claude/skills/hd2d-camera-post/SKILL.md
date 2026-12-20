---
name: hd2d-camera-post
description: 调 HD-2D 游戏的相机机位、景深、泛光、雾、色调映射和水面平面倒影。觉得角色太小、画面不够"微缩模型"、景深不对焦、倒影缺东西或多东西、昼暮氛围不对时使用。
---

# HD-2D 镜头与后期

规范全文：`docs/hd2d-playbook/04-camera-and-post.md`。工具：`tools/hd2d/godot/hd2d_camera_rig.gd`、`planar_reflection.gd`。

## 默认值（从这里起调，别从零猜）

- 探索跟随：距离 14 m、俯角 11°、偏左 7°、注视点脚上 1.1 m、FOV 26°；近景 8.6 m / 9.5° / FOV 27。
- 景深：每帧焦点 = 相机到角色距离；近处从焦点前 3.2 m 开始虚（过渡 2.2），远处焦点后 2.6 m（过渡 5.5），强度 0.24。远景机位要放宽焦点带。
- 战棋 ~37° 俯视；技能切镜 0.35 s 降到 8.4~10° 平视、相机高 2.25~2.65 m、景深 0.22，0.45 s 抬回。
- 环境：tonemap ACES（mode 3）曝光 0.96；Glow 0.52 / 0.80 / bloom 0.18 / 阈值 0.95；雾 0.011 + 空气透视 0.65；MSAA 2x。

## 步骤

1. 先截当前所有机位的 1280×720 图（`--capture-preset=<n>:<png>`），量角色在画面里的像素高度。
2. 改机位做成数据表，每个预设可单独覆盖景深；新项目直接用 `HD2DCameraRig`（`follow_target` 指向角色，`_process` 里 `update(delta)`）。
3. 倒影：用 `HD2DPlanarReflection`，水面以上实景放 Layer 1，水面 / 水底 / 水下基座 / 贴水雾 / 前景叶 / 光束 / 天气粒子放 Layer 2
   （`set_subtree_visual_layer(node, LAYER_MAIN_ONLY)`）。倒影相机关景深；镜像用重新正交化的右手基，绝不用负缩放。
4. 加 / 更新门禁 `--verify-camera`：角色屏幕高度倍数、俯角、景深焦点距离、预设数量；倒影测镜像 y 和行列式 > 0。
5. 改后再截全部机位，对比：焦点在角色上、前景远景自然虚、倒影里建筑灯笼都在且没有多余物体、高光不冲白。
