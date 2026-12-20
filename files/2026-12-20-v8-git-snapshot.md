# v8+v8.1 里程碑本地 Git 快照归档报告

## 归档元数据
| 字段 | 值 |
| :--- | :--- |
| **仓库路径** | `/Users/kaihe/projects/2dhd` |
| **分支** | `master` |
| **Commit SHA** | `acb7779d689a106f003548859c4cd152bb958f29` (`acb7779`) |
| **Commit Message** | `feat(godot-v8): add tactical grid battle system, eye-level skill camera, 4-act ultimate VFX, and README` |
| **附注标签 (Tag)** | `v8-cuihu-godot-battle-grid` |
| **Tag 说明** | `Godot 4.7 v8+v8.1 里程碑：棋盘回合制演武 + 平视切镜/纯白闪白/顿帧/泼墨大字/3.33s 四幕翠湖剑阵 + 207/207 全门禁 + README.md` |
| **文件变更统计** | `78 files changed, 11706 insertions(+), 68 deletions(-)` |
| **远端推送** | 未执行（当前无 `git remote`，按要求仅本地归档，不 `git push`） |

## 纳入归档的核心变更范围
- **根目录说明文档 (`README.md`)**：新增项目总览、架构与目录说明、运行与验收指南。
- **v8 演武资产流水线 (`assets_build/09_battle_v8/`, `assets_build/exports/battle_v8/`)**：新增 `battle_v8_assets.json`、`process_battle_assets.py`、原始参考图（`wood_dummy_raw.jpg`、`portrait_swordsman_raw.jpg`、`portrait_dummy_raw.jpg`），以及导出的 6 张技能图标（`icon_skill_1_basic.png` ~ `icon_skill_6_qi.png`）、2 张头像（`portrait_swordsman.png`、`portrait_dummy.png`）、木人桩精灵表与法线贴图（`wood_dummy_sheet.png`、`wood_dummy_normal.png`）。
- **Godot 4.7 v8/v8.1 棋盘回合制演武系统 (`demos/godot-cuihu/`)**：
  - 新增纹理与对应 `.import`：6 张技能图标、2 张头像、木人桩精灵表与法线贴图。
  - 新增脚本与对应 `.uid`：`battle_cinematic_vfx.gd`、`battle_grid.gd`、`battle_hud.gd`、`battle_manager.gd`、`battle_stage.gd`、`battle_unit.gd`。
  - 新增着色器与对应 `.uid`：`battle_cinematic_vfx.gdshader`、`battle_grid.gdshader`。
  - 同步更新：`atmosphere_system.gd`、`collision_builder.gd`、`hud.gd`、`main.gd`、`player_controller.gd`、`sword_vfx.gd`、`pixel_sprite_normal.gdshader`。
- **交付报告与实机验收截图 (`files/`)**：新增 `2026-12-20-v7-git-snapshot.md`、`2026-12-20-battle-v8-assets.md`、`2026-12-20-godot-cuihu-v8-battle-grid.md`、`2026-12-20-godot-cuihu-v8-1-battle-impact.md`、`battle-v8-assets-board.png` 及 10 张 v8/v8.1 实机验收截图（`godot-cuihu-v8-battle-aim-hover.png`、`godot-cuihu-v8-battle-basic-topdown.png`、`godot-cuihu-v8-battle-move.png`、`godot-cuihu-v8-battle-ult-cast.png`、`godot-cuihu-v8-battle-winter-dusk.png`、`godot-cuihu-v8-cinematic-qi-pillar.png`、`godot-cuihu-v8-cinematic-sweep.png`、`godot-cuihu-v8-cinematic-ult-peak.png`、`godot-cuihu-v8-cinematic-windup.png`、`godot-cuihu-v8-explore-dummy.png`）。
- **长期记忆与待办 (`memory/`, `tasks.md`)**：新增 `memory/godot-hd2d-tactical-grid-battle.md`，更新 `memory/MEMORY.md` 与 `tasks.md`。

> [!NOTE]
> `.gitignore` 已正确忽略 `.godot/`、`__pycache__/`、`.DS_Store`、`*.log`、`project.json`、`sessions/`、`.agents/`；本次提交未包含任何大于 5MB 的异常文件或临时缓存。提交后 `git status --short` 为空，工作区干净。

## 安全回滚命令
如需回滚至 v8+v8.1 里程碑状态（仅限本地工作区恢复）：
```bash
# 查看标签与提交详情
git show v8-cuihu-godot-battle-grid --stat

# 基于 v8 标签创建恢复分支（推荐，不破坏当前分支历史）
git checkout -b rollback/v8-cuihu v8-cuihu-godot-battle-grid

# 或将当前分支硬重置到 v8 里程碑（会丢弃之后未提交的本地更改）
git reset --hard v8-cuihu-godot-battle-grid
```
