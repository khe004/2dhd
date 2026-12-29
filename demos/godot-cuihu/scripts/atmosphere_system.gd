class_name AtmosphereSystem
extends Node3D

signal state_changed(season: int, weather: int, is_dusk: bool)

# Orthogonal 4-Season cycle: default SUMMER -> AUTUMN -> WINTER -> SPRING
enum Season {
	SUMMER = 0,
	AUTUMN = 1,
	WINTER = 2,
	SPRING = 3,
}

# Orthogonal 4-Weather cycle: default CLEAR -> MISTY -> PRECIP -> STORM
enum Weather {
	CLEAR = 0,
	MISTY = 1,
	PRECIP = 2,
	STORM = 3,
}

const TRANSITION_SPEED := 2.4
const WIND_DIR_BASE := Vector2(0.88, 0.47)

# Teahouse dry warm interior shelter coordinates (anti-snow & anti-wetness)
const NO_BOX := Vector3(999.0, 999.0, 999.0)
const SNOW_FLOOR := 0.14 # 翠湖水面往上一点。没有水的图、水面更低的图由 WorldRouter 改
const SHELTER_MIN := Vector3(1.85, -10.0, -3.35)
const SHELTER_MAX := Vector3(6.55, 3.40, 0.25)

## 雾浓度系数，由主场景按跟随镜头的距离给出
var fog_distance_scale: float = 1.0
var current_season: int = Season.SUMMER
var current_weather: int = Weather.CLEAR
var is_dusk: bool = false

# Smoothly interpolated runtime state
var _season_weights: Vector4 = Vector4(0.0, 1.0, 0.0, 0.0) # (spring, summer, autumn, winter)
var _dusk_f: float = 0.0
const WIND_SHADERS := [preload("res://shaders/crag_plants.gdshader"), preload("res://shaders/ground_tuft.gdshader")]
var _weather_wind_mult: float = 1.0
var _mist_f: float = 0.0
var _precip_f: float = 0.0
var _storm_f: float = 0.0
var _snow_amount: float = 0.0
var _wetness: float = 0.0
var _rain_intensity: float = 0.0

# Continuous wind/wave/rain phases (monotonic to avoid visual jumps on state transitions)
var wind_dir: Vector2 = WIND_DIR_BASE.normalized()
var wind_phase: float = 0.0
var water_phase: float = 0.0
var boat_phase: float = 0.0
var rain_time: float = 0.0
var cur_gust: float = 0.5
var cur_effective_wind: float = 1.0
var qi_gust_impulse: float = 0.0
var _elapsed: float = 0.0

# Subtle distant horizon lightning (non-winter STORM only)
var _lightning_cooldown: float = 6.5
var _lightning_timer: float = 0.0
var _lightning_flash: float = 0.0
var _cinematic_dim: float = 0.0
var _cinematic_dim_target: float = 0.0
var _cinematic_dim_speed: float = 4.2
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _deterministic_capture: bool = false

# Scene references
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var water_system: WaterSystem
var water_mat: ShaderMaterial
var mist_mats: Array[ShaderMaterial] = []
var waterfall_mat: ShaderMaterial
var waterfall_mist: GPUParticles3D
var waterfall_mist_mat: StandardMaterial3D
var god_rays_node: Node3D
var god_ray_mat: ShaderMaterial
var golden_motes: GPUParticles3D
var golden_motes_mat: StandardMaterial3D
var ink_mountain_mats: Array[StandardMaterial3D] = []
var ink_mountain_base_colors: Array[Color] = []

var boat_node: Node3D
var lantern_pivots: Array[Node3D] = []
var lantern_lights: Array[OmniLight3D] = []
var interior_light: OmniLight3D
var lattice_mats: Array[StandardMaterial3D] = []
var lantern_mats: Array[StandardMaterial3D] = []
var plaque_mats: Array[StandardMaterial3D] = []
var sword_vfx: SwordVFX
var qi_aura_vfx: QiAuraVFX

var lotus_root: Node3D
var lotus_pads_group: Node3D
var lotus_flowers_group: Node3D
var lotus_buds_group: Node3D
var lotus_pad_mat: ShaderMaterial
var lotus_flower_mat: ShaderMaterial
var lotus_bud_mat: ShaderMaterial
var fg_bush_mat: ShaderMaterial

var veg_materials: Array[ShaderMaterial] = []
var world_materials: Array[ShaderMaterial] = []

# Optional v8 Battle Stage synchronized hooks (kept separate from explore arrays so explore verify gates stay 100% invariant)
var in_battle_mode: bool = false
var battle_shelter_min: Vector3 = Vector3(0.45, -10.0, -9.15)
var battle_shelter_max: Vector3 = Vector3(5.15, 3.40, -5.55)
var battle_world_materials: Array[ShaderMaterial] = []
var battle_lantern_pivots: Array[Node3D] = []
var battle_lantern_lights: Array[OmniLight3D] = []
var battle_interior_light: OmniLight3D = null
var battle_boat_node: Node3D = null
var battle_lotus_root: Node3D = null
var battle_lotus_pads_group: Node3D = null
var battle_lotus_flowers_group: Node3D = null
var battle_lotus_buds_group: Node3D = null
var battle_qi_aura_vfx: QiAuraVFX = null
var battle_sword_vfx: SwordVFX = null

# Optional dynamic region synchronized materials (kept strictly separate from T01 explore arrays!)
var region_world_materials: Array[ShaderMaterial] = []
var region_veg_materials: Array[ShaderMaterial] = []
var region_shelter_min: Vector3 = Vector3(999.0, 999.0, 999.0)
var region_shelter_max: Vector3 = Vector3(999.0, 999.0, 999.0)
var region_env_override: Dictionary = {}
var region_has_own_leaves := false # 这张图自己带秋叶（TownAmbient），这里那份就不出
## 屋里开打，棋盘却在屋外：告诉它外面是哪一季；在室外返回 -1。由 main.gd 接上
var outdoor_season: Callable = Callable()
var _room_season := -1
var region_roofs := RoofMap.new() # 这张图的屋檐，见 roof_map.gd
var battle_roofs := RoofMap.new()
var live_roofs := region_roofs # 着色器眼下用的那张
var region_snow_floor := SNOW_FLOOR
var at_cuihu := true # SHELTER_MIN / MAX 那个盒子是翠湖茶楼的，别的图不用
var follow_target: Node3D = null # 雨、雪、花瓣、落叶跟着谁走，不然大图里走远了就没有了
## 这张图自己的日光、环境光……，每项按春夏秋冬四个颜色写；没写的用全游戏那套。天气、入夜照旧叠在上面，在这张图里开打时棋盘也用它
var region_season_palette: Dictionary = {}
var _saved_env_baseline: Dictionary = {}

# Layer 2 procedural pixel-art weather & seasonal particle systems
var particle_root: Node3D
var rain_particles: CPUParticles3D
var rain_particle_mat: ShaderMaterial
var snow_particles: CPUParticles3D
var snow_particle_mat: ShaderMaterial
var spring_petals: CPUParticles3D
var spring_catkins: CPUParticles3D
var autumn_maple_leaves: CPUParticles3D


func setup(ctx: Dictionary) -> void:
	_rng.seed = 20261219
	world_env = ctx.get("world_env")
	sun_light = ctx.get("sun_light")
	water_system = ctx.get("water_system")
	water_mat = ctx.get("water_mat")
	mist_mats = ctx.get("mist_mats", [] as Array[ShaderMaterial])
	waterfall_mat = ctx.get("waterfall_mat")
	waterfall_mist = ctx.get("waterfall_mist")
	waterfall_mist_mat = ctx.get("waterfall_mist_mat")
	god_rays_node = ctx.get("god_rays_node")
	god_ray_mat = ctx.get("god_ray_mat")
	golden_motes = ctx.get("golden_motes")
	golden_motes_mat = ctx.get("golden_motes_mat")
	ink_mountain_mats = ctx.get("ink_mountain_mats", [] as Array[StandardMaterial3D])
	ink_mountain_base_colors = ctx.get("ink_mountain_base_colors", [] as Array[Color])

	boat_node = ctx.get("boat_node")
	lantern_pivots = ctx.get("lantern_pivots", [] as Array[Node3D])
	lantern_lights = ctx.get("lantern_lights", [] as Array[OmniLight3D])
	interior_light = ctx.get("interior_light")
	lattice_mats = ctx.get("lattice_mats", [] as Array[StandardMaterial3D])
	lantern_mats = ctx.get("lantern_mats", [] as Array[StandardMaterial3D])
	plaque_mats = ctx.get("plaque_mats", [] as Array[StandardMaterial3D])
	sword_vfx = ctx.get("sword_vfx")
	qi_aura_vfx = ctx.get("qi_aura_vfx")

	lotus_root = ctx.get("lotus_root")
	lotus_pads_group = ctx.get("lotus_pads_group")
	lotus_flowers_group = ctx.get("lotus_flowers_group")
	lotus_buds_group = ctx.get("lotus_buds_group")
	lotus_pad_mat = ctx.get("lotus_pad_mat")
	lotus_flower_mat = ctx.get("lotus_flower_mat")
	lotus_bud_mat = ctx.get("lotus_bud_mat")
	fg_bush_mat = ctx.get("fg_bush_mat")

	veg_materials = ctx.get("veg_materials", [] as Array[ShaderMaterial])
	world_materials = ctx.get("world_materials", [] as Array[ShaderMaterial])

	_build_particles()
	apply_immediate()


func register_battle_stage(bctx: Dictionary) -> void:
	battle_world_materials = bctx.get("world_materials", [] as Array[ShaderMaterial])
	battle_lantern_pivots = bctx.get("lantern_pivots", [] as Array[Node3D])
	battle_lantern_lights = bctx.get("lantern_lights", [] as Array[OmniLight3D])
	battle_interior_light = bctx.get("interior_light")
	battle_boat_node = bctx.get("boat_node")
	battle_lotus_root = bctx.get("lotus_root")
	battle_lotus_pads_group = bctx.get("lotus_pads_group")
	battle_lotus_flowers_group = bctx.get("lotus_flowers_group")
	battle_lotus_buds_group = bctx.get("lotus_buds_group")
	battle_shelter_min = bctx.get("shelter_min", battle_shelter_min)
	battle_shelter_max = bctx.get("shelter_max", battle_shelter_max)
	# Also ensure any newly loaded vegetation materials from battle stage are tracked
	for vm in GlbLoader.get_vegetation_materials():
		if vm != null and not veg_materials.has(vm):
			veg_materials.append(vm)
	_sync_discrete_visibility()
	_sync_particle_emitters()
	_apply_all_visuals()


