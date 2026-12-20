# v5+v6 里程碑本地 Git 快照归档报告

## 归档元数据
| 字段 | 值 |
| :--- | :--- |
| **仓库路径** | `/Users/kaihe/projects/2dhd` |
| **分支** | `master` |
| **Commit SHA** | `2481ae3fe364614fecebddb1f860b6b419130ef8` (`2481ae3`) |
| **Commit Message** | `feat(godot-v5-v6): add multi-action swordsman FSM, 3D sword slash, wind/season/weather atmosphere` |
| **附注标签 (Tag)** | `v6-cuihu-godot-actions-weather` |
| **文件变更统计** | `69 files changed, 9789 insertions(+), 255 deletions(-)` |
| **远端推送** | 未执行（按要求仅本地归档，不 `git push`） |

## 纳入归档的核心变更范围
- **侠客动作资产 (`assets_build/08_char_actions_v5/`, `assets_build/exports/char_actions_v5/`, `assets_build/previews/`)**：动作表处理脚本 `process_action_sheets.py`、原始参考图（run/combat/sit）、导出的 `swordsman_actions.json` 与法线/图集 PNG，以及总览预览板 `char_v5_actions_board.jpg`。
- **Godot 4.7 v5 多动作与剑气 (`demos/godot-cuihu/`)**：`swordsman_{run,combat,sit}_{sheet,normal}.png` 及对应 `.import`、`swordsman_actions.json`、`player_controller.gd`（多动作状态机 / 前倾疾跑 / 悠闲慢品茶）、`sword_vfx.gd`、`sword_slash_vfx.gdshader` 及 `.uid`。
- **Godot 4.7 v6 微风/四季/天气系统 (`demos/godot-cuihu/`)**：`atmosphere_system.gd`、`nature_wind_season.gdshader`、`world_season_pbr.gdshader`、`weather_particle.gdshader` 及 `.uid`；同步更新 `cuihu_water.gdshader`、`foliage_sway.gdshader`、`environment_builder.gd`、`architecture_builder.gd`、`glb_loader.gd`、`hud.gd`、`main.gd`、`texture_loader.gd`、`project.godot`。
- **交付报告与实机截图 (`files/`)**：v4 快照报告、v5 动作状态机/精修/清理报告、v6 微风四季天气报告、`2026-12-19-coordinator-handoff-1.md` 及 10 张 v5/v6 实机截图。
- **长期记忆与待办 (`memory/`, `tasks.md`)**：`godot-hd2d-atmosphere-wind-season.md`、`hd2d-character-sprite-normal-pipeline.md`、`MEMORY.md`、`tasks.md`。

> [!NOTE]
> `.gitignore` 已正确忽略 `.godot/`、`__pycache__/`、`.DS_Store`、`*.log`、`project.json`、`sessions/`、`.agents/`；本次提交未包含任何大于 5MB 的异常文件或临时缓存。

## 安全回滚命令
如需回滚至 v5+v6 里程碑状态（仅限本地工作区恢复）：
```bash
# 查看标签与提交详情
git show v6-cuihu-godot-actions-weather --stat

# 基于 v6 标签创建恢复分支（推荐，不破坏当前分支历史）
git checkout -b rollback/v6-cuihu v6-cuihu-godot-actions-weather

# 或将当前分支硬重置到 v6 里程碑（会丢弃之后未提交的本地更改）
git reset --hard v6-cuihu-godot-actions-weather
```
