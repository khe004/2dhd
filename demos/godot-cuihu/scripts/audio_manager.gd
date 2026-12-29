class_name AudioManager
extends Node

## 国风 HD-2D 音频总控（看板 #4）
## ------------------------------------------------------------
## - AudioBus 分层：Master / BGM / Ambient / SFX / UI（运行时幂等创建）
## - 数据化 7 板块声景 Schema：完整内置 jiangnan（江南水乡）与 zhongyuan（中原腹地），预留其余 5 板块
## - 双卡槽 BGM 交叉淡入淡出（地域切换、探索 ↔ 战斗）
## - 多层无缝环境声（湖水 / 夏蝉 / 松竹风 / 细雨 / 落雪 / 暴雨 / 远山晨钟），响应 AtmosphereSystem 四季/天气/昼暮
## - 定长循环复用 SFX/UI 播放器池，零节点泄漏；完全兼容 --audio-driver Dummy 无头模式

signal mute_changed(muted: bool)
signal region_changed(region_id: String)
signal bgm_changed(bgm_id: String, in_battle: bool)

const MANIFEST_PATH := "res://assets/audio/audio_manifest.json"
const BUS_MASTER := "Master"
const BUS_BGM := "BGM"
const BUS_AMBIENT := "Ambient"
const BUS_SFX := "SFX"
const BUS_UI := "UI"

const DEFAULT_BUS_DB := {
	"BGM": -3.5,
	"Ambient": -2.5,
	"SFX": -1.0,
	"UI": -3.0,
}

const BGM_CROSSFADE_SEC := 1.25
const AMBIENT_FADE_SPEED := 1.65
const SFX_POOL_SIZE := 10
const UI_POOL_SIZE := 4
const MAX_AUDIO_FILE_BYTES := 5 * 1024 * 1024

const AUDIO_PATHS := {
	# BGM
	"bgm_jiangnan_explore": "res://assets/audio/bgm/bgm_jiangnan_explore.ogg",
	"bgm_zhongyuan_explore": "res://assets/audio/bgm/bgm_zhongyuan_explore.ogg",
	"bgm_battle_guzheng_pipa": "res://assets/audio/bgm/bgm_battle_guzheng_pipa.ogg",
	# Ambient
	"amb_lake_water": "res://assets/audio/ambient/amb_lake_water.ogg",
	"amb_summer_cicada": "res://assets/audio/ambient/amb_summer_cicada.ogg",
	"amb_breeze_pine": "res://assets/audio/ambient/amb_breeze_pine.ogg",
	"amb_rain_light": "res://assets/audio/ambient/amb_rain_light.ogg",
	"amb_snow_soft": "res://assets/audio/ambient/amb_snow_soft.ogg",
	"amb_storm_heavy": "res://assets/audio/ambient/amb_storm_heavy.ogg",
	"amb_zhongyuan_bell": "res://assets/audio/ambient/amb_zhongyuan_bell.ogg",
	"amb_luoyang_market": "res://assets/audio/ambient/ambient_luoyang_market.ogg",
	# SFX
	"sfx_sword_slash": "res://assets/audio/sfx/sfx_sword_slash.wav",
	"sfx_hit_light": "res://assets/audio/sfx/sfx_hit_light.wav",
	"sfx_hit_heavy": "res://assets/audio/sfx/sfx_hit_heavy.wav",
	"sfx_parry_block": "res://assets/audio/sfx/sfx_parry_block.wav",
	"sfx_qi_channel": "res://assets/audio/sfx/sfx_qi_channel.wav",
	"sfx_footstep_stone": "res://assets/audio/sfx/sfx_footstep_stone.wav",
	"sfx_tea_sip": "res://assets/audio/sfx/sfx_tea_sip.wav",
	"sfx_ui_hover": "res://assets/audio/sfx/sfx_ui_hover.wav",
	"sfx_ui_confirm": "res://assets/audio/sfx/sfx_ui_confirm.wav",
	"sfx_battle_enter": "res://assets/audio/sfx/sfx_battle_enter.wav",
	"sfx_victory": "res://assets/audio/sfx/sfx_victory.wav",
	# 各种兵器（WeaponSounds 决定谁用哪个）
	"sfx_sword_swing": "res://assets/audio/sfx/sfx_sword_swing.wav",
	"sfx_sword_hit": "res://assets/audio/sfx/sfx_sword_hit.wav",
	"sfx_blade_swing": "res://assets/audio/sfx/sfx_blade_swing.wav",
	"sfx_blade_hit": "res://assets/audio/sfx/sfx_blade_hit.wav",
	"sfx_fist_swing": "res://assets/audio/sfx/sfx_fist_swing.wav",
	"sfx_fist_hit": "res://assets/audio/sfx/sfx_fist_hit.wav",
}