func register_battle_vfx(p_sword_vfx: SwordVFX, p_qi_aura_vfx: QiAuraVFX) -> void:
	battle_sword_vfx = p_sword_vfx
	battle_qi_aura_vfx = p_qi_aura_vfx
	if battle_sword_vfx != null:
		battle_sword_vfx.set_dusk_mode(is_dusk)
	if battle_qi_aura_vfx != null:
		battle_qi_aura_vfx.set_dusk_mode(is_dusk)
		battle_qi_aura_vfx.set_winter_mode(current_season == Season.WINTER)


func register_region_materials(
	p_world_mats: Array[ShaderMaterial],
	p_veg_mats: Array[ShaderMaterial],
	p_shelter_min: Vector3 = Vector3(999.0, 999.0, 999.0),
	p_shelter_max: Vector3 = Vector3(999.0, 999.0, 999.0)
) -> void:
	region_world_materials = p_world_mats.duplicate()
	region_veg_materials = p_veg_mats.duplicate()
	region_shelter_min = p_shelter_min
	region_shelter_max = p_shelter_max
	for m in region_world_materials:
		if m.shader != null and m.shader.resource_path.ends_with("ground_blend.gdshader"): # 地图上的草地雪厚一点；棋盘自己的草地不动，要看得清格子
			m.set_shader_parameter("snow_cover", 0.60)
	_apply_vegetation_and_world_shaders()


func clear_region_materials() -> void:
	region_world_materials.clear()
	region_veg_materials.clear()
	_room_season = -1
	region_shelter_min = Vector3(999.0, 999.0, 999.0)
	region_shelter_max = Vector3(999.0, 999.0, 999.0)
	clear_region_env_override()


func set_region_env_override(ov: Dictionary) -> void:
	if ov.is_empty():
		clear_region_env_override()
		return
	if _saved_env_baseline.is_empty():
		if sun_light != null:
			_saved_env_baseline["sun_rot_deg"] = sun_light.rotation_degrees
		if world_env != null and world_env.environment != null:
			_saved_env_baseline["glow_hdr_threshold"] = world_env.environment.glow_hdr_threshold
			_saved_env_baseline["tonemap_exposure"] = world_env.environment.tonemap_exposure
		var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
		if cam != null:
			_saved_env_baseline["camera_far"] = cam.far
	region_env_override = ov.duplicate()
	_sync_particle_emitters()
	_apply_environment_and_lighting()


func _restore_env_baseline_props() -> void:
	if _saved_env_baseline.is_empty():
		return
	if sun_light != null and _saved_env_baseline.has("sun_rot_deg"):
		sun_light.rotation_degrees = _saved_env_baseline["sun_rot_deg"]
	if world_env != null and world_env.environment != null:
		if _saved_env_baseline.has("glow_hdr_threshold"):
			world_env.environment.glow_hdr_threshold = float(_saved_env_baseline["glow_hdr_threshold"])
		if _saved_env_baseline.has("tonemap_exposure"):
			world_env.environment.tonemap_exposure = float(_saved_env_baseline["tonemap_exposure"])
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null and _saved_env_baseline.has("camera_far"):
		cam.far = float(_saved_env_baseline["camera_far"])


func clear_region_env_override() -> void:
	if region_env_override.is_empty() and _saved_env_baseline.is_empty():
		return
	region_env_override.clear()
	_restore_env_baseline_props()
	_saved_env_baseline.clear()
	_sync_particle_emitters()
	_apply_environment_and_lighting()


func is_region_env_override_active() -> bool:
	return not region_env_override.is_empty() and not in_battle_mode


func set_atmosphere_from_names(season_name: String, weather_name: String, dusk: bool, immediate: bool = true) -> void:
	var s := Season.SUMMER
	match season_name.to_upper():
		"SPRING": s = Season.SPRING
		"AUTUMN": s = Season.AUTUMN
		"WINTER": s = Season.WINTER
		_: s = Season.SUMMER
	var w := Weather.CLEAR
	match weather_name.to_upper():
		"MISTY": w = Weather.MISTY
		"PRECIP": w = Weather.PRECIP
		"STORM": w = Weather.STORM
		_: w = Weather.CLEAR
	current_season = s
	current_weather = w
	is_dusk = dusk
	if qi_aura_vfx != null:
		qi_aura_vfx.set_winter_mode(current_season == Season.WINTER)
		qi_aura_vfx.set_dusk_mode(dusk)
	if sword_vfx != null:
		sword_vfx.set_dusk_mode(dusk)
	if battle_qi_aura_vfx != null:
		battle_qi_aura_vfx.set_winter_mode(current_season == Season.WINTER)
		battle_qi_aura_vfx.set_dusk_mode(dusk)
	if battle_sword_vfx != null:
		battle_sword_vfx.set_dusk_mode(dusk)
	if immediate:
		apply_immediate()
	else:
		_sync_discrete_visibility()
		_sync_particle_emitters()
	state_changed.emit(current_season, current_weather, is_dusk)


func set_region_roofs(map: RoofMap) -> void:
	region_roofs = map
	_apply_roofs()


func _apply_roofs() -> void:
	_sync_particle_shelter()
	live_roofs = battle_roofs if in_battle_mode else region_roofs
	var map := live_roofs
	RenderingServer.global_shader_parameter_set("snow_floor", SNOW_FLOOR if in_battle_mode else region_snow_floor)
	RenderingServer.global_shader_parameter_set("roof_map", map.texture)
	RenderingServer.global_shader_parameter_set("roof_rect", Vector4(map.rect.position.x, map.rect.position.y, map.rect.size.x, map.rect.size.y))


func set_battle_mode(active: bool) -> void:
	in_battle_mode = active
	var outside := int(outdoor_season.call()) if active and _room_season < 0 and outdoor_season.is_valid() else -1
	if outside >= 0:
		_room_season = current_season
		set_season(outside, true)
	elif not active and _room_season >= 0:
		set_season(_room_season, true)
		_room_season = -1
	_apply_roofs()
	if not active:
		_cinematic_dim = 0.0
		_cinematic_dim_target = 0.0
	_sync_discrete_visibility()
	_sync_particle_emitters()
	snap_particles()
	_apply_all_visuals()


func _sync_particle_shelter() -> void:
	var smin := battle_shelter_min if in_battle_mode else (SHELTER_MIN if at_cuihu else NO_BOX)
	var smax := battle_shelter_max if in_battle_mode else (SHELTER_MAX if at_cuihu else NO_BOX)
	for p in [rain_particles, snow_particles, spring_petals, spring_catkins, autumn_maple_leaves]:
		if p != null and p.mesh is QuadMesh:
			var pm := (p.mesh as QuadMesh).material as ShaderMaterial
			if pm != null:
				pm.set_shader_parameter("shelter_min", smin)
				pm.set_shader_parameter("shelter_max", smax)


func set_season(season: int, immediate: bool = false) -> void:
	current_season = posmod(season, 4)
	if qi_aura_vfx != null:
		qi_aura_vfx.set_winter_mode(current_season == Season.WINTER)
	if battle_qi_aura_vfx != null:
		battle_qi_aura_vfx.set_winter_mode(current_season == Season.WINTER)
	if immediate:
		apply_immediate()
	else:
		_sync_discrete_visibility()
		_sync_particle_emitters()
	state_changed.emit(current_season, current_weather, is_dusk)


func cycle_season() -> void:
	set_season((current_season + 1) % 4, false)


func set_weather(weather: int, immediate: bool = false) -> void:
	current_weather = posmod(weather, 4)
	if immediate:
		apply_immediate()
	else:
		_sync_particle_emitters()
	state_changed.emit(current_season, current_weather, is_dusk)


func cycle_weather() -> void:
	set_weather((current_weather + 1) % 4, false)


func set_dusk(dusk: bool, immediate: bool = false) -> void:
	is_dusk = dusk
	if sword_vfx != null:
		sword_vfx.set_dusk_mode(dusk)
	if qi_aura_vfx != null:
		qi_aura_vfx.set_dusk_mode(dusk)
	if battle_sword_vfx != null:
		battle_sword_vfx.set_dusk_mode(dusk)
	if battle_qi_aura_vfx != null:
		battle_qi_aura_vfx.set_dusk_mode(dusk)
	if immediate:
		apply_immediate()
	else:
		_sync_particle_emitters()
	state_changed.emit(current_season, current_weather, is_dusk)


func trigger_qi_gust(impulse: float = 1.25) -> void:
	qi_gust_impulse = maxf(qi_gust_impulse, clampf(impulse, 0.0, 2.2))
	_update_gust_and_wind(0.0)
	_apply_vegetation_and_world_shaders()
	_apply_foliage_shaders()
	_apply_lanterns_and_boat()


func set_cinematic_dim(amount: float, immediate: bool = false, speed: float = 4.2) -> void:
	_cinematic_dim_target = clampf(amount, 0.0, 0.85)
	_cinematic_dim_speed = maxf(0.5, speed)
	if immediate:
		_cinematic_dim = _cinematic_dim_target
		_apply_environment_and_lighting()


func get_cinematic_dim() -> float:
	return _cinematic_dim


func set_deterministic_state(
	season: int,
	weather: int,
	dusk: bool,
	fixed_wind_phase: float = 1.25,
	fixed_lightning: float = 0.0
) -> void:
	_deterministic_capture = true
	current_season = posmod(season, 4)
	current_weather = posmod(weather, 4)
	is_dusk = dusk
	wind_phase = fixed_wind_phase
	water_phase = fixed_wind_phase * 0.72 + 2.4
	boat_phase = fixed_wind_phase * 0.95 + 0.6
	rain_time = 4.25
	_lightning_flash = clampf(fixed_lightning, 0.0, 1.0)
	if sword_vfx != null:
		sword_vfx.set_dusk_mode(dusk)
	if qi_aura_vfx != null:
		qi_aura_vfx.set_dusk_mode(dusk)
		qi_aura_vfx.set_winter_mode(current_season == Season.WINTER)
	if battle_sword_vfx != null:
		battle_sword_vfx.set_dusk_mode(dusk)
	if battle_qi_aura_vfx != null:
		battle_qi_aura_vfx.set_dusk_mode(dusk)
		battle_qi_aura_vfx.set_winter_mode(current_season == Season.WINTER)
	apply_immediate()
	prewarm_active_particles()
	state_changed.emit(current_season, current_weather, is_dusk)


func prewarm_active_particles() -> void:
	for p in [rain_particles, snow_particles, spring_petals, spring_catkins, autumn_maple_leaves]:
		if p != null and p.emitting:
			p.restart()
			p.emitting = true


