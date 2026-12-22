# 任务 #25：门派面板

- 新增 `scripts/sect_panel_ui.gd`（`SectPanelUI`），按 G 键开关，Esc 也可关闭。面板只读，所有数据都来自 `SectManager` 和 `SectStoryDirector`，脚本里不写具体门派。
- 布局分三栏，下面一条底栏：
  - **左栏**：身份、师父、气运（含支持度上限）、晋升条件（✓ / ✗），以及门忠条、支持度条和支持度档位阶梯。被气运上限挡住的档位显示为灰色。
  - **中栏**：今日差事（待办 / 已毕 / 今日已办砸）和门派特权（可用 / 需支持度 N / 停用至第 N 日）。
  - **右栏**：门规（严重程度、已犯次数、几次逐出、罚则）和思过倒计时。
  - **底栏**：门派大事的进度（未开启及条件 / 查案线索 / 擂台场次 / 已落定）和出师条件。
- 散人状态下列出各门派能否入山；出师、叛门、被逐也各有对应视图。
- 面板开着时会锁住角色、拦下其他按键。对话中打不开面板，成长面板开着时按 G 也不会打开。两个面板不会同时出现。
- `sect_content.json` 新增 `privilege_labels`。HUD 底栏提示加上了「G 门派」。
- 门禁：新增 `--verify-sect-panel`，共 27 项，已加入 `run_checks.sh`。截图：`--capture-sect-panel=<png>,<none|member|confined|graduated|hunted>`。

截图：`files/2026-12-21-task25-sect-panel-member.png`、`files/2026-12-21-task25-sect-panel-confined.png`