const BGM_IDS: Array[String] = [
	"bgm_jiangnan_explore",
	"bgm_zhongyuan_explore",
	"bgm_battle_guzheng_pipa",
]

const AMBIENT_IDS: Array[String] = [
	"amb_lake_water",
	"amb_summer_cicada",
	"amb_breeze_pine",
	"amb_rain_light",
	"amb_snow_soft",
	"amb_storm_heavy",
	"amb_zhongyuan_bell",
	"amb_luoyang_market",
]

const SFX_IDS: Array[String] = [
	"sfx_sword_slash",
	"sfx_hit_light",
	"sfx_hit_heavy",
	"sfx_parry_block",
	"sfx_qi_channel",
	"sfx_footstep_stone",
	"sfx_tea_sip",
	"sfx_ui_hover",
	"sfx_ui_confirm",
	"sfx_battle_enter",
	"sfx_victory",
	"sfx_sword_swing",
	"sfx_sword_hit",
	"sfx_blade_swing",
	"sfx_blade_hit",
	"sfx_fist_swing",
	"sfx_fist_hit",
]

## 对齐 docs/WORLD_MAP.md 第 4 节：7 大地理板块声景配置表
## 首版完整实现 jiangnan（江南水乡）与 zhongyuan（中原腹地），其余 5 板块预留 Schema 并优雅回退。
const PROVINCE_PROFILES := {
	"jiangnan": {
		"display_name": "江南水乡",
		"ready": true,
		"fallback": "jiangnan",
		"bgm_explore": "bgm_jiangnan_explore",
		"bgm_battle": "bgm_battle_guzheng_pipa",
		"base_ambient": {
			"amb_lake_water": 0.58,
			"amb_breeze_pine": 0.24,
		},
		"season_ambient": {
			AtmosphereSystem.Season.SUMMER: {"amb_summer_cicada": 0.42},
			AtmosphereSystem.Season.AUTUMN: {"amb_breeze_pine": 0.42},
			AtmosphereSystem.Season.WINTER: {"amb_snow_soft": 0.28, "amb_lake_water": 0.22},
			AtmosphereSystem.Season.SPRING: {"amb_breeze_pine": 0.30, "amb_lake_water": 0.62},
		},
		"dusk_ambient_scale": {
			"amb_summer_cicada": 0.55,
			"amb_lake_water": 1.12,
			"amb_breeze_pine": 0.85,
		},
		"battle_ambient_duck": 0.38,
	},
	"zhongyuan": {
		"display_name": "中原腹地",
		"ready": true,
		"fallback": "zhongyuan",
		"bgm_explore": "bgm_zhongyuan_explore",
		"bgm_battle": "bgm_battle_guzheng_pipa",
		"base_ambient": {
			"amb_breeze_pine": 0.46,
			"amb_zhongyuan_bell": 0.52,
		},
		"season_ambient": {
			AtmosphereSystem.Season.SUMMER: {"amb_summer_cicada": 0.22, "amb_breeze_pine": 0.38},
			AtmosphereSystem.Season.AUTUMN: {"amb_breeze_pine": 0.56, "amb_zhongyuan_bell": 0.58},
			AtmosphereSystem.Season.WINTER: {"amb_snow_soft": 0.42, "amb_zhongyuan_bell": 0.46},
			AtmosphereSystem.Season.SPRING: {"amb_breeze_pine": 0.40, "amb_zhongyuan_bell": 0.48},
		},
		"dusk_ambient_scale": {
			"amb_zhongyuan_bell": 1.24,
			"amb_summer_cicada": 0.40,
		},
		"battle_ambient_duck": 0.35,
	},
	# 预留其余 5 大地理板块 Schema（待对应资产扩充后切换 ready=true）
	"guanzhong": {
		"display_name": "关中秦川",
		"ready": false,
		"fallback": "zhongyuan",
		"bgm_explore": "bgm_guanzhong_xiao_zheng",
		"bgm_battle": "bgm_battle_guzheng_pipa",
	},
	"jingxiang": {
		"display_name": "荆襄江汉",
		"ready": false,
		"fallback": "jiangnan",
		"bgm_explore": "bgm_jingxiang_tao",
		"bgm_battle": "bgm_battle_guzheng_pipa",
	},
	"bashu": {
		"display_name": "巴蜀天府",
		"ready": false,
		"fallback": "jiangnan",
		"bgm_explore": "bgm_bashu_bamboo",
		"bgm_battle": "bgm_battle_guzheng_pipa",
	},
	"nanling": {
		"display_name": "南岭苗疆",
		"ready": false,
		"fallback": "jiangnan",
		"bgm_explore": "bgm_nanling_mist",
		"bgm_battle": "bgm_battle_guzheng_pipa",
	},
	"xiyu": {
		"display_name": "西域雪原",
		"ready": false,
		"fallback": "zhongyuan",
		"bgm_explore": "bgm_xiyu_snow",
		"bgm_battle": "bgm_battle_guzheng_pipa",
	},
}