## 同一张图里换防雪范围（大图里几处屋檐，人到哪处用哪处），当帧生效
func set_region_shelter(p_min: Vector3, p_max: Vector3) -> void:
	if region_shelter_min == p_min and region_shelter_max == p_max:
		return
	region_shelter_min = p_min
	region_shelter_max = p_max
	for m in region_world_materials:
		m.set_shader_parameter("shelter_min", p_min)
		m.set_shader_parameter("shelter_max", p_max)


func apply_immediate() -> void:
	_season_weights = _target_season_weights()
	_dusk_f = 1.0 if is_dusk else 0.0
	_weather_wind_mult = _target_weather_wind()
	_mist_f = 1.0 if current_weather == Weather.MISTY else 0.0
	_precip_f = 1.0 if current_weather == Weather.PRECIP else 0.0
	_storm_f = 1.0 if current_weather == Weather.STORM else 0.0
	_snow_amount = _target_snow_amount()
	_wetness = _target_wetness()
	_rain_intensity = _target_rain_intensity()

	_update_gust_and_wind(0.0)
	_sync_discrete_visibility()
	_sync_particle_emitters()
	_apply_all_visuals()


func get_season_name() -> String:
	match current_season:
		Season.SUMMER: return "SUMMER"
		Season.AUTUMN: return "AUTUMN"
		Season.WINTER: return "WINTER"
		Season.SPRING: return "SPRING"
	return "SUMMER"


func get_weather_name() -> String:
	match current_weather:
		Weather.CLEAR: return "CLEAR"
		Weather.MISTY: return "MISTY"
		Weather.PRECIP: return "PRECIP"
		Weather.STORM: return "STORM"
	return "CLEAR"


func get_season_button_text() -> String:
	match current_season:
		Season.SUMMER: return "C 夏·翠荷"
		Season.AUTUMN: return "C 秋·金枫"
		Season.WINTER: return "C 冬·踏雪"
		Season.SPRING: return "C 春·烟柳"
	return "C 夏·翠荷"


func get_weather_button_text() -> String:
	match current_weather:
		Weather.CLEAR: return "T 晴·微风"
		Weather.MISTY: return "T 烟·轻岚"
		Weather.PRECIP:
			return "T 漫天·飞雪" if current_season == Season.WINTER else "T 江南·细雨"
		Weather.STORM:
			return "T 鹅毛·暴雪" if current_season == Season.WINTER else "T 疾风·骤雨"
	return "T 晴·微风"


## 雨雪花叶罩着主角走；战斗里回到棋盘上空。一下子换了地方就重新起一阵，不然头几秒天上是空的
func _follow_particles() -> void:
	if particle_root.position.distance_to(_weather_center()) > 8.0:
		snap_particles()
	else:
		particle_root.position = _weather_center()


func _weather_center() -> Vector3:
	return Vector3.ZERO if follow_target == null or in_battle_mode else follow_target.position - Vector3(0.0, 0.65, 0.0)


## 切图、读档、进出战斗时当场挪过去，旧地方飘着的那些一并清掉
func snap_particles() -> void:
	particle_root.position = _weather_center()
	for e in [rain_particles, snow_particles, spring_petals, spring_catkins, autumn_maple_leaves]:
		if e == null:
			continue
		e.visible = e.emitting # 停着的不能 restart：预热会先喷满一屏。藏起来，再开的时候 _sync_particle_emitters 会亮出来
		if e.emitting:
			e.restart()


func _process(delta: float) -> void:
	_follow_particles()
	_elapsed += delta
	var t := clampf(delta * TRANSITION_SPEED, 0.0, 1.0)

	_season_weights = _season_weights.lerp(_target_season_weights(), t)
	_dusk_f = lerpf(_dusk_f, 1.0 if is_dusk else 0.0, t)
	_weather_wind_mult = lerpf(_weather_wind_mult, _target_weather_wind(), t)
	_mist_f = lerpf(_mist_f, 1.0 if current_weather == Weather.MISTY else 0.0, t)
	_precip_f = lerpf(_precip_f, 1.0 if current_weather == Weather.PRECIP else 0.0, t)
	_storm_f = lerpf(_storm_f, 1.0 if current_weather == Weather.STORM else 0.0, t)
	_snow_amount = lerpf(_snow_amount, _target_snow_amount(), t)
	_wetness = lerpf(_wetness, _target_wetness(), t)
	_rain_intensity = lerpf(_rain_intensity, _target_rain_intensity(), t)
	if absf(_cinematic_dim - _cinematic_dim_target) > 0.0005:
		_cinematic_dim = move_toward(_cinematic_dim, _cinematic_dim_target, delta * _cinematic_dim_speed)
	else:
		_cinematic_dim = _cinematic_dim_target

	_update_gust_and_wind(delta)
	_update_lightning(delta)
	_apply_all_visuals()


func _target_season_weights() -> Vector4:
	match current_season:
		Season.SPRING: return Vector4(1.0, 0.0, 0.0, 0.0)
		Season.SUMMER: return Vector4(0.0, 1.0, 0.0, 0.0)
		Season.AUTUMN: return Vector4(0.0, 0.0, 1.0, 0.0)
		Season.WINTER: return Vector4(0.0, 0.0, 0.0, 1.0)
	return Vector4(0.0, 1.0, 0.0, 0.0)


func _target_weather_wind() -> float:
	match current_weather:
		Weather.CLEAR: return 1.0
		Weather.MISTY: return 0.65
		Weather.PRECIP: return 1.55
		Weather.STORM: return 2.65
	return 1.0


func _target_snow_amount() -> float:
	if current_season != Season.WINTER:
		return 0.0
	match current_weather:
		Weather.CLEAR: return 0.74
		Weather.MISTY: return 0.78
		Weather.PRECIP: return 0.92
		Weather.STORM: return 1.00
	return 0.74


func _target_wetness() -> float:
	if current_season == Season.WINTER:
		match current_weather:
			Weather.MISTY: return 0.14
			Weather.PRECIP: return 0.16
			Weather.STORM: return 0.18
			_: return 0.08
	match current_weather:
		Weather.CLEAR: return 0.0
		Weather.MISTY: return 0.18
		Weather.PRECIP: return 0.78
		Weather.STORM: return 1.00
	return 0.0


func _target_rain_intensity() -> float:
	if current_season == Season.WINTER:
		return 0.0
	match current_weather:
		Weather.PRECIP: return 0.72
		Weather.STORM: return 1.00
		_: return 0.0


func _update_gust_and_wind(delta: float) -> void:
	var speed_norm := clampf((_weather_wind_mult - 0.65) / 2.0, 0.0, 1.0)
	wind_phase += delta * lerpf(0.85, 1.85, speed_norm)
	water_phase += delta * lerpf(0.42, 1.25, speed_norm)
	boat_phase += delta * lerpf(0.95, 1.80, speed_norm)
	rain_time += delta

	# Multi-harmonic natural wind gusts (never flat or frozen!)
	var g_raw := sin(wind_phase * 0.68) * 0.55 + sin(wind_phase * 1.54 + 1.1) * 0.30 + cos(wind_phase * 0.29 - 0.5) * 0.15
	cur_gust = clampf(0.5 + 0.5 * g_raw, 0.0, 1.0)
	if _deterministic_capture and current_weather == Weather.STORM:
		# Highlight expressive storm bend for deterministic storm stills
		cur_gust = maxf(cur_gust, 0.84)
	if not _deterministic_capture and qi_gust_impulse > 0.0:
		qi_gust_impulse = maxf(0.0, qi_gust_impulse - delta * 1.15)
	cur_effective_wind = _weather_wind_mult * (0.82 + 0.36 * cur_gust) + qi_gust_impulse


func _update_lightning(delta: float) -> void:
	if _deterministic_capture:
		return
	if current_weather != Weather.STORM or current_season == Season.WINTER:
		_lightning_flash = maxf(0.0, _lightning_flash - delta * 6.0)
		return

	if _lightning_timer > 0.0:
		_lightning_timer = maxf(0.0, _lightning_timer - delta)
		# Crisp natural double-flicker flash curve (~0.24s)
		var u := 1.0 - (_lightning_timer / 0.24)
		var p1 := exp(-pow((u - 0.16) * 11.0, 2.0))
		var p2 := exp(-pow((u - 0.56) * 9.0, 2.0)) * 0.68
		_lightning_flash = clampf(p1 + p2, 0.0, 1.0)
	else:
		_lightning_flash = 0.0
		_lightning_cooldown -= delta
		if _lightning_cooldown <= 0.0:
			_lightning_timer = 0.24
			_lightning_cooldown = _rng.randf_range(7.0, 13.5)


## 洛阳城这类没有水面的区域：翠湖荷塘不能再被季节逻辑显示出来（否则荷叶会浮在城里的石板地上）
var t01_lotus_suppressed: bool = false


func set_t01_lotus_suppressed(v: bool) -> void:
	t01_lotus_suppressed = v
	_sync_discrete_visibility()


func _sync_discrete_visibility() -> void:
	if lotus_root != null and t01_lotus_suppressed:
		lotus_root.visible = false
	for group in [
		[lotus_root, lotus_pads_group, lotus_flowers_group, lotus_buds_group],
		[battle_lotus_root, battle_lotus_pads_group, battle_lotus_flowers_group, battle_lotus_buds_group],
	]:
		var lr := group[0] as Node3D
		if lr == lotus_root and t01_lotus_suppressed:
			continue
		if lr == null:
			continue
		var lp := group[1] as Node3D
		var lf := group[2] as Node3D
		var lb := group[3] as Node3D
		match current_season:
			Season.SUMMER:
				lr.visible = true
				if lp != null: lp.visible = true
				if lf != null: lf.visible = true
				if lb != null: lb.visible = true
			Season.SPRING:
				lr.visible = true
				if lp != null: lp.visible = true
				if lf != null: lf.visible = false
				if lb != null: lb.visible = true
			Season.AUTUMN:
				lr.visible = true
				if lp != null: lp.visible = true
				if lf != null: lf.visible = false
				if lb != null: lb.visible = false
			Season.WINTER:
				lr.visible = false


func _apply_all_visuals() -> void:
	_apply_vegetation_and_world_shaders()
	_apply_foliage_shaders()
	_apply_lanterns_and_boat()
	_apply_environment_and_lighting()
	_apply_water_and_mist()
	_apply_particles_dynamic()


