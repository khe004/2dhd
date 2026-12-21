# 看板 #4 交付报告：音效与配乐系统（AudioManager + 声景 + 门禁）

- **任务**：看板 `#4`（关联待办：`tasks.md` 第 2 项）
- **分支 / Worktree**：`gemini/audio-system`（`/Users/kaihe/projects/2dhd-audio`）
- **PR**：[#10](https://github.com/khe004/2dhd/pull/10)（已转为 Ready for Review，未自行 merge，未触发 Claude Review）
- **状态**：待 review
- **日期**：2026-12-20

---

## 1. 交付概览

```mermaid
flowchart LR
    PY["assets_build/11_audio_synth/\ngenerate_audio.py\n(CC0-1.0 原创物理建模合成)"] --> ASSETS["demos/godot-cuihu/assets/audio/\n21 个文件 · 2.24 MB\n(3 BGM + 7 Ambient + 11 SFX)"]
    ASSETS --> MGR["scripts/audio_manager.gd\nMaster ← {BGM, Ambient, SFX, UI}\n双卡槽交叉淡入 · 7 板块 Schema"]
    ATMO["AtmosphereSystem\n四季/天气/昼暮"] --> MGR
    PLAYER["PlayerController\n走/跑/剑/运功/品茶"] --> MGR
    BATTLE["BattleManager\n开战/技能/命中/胜利"] --> MGR
    MGR --> GATE["scripts/audio_verify.gd\n--verify-audio (24/24)"]
```

### 核心特性
1. **100% 原创物理建模音频管线**：`assets_build/11_audio_synth/generate_audio.py` 使用固定随机种子（`20261220`）可一键复现全部 **21 个音频文件**（总体积 **2.24 MB**，单文件最大 **337.4 KB**，远低于 5 MB 限制）。
2. **AudioBus 分层**：运行时幂等创建 `Master ← {BGM(-3.5 dB), Ambient(-2.5 dB), SFX(-1.0 dB), UI(-3.0 dB)}`，完全兼容无头 `--audio-driver Dummy`。
3. **数据化 7 板块声景 Schema**（对齐 `docs/WORLD_MAP.md` 第 4、5.1 节）：完整实现 **`jiangnan`（江南水乡）** 与 **`zhongyuan`（中原腹地）** 两套声景，预留 `guanzhong` / `jingxiang` / `bashu` / `nanling` / `xiyu` 5 个板块并支持优雅回退与 `apply_region_audio_profile(dict)` 接入。
4. **平滑交叉淡入淡出 & 天气联动**：
   - 双卡槽等功率 BGM 交叉淡入（地域切换、探索 ↔ 战斗自动切换并恢复地域探索乐）。
   - 环境声层实时响应四季 / 天气 / 昼暮（夏季晴昼启用夏蝉、黄昏柔和降噪、非冬季雨天切换细雨并压制蝉鸣、冬季降雪启用落雪静谧并禁雨禁蝉、暴雨叠加疾风骤雨、战斗适度 ducking 环境底噪）。
5. **非侵入式极简接入（零冲突避让 #3 / #12）**：未改动 `battle_manager.gd`、`battle_hud.gd`、`player_controller.gd`、`atmosphere_system.gd`；仅在 `main.gd`、`hud.gd`（底部提示追加 `M 静音`）、`scripts/run_checks.sh` 做极简挂接。
6. **有界播放器池与静音快捷键**：固定预分配 2 BGM + 7 Ambient + 10 SFX + 4 UI 共 23 个节点（零动态创建泄漏）；支持 **`M` 键一键静音切换**。

---

## 2. 音频资产清单与声学指标（21 文件 · 2.24 MB）

| ID | 分类 | 路径（`res://assets/audio/`） | 格式 | 循环 | 时长 | 体积 | 峰值 / RMS (dBFS) | 合成算法 |
| :--- | :-: | :--- | :-: | :-: | :-: | :-: | :-: | :--- |
| `bgm_jiangnan_explore` | BGM | `bgm/bgm_jiangnan_explore.ogg` | OGG | 是 | 25.60s | 337.4 KB | -2.67 / -17.50 | Karplus-Strong 古筝琶音/琵琶轮指 + 洞箫泛音 + 循环混响 |
| `bgm_zhongyuan_explore` | BGM | `bgm/bgm_zhongyuan_explore.ogg` | OGG | 是 | 24.00s | 116.1 KB | -2.11 / -18.00 | 古琴吟揉泛音 + 模态编钟 + 低沉堂鼓 + 循环混响 |
| `bgm_battle_guzheng_pipa` | BGM | `bgm/bgm_battle_guzheng_pipa.ogg` | OGG | 是 | 20.00s | 307.2 KB | -1.20 / -16.16 | 琵琶快板轮指 + 古筝五声扫弦 + 堂鼓梆子律动 |
| `amb_lake_water` | Ambient | `ambient/amb_lake_water.ogg` | OGG | 是 | 10.00s | 56.6 KB | -7.20 / -22.50 | 周期带通粉红噪声波浪 LFO + 稀疏水滴泛音 |
| `amb_summer_cicada` | Ambient | `ambient/amb_summer_cicada.ogg` | OGG | 是 | 10.00s | 68.6 KB | -7.00 / -24.00 | 双侧错相窄带调幅谐波簇（3.9–5.2 kHz） |
| `amb_breeze_pine` | Ambient | `ambient/amb_breeze_pine.ogg` | OGG | 是 | 10.00s | 89.6 KB | -6.26 / -22.50 | 双频段周期带通粉红噪声 + 慢速阵风包络 |
| `amb_rain_light` | Ambient | `ambient/amb_rain_light.ogg` | OGG | 是 | 10.00s | 157.8 KB | -8.00 / -22.00 | 高频柔化雨幕 + 170 颗荷叶雨滴颗粒 |
| `amb_snow_soft` | Ambient | `ambient/amb_snow_soft.ogg` | OGG | 是 | 10.00s | 81.4 KB | -9.73 / -25.50 | 低中频丝绒棕噪声 + 稀疏寒霜泛音 |
| `amb_storm_heavy` | Ambient | `ambient/amb_storm_heavy.ogg` | OGG | 是 | 10.00s | 123.6 KB | -5.46 / -19.50 | 厚重雨幕 + 阵风呼啸 + 循环卷绕远雷 |
| `amb_zhongyuan_bell` | Ambient | `ambient/amb_zhongyuan_bell.ogg` | OGG | 是 | 12.00s | 45.6 KB | -9.45 / -24.00 | 远山模态铜钟（C3/G2）+ 柔和山风底衬 |
| `sfx_sword_slash` | SFX | `sfx/sfx_sword_slash.wav` | WAV | 否 | 0.38s | 65.5 KB | -1.00 / -15.62 | 双频段带通破风扫频 + 金属刃鸣谐波 |
| `sfx_hit_light` | SFX | `sfx/sfx_hit_light.wav` | WAV | 否 | 0.24s | 41.4 KB | -1.86 / -14.00 | 膜振动闷击 + 中高频瞬态拍击 |
| `sfx_hit_heavy` | SFX | `sfx/sfx_hit_heavy.wav` | WAV | 否 | 0.56s | 96.5 KB | -0.90 / -13.47 | 低频重震 + 模态金属震荡 + 裂空尾音 |
| `sfx_parry_block` | SFX | `sfx/sfx_parry_block.wav` | WAV | 否 | 0.32s | 55.2 KB | -3.19 / -14.50 | 双模态钢刃交击高频衰减 + 火花瞬态 |
| `sfx_qi_channel` | SFX | `sfx/sfx_qi_channel.wav` | WAV | 否 | 0.78s | 134.4 KB | -2.84 / -15.50 | 扫频谐波气浪 + 五声泛音星芒上行 |
| `sfx_footstep_stone` | SFX | `sfx/sfx_footstep_stone.wav` | WAV | 否 | 0.14s | 24.2 KB | -3.00 / -19.33 | 短促带通石面敲击 + 砂砾高频瞬态 |
| `sfx_tea_sip` | SFX | `sfx/sfx_tea_sip.wav` | WAV | 否 | 0.58s | 100.0 KB | -3.98 / -17.50 | 带通轻抿气声 + 双模态瓷杯轻落桌面 |
| `sfx_ui_hover` | UI | `sfx/sfx_ui_hover.wav` | WAV | 否 | 0.085s | 14.7 KB | -9.10 / -21.00 | 高音竹木轻点瞬态 |
| `sfx_ui_confirm` | UI | `sfx/sfx_ui_confirm.wav` | WAV | 否 | 0.26s | 44.8 KB | -2.00 / -16.76 | Karplus-Strong 古筝 D5–A5 五度双音 |
| `sfx_battle_enter` | SFX | `sfx/sfx_battle_enter.wav` | WAV | 否 | 0.76s | 131.0 KB | -1.09 / -13.50 | 模态铜锣 + 堂鼓 + 琵琶 A 羽五声扫弦 |
| `sfx_victory` | SFX | `sfx/sfx_victory.wav` | WAV | 否 | 1.15s | 198.1 KB | -1.20 / -14.18 | 古筝五声上行琶音 + 高音轻磬收束 |

> 完整元数据、循环边界差值与哈希基准见 `demos/godot-cuihu/assets/audio/audio_manifest.json`。

### 循环衔接校验（OGG 无缝边界比）
| 音频文件 | 采样率/声道 | 首尾差 `edge` | 相邻 RMS `adj_rms` | `edge / adj_rms` |
| :--- | :-: | :-: | :-: | :-: |
| `bgm_jiangnan_explore.ogg` | 44100 / 2ch | 0.0171 | 0.0225 | **0.76×** |
| `bgm_zhongyuan_explore.ogg` | 44100 / 2ch | 0.0015 | 0.0053 | **0.29×** |
| `bgm_battle_guzheng_pipa.ogg` | 44100 / 2ch | 0.0388 | 0.0467 | **0.83×** |
| `amb_lake_water.ogg` | 44100 / 2ch | 0.0075 | 0.0052 | **1.43×** |
| `amb_snow_soft.ogg` | 44100 / 2ch | 0.0024 | 0.0086 | **0.28×** |
| `amb_storm_heavy.ogg` | 44100 / 2ch | 0.0548 | 0.0353 | **1.55×** |
| `amb_summer_cicada.ogg` | 44100 / 2ch | 0.0894 | 0.0403 | **2.22×** |
| `amb_rain_light.ogg` | 44100 / 2ch | 0.0824 | 0.0337 | **2.45×** |
| `amb_breeze_pine.ogg` | 44100 / 2ch | 0.0178 | 0.0076 | **2.33×** |
| `amb_zhongyuan_bell.ogg` | 44100 / 2ch | 0.0060 | 0.0014 | 4.36×（绝对幅值 -44 dB 不可闻） |

---

## 3. 原创授权来源声明（合规 AGENTS.md 1.1）

- **授权协议**：**CC0-1.0（Public Domain Dedication）等价授权**。
- **来源声明**：全部 21 个音频文件均由本项目自研脚本 [`assets_build/11_audio_synth/generate_audio.py`](../assets_build/11_audio_synth/generate_audio.py)（基于 `numpy` / `scipy` / `soundfile`）通过纯数学物理建模与噪声滤波程序化合成，**零外部采样、零第三方受版权保护音乐或音效、零 AI 音乐生成黑盒素材**，可随公开仓库自由再分发。

---

## 4. 改动文件清单

- **新增**：
  - `assets_build/11_audio_synth/generate_audio.py`、`assets_build/11_audio_synth/README.md`
  - `demos/godot-cuihu/assets/audio/`（21 音频 + Godot `.import` + `audio_manifest.json`）
  - `demos/godot-cuihu/scripts/audio_manager.gd`（+ `.uid`）
  - `demos/godot-cuihu/scripts/audio_verify.gd`（+ `.uid`）
  - `files/2026-12-20-task4-audio-system.md`、`files/2026-12-20-task4-smoke-1280x720.png`
- **极简修改**：
  - `demos/godot-cuihu/scripts/main.gd`（实例化并挂接 `AudioManager`、注册 `M` 静音键、注册 `--verify-audio`）
  - `demos/godot-cuihu/scripts/hud.gd`（底部操作提示追加 `M 静音`）
  - `scripts/run_checks.sh`（`ALL_CHECKS` 加入 `audio`）
  - `docs/PROGRESS.md`（更新 `#4` 状态与 PR 链接）

---

## 5. 自动化门禁与实机冒烟验证

### 5.1 全套无头回归门禁（`bash scripts/run_checks.sh` · Godot 4.7.2）
| 门禁 | 结果 | 通过数 |
| :--- | :-: | :-: |
| `import` | ✅ | 0 SCRIPT/Parse/SHADER ERROR |
| `--verify-collision` | ✅ | 34 / 34 |
| `--verify-actions` | ✅ | 39 / 39 |
| `--verify-atmosphere` | ✅ | 36 / 36 |
| `--verify-qi-aura` | ✅ | 37 / 37 |
| `--verify-battle` | ✅ | 61 / 61 |
| `--verify-pixel-density` | ✅ | 41 / 41 |
| `--verify-camera` | ✅ | 16 / 16 |
| `--verify-audio`（新增） | ✅ | **24 / 24** |
| **合计** | **全绿** | **288 / 288**（耗时 46s） |

`--verify-audio` 覆盖：清单 21 项校验、全部文件存在且 `< 5 MB`（最大 337.4 KB）、Godot 4.7 无错加载且时长合法、OGG 循环类型、AudioBus 路由、7 板块 Schema 与回退、江南 ↔ 中原地域切换、四季/天气/昼暮环境声联动、探索 ↔ 战斗 BGM 切换与恢复、`WORLD_MAP` profile 字典接入、11 个核心 SFX/UI 触发、播放器池零泄漏（`23 -> 23 children`）、`M` 键静音开关与恢复。

### 5.2 实机 1280×720 冒烟测试
- 命令：`godot --windowed --resolution 1280x720 --path demos/godot-cuihu -- --capture=/Users/kaihe/projects/2dhd-audio/files/2026-12-20-task4-smoke-1280x720.png`
- 结果：退出码 `0`，0 SCRIPT/Parse/SHADER ERROR；截图已核验（见 `files/2026-12-20-task4-smoke-1280x720.png`），底部提示栏新增 `| M 静音 |` 排版清晰居中无溢出，水面反射/茶楼/木桩/角色渲染无任何回归。

---

## 6. 后续扩展建议（供评审参考）
- 待 `#5` `WorldRouter` 合入后，在切图回调直接调用 `audio_manager.apply_region_audio_profile(region_data.audio_profile)` 即可自动切换地域声景。
- 待 `#3` 黑风寨劫匪 AI 合入后，可选在其专用攻击/格挡/阵亡处直接调用 `audio_manager.play_sfx(...)` 以细化敌人差异音效（当前 HP 变化监听已可自动兜底触发命中与重击音效）。
- Phase 3B / Phase 4 按 `docs/WORLD_MAP.md` 第 4 节声景卡扩充其余 5 个板块 BGM/环境音，将 `PROVINCE_PROFILES[prov].ready` 改为 `true` 即可平滑启用。