var _streams: Dictionary = {}
var _buses_ready: bool = false
var _initialized: bool = false

# BGM 双卡槽交叉淡入播放器
var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_gains: Array[float] = [0.0, 0.0]
var _bgm_active_idx: int = 0
var _bgm_fading: bool = false
var _bgm_fade_elapsed: float = 0.0
var _bgm_fade_duration: float = BGM_CROSSFADE_SEC
var _current_bgm_id: String = ""

# 环境声层播放器与平滑权重
var _ambient_players: Dictionary = {}
var _ambient_cur_gain: Dictionary = {}
var _ambient_target_gain: Dictionary = {}

# 有界 SFX 与 UI 播放器池（严禁运行时无限创建节点）
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _ui_pool: Array[AudioStreamPlayer] = []
var _ui_cursor: int = 0

# 运行态
var current_region_id: String = "jiangnan"
var resolved_region_id: String = "jiangnan"
var current_season: int = AtmosphereSystem.Season.SUMMER
var current_weather: int = AtmosphereSystem.Weather.CLEAR
var current_dusk: bool = false
var in_battle_mode: bool = false
var is_muted_state: bool = false
var _market_ambient_level: float = 0.0

# 观测引用（避免侵入修改 player_controller.gd 与 battle_manager.gd）
var _player_ref: PlayerController = null
var _battle_ref: BattleManager = null
var _atmo_ref: AtmosphereSystem = null
var _hud_ref: CuihuHUD = null

var _last_player_state: int = -1
var _last_player_frame: int = -1
var _last_tea_phase: int = -1
var _footstep_cooldown: float = 0.0
var _last_battle_phase: int = -1
var _last_hero_hp: int = -1
var _last_dummy_hps: Dictionary = {}
var _swinger: BattleUnit = null # 这会儿在出招的人
var _swing_kind: String = ""
var _uses_damage_signal: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# 统计遥测（供 --verify-audio 使用）
var _sfx_play_counts: Dictionary = {}
var _total_sfx_plays: int = 0
var _bgm_switch_count: int = 0
var _region_switch_count: int = 0
var _connected_buttons: Array[int] = []


func _ready() -> void:
	_rng.seed = 20261220
	initialize()


func initialize() -> void:
	if _initialized:
		return
	_initialized = true
	_ensure_audio_buses()
	_preload_streams()
	_build_player_pools()
	set_region("jiangnan", true)
	sync_atmosphere(current_season, current_weather, current_dusk, true)
	_apply_bgm_volumes()
	_apply_ambient_volumes()


func _ensure_audio_buses() -> void:
	if _buses_ready:
		return
	for bus_name in [BUS_BGM, BUS_AMBIENT, BUS_SFX, BUS_UI]:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx == -1:
			AudioServer.add_bus()
			idx = AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, BUS_MASTER)
		var target_db := float(DEFAULT_BUS_DB.get(bus_name, 0.0))
		AudioServer.set_bus_volume_db(idx, target_db)
	_buses_ready = true


func _preload_streams() -> void:
	for id_var in AUDIO_PATHS.keys():
		var id: String = str(id_var)
		var path: String = str(AUDIO_PATHS[id])
		if not ResourceLoader.exists(path):
			push_warning("AudioManager: missing resource %s" % path)
			continue
		var stream := load(path) as AudioStream
		if stream == null:
			push_warning("AudioManager: failed to load %s" % path)
			continue
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = (id in BGM_IDS) or (id in AMBIENT_IDS)
		_streams[id] = stream


func _build_player_pools() -> void:
	for i in range(2):
		var bp := AudioStreamPlayer.new()
		bp.name = "BGMPlayer_%d" % i
		bp.bus = BUS_BGM
		bp.volume_db = -80.0
		add_child(bp)
		_bgm_players.append(bp)

	for amb_id in AMBIENT_IDS:
		var ap := AudioStreamPlayer.new()
		ap.name = "Amb_%s" % amb_id
		ap.bus = BUS_AMBIENT
		ap.volume_db = -80.0
		if _streams.has(amb_id):
			ap.stream = _streams[amb_id]
		add_child(ap)
		_ambient_players[amb_id] = ap
		_ambient_cur_gain[amb_id] = 0.0
		_ambient_target_gain[amb_id] = 0.0

	for i in range(SFX_POOL_SIZE):
		var sp := AudioStreamPlayer.new()
		sp.name = "SFXPlayer_%d" % i
		sp.bus = BUS_SFX
		add_child(sp)
		_sfx_pool.append(sp)

	for i in range(UI_POOL_SIZE):
		var up := AudioStreamPlayer.new()
		up.name = "UIPlayer_%d" % i
		up.bus = BUS_UI
		add_child(up)
		_ui_pool.append(up)


