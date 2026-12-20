# v4 里程碑本地 Git 快照归档报告

## 归档元数据
| 字段 | 值 |
| :--- | :--- |
| **仓库路径** | `/Users/kaihe/projects/2dhd` |
| **分支** | `master` |
| **Commit SHA** | `090dd0efe554135510d1b43a1132d10ad0a4babb` (`090dd0e`) |
| **Commit Message** | `feat(godot-v4): add dock west entry, 3D layered collision, and planar-reflection HD-2D water` |
| **附注标签 (Tag)** | `v4-cuihu-godot-nav-water` |
| **文件变更统计** | `33 files changed, 1698 insertions(+), 237 deletions(-)` |

## 纳入归档的核心变更范围
- **资产构建 (`assets_build/03_dock_boat/`, `assets_build/exports/`)**：木平台西侧 1.08m 正式入口与导出 GLB 更新。
- **Godot 4.7 场景与脚本 (`demos/godot-cuihu/`)**：三层 3D 物理碰撞 (`collision_builder.gd`)、平面镜像反射与 Reverse-Z 水体系统 (`water_system.gd`, `cuihu_water.gdshader`, `pond_bed.gdshader`, `water_mist.gdshader`)、`main.gd`、`player_controller.gd`、`environment_builder.gd`、`architecture_builder.gd`、`player.tscn`、`project.godot` 及对应 `.uid`/`.import`。
- **交付报告与实机截图 (`files/`)**：v4 导航碰撞与水体重构报告及 7 张实机截图、v3 快照报告。
- **长期记忆与待办 (`memory/`, `tasks.md`)**：`godot-hd2d-collision-and-water.md`、`dual-engine-hd2d-architecture.md`、`MEMORY.md`、`tasks.md`。

## 安全回滚命令
如需回滚至 v4 里程碑状态（仅限本地工作区恢复）：
```bash
# 查看标签与提交详情
git show v4-cuihu-godot-nav-water --stat

# 基于 v4 标签创建恢复分支（推荐，不破坏当前分支历史）
git checkout -b rollback/v4-cuihu v4-cuihu-godot-nav-water

# 或将当前分支硬重置到 v4 里程碑（会丢弃之后未提交的本地更改）
git reset --hard v4-cuihu-godot-nav-water
```
