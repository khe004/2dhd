# 任务 #27：叛门追杀遭遇战

- 叛出师门后、门派仍在追杀期间，每次进入野外区域（`is_safe_zone` 为 false 且不属于任何门派驻地，目前只有黑风官道）都要按门派配置掷一次，武当的概率是 `chance` 0.6。掷中就会被执法弟子拦路，一天最多一次。
- 被拦下时有三个选项：拔剑应战、自废本门心法赎罪、缴纳赎罪银。直接关掉对话也会开打，伏击时跑不掉。如果赎罪失败（例如银两不够），也照样开打。
- 应战是一场真实的棋盘战斗，对手是两名武当执法弟子（遭遇 `wudang_hunt_squad`，三个新招式）：
  - 打赢累计 `give_up_after` 次（武当为 2 次）后，执法堂不再追杀。新接口 `SectManager.end_hunt()` 会解除 `hunted` 状态，但玩家仍然算叛徒。
  - 打输或撤出战斗，罚没 `lose_silver_pct`（武当为 20%）的银两，追杀继续。
- 追杀进度（`hunt_last_day`、`hunt_wins`）写进了存档。门派面板也会显示“执法堂已不再追你”。
- 门禁：`--verify-wudang-sect` 增至 95 项。覆盖的情况有：城内不会被伏击、野外会被伏击、伏击对话没有逃走选项、应战后进入战斗、第一次打赢后追杀继续、一天只伏击一次、关掉对话照样开打、打输罚银、掷骰可能不中、两胜后不再追、存档往返、伏击时赎罪可以避免战斗。
- 截图：`--capture-wudang-sect=<png>,hunt|hunt_battle`

- 正式精灵（PR #23，任务 #28 #29）已经接入：遭遇数据里的 `sprite` 改为 `wudang_ironarm` / `wudang_twinblade` / `wudang_blackrobe` / `wudang_enforcer`，`portrait_region` 改用清单里的值；擂台登台对话和伏击对话会显示对手的 64×64 对话头像（内容字段 `portrait`）。
截图：`files/2026-12-21-task27-hunt.png`（伏击）、`files/2026-12-21-task27-hunt_battle.png`（追杀战）