func attach_scene_refs(
	player_ref: PlayerController,
	battle_ref: BattleManager,
	atmo_ref: AtmosphereSystem,
	hud_ref: CuihuHUD
) -> void:
	initialize()
	_player_ref = player_ref
	_battle_ref = battle_ref
	_atmo_ref = atmo_ref
	_hud_ref = hud_ref

	if _atmo_ref != null:
		if not _atmo_ref.state_changed.is_connected(_on_atmosphere_state_changed):
			_atmo_ref.state_changed.connect(_on_atmosphere_state_changed)
		sync_atmosphere(_atmo_ref.current_season, _atmo_ref.current_weather, _atmo_ref.is_dusk, true)

	if _player_ref != null:
		_last_player_state = int(_player_ref.state)
		_last_player_frame = _player_ref.anim_frame
		_last_tea_phase = int(_player_ref.tea_phase)
		if not _player_ref.qi_burst_triggered.is_connected(_on_player_qi_burst):
			_player_ref.qi_burst_triggered.connect(_on_player_qi_burst)

	if _battle_ref != null:
		_last_battle_phase = int(_battle_ref.phase)
		if not _battle_ref.battle_entered.is_connected(_on_battle_entered):
			_battle_ref.battle_entered.connect(_on_battle_entered)
		if not _battle_ref.battle_exited.is_connected(_on_battle_exited):
			_battle_ref.battle_exited.connect(_on_battle_exited)
		# 优先订阅精确伤害信号（避免回血/中毒/护盾误触发挨打音效）；未发射该信号时自动回退 HP 轮询
		if _battle_ref.has_signal("unit_damaged"):
			_uses_damage_signal = true
			if not _battle_ref.is_connected("unit_damaged", Callable(self, "_on_battle_unit_damaged")):
				_battle_ref.connect("unit_damaged", Callable(self, "_on_battle_unit_damaged"))
		else:
			_uses_damage_signal = false
		_connect_battle_hud_signals()

	if _hud_ref != null:
		_connect_control_buttons_recursive(_hud_ref)


func _connect_battle_hud_signals() -> void:
	if _battle_ref == null or _battle_ref.hud == null:
		return
	var bh := _battle_ref.hud
	if bh.has_signal("skill_clicked") and not bh.skill_clicked.is_connected(_on_ui_skill_clicked):
		bh.skill_clicked.connect(_on_ui_skill_clicked)
	if bh.has_signal("skill_hovered") and not bh.skill_hovered.is_connected(_on_ui_skill_hovered):
		bh.skill_hovered.connect(_on_ui_skill_hovered)
	if bh.has_signal("rest_pressed") and not bh.rest_pressed.is_connected(_on_ui_confirm_void):
		bh.rest_pressed.connect(_on_ui_confirm_void)
	if bh.has_signal("restart_pressed") and not bh.restart_pressed.is_connected(_on_ui_confirm_void):
		bh.restart_pressed.connect(_on_ui_confirm_void)
	if bh.has_signal("retreat_pressed") and not bh.retreat_pressed.is_connected(_on_ui_confirm_void):
		bh.retreat_pressed.connect(_on_ui_confirm_void)
	if bh.has_signal("auto_toggled") and not bh.auto_toggled.is_connected(_on_ui_confirm_void):
		bh.auto_toggled.connect(_on_ui_confirm_void)
	if bh.has_signal("speed_toggled") and not bh.speed_toggled.is_connected(_on_ui_confirm_void):
		bh.speed_toggled.connect(_on_ui_confirm_void)
	if bh.has_signal("dummy_mode_toggled") and not bh.dummy_mode_toggled.is_connected(_on_ui_confirm_void):
		bh.dummy_mode_toggled.connect(_on_ui_confirm_void)
	if bh.has_signal("qi_style_cycled") and not bh.qi_style_cycled.is_connected(_on_ui_confirm_void):
		bh.qi_style_cycled.connect(_on_ui_confirm_void)


func _connect_control_buttons_recursive(node: Node) -> void:
	if node is BaseButton:
		var bid := node.get_instance_id()
		if not _connected_buttons.has(bid):
			_connected_buttons.append(bid)
			var btn := node as BaseButton
			btn.pressed.connect(func(): play_ui("sfx_ui_confirm"))
			btn.mouse_entered.connect(func(): play_ui("sfx_ui_hover"))
	for ch in node.get_children():
		_connect_control_buttons_recursive(ch)


# ---------------------------------------------------------------------------
# 地域声景 / 天气 / 战斗模式切换 API
# ---------------------------------------------------------------------------

