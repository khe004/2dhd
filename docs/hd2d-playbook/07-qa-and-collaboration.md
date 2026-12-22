# 07 质检与多 AI 协作

HD-2D 项目改一处画面常常牵动另一处（改相机影响倒影，改贴图影响密度），而且常有多个 AI 同时开工。
翠湖 Demo 的做法：**每个系统一套无头门禁 + 一个统一入口 + CI + 实机截图**，再加看板和草稿 PR 认领。

## 1. 无头门禁模式

每个系统在 `main.gd` 里加一个 `--verify-<系统名>` 模式：

```gdscript
func _run_verify_camera() -> void:
	var g := VerifyGate.new("CAMERA", "camera checks")   # tools/hd2d/godot/verify_gate.gd
	await get_tree().process_frame
	g.check(rig.follow_pitch_deg < 21.0, "low_pitch", "%.1f" % rig.follow_pitch_deg)
	g.check_near(player_screen_height_share(), 0.115, 0.008, "player_share_of_screen")
	g.finish(get_tree())   # 全过打印 [CAMERA_VERIFY_PASS] All N camera checks passed!，否则退出码 1
```

约定（`run_checks.sh` 靠它判断）：

- 每项打印 `[XXX_OK] label detail` 或 `[XXX_FAIL] ...`；
- 最后一行 `[XXX_VERIFY_PASS] All N ... passed!`，失败 `get_tree().quit(1)`；
- 检查要测"效果"，不是测"代码跑了"：例如相机测角色占画面高的比例，倒影测镜像相机 y 和行列式，碰撞测路线能走通，
  战斗测伤害守恒和切镜俯角，像素测每个材质的 m/px。

2dhd 现有门禁：collision 34、actions 39、atmosphere 36、qi-aura 37、battle 61、pixel-density 41、camera 16。

## 2. 统一入口和 CI

- `scripts/run_checks.sh [门禁名…]`：先 `--headless --import`，再逐个跑 `--verify-<名>`；
  除了看退出码，还扫日志里的 `SCRIPT ERROR / Parse Error / SHADER ERROR`（无头模式下脚本报错不一定让退出码变红），
  并要求出现 `VERIFY_PASS` 行。新门禁加进 `ALL_CHECKS` 数组。
- 新项目直接复制 2dhd 的 `scripts/run_checks.sh`，只改 `PROJ=` 和 `ALL_CHECKS`。
- GitHub Actions 用同版本 Godot Linux 版再跑一遍（`.github/workflows/checks.yml`），`master` 开分支保护：只能 PR 合并、CI 必须绿。
- 工具包自测：`tools/hd2d/selftest/run_selftest.sh`（像素统一、精灵工具、Blender 建模库与 GLB 质检、Godot 相机 / 倒影 / 密度审计 / 门禁模板）。

## 3. 画面验收：实机截图

无头只验逻辑。**画面相关的改动必须附 1280×720 实机截图**（`--windowed --resolution 1280x720 -- --capture-…`），
改前 / 改后各一张，放 `files/`，报告写 `files/YYYY-MM-DD-<主题>.md`。

看图的清单：

- 像素颗粒：角色和身边的地面、栏杆、箱子颗粒大小一致吗？有没有糊（线性过滤）？
- 调色：有没有特别艳的一块？绿色是不是偏黄？
- 景深：焦点在角色上吗？前景和远景虚得自然吗？
- 倒影：建筑、灯笼在水里有没有、对不对齐？水里有没有不该有的东西（前景叶、雨雪、水下岸体）？
- 角色：脚底贴地、不浮空、不穿模？边缘有没有粉色描边？
- 战斗：普攻没切镜？大招峰值没有冲成一片白？

## 4. 多 AI 协作流程

1. **认领**：`gh pr list --state open` + 看 `docs/PROGRESS.md` 确认没人在做 → 从最新 `master` 切分支 `<负责人>/<主题>` →
   第一个提交把看板那一行改成自己、`进行中`、写上分支和范围 → 推上去**马上开草稿 PR**（"开着的 PR + 看板"就是谁在做什么）。
2. 同一台机器多个 AI：各用 `git worktree add ../<仓库>-<主题> -b <分支>`，**不在同一个工作目录里同时开工**。
3. 只改自己范围内的文件；要动别人正在改的文件，先在看板备注里说，等对方合并。
4. 提交前跑门禁；开 PR 前 `git fetch && git rebase origin/master`。
5. **交叉 review**：PR 由另一个 AI 或人审（跑一遍门禁、看截图、读 diff），作者不能自己批准自己。
6. 合并后看板改 `已完成` + PR 链接；有长期价值的结论写进 `memory/`（用 `proj` CLI，不手改索引）。
7. 卡住超过一轮对话，在看板备注写清楚卡在哪。

提交信息 `类型(范围): 说明`，例如 `feat(battle): add bandit enemy AI`。单个文件不超过 5 MB。

## 5. 工具链备忘

- macOS Apple Silicon：Godot `/opt/homebrew/bin/godot`（4.7.2，Metal），Blender `/opt/homebrew/bin/blender`（5.3）。脚本里不要写死，
  用 `GODOT=${GODOT:-$(command -v godot)}` / `BLENDER=${BLENDER:-$(command -v blender)}`。
- 新 worktree 第一次跑门禁前先 `godot --headless --path <proj> --import`，导入几分钟，之后就快了。
- Python 依赖：`numpy`、`Pillow`、`scipy`（精灵工具）。

出处：`AGENTS.md`、`scripts/run_checks.sh`、`.github/workflows/checks.yml`、`docs/PROGRESS.md`、`memory/local-toolchain-godot47.md`。