func _apply_vegetation_and_world_shaders() -> void:
	for mat in veg_materials:
		if mat == null:
			continue
		mat.set_shader_parameter("wind_dir", wind_dir)
		mat.set_shader_parameter("wind_strength", cur_effective_wind)
		mat.set_shader_parameter("wind_phase", wind_phase)
		mat.set_shader_parameter("gust_amount", cur_gust)
		mat.set_shader_parameter("season_weights", _season_weights)
		mat.set_shader_parameter("snow_amount", _snow_amount)
		mat.set_shader_parameter("wetness", _wetness)

	# GLB 材质是探索场景和棋盘共用的，战斗中防雪盒要跟着当前棋盘走
	var glb_shelter_min := battle_shelter_min if in_battle_mode else (SHELTER_MIN if at_cuihu else region_shelter_min)
	var glb_shelter_max := battle_shelter_max if in_battle_mode else (SHELTER_MAX if at_cuihu else region_shelter_max)
	for mat in world_materials:
		if mat == null:
			continue
		mat.set_shader_parameter("season_weights", _season_weights)
		mat.set_shader_parameter("snow_amount", _snow_amount)
		mat.set_shader_parameter("wetness", _wetness)
		mat.set_shader_parameter("shelter_min", glb_shelter_min)
		mat.set_shader_parameter("shelter_max", glb_shelter_max)

	for mat in battle_world_materials:
		if mat == null:
			continue
		mat.set_shader_parameter("season_weights", _season_weights)
		mat.set_shader_parameter("snow_amount", _snow_amount)
		mat.set_shader_parameter("wetness", _wetness)
		mat.set_shader_parameter("shelter_min", battle_shelter_min)
		mat.set_shader_parameter("shelter_max", battle_shelter_max)
		if mat.shader in WIND_SHADERS: # 后山棋盘的草
			mat.set_shader_parameter("wind_dir", wind_dir)
			mat.set_shader_parameter("wind_strength", cur_effective_wind)
			mat.set_shader_parameter("wind_phase", wind_phase)
			mat.set_shader_parameter("gust_amount", cur_gust)

	for mat in region_veg_materials:
		if mat == null:
			continue
		mat.set_shader_parameter("wind_dir", wind_dir)
		mat.set_shader_parameter("wind_strength", cur_effective_wind)
		mat.set_shader_parameter("wind_phase", wind_phase)
		mat.set_shader_parameter("gust_amount", cur_gust)
		mat.set_shader_parameter("season_weights", _season_weights)
		mat.set_shader_parameter("snow_amount", _snow_amount)
		mat.set_shader_parameter("wetness", _wetness)

	for mat in region_world_materials:
		if mat == null:
			continue
		mat.set_shader_parameter("season_weights", _season_weights)
		mat.set_shader_parameter("snow_amount", _snow_amount)
		mat.set_shader_parameter("wetness", _wetness)
		# 山石木作的材质（MountainKit）和后山棋盘共用，战斗中同样跟着棋盘走
		mat.set_shader_parameter("shelter_min", battle_shelter_min if in_battle_mode else region_shelter_min)
		mat.set_shader_parameter("shelter_max", battle_shelter_max if in_battle_mode else region_shelter_max)


func _apply_foliage_shaders() -> void:
	var w_sp := _season_weights.x
	var w_su := _season_weights.y
	var w_au := _season_weights.z
	var w_wi := _season_weights.w

	# Lotus pads: spring tender green, summer lush emerald, autumn withered golden-brown remnant (残荷)
	var pad_tint := Color(1.06, 1.14, 0.84) * w_sp \
		+ Color(1.00, 1.00, 1.00) * w_su \
		+ Color(0.76, 0.58, 0.34) * w_au \
		+ Color(0.68, 0.74, 0.78) * w_wi
	var pad_desat := 0.38 * w_au + 0.50 * w_wi

	# Foreground silhouette bushes: spring fresh, summer dark emerald, autumn crimson-orange maple, winter frosted
	var fg_tint := Color(1.12, 1.20, 0.88) * w_sp \
		+ Color(1.00, 1.00, 1.00) * w_su \
		+ Color(1.18, 0.96, 0.86) * w_au \
		+ Color(0.80, 0.90, 1.02) * w_wi

	for pair in [
		[lotus_pad_mat, pad_tint, pad_desat, 0.0, 0.0],
		[lotus_flower_mat, Color.WHITE, 0.0, 0.0, 0.0],
		[lotus_bud_mat, Color.WHITE, 0.0, 0.0, 0.0],
		[fg_bush_mat, fg_tint, 0.20 * w_wi, w_au, _snow_amount],
	]:
		var m := pair[0] as ShaderMaterial
		if m == null:
			continue
		var tc: Color = pair[1]
		m.set_shader_parameter("wind_dir", wind_dir)
		m.set_shader_parameter("wind_strength", cur_effective_wind)
		m.set_shader_parameter("wind_phase", wind_phase)
		m.set_shader_parameter("gust_amount", cur_gust)
		m.set_shader_parameter("season_tint", Vector3(tc.r, tc.g, tc.b))
		m.set_shader_parameter("season_desat", float(pair[2]))
		m.set_shader_parameter("autumn_maple_amount", float(pair[3]))
		m.set_shader_parameter("snow_amount", float(pair[4]))
		m.set_shader_parameter("wetness", _wetness)


func _apply_lanterns_and_boat() -> void:
	# 1. Eaves Hanging Lanterns (Lantern_0..3) physical pendulum swing around top eave hook
	var lantern_gale := pow(maxf(cur_effective_wind, 0.05), 1.32)
	for pivot_list in [lantern_pivots, battle_lantern_pivots]:
		for i in range(pivot_list.size()):
			var pivot: Node3D = pivot_list[i]
			if pivot == null:
				continue
			var seed_i := float(i) * 1.47 + 0.35
			var lean_deg := 3.2 * lantern_gale * (0.48 + 0.52 * cur_gust)
			var swing_deg := sin(wind_phase * 2.25 + seed_i) * (2.85 * cur_effective_wind) \
				+ cos(wind_phase * 3.70 + seed_i * 1.6) * (0.80 * cur_effective_wind)
			var rz := clampf((lean_deg + swing_deg) * wind_dir.x, -28.0, 28.0)
			var rx := clampf(-(lean_deg + swing_deg * 0.72) * wind_dir.y, -22.0, 22.0)
			pivot.rotation_degrees = Vector3(rx, 0.0, rz)

	# 2. Moored Wooden Boat rocking amplitude & cadence synced to wind force
	var wave_scale := clampf(0.55 + 0.58 * cur_effective_wind, 0.65, 2.45)
	if boat_node != null:
		boat_node.position.y = 0.05 + sin(boat_phase * 1.45) * (0.018 * wave_scale)
		boat_node.rotation_degrees.z = sin(boat_phase * 1.20) * (1.65 * wave_scale)
		boat_node.rotation_degrees.x = cos(boat_phase * 0.95) * (1.15 * wave_scale)
		if water_system != null and not in_battle_mode:
			water_system.update_boat_pose(boat_node)
	if battle_boat_node != null:
		battle_boat_node.position.y = 0.05 + sin(boat_phase * 1.45 + 0.7) * (0.018 * wave_scale)
		battle_boat_node.rotation_degrees.z = sin(boat_phase * 1.20 + 0.7) * (1.65 * wave_scale)
		battle_boat_node.rotation_degrees.x = cos(boat_phase * 0.95 + 0.7) * (1.15 * wave_scale)
		if water_system != null and in_battle_mode:
			water_system.update_boat_pose(battle_boat_node)


func set_region_season_palette(p: Dictionary) -> void:
	region_season_palette = p.duplicate()
	_apply_environment_and_lighting()


func _region_color(key: String, common: Color) -> Color:
	if not region_season_palette.has(key):
		return common
	var c: Array = region_season_palette[key]
	return _blend_season_color(c[0], c[1], c[2], c[3])


func _blend_season_color(c_sp: Color, c_su: Color, c_au: Color, c_wi: Color) -> Color:
	return c_sp * _season_weights.x + c_su * _season_weights.y + c_au * _season_weights.z + c_wi * _season_weights.w