func resolve_region_id(region_id: String) -> String:
	var key := region_id.strip_edges().to_lower()
	if not PROVINCE_PROFILES.has(key):
		return "jiangnan"
	var prof: Dictionary = PROVINCE_PROFILES[key]
	if bool(prof.get("ready", false)):
		return key
	return str(prof.get("fallback", "jiangnan"))


func set_region(region_id: String, immediate: bool = false) -> void:
	initialize()
	var prev_resolved := resolved_region_id
	current_region_id = region_id.strip_edges().to_lower()
	if not PROVINCE_PROFILES.has(current_region_id):
		current_region_id = "jiangnan"
	resolved_region_id = resolve_region_id(current_region_id)
	if prev_resolved != resolved_region_id or immediate:
		_region_switch_count += 1
	_recompute_ambient_targets(immediate)
	if not in_battle_mode:
		var prof: Dictionary = PROVINCE_PROFILES[resolved_region_id]
		var target_bgm: String = str(prof.get("bgm_explore", "bgm_jiangnan_explore"))
		_transition_bgm(target_bgm, immediate)
	region_changed.emit(resolved_region_id)


func apply_region_audio_profile(audio_profile: Dictionary, immediate: bool = false) -> void:
	## 兼容 docs/WORLD_MAP.md 第 5.1 节 JSON schema（audio_profile: {bgm_id, ambient_id, province}）
	var prov := str(audio_profile.get("province", current_region_id))
	if prov != "":
		set_region(prov, immediate)
	var bgm_id := str(audio_profile.get("bgm_id", ""))
	if bgm_id != "" and _streams.has(bgm_id) and not in_battle_mode:
		_transition_bgm(bgm_id, immediate)


func sync_atmosphere(season: int, weather: int, is_dusk: bool, immediate: bool = false) -> void:
	initialize()
	current_season = posmod(season, 4)
	current_weather = posmod(weather, 4)
	current_dusk = is_dusk
	_recompute_ambient_targets(immediate)


func set_city_market_level(level: float, immediate: bool = false) -> void:
	## 洛阳东市市井环境声平滑权重（进城混音、靠近东市增强，离城/进室内/战斗置 0 淡出停止）
	initialize()
	var clamped := clampf(level, 0.0, 1.0)
	if absf(clamped - _market_ambient_level) < 0.005 and not immediate:
		return
	_market_ambient_level = clamped
	_recompute_ambient_targets(immediate)


func set_battle_mode(active: bool, immediate: bool = false) -> void:
	initialize()
	if in_battle_mode == active and not immediate:
		return
	in_battle_mode = active
	var prof: Dictionary = PROVINCE_PROFILES[resolved_region_id]
	var target_bgm: String = str(prof.get("bgm_battle", "bgm_battle_guzheng_pipa")) if active else str(prof.get("bgm_explore", "bgm_jiangnan_explore"))
	_transition_bgm(target_bgm, immediate, 0.72 if active else 1.25)
	_recompute_ambient_targets(immediate)


func _recompute_ambient_targets(immediate: bool = false) -> void:
	var targets: Dictionary = {}
	for amb_id in AMBIENT_IDS:
		targets[amb_id] = 0.0

	var prof: Dictionary = PROVINCE_PROFILES[resolved_region_id]
	var base_amb: Dictionary = prof.get("base_ambient", {})
	for k in base_amb.keys():
		targets[k] = float(base_amb[k])

	var season_map: Dictionary = prof.get("season_ambient", {})
	if season_map.has(current_season):
		var sa: Dictionary = season_map[current_season]
		for k in sa.keys():
			targets[k] = float(sa[k])

	# 天气覆盖/叠加层（严格按季节区分雨/雪，确保冬天不下雨、夏季不落雪）
	match current_weather:
		AtmosphereSystem.Weather.CLEAR:
			pass
		AtmosphereSystem.Weather.MISTY:
			targets["amb_breeze_pine"] = maxf(float(targets["amb_breeze_pine"]), 0.44)
			if current_season == AtmosphereSystem.Season.SUMMER:
				targets["amb_summer_cicada"] = float(targets["amb_summer_cicada"]) * 0.45
		AtmosphereSystem.Weather.PRECIP:
			if current_season == AtmosphereSystem.Season.WINTER:
				targets["amb_snow_soft"] = maxf(float(targets["amb_snow_soft"]), 0.56)
				targets["amb_rain_light"] = 0.0
			else:
				targets["amb_rain_light"] = maxf(float(targets["amb_rain_light"]), 0.58)
				targets["amb_summer_cicada"] = 0.0
		AtmosphereSystem.Weather.STORM:
			if current_season == AtmosphereSystem.Season.WINTER:
				targets["amb_snow_soft"] = maxf(float(targets["amb_snow_soft"]), 0.72)
				targets["amb_storm_heavy"] = 0.45
				targets["amb_breeze_pine"] = maxf(float(targets["amb_breeze_pine"]), 0.65)
			else:
				targets["amb_storm_heavy"] = 0.74
				targets["amb_rain_light"] = maxf(float(targets["amb_rain_light"]), 0.35)
				targets["amb_summer_cicada"] = 0.0

	# 冬季强制静音夏蝉
	if current_season == AtmosphereSystem.Season.WINTER:
		targets["amb_summer_cicada"] = 0.0

	# 昼暮微调
	if current_dusk:
		var dusk_scales: Dictionary = prof.get("dusk_ambient_scale", {})
		for k in dusk_scales.keys():
			if targets.has(k):
				targets[k] = float(targets[k]) * float(dusk_scales[k])

	# 战斗时适度压低环境底噪，突出古筝琵琶战斗乐与剑招击打；市井人声在战斗中淡出静音
	var duck := float(prof.get("battle_ambient_duck", 0.38)) if in_battle_mode else 1.0
	targets["amb_luoyang_market"] = 0.0 if in_battle_mode else _market_ambient_level
	for amb_id in AMBIENT_IDS:
		var scale_f := 1.0 if amb_id == "amb_luoyang_market" else duck
		var t_val := clampf(float(targets.get(amb_id, 0.0)) * scale_f, 0.0, 1.0)
		_ambient_target_gain[amb_id] = t_val
		if immediate:
			_ambient_cur_gain[amb_id] = t_val
	if immediate:
		_apply_ambient_volumes()


