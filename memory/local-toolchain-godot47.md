---
name: local-toolchain-godot47
description: "Local macOS Apple Silicon toolchain: Godot 4.7.2 Forward+/Metal capture rules and headless Web verification"
type: project
created: 2026-12-16
updated: 2026-12-16
source_session: "7e6af96a-da28-42e4-a2e6-37e1624435c6"
---

本机 macOS Apple Silicon 装有 `/opt/homebrew/bin/godot`（`4.7.2.stable.official`，Metal 4.0 Forward+）、Node `v26.8.2`、Python `3.13` 及 `~/.local/bin/chrome-headless-shell`。

**Why:** Godot `--headless` 模式下无 GPU 帧缓冲会截出黑图，而 macOS 反复拉起 Chrome.app 会导致程序坞图标弹跳；同时工程 `project.godot` 需匹配 `4.7` 特性声明。
**How to apply:** Godot 验证分两步：先用 `--headless --import` / `--quit-after` 验零报错，再用短时 `--windowed --resolution 1280x720` 渲染稳定后截屏自动退出；Three.js 渲染验证一律使用 `~/.local/bin/chrome-headless-shell`（配合 Playwright/CDP），见 [[dual-engine-hd2d-architecture]]。