func _apply_environment_and_lighting() -> void:
	var overcast := clampf(_mist_f * 0.32 + _precip_f * 0.68 + _storm_f * 0.92, 0.0, 1.0)
	var heavy_dim := clampf(_precip_f * 0.52 + _storm_f * 0.82, 0.0, 1.0)
	var winter_f := _season_weights.w
	var flash := _lightning_flash

	# Daytime seasonal base palettes (Summer matches classic v4/v5 reference exactly!)
	var day_sun_col := _blend_season_color(
		Color(1.00, 0.95, 0.84), # Spring warm luminous morning
		Color(1.00, 0.90, 0.72), # Summer golden warm sun
		Color(1.00, 0.89, 0.74), # 秋天暖一点，但不把石板和白墙染黄（看板 #124）
		Color(0.96, 0.95, 0.95)  # 冬天清冷，不发蓝灰
	)
	day_sun_col = _region_color("sun", day_sun_col)

	var day_sun_e := lerpf(1.65, 1.45, winter_f)
	var dusk_sun_col := _blend_season_color(
		Color(0.62, 0.66, 0.92),
		Color(0.56, 0.62, 0.88),
		Color(0.58, 0.62, 0.90),
		Color(0.52, 0.66, 0.96)
	)
	dusk_sun_col = _region_color("night_sun", dusk_sun_col)

	var dusk_sun_e := lerpf(0.38, 0.44, winter_f)

	var sun_col := day_sun_col.lerp(dusk_sun_col, _dusk_f)
	var sun_e := lerpf(day_sun_e, dusk_sun_e, _dusk_f)

	# Weather overcast & storm dimming + subtle cool horizon lightning lift
	sun_col = sun_col.lerp(Color(0.62, 0.72, 0.82), overcast * 0.66)
	sun_e *= lerpf(1.0, 0.24, heavy_dim) * lerpf(1.0, 0.74, _mist_f)
	sun_col = sun_col.lerp(Color(0.82, 0.88, 1.00), flash * 0.75)
	sun_e += flash * 0.52

	# Cinematic battle spotlight dimming (strictly 0.0 in explore & basic attacks -> zero regression!)
	var cdim := _cinematic_dim
	if cdim > 0.001:
		sun_e *= lerpf(1.0, 0.24, cdim)
		sun_col = sun_col.lerp(Color(0.56, 0.62, 0.84), cdim * 0.45)

	# Sky & Ambient & Fog
	var day_sky_top := _blend_season_color(
		Color(0.42, 0.62, 0.68),
		Color(0.42, 0.54, 0.53),
		Color(0.40, 0.46, 0.53),
		Color(0.46, 0.55, 0.68)
	)
	day_sky_top = _region_color("sky_top", day_sky_top)
	var day_sky_hor := _blend_season_color(
		Color(0.80, 0.88, 0.86),
		Color(0.72, 0.80, 0.76),
		Color(0.82, 0.77, 0.68),
		Color(0.80, 0.85, 0.90)
	)
	day_sky_hor = _region_color("sky_horizon", day_sky_hor)

	var day_gnd_hor := _blend_season_color(
		Color(0.60, 0.72, 0.66),
		Color(0.58, 0.68, 0.64),
		Color(0.66, 0.58, 0.46),
		Color(0.66, 0.74, 0.82)
	)
	var dusk_sky_top := _blend_season_color(
		Color(0.09, 0.13, 0.24),
		Color(0.08, 0.12, 0.22),
		Color(0.11, 0.11, 0.20),
		Color(0.07, 0.12, 0.24)
	)
	var dusk_sky_hor := _blend_season_color(
		Color(0.26, 0.28, 0.38),
		Color(0.24, 0.26, 0.36),
		Color(0.32, 0.24, 0.28),
		Color(0.20, 0.28, 0.42)
	)
	var dusk_gnd_hor := Color(0.12, 0.15, 0.22).lerp(Color(0.14, 0.20, 0.30), winter_f)

	var sky_top := day_sky_top.lerp(dusk_sky_top, _dusk_f)
	var sky_hor := day_sky_hor.lerp(dusk_sky_hor, _dusk_f)
	var gnd_hor := day_gnd_hor.lerp(dusk_gnd_hor, _dusk_f)

	# Overcast / Storm moody sky desaturation & darkening
	var overcast_sky := Color(0.42, 0.48, 0.52).lerp(Color(0.12, 0.16, 0.24), _dusk_f)
	var storm_sky := Color(0.20, 0.26, 0.32).lerp(Color(0.06, 0.09, 0.15), _dusk_f)
	sky_top = sky_top.lerp(overcast_sky, _precip_f * 0.65).lerp(storm_sky, _storm_f * 0.80)
	sky_hor = sky_hor.lerp(overcast_sky * 1.18, _precip_f * 0.62).lerp(storm_sky * 1.35, _storm_f * 0.75)
	sky_hor = sky_hor.lerp(Color(0.76, 0.84, 1.00), flash * 0.55)
	sky_top = sky_top.lerp(Color(0.45, 0.54, 0.76), flash * 0.40)

	var day_amb := _blend_season_color(
		Color(0.46, 0.60, 0.56),
		Color(0.42, 0.54, 0.50),
		Color(0.53, 0.53, 0.50),
		Color(0.55, 0.59, 0.66)
	)
	day_amb = _region_color("ambient", day_amb)

	var dusk_amb := Color(0.16, 0.22, 0.36).lerp(Color(0.18, 0.27, 0.44), winter_f)
	var amb_col := day_amb.lerp(dusk_amb, _dusk_f)
	amb_col = amb_col.lerp(Color(0.36, 0.44, 0.50).lerp(Color(0.14, 0.20, 0.30), _dusk_f), overcast * 0.55)
	amb_col = amb_col.lerp(Color(0.68, 0.76, 0.94), flash * 0.38)
	var amb_e := lerpf(lerpf(0.45, 0.54, winter_f), lerpf(0.28, 0.36, winter_f), _dusk_f)
	amb_e = lerpf(amb_e, amb_e * 0.86, _storm_f) + flash * 0.24

	var day_fog := _blend_season_color(
		Color(0.66, 0.78, 0.76),
		Color(0.60, 0.70, 0.66),
		Color(0.73, 0.69, 0.62),
		Color(0.73, 0.79, 0.86)
	)
	day_fog = _region_color("fog", day_fog)

	var dusk_fog := Color(0.18, 0.22, 0.32).lerp(Color(0.18, 0.26, 0.38), winter_f)
	var fog_col := day_fog.lerp(dusk_fog, _dusk_f)
	fog_col = fog_col.lerp(Color(0.56, 0.64, 0.68).lerp(Color(0.14, 0.19, 0.28), _dusk_f), _precip_f * 0.60)
	fog_col = fog_col.lerp(Color(0.32, 0.39, 0.44).lerp(Color(0.10, 0.14, 0.22), _dusk_f), _storm_f * 0.75)
	fog_col = fog_col.lerp(Color(0.74, 0.84, 0.86).lerp(Color(0.24, 0.32, 0.44), _dusk_f), _mist_f * 0.75)
	fog_col = fog_col.lerp(Color(0.72, 0.80, 0.96), flash * 0.40)

	var base_fog_d := lerpf(0.010, 0.014, _dusk_f)
	var fog_d := base_fog_d + _mist_f * 0.017 + _precip_f * 0.006 + _storm_f * 0.012
	var glow_i := lerpf(0.52, 0.92, _dusk_f) + (_precip_f * 0.14 + _storm_f * 0.22) * (1.0 - _dusk_f)
	var glow_b := 0.18
	if cdim > 0.001:
		sky_top = sky_top.lerp(Color(0.04, 0.05, 0.11), cdim * 0.78)
		sky_hor = sky_hor.lerp(Color(0.08, 0.09, 0.17), cdim * 0.74)
		gnd_hor = gnd_hor.lerp(Color(0.05, 0.06, 0.10), cdim * 0.76)
		amb_col = amb_col.lerp(Color(0.14, 0.16, 0.28), cdim * 0.62)
		amb_e *= lerpf(1.0, 0.34, cdim)
		fog_col = fog_col.lerp(Color(0.07, 0.08, 0.15), cdim * 0.74)
		glow_i += cdim * 0.26
		glow_b = lerpf(0.18, 0.23, cdim)

	# Region-level environment override (unified interface with PR #17; also supports enclosed & hide_god_rays).
	# Yield cleanly to battle mode so city/interior battles keep standard battle lighting/camera.
	var use_region_env := not region_env_override.is_empty() and not in_battle_mode
	var fog_ap := lerpf(0.65, 0.82, _mist_f)
	if use_region_env:
		var env_blend := 1.0 if bool(region_env_override.get("enclosed", false)) else (1.0 - _dusk_f)
		if region_env_override.has("sun_color"):
			sun_col = sun_col.lerp(region_env_override["sun_color"] as Color, env_blend)
		if region_env_override.has("sun_energy"):
			sun_e = lerpf(sun_e, float(region_env_override["sun_energy"]), env_blend)
		elif region_env_override.has("sun_energy_scale"):
			sun_e *= float(region_env_override["sun_energy_scale"])
		if region_env_override.has("sun_rot_deg") and sun_light != null:
			sun_light.rotation_degrees = region_env_override["sun_rot_deg"] as Vector3
		if region_env_override.has("sky_top_color"):
			sky_top = sky_top.lerp(region_env_override["sky_top_color"] as Color, env_blend)
		if region_env_override.has("sky_horizon_color"):
			sky_hor = sky_hor.lerp(region_env_override["sky_horizon_color"] as Color, env_blend)
		if region_env_override.has("ground_horizon_color"):
			gnd_hor = gnd_hor.lerp(region_env_override["ground_horizon_color"] as Color, env_blend)
		if region_env_override.has("ambient_color"):
			amb_col = amb_col.lerp(region_env_override["ambient_color"] as Color, env_blend)
		if region_env_override.has("ambient_energy"):
			amb_e = lerpf(amb_e, float(region_env_override["ambient_energy"]), env_blend)
		elif region_env_override.has("ambient_energy_scale"):
			amb_e *= float(region_env_override["ambient_energy_scale"])
		if region_env_override.has("fog_color"):
			fog_col = fog_col.lerp(region_env_override["fog_color"] as Color, env_blend)
		if region_env_override.has("fog_density"):
			fog_d = lerpf(fog_d, float(region_env_override["fog_density"]), env_blend)
		if region_env_override.has("glow_intensity"):
			glow_i = lerpf(glow_i, float(region_env_override["glow_intensity"]), env_blend)
		if region_env_override.has("glow_bloom"):
			glow_b = lerpf(glow_b, float(region_env_override["glow_bloom"]), env_blend)
		# Optional region-specific night palette (only applied when _dusk_f > 0 and not enclosed!)
		if not bool(region_env_override.get("enclosed", false)) and _dusk_f > 0.001:
			var nb := _dusk_f
			if region_env_override.has("night_sun_color"):
				sun_col = sun_col.lerp(region_env_override["night_sun_color"] as Color, nb)
			if region_env_override.has("night_sun_energy"):
				sun_e = lerpf(sun_e, float(region_env_override["night_sun_energy"]), nb)
			if region_env_override.has("night_sky_top_color"):
				sky_top = sky_top.lerp(region_env_override["night_sky_top_color"] as Color, nb)
			if region_env_override.has("night_sky_horizon_color"):
				sky_hor = sky_hor.lerp(region_env_override["night_sky_horizon_color"] as Color, nb)
			if region_env_override.has("night_ground_horizon_color"):
				gnd_hor = gnd_hor.lerp(region_env_override["night_ground_horizon_color"] as Color, nb)
			if region_env_override.has("night_ambient_color"):
				amb_col = amb_col.lerp(region_env_override["night_ambient_color"] as Color, nb)
			if region_env_override.has("night_ambient_energy"):
				amb_e = lerpf(amb_e, float(region_env_override["night_ambient_energy"]), nb)
			if region_env_override.has("night_fog_color"):
				fog_col = fog_col.lerp(region_env_override["night_fog_color"] as Color, nb)
			if region_env_override.has("night_fog_density"):
				fog_d = lerpf(fog_d, float(region_env_override["night_fog_density"]), nb)
			if region_env_override.has("night_glow_intensity"):
				glow_i = lerpf(glow_i, float(region_env_override["night_glow_intensity"]), nb)
			if region_env_override.has("night_glow_bloom"):
				glow_b = lerpf(glow_b, float(region_env_override["night_glow_bloom"]), nb)
		fog_ap = float(region_env_override.get("fog_aerial_perspective", fog_ap))
	elif not region_env_override.is_empty() and in_battle_mode:
		_restore_env_baseline_props()

	if sun_light != null:
		sun_light.light_color = sun_col
		sun_light.light_energy = sun_e

	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.ambient_light_color = amb_col
		env.ambient_light_energy = amb_e
		env.fog_light_color = fog_col
		env.fog_density = fog_d * fog_distance_scale
		env.fog_aerial_perspective = fog_ap
		env.glow_intensity = glow_i
		env.glow_bloom = glow_b
		if use_region_env:
			if region_env_override.has("glow_hdr_threshold"):
				env.glow_hdr_threshold = float(region_env_override["glow_hdr_threshold"])
			if region_env_override.has("tonemap_exposure"):
				env.tonemap_exposure = float(region_env_override["tonemap_exposure"])
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
			sky_mat.sky_top_color = sky_top
			sky_mat.sky_horizon_color = sky_hor
			sky_mat.ground_horizon_color = gnd_hor
	if use_region_env and region_env_override.has("camera_far"):
		var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
		if cam != null:
			cam.far = float(region_env_override["camera_far"])

	# God rays: daytime CLEAR + dreamy diffused in MISTY; faded in dusk/precip/storm or indoors
	if god_rays_node != null and god_ray_mat != null:
		var hide_rays := use_region_env and bool(region_env_override.get("hide_god_rays", false))
		var ray_vis := 0.0 if hide_rays else (1.0 - _dusk_f) * (1.0 - _precip_f) * (1.0 - _storm_f)
		var ray_i := ray_vis * lerpf(0.30, 0.22, _mist_f)
		god_rays_node.visible = ray_i > 0.01
		var ray_col := _blend_season_color(
			Color(1.00, 0.94, 0.74),
			Color(1.00, 0.90, 0.62),
			Color(1.00, 0.80, 0.44),
			Color(0.86, 0.94, 1.00)
		).lerp(Color(0.86, 0.94, 0.92), _mist_f * 0.55)
		god_ray_mat.set_shader_parameter("ray_color", Vector3(ray_col.r, ray_col.g, ray_col.b))
		god_ray_mat.set_shader_parameter("intensity", ray_i)

	# Distant ink-wash mountain seasonal tinting
	var mtn_tint := _blend_season_color(
		Color(0.92, 1.08, 1.06),
		Color(1.00, 1.00, 1.00),
		Color(1.12, 0.94, 0.80),
		Color(0.88, 0.98, 1.18)
	).lerp(Color(0.68, 0.76, 0.92), _dusk_f * 0.45)
	for i in range(mini(ink_mountain_mats.size(), ink_mountain_base_colors.size())):
		var bc := ink_mountain_base_colors[i]
		ink_mountain_mats[i].albedo_color = Color(
			clampf(bc.r * mtn_tint.r, 0.0, 1.0),
			clampf(bc.g * mtn_tint.g, 0.0, 1.0),
			clampf(bc.b * mtn_tint.b, 0.0, 1.0)
		)

	# Warm lanterns & teahouse glow: turn brighter early during daytime rain/snow/storm/winter!
	var warm_boost := clampf(_dusk_f + (_precip_f * 0.58 + _storm_f * 0.82 + winter_f * 0.24) * (1.0 - _dusk_f), 0.0, 1.0)
	var base_lantern_e := lerpf(2.4, 4.5, warm_boost)
	for i in range(lantern_lights.size()):
		var l := lantern_lights[i]
		if l != null:
			var flicker_amp := 0.14 + 0.08 * _storm_f
			l.light_energy = base_lantern_e + sin(_elapsed * 3.8 + float(i) * 1.9) * flicker_amp
	for i in range(battle_lantern_lights.size()):
		var bl := battle_lantern_lights[i]
		if bl != null:
			var flicker_amp := 0.14 + 0.08 * _storm_f
			bl.light_energy = base_lantern_e + sin(_elapsed * 3.8 + float(i) * 1.9 + 0.9) * flicker_amp

	if interior_light != null:
		interior_light.light_energy = lerpf(2.2, 5.4, warm_boost)
	if battle_interior_light != null:
		battle_interior_light.light_energy = lerpf(2.2, 5.4, warm_boost)
	for m in lattice_mats:
		if m != null:
			m.emission_energy_multiplier = lerpf(1.45, 3.55, warm_boost)
	for m in lantern_mats:
		if m != null:
			m.emission_energy_multiplier = lerpf(2.20, 4.75, warm_boost)
	for m in plaque_mats:
		if m != null:
			m.emission_energy_multiplier = lerpf(0.50, 1.08, warm_boost)