func _transition_bgm(bgm_id: String, immediate: bool = false, duration_sec: float = BGM_CROSSFADE_SEC) -> void:
	if bgm_id == _current_bgm_id and not immediate:
		return
	if not _streams.has(bgm_id):
		return
	var stream := _streams[bgm_id] as AudioStream
	var next_idx := 1 - _bgm_active_idx
	var next_p := _bgm_players[next_idx]
	next_p.stream = stream
	next_p.play(0.0)

	_current_bgm_id = bgm_id
	_bgm_switch_count += 1

	if immediate or duration_sec <= 0.01:
		_bgm_players[_bgm_active_idx].stop()
		_bgm_gains[_bgm_active_idx] = 0.0
		_bgm_gains[next_idx] = 1.0
		_bgm_active_idx = next_idx
		_bgm_fading = false
		_apply_bgm_volumes()
	else:
		_bgm_active_idx = next_idx
		_bgm_fading = true
		_bgm_fade_elapsed = 0.0
		_bgm_fade_duration = duration_sec
	bgm_changed.emit(bgm_id, in_battle_mode)


# ---------------------------------------------------------------------------
# SFX / UI 播放与静音控制
# ---------------------------------------------------------------------------

func play_sfx(sfx_id: String, volume_db: float = 0.0, pitch_jitter: float = 0.04) -> bool:
	initialize()
	if not _streams.has(sfx_id) or _sfx_pool.is_empty():
		return false
	var p := _sfx_pool[_sfx_cursor % _sfx_pool.size()]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = _streams[sfx_id] as AudioStream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + (_rng.randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0)
	p.play()
	_sfx_play_counts[sfx_id] = int(_sfx_play_counts.get(sfx_id, 0)) + 1
	_total_sfx_plays += 1
	return true


func play_ui(sfx_id: String, volume_db: float = 0.0) -> bool:
	initialize()
	if not _streams.has(sfx_id) or _ui_pool.is_empty():
		return false
	var p := _ui_pool[_ui_cursor % _ui_pool.size()]
	_ui_cursor = (_ui_cursor + 1) % _ui_pool.size()
	p.stream = _streams[sfx_id] as AudioStream
	p.volume_db = volume_db
	p.pitch_scale = 1.0
	p.play()
	_sfx_play_counts[sfx_id] = int(_sfx_play_counts.get(sfx_id, 0)) + 1
	_total_sfx_plays += 1
	return true


func toggle_mute() -> bool:
	set_muted(not is_muted_state)
	return is_muted_state


func set_muted(muted: bool) -> void:
	_ensure_audio_buses()
	is_muted_state = muted
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
	mute_changed.emit(muted)


func is_muted() -> bool:
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		return AudioServer.is_bus_mute(master_idx)
	return is_muted_state


func set_bus_volume_linear(bus_name: String, linear: float) -> void:
	_ensure_audio_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		var clamped := clampf(linear, 0.0, 1.5)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped) if clamped > 0.0005 else -80.0)


# ---------------------------------------------------------------------------
# 每帧平滑淡入淡出 & 非侵入式游戏状态监听
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_update_bgm_crossfade(delta)
	_update_ambient_fades(delta)
	_poll_player_audio_events(delta)
	_poll_battle_audio_events()


