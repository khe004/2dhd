# v7 里程碑本地 Git 快照归档报告

## 归档元数据
| 字段 | 值 |
| :--- | :--- |
| **仓库路径** | `/Users/kaihe/projects/2dhd` |
| **分支** | `master` |
| **Commit SHA** | `b6f9f8da259ad99fc9af073913f7c30f3c5f115e` (`b6f9f8d`) |
| **Commit Message** | `feat(godot-v7): add channeling sprite sheet and 5-layer dynamic 3D Qi aura VFX` |
| **附注标签 (Tag)** | `v7-cuihu-godot-qi-aura` |
| **文件变更统计** | `37 files changed, 3432 insertions(+), 139 deletions(-)` |
| **远端推送** | 未执行（当前无 `git remote`，按要求仅本地归档，不 `git push`） |

## 纳入归档的核心变更范围
- **侠客运功聚气资产 (`assets_build/08_char_actions_v5/`, `assets_build/exports/char_actions_v5/`, `assets_build/previews/`)**：更新 `process_action_sheets.py` 与 `swordsman_actions.json`，新增原始参考图 `raw/swordsman_channel_raw.jpg`、导出的 `swordsman_channel_sheet.png` 与 `swordsman_channel_normal.png`（320x384），并更新总览预览板 `char_v5_actions_board.jpg`。
- **Godot 4.7 v7 运功聚气与五层动态 3D 斗气 (`demos/godot-cuihu/`)**：新增 `swordsman_channel_{sheet,normal}.png` 及对应 `.import`、`qi_aura_vfx.gd`、`qi_aura_plume.gdshader`、`qi_ground_vortex.gdshader`、`qi_helix_ribbon.gdshader` 及 `.uid`；同步更新 `swordsman_actions.json`、`project.godot`、`atmosphere_system.gd`、`hud.gd`、`main.gd`、`player_controller.gd`、`sword_vfx.gd` 与 `pixel_sprite_normal.gdshader`（支持 K/V 碧海青莲/紫霄玄功/纯阳金罡三色功法切换与 1.18x 强化剑气）。
- **交付报告与实机验收截图 (`files/`)**：新增 `2026-12-19-godot-cuihu-v7-qi-aura.md`、`2026-12-19-v6-git-snapshot.md`、`2026-12-20-coordinator-handoff-1.md` 及 4 张 1280x720 Metal 精修截图（`godot-cuihu-v7-qi-pier-dusk.png`、`godot-cuihu-v7-qi-slash-purple.png`、`godot-cuihu-v7-qi-snow-cyan.png`、`godot-cuihu-v7-qi-snow-purple.png`）。
- **长期记忆与待办 (`memory/`, `tasks.md`)**：更新 `memory/MEMORY.md`、`memory/hd2d-character-sprite-normal-pipeline.md` 与 `tasks.md`。

> [!NOTE]
> `.gitignore` 已正确忽略 `.godot/`、`__pycache__/`、`.DS_Store`、`*.log`、`project.json`、`sessions/`、`.agents/`；本次提交未包含任何大于 5MB 的异常文件或临时缓存（最大文件为 `files/godot-cuihu-v7-qi-pier-dusk.png`，约 1.1MB）。提交后 `git status --short` 为空，工作区干净。

## 安全回滚命令
如需回滚至 v7 里程碑状态（仅限本地工作区恢复）：
```bash
# 查看标签与提交详情
git show v7-cuihu-godot-qi-aura --stat

# 基于 v7 标签创建恢复分支（推荐，不破坏当前分支历史）
git checkout -b rollback/v7-cuihu v7-cuihu-godot-qi-aura

# 或将当前分支硬重置到 v7 里程碑（会丢弃之后未提交的本地更改）
git reset --hard v7-cuihu-godot-qi-aura
```