func _apply_water_and_mist() -> void:
	if water_system != null and sun_light != null:
		water_system.update_sun_light(sun_light)

	if water_mat != null:
		# Seasonal day & dusk water palettes
		var day_shallow := _blend_season_color(
			Color(0.068, 0.275, 0.242), # Spring clear bright jade
			Color(0.048, 0.215, 0.178), # Summer classic Cuihu emerald
			Color(0.062, 0.178, 0.142), # Autumn deep amber-emerald
			Color(0.022, 0.088, 0.128)  # Winter dark cold ink-cyan tarn
		)
		var day_deep := _blend_season_color(
			Color(0.014, 0.078, 0.092),
			Color(0.009, 0.052, 0.056),
			Color(0.016, 0.044, 0.048),
			Color(0.006, 0.024, 0.048)
		)
		var dusk_shallow := _blend_season_color(
			Color(0.040, 0.155, 0.190),
			Color(0.036, 0.135, 0.170),
			Color(0.044, 0.118, 0.148),
			Color(0.018, 0.068, 0.118)
		)
		var dusk_deep := _blend_season_color(
			Color(0.012, 0.050, 0.090),
			Color(0.010, 0.044, 0.082),
			Color(0.014, 0.038, 0.070),
			Color(0.005, 0.020, 0.052)
		)
		var day_foam := _blend_season_color(
			Color(0.82, 0.94, 0.92),
			Color(0.76, 0.89, 0.86),
			Color(0.82, 0.80, 0.72),
			Color(0.80, 0.88, 0.96)
		)
		var dusk_foam := Color(0.32, 0.44, 0.56).lerp(Color(0.40, 0.52, 0.68), _season_weights.w)
		var day_refl_tint := _blend_season_color(
			Color(0.76, 0.96, 0.90),
			Color(0.66, 0.94, 0.84),
			Color(0.96, 0.92, 0.78), # Warm tint makes golden willow & crimson maple reflections POP!
			Color(0.84, 0.92, 1.00)  # Cool crisp silver tint makes snowy roof reflections POP!
		)
		var dusk_refl_tint := Color(0.86, 0.92, 1.00)
		var day_sky_fb := _blend_season_color(
			Color(0.18, 0.30, 0.30),
			Color(0.14, 0.25, 0.24),
			Color(0.20, 0.22, 0.18),
			Color(0.12, 0.19, 0.27)
		)
		var dusk_sky_fb := Color(0.05, 0.08, 0.14)

		var shallow_col := day_shallow.lerp(dusk_shallow, _dusk_f)
		var deep_col := day_deep.lerp(dusk_deep, _dusk_f)
		var foam_col := day_foam.lerp(dusk_foam, _dusk_f)
		var sky_fb := day_sky_fb.lerp(dusk_sky_fb, _dusk_f)

		# Overcast/storm deepens lake body slightly
		shallow_col = shallow_col.lerp(deep_col * 1.55, _storm_f * 0.45)

		var base_refl_s := lerpf(0.76, 0.90, _dusk_f)
		var base_refl_g := lerpf(lerpf(0.74, 0.88, _season_weights.z + _season_weights.w), 1.04, _dusk_f)
		var sparkle_s := lerpf(0.95, 0.04, _dusk_f) * (1.0 - _precip_f * 0.85) * (1.0 - _storm_f * 0.95) * (1.0 - _mist_f * 0.50)
		var caustic_s := lerpf(0.34, 0.04, _dusk_f) * (1.0 - _precip_f * 0.65) * (1.0 - _storm_f * 0.85)

		water_mat.set_shader_parameter("dusk_amount", _dusk_f)
		water_mat.set_shader_parameter("shallow_color", shallow_col)
		water_mat.set_shader_parameter("deep_color", deep_col)
		water_mat.set_shader_parameter("foam_color", foam_col)
		water_mat.set_shader_parameter("refl_tint_day", day_refl_tint)
		water_mat.set_shader_parameter("refl_tint_dusk", dusk_refl_tint)
		water_mat.set_shader_parameter("sky_fallback_color", sky_fb)
		water_mat.set_shader_parameter("reflection_strength", base_refl_s)
		water_mat.set_shader_parameter("reflection_gain", base_refl_g)
		water_mat.set_shader_parameter("lantern_glow_boost", lerpf(1.52, 1.62, _dusk_f + _precip_f * 0.35))
		water_mat.set_shader_parameter("sun_sparkle_strength", sparkle_s)
		water_mat.set_shader_parameter("caustic_strength", caustic_s)
		water_mat.set_shader_parameter("wind_strength", cur_effective_wind)
		water_mat.set_shader_parameter("water_phase", water_phase)
		water_mat.set_shader_parameter("rain_intensity", _rain_intensity)
		water_mat.set_shader_parameter("rain_time", rain_time)

	# Water surface drifting mist ribbons (thickened in MISTY weather!)
	var mist_day_col := _blend_season_color(
		Color(0.88, 0.96, 0.94),
		Color(0.84, 0.93, 0.90),
		Color(0.90, 0.85, 0.76),
		Color(0.84, 0.91, 0.98)
	)
	var mist_dusk_col := Color(0.34, 0.46, 0.64).lerp(Color(0.42, 0.56, 0.74), _season_weights.w)
	var mist_col := mist_day_col.lerp(mist_dusk_col, _dusk_f)
	var mist_op := lerpf(0.18, 0.15, _dusk_f) + _mist_f * 0.24 + _precip_f * 0.08 + _storm_f * 0.12
	var mist_speed := lerpf(0.22, 0.44, clampf((cur_effective_wind - 0.65) / 2.0, 0.0, 1.0))
	for mm in mist_mats:
		if mm == null:
			continue
		mm.set_shader_parameter("mist_color", mist_col)
		mm.set_shader_parameter("mist_opacity", clampf(mist_op, 0.08, 0.45))
		mm.set_shader_parameter("flow_speed", mist_speed)

	# Waterfall tint & plunge mist thickening in MISTY / PRECIP
	if waterfall_mat != null:
		var wf_water := _blend_season_color(
			Color(0.50, 0.78, 0.76),
			Color(0.48, 0.72, 0.70),
			Color(0.46, 0.64, 0.60),
			Color(0.56, 0.74, 0.88)
		).lerp(Color(0.28, 0.44, 0.60), _dusk_f * 0.55)
		var wf_foam := Color(0.92, 0.97, 0.96).lerp(Color(0.62, 0.74, 0.88), _dusk_f * 0.45)
		waterfall_mat.set_shader_parameter("water_tint", wf_water)
		waterfall_mat.set_shader_parameter("foam_tint", wf_foam)

	if waterfall_mist != null and waterfall_mist_mat != null:
		var wf_m_alpha := clampf(lerpf(0.28, 0.22, _dusk_f) + _mist_f * 0.26 + _precip_f * 0.10 + _storm_f * 0.14, 0.16, 0.62)
		waterfall_mist_mat.albedo_color = Color(mist_col.r, mist_col.g, mist_col.b, wf_m_alpha)
		waterfall_mist.amount_ratio = clampf(0.55 + _mist_f * 0.45 + _precip_f * 0.20 + _storm_f * 0.30, 0.5, 1.0)