func _update_bgm_crossfade(delta: float) -> void:
	if not _bgm_fading:
		return
	_bgm_fade_elapsed += delta
	var t := clampf(_bgm_fade_elapsed / maxf(_bgm_fade_duration, 0.01), 0.0, 1.0)
	var other_idx := 1 - _bgm_active_idx
	# 等功率淡入淡出，切换更柔和自然
	_bgm_gains[_bgm_active_idx] = sin(t * PI * 0.5)
	_bgm_gains[other_idx] = cos(t * PI * 0.5)
	_apply_bgm_volumes()
	if t >= 1.0:
		_bgm_fading = false
		_bgm_players[other_idx].stop()
		_bgm_gains[other_idx] = 0.0
		_bgm_gains[_bgm_active_idx] = 1.0
		_apply_bgm_volumes()


func _apply_bgm_volumes() -> void:
	for i in range(_bgm_players.size()):
		var g := float(_bgm_gains[i])
		_bgm_players[i].volume_db = linear_to_db(g) if g > 0.001 else -80.0


func _update_ambient_fades(delta: float) -> void:
	var dirty := false
	for amb_id in AMBIENT_IDS:
		var cur := float(_ambient_cur_gain.get(amb_id, 0.0))
		var tgt := float(_ambient_target_gain.get(amb_id, 0.0))
		if absf(cur - tgt) > 0.002:
			cur = move_toward(cur, tgt, AMBIENT_FADE_SPEED * delta)
			_ambient_cur_gain[amb_id] = cur
			dirty = true
	if dirty:
		_apply_ambient_volumes()


func _apply_ambient_volumes() -> void:
	for amb_id in AMBIENT_IDS:
		var ap := _ambient_players.get(amb_id) as AudioStreamPlayer
		if ap == null or ap.stream == null:
			continue
		var g := float(_ambient_cur_gain.get(amb_id, 0.0))
		if g > 0.004:
			ap.volume_db = linear_to_db(g)
			if not ap.playing:
				ap.play()
		else:
			ap.volume_db = -80.0
			if ap.playing:
				ap.stop()


func _poll_player_audio_events(delta: float) -> void:
	if _player_ref == null or in_battle_mode:
		return
	_footstep_cooldown = maxf(0.0, _footstep_cooldown - delta)
	var st := int(_player_ref.state)
	var fr := _player_ref.anim_frame
	var tp := int(_player_ref.tea_phase)

	if st != _last_player_state:
		if st == PlayerController.State.SKILL_SLASH:
			play_sfx("sfx_sword_slash", -0.5, 0.05)
			if _player_ref.is_near_explore_dummy():
				play_sfx("sfx_hit_light", -1.5, 0.06)
		elif st == PlayerController.State.DRAWING or st == PlayerController.State.SHEATHING:
			play_sfx("sfx_parry_block", -11.0, 0.08)
		_last_player_state = st

	# 移动脚步节奏（WALK / RUN 换帧触发 + 防抖冷却）
	if (st == PlayerController.State.WALK or st == PlayerController.State.RUN) and fr != _last_player_frame:
		if fr in [1, 3] and _footstep_cooldown <= 0.0:
			play_sfx("sfx_footstep_stone", -4.0 if st == PlayerController.State.WALK else -2.0, 0.08)
			_footstep_cooldown = 0.28 if st == PlayerController.State.WALK else 0.19
	_last_player_frame = fr

	# 品茶动作
	if st == PlayerController.State.SIT and tp == PlayerController.TeaPhase.SIP and tp != _last_tea_phase:
		play_sfx("sfx_tea_sip", -1.5, 0.03)
	_last_tea_phase = tp


