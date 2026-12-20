---
name: hd2d-verify-gate
description: 给 Godot HD-2D 工程新增或修改无头回归门禁（--verify-<系统>）、接入 scripts/run_checks.sh 和 CI，并做 1280×720 实机截图验收。新功能要配门禁、门禁挂了要排查、或要截图证明画面效果时使用。
---

# HD-2D 门禁与截图

规范全文：`docs/hd2d-playbook/07-qa-and-collaboration.md`。模板：`tools/hd2d/godot/verify_gate.gd`。

## 新增门禁

1. 在 `main.gd` 的命令行解析里加 `--verify-<名>`，`_ready()` 末尾 `call_deferred("_run_verify_<名>")`。
2. 实现：
   ```gdscript
   func _run_verify_<名>() -> void:
   	var g := VerifyGate.new("<名大写>", "<名> checks")
   	await get_tree().process_frame
   	g.check(<条件>, "<label>", "<细节>")
   	g.finish(get_tree())
   ```
   测**效果**（屏幕像素高度、俯角、伤害和、能否走到、m/px），不是测函数被调用。需要时间推进就 `await get_tree().physics_frame` 若干次；
   有随机或时间动画的先 `set_deterministic_state(...)`。
3. 把 `<名>` 加进 `scripts/run_checks.sh` 的 `ALL_CHECKS`，并改 `AGENTS.md` 门禁说明里的数量。
4. 跑：`scripts/run_checks.sh <名>`，再跑全部 `scripts/run_checks.sh`。新 worktree 第一次先 `godot --headless --path <proj> --import`（几分钟）。

## 排查失败

- 看 `.check-logs/verify-<名>.log`：先找 `SCRIPT ERROR / Parse Error / SHADER ERROR`，再找 `_FAIL]` 行。
- 无头模式没有 GPU：截图、反射 SubViewport 不工作，门禁里别断言像素颜色。
- 超时：检查是不是 `await` 了一个在无头模式下不会触发的信号。

## 截图验收

```bash
godot --path <proj> --windowed --resolution 1280x720 -- --capture-<模式>=files/<名>.png
```
截图模式等固定帧数（16 / 32 / 52）再保存退出。改前改后各一张放 `files/`，在报告 `files/YYYY-MM-DD-<主题>.md` 里并排引用。
提交 PR 时附上，并对照 07 篇的看图清单逐项说明。

## 改了 tools/hd2d 本身

跑 `tools/hd2d/selftest/run_selftest.sh`，全部通过再提交。