func _build_particles() -> void:
	particle_root = Node3D.new()
	particle_root.name = "AtmosphereParticles"
	add_child(particle_root)

	var p_shader := load("res://shaders/weather_particle.gdshader") as Shader

	# 1. Pixel Rain Streaks (Layer 2, slender silk-fine Jiangnan rain threads + teahouse shelter discard)
	rain_particles = CPUParticles3D.new()
	rain_particles.name = "RainParticles"
	rain_particles.layers = WaterSystem.LAYER_MAIN_ONLY
	rain_particles.position = Vector3(0.0, 10.6, 0.6)
	rain_particles.amount = 440
	rain_particles.lifetime = 0.82
	rain_particles.preprocess = 1.4
	rain_particles.local_coords = false
	rain_particles.emitting = false
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(11.8, 2.2, 6.8)
	rain_particles.direction = Vector3(0.24, -1.0, 0.12)
	rain_particles.spread = 2.5
	rain_particles.initial_velocity_min = 12.0
	rain_particles.initial_velocity_max = 15.5
	rain_particles.gravity = Vector3(0.0, -3.5, 0.0)
	rain_particles.scale_amount_min = 0.80
	rain_particles.scale_amount_max = 1.18

	var rain_quad := QuadMesh.new()
	rain_quad.size = Vector2(0.022, 0.76)
	rain_particle_mat = ShaderMaterial.new()
	rain_particle_mat.shader = p_shader
	rain_particle_mat.set_shader_parameter("particle_tex", _make_rain_streak_tex())
	rain_particle_mat.set_shader_parameter("tint_color", Color(0.84, 0.93, 0.98, 0.56))
	rain_particle_mat.set_shader_parameter("align_to_fall_dir", 1.0)
	rain_particle_mat.set_shader_parameter("fall_dir", Vector3(0.24, -0.96, 0.12))
	rain_particle_mat.set_shader_parameter("enable_shelter_discard", 1.0)
	rain_particle_mat.set_shader_parameter("shelter_min", SHELTER_MIN)
	rain_particle_mat.set_shader_parameter("shelter_max", SHELTER_MAX)
	rain_quad.material = rain_particle_mat
	rain_particles.mesh = rain_quad
	particle_root.add_child(rain_particles)

	# 2. Pixel Snowflakes (Layer 2, delicate crisp pixel flakes kept cleanly away from lens!)
	snow_particles = CPUParticles3D.new()
	snow_particles.name = "SnowParticles"
	snow_particles.layers = WaterSystem.LAYER_MAIN_ONLY
	snow_particles.position = Vector3(0.0, 10.6, 0.4)
	snow_particles.amount = 360
	snow_particles.lifetime = 5.2
	snow_particles.preprocess = 5.0
	snow_particles.local_coords = false
	snow_particles.emitting = false
	snow_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow_particles.emission_box_extents = Vector3(12.2, 2.2, 6.8)
	snow_particles.direction = Vector3(0.42, -1.0, 0.22)
	snow_particles.spread = 22.0
	snow_particles.initial_velocity_min = 1.35
	snow_particles.initial_velocity_max = 2.40
	snow_particles.gravity = Vector3(0.28, -0.35, 0.14)
	snow_particles.scale_amount_min = 0.65
	snow_particles.scale_amount_max = 1.25

	var snow_quad := QuadMesh.new()
	snow_quad.size = Vector2(0.078, 0.078)
	snow_particle_mat = ShaderMaterial.new()
	snow_particle_mat.shader = p_shader
	snow_particle_mat.set_shader_parameter("particle_tex", _make_snowflake_tex())
	snow_particle_mat.set_shader_parameter("tint_color", Color(0.95, 0.98, 1.00, 0.92))
	snow_particle_mat.set_shader_parameter("align_to_fall_dir", 0.0)
	snow_particle_mat.set_shader_parameter("enable_shelter_discard", 1.0)
	snow_particle_mat.set_shader_parameter("shelter_min", SHELTER_MIN)
	snow_particle_mat.set_shader_parameter("shelter_max", SHELTER_MAX)
	snow_quad.material = snow_particle_mat
	snow_particles.mesh = snow_quad
	var snow_grad := Gradient.new()
	snow_grad.set_color(0, Color(0.95, 0.98, 1.00, 0.0))
	snow_grad.add_point(0.10, Color(0.96, 0.98, 1.00, 0.92))
	snow_grad.add_point(0.86, Color(0.90, 0.95, 1.00, 0.84))
	snow_grad.set_color(1, Color(0.86, 0.92, 0.98, 0.0))
	snow_particles.color_ramp = snow_grad
	particle_root.add_child(snow_particles)

	# 3. Spring Pink Falling Blossom Petals (Layer 2)
	spring_petals = CPUParticles3D.new()
	spring_petals.name = "SpringBlossomPetals"
	spring_petals.layers = WaterSystem.LAYER_MAIN_ONLY
	spring_petals.position = Vector3(-1.4, 8.8, 0.4)
	spring_petals.amount = 135
	spring_petals.lifetime = 5.8
	spring_petals.preprocess = 5.5
	spring_petals.local_coords = false
	spring_petals.emitting = false
	spring_petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spring_petals.emission_box_extents = Vector3(11.6, 2.2, 6.2)
	spring_petals.direction = Vector3(0.85, -0.58, 0.42)
	spring_petals.spread = 28.0
	spring_petals.initial_velocity_min = 1.15
	spring_petals.initial_velocity_max = 2.00
	spring_petals.gravity = Vector3(0.32, -0.26, 0.16)
	spring_petals.angular_velocity_min = -95.0
	spring_petals.angular_velocity_max = 95.0
	spring_petals.scale_amount_min = 0.78
	spring_petals.scale_amount_max = 1.25

	var petal_quad := QuadMesh.new()
	petal_quad.size = Vector2(0.095, 0.095)
	var petal_mat := ShaderMaterial.new()
	petal_mat.shader = p_shader
	petal_mat.set_shader_parameter("particle_tex", _make_petal_tex())
	petal_mat.set_shader_parameter("tint_color", Color(1.0, 0.96, 0.98, 0.95))
	petal_mat.set_shader_parameter("align_to_fall_dir", 0.0)
	petal_mat.set_shader_parameter("enable_shelter_discard", 1.0)
	petal_mat.set_shader_parameter("shelter_min", SHELTER_MIN)
	petal_mat.set_shader_parameter("shelter_max", SHELTER_MAX)
	petal_quad.material = petal_mat
	spring_petals.mesh = petal_quad
	var petal_init := Gradient.new()
	petal_init.set_color(0, Color(1.00, 0.62, 0.76, 1.0))
	petal_init.add_point(0.55, Color(1.00, 0.76, 0.85, 1.0))
	petal_init.set_color(1, Color(1.00, 0.88, 0.92, 1.0))
	spring_petals.color_initial_ramp = petal_init
	var petal_grad := Gradient.new()
	petal_grad.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	petal_grad.add_point(0.12, Color(1.0, 1.0, 1.0, 0.96))
	petal_grad.add_point(0.86, Color(1.0, 1.0, 1.0, 0.84))
	petal_grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	spring_petals.color_ramp = petal_grad
	particle_root.add_child(spring_petals)

	# 4. Spring White Willow Catkins / 白柳絮 (Layer 2)
	spring_catkins = CPUParticles3D.new()
	spring_catkins.name = "SpringWillowCatkins"
	spring_catkins.layers = WaterSystem.LAYER_MAIN_ONLY
	spring_catkins.position = Vector3(1.0, 6.0, 0.4)
	spring_catkins.amount = 88
	spring_catkins.lifetime = 6.4
	spring_catkins.preprocess = 5.5
	spring_catkins.local_coords = false
	spring_catkins.emitting = false
	spring_catkins.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spring_catkins.emission_box_extents = Vector3(11.0, 2.0, 6.0)
	spring_catkins.direction = Vector3(0.92, -0.22, 0.45)
	spring_catkins.spread = 34.0
	spring_catkins.initial_velocity_min = 0.75
	spring_catkins.initial_velocity_max = 1.40
	spring_catkins.gravity = Vector3(0.24, -0.06, 0.12)
	spring_catkins.scale_amount_min = 0.70
	spring_catkins.scale_amount_max = 1.15

	var cat_quad := QuadMesh.new()
	cat_quad.size = Vector2(0.068, 0.068)
	var cat_mat := ShaderMaterial.new()
	cat_mat.shader = p_shader
	cat_mat.set_shader_parameter("particle_tex", _make_catkin_tex())
	cat_mat.set_shader_parameter("tint_color", Color(0.98, 0.99, 0.96, 0.88))
	cat_mat.set_shader_parameter("align_to_fall_dir", 0.0)
	cat_mat.set_shader_parameter("enable_shelter_discard", 1.0)
	cat_mat.set_shader_parameter("shelter_min", SHELTER_MIN)
	cat_mat.set_shader_parameter("shelter_max", SHELTER_MAX)
	cat_quad.material = cat_mat
	spring_catkins.mesh = cat_quad
	var cat_grad := Gradient.new()
	cat_grad.set_color(0, Color(0.98, 0.99, 0.95, 0.0))
	cat_grad.add_point(0.15, Color(0.98, 0.99, 0.95, 0.88))
	cat_grad.add_point(0.85, Color(0.95, 0.97, 0.93, 0.74))
	cat_grad.set_color(1, Color(0.95, 0.97, 0.93, 0.0))
	spring_catkins.color_ramp = cat_grad
	particle_root.add_child(spring_catkins)

	# 5. Autumn Falling Crimson Maple & Golden Leaves (Layer 2, per-leaf crimson/orange/gold color!)
	autumn_maple_leaves = CPUParticles3D.new()
	autumn_maple_leaves.name = "AutumnMapleLeaves"
	autumn_maple_leaves.layers = WaterSystem.LAYER_MAIN_ONLY
	autumn_maple_leaves.position = Vector3(-0.8, 9.0, 0.4)
	autumn_maple_leaves.amount = 185
	autumn_maple_leaves.lifetime = 5.6
	autumn_maple_leaves.preprocess = 5.5
	autumn_maple_leaves.local_coords = false
	autumn_maple_leaves.emitting = false
	autumn_maple_leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	autumn_maple_leaves.emission_box_extents = Vector3(11.8, 2.2, 6.2)
	autumn_maple_leaves.direction = Vector3(0.82, -0.68, 0.40)
	autumn_maple_leaves.spread = 26.0
	autumn_maple_leaves.initial_velocity_min = 1.25
	autumn_maple_leaves.initial_velocity_max = 2.25
	autumn_maple_leaves.gravity = Vector3(0.36, -0.34, 0.18)
	autumn_maple_leaves.angular_velocity_min = -135.0
	autumn_maple_leaves.angular_velocity_max = 135.0
	autumn_maple_leaves.scale_amount_min = 0.78
	autumn_maple_leaves.scale_amount_max = 1.25

	var maple_quad := QuadMesh.new()
	maple_quad.size = Vector2(0.128, 0.128)
	var maple_mat := ShaderMaterial.new()
	maple_mat.shader = p_shader
	maple_mat.set_shader_parameter("particle_tex", _make_maple_leaf_tex())
	maple_mat.set_shader_parameter("tint_color", Color(1.0, 1.0, 1.0, 0.98))
	maple_mat.set_shader_parameter("align_to_fall_dir", 0.0)
	maple_mat.set_shader_parameter("enable_shelter_discard", 1.0)
	maple_mat.set_shader_parameter("shelter_min", SHELTER_MIN)
	maple_mat.set_shader_parameter("shelter_max", SHELTER_MAX)
	maple_quad.material = maple_mat
	autumn_maple_leaves.mesh = maple_quad
	# 先设首尾再 add_point，否则索引 1 不是末尾点，部分枫叶会变成纯白
	var maple_init := Gradient.new()
	maple_init.set_color(0, Color(0.98, 0.18, 0.10, 1.0))   # Vivid crimson maple
	maple_init.set_color(1, Color(1.00, 0.84, 0.18, 1.0))    # Golden willow leaf
	maple_init.add_point(0.50, Color(1.00, 0.30, 0.10, 1.0)) # Scarlet-vermilion maple
	maple_init.add_point(0.78, Color(1.00, 0.56, 0.12, 1.0)) # Warm autumn orange
	autumn_maple_leaves.color_initial_ramp = maple_init
	var maple_grad := Gradient.new()
	maple_grad.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	maple_grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	maple_grad.add_point(0.10, Color(1.0, 1.0, 1.0, 0.98))
	maple_grad.add_point(0.86, Color(1.0, 1.0, 1.0, 0.90))
	autumn_maple_leaves.color_ramp = maple_grad
	particle_root.add_child(autumn_maple_leaves)