func _poll_battle_audio_events() -> void:
	if _battle_ref == null or not in_battle_mode:
		_last_hero_hp = -1
		_last_dummy_hps.clear()
		return
	var ph := int(_battle_ref.phase)
	if ph != _last_battle_phase:
		if ph == BattleManager.Phase.VICTORY:
			play_sfx("sfx_victory", -0.5, 0.0)
		_last_battle_phase = ph

	# 若 BattleManager 已发射精确 unit_damaged 信号则跳过 HP 轮询，避免回血/持续伤害/护盾误判
	if _uses_damage_signal:
		return

	if _swinger != _battle_ref.active_unit:
		_swinger = null
	for unit in _battle_ref.all_units:
		if unit != null and not unit.swung.is_connected(_on_unit_swung):
			unit.swung.connect(_on_unit_swung)

	# 回退：检测战斗单位 HP 下降触发清脆/沉重打击音效（兼容未来新增任何敌人）
	if _battle_ref.hero != null:
		var hhp := _battle_ref.hero.hp
		if _last_hero_hp >= 0 and hhp < _last_hero_hp:
			var own := _hit_sound(_battle_ref.hero)
			play_sfx(own if own != "" else ("sfx_parry_block" if (_last_hero_hp - hhp) < 40 else "sfx_hit_light"), -1.0, 0.06)
		_last_hero_hp = hhp

	var skill_id := _battle_ref.last_skill_id
	var is_heavy := skill_id == "sword_array_ult" or skill_id == "cuihu_sweep"
	for unit in _battle_ref.all_units:
		if unit == null or unit.is_player:
			continue
		var uid := unit.get_instance_id()
		if _last_dummy_hps.has(uid):
			var prev_hp := int(_last_dummy_hps[uid])
			if unit.hp < prev_hp:
				var own := _hit_sound(unit)
				if own != "":
					play_sfx(own, 0.0, 0.06)
				if own == "" or is_heavy:
					play_sfx("sfx_hit_heavy" if is_heavy else "sfx_hit_light", -0.5 if is_heavy else -1.5, 0.05)
		_last_dummy_hps[uid] = unit.hp


# ---------------------------------------------------------------------------
# 信号回调
# ---------------------------------------------------------------------------

func _on_atmosphere_state_changed(season: int, weather: int, is_dusk: bool) -> void:
	sync_atmosphere(season, weather, is_dusk, false)


func _on_player_qi_burst(_world_pos: Vector3, _style_idx: int) -> void:
	play_sfx("sfx_qi_channel", -0.5, 0.03)


func _on_battle_entered() -> void:
	play_sfx("sfx_battle_enter", -1.5, 0.0)
	set_battle_mode(true, false)


func _on_battle_exited() -> void:
	set_battle_mode(false, false)


func _on_battle_unit_damaged(unit: Variant, amount: int, is_heavy: bool) -> void:
	if amount <= 0:
		return
	if _battle_ref != null and unit == _battle_ref.hero:
		play_sfx("sfx_parry_block" if amount < 40 else "sfx_hit_light", -1.0, 0.06)
	else:
		play_sfx("sfx_hit_heavy" if is_heavy else "sfx_hit_light", -0.5 if is_heavy else -1.5, 0.05)


func _on_unit_swung(u: BattleUnit) -> void:
	_swinger = u
	_swing_kind = WeaponSounds.kind_of(u)
	if in_battle_mode and WeaponSounds.SWING.has(_swing_kind):
		play_sfx(WeaponSounds.SWING[_swing_kind], -3.0, 0.05)


## 出招的人打中 target 是什么声音。空串：不是兵器打的（毒发、反震），或这种兵器还没有自己的声音
func _hit_sound(target: BattleUnit) -> String:
	return "" if _swinger == null or target == _swinger else str(WeaponSounds.HIT.get(_swing_kind, ""))


func _on_ui_skill_clicked(idx: int) -> void:
	play_ui("sfx_ui_confirm")
	if idx == 3 or idx == 5:
		play_sfx("sfx_qi_channel", -4.5, 0.02)
	elif idx == 4:
		play_sfx("sfx_sword_slash", -6.0, 0.06)


func _on_ui_skill_hovered(idx: int) -> void:
	# battle_hud.gd 在鼠标移出技能卡时会 emit skill_hovered(-1)，须过滤避免重复播放悬停音效
	if idx < 0:
		return
	play_ui("sfx_ui_hover", -3.0)


func _on_ui_confirm_void() -> void:
	play_ui("sfx_ui_confirm")


# ---------------------------------------------------------------------------
# 诊断信息（供 --verify-audio 与调试）
# ---------------------------------------------------------------------------

func get_ambient_target_gain(amb_id: String) -> float:
	return float(_ambient_target_gain.get(amb_id, 0.0))


func get_ambient_current_gain(amb_id: String) -> float:
	return float(_ambient_cur_gain.get(amb_id, 0.0))


func get_audio_stats() -> Dictionary:
	return {
		"loaded_streams": _streams.size(),
		"expected_streams": AUDIO_PATHS.size(),
		"current_region": current_region_id,
		"resolved_region": resolved_region_id,
		"current_bgm": _current_bgm_id,
		"in_battle_mode": in_battle_mode,
		"muted": is_muted(),
		"bgm_switches": _bgm_switch_count,
		"region_switches": _region_switch_count,
		"total_sfx_plays": _total_sfx_plays,
		"sfx_pool_size": _sfx_pool.size(),
		"ui_pool_size": _ui_pool.size(),
		"ambient_player_count": _ambient_players.size(),
		"child_node_count": get_child_count(),
		"ambient_targets": _ambient_target_gain.duplicate(),
		"ambient_current": _ambient_cur_gain.duplicate(),
		"sfx_counts": _sfx_play_counts.duplicate(),
	}