func _sync_particle_emitters() -> void:
	var enclosed_indoor := (not in_battle_mode) and bool(region_env_override.get("enclosed", false))
	if particle_root != null:
		particle_root.visible = not enclosed_indoor
	if enclosed_indoor:
		for p in [rain_particles, snow_particles, spring_petals, spring_catkins, autumn_maple_leaves, golden_motes]:
			if p != null:
				p.emitting = false
		return
	var is_winter := current_season == Season.WINTER
	var is_rain := (not is_winter) and (current_weather == Weather.PRECIP or current_weather == Weather.STORM)

	if rain_particles != null:
		var target_rain_amt := 720 if current_weather == Weather.STORM else 440
		if rain_particles.amount != target_rain_amt:
			rain_particles.amount = target_rain_amt
		rain_particles.emitting = is_rain

	if snow_particles != null:
		if is_winter:
			var target_snow_amt := 150
			match current_weather:
				Weather.CLEAR: target_snow_amt = 150
				Weather.MISTY: target_snow_amt = 200
				Weather.PRECIP: target_snow_amt = 380
				Weather.STORM: target_snow_amt = 520
			if snow_particles.amount != target_snow_amt:
				snow_particles.amount = target_snow_amt
		snow_particles.emitting = is_winter

	if spring_petals != null:
		var target_petal_amt := 75 if current_weather == Weather.STORM else 135
		if spring_petals.amount != target_petal_amt:
			spring_petals.amount = target_petal_amt
		spring_petals.emitting = (current_season == Season.SPRING)
	if spring_catkins != null:
		spring_catkins.emitting = (current_season == Season.SPRING) and (current_weather != Weather.PRECIP and current_weather != Weather.STORM)

	if autumn_maple_leaves != null:
		var target_maple_amt := 120 if current_weather == Weather.MISTY else 185
		if autumn_maple_leaves.amount != target_maple_amt:
			autumn_maple_leaves.amount = target_maple_amt
		autumn_maple_leaves.emitting = (current_season == Season.AUTUMN) and (in_battle_mode or not region_has_own_leaves) # 洛阳自己有一份

	if golden_motes != null:
		var show_motes := (current_season == Season.SUMMER) and (current_weather == Weather.CLEAR or current_weather == Weather.MISTY)
		golden_motes.emitting = show_motes
		if golden_motes_mat != null:
			if is_dusk:
				# Warm luminous summer dusk fireflies
				golden_motes_mat.albedo_color = Color(0.92, 1.00, 0.44, 0.95)
			else:
				golden_motes_mat.albedo_color = Color(1.00, 0.88, 0.52, 0.85)
	for e in [rain_particles, snow_particles, spring_petals, spring_catkins, autumn_maple_leaves]:
		if e != null and e.emitting and not e.visible:
			e.visible = true
			e.restart() # 藏着的时候粒子是冻住的，不重启会在老地方闪一下


func _apply_particles_dynamic() -> void:
	# Sync slanted rain velocity vector & shader cylindrical orientation
	if rain_particles != null and rain_particle_mat != null:
		var slant := lerpf(0.19, 0.44, _storm_f) * clampf(cur_effective_wind / 1.55, 0.65, 1.85)
		var fall_vec := Vector3(wind_dir.x * slant, -1.0, wind_dir.y * slant).normalized()
		rain_particles.direction = fall_vec
		rain_particles.initial_velocity_min = lerpf(11.5, 17.5, _storm_f)
		rain_particles.initial_velocity_max = lerpf(14.5, 22.0, _storm_f)
		rain_particle_mat.set_shader_parameter("fall_dir", fall_vec)
		var r_col := Color(0.84, 0.94, 0.98, lerpf(0.48, 0.64, _storm_f)).lerp(
			Color(0.70, 0.82, 0.96, lerpf(0.44, 0.62, _storm_f)), _dusk_f
		)
		rain_particle_mat.set_shader_parameter("tint_color", r_col)

	# Sync snow drift vector (gentle lazy flutter -> diagonal blizzard)
	if snow_particles != null and snow_particle_mat != null:
		var s_slant := lerpf(0.24, 1.35, clampf((cur_effective_wind - 0.65) / 2.1, 0.0, 1.0))
		snow_particles.direction = Vector3(wind_dir.x * s_slant, -1.0, wind_dir.y * s_slant).normalized()
		snow_particles.initial_velocity_min = lerpf(1.15, 4.40, _storm_f)
		snow_particles.initial_velocity_max = lerpf(2.05, 6.20, _storm_f)
		snow_particles.gravity = Vector3(wind_dir.x * 0.45 * cur_effective_wind, -0.35, wind_dir.y * 0.45 * cur_effective_wind)
		var s_col := Color(0.96, 0.98, 1.00, 0.94).lerp(Color(0.84, 0.91, 1.00, 0.92), _dusk_f)
		snow_particle_mat.set_shader_parameter("tint_color", s_col)

	# Sync wind push on spring petals & autumn maple leaves
	if spring_petals != null:
		spring_petals.gravity = Vector3(wind_dir.x * 0.42 * cur_effective_wind, -0.24, wind_dir.y * 0.42 * cur_effective_wind)
	if autumn_maple_leaves != null:
		autumn_maple_leaves.gravity = Vector3(wind_dir.x * 0.48 * cur_effective_wind, -0.32, wind_dir.y * 0.48 * cur_effective_wind)


func _make_pixel_tex(w: int, h: int, pixels: Array) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var c: Color = pixels[y * w + x]
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _make_rain_streak_tex() -> ImageTexture:
	var w := 4
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var fy := float(y) / float(h - 1)
		# Crisp tapered vertical pixel rain thread (brightest toward droplet head at bottom)
		var a_v := smoothstep_f(0.0, 0.35, fy) * smoothstep_f(1.0, 0.82, fy)
		for x in range(w):
			var a := 0.0
			if x == 1 or x == 2:
				a = a_v * (0.95 if x == 1 else 0.65)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _make_snowflake_tex() -> ImageTexture:
	var w := 6
	var h := 6
	var grid := [
		0.0, 0.0, 0.6, 0.6, 0.0, 0.0,
		0.0, 0.5, 1.0, 1.0, 0.5, 0.0,
		0.6, 1.0, 1.0, 1.0, 1.0, 0.6,
		0.6, 1.0, 1.0, 1.0, 1.0, 0.6,
		0.0, 0.5, 1.0, 1.0, 0.5, 0.0,
		0.0, 0.0, 0.6, 0.6, 0.0, 0.0,
	]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, float(grid[y * w + x])))
	return ImageTexture.create_from_image(img)


func _make_petal_tex() -> ImageTexture:
	var w := 6
	var h := 6
	var grid := [
		0.0, 0.0, 0.8, 0.9, 0.0, 0.0,
		0.0, 0.9, 1.0, 1.0, 0.8, 0.0,
		0.8, 1.0, 1.0, 1.0, 1.0, 0.0,
		0.0, 1.0, 1.0, 1.0, 0.8, 0.0,
		0.0, 0.8, 1.0, 0.7, 0.0, 0.0,
		0.0, 0.0, 0.5, 0.0, 0.0, 0.0,
	]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var a := float(grid[y * w + x])
			var tint := Color(1.0, 0.86, 0.90, a) if y > 2 else Color(1.0, 0.96, 0.98, a)
			img.set_pixel(x, y, tint)
	return ImageTexture.create_from_image(img)


func _make_catkin_tex() -> ImageTexture:
	var w := 4
	var h := 4
	var grid := [
		0.0, 0.6, 0.6, 0.0,
		0.6, 1.0, 1.0, 0.6,
		0.6, 1.0, 1.0, 0.6,
		0.0, 0.5, 0.5, 0.0,
	]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			img.set_pixel(x, y, Color(1.0, 1.0, 0.98, float(grid[y * w + x])))
	return ImageTexture.create_from_image(img)


func _make_maple_leaf_tex() -> ImageTexture:
	# Crisp 8x8 pixel maple leaf silhouette
	var w := 8
	var h := 8
	var grid := [
		0.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0,
		0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 0.0,
		0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0,
		1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0,
		0.0, 0.8, 1.0, 1.0, 1.0, 1.0, 0.8, 0.0,
		0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0,
		0.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0,
		0.0, 0.0, 0.0, 0.8, 0.0, 0.0, 0.0, 0.0,
	]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var a := float(grid[y * w + x])
			var shade := 1.0 if (x == 3 or x == 4 or y == 3) else 0.92
			img.set_pixel(x, y, Color(shade, shade, shade, a))
	return ImageTexture.create_from_image(img)


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
