extends Node3D

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var camera: Camera3D = $Camera3D
@onready var player: PlayerController = $Player
@onready var hud: CuihuHUD = $HUD

var boat_node: Node3D
var lantern_pivots: Array[Node3D] = []
var lantern_lights: Array[OmniLight3D] = []
var interior_light: OmniLight3D
var lattice_mats: Array[StandardMaterial3D] = []
var lantern_mats: Array[StandardMaterial3D] = []
var plaque_mats: Array[StandardMaterial3D] = []
var god_rays_node: Node3D
var water_mat: ShaderMaterial
var village_land: VillageLand
var village_mats: Dictionary = {}
var water_mist_mats: Array[ShaderMaterial] = []
var water_system: WaterSystem
var atmosphere_system: AtmosphereSystem
var sword_vfx: SwordVFX
var qi_aura_vfx: QiAuraVFX
var explore_dummy: Node3D
var battle_manager: BattleManager
var audio_manager: AudioManager
var world_router: WorldRouter
var dialogue_quest_manager: DialogueQuestManager
var game_state: GameStateStore
var martial_meridian_system: MartialMeridianSystem
var sect_manager: SectManager
var sect_story_director: SectStoryDirector
var save_manager: SaveManager
var newbie_village: NewbieVillage
var jianghu_lessons: JianghuLessons
var menu_pages: MenuPages
var cutscene_player: CutscenePlayer

## 一场遭遇战（世界 / 对话 / 门派内容发起的）结束：胜负都会发，撤出战斗算负
signal encounter_finished(encounter_id: String, victory: bool)
var active_encounter_id: String = ""
var day_curtain: DayCurtain = null
var _saved_encounter_before_world_enc: String = BattleManager.ENCOUNTER_TRAINING
var in_battle_mode: bool = false
var _battle_transition_pending: bool = false
var real_battle_curtain: bool = false # 门禁用：门派的战斗照实走墨幕
var _saved_explore_pos: Vector3 = Vector3(0.95, 0.72, 1.25)
var _saved_explore_facing: int = 2
var _saved_explore_cam_pos: Vector3 = Vector3.ZERO
var _saved_explore_cam_target: Vector3 = Vector3.ZERO
var _saved_explore_cam_fov: float = 26.8
var _saved_explore_hud_hidden: bool = false

var elapsed: float = 0.0
var is_dusk: bool = false
var dof_enabled: bool = true
var active_preset: int = 0

# Subtle damped camera screen-shake on Qi activation burst (0.25s)
var _shake_timer: float = 0.0
var _shake_duration: float = 0.25
var _shake_amp: float = 0.055

# Camera presets（3A 返工：默认跟随拉远并抬高俯角，侠客约占画面高 11%，对标《逸剑风云决》室外视角；
# 任务 #2 的 14 m / 11° 太近，显得地方小，高建筑也容易挡满屏）
# "follow" 预设跟随侠客：dist 为相机到注视点的距离，pitch 俯角（度），yaw 水平偏转（度，负值 = 相机偏左），
# look_h 为注视点在脚底之上的高度。固定预设保留 pos/target。景深焦点一律对准侠客（或固定预设的注视点）。
var presets := [
	# 0: 跟随侠客（默认探索视角）
	{"follow": true, "dist": 22.8, "pitch": 19.0, "yaw": 0.0, "look_h": 1.1, "fov": 26.0,
		"dof_amount": 0.09, "dof_near_margin": 9.0, "dof_far_margin": 11.0, "dof_near_transition": 6.0, "dof_far_transition": 16.0},
	# 1: 侠客近景（跟随，更近更低）
	{"follow": true, "dist": 8.6, "pitch": 9.5, "yaw": -4.0, "look_h": 1.5, "fov": 27.0},
	# 2: Stone Arch Bridge & Waterfall（沿原视线推近约 1.26 倍，注视点压低，保住桥洞和水面倒影）
	{"pos": Vector3(-4.01, 3.66, 9.07), "target": Vector3(-3.30, 1.20, -0.60), "fov": 27.5,
		"dof_amount": 0.2, "dof_near_margin": 4.0, "dof_near_transition": 3.0},
	# 3: Wooden Pier & Moored Boat（推近约 1.15 倍，注视点压低偏右，栈桥 + 木船 + 荷塘同框）
	{"pos": Vector3(6.20, 3.76, 11.72), "target": Vector3(4.60, 0.90, 2.80), "fov": 27.5,
		"dof_amount": 0.2, "dof_near_margin": 4.0, "dof_near_transition": 3.0},
	# 4: 全景（原默认主视角，保留给看全貌和 README 截图；景深沿用原来的宽焦点带，前景栈桥小舟保持清晰）
	{"pos": Vector3(-1.85, 8.35, 22.80), "target": Vector3(0.45, 2.55, -0.35), "fov": 26.8,
		"dof_amount": 0.14, "dof_near_margin": 9.0, "dof_far_margin": 2.5, "dof_near_transition": 4.0, "dof_far_transition": 8.5},
]

## 侠客精灵不透明部分的高度（74 px × 0.0175 m），--verify-camera 用它算画面占比
const HERO_BODY_HEIGHT := 1.295
## 原默认全景机位的数值，--verify-camera 用它对照近景放大倍数
const LEGACY_MAIN_POS := Vector3(-1.85, 8.35, 22.80)
const LEGACY_MAIN_TARGET := Vector3(0.45, 2.55, -0.35)
const LEGACY_MAIN_FOV := 26.8
## 近景的默认景深（默认跟随在预设里另写了更轻的一组）
const DOF_AMOUNT := 0.24
const DOF_NEAR_MARGIN := 3.2
const DOF_FAR_MARGIN := 2.6
const DOF_NEAR_TRANSITION := 2.2
const DOF_FAR_TRANSITION := 5.5
const FOLLOW_LERP := 4.0
## 各区域的雾是按 14 m 的旧跟随距离调的。镜头拉远后雾会叠厚、整屏发灰，按距离等比减薄
const FOG_TUNED_DIST := 14.0
const FOG_TUNED_BATTLE_DIST := 16.6

var cam_cur_pos: Vector3
var cam_cur_target: Vector3
var cam_cur_fov: float = 26.8
var cam_orbit_offset: Vector2 = Vector2.ZERO
var is_dragging_cam: bool = false

# Automated CLI capture & verification state
var capture_mode: String = "" # "main" | "walk" | "dusk" | "lantern" | "water_close" | "nav_main" | "nav_entry" | "nav_collision"
var capture_out_path: String = ""
var capture_frames_waited: int = 0
var verify_collision_mode: bool = false
var verify_actions_mode: bool = false
var verify_atmosphere_mode: bool = false
var verify_qi_aura_mode: bool = false
var verify_battle_mode: bool = false
var verify_pixel_density_mode: bool = false
var dump_pixel_density_path: String = ""
var verify_camera_mode: bool = false
var verify_audio_mode: bool = false
var verify_dialogue_world_mode: bool = false
## 洛阳城（任务 #12）：WorldRouter 区域 C01，--luoyang 启动后直接进城（调试捷径），--verify-luoyang 查进出城、交互点和旧存档，--verify-luoyang-square 查场景；截图用 --capture-follow 的 sq_/nt_/et_/wt_ 机位
var verify_luoyang_mode: bool = false
var verify_luoyang_interiors_mode: bool = false
var start_in_luoyang: bool = false
var ly_int_capture_view: String = ""
var verify_wudang_mode: bool = false
var verify_wudang_enemy_sprites_mode: bool = false
var wudang_enemy_capture_view: String = "lineup"
var verify_npc_sprites_mode: bool = false
var verify_citizen_sprites_mode: bool = false
var citizen_capture_view: String = "lineup"
var verify_portraits_mode: bool = false
var portraits_capture_view: String = "dark_ink"
var verify_meridian_mode: bool = false
var verify_sect_loop_mode: bool = false
var verify_wudang_sect_mode: bool = false
var verify_sect_panel_mode: bool = false
var verify_battle_stages_mode: bool = false
var verify_save_mode: bool = false
var verify_foliage_lib_mode: bool = false
var verify_mountain_kit_mode: bool = false
var verify_wudang_gate_mode: bool = false
var verify_wudang_back_mode: bool = false
var verify_wudang_wild_mode: bool = false
var verify_luoyang_square_mode: bool = false
var measure_square_copies: int = 0
var measure_spots: String = ""
var verify_far_vista_mode: bool = false
var verify_village_mode: bool = false
var verify_wild_beasts_mode: bool = false
var verify_breath_mode: bool = false
var verify_wudang_alchemy_mode: bool = false
var verify_wudang_rooms_mode: bool = false
var mountain_kit_view: String = "stairs"
var dump_foliage_density_path: String = ""
var foliage_capture_view: String = "overview"
var verify_newbie_mode: bool = false
var battle_coach: BattleCoach
var verify_wudang_play_mode: bool = false
var verify_wudang_story_mode: bool = false
var verify_ink_ui_mode: bool = false
var verify_battle_ui_mode: bool = false
var verify_cutscene_mode: bool = false
var demo_cutscene_spec: String = ""
var demo_skill_spec: String = ""
var demo_motion_spec: String = ""
var demo_lesson_spec: String = ""
var verify_wudang_skills_mode: bool = false
var verify_equipment_mode: bool = false
var equipment_shot_dir: String = ""
var verify_ward_mode: bool = false
var ward_shot_dir: String = ""
var verify_inner_injury_mode: bool = false
var injury_shot_dir: String = ""
var verify_wuxing_mode: bool = false
var verify_stamina_mode: bool = false
var stamina_shot_dir: String = ""
var verify_statuses_mode: bool = false
var statuses_shot_dir: String = ""
var beast_shot_dir: String = ""
var wuxing_shot_dir: String = ""
var verify_scene_signs_mode: bool = false
var verify_plants_mode: bool = false
var capture_preset_idx: int = 0
var capture_battle_zoom_t: float = 0.50


func _ready() -> void:
	GlbLoader.clear_caches()

	# Build modular 3D architecture & environment from Blender GLBs
	var arch_info := ArchitectureBuilder.build(self)
	boat_node = arch_info["boat"]
	lantern_pivots = arch_info["lantern_pivots"]
	lantern_lights = arch_info["lantern_lights"]
	interior_light = arch_info["interior_light"]
	lattice_mats = arch_info["lattice_mats"]
	lantern_mats = arch_info["lantern_mats"]
	plaque_mats = arch_info["plaque_mats"]

	var env_info := EnvironmentBuilder.build(self)
	god_rays_node = env_info["god_rays"]
	water_mat = env_info["water_mat"]
	water_mist_mats = env_info["mist_mats"]
	village_land = VillageLand.new()
	village_land.player = player
	village_land.lily_pads = env_info["lotus_pads_group"]
	village_land.lily_flowers = env_info["lotus_flowers_group"]
	add_child(village_land)
	village_mats = village_land.build()

	# Initialize real-time planar reflection & HD-2D water controller
	water_system = WaterSystem.new()
	water_system.name = "WaterSystem"
	add_child(water_system)
	water_system.water_surface = get_node("Environment/CuihuWater") as GeometryInstance3D
	water_system.setup(water_mat, water_mist_mats, camera, sun_light)
	water_system.update_boat_pose(boat_node)

	# Build layered 3D StaticBody3D scene collisions (Layer 1 lower, Layer 2 teahouse, Shared steps)
	CollisionBuilder.build(self)

	# Build explore-mode interactive training wooden dummy on central island cobble plaza (Layer 1)
	_build_explore_wood_dummy()

	# Initialize "翠湖一剑" 3D sword slash VFX (strictly Layer 1 for planar reflection)
	sword_vfx = SwordVFX.new()
	sword_vfx.name = "SwordVFX"
	add_child(sword_vfx)
	player.sword_vfx = sword_vfx

	# Initialize 5-layer 《逸剑风云决》-grade Dynamic 3D Qi Aura VFX attached to Player (strictly Layer 1!)
	qi_aura_vfx = QiAuraVFX.new()
	qi_aura_vfx.name = "QiAuraVFX"
	player.add_child(qi_aura_vfx)
	qi_aura_vfx.setup(player.sprite_mat)
	player.qi_aura_vfx = qi_aura_vfx

	# Initialize unified v6 Wind x Four Seasons x Four Weathers Atmosphere Controller
	atmosphere_system = AtmosphereSystem.new()
	atmosphere_system.name = "AtmosphereSystem"
	add_child(atmosphere_system)
	atmosphere_system.setup({
		"world_env": world_env,
		"sun_light": sun_light,
		"water_system": water_system,
		"water_mat": water_mat,
		"mist_mats": water_mist_mats,
		"waterfall_mat": village_land.fall_mat,
		"god_rays_node": god_rays_node,
		"god_ray_mat": env_info["god_ray_mat"],
		"golden_motes": env_info["golden_motes"],
		"golden_motes_mat": env_info["golden_motes_mat"],
		"ink_mountain_mats": env_info["ink_mountain_mats"],
		"ink_mountain_base_colors": env_info["ink_mountain_base_colors"],
		"boat_node": boat_node,
		"lantern_pivots": lantern_pivots,
		"lantern_lights": lantern_lights,
		"interior_light": interior_light,
		"lattice_mats": lattice_mats,
		"lantern_mats": lantern_mats,
		"plaque_mats": plaque_mats,
		"sword_vfx": sword_vfx,
		"qi_aura_vfx": qi_aura_vfx,
		"lotus_root": env_info["lotus_root"],
		"lotus_pads_group": env_info["lotus_pads_group"],
		"lotus_flowers_group": env_info["lotus_flowers_group"],
		"lotus_buds_group": env_info["lotus_buds_group"],
		"lotus_pad_mat": env_info["lotus_pad_mat"],
		"lotus_flower_mat": env_info["lotus_flower_mat"],
		"lotus_bud_mat": env_info["lotus_bud_mat"],
		"veg_materials": GlbLoader.get_vegetation_materials(),
		"world_materials": GlbLoader.get_world_materials(),
	})

	# Spawn white-robed swordsman on island cobble plaza facing west dock entry
	player.set_pose(Vector3(0.95, 0.72, 1.25), 2, 0)

	# Initialize camera（默认跟随侠客）
	_snap_camera_to_preset(0)
	_apply_lighting_preset(false)
	_apply_dof(true)
	_sync_atmosphere_hud()

	# Initialize v8 Turn-Based Tactical Battle System (shares WaterSystem, AtmosphereSystem & CuihuWater)
	battle_manager = BattleManager.new()
	battle_manager.name = "BattleManager"
	add_child(battle_manager)
	battle_manager.setup(camera, water_system, atmosphere_system)

	# Wire HUD, Qi Aura & Battle signals
	hud.preset_selected.connect(_on_preset_selected)
	hud.lighting_toggled.connect(_on_lighting_toggled)
	hud.dof_toggled.connect(_on_dof_toggled)
	hud.season_cycled.connect(_on_season_cycled)
	hud.weather_cycled.connect(_on_weather_cycled)
	hud.qi_toggled.connect(_on_qi_toggled)
	hud.qi_style_cycled.connect(_on_qi_style_cycled)
	hud.battle_toggled.connect(_on_battle_toggled)
	atmosphere_system.state_changed.connect(_on_atmosphere_state_changed)
	player.prompt_changed.connect(hud.set_interact_prompt)
	player.qi_burst_triggered.connect(_on_qi_burst_triggered)
	player.qi_state_changed.connect(_on_qi_state_changed)
	player.battle_interact_requested.connect(_on_battle_enter_requested)
	battle_manager.battle_exited.connect(_on_battle_exit_requested)
	battle_manager.stage_changed.connect(_on_battle_stage_changed)
	battle_manager.atmosphere_cycle_season_requested.connect(_on_season_cycled)
	battle_manager.atmosphere_cycle_weather_requested.connect(_on_weather_cycled)
	battle_manager.atmosphere_toggle_dusk_requested.connect(_on_lighting_toggled)
	_sync_qi_hud()

	# Initialize AudioManager (BGM crossfade, regional & seasonal ambient layers, SFX/UI pools)
	audio_manager = AudioManager.new()
	audio_manager.name = "AudioManager"
	add_child(audio_manager)
	audio_manager.attach_scene_refs(player, battle_manager, atmosphere_system, hud)

	# Retrieve #10 Character Growth Autoload (/root/GameState) before wiring dependent managers
	game_state = get_node_or_null("/root/GameState") as GameStateStore
	if game_state == null:
		game_state = GameStateStore.new()
		game_state.name = "GameState"
		add_child(game_state)

	# Initialize #5 WorldRouter (T01 <-> T02 + decoupled encounter interface) & Dialogue/Quest Manager
	world_router = WorldRouter.new()
	world_router.name = "WorldRouter"
	add_child(world_router)
	atmosphere_system.follow_target = player
	world_router.setup(self, player, atmosphere_system, hud, func():
		_snap_camera_to_preset(active_preset)
		if dof_enabled:
			_update_dof_focus()
	)

	dialogue_quest_manager = DialogueQuestManager.new()
	dialogue_quest_manager.name = "DialogueQuestManager"
	add_child(dialogue_quest_manager)
	dialogue_quest_manager.setup(self, player, hud, world_router, game_state)
	world_router.daily_usage = game_state.get_daily_usage_count
	world_router.encounter_triggered.connect(_on_world_encounter_triggered)
	world_router.region_changed.connect(_on_world_region_changed)
	_apply_region_audio(world_router.current_region_id, true) # 开局不切图，不会发 region_changed
	world_router.wuguan_spar_requested.connect(_on_wuguan_spar_requested)
	world_router.interior_toast_requested.connect(func(msg: String): dialogue_quest_manager.show_toast(msg))
	dialogue_quest_manager.encounter_requested.connect(_on_dialogue_encounter_requested)

	# Initialize #10 Character Growth Subsystems (Five-Vein Internals / Six Meridians / K-Key Panel)
	martial_meridian_system = MartialMeridianSystem.new()
	martial_meridian_system.name = "MartialMeridianSystem"
	add_child(martial_meridian_system)
	martial_meridian_system.bind_game_state(game_state)
	battle_manager.bind_growth_systems(game_state, martial_meridian_system)
	martial_meridian_system.primary_vein_changed.connect(_on_primary_vein_changed)
	var swift_step := SwiftStep.new()
	swift_step.name = "SwiftStep"
	add_child(swift_step)
	swift_step.setup(player, game_state, martial_meridian_system)

	# Initialize #11 SectManager (data-driven sect lifecycle; bound to /root/GameState + MartialMeridianSystem)
	sect_manager = SectManager.new()
	sect_manager.name = "SectManager"
	add_child(sect_manager)
	sect_manager.load_data()
	sect_manager.bind_player(game_state, martial_meridian_system)
	battle_manager.hero_has_no_sect = func() -> bool: return sect_manager.home_sect_id() == ""

	# #15 门派内容：拜师考核、日常小抉择、门派剧情与出师（data/sect_content.json），门派进度挂进存档（#23）
	sect_story_director = SectStoryDirector.new()
	sect_story_director.name = "SectStoryDirector"
	add_child(sect_story_director)
	sect_story_director.load_content()
	sect_story_director.bind(sect_manager, dialogue_quest_manager, game_state, world_router, martial_meridian_system)
	sect_story_director.battle_requester = request_sect_encounter
	encounter_finished.connect(sect_story_director.on_encounter_finished)
	hud.is_late_night = func() -> bool: return sect_story_director.field.is_night(sect_story_director._sect_for_region(world_router.current_region_id)) or sect_story_director.side.night
	sect_story_director.day_guide_changed.connect(hud.set_day_guide)
	sect_story_director.transition_busy = is_battle_transition_locked
	battle_manager.curtain_finished.connect(sect_story_director.on_curtain_finished)

	# #35 存档与读档：自动存档、启动时接着上次玩
	save_manager = SaveManager.new()
	save_manager.name = "SaveManager"
	add_child(save_manager)
	save_manager.setup(self, player, world_router, atmosphere_system, game_state, martial_meridian_system,
		dialogue_quest_manager, sect_manager, sect_story_director)

	# #47、#82 右上角图标栏和七个全屏页面：人物、经脉、武学、门派、任务、地图、系统（存读档）
	menu_pages = MenuPages.new()
	menu_pages.name = "MenuPages"
	add_child(menu_pages)
	menu_pages.setup(save_manager, dialogue_quest_manager, player, hud, game_state, martial_meridian_system, sect_manager, sect_story_director, audio_manager)
	dialogue_quest_manager.martial_system = martial_meridian_system

	# #38 翠湖新手村：从零学心法、剑法，打过木桩和探子才出村
	newbie_village = NewbieVillage.new()
	newbie_village.name = "NewbieVillage"
	add_child(newbie_village)
	newbie_village.setup(dialogue_quest_manager, player, world_router, martial_meridian_system, game_state, request_encounter_battle,
		func() -> bool: return in_battle_mode or is_battle_transition_locked() or world_router.is_transition_busy())
	encounter_finished.connect(newbie_village.on_encounter_finished)
	battle_coach = BattleCoach.new()
	battle_coach.name = "BattleCoach"
	add_child(battle_coach)
	battle_coach.setup(battle_manager)

	if OS.get_cmdline_user_args().has("--demo-controls"):
		hud.set_demo_controls(true)
		player.demo_controls = true
		battle_manager.hud.set_demo_controls(true)

	# #39 演出：走近劫镖现场自动开演，战前战后都由 data/cutscenes.json 编排
	var conditions := StoryConditions.new(game_state)
	conditions.register("sect", sect_story_director.check_cond)
	conditions.register("sect?", sect_story_director.check_cond_syntax)
	conditions.register("newbie", newbie_village.check_cond)
	conditions.register("newbie?", newbie_village.check_cond_syntax)
	conditions.register("escort", newbie_village.escort.check_cond)
	conditions.register("escort?", newbie_village.escort.check_cond_syntax)
	conditions.register("visited", func(id: String) -> bool: return world_router.visited_regions.has(id))
	conditions.register("visited?", func(id: String) -> String: return "" if world_router.regions_by_id.has(id) else "没有这张图 " + id)
	jianghu_lessons = JianghuLessons.new()
	jianghu_lessons.name = "JianghuLessons"
	add_child(jianghu_lessons)
	jianghu_lessons.setup(dialogue_quest_manager, martial_meridian_system, game_state)
	jianghu_lessons.transition_busy = is_battle_transition_locked
	encounter_finished.connect(jianghu_lessons.on_encounter_finished)
	battle_manager.curtain_finished.connect(jianghu_lessons.on_curtain_finished)
	conditions.register("jianghu", jianghu_lessons.check_cond)
	conditions.register("jianghu?", jianghu_lessons.check_cond_syntax)
	dialogue_quest_manager.conditions = conditions
	battle_manager.conditions = conditions
	sect_story_director.conditions = conditions
	cutscene_player = CutscenePlayer.new()
	cutscene_player.conditions = conditions
	cutscene_player.name = "CutscenePlayer"
	add_child(cutscene_player)
	cutscene_player.setup(self, player, world_router, dialogue_quest_manager, game_state, audio_manager, battle_manager)
	cutscene_player.battle_requester = _on_cutscene_battle_requested
	newbie_village.cutscene = cutscene_player
	cutscene_player.finished.connect(newbie_village.on_scene_finished)
	var sect_atmosphere := world_router.atmosphere_provider
	atmosphere_system.outdoor_season = func() -> int: # 屋里开打，棋盘在屋外：按年历的季节来
		return AtmosphereSystem.Season[SectStoryDirector.SEASON_IDS[sect_story_director.world_season()]] if str(world_router.get_region_data(world_router.current_region_id).get("region_type", "")) == "interior_room" else -1
	world_router.atmosphere_provider = func(region_id: String) -> Dictionary:
		var over := newbie_village.region_atmosphere(region_id)
		return over if not over.is_empty() or not sect_atmosphere.is_valid() else sect_atmosphere.call(region_id)
	encounter_finished.connect(cutscene_player.on_encounter_finished)
	sect_story_director.scene_player = cutscene_player.play_story
	sect_story_director.lesson_ready = func() -> bool: return cutscene_player.auto_trigger
	sect_story_director.lesson_player = func(npc_id: String, art: String, toast: String, on_done: Callable) -> bool:
		return ArtLesson.play(cutscene_player, player, dialogue_quest_manager, npc_id, art, toast, on_done)
	sect_story_director.scene_exists = func(id: String) -> bool: return cutscene_player.scenes.has(id)
	sect_story_director.story_busy = func() -> bool: return cutscene_player.is_playing or in_battle_mode or is_battle_transition_locked() or world_router.is_transition_busy()
	sect_story_director.world_moved.connect(cutscene_player.refresh_cast)
	cutscene_player.world_sync = sect_story_director.sync_world
	save_manager.slot_loaded.connect(func(_slot: String) -> void: jianghu_lessons.forget())
	save_manager.slot_loaded.connect(func(_slot: String) -> void: sect_story_director.sync_world()) # 趁读档的墨幕还黑着

	# #58 过夜过场：排在各面板后面加，过场里的按键由它先收走。门禁里节点照建，默认不接，免得每次过夜都等四秒
	day_curtain = DayCurtain.new()
	day_curtain.name = "DayCurtain"
	add_child(day_curtain)
	day_curtain.setup(player, game_state, func() -> bool: return in_battle_mode or dialogue_quest_manager.is_dialogue_open \
		or is_battle_transition_locked() or world_router.is_transition_busy() or cutscene_player.is_playing \
		or menu_pages.is_open)
	if not _is_tool_run():
		sect_story_director.day_curtain = day_curtain.play

	# Parse CLI arguments (--verify-collision, --verify-actions, --verify-atmosphere, --verify-qi-aura, --verify-battle, --verify-audio, --verify-dialogue-world, --verify-meridian, --verify-sect-loop, --verify-wudang-sect, --capture=..., etc.)
	var tool_run := _is_tool_run()
	if tool_run:
		# 门禁和截图不碰玩家的存档
		save_manager.autosave_enabled = false
		cutscene_player.auto_trigger = false
		save_manager.save_dir = SaveVerify.SAVE_DIR
	if tool_run or hud.demo_controls:
		martial_meridian_system.reset_to_showcase_state(false) # 不发主修变更信号，斗气外观仍从碧海青莲起；演示和门禁要用全套武学，玩家开局什么都不会
		martial_meridian_system.growth_changed.emit()
	_parse_cli_capture()
	if verify_collision_mode:
		call_deferred("_run_verify_collision")
	elif verify_actions_mode:
		call_deferred("_run_verify_actions")
	elif verify_atmosphere_mode:
		call_deferred("_run_verify_atmosphere")
	elif verify_qi_aura_mode:
		call_deferred("_run_verify_qi_aura")
	elif verify_battle_mode:
		call_deferred("_run_verify_battle")
	elif verify_pixel_density_mode or dump_pixel_density_path != "":
		call_deferred("_run_verify_pixel_density")
	elif verify_camera_mode:
		call_deferred("_run_verify_camera")
	elif verify_audio_mode:
		call_deferred("_run_verify_audio")
	elif verify_dialogue_world_mode:
		call_deferred("_run_verify_dialogue_world")
	elif verify_luoyang_mode:
		call_deferred("_run_verify_luoyang")
	elif verify_luoyang_interiors_mode:
		call_deferred("_run_verify_luoyang_interiors")
	elif verify_wudang_mode:
		call_deferred("_run_verify_wudang")
	elif verify_wudang_enemy_sprites_mode:
		call_deferred("_run_verify_wudang_enemy_sprites")
	elif verify_npc_sprites_mode:
		call_deferred("_run_verify_npc_sprites")
	elif verify_citizen_sprites_mode:
		call_deferred("_run_verify_citizen_sprites")
	elif verify_portraits_mode:
		call_deferred("_run_verify_portraits")
	elif verify_meridian_mode:
		call_deferred("_run_verify_meridian")
	elif verify_sect_loop_mode:
		call_deferred("_run_verify_sect_loop")
	elif verify_wudang_sect_mode:
		call_deferred("_run_verify_wudang_sect")
	elif verify_sect_panel_mode:
		call_deferred("_run_verify_sect_panel")
	elif verify_battle_stages_mode:
		call_deferred("_run_verify_battle_stages")
	elif verify_save_mode:
		call_deferred("_run_verify_save")
	elif verify_foliage_lib_mode:
		call_deferred("_run_verify_foliage_lib")
	elif verify_wudang_gate_mode:
		call_deferred("_run_verify_wudang_gate")
	elif verify_wudang_back_mode:
		call_deferred("_run_verify_wudang_back")
	elif verify_breath_mode:
		BreathVerify.run.call_deferred(self)
	elif verify_wild_beasts_mode:
		call_deferred("_run_verify_wild_beasts")
	elif verify_village_mode:
		call_deferred("_run_verify_village")
	elif verify_luoyang_square_mode:
		LuoyangSquareVerify.run.call_deferred(self)
	elif verify_far_vista_mode:
		FarVistaVerify.run.call_deferred(self)
	elif measure_spots != "":
		FollowCapture.measure.call_deferred(self, measure_spots)
	elif measure_square_copies > 0:
		LuoyangSquareVerify.measure.call_deferred(self, measure_square_copies)
	elif verify_wudang_wild_mode:
		call_deferred("_run_verify_wudang_wild")
	elif verify_wudang_alchemy_mode:
		call_deferred("_run_verify_wudang_alchemy")
	elif verify_wudang_rooms_mode:
		call_deferred("_run_verify_wudang_rooms")
	elif verify_mountain_kit_mode:
		call_deferred("_run_verify_mountain_kit")
	elif capture_mode == "mountain_kit":
		call_deferred("_run_capture_mountain_kit")
	elif dump_foliage_density_path != "":
		call_deferred("_run_dump_foliage_density")
	elif capture_mode == "foliage_lib":
		call_deferred("_run_capture_foliage_lib")
	elif verify_newbie_mode:
		NewbieVerify.run.call_deferred(self)
	elif verify_battle_ui_mode:
		BattleUIVerify.run(self)
	elif verify_wudang_play_mode:
		WudangPlayVerify.run.call_deferred(self)
	elif verify_wudang_story_mode:
		WudangStoryVerify.run.call_deferred(self)
	elif verify_ink_ui_mode:
		InkUIVerify.run.call_deferred(self)
	elif verify_cutscene_mode:
		CutsceneVerify.run.call_deferred(self)
	elif demo_cutscene_spec != "":
		CutsceneDemo.run.call_deferred(self, demo_cutscene_spec)
	elif verify_wudang_skills_mode:
		WudangSkillsVerify.run.call_deferred(self)
	elif verify_equipment_mode:
		EquipmentVerify.run.call_deferred(self)
	elif equipment_shot_dir != "":
		EquipmentVerify.capture.call_deferred(self, equipment_shot_dir)
	elif verify_ward_mode:
		WardVerify.run.call_deferred(self)
	elif ward_shot_dir != "":
		WardVerify.capture.call_deferred(self, ward_shot_dir)
	elif verify_inner_injury_mode:
		InnerInjuryVerify.run.call_deferred(self)
	elif injury_shot_dir != "":
		InnerInjuryVerify.capture.call_deferred(self, injury_shot_dir)
	elif verify_stamina_mode:
		StaminaVerify.run.call_deferred(self)
	elif stamina_shot_dir != "":
		StaminaVerify.capture.call_deferred(self, stamina_shot_dir)
	elif verify_statuses_mode:
		StatusesVerify.run.call_deferred(self)
	elif beast_shot_dir != "":
		WildBeastsVerify.capture.call_deferred(self, beast_shot_dir)
	elif statuses_shot_dir != "":
		StatusesVerify.capture.call_deferred(self, statuses_shot_dir)
	elif verify_wuxing_mode:
		WuxingVerify.run.call_deferred(self)
	elif wuxing_shot_dir != "":
		WuxingVerify.capture.call_deferred(self, wuxing_shot_dir)
	elif demo_lesson_spec != "":
		ArtLesson.demo.call_deferred(self, demo_lesson_spec)
	elif demo_motion_spec != "":
		BreathVerify.demo.call_deferred(self, demo_motion_spec)
	elif demo_skill_spec != "":
		SkillDemo.run.call_deferred(self, demo_skill_spec)
	elif verify_plants_mode:
		PlantsVerify.run.call_deferred(self)
	elif verify_scene_signs_mode:
		call_deferred("_run_verify_scene_signs")
	elif not tool_run:
		_launch_game.call_deferred()


## 有存档先问要不要接着玩；--luoyang 只决定新的一局从哪里开始
func _launch_game() -> void:
	if menu_pages.open_on_launch():
		menu_pages.new_game_chosen.connect(_begin_new_game, CONNECT_ONE_SHOT)
	else:
		_begin_new_game()


func _begin_new_game() -> void:
	jianghu_lessons.forget()
	if start_in_luoyang:
		newbie_village.grant_basics()
		world_router.travel_to("C01_luoyang_city", "from_east_road", true)
	elif not hud.demo_controls:
		newbie_village.start_new_game()
	save_manager.begin_new_run() # 接引导任务、送基本功不算进度，别拿空档顶掉已有的自动存档


## 门禁、截图、导出数据这类跑完就退出的命令行模式
func _is_tool_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--verify-") or a.begins_with("--capture") or a.begins_with("--dump-") or a.begins_with("--measure-s") or a.begins_with("--demo-cutscene") or a.begins_with("--demo-skill") or a.begins_with("--demo-motion") or a.begins_with("--demo-lesson") or a.contains("-shots="):
			return true
	return false


func _parse_cli_capture() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--verify-collision":
			verify_collision_mode = true
		elif a == "--verify-actions":
			verify_actions_mode = true
		elif a == "--verify-atmosphere":
			verify_atmosphere_mode = true
		elif a == "--verify-qi-aura":
			verify_qi_aura_mode = true
		elif a == "--verify-pixel-density":
			verify_pixel_density_mode = true
		elif a.begins_with("--dump-pixel-density="):
			dump_pixel_density_path = a.substr("--dump-pixel-density=".length())
		elif a == "--verify-camera":
			verify_camera_mode = true
		elif a == "--verify-audio":
			verify_audio_mode = true
		elif a == "--verify-dialogue-world":
			verify_dialogue_world_mode = true
		elif a == "--verify-luoyang":
			verify_luoyang_mode = true
		elif a == "--verify-luoyang-interiors":
			verify_luoyang_interiors_mode = true
		elif a.begins_with("--capture-ly-int="):
			var ispec := a.substr("--capture-ly-int=".length()).split(",")
			capture_mode = "ly_int"
			capture_out_path = ispec[0]
			ly_int_capture_view = ispec[1] if ispec.size() > 1 else "wuguan"
		elif a.begins_with("--capture-follow="):
			# --capture-follow=<png>,<站位>[@季节或 dusk]，站位见 follow_capture.gd
			var fspec := a.substr("--capture-follow=".length()).split(",")
			capture_mode = "follow_" + (fspec[1] if fspec.size() > 1 else "sq_center")
			capture_out_path = fspec[0]
		elif a == "--luoyang":
			start_in_luoyang = true
		elif a == "--verify-wudang":
			verify_wudang_mode = true
		elif a == "--verify-wudang-enemy-sprites":
			verify_wudang_enemy_sprites_mode = true
		elif a.begins_with("--capture-wudang-enemies="):
			var wspec := a.substr("--capture-wudang-enemies=".length()).split(",")
			capture_mode = "wudang_enemies"
			capture_out_path = wspec[0]
			wudang_enemy_capture_view = wspec[1] if wspec.size() > 1 else "lineup"
		elif a.begins_with("--capture-wudang-yuxu="):
			capture_mode = "wudang_yuxu"
			capture_out_path = a.substr("--capture-wudang-yuxu=".length())
		elif a == "--verify-npc-sprites":
			verify_npc_sprites_mode = true
		elif a == "--verify-citizen-sprites":
			verify_citizen_sprites_mode = true
		elif a.begins_with("--capture-citizens="):
			var cspec := a.substr("--capture-citizens=".length()).split(",")
			capture_mode = "citizen_showcase"
			capture_out_path = cspec[0]
			citizen_capture_view = cspec[1] if cspec.size() > 1 else "lineup"
		elif a == "--verify-portraits":
			verify_portraits_mode = true
		elif a.begins_with("--capture-portraits="):
			var pspec := a.substr("--capture-portraits=".length()).split(",")
			capture_mode = "portraits"
			capture_out_path = pspec[0]
			portraits_capture_view = pspec[1] if pspec.size() > 1 else "dark_ink"
		elif a.begins_with("--capture-npc-t01="):
			capture_mode = "npc_showcase_t01"
			capture_out_path = a.substr("--capture-npc-t01=".length())
		elif a.begins_with("--capture-npc-t02="):
			capture_mode = "npc_showcase_t02"
			capture_out_path = a.substr("--capture-npc-t02=".length())
		elif a.begins_with("--capture-npc-lineup="):
			capture_mode = "npc_lineup"
			capture_out_path = a.substr("--capture-npc-lineup=".length())
		elif a.begins_with("--capture-npc-dialogue="):
			capture_mode = "npc_dialogue_portrait"
			capture_out_path = a.substr("--capture-npc-dialogue=".length())
		elif a == "--verify-meridian":
			verify_meridian_mode = true
		elif a == "--verify-sect-loop":
			verify_sect_loop_mode = true
		elif a == "--verify-wudang-sect":
			verify_wudang_sect_mode = true
		elif a == "--verify-sect-panel":
			verify_sect_panel_mode = true
		elif a == "--verify-battle-stages":
			verify_battle_stages_mode = true
		elif a == "--verify-save":
			verify_save_mode = true
		elif a == "--verify-cutscene":
			verify_cutscene_mode = true
		elif a == "--verify-wudang-skills":
			verify_wudang_skills_mode = true
		elif a == "--verify-equipment":
			verify_equipment_mode = true
		elif a.begins_with("--equipment-shots="): # 没佩剑时的人物页、武学页、战斗各截一张
			equipment_shot_dir = a.substr("--equipment-shots=".length())
		elif a == "--verify-ward":
			verify_ward_mode = true
		elif a.begins_with("--ward-shots="): # 护体条、选招预告、打破护体各截一张
			ward_shot_dir = a.substr("--ward-shots=".length())
		elif a == "--verify-inner-injury":
			verify_inner_injury_mode = true
		elif a.begins_with("--injury-shots="): # 绵掌打出内伤、主角受了内伤
			injury_shot_dir = a.substr("--injury-shots=".length())
		elif a == "--verify-stamina":
			verify_stamina_mode = true
		elif a.begins_with("--stamina-shots="):
			stamina_shot_dir = a.substr("--stamina-shots=".length())
		elif a == "--verify-statuses":
			verify_statuses_mode = true
		elif a.begins_with("--beast-shots="):
			beast_shot_dir = a.substr("--beast-shots=".length())
		elif a.begins_with("--statuses-shots="):
			statuses_shot_dir = a.substr("--statuses-shots=".length())
		elif a == "--verify-wuxing":
			verify_wuxing_mode = true
		elif a.begins_with("--wuxing-shots="): # 五行印：平时、选招、后台内功、武学页
			wuxing_shot_dir = a.substr("--wuxing-shots=".length())
		elif a.begins_with("--demo-lesson="):
			demo_lesson_spec = a.substr("--demo-lesson=".length()) # 学武功演出录像：<npc 或空>,<武功>，见 art_lesson.gd
		elif a.begins_with("--demo-motion="):
			demo_motion_spec = a.substr("--demo-motion=".length()) # 走跑和呼吸录像，见 breath_verify.gd
		elif a.begins_with("--demo-skill="):
			# --demo-skill=<招式 id 或 qi_channel>[,心法 id][,遭遇 id]，自动出一招然后退出，录像用，见 skill_demo.gd
			demo_skill_spec = a.substr("--demo-skill=".length())
		elif a.begins_with("--demo-cutscene="):
			# --demo-cutscene=<截图目录>,<east|west>,<选第几项>[,lose]，自动从头演到尾，录像和截图用，见 cutscene_demo.gd
			demo_cutscene_spec = a.substr("--demo-cutscene=".length())
		elif a == "--verify-foliage-lib":
			verify_foliage_lib_mode = true
		elif a == "--verify-wudang-gate":
			verify_wudang_gate_mode = true
		elif a == "--verify-wudang-back":
			verify_wudang_back_mode = true
		elif a == "--verify-breath":
			verify_breath_mode = true
		elif a == "--verify-wild-beasts":
			verify_wild_beasts_mode = true
		elif a == "--verify-village":
			verify_village_mode = true
		elif a == "--verify-luoyang-square":
			verify_luoyang_square_mode = true
		elif a == "--verify-far-vista":
			verify_far_vista_mode = true
		elif a.begins_with("--measure-spots="):
			measure_spots = a.substr("--measure-spots=".length())
		elif a.begins_with("--measure-square="):
			measure_square_copies = maxi(1, int(a.substr("--measure-square=".length())))
		elif a == "--verify-wudang-wild":
			verify_wudang_wild_mode = true
		elif a == "--verify-wudang-alchemy":
			verify_wudang_alchemy_mode = true
		elif a == "--verify-wudang-rooms":
			verify_wudang_rooms_mode = true
		elif a == "--verify-mountain-kit":
			verify_mountain_kit_mode = true
		elif a.begins_with("--capture-mountain-kit="):
			var mkspec := a.substr("--capture-mountain-kit=".length()).split(",")
			capture_mode = "mountain_kit"
			capture_out_path = mkspec[0]
			mountain_kit_view = mkspec[1] if mkspec.size() > 1 else "stairs"
		elif a.begins_with("--dump-foliage-density="):
			dump_foliage_density_path = a.substr("--dump-foliage-density=".length())
		elif a.begins_with("--capture-foliage-lib="):
			var flspec := a.substr("--capture-foliage-lib=".length()).split(",")
			capture_mode = "foliage_lib"
			capture_out_path = flspec[0]
			foliage_capture_view = flspec[1] if flspec.size() > 1 else "overview"
		elif a == "--verify-newbie":
			verify_newbie_mode = true
		elif a.begins_with("--capture-newbie="):
			# --capture-newbie=<png>,<演出 id>,<台词里的几个字>[,选第几项]
			var nvspec := a.substr("--capture-newbie=".length()).split(",")
			NewbieVerify.capture.call_deferred(self, nvspec[0], nvspec[1], nvspec[2] if nvspec.size() > 2 else "", int(nvspec[3]) if nvspec.size() > 3 else 0)
		elif a.begins_with("--capture-newbie-film="):
			NewbieVerify.film.call_deferred(self, a.substr("--capture-newbie-film=".length()))
		elif a == "--verify-battle-fx":
			BattleFxVerify.run.call_deferred(self)
		elif a == "--verify-battle-inspect":
			BattleInspectVerify.run.call_deferred(self)
		elif a.begins_with("--capture-battle-inspect="):
			# --capture-battle-inspect=<png>,<遭遇>,<第几个人|tilt_几度|board>[,第几招|远近]
			BattleInspectVerify.capture.call_deferred(self, a.substr("--capture-battle-inspect=".length()).split(","))
		elif a == "--verify-battle-ui":
			verify_battle_ui_mode = true
		elif a.begins_with("--capture-battle-ui="):
			# --capture-battle-ui=<png>,<turn|ready|s1..s6|enemy|intro|result|cast_心法id|say_招名>
			var bkspec := a.substr("--capture-battle-ui=".length()).split(",")
			capture_out_path = bkspec[0]
			capture_mode = "battle_ui_" + (bkspec[1] if bkspec.size() > 1 else "turn")
		elif a == "--verify-wudang-play":
			verify_wudang_play_mode = true
		elif a.begins_with("--capture-wudang-film="):
			WudangStoryVerify.film.call_deferred(self, a.substr("--capture-wudang-film=".length()))
		elif a.begins_with("--capture-wudang-story="):
			WudangStoryVerify.capture.call_deferred(self, a.substr("--capture-wudang-story=".length()))
		elif a == "--verify-wudang-side":
			WudangSideVerify.run.call_deferred(self)
		elif a == "--verify-ally":
			AllyVerify.run.call_deferred(self)
		elif a == "--verify-seasons":
			SeasonsVerify.run.call_deferred(self)
		elif a == "--verify-jianghu":
			JianghuVerify.run.call_deferred(self)
		elif a == "--verify-world-map":
			WorldMapVerify.run.call_deferred(self)
		elif a == "--verify-escort":
			EscortVerify.run.call_deferred(self)
		elif a.begins_with("--capture-escort="):
			var esspec := a.substr("--capture-escort=".length()).split(",")
			EscortVerify.capture.call_deferred(self, esspec[0], esspec[1])
		elif a.begins_with("--capture-ally="):
			# --capture-ally=<png>,<zhao|dart|breathe|flank|back>
			var alspec := a.substr("--capture-ally=".length()).split(",")
			AllyVerify.capture.call_deferred(self, alspec[0], alspec[1])
		elif a == "--verify-wudang-time":
			WudangTimeVerify.run.call_deferred(self)
		elif a.begins_with("--capture-wudang-time="):
			var wtspec := a.substr("--capture-wudang-time=".length()).split(",")
			WudangTimeVerify.capture.call_deferred(self, wtspec[0], wtspec[1])
		elif a == "--verify-wudang-story":
			verify_wudang_story_mode = true
		elif a.begins_with("--capture-wudang-play="):
			# --capture-wudang-play=<png>,<guide|duty|trial|spar|array|thief|grad|panel|night|lesson|chore|tracker|toast|names|moves|breath>
			var wpspec := a.substr("--capture-wudang-play=".length()).split(",")
			WudangPlayVerify.capture.call_deferred(self, wpspec[0], wpspec[1])
		elif a == "--verify-dialogue-ui":
			SpeechVerify.run.call_deferred(self)
		elif a.begins_with("--capture-dialogue="):
			# --capture-dialogue=<png>,<master|choices|pixel|facility|scout|envoy|zhao|leibiao|shen|shen_casual|shen_laugh|shen_stern|shen_fierce|hero|hero_laugh|hero_stern|hero_shock|hero_hurt>
			var dlspec := a.substr("--capture-dialogue=".length()).split(",")
			SpeechVerify.capture.call_deferred(self, dlspec[0], dlspec[1])
		elif a == "--verify-ink-ui":
			verify_ink_ui_mode = true
		elif a.begins_with("--capture-ink-ui="):
			# --capture-ink-ui=<png>,<hud|character|meridian|ren|du|yang|yin|dai|chong|martial|skills|quest|places|map|system|start>
			var ikspec := a.substr("--capture-ink-ui=".length()).split(",")
			capture_out_path = ikspec[0]
			capture_mode = "ink_ui_" + (ikspec[1] if ikspec.size() > 1 else "hud")
		elif a == "--verify-plants":
			verify_plants_mode = true
		elif a == "--verify-scene-signs":
			verify_scene_signs_mode = true
		elif a.begins_with("--save-dir="):
			# 换一个存档目录，实机测试时不动玩家自己的存档
			save_manager.save_dir = a.substr("--save-dir=".length())
		elif a.begins_with("--capture-save-menu="):
			# --capture-save-menu=<png>,<menu|start>
			var svspec := a.substr("--capture-save-menu=".length()).split(",")
			capture_out_path = svspec[0]
			capture_mode = "save_menu_" + (svspec[1] if svspec.size() > 1 else "menu")
		elif a.begins_with("--capture-battle-stage="):
			# --capture-battle-stage=<png>,<遭遇 id>[,default|wide|close|cine|strike|down|dusk|winter]
			var sspec := a.substr("--capture-battle-stage=".length()).split(",")
			capture_out_path = sspec[0]
			capture_mode = "battle_stage_" + ",".join(sspec.slice(1))
		elif a.begins_with("--capture-sect-panel="):
			# --capture-sect-panel=<png>,<none|member|confined|graduated|hunted>
			var pspec := a.substr("--capture-sect-panel=".length()).split(",")
			capture_out_path = pspec[0]
			capture_mode = "sect_panel_" + (pspec[1] if pspec.size() > 1 else "member")
		elif a.begins_with("--capture-wudang-sect="):
			# --capture-wudang-sect=<png>,<trial|daily|arena>
			var wspec := a.substr("--capture-wudang-sect=".length()).split(",")
			capture_out_path = wspec[0]
			capture_mode = "wudang_sect_" + (wspec[1] if wspec.size() > 1 else "trial")
		elif a == "--verify-battle":
			verify_battle_mode = true
		elif a.begins_with("--capture-growth-hero="):
			capture_mode = "growth_hero"
			capture_out_path = a.substr("--capture-growth-hero=".length())
		elif a.begins_with("--capture-growth-meridians="):
			capture_mode = "growth_meridians"
			capture_out_path = a.substr("--capture-growth-meridians=".length())
		elif a.begins_with("--capture-growth-vein-jingang="):
			capture_mode = "growth_vein_jingang"
			capture_out_path = a.substr("--capture-growth-vein-jingang=".length())
		elif a.begins_with("--capture-growth-vein-guiyuan="):
			capture_mode = "growth_vein_guiyuan"
			capture_out_path = a.substr("--capture-growth-vein-guiyuan=".length())
		elif a.begins_with("--capture-t01-dialogue="):
			capture_mode = "t01_dialogue"
			capture_out_path = a.substr("--capture-t01-dialogue=".length())
		elif a.begins_with("--capture-quest-panel="):
			capture_mode = "quest_panel"
			capture_out_path = a.substr("--capture-quest-panel=".length())
		elif a.begins_with("--capture-t01-portal="):
			capture_mode = "t01_portal"
			capture_out_path = a.substr("--capture-t01-portal=".length())
		elif a.begins_with("--capture-t02-road="):
			capture_mode = "t02_road"
			capture_out_path = a.substr("--capture-t02-road=".length())
		elif a.begins_with("--capture-explore-dummy="):
			capture_mode = "explore_dummy"
			capture_out_path = a.substr("--capture-explore-dummy=".length())
		elif a.begins_with("--capture-bandit-move="):
			capture_mode = "bandit_move"
			capture_out_path = a.substr("--capture-bandit-move=".length())
		elif a.begins_with("--capture-bandit-aim="):
			capture_mode = "bandit_aim"
			capture_out_path = a.substr("--capture-bandit-aim=".length())
		elif a.begins_with("--capture-bandit-attack="):
			capture_mode = "bandit_attack"
			capture_out_path = a.substr("--capture-bandit-attack=".length())
		elif a.begins_with("--capture-bandit-blade="):
			capture_mode = "bandit_blade"
			capture_out_path = a.substr("--capture-bandit-blade=".length())
		elif a.begins_with("--capture-battle-move="):
			capture_mode = "battle_move"
			capture_out_path = a.substr("--capture-battle-move=".length())
		elif a.begins_with("--capture-battle-aim-hover="):
			capture_mode = "battle_aim_hover"
			capture_out_path = a.substr("--capture-battle-aim-hover=".length())
		elif a.begins_with("--capture-battle-ult-cast="):
			capture_mode = "battle_ult_cast"
			capture_out_path = a.substr("--capture-battle-ult-cast=".length())
		elif a.begins_with("--capture-battle-winter-dusk="):
			capture_mode = "battle_winter_dusk"
			capture_out_path = a.substr("--capture-battle-winter-dusk=".length())
		elif a.begins_with("--capture-cinematic-windup="):
			capture_mode = "cinematic_windup"
			capture_out_path = a.substr("--capture-cinematic-windup=".length())
		elif a.begins_with("--capture-cinematic-ult-peak="):
			capture_mode = "cinematic_ult_peak"
			capture_out_path = a.substr("--capture-cinematic-ult-peak=".length())
		elif a.begins_with("--capture-cinematic-qi-pillar="):
			capture_mode = "cinematic_qi_pillar"
			capture_out_path = a.substr("--capture-cinematic-qi-pillar=".length())
		elif a.begins_with("--capture-cinematic-sweep="):
			capture_mode = "cinematic_sweep"
			capture_out_path = a.substr("--capture-cinematic-sweep=".length())
		elif a.begins_with("--capture-battle-basic-topdown="):
			capture_mode = "battle_basic_topdown"
			capture_out_path = a.substr("--capture-battle-basic-topdown=".length())
		elif a.begins_with("--capture-qi-snow-cyan="):
			capture_mode = "qi_snow_cyan"
			capture_out_path = a.substr("--capture-qi-snow-cyan=".length())
		elif a.begins_with("--capture-qi-snow-purple="):
			capture_mode = "qi_snow_purple"
			capture_out_path = a.substr("--capture-qi-snow-purple=".length())
		elif a.begins_with("--capture-qi-pier-dusk="):
			capture_mode = "qi_pier_dusk"
			capture_out_path = a.substr("--capture-qi-pier-dusk=".length())
		elif a.begins_with("--capture-qi-slash-purple="):
			capture_mode = "qi_slash_purple"
			capture_out_path = a.substr("--capture-qi-slash-purple=".length())
		elif a.begins_with("--capture-spring-breeze="):
			capture_mode = "spring_breeze"
			capture_out_path = a.substr("--capture-spring-breeze=".length())
		elif a.begins_with("--capture-summer-rain-dusk="):
			capture_mode = "summer_rain_dusk"
			capture_out_path = a.substr("--capture-summer-rain-dusk=".length())
		elif a.begins_with("--capture-autumn-maple="):
			capture_mode = "autumn_maple"
			capture_out_path = a.substr("--capture-autumn-maple=".length())
		elif a.begins_with("--capture-winter-snow-dusk="):
			capture_mode = "winter_snow_dusk"
			capture_out_path = a.substr("--capture-winter-snow-dusk=".length())
		elif a.begins_with("--capture-storm-wind="):
			capture_mode = "storm_wind"
			capture_out_path = a.substr("--capture-storm-wind=".length())
		elif a.begins_with("--capture-action-run="):
			capture_mode = "action_run"
			capture_out_path = a.substr("--capture-action-run=".length())
		elif a.begins_with("--capture-action-sit-rest="):
			capture_mode = "action_sit_rest"
			capture_out_path = a.substr("--capture-action-sit-rest=".length())
		elif a.begins_with("--capture-action-sit="):
			capture_mode = "action_sit"
			capture_out_path = a.substr("--capture-action-sit=".length())
		elif a.begins_with("--capture-action-slash-day="):
			capture_mode = "action_slash_day"
			capture_out_path = a.substr("--capture-action-slash-day=".length())
		elif a.begins_with("--capture-action-slash-dusk="):
			capture_mode = "action_slash_dusk"
			capture_out_path = a.substr("--capture-action-slash-dusk=".length())
		elif a.begins_with("--capture-nav-main="):
			capture_mode = "nav_main"
			capture_out_path = a.substr("--capture-nav-main=".length())
		elif a.begins_with("--capture-nav-entry="):
			capture_mode = "nav_entry"
			capture_out_path = a.substr("--capture-nav-entry=".length())
		elif a.begins_with("--capture-nav-collision="):
			capture_mode = "nav_collision"
			capture_out_path = a.substr("--capture-nav-collision=".length())
		elif a.begins_with("--capture-walk="):
			capture_mode = "walk"
			capture_out_path = a.substr("--capture-walk=".length())
		elif a.begins_with("--capture-dusk="):
			capture_mode = "dusk"
			capture_out_path = a.substr("--capture-dusk=".length())
		elif a.begins_with("--capture-lantern="):
			capture_mode = "lantern"
			capture_out_path = a.substr("--capture-lantern=".length())
		elif a.begins_with("--capture-water-close="):
			capture_mode = "water_close"
			capture_out_path = a.substr("--capture-water-close=".length())
		elif a.begins_with("--capture-battle-zoom="):
			# --capture-battle-zoom=<0.0~1.0>:<png 路径>，按战术缩放档位截取战斗视角
			var spec := a.substr("--capture-battle-zoom=".length())
			var colon := spec.find(":")
			if colon <= 0:
				push_error("--capture-battle-zoom 格式应为 <0.0~1.0>:<png 路径>，收到：" + spec)
				get_tree().quit(2)
				return
			capture_mode = "battle_zoom"
			capture_battle_zoom_t = clampf(float(spec.substr(0, colon)), 0.0, 1.0)
			capture_out_path = spec.substr(colon + 1)
		elif a.begins_with("--capture-preset="):
			# --capture-preset=<0-4>:<png 路径>，按机位预设截图（侠客在出生点）
			var spec := a.substr("--capture-preset=".length())
			var colon := spec.find(":")
			if colon <= 0:
				push_error("--capture-preset 格式应为 <0-4>:<png 路径>，收到：" + spec)
				get_tree().quit(2)
				return
			capture_mode = "preset"
			capture_preset_idx = int(spec.substr(0, colon))
			capture_out_path = spec.substr(colon + 1)
		elif a.begins_with("--capture="):
			capture_mode = "main"
			capture_out_path = a.substr("--capture=".length())

	if capture_mode == "walk":
		# Place swordsman walking right across the curved stone arch bridge for interactive close-up
		player.set_pose(Vector3(-2.65, 1.55, 1.55), 2, 1)
		_on_preset_selected(1)
		cam_cur_pos = Vector3(-1.45, 4.95, 13.00)
		cam_cur_target = Vector3(0.35, 1.95, 0.45)
		cam_cur_fov = 29.0
		_apply_camera_immediate()
	elif capture_mode == "dusk":
		_on_preset_selected(0)
		_apply_lighting_preset(true)
		_apply_camera_immediate()
	elif capture_mode == "lantern":
		# Place swordsman on wooden pier right beside PierLantern & teahouse warm glow in dusk mode
		_on_preset_selected(3)
		_apply_lighting_preset(true)
		player.set_pose(Vector3(5.28, 0.72, 4.15), 0, 0)
		cam_cur_pos = Vector3(4.10, 2.32, 8.75)
		cam_cur_target = Vector3(5.46, 1.38, 3.80)
		cam_cur_fov = 25.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.0
			attrs.dof_blur_far_distance = 10.0
	elif capture_mode == "water_close":
		# Close-up framing moored boat, wooden pier + lantern, stone bridge arch, shoreline rocks & pond water
		_on_preset_selected(3)
		_apply_lighting_preset(false)
		player.set_pose(Vector3(1.05, 0.72, 1.38), 0, 0)
		cam_cur_pos = Vector3(1.95, 2.95, 13.15)
		cam_cur_target = Vector3(2.05, 0.58, 2.75)
		cam_cur_fov = 31.8
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 3.2
			attrs.dof_blur_far_distance = 22.0
			attrs.dof_blur_amount = 0.08
	elif capture_mode == "preset":
		_on_preset_selected(capture_preset_idx)
		_apply_camera_immediate()
	elif capture_mode == "main" or capture_mode == "nav_main":
		_on_preset_selected(0)
		if capture_mode == "nav_main":
			player.set_pose(Vector3(1.18, 0.73, 1.24), 2, 1)
		_apply_camera_immediate()
	elif capture_mode == "nav_entry":
		_on_preset_selected(1)
		player.set_pose(Vector3(1.24, 0.74, 1.42), 2, 1)
		cam_cur_pos = Vector3(-1.25, 3.55, 5.50)
		cam_cur_target = Vector3(1.75, 1.05, 1.25)
		cam_cur_fov = 28.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.5
			attrs.dof_blur_far_distance = 14.0
	elif capture_mode == "action_run":
		# Swordsman sprinting forward-leaning across the stone arch bridge apex (shows wide stride + subtle ground dust)
		_on_preset_selected(1)
		_apply_lighting_preset(false)
		player.set_action_pose("run", Vector3(-4.85, 1.34, 1.60), 2, 0, PlayerController.State.RUN, true)
		player.use_forced_input = true
		player.forced_input = Vector2(1.0, 0.0)
		player.forced_sprint = true
		cam_cur_pos = Vector3(-2.85, 4.55, 7.85)
		cam_cur_target = Vector3(-3.15, 1.85, 1.55)
		cam_cur_fov = 26.5
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.0
			attrs.dof_blur_far_distance = 18.0
			attrs.dof_blur_amount = 0.08
	elif capture_mode == "action_sit_rest":
		# Serene seated resting pose Col 0 gazing out from the teahouse (zero steam)
		_on_preset_selected(1)
		_apply_lighting_preset(false)
		player.set_action_pose("sit", Vector3(3.50, 1.55, -1.26), 0, 0, PlayerController.State.SIT, false)
		player.set_physics_process(false)
		cam_cur_pos = Vector3(4.68, 2.38, 3.65)
		cam_cur_target = Vector3(3.96, 1.98, -1.35)
		cam_cur_fov = 25.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.5
			attrs.dof_blur_far_distance = 14.0
			attrs.dof_blur_amount = 0.07
	elif capture_mode == "action_sit":
		# Sipping pose Col 2 with gentle rising celadon teacup steam wisps
		_on_preset_selected(1)
		_apply_lighting_preset(false)
		player.set_action_pose("sit", Vector3(3.50, 1.55, -1.26), 0, 2, PlayerController.State.SIT, false)
		player.set_physics_process(false)
		cam_cur_pos = Vector3(4.68, 2.38, 3.65)
		cam_cur_target = Vector3(3.96, 1.98, -1.35)
		cam_cur_fov = 25.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.5
			attrs.dof_blur_far_distance = 14.0
			attrs.dof_blur_amount = 0.07
	elif capture_mode == "action_slash_day":
		# Daytime wooden pier "翠湖一剑" slashed outward right over open emerald water for clear crescent + lake reflection!
		_on_preset_selected(3)
		_apply_lighting_preset(false)
		var slash_pos := Vector3(5.32, 0.72, 4.62)
		player.set_action_pose("combat", slash_pos, 2, 2, PlayerController.State.SKILL_SLASH, true)
		player.set_physics_process(false)
		sword_vfx.freeze_at_peak(slash_pos, 2, 0.28, 0)
		cam_cur_pos = Vector3(4.25, 2.25, 11.45)
		cam_cur_target = Vector3(6.25, 0.65, 4.45)
		cam_cur_fov = 29.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.0
			attrs.dof_blur_far_distance = 20.0
			attrs.dof_blur_amount = 0.06
	elif capture_mode == "action_slash_dusk":
		# Dusk wooden pier beside warm PierLantern: connected cyan slash + normal-map rim-light + shimmering lake reflection!
		_on_preset_selected(3)
		_apply_lighting_preset(true)
		var slash_pos := Vector3(5.32, 0.72, 4.62)
		player.set_action_pose("combat", slash_pos, 2, 2, PlayerController.State.SKILL_SLASH, true)
		player.set_physics_process(false)
		sword_vfx.freeze_at_peak(slash_pos, 2, 0.28, 0)
		cam_cur_pos = Vector3(4.25, 2.20, 11.10)
		cam_cur_target = Vector3(6.25, 0.62, 4.45)
		cam_cur_fov = 28.5
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.0
			attrs.dof_blur_far_distance = 18.0
			attrs.dof_blur_amount = 0.06
	elif capture_mode == "nav_collision":
		_on_preset_selected(1)
		player.set_pose(Vector3(5.88, 0.75, 0.93), 3, 0)
		cam_cur_pos = Vector3(4.25, 3.85, 7.35)
		cam_cur_target = Vector3(5.45, 1.15, 0.65)
		cam_cur_fov = 29.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.5
			attrs.dof_blur_far_distance = 14.0
	elif capture_mode == "spring_breeze":
		_on_preset_selected(0)
		player.set_pose(Vector3(1.12, 0.72, 1.32), 2, 0)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.SPRING, AtmosphereSystem.Weather.CLEAR, false, 1.65, 0.0)
		is_dusk = false
		_sync_atmosphere_hud()
		_apply_camera_immediate()
	elif capture_mode == "summer_rain_dusk":
		_on_preset_selected(0)
		player.set_pose(Vector3(1.12, 0.72, 1.32), 2, 0)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.PRECIP, true, 1.40, 0.0)
		is_dusk = true
		_sync_atmosphere_hud()
		_apply_camera_immediate()
	elif capture_mode == "autumn_maple":
		_on_preset_selected(0)
		player.set_pose(Vector3(1.12, 0.72, 1.32), 2, 0)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.AUTUMN, AtmosphereSystem.Weather.CLEAR, false, 1.50, 0.0)
		is_dusk = false
		_sync_atmosphere_hud()
		_apply_camera_immediate()
	elif capture_mode == "winter_snow_dusk":
		# Swordsman standing serenely inside the warm dry teahouse doorway watching snow fall outside!
		_on_preset_selected(0)
		player.set_pose(Vector3(4.18, 1.40, -0.42), 0, 0)
		hud.set_interact_prompt(false)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.WINTER, AtmosphereSystem.Weather.PRECIP, true, 1.30, 0.0)
		is_dusk = true
		_sync_atmosphere_hud()
		_apply_camera_immediate()
	elif capture_mode == "storm_wind":
		_on_preset_selected(0)
		player.set_pose(Vector3(1.12, 0.72, 1.32), 2, 0)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.STORM, false, 0.85, 0.10)
		is_dusk = false
		_sync_atmosphere_hud()
		_apply_camera_immediate()
	elif capture_mode == "qi_snow_cyan":
		# Moonlit snowy left bank beside stone arch bridge & frozen waterfall + 碧海青莲 ice-cyan channeling (100% unobstructed snow, homage to ref left!)
		_on_preset_selected(2)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.WINTER, AtmosphereSystem.Weather.PRECIP, true, 1.35, 0.0)
		atmosphere_system.trigger_qi_gust(0.85)
		is_dusk = true
		var qpos := Vector3(-7.75, 0.67, 1.98)
		player.set_qi_capture_pose("channel", qpos, 0, 1, PlayerController.State.CHANNELING, QiAuraVFX.QiStyle.CYAN_LOTUS, false, 1.35, 0.44)
		player.set_physics_process(false)
		hud.set_interact_prompt(false)
		_sync_atmosphere_hud()
		_sync_qi_hud()
		cam_cur_pos = Vector3(-8.65, 3.48, 8.65)
		cam_cur_target = Vector3(-6.90, 1.22, 1.80)
		cam_cur_fov = 26.8
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.6
			attrs.dof_blur_far_distance = 18.0
			attrs.dof_blur_amount = 0.08
	elif capture_mode == "qi_snow_purple":
		# Moonlit snowy left bank beside stone arch bridge & frozen waterfall + 紫霄玄功 neon-violet channeling (100% unobstructed snow, homage to ref right!)
		_on_preset_selected(2)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.WINTER, AtmosphereSystem.Weather.PRECIP, true, 1.75, 0.0)
		atmosphere_system.trigger_qi_gust(0.85)
		is_dusk = true
		var qpos := Vector3(-7.75, 0.67, 1.98)
		player.set_qi_capture_pose("channel", qpos, 0, 2, PlayerController.State.CHANNELING, QiAuraVFX.QiStyle.VIOLET_THUNDER, false, 2.15, 0.48)
		player.set_physics_process(false)
		hud.set_interact_prompt(false)
		_sync_atmosphere_hud()
		_sync_qi_hud()
		cam_cur_pos = Vector3(-8.65, 3.48, 8.65)
		cam_cur_target = Vector3(-6.90, 1.22, 1.80)
		cam_cur_fov = 26.8
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.6
			attrs.dof_blur_far_distance = 18.0
			attrs.dof_blur_amount = 0.08
	elif capture_mode == "qi_pier_dusk":
		# Summer dusk wooden pier + 纯阳金罡 golden channeling + full blazing golden aura & lake reflection clearly above bottom bar!
		_on_preset_selected(3)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.CLEAR, true, 1.45, 0.0)
		atmosphere_system.trigger_qi_gust(0.70)
		is_dusk = true
		var qpos := Vector3(5.32, 0.72, 4.42)
		player.set_qi_capture_pose("channel", qpos, 0, 1, PlayerController.State.CHANNELING, QiAuraVFX.QiStyle.SOLAR_YANG, false, 1.65, 0.56)
		player.set_physics_process(false)
		hud.set_interact_prompt(false)
		_sync_atmosphere_hud()
		_sync_qi_hud()
		cam_cur_pos = Vector3(3.85, 2.68, 11.55)
		cam_cur_target = Vector3(5.32, 0.48, 4.15)
		cam_cur_fov = 28.5
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.8
			attrs.dof_blur_far_distance = 18.5
			attrs.dof_blur_amount = 0.06
	elif capture_mode == "qi_slash_purple":
		# Summer dusk wooden pier + 紫霄玄功 guard aura (~72%) + purple 1.18x 翠湖一剑 + lake reflection!
		_on_preset_selected(3)
		atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.CLEAR, true, 1.80, 0.0)
		is_dusk = true
		var slash_pos := Vector3(5.32, 0.72, 4.62)
		player.set_qi_capture_pose("combat", slash_pos, 2, 2, PlayerController.State.SKILL_SLASH, QiAuraVFX.QiStyle.VIOLET_THUNDER, true, 1.90, 1.0)
		player.set_physics_process(false)
		sword_vfx.freeze_at_peak(slash_pos, 2, 0.28, 0, qi_aura_vfx.get_sword_qi_override())
		hud.set_interact_prompt(false)
		_sync_atmosphere_hud()
		_sync_qi_hud()
		cam_cur_pos = Vector3(4.25, 2.25, 11.20)
		cam_cur_target = Vector3(6.15, 0.65, 4.45)
		cam_cur_fov = 28.5
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.0
			attrs.dof_blur_far_distance = 18.0
			attrs.dof_blur_amount = 0.06
	elif capture_mode == "explore_dummy":
		# Swordsman standing beside interactive training wooden dummy on central cobble plaza with [E] 演武切磋 prompt
		_on_preset_selected(1)
		_apply_lighting_preset(false)
		player.set_pose(Vector3(0.76, 0.72, 1.02), 1, 0)
		hud.set_interact_prompt(true, "[E] 演武切磋")
		cam_cur_pos = Vector3(-0.65, 3.75, 8.60)
		cam_cur_target = Vector3(0.42, 1.38, 0.90)
		cam_cur_fov = 26.5
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.0
			attrs.dof_blur_far_distance = 16.5
			attrs.dof_blur_amount = 0.07
	elif capture_mode == "battle_zoom":
		_enter_battle_immediate(true)
		battle_manager.setup_capture_scene("battle_move")
		battle_manager.stage.cam_zoom_t = capture_battle_zoom_t
		battle_manager.stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
		battle_manager.hud.update_unit_overlays(battle_manager.all_units, battle_manager.active_unit, camera)
	elif capture_mode in [
		"battle_move", "battle_aim_hover", "battle_ult_cast", "battle_winter_dusk",
		"cinematic_windup", "cinematic_ult_peak", "cinematic_qi_pillar", "cinematic_sweep", "battle_basic_topdown"
	]:
		_enter_battle_immediate(true)
		battle_manager.setup_capture_scene(capture_mode)
	elif capture_mode in ["bandit_move", "bandit_aim", "bandit_attack", "bandit_blade"]:
		battle_manager.set_encounter(BattleManager.ENCOUNTER_BANDITS)
		_enter_battle_immediate(true)
		battle_manager.setup_bandit_capture_scene(capture_mode)
	elif capture_mode == "wudang_enemies":
		WudangEnemySpritesVerify.setup_capture(self, wudang_enemy_capture_view)
	elif capture_mode == "t01_dialogue":
		# T01 indoor conversation with Master Zhou (周铁拳) displaying xuan-paper dialogue & 3 branch choices
		_on_preset_selected(1)
		_apply_lighting_preset(false)
		player.set_pose(Vector3(3.45, 1.40, -2.18), 2, 0)
		dialogue_quest_manager.open_dialogue_for_npc("npc_master_zhou")
		cam_cur_pos = Vector3(4.32, 2.86, 3.85)
		cam_cur_target = Vector3(3.92, 1.78, -2.00)
		cam_cur_fov = 25.5
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.0
			attrs.dof_blur_far_distance = 16.0
			attrs.dof_blur_amount = 0.08
	elif capture_mode == "quest_panel":
		# T01 Quest Journal panel open (O key) after accepting bounty & marking sect waypoints
		_on_preset_selected(0)
		_apply_lighting_preset(false)
		player.set_pose(Vector3(1.65, 0.75, 1.32), 2, 0)
		dialogue_quest_manager.accept_quest("q_bounty_heifeng_road", false)
		dialogue_quest_manager.world_sects_marked = true
		menu_pages.open("quest")
		_snap_camera_to_preset(0)
	elif capture_mode == "t01_portal":
		# T01 West Portal beside stone arch bridge & wooden milepost with [E] prompt & QuestTrackerCard
		_on_preset_selected(0)
		_apply_lighting_preset(false)
		dialogue_quest_manager.accept_quest("q_bounty_heifeng_road", false)
		player.set_pose(Vector3(-10.25, 0.67, 3.15), 1, 0)
		hud.set_interact_prompt(true, "[E] 前往 黑风官道")
		cam_cur_pos = Vector3(-9.15, 3.65, 11.45)
		cam_cur_target = Vector3(-10.15, 1.25, 2.65)
		cam_cur_fov = 27.5
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 2.4
			attrs.dof_blur_far_distance = 20.0
			attrs.dof_blur_amount = 0.09
	elif capture_mode == "ly_int":
		LuoyangInteriorsVerify.setup_capture(self, ly_int_capture_view)
	elif capture_mode == "t02_road":
		# T02 Heifeng Road panorama showing autumn misty cliff & bamboo road, overturned escort wagon, Zhao Biaotou & bandit roadblock
		dialogue_quest_manager.accept_quest("q_bounty_heifeng_road", false)
		world_router.travel_to("T02_heifeng_road_proto", "from_east", true)
		if dialogue_quest_manager.toast_panel != null:
			dialogue_quest_manager.toast_panel.visible = false
		player.set_pose(Vector3(-2.05, 0.65, 1.05), 1, 0)
		cam_cur_pos = Vector3(-0.95, 4.10, 14.20)
		cam_cur_target = Vector3(-1.85, 1.20, 0.85)
		cam_cur_fov = 28.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 3.0
			attrs.dof_blur_far_distance = 24.0
			attrs.dof_blur_amount = 0.09
	elif capture_mode == "wudang_yuxu":
		world_router.travel_to("S05_wudang_mountain", "from_taiji_plaza", true)
		player.set_pose(Vector3(0.0, 1.82, -8.4), 3, 0)
		cam_cur_pos = Vector3(2.4, 9.0, 21.0)
		cam_cur_target = Vector3(0.0, 5.6, -13.0)
		cam_cur_fov = 28.5
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 3.0
			attrs.dof_blur_far_distance = 30.0
			attrs.dof_blur_amount = 0.07
	elif capture_mode in ["npc_showcase_t01", "npc_showcase_t02", "npc_lineup", "npc_dialogue_portrait"]:
		NpcSpritesVerify.setup_showcase_capture(self, capture_mode)
	elif capture_mode == "citizen_showcase":
		CitizenSpritesVerify.setup_capture(self, citizen_capture_view)
	elif capture_mode == "portraits":
		PortraitsVerify.setup_capture(self, portraits_capture_view)
	elif capture_mode.begins_with("wudang_sect_"):
		WudangSectVerify.setup_capture(self, capture_mode.substr("wudang_sect_".length()))
	elif capture_mode.begins_with("battle_stage_"):
		BattleStagesVerify.setup_capture(self, capture_mode.substr("battle_stage_".length()).split(","))
	elif capture_mode.begins_with("follow_"):
		FollowCapture.setup_capture(self, capture_mode.substr("follow_".length()))
	elif capture_mode.begins_with("save_menu_"):
		SaveVerify.setup_capture(self, capture_mode.substr("save_menu_".length()))
	elif capture_mode.begins_with("battle_ui_"):
		BattleUIVerify.setup_capture(self, capture_mode.substr("battle_ui_".length()))
	elif capture_mode.begins_with("ink_ui_"):
		InkUIVerify.setup_capture(self, capture_mode.substr("ink_ui_".length()))
	elif capture_mode.begins_with("sect_panel_"):
		SectPanelVerify.setup_capture(self, capture_mode.substr("sect_panel_".length()))
	elif capture_mode == "growth_hero":
		# K 键武学页（1 主 2 副心法与归元调和）
		_on_preset_selected(0)
		_apply_lighting_preset(false)
		player.set_pose(Vector3(1.12, 0.72, 1.32), 2, 0)
		game_state.apply_origin("wulin_heir", "沈青霜", "female", {"strength": 2, "agility": 2})
		game_state.grant_rewards(160, 180, 32, "demo_bounty")
		game_state.set_stance("renshan")
		martial_meridian_system.set_primary_internal("art_wudang_chunyang", false)
		martial_meridian_system.sub_internal_ids = ["art_emei_shierzhuang", "art_tuna_basic"]
		martial_meridian_system.upgrade_internal_art("art_wudang_chunyang", game_state.knowledge_level)
		martial_meridian_system.sync_qi_aura_vfx(qi_aura_vfx, true)
		_sync_qi_hud()
		menu_pages.open("martial")
		_snap_camera_to_preset(0)
	elif capture_mode == "growth_meridians":
		# N 键经脉页（六脉加点）
		_on_preset_selected(0)
		_apply_lighting_preset(false)
		player.set_pose(Vector3(1.12, 0.72, 1.32), 2, 0)
		martial_meridian_system.add_martial_points(800)
		martial_meridian_system.upgrade_internal_art("art_wudang_chunyang", 3)
		martial_meridian_system.upgrade_internal_art("art_emei_shierzhuang", 3)
		martial_meridian_system.apply_preset(0, false)
		martial_meridian_system.press_node("ren", 0)
		martial_meridian_system.press_node("du", 0)
		martial_meridian_system.press_node("yin", 0)
		menu_pages.open("meridian")
		_snap_camera_to_preset(0)
	elif capture_mode == "growth_vein_jingang" or capture_mode == "growth_vein_guiyuan":
		# 切换主修脉系触发五脉低饱和国风斗气实机截图（临湖栈桥无遮挡 + 实时倒影，金刚·暗铜金 / 归元·素白玉）
		var is_gy := (capture_mode == "growth_vein_guiyuan")
		_on_preset_selected(3)
		atmosphere_system.set_deterministic_state(
			AtmosphereSystem.Season.AUTUMN if not is_gy else AtmosphereSystem.Season.SUMMER,
			AtmosphereSystem.Weather.CLEAR,
			true,
			1.55,
			0.0
		)
		atmosphere_system.trigger_qi_gust(0.75)
		is_dusk = true
		var art_id := "art_tuna_basic" if is_gy else "art_luohan_jingang"
		var vein_id := "guiyuan" if is_gy else "jingang"
		martial_meridian_system.set_primary_internal(art_id, false)
		var qpos := Vector3(5.32, 0.72, 4.42)
		player.set_action_pose("channel", qpos, 0, 1, PlayerController.State.CHANNELING, false)
		player.qi_aura_active = true
		player.set_physics_process(false)
		qi_aura_vfx.set_deterministic_vein_pose(vein_id, false, 1.55, 0.44)
		hud.set_interact_prompt(false)
		_sync_atmosphere_hud()
		_sync_qi_hud()
		cam_cur_pos = Vector3(3.95, 2.62, 11.15)
		cam_cur_target = Vector3(5.32, 0.56, 4.18)
		cam_cur_fov = 28.0
		_apply_camera_immediate()
		var attrs := camera.attributes as CameraAttributesPractical
		if attrs != null:
			attrs.dof_blur_near_distance = 1.8
			attrs.dof_blur_far_distance = 18.5
			attrs.dof_blur_amount = 0.06


func _process(delta: float) -> void:
	elapsed += delta
	if atmosphere_system != null:
		# 跟着镜头一起渐变；战斗镜头是切过去的（有转场遮着），截图也要立刻到位
		var fog_k := 1.0 if in_battle_mode or capture_mode != "" else clampf(delta * FOLLOW_LERP, 0.0, 1.0)
		atmosphere_system.fog_distance_scale = lerpf(atmosphere_system.fog_distance_scale, _follow_fog_scale(), fog_k)

	# Smooth camera transition + subtle 0.25s damped Qi burst shake (explore mode only; battle_manager owns camera in battle)
	if not in_battle_mode:
		if cutscene_player.camera_active:
			var shot := cutscene_player.camera_pose()
			cam_cur_pos = shot["pos"]
			cam_cur_target = shot["target"]
			cam_cur_fov = shot["fov"]
			if dof_enabled:
				_update_dof_focus()
			_apply_camera_immediate(cutscene_player.camera_shake())
		elif capture_mode == "":
			var pose := get_preset_pose(active_preset)
			var target_pos: Vector3 = pose["pos"] + Vector3(cam_orbit_offset.x, cam_orbit_offset.y, 0.0)
			var target_look: Vector3 = pose["target"]
			var k := clampf(delta * FOLLOW_LERP, 0.0, 1.0)
			cam_cur_pos = cam_cur_pos.lerp(target_pos, k)
			cam_cur_target = cam_cur_target.lerp(target_look, k)
			cam_cur_fov = lerpf(cam_cur_fov, pose["fov"], k)
			if dof_enabled:
				_update_dof_focus()
			var shake_off := Vector3.ZERO
			if _shake_timer > 0.0:
				_shake_timer = maxf(0.0, _shake_timer - delta)
				var decay := _shake_timer / maxf(_shake_duration, 0.001)
				var freq := elapsed * 58.0
				shake_off = Vector3(sin(freq) * 0.75, cos(freq * 1.37) * 0.65, 0.0) * (_shake_amp * decay * decay)
			_apply_camera_immediate(shake_off)
		elif water_system != null:
			water_system.sync_camera(camera)

	# Handle automated CLI screenshot capture after rendering settles
	if capture_mode != "" and capture_mode != "foliage_lib" and capture_mode != "mountain_kit":
		capture_frames_waited += 1
		var target_frame := 16
		if capture_mode in ["action_sit", "qi_snow_cyan", "qi_snow_purple"]:
			target_frame = 52
		elif capture_mode in [
			"spring_breeze", "summer_rain_dusk", "autumn_maple", "winter_snow_dusk", "storm_wind",
			"qi_pier_dusk", "qi_slash_purple", "battle_winter_dusk", "battle_ult_cast",
			"cinematic_windup", "cinematic_ult_peak", "cinematic_qi_pillar", "cinematic_sweep", "battle_basic_topdown"
		]:
			target_frame = 32
		elif capture_mode == "ly_int" or capture_mode.begins_with("wudang_sect_") or capture_mode.begins_with("sect_panel_") or capture_mode.begins_with("battle_stage_") or capture_mode.begins_with("save_menu_") or capture_mode.begins_with("follow_"):
			target_frame = 40
		elif capture_mode.begins_with("ink_ui_") or capture_mode.begins_with("battle_ui_"):
			target_frame = 40
		elif capture_mode in ["explore_dummy", "battle_move", "battle_aim_hover", "bandit_move", "bandit_aim", "bandit_attack", "bandit_blade", "wudang_enemies", "battle_zoom", "t01_dialogue", "quest_panel", "t01_portal", "t02_road", "wudang_yuxu", "npc_showcase_t01", "npc_showcase_t02", "npc_lineup", "npc_dialogue_portrait", "citizen_showcase", "portraits", "growth_hero", "growth_meridians", "growth_vein_jingang", "growth_vein_guiyuan"]:
			target_frame = 24
		if capture_frames_waited == target_frame:
			_save_screenshot(capture_out_path)
			get_tree().quit(0)


func _save_screenshot(out_path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(out_path)
		if err == OK:
			print("[CAPTURE_OK] " + out_path)
		else:
			push_error("Failed to save screenshot: " + str(err))
	else:
		push_error("Viewport image is null")


func _unhandled_input(event: InputEvent) -> void:
	# 演武、昼夜、四季、天气、机位、景深都是演示用的键，只有 --demo-controls 才响应（#47、#50）；战斗中 B 仍可撤离
	var inspecting := in_battle_mode and battle_manager.is_inspecting() # 查看页开着，这些键都不响应
	if not inspecting and (hud.demo_controls or (in_battle_mode and event is InputEventKey and event.keycode == KEY_B)) and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_B:
			_on_battle_toggled()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_L:
			_on_lighting_toggled()
			return
		elif event.keycode == KEY_C:
			_on_season_cycled()
			return
		elif event.keycode == KEY_T:
			_on_weather_cycled()
			return

	if in_battle_mode:
		if battle_manager != null and battle_manager.handle_input(event):
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and (hud.demo_controls or event.keycode == KEY_H):
		match event.keycode:
			KEY_1:
				_on_preset_selected(0)
			KEY_2:
				_on_preset_selected(1)
			KEY_3:
				_on_preset_selected(2)
			KEY_4:
				_on_preset_selected(3)
			KEY_5:
				_on_preset_selected(4)
			KEY_F:
				_on_dof_toggled()
			KEY_H:
				hud.set_hud_visible(hud.is_hud_hidden)
				if dialogue_quest_manager != null:
					dialogue_quest_manager.set_hud_visible(not hud.is_hud_hidden)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		is_dragging_cam = event.pressed
	elif event is InputEventMouseMotion and is_dragging_cam:
		cam_orbit_offset.x = clampf(cam_orbit_offset.x - event.relative.x * 0.015, -3.5, 3.5)
		cam_orbit_offset.y = clampf(cam_orbit_offset.y + event.relative.y * 0.012, -1.8, 2.5)


func _on_preset_selected(idx: int) -> void:
	active_preset = clampi(idx, 0, presets.size() - 1)
	cam_orbit_offset = Vector2.ZERO
	hud.set_active_preset(active_preset)
	if capture_mode != "":
		# 截图模式没有平滑过渡，直接落到预设机位（各截图分支之后可以再覆盖）
		var pose := get_preset_pose(active_preset)
		cam_cur_pos = pose["pos"]
		cam_cur_target = pose["target"]
		cam_cur_fov = pose["fov"]
	_apply_dof(dof_enabled)


## 返回预设机位 {pos, target, fov}；跟随预设按侠客当前位置实时计算（若当前区域提供 camera_follow 则使用内景近景参数）
func get_preset_pose(idx: int) -> Dictionary:
	var pose := follow_pose_at(idx, player.position)
	if idx == 0 and not in_battle_mode:
		pose = DialogueFraming.for_dialogue(pose, dialogue_quest_manager, world_router, player)
	return pose


## 侠客站在 hero_pos 时的机位，门禁用它扫全图的遮挡
func follow_pose_at(idx: int, hero_pos: Vector3) -> Dictionary:
	var clamped_idx := clampi(idx, 0, presets.size() - 1)
	var p: Dictionary = presets[clamped_idx]
	if p.get("follow", false):
		var cf: Dictionary = world_router.get_region_camera_follow() if (clamped_idx == 0 and world_router != null) else {}
		var look_h := float(cf.get("look_h", p["look_h"]))
		var look: Vector3 = hero_pos + Vector3(0.0, look_h, 0.0)
		if cf.has("target_clamp_x"):
			var cx: Array = cf["target_clamp_x"]
			for z: Dictionary in cf.get("clamp_zones", []): # 大图里某一段横向收得更紧
				var zr: Array = z["rect"]
				if hero_pos.x >= float(zr[0]) and hero_pos.z >= float(zr[1]) and hero_pos.x <= float(zr[2]) and hero_pos.z <= float(zr[3]):
					cx = z["target_clamp_x"]
			look.x = clampf(look.x, float(cx[0]), float(cx[1]))
		if cf.has("target_clamp_z"):
			var cz: Array = cf["target_clamp_z"]
			look.z = clampf(look.z, float(cz[0]), float(cz[1]))
		var pitch_deg := float(cf.get("pitch", p["pitch"]))
		var yaw := deg_to_rad(float(cf.get("yaw", p["yaw"])))
		var dist := float(cf.get("dist", p["dist"]))
		var fov_v := float(cf.get("fov", p["fov"]))
		# 高楼前面镜头抬一点、退一点，看得到上层屋顶；rect 外 ease 米内渐变，走动时不会跳
		for z: Dictionary in cf.get("tall_zones", []):
			var rc: Array = z["rect"]
			var off := Vector2(maxf(maxf(float(rc[0]) - hero_pos.x, hero_pos.x - float(rc[2])), 0.0), maxf(maxf(float(rc[1]) - hero_pos.z, hero_pos.z - float(rc[3])), 0.0))
			var w := 1.0 - smoothstep(0.0, maxf(float(z["ease"]), 0.01), off.length())
			look.y += float(z["rise"]) * w
			dist += float(z["back"]) * w
			pitch_deg += float(z.get("pitch", 0.0)) * w
		var pitch := deg_to_rad(pitch_deg)
		var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		return {"pos": look + dir * dist, "target": look, "fov": fov_v}
	return {"pos": p["pos"], "target": p["target"], "fov": float(p["fov"])}


func _snap_camera_to_preset(idx: int) -> void:
	var pose := get_preset_pose(idx)
	cam_cur_pos = pose["pos"]
	cam_cur_target = pose["target"]
	cam_cur_fov = pose["fov"]
	_apply_camera_immediate()
	if atmosphere_system != null:
		atmosphere_system.fog_distance_scale = _follow_fog_scale()


## 景深焦点：跟随预设对准侠客，固定预设对准注视点
func _dof_focus_distance() -> float:
	if cutscene_player != null and cutscene_player.camera_active:
		return cam_cur_pos.distance_to(cam_cur_target)
	var p: Dictionary = presets[active_preset]
	if p.get("follow", false):
		var cf: Dictionary = world_router.get_region_camera_follow() if (active_preset == 0 and world_router != null) else {}
		var look_h := float(cf.get("look_h", p["look_h"]))
		return cam_cur_pos.distance_to(player.position + Vector3(0.0, look_h, 0.0))
	return cam_cur_pos.distance_to(cam_cur_target)


## 机位级景深参数：跟随预设先看当前区域有没有覆盖（world_regions.json 的 camera_dof，
## 洛阳城街景纵深大要更宽的焦点带）；都没有用全局默认
func _preset_dof(key: String, fallback: float) -> float:
	if cutscene_player != null and cutscene_player.camera_active and cutscene_player.camera_dof.has(key):
		return float(cutscene_player.camera_dof[key])
	var p: Dictionary = presets[active_preset]
	if p.get("follow", false) and world_router != null:
		var rd := world_router.get_region_camera_dof()
		if rd.has(key):
			return float(rd[key])
	return float(p.get(key, fallback))


## 默认跟随镜头下的雾浓度系数；战斗按默认战斗机位算；其他机位是 1，内景镜头近，算出来也是 1
func _follow_fog_scale() -> float:
	if in_battle_mode:
		return FOG_TUNED_BATTLE_DIST / BattleStage.CAM_DIST_DEFAULT
	if cutscene_player != null and cutscene_player.camera_active:
		return minf(1.0, FOG_TUNED_DIST / cam_cur_pos.distance_to(cam_cur_target))
	if active_preset != 0 or world_router == null:
		return 1.0
	return minf(1.0, FOG_TUNED_DIST / float(world_router.get_region_camera_follow().get("dist", presets[0]["dist"])))


func _update_dof_focus() -> void:
	var attrs := camera.attributes as CameraAttributesPractical
	if attrs == null:
		return
	var focus := _dof_focus_distance()
	attrs.dof_blur_far_distance = focus + _preset_dof("dof_far_margin", DOF_FAR_MARGIN)
	attrs.dof_blur_near_distance = maxf(0.5, focus - _preset_dof("dof_near_margin", DOF_NEAR_MARGIN))
	attrs.dof_blur_far_transition = _preset_dof("dof_far_transition", DOF_FAR_TRANSITION)
	attrs.dof_blur_near_transition = _preset_dof("dof_near_transition", DOF_NEAR_TRANSITION)
	attrs.dof_blur_amount = _preset_dof("dof_amount", DOF_AMOUNT)


func _on_lighting_toggled() -> void:
	_apply_lighting_preset(not is_dusk)


func _on_season_cycled() -> void:
	if atmosphere_system != null:
		atmosphere_system.cycle_season()


func _on_weather_cycled() -> void:
	if atmosphere_system != null:
		atmosphere_system.cycle_weather()


func _on_qi_toggled() -> void:
	if player != null:
		player.action_toggle_qi()


func _on_qi_style_cycled() -> void:
	if player != null:
		player.action_cycle_qi_style()


func _on_qi_burst_triggered(_world_pos: Vector3, _style_idx: int) -> void:
	_shake_duration = 0.25
	_shake_timer = 0.25
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(1.25)


func _on_qi_state_changed(_active: bool, _channeling: bool, _style_idx: int) -> void:
	_sync_qi_hud()


func _sync_qi_hud() -> void:
	if hud == null or player == null or qi_aura_vfx == null:
		return
	hud.update_qi_state(
		player.qi_aura_active,
		player.state == PlayerController.State.CHANNELING,
		qi_aura_vfx.get_style_hud_label(),
		qi_aura_vfx.get_style_accent_color()
	)


func _on_atmosphere_state_changed(_season: int, _weather: int, dusk_state: bool) -> void:
	is_dusk = dusk_state
	_sync_atmosphere_hud()
	if battle_manager != null:
		battle_manager.sync_atmosphere_hud()


func _build_explore_wood_dummy() -> void:
	explore_dummy = Node3D.new()
	explore_dummy.name = "ExploreWoodDummy"
	explore_dummy.position = CollisionBuilder.EXPLORE_DUMMY_POS
	add_child(explore_dummy)

	var mi := MeshInstance3D.new()
	mi.name = "ExploreDummySprite"
	var q := QuadMesh.new()
	q.size = Vector2(64.0 * PlayerController.PIXEL_SIZE, 96.0 * PlayerController.PIXEL_SIZE)
	mi.mesh = q
	mi.position = Vector3(0.0, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE, 0.0)
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex("wood_dummy_sheet.png"))
	mat.set_shader_parameter("normal_tex", TextureLoader.load_tex("wood_dummy_normal.png"))
	mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
	mat.set_shader_parameter("frame_coords", Vector2(0.0, 2.0)) # Col 0 idle, Row 2 facing right toward swordsman
	mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	mat.set_shader_parameter("normal_depth", 1.05)
	mat.set_shader_parameter("roughness_val", 0.85)
	mat.set_shader_parameter("specular_val", 0.12)
	mi.material_override = mat
	explore_dummy.add_child(mi)


func _set_explore_world_visible(vis: bool) -> void:
	if world_router != null:
		world_router.set_active_explore_visible(vis)
	else:
		var arch := get_node_or_null("Architecture") as Node3D
		if arch != null:
			arch.visible = vis
		var env := get_node_or_null("Environment") as Node3D
		if env != null:
			for sub_name in ["TerrainBanks", "CliffsAndWaterfall", "BambooForest", "WeepingWillows", "LotusPond", "ForegroundFoliage", "WaterSurfaceMist"]:
				var sub := env.get_node_or_null(sub_name) as Node3D
				if sub != null:
					sub.visible = vis
		if explore_dummy != null:
			explore_dummy.visible = vis
		for l in lantern_lights:
			if l != null:
				l.visible = vis
		if interior_light != null:
			interior_light.visible = vis
	if dialogue_quest_manager != null:
		dialogue_quest_manager.set_world_visible(vis)
	if player != null:
		player.visible = vis
		player.controls_locked = not vis
	if sword_vfx != null:
		sword_vfx.visible = vis


func _on_world_region_changed(region_id: String, _spawn_id: String) -> void:
	_apply_region_audio(region_id, verify_dialogue_world_mode or capture_mode != "")


## 按区域的 audio_profile / province 切换配乐和环境声
func _apply_region_audio(region_id: String, immediate: bool) -> void:
	if audio_manager == null or world_router == null:
		return
	var r := world_router.get_region_data(region_id)
	if r.is_empty():
		return
	var ap: Dictionary = (r.get("audio_profile", {}) as Dictionary).duplicate()
	if not ap.has("province"):
		ap["province"] = str(r.get("province", "jiangnan"))
	audio_manager.apply_region_audio_profile(ap, immediate)


func is_battle_transition_locked() -> bool:
	return _battle_transition_pending or (battle_manager != null and battle_manager.is_transition_busy())


func request_encounter_battle(encounter_id: String, immediate: bool = false) -> bool:
	if in_battle_mode or is_battle_transition_locked() or battle_manager == null:
		return false
	_battle_transition_pending = true
	active_encounter_id = encounter_id
	_saved_encounter_before_world_enc = battle_manager.current_encounter
	var enc_cfg := EnemyAI.get_encounter(encounter_id)
	var default_preset := BattleManager.ENCOUNTER_BANDITS if encounter_id == "enc_bandit_heifeng_squad" else BattleManager.ENCOUNTER_TRAINING
	if battle_manager.is_table_encounter(encounter_id):
		default_preset = encounter_id
	var target_encounter := str(enc_cfg.get("battle_preset", default_preset))
	battle_manager.set_encounter(target_encounter)
	battle_manager.encounter_locked = true
	if immediate:
		_enter_battle_immediate(true)
	else:
		if player != null:
			player.controls_locked = true
		battle_manager.play_ink_curtain_transition(func(): _enter_battle_immediate(false), false)
	return true


func _on_world_encounter_triggered(encounter_id: String, _meta: Dictionary) -> void:
	# 衔接任务 #3（黑风寨劫匪）：T02 劫镖路障切入真实雷彪 3 人劫匪小队，战后自动还原原遭遇配置
	# 配了演出的先开演（#39），由演出里的选择决定打不打
	if cutscene_player != null and cutscene_player.play_for_encounter(encounter_id):
		return
	request_encounter_battle(encounter_id, verify_dialogue_world_mode)


func _on_cutscene_battle_requested(encounter_id: String, hp_scale: float) -> bool:
	battle_manager.enemy_hp_scale = hp_scale
	var ok := request_encounter_battle(encounter_id, verify_cutscene_mode)
	if not ok:
		battle_manager.enemy_hp_scale = 1.0
	return ok


func _on_dialogue_encounter_requested(encounter_id: String) -> void:
	request_encounter_battle(encounter_id, verify_luoyang_interiors_mode or capture_mode != "")


func _on_wuguan_spar_requested() -> void:
	request_encounter_battle("enc_wuguan_dummy_spar", verify_luoyang_interiors_mode or capture_mode != "")


## 战斗中换棋盘（N 键切遭遇）时同步共用水面；进出战斗由 _enter / _exit_battle_immediate 处理
func _on_battle_stage_changed(_stage_id: String) -> void:
	if in_battle_mode:
		_sync_shared_water()


## 共用水面：战斗中看棋盘要不要水，探索时看区域要不要水。
## 探索场景的荷塘在战斗里一律藏起来（翠湖棋盘有自己的荷塘），否则会浮进官道河岸或和棋盘的荷叶叠在一起
func _sync_shared_water() -> void:
	if world_router == null:
		return
	var region_water := world_router.region_uses_shared_water(world_router.current_region_id)
	var vis := battle_manager.stage.uses_shared_water() if in_battle_mode else region_water
	world_router.set_shared_water_visible(vis)
	if atmosphere_system != null:
		atmosphere_system.set_t01_lotus_suppressed(in_battle_mode or not region_water)


func _on_battle_toggled() -> void:
	if in_battle_mode:
		_on_battle_exit_requested()
	else:
		_on_battle_enter_requested()


func _on_battle_enter_requested() -> void:
	if in_battle_mode or is_battle_transition_locked() or battle_manager == null:
		return
	if newbie_village.intercept_dummy():
		return
	_battle_transition_pending = true
	if player != null:
		player.controls_locked = true
	battle_manager.play_ink_curtain_transition(func(): _enter_battle_immediate(false), false)


func _on_battle_exit_requested() -> void:
	if not in_battle_mode or is_battle_transition_locked() or battle_manager == null:
		return
	_battle_transition_pending = true
	battle_manager.play_ink_curtain_transition(func(): _exit_battle_immediate(), false)


func _enter_battle_immediate(start_player_turn: bool = false) -> void:
	_battle_transition_pending = false
	if in_battle_mode or battle_manager == null:
		return
	if menu_pages != null:
		menu_pages.close()
	in_battle_mode = true
	_saved_explore_pos = player.position
	_saved_explore_facing = player.facing_row
	_saved_explore_cam_pos = cam_cur_pos
	_saved_explore_cam_target = cam_cur_target
	_saved_explore_cam_fov = cam_cur_fov
	if active_preset == 0 and DialogueFraming.is_interior(world_router):
		# 说着话开战时镜头还压低着，记下的是平常的跟随机位，战后不会先低再滑回来
		var calm := follow_pose_at(0, player.position)
		_saved_explore_cam_pos = (calm["pos"] as Vector3) + Vector3(cam_orbit_offset.x, cam_orbit_offset.y, 0.0)
		_saved_explore_cam_target = calm["target"]
		_saved_explore_cam_fov = calm["fov"]
	_saved_explore_hud_hidden = hud.is_hud_hidden

	is_dragging_cam = false
	_set_explore_world_visible(false)
	_sync_shared_water()
	hud.set_hud_visible(false)
	battle_manager.dof_enabled = dof_enabled
	battle_manager.enter_battle(player.qi_style_index, start_player_turn)


func _exit_battle_immediate() -> void:
	_battle_transition_pending = false
	if not in_battle_mode or battle_manager == null:
		return
	var was_victory := (battle_manager.phase == BattleManager.Phase.VICTORY)
	var finished_enc := active_encounter_id
	active_encounter_id = ""
	sect_story_director.hero_hp_left = 100.0 * battle_manager.hero.hp / maxi(1, battle_manager.hero.max_hp)
	battle_manager.hero_hp_pct = 100.0
	var synced_qi_style := battle_manager.hero_qi_style
	battle_manager.exit_battle_immediate()
	game_state.clear_flag("tea_stamina") # 茶水只管一场
	in_battle_mode = false
	battle_manager.enemy_hp_scale = 1.0
	battle_manager.encounter_locked = false
	# 官道劫匪的遭遇号不在表里，奖励写在实际打的那张表上
	var reward_enc := finished_enc if EnemyAI.get_encounter(finished_enc).has("victory_rewards") else battle_manager.current_encounter
	if finished_enc != "":
		battle_manager.set_encounter(_saved_encounter_before_world_enc)

	_set_explore_world_visible(true)
	_sync_shared_water()
	player.qi_style_index = synced_qi_style
	if qi_aura_vfx != null:
		qi_aura_vfx.set_style(synced_qi_style, true)
	player.set_pose(_saved_explore_pos, _saved_explore_facing, 0)
	_sync_qi_hud()

	cam_cur_pos = _saved_explore_cam_pos
	cam_cur_target = _saved_explore_cam_target
	cam_cur_fov = _saved_explore_cam_fov
	_apply_dof(dof_enabled)
	_apply_camera_immediate()
	hud.set_hud_visible(not _saved_explore_hud_hidden)
	if dialogue_quest_manager != null:
		dialogue_quest_manager.set_hud_visible(not _saved_explore_hud_hidden)
		if was_victory and finished_enc != "":
			var enc_def := EnemyAI.get_encounter(finished_enc)
			var reward_res := EnemyAI.grant_encounter_victory_rewards(reward_enc, game_state)
			if bool(reward_res.get("handled", false)):
				var toast_msg := str(reward_res.get("toast", ""))
				if toast_msg != "":
					dialogue_quest_manager.show_toast(toast_msg)
					if str(reward_res["tier"]) == "first": # 只有头一回的奖励要让人看完
						dialogue_quest_manager.hold_toast()
			if not bool(enc_def.get("repeatable", false)):
				dialogue_quest_manager.on_encounter_victory(finished_enc)
	_sync_atmosphere_hud()
	if finished_enc != "":
		encounter_finished.emit(finished_enc, was_victory)


## 门派内容（擂台、追杀）请求一场遭遇战；hp_scale 调整敌方气血（立场加成等）
func request_sect_encounter(encounter_id: String, hp_scale: float = 1.0) -> bool:
	if battle_manager == null or not battle_manager.is_table_encounter(encounter_id):
		return false
	battle_manager.enemy_hp_scale = hp_scale
	battle_manager.hero_hp_pct = sect_story_director.arena_start_hp()
	var ok := request_encounter_battle(encounter_id, _is_tool_run() and not real_battle_curtain)
	if not ok:
		battle_manager.hero_hp_pct = 100.0
		battle_manager.enemy_hp_scale = 1.0
	return ok


func _sync_atmosphere_hud() -> void:
	if hud == null or atmosphere_system == null:
		return
	hud.update_lighting_label(is_dusk)
	hud.update_season_label(atmosphere_system.get_season_button_text())
	hud.update_weather_label(atmosphere_system.get_weather_button_text())


func _on_dof_toggled() -> void:
	_apply_dof(not dof_enabled)


func _apply_camera_immediate(shake_off: Vector3 = Vector3.ZERO) -> void:
	camera.position = cam_cur_pos + shake_off
	camera.fov = cam_cur_fov
	camera.look_at(cam_cur_target + shake_off * 0.35, Vector3.UP)
	if water_system != null:
		water_system.sync_camera(camera)


func _apply_dof(enabled: bool) -> void:
	dof_enabled = enabled
	hud.update_dof_label(enabled)
	var attrs := camera.attributes as CameraAttributesPractical
	if attrs == null:
		attrs = CameraAttributesPractical.new()
		camera.attributes = attrs
	attrs.dof_blur_far_enabled = enabled
	attrs.dof_blur_near_enabled = enabled
	_update_dof_focus()


func _apply_lighting_preset(dusk: bool) -> void:
	is_dusk = dusk
	if atmosphere_system != null:
		atmosphere_system.set_dusk(dusk, capture_mode != "" or verify_atmosphere_mode)
	_sync_atmosphere_hud()


func _walk_to_target(target_xz: Vector2, max_frames: int = 240, tol: float = 0.14) -> bool:
	player.use_forced_input = true
	for _i in range(max_frames):
		var cur := Vector2(player.position.x, player.position.z)
		var diff := target_xz - cur
		if diff.length() <= tol:
			player.forced_input = Vector2.ZERO
			player.use_forced_input = false
			return true
		player.forced_input = diff.normalized()
		await get_tree().physics_frame
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	return false


func _push_direction(start_pos: Vector3, dir_xz: Vector2, frames: int = 32) -> Vector3:
	player.use_forced_input = false
	player.set_pose(start_pos, 0, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.use_forced_input = true
	player.forced_input = dir_xz.normalized()
	for _i in range(frames):
		await get_tree().physics_frame
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	return player.position


func _push_verify_obb(start_pos: Vector3, dir_xz: Vector2, box_center_xz: Vector2, half_xz: Vector2, rot_deg_y: float, frames: int = 32) -> Dictionary:
	player.use_forced_input = false
	player.set_pose(start_pos, 0, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.use_forced_input = true
	player.forced_input = dir_xz.normalized()
	var min_clearance := 999.0
	var rad := deg_to_rad(rot_deg_y)
	var ca := cos(rad)
	var sa := sin(rad)
	for _i in range(frames):
		await get_tree().physics_frame
		var d := Vector2(player.position.x, player.position.z) - box_center_xz
		# Transform world offset into box local XZ (Godot rot_y: local X=(ca, -sa), local Z=(sa, ca))
		var lx := d.x * ca - d.y * sa
		var lz := d.x * sa + d.y * ca
		var qx := maxf(absf(lx) - half_xz.x, 0.0)
		var qz := maxf(absf(lz) - half_xz.y, 0.0)
		var sd := sqrt(qx * qx + qz * qz)
		if sd < min_clearance:
			min_clearance = sd
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	return {"min_clearance": min_clearance, "end_pos": player.position}


func _run_verify_collision() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

	var failures: Array[String] = []
	var checks_passed := 0

	# 1. Full connectivity traversal via real _physics_process + move_and_slide()
	player.set_pose(Vector3(-9.2, 0.67, 3.2), 2, 0)
	await get_tree().physics_frame

	var route := [
		{"name": "bank_approach", "xz": Vector2(-6.20, 1.65), "y_min": 0.64, "y_max": 0.70, "mask": 1},
		{"name": "bridge_crest", "xz": Vector2(-3.20, 1.60), "y_min": 1.56, "y_max": 1.65, "mask": 1},
		{"name": "island_plaza", "xz": Vector2(0.45, 1.45), "y_min": 0.69, "y_max": 0.75, "mask": 1},
		{"name": "west_entry_threshold", "xz": Vector2(1.23, 1.24), "y_min": 0.71, "y_max": 0.76, "mask": 1},
		{"name": "left_wing_deck", "xz": Vector2(2.00, 1.25), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "left_wing_apron_turn", "xz": Vector2(2.70, 1.88), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "center_apron_steps_foot", "xz": Vector2(4.20, 1.88), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "steps_midpoint", "xz": Vector2(4.20, 0.90), "y_min": 1.08, "y_max": 1.26, "mask": 2},
		{"name": "teahouse_porch", "xz": Vector2(4.20, 0.35), "y_min": 1.35, "y_max": 1.42, "mask": 2},
		{"name": "teahouse_interior_front", "xz": Vector2(4.20, -0.72), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_interior_left", "xz": Vector2(3.05, -0.75), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_interior_back_left", "xz": Vector2(3.05, -2.15), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_interior_back_right", "xz": Vector2(5.35, -2.15), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_interior_front_right", "xz": Vector2(5.35, -0.75), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_doorway_exit", "xz": Vector2(4.20, -0.72), "y_min": 1.37, "y_max": 1.43, "mask": 2},
		{"name": "teahouse_porch_exit", "xz": Vector2(4.20, 0.35), "y_min": 1.35, "y_max": 1.42, "mask": 2},
		{"name": "down_steps_to_apron", "xz": Vector2(4.20, 1.80), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "pier_entry", "xz": Vector2(5.45, 1.85), "y_min": 0.73, "y_max": 0.77, "mask": 1},
		{"name": "pier_mid", "xz": Vector2(5.45, 3.80), "y_min": 0.70, "y_max": 0.74, "mask": 1},
		{"name": "pier_end", "xz": Vector2(5.25, 4.95), "y_min": 0.70, "y_max": 0.74, "mask": 1},
	]

	for wp: Dictionary in route:
		var wp_name: String = wp["name"]
		var wp_xz: Vector2 = wp["xz"]
		var wp_ymin: float = wp["y_min"]
		var wp_ymax: float = wp["y_max"]
		var wp_mask: int = wp["mask"]
		var ok := await _walk_to_target(wp_xz, 260, 0.14)
		var pos := player.position
		if not ok:
			var msg := "Connectivity failed to reach %s %s (stopped at %s)" % [wp_name, str(wp_xz), str(pos)]
			print("[STEP_FAIL] " + msg)
			failures.append(msg)
		elif pos.y < wp_ymin or pos.y > wp_ymax:
			var msg := "Height mismatch at %s: y=%.3f not in [%.3f, %.3f] pos=%s" % [wp_name, pos.y, wp_ymin, wp_ymax, str(pos)]
			print("[STEP_FAIL] " + msg)
			failures.append(msg)
		elif player.collision_mask != wp_mask:
			var msg := "Layer mask mismatch at %s: mask=%d expected %d" % [wp_name, player.collision_mask, wp_mask]
			print("[STEP_FAIL] " + msg)
			failures.append(msg)
		else:
			checks_passed += 1
			print("[ROUTE_OK] %s -> pos=(%.2f, %.2f, %.2f) mask=%d" % [wp_name, pos.x, pos.y, pos.z, player.collision_mask])

	# 2. Zero-clipping collision push assertions
	var crate_cases := [
		{"name": "CrateDeckR_1", "start": Vector3(5.75, 0.75, 1.68), "dir": Vector2(1, 0), "c": Vector2(6.36, 1.68), "h": Vector2(0.21, 0.21), "rot": -14.0},
		{"name": "CrateDeckR_0", "start": Vector3(6.88, 0.75, 0.94), "dir": Vector2(0, 1), "c": Vector2(6.88, 1.48), "h": Vector2(0.26, 0.26), "rot": 8.0},
		{"name": "CrateIsland_0", "start": Vector3(0.58, 0.72, 1.15), "dir": Vector2(0, -1), "c": Vector2(0.58, 0.42), "h": Vector2(0.24, 0.24), "rot": 14.0},
	]
	for cc: Dictionary in crate_cases:
		var cname: String = cc["name"]
		var res := await _push_verify_obb(cc["start"], cc["dir"], cc["c"], cc["h"], cc["rot"])
		var clr: float = res["min_clearance"]
		if clr >= 0.21:
			checks_passed += 1
			print("[COL_OK] %s min_surface_clearance=%.3f (>= 0.21) end=%s" % [cname, clr, str(res["end_pos"])])
		else:
			var msg := "%s clipped: min_surface_clearance=%.3f < 0.21 end=%s" % [cname, clr, str(res["end_pos"])]
			print("[COL_FAIL] " + msg)
			failures.append(msg)

	var push_cases := [
		{"name": "right_plinth", "start": Vector3(6.00, 0.75, 1.15), "dir": Vector2(0, -1), "axis": "z", "op": ">=", "lim": 0.88},
		{"name": "right_dead_end", "start": Vector3(7.25, 0.75, 1.15), "dir": Vector2(0, -1), "axis": "z", "op": ">=", "lim": 0.88},
		{"name": "BarrelDeckL", "start": Vector3(2.25, 0.75, 1.45), "dir": Vector2(0, 1), "axis": "z", "op": "<=", "lim": 1.65},
		{"name": "BarrelDeckR", "start": Vector3(6.55, 0.75, 2.02), "dir": Vector2(1, 0), "axis": "x", "op": "<=", "lim": 6.78},
		{"name": "PierLantern", "start": Vector3(5.25, 0.72, 5.02), "dir": Vector2(1, 0), "axis": "x", "op": "<=", "lim": 5.58},
		{"name": "DeckRailFront", "start": Vector3(3.00, 0.75, 1.85), "dir": Vector2(0, 1), "axis": "z", "op": "<=", "lim": 2.15},
		{"name": "DeckRailWestShort", "start": Vector3(1.75, 0.75, 2.10), "dir": Vector2(-1, 0), "axis": "x", "op": ">=", "lim": 1.56},
		{"name": "BridgeParapetN", "start": Vector3(-3.20, 1.61, 1.50), "dir": Vector2(0, -1), "axis": "z", "op": ">=", "lim": 1.10},
		{"name": "TeaTable", "start": Vector3(4.20, 1.40, -0.65), "dir": Vector2(0, -1), "axis": "z", "op": ">=", "lim": -0.83},
		{"name": "TeahouseWallRight", "start": Vector3(5.60, 1.40, -1.50), "dir": Vector2(1, 0), "axis": "x", "op": "<=", "lim": 6.02},
		{"name": "VerandaRailFrontL", "start": Vector3(2.60, 1.38, 0.07), "dir": Vector2(0, 1), "axis": "z", "op": "<=", "lim": 0.12},
	]

	for pc: Dictionary in push_cases:
		var cname: String = pc["name"]
		var cstart: Vector3 = pc["start"]
		var cdir: Vector2 = pc["dir"]
		var caxis: String = pc["axis"]
		var cop: String = pc["op"]
		var clim: float = pc["lim"]
		var res := await _push_direction(cstart, cdir)
		var val: float = res.x if caxis == "x" else res.z
		var ok := (val >= clim) if cop == ">=" else (val <= clim)
		if ok:
			checks_passed += 1
			print("[COL_OK] %s stopped at %s=%.3f (%s %.2f) pos=%s" % [cname, caxis, val, cop, clim, str(res)])
		else:
			var msg := "%s failed: %s=%.3f expected %s %.2f pos=%s" % [cname, caxis, val, cop, clim, str(res)]
			print("[COL_FAIL] " + msg)
			failures.append(msg)

	if failures.is_empty():
		print("[VERIFY_PASS] All %d route & collision checks passed with zero clipping!" % checks_passed)
		await get_tree().process_frame
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("[VERIFY_FAIL] " + f)
		print("[VERIFY_FAIL] %d failures, %d passed" % [failures.size(), checks_passed])
		await get_tree().process_frame
		get_tree().quit(1)


func _run_verify_actions() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}

	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[ACT_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[ACT_FAIL] " + msg)
			failures.append(msg)

	# 1. Verify Sprint (Shift) speed, state, sheet, dust particles & quad size
	player.set_pose(Vector3(1.55, 0.75, 1.25), 2, 0)
	await get_tree().physics_frame
	var start_x_walk := player.position.x
	player.use_forced_input = true
	player.forced_input = Vector2(1.0, 0.0)
	player.forced_sprint = false
	for _i in range(18):
		await get_tree().physics_frame
	var walk_dx := player.position.x - start_x_walk
	check.call(player.get_state_name() == "WALK" and player.active_sheet == "walk", "walk_state", "state=%s sheet=%s dx=%.3f" % [player.get_state_name(), player.active_sheet, walk_dx])

	player.set_pose(Vector3(1.55, 0.75, 1.25), 2, 0)
	await get_tree().physics_frame
	var start_x_run := player.position.x
	player.use_forced_input = true
	player.forced_input = Vector2(1.0, 0.0)
	player.forced_sprint = true
	for _i in range(18):
		await get_tree().physics_frame
	var run_dx := player.position.x - start_x_run
	check.call(
		player.get_state_name() == "RUN" and player.active_sheet == "run" and run_dx > walk_dx * 1.45,
		"sprint_speed_and_state",
		"state=%s sheet=%s run_dx=%.3f walk_dx=%.3f" % [player.get_state_name(), player.active_sheet, run_dx, walk_dx]
	)
	var base_mesh_y := player.sprite_mesh.position.y
	check.call(player.dust_particles != null and player.dust_particles.emitting, "sprint_dust_emitting")
	check.call(player.dust_particles != null and absf(player.dust_particles.position.y - 0.05) < 0.005, "sprint_dust_ground_low", "y=%.3f" % player.dust_particles.position.y)
	check.call(player.get_quad_size().is_equal_approx(Vector2(1.68, 1.68)), "run_quad_96x96", str(player.get_quad_size()))
	check.call(absf(player.sprite_mesh.position.y - base_mesh_y) < 0.0005, "run_feet_lock_zero_jump", "y=%.4f base=%.4f" % [player.sprite_mesh.position.y, base_mesh_y])

	player.use_forced_input = false
	player.forced_sprint = false
	player.forced_input = Vector2.ZERO
	await get_tree().physics_frame
	check.call(player.get_state_name() == "IDLE", "idle_after_stop", player.get_state_name())

	# 2. Verify Q Draw / Sheath & dynamic 128x96 QuadMesh + feet lock Y offset
	var draw_ok := player.action_toggle_sword()
	check.call(draw_ok and player.get_state_name() == "DRAWING", "toggle_sword_draw", player.get_state_name())
	check.call(player.get_quad_size().is_equal_approx(Vector2(2.24, 1.68)), "combat_quad_128x96", str(player.get_quad_size()))
	check.call(absf(player.sprite_mesh.position.y - base_mesh_y) < 0.0005, "feet_lock_zero_jump", "y=%.4f base=%.4f" % [player.sprite_mesh.position.y, base_mesh_y])
	for _i in range(14):
		await get_tree().physics_frame
	check.call(player.get_state_name() == "SWORD_IDLE" and player.anim_frame == 1, "sword_idle_entered", "state=%s frame=%d" % [player.get_state_name(), player.anim_frame])

	var sheath_ok := player.action_toggle_sword()
	check.call(sheath_ok and player.get_state_name() == "SHEATHING", "toggle_sword_sheath", player.get_state_name())
	for _i in range(14):
		await get_tree().physics_frame
	check.call(player.get_state_name() == "IDLE" and player.get_quad_size().is_equal_approx(Vector2(1.12, 1.68)), "back_to_idle_64x96", "state=%s quad=%s" % [player.get_state_name(), str(player.get_quad_size())])

	# 3. Verify J Slash Skill, 128x96 swap, VFX burst, Layer 1 reflection compliance & combo chain
	player.set_pose(Vector3(5.32, 0.72, 4.35), 0, 0)
	await get_tree().physics_frame
	var before_vfx := sword_vfx.get_total_triggered()
	var s1 := player.action_slash()
	check.call(s1 and player.get_state_name() == "SKILL_SLASH", "slash_started", player.get_state_name())
	check.call(player.get_quad_size().is_equal_approx(Vector2(2.24, 1.68)), "slash_quad_128x96", str(player.get_quad_size()))

	var combo_sent := false
	for _i in range(42):
		await get_tree().physics_frame
		if player.slash_stage == 2 and not combo_sent:
			combo_sent = player.action_slash()

	var after_vfx := sword_vfx.get_total_triggered()
	check.call(after_vfx >= before_vfx + 2, "slash_combo_vfx_triggered", "before=%d after=%d" % [before_vfx, after_vfx])
	check.call(sword_vfx.get_primary_arc_layers() == WaterSystem.LAYER_ABOVE_WATER, "slash_vfx_layer1_reflection", "layers=%d" % sword_vfx.get_primary_arc_layers())
	for _i in range(30):
		await get_tree().physics_frame
	check.call(player.get_state_name() == "SWORD_IDLE", "slash_ends_in_sword_idle", player.get_state_name())

	# 4. Verify Tea Stool Sitting (Left, Right) & Pier Edge + safe stand-up without clipping/stuck
	player.set_pose(Vector3(2.96, 1.40, -1.35), 2, 0)
	await get_tree().physics_frame
	check.call(hud.prompt_panel != null and hud.prompt_panel.visible, "prompt_shown_near_left_stool", hud.prompt_label.text)
	check.call(player.action_interact() and player.get_state_name() == "SIT", "sit_left_stool_enter", player.get_state_name())
	check.call(player.active_sheet == "sit" and player.facing_row == 0 and absf(player.position.y - 1.55) < 0.01, "sit_left_pose_height", "row=%d y=%.3f" % [player.facing_row, player.position.y])
	check.call(player.get_quad_size().is_equal_approx(Vector2(1.12, 1.68)), "sit_quad_64x96", str(player.get_quad_size()))
	check.call(player.collision_mask == 0, "sit_bypasses_stool_collision", "mask=%d" % player.collision_mask)

	# 4b. Verify slow leisurely tea-drinking state machine (no rapid chugging!) & Space manual sip
	check.call(player.anim_frame == 0 and player.get_tea_phase_name() == "REST", "tea_starts_resting_col0", "frame=%d phase=%s" % [player.anim_frame, player.get_tea_phase_name()])
	check.call(player.tea_steam_particles != null and not player.tea_steam_particles.emitting, "tea_no_steam_while_resting")
	check.call(player.tea_steam_particles != null and player.tea_steam_particles.layers == WaterSystem.LAYER_ABOVE_WATER, "tea_steam_layer1_reflection")
	# Simulate 0.8s (48 physics frames at 60Hz): must STILL be resting calmly at Col 0 (old 4fps would already be on cup 1!)
	for _i in range(48):
		await get_tree().physics_frame
	check.call(player.anim_frame == 0 and player.get_tea_phase_name() == "REST", "tea_holds_rest_no_chugging", "after 0.8s: frame=%d phase=%s" % [player.anim_frame, player.get_tea_phase_name()])
	# Test Space manual early sip trigger
	var sip_ok := player.action_sip_tea()
	check.call(sip_ok and player.get_tea_phase_name() == "LIFT" and player.anim_frame == 1, "tea_space_triggers_lift", "phase=%s frame=%d" % [player.get_tea_phase_name(), player.anim_frame])
	check.call(player.tea_steam_particles.emitting, "tea_steam_on_during_lift")
	# Advance through LIFT (0.55s) into SIP (Col 2, 0.95s)
	for _i in range(40):
		await get_tree().physics_frame
	check.call(player.get_tea_phase_name() == "SIP" and player.anim_frame == 2 and player.tea_steam_particles.emitting, "tea_reaches_sip_col2_with_steam", "phase=%s frame=%d steam=%s" % [player.get_tea_phase_name(), player.anim_frame, str(player.tea_steam_particles.emitting)])
	# Advance through SIP into LOWER (Col 3, 0.60s)
	for _i in range(56):
		await get_tree().physics_frame
	check.call(player.get_tea_phase_name() == "LOWER" and player.anim_frame == 3 and not player.tea_steam_particles.emitting, "tea_reaches_lower_col3_no_steam", "phase=%s frame=%d steam=%s" % [player.get_tea_phase_name(), player.anim_frame, str(player.tea_steam_particles.emitting)])
	# Advance back to REST and verify full subsequent cycle >= 5.0s
	for _i in range(45):
		await get_tree().physics_frame
	var full_cycle := player.tea_rest_target + PlayerController.TEA_LIFT_DUR + PlayerController.TEA_SIP_DUR + PlayerController.TEA_LOWER_DUR
	check.call(player.get_tea_phase_name() == "REST" and player.anim_frame == 0 and full_cycle >= 5.0, "tea_cycle_ge_5s", "phase=%s next_rest=%.2fs full_cycle=%.2fs" % [player.get_tea_phase_name(), player.tea_rest_target, full_cycle])

	check.call(player.action_interact() and player.get_state_name() == "IDLE", "stand_up_with_E", player.get_state_name())
	check.call(not player.tea_steam_particles.emitting, "tea_steam_off_after_stand_up")
	check.call(player.collision_mask == CollisionBuilder.LAYER_UPPER and absf(player.position.y - 1.40) < 0.01, "stand_up_restores_layer_y", "mask=%d y=%.3f" % [player.collision_mask, player.position.y])

	# Verify right stool Row 1 + stand up via WASD movement without getting stuck
	player.set_pose(Vector3(5.46, 1.40, -1.35), 1, 0)
	await get_tree().physics_frame
	check.call(player.action_interact() and player.facing_row == 1 and absf(player.position.y - 1.55) < 0.01, "sit_right_stool_row1", "row=%d y=%.3f" % [player.facing_row, player.position.y])
	player.use_forced_input = true
	player.forced_input = Vector2(1.0, 0.0)
	for _i in range(10):
		await get_tree().physics_frame
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	check.call(player.get_state_name() == "WALK" and player.position.x > 5.46, "stand_up_with_wasd_not_stuck", "state=%s x=%.3f" % [player.get_state_name(), player.position.x])

	# Verify pier front edge Row 2
	player.set_pose(Vector3(5.32, 0.72, 4.46), 0, 0)
	await get_tree().physics_frame
	check.call(player.action_interact() and player.facing_row == 2 and absf(player.position.y - 0.72) < 0.01, "sit_pier_edge_row2", "row=%d y=%.3f" % [player.facing_row, player.position.y])
	check.call(player.action_interact() and player.get_state_name() == "IDLE" and player.collision_mask == CollisionBuilder.LAYER_LOWER, "stand_up_pier_restores_lower", "mask=%d" % player.collision_mask)

	if failures.is_empty():
		print("[ACTIONS_VERIFY_PASS] All %d action FSM checks passed!" % int(stats["passed"]))
		await get_tree().process_frame
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("[ACTIONS_VERIFY_FAIL] " + f)
		print("[ACTIONS_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), int(stats["passed"])])
		await get_tree().process_frame
		get_tree().quit(1)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_meshes(c, out)


func _run_verify_atmosphere() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[ATMO_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[ATMO_FAIL] " + msg)
			failures.append(msg)

	# 1. Default state & live wind > 0
	check.call(atmosphere_system != null, "atmosphere_system_exists")
	var first_season: String = SectStoryDirector.SEASON_IDS[GameStateStore.season_of(game_state.world_calendar)] # 开局四月初一，照年历是春天
	check.call(atmosphere_system.get_season_name() == first_season and atmosphere_system.get_weather_name() == "CLEAR", "default_season_from_the_calendar", "%s/%s" % [atmosphere_system.get_season_name(), atmosphere_system.get_weather_name()])
	check.call(atmosphere_system.cur_effective_wind >= 0.70, "default_wind_active", "wind=%.3f" % atmosphere_system.cur_effective_wind)

	# 2. Consecutive frames motion: wind_phase, lanterns pendulum, wooden boat rocking
	var wp0 := atmosphere_system.wind_phase
	var waterp0 := atmosphere_system.water_phase
	var boat_rot0 := boat_node.rotation_degrees if boat_node != null else Vector3.ZERO
	var lantern_rot0: Array[Vector3] = []
	for pv in lantern_pivots:
		lantern_rot0.append(pv.rotation_degrees)
	check.call(lantern_pivots.size() == 4, "four_eaves_lantern_pivots", "count=%d" % lantern_pivots.size())

	for _i in range(20):
		await get_tree().process_frame

	var wp1 := atmosphere_system.wind_phase
	var waterp1 := atmosphere_system.water_phase
	var boat_rot1 := boat_node.rotation_degrees if boat_node != null else Vector3.ZERO
	var max_lantern_delta := 0.0
	for i in range(lantern_pivots.size()):
		max_lantern_delta = maxf(max_lantern_delta, lantern_pivots[i].rotation_degrees.distance_to(lantern_rot0[i]))

	check.call(wp1 > wp0 + 0.05, "wind_phase_advancing", "%.3f -> %.3f" % [wp0, wp1])
	check.call(waterp1 > waterp0 + 0.02, "water_phase_advancing", "%.3f -> %.3f" % [waterp0, waterp1])
	check.call(max_lantern_delta > 0.05, "lanterns_pendulum_moving", "max_delta_deg=%.3f" % max_lantern_delta)
	check.call(boat_rot1.distance_to(boat_rot0) > 0.02, "boat_rocking_dynamic", "delta_deg=%.3f" % boat_rot1.distance_to(boat_rot0))

	# 3. Verify 100% of Bamboo, Willows, Shrubs upgraded to nature_wind_season.gdshader (zero static StandardMaterial3D)
	var veg_meshes: Array[MeshInstance3D] = []
	_collect_meshes(village_land.get_node("VillagePlants"), veg_meshes)
	var beds: Array[MeshInstance3D] = []
	# 成林和矮丛是合批的，取每批的网格来查；草皮和雾是别的着色器，不算
	for n in village_land.find_children("Bed_*", "MultiMeshInstance3D", true, false):
		var bed := MeshInstance3D.new()
		bed.mesh = (n as MultiMeshInstance3D).multimesh.mesh
		veg_meshes.append(bed)
		beds.append(bed)

	var veg_total_surfs := 0
	var veg_upgraded_surfs := 0
	var veg_static: Array[String] = []
	var veg_leaf_shadow_ok := true
	var seen_veg_types := {}
	for mi in veg_meshes:
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			veg_total_surfs += 1
			var m := mi.get_active_material(s)
			if m is ShaderMaterial and m.shader != null and m.shader.resource_path.ends_with("nature_wind_season.gdshader"):
				veg_upgraded_surfs += 1
				var vt := int(m.get_shader_parameter("veg_type"))
				seen_veg_types[vt] = true
				if vt in [1, 3, 4]:
					var sc_thr := float(m.get_shader_parameter("alpha_scissor_threshold"))
					if absf(sc_thr - 0.45) > 0.01 or (not beds.has(mi) and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED): # 合批的影子在 village_land.gd 里按高矮定
						veg_leaf_shadow_ok = false
			else:
				veg_static.append("%s:%s" % [mi.name, m.resource_name if m != null else ""])

	for bed in beds:
		bed.free()
	check.call(veg_total_surfs > 40 and veg_upgraded_surfs == veg_total_surfs, "all_vegetation_wind_shader", "%d/%d surfaces %s" % [veg_upgraded_surfs, veg_total_surfs, veg_static])
	check.call(seen_veg_types.has_all([0, 1, 2, 3, 4]), "all_5_veg_types_registered", "types=%s" % str(seen_veg_types.keys()))
	check.call(veg_leaf_shadow_ok, "leaf_alpha_scissor_and_double_sided_shadow")

	# 4. World season PBR shader + emissive preservation + shelter box check
	var world_mats := atmosphere_system.world_materials
	check.call(world_mats.size() >= 10, "world_pbr_materials_upgraded", "count=%d" % world_mats.size())
	var shelter_ok := world_mats.size() > 0
	for wm in world_mats:
		if wm.shader == null or not wm.shader.resource_path.ends_with("world_season_pbr.gdshader"):
			shelter_ok = false
		var smin: Vector3 = wm.get_shader_parameter("shelter_min")
		var smax: Vector3 = wm.get_shader_parameter("shelter_max")
		if absf(smin.x - 1.85) > 0.01 or absf(smax.x - 6.55) > 0.01 or absf(smin.z - (-3.35)) > 0.01 or absf(smax.z - 0.25) > 0.01 or absf(smax.y - 3.40) > 0.01:
			shelter_ok = false
	check.call(shelter_ok, "world_shader_and_teahouse_shelter_bounds")
	check.call(lattice_mats.size() > 0 and lantern_mats.size() > 0 and plaque_mats.size() > 0, "emissive_mats_preserved", "lat=%d lan=%d plq=%d" % [lattice_mats.size(), lantern_mats.size(), plaque_mats.size()])

	# 5. All seasonal & weather particles strictly Layer 2 (main camera only -> clean Layer 1 planar reflections)
	var all_layer2 := true
	for p in [atmosphere_system.rain_particles, atmosphere_system.snow_particles, atmosphere_system.spring_petals, atmosphere_system.spring_catkins, atmosphere_system.autumn_maple_leaves, atmosphere_system.golden_motes]:
		if p == null or p.layers != WaterSystem.LAYER_MAIN_ONLY:
			all_layer2 = false
	check.call(all_layer2, "all_weather_season_particles_layer2")

	atmosphere_system.set_atmosphere_from_names("SUMMER", "CLEAR", false, true)
	# 6. Four-Season cycle: SUMMER -> AUTUMN -> WINTER -> SPRING -> SUMMER
	check.call(atmosphere_system.lotus_root.visible and atmosphere_system.lotus_flowers_group.visible, "summer_lotus_blooming")
	check.call(float(world_mats[0].get_shader_parameter("snow_amount")) < 0.01, "summer_no_snow")

	atmosphere_system.set_season(AtmosphereSystem.Season.AUTUMN, true)
	check.call(atmosphere_system.get_season_name() == "AUTUMN" and hud.btn_season.text == "C 秋·金枫", "autumn_state_and_hud", hud.btn_season.text)
	check.call(atmosphere_system.lotus_root.visible and atmosphere_system.lotus_pads_group.visible and not atmosphere_system.lotus_flowers_group.visible, "autumn_remnant_lotus_only")
	check.call(atmosphere_system.autumn_maple_leaves.emitting, "autumn_maple_particles_on")

	atmosphere_system.set_season(AtmosphereSystem.Season.WINTER, true)
	var w_snow := float(world_mats[0].get_shader_parameter("snow_amount"))
	var v_snow := float(atmosphere_system.veg_materials[0].get_shader_parameter("snow_amount"))
	check.call(atmosphere_system.get_season_name() == "WINTER" and hud.btn_season.text == "C 冬·踏雪", "winter_state_and_hud", hud.btn_season.text)
	check.call(not atmosphere_system.lotus_root.visible, "winter_lotus_dormant_hidden")
	check.call(w_snow >= 0.70 and v_snow >= 0.70, "winter_snow_uniforms_active", "world=%.2f veg=%.2f" % [w_snow, v_snow])
	check.call(atmosphere_system.snow_particles.emitting and not atmosphere_system.rain_particles.emitting, "winter_snow_particles_on")

	atmosphere_system.set_season(AtmosphereSystem.Season.SPRING, true)
	check.call(atmosphere_system.get_season_name() == "SPRING" and hud.btn_season.text == "C 春·烟柳", "spring_state_and_hud", hud.btn_season.text)
	check.call(atmosphere_system.lotus_root.visible and not atmosphere_system.lotus_flowers_group.visible and atmosphere_system.lotus_buds_group.visible, "spring_lotus_pads_and_buds")
	check.call(atmosphere_system.spring_petals.emitting and atmosphere_system.spring_catkins.emitting, "spring_petals_and_catkins_on")

	atmosphere_system.set_season(AtmosphereSystem.Season.SUMMER, true)

	# 7. Four-Weather cycle orthogonal to seasons & dusk
	var clear_fog := world_env.environment.fog_density
	var clear_wind := atmosphere_system.cur_effective_wind

	atmosphere_system.set_weather(AtmosphereSystem.Weather.MISTY, true)
	var misty_fog := world_env.environment.fog_density
	var misty_wind := atmosphere_system.cur_effective_wind
	check.call(misty_fog > clear_fog + 0.008 and misty_wind < clear_wind, "misty_thick_fog_and_calm_wind", "fog %.4f->%.4f wind %.2f->%.2f" % [clear_fog, misty_fog, clear_wind, misty_wind])

	atmosphere_system.set_weather(AtmosphereSystem.Weather.PRECIP, true)
	var rain_u := float(water_mat.get_shader_parameter("rain_intensity"))
	var wet_u := float(world_mats[0].get_shader_parameter("wetness"))
	var day_rain_lantern := lantern_lights[0].light_energy if lantern_lights.size() > 0 else 0.0
	check.call(rain_u >= 0.65 and wet_u >= 0.70, "summer_precip_rain_ripples_and_wetness", "rain=%.2f wet=%.2f" % [rain_u, wet_u])
	check.call(atmosphere_system.rain_particles.emitting and not atmosphere_system.snow_particles.emitting, "summer_precip_rain_particles_on")
	check.call(day_rain_lantern >= 3.2, "summer_precip_early_warm_lanterns", "energy=%.2f" % day_rain_lantern)

	# Orthogonal Winter + PRECIP -> auto switches from rain to heavy snow!
	atmosphere_system.set_season(AtmosphereSystem.Season.WINTER, true)
	var win_precip_rain := float(water_mat.get_shader_parameter("rain_intensity"))
	var win_precip_snow := float(world_mats[0].get_shader_parameter("snow_amount"))
	check.call(win_precip_rain < 0.01 and win_precip_snow >= 0.88 and atmosphere_system.snow_particles.emitting and not atmosphere_system.rain_particles.emitting and hud.btn_weather.text == "T 漫天·飞雪", "winter_precip_auto_snow", "rain=%.2f snow=%.2f btn=%s" % [win_precip_rain, win_precip_snow, hud.btn_weather.text])

	# Orthogonal Summer + STORM
	atmosphere_system.set_season(AtmosphereSystem.Season.SUMMER, true)
	atmosphere_system.set_weather(AtmosphereSystem.Weather.STORM, true)
	var storm_wind := atmosphere_system.cur_effective_wind
	var storm_rain := float(water_mat.get_shader_parameter("rain_intensity"))
	var storm_wet := float(world_mats[0].get_shader_parameter("wetness"))
	check.call(storm_wind >= 2.10 and storm_rain >= 0.95 and storm_wet >= 0.95, "summer_storm_gale_rain_wet", "wind=%.2f rain=%.2f wet=%.2f" % [storm_wind, storm_rain, storm_wet])

	# Orthogonal Winter + STORM -> blizzard
	atmosphere_system.set_season(AtmosphereSystem.Season.WINTER, true)
	var bliz_rain := float(water_mat.get_shader_parameter("rain_intensity"))
	var bliz_snow := float(world_mats[0].get_shader_parameter("snow_amount"))
	check.call(bliz_rain < 0.01 and bliz_snow >= 0.98 and hud.btn_weather.text == "T 鹅毛·暴雪", "winter_storm_blizzard", "rain=%.2f snow=%.2f btn=%s" % [bliz_rain, bliz_snow, hud.btn_weather.text])

	# 8. HUD C & T button MOUSE_FILTER_STOP & bottom hint text
	check.call(hud.btn_season != null and hud.btn_season.mouse_filter == Control.MOUSE_FILTER_STOP and hud.btn_weather != null and hud.btn_weather.mouse_filter == Control.MOUSE_FILTER_STOP, "hud_ct_buttons_mouse_filter_stop")
	check.call(hud.status_label.text.contains("C 四季") and hud.status_label.text.contains("T 天气"), "hud_bottom_hint_includes_ct")

	if failures.is_empty():
		print("[ATMO_VERIFY_PASS] All %d atmosphere checks passed!" % int(stats["passed"]))
		await get_tree().process_frame
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("[ATMO_VERIFY_FAIL] " + f)
		print("[ATMO_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), int(stats["passed"])])
		await get_tree().process_frame
		get_tree().quit(1)


func _run_verify_qi_aura() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[QI_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[QI_FAIL] " + msg)
			failures.append(msg)

	# 1. Verify QiAuraVFX & channel textures loaded losslessly (320x384 -> 80x96 cells)
	check.call(qi_aura_vfx != null, "qi_aura_vfx_exists")
	check.call(player._tex_channel != null and player._tex_channel.get_width() == 320 and player._tex_channel.get_height() == 384, "channel_sheet_320x384", "%dx%d" % [player._tex_channel.get_width() if player._tex_channel else 0, player._tex_channel.get_height() if player._tex_channel else 0])
	check.call(player._norm_channel != null and player._norm_channel.get_width() == 320 and player._norm_channel.get_height() == 384, "channel_normal_320x384", "%dx%d" % [player._norm_channel.get_width() if player._norm_channel else 0, player._norm_channel.get_height() if player._norm_channel else 0])

	# 2. Verify all 5 layers exist and strictly reside on Visual Layer 1 (planar reflection!)
	var vnodes := qi_aura_vfx.get_all_visual_nodes()
	var all_layer1 := vnodes.size() == 7
	for vn in vnodes:
		if vn.layers != WaterSystem.LAYER_ABOVE_WATER:
			all_layer1 = false
	check.call(all_layer1, "all_5_qi_layers_strictly_layer1_reflection", "nodes=%d" % vnodes.size())
	var vq := qi_aura_vfx.ground_vortex_mesh.mesh as QuadMesh
	check.call(vq != null and vq.size.is_equal_approx(Vector2(2.55, 2.55)) and absf(qi_aura_vfx.ground_vortex_mesh.position.y - 0.032) < 0.002, "ground_vortex_quad_255_y032", "size=%s y=%.3f" % [str(vq.size if vq else Vector2.ZERO), qi_aura_vfx.ground_vortex_mesh.position.y])
	var back_off := float(qi_aura_vfx.back_plume_mat.get_shader_parameter("billboard_depth_offset"))
	var front_off := float(qi_aura_vfx.front_wisp_mat.get_shader_parameter("billboard_depth_offset"))
	var front_flag := float(qi_aura_vfx.front_wisp_mat.get_shader_parameter("is_front_wisp"))
	check.call(back_off < -0.05 and front_off > 0.05 and front_flag > 0.5, "plume_front_back_depth_split", "back=%.2f front=%.2f" % [back_off, front_off])
	check.call(qi_aura_vfx.helix_mesh.mesh is ArrayMesh and (qi_aura_vfx.helix_mesh.mesh as ArrayMesh).get_surface_count() >= 1, "helix_procedural_arraymesh_built")

	# 3. Activate channeling with K: check state, 80x96 quad, foot lock, burst shockwave, screen shake & wind gust!
	player.set_pose(Vector3(1.12, 0.72, 1.32), 0, 0)
	await get_tree().physics_frame
	var base_mesh_y := player.sprite_mesh.position.y
	var wind_before := atmosphere_system.cur_effective_wind

	var k_on := player.action_toggle_qi()
	check.call(k_on and player.get_state_name() == "CHANNELING" and player.qi_aura_active, "k_enters_channeling_state", "state=%s active=%s" % [player.get_state_name(), str(player.qi_aura_active)])
	check.call(player.active_sheet == "channel" and player.get_quad_size().is_equal_approx(Vector2(1.40, 1.68)), "channel_quad_80x96", "sheet=%s quad=%s" % [player.active_sheet, str(player.get_quad_size())])
	check.call(absf(player.sprite_mesh.position.y - base_mesh_y) < 0.0005, "channel_foot_lock_zero_jump", "y=%.4f base=%.4f" % [player.sprite_mesh.position.y, base_mesh_y])
	check.call(_shake_timer > 0.15, "qi_burst_triggers_screen_shake", "shake=%.3f" % _shake_timer)
	check.call(atmosphere_system.qi_gust_impulse >= 1.0 and atmosphere_system.cur_effective_wind > wind_before + 0.6, "qi_burst_injects_wind_gust", "impulse=%.2f wind %.2f->%.2f" % [atmosphere_system.qi_gust_impulse, wind_before, atmosphere_system.cur_effective_wind])
	check.call(qi_aura_vfx.burst_progress < 0.20, "burst_shockwave_started", "bp=%.3f" % qi_aura_vfx.burst_progress)
	check.call(hud.btn_qi.text == "U 运功中", "hud_btn_qi_channeling_label", hud.btn_qi.text)

	# 4. Run 24 frames (~0.40s): verify channel animation advances, helix rotates, aura reaches full ~1.0, rim glow & light active
	var hrot0 := qi_aura_vfx.helix_root.rotation.y
	var qph0 := qi_aura_vfx.qi_phase
	var seen_frames := {}
	for _i in range(28):
		seen_frames[player.anim_frame] = true
		await get_tree().physics_frame
		await get_tree().process_frame

	check.call(seen_frames.size() >= 3, "channel_anim_cycles_frames", "frames=%s" % str(seen_frames.keys()))
	check.call(qi_aura_vfx.qi_phase > qph0 + 0.15 and qi_aura_vfx.helix_root.rotation.y > hrot0 + 0.25, "qi_phase_and_helix_rotating", "dph=%.2f drot=%.2f" % [qi_aura_vfx.qi_phase - qph0, qi_aura_vfx.helix_root.rotation.y - hrot0])
	check.call(qi_aura_vfx.aura_strength >= 0.94, "full_channel_strength_reached", "str=%.3f" % qi_aura_vfx.aura_strength)
	var rim_s := float(player.sprite_mat.get_shader_parameter("qi_glow_strength"))
	check.call(rim_s >= 0.85, "sprite_1px_rim_glow_active", "rim=%.3f" % rim_s)
	check.call(qi_aura_vfx.qi_light.visible and qi_aura_vfx.qi_light.light_energy >= 0.45 and qi_aura_vfx.qi_light.light_energy <= 1.65 and qi_aura_vfx.qi_light.position.y <= 0.45, "dynamic_qi_omnilight_low_and_controlled", "energy=%.2f y=%.2f" % [qi_aura_vfx.qi_light.light_energy, qi_aura_vfx.qi_light.position.y])
	check.call(qi_aura_vfx.rising_sparks.emitting, "rising_qi_sparks_emitting")
	check.call(qi_aura_vfx.burst_progress > 0.45, "burst_shockwave_expanding", "bp=%.3f" % qi_aura_vfx.burst_progress)

	# 5. Cycle 3 classic styles with V: 碧海青莲 -> 紫霄玄功 -> 纯阳金罡 -> 碧海青莲
	var st1 := player.action_cycle_qi_style()
	check.call(st1 == QiAuraVFX.QiStyle.VIOLET_THUNDER and hud.btn_qi_style.text == "V 紫霄玄功", "v_cycles_to_violet_thunder", hud.btn_qi_style.text)
	for _i in range(20):
		await get_tree().physics_frame
	await get_tree().process_frame
	var rim_col_v: Color = player.sprite_mat.get_shader_parameter("qi_glow_color")
	check.call(rim_col_v.r > 0.70 and rim_col_v.b > 0.80 and rim_col_v.g < 0.55, "violet_smooth_color_blend_applied", str(rim_col_v))

	var st2 := player.action_cycle_qi_style()
	check.call(st2 == QiAuraVFX.QiStyle.SOLAR_YANG and hud.btn_qi_style.text == "V 纯阳金罡", "v_cycles_to_solar_yang", hud.btn_qi_style.text)
	var st3 := player.action_cycle_qi_style()
	check.call(st3 == QiAuraVFX.QiStyle.CYAN_LOTUS and hud.btn_qi_style.text == "V 碧海青莲", "v_wraps_back_to_cyan_lotus", hud.btn_qi_style.text)

	# Switch back to Violet Thunder for guard-aura walk & purple 1.18x sword slash check!
	player.action_cycle_qi_style()

	# 6. Move while channeling -> smoothly enters WALK/RUN with refined ~72% guard aura!
	player.use_forced_input = true
	player.forced_input = Vector2(1.0, 0.0)
	player.forced_sprint = false
	for _i in range(22):
		await get_tree().physics_frame
		await get_tree().process_frame
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	check.call(player.get_state_name() == "WALK" and player.qi_aura_active and qi_aura_vfx.is_guard_mode, "move_keeps_guard_qi_aura", "state=%s guard=%s" % [player.get_state_name(), str(qi_aura_vfx.is_guard_mode)])
	check.call(qi_aura_vfx.aura_strength >= 0.68 and qi_aura_vfx.aura_strength <= 0.78, "guard_aura_settles_around_72pct", "str=%.3f" % qi_aura_vfx.aura_strength)
	check.call(hud.btn_qi.text == "U 护体中", "hud_btn_qi_guard_label", hud.btn_qi.text)

	# 7. Slash under Violet Thunder guard aura -> SwordVFX inherits purple palette + 1.18x radiance boost!
	player.action_slash()
	for _i in range(18):
		await get_tree().physics_frame
		await get_tree().process_frame
	var sp := sword_vfx.get_last_slash_palette()
	var smult := sword_vfx.get_last_slash_intensity_mult()
	var smid: Color = sp.get("mid_color", Color.BLACK)
	check.call(bool(sp.get("qi_enhanced", false)) and str(sp.get("style_id", "")) == "violet_thunder", "slash_inherits_violet_qi_style", str(sp))
	check.call(absf(smult - 1.18) < 0.005 and smid.r > 0.65 and smid.b > 0.85, "slash_boosted_118x_and_purple_tint", "mult=%.2f mid=%s" % [smult, str(smid)])
	for _i in range(26):
		await get_tree().physics_frame

	# 8. Second K press smoothly fades out over ~0.35s & exits aura cleanly
	var k_off := player.action_toggle_qi()
	check.call(k_off and not player.qi_aura_active, "second_k_starts_smooth_fadeout", "active=%s" % str(player.qi_aura_active))
	for _i in range(6):
		await get_tree().physics_frame
	var mid_str := qi_aura_vfx.aura_strength
	check.call(mid_str > 0.15 and mid_str < 0.72, "fadeout_is_smooth_not_instant", "at_0.10s_str=%.3f" % mid_str)
	for _i in range(28):
		await get_tree().physics_frame
	await get_tree().process_frame
	var rim_after := float(player.sprite_mat.get_shader_parameter("qi_glow_strength"))
	check.call(qi_aura_vfx.aura_strength <= 0.01 and rim_after <= 0.01 and not qi_aura_vfx.ground_vortex_mesh.visible, "fadeout_completes_cleanly", "str=%.3f rim=%.3f" % [qi_aura_vfx.aura_strength, rim_after])

	# 9. Sitting down (E) while Qi aura active smoothly dissolves aura over ~0.35s
	player.set_pose(Vector3(2.96, 1.40, -1.35), 2, 0)
	await get_tree().physics_frame
	player.action_toggle_qi()
	for _i in range(18):
		await get_tree().physics_frame
	var sit_ok := player.action_interact()
	check.call(sit_ok and player.get_state_name() == "SIT" and not player.qi_aura_active, "sit_dissolves_qi_aura", "state=%s active=%s" % [player.get_state_name(), str(player.qi_aura_active)])
	for _i in range(32):
		await get_tree().physics_frame
	await get_tree().process_frame
	check.call(qi_aura_vfx.aura_strength <= 0.01 and not qi_aura_vfx.qi_light.visible, "sit_qi_fadeout_complete", "str=%.3f" % qi_aura_vfx.aura_strength)

	# 10. HUD K & V buttons MOUSE_FILTER_STOP & bottom hint text check
	check.call(hud.btn_qi != null and hud.btn_qi.mouse_filter == Control.MOUSE_FILTER_STOP and hud.btn_qi_style != null and hud.btn_qi_style.mouse_filter == Control.MOUSE_FILTER_STOP, "hud_kv_buttons_mouse_filter_stop")
	check.call(hud.status_label.text.contains("U 运功") and hud.status_label.text.contains("V 功法"), "hud_bottom_hint_includes_kv")

	if failures.is_empty():
		print("[QI_VERIFY_PASS] All %d Qi Aura checks passed!" % int(stats["passed"]))
		await get_tree().process_frame
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("[QI_VERIFY_FAIL] " + f)
		print("[QI_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), int(stats["passed"])])
		await get_tree().process_frame
		get_tree().quit(1)


func _run_verify_battle() -> void:
	battle_manager.use_prototype_hero_stats = true
	await get_tree().physics_frame
	await get_tree().physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[BTL_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[BTL_FAIL] " + msg)
			failures.append(msg)

	# 1. Explore-mode wooden dummy, Layer 1 compliance, collision, prompt & HUD B button
	check.call(explore_dummy != null and explore_dummy.visible, "explore_dummy_exists_and_visible")
	var ed_mesh := explore_dummy.get_node_or_null("ExploreDummySprite") as MeshInstance3D
	check.call(ed_mesh != null and ed_mesh.layers == WaterSystem.LAYER_ABOVE_WATER, "explore_dummy_layer1_reflection")
	var col_lower := get_node_or_null("SceneCollisions/Layer1_Lower/ExploreWoodDummyCol")
	check.call(col_lower != null, "explore_dummy_collision_registered")
	check.call(hud.btn_battle != null and hud.btn_battle.mouse_filter == Control.MOUSE_FILTER_STOP, "explore_hud_battle_button_ready")

	# Walk near explore dummy -> [E] 演武切磋 prompt appears
	player.set_pose(Vector3(0.55, 0.72, 0.92), 1, 0)
	await get_tree().physics_frame
	# 跟随相机：瞬移后直接落到跟随机位，之后"进出战斗相机不变"的检查才有意义
	_snap_camera_to_preset(active_preset)
	check.call(player.is_near_explore_dummy() and hud.prompt_panel.visible and hud.prompt_label.text.contains("演武"), "explore_dummy_proximity_prompt", hud.prompt_label.text)

	# Record explore state before entering battle
	var pre_pos := player.position
	var pre_cam_pos := cam_cur_pos
	var pre_cam_target := cam_cur_target

	# 2. Enter battle -> explore hidden, battle stage/grid/HUD active
	_enter_battle_immediate(true)
	await get_tree().process_frame
	var arch_node := get_node_or_null("Architecture") as Node3D
	check.call(in_battle_mode and battle_manager.is_active and battle_manager.stage.visible, "battle_entered_stage_visible")
	check.call(arch_node != null and not arch_node.visible and not player.visible and player.controls_locked, "explore_cleanly_hidden_and_locked")
	check.call(battle_manager.hud.root.visible and battle_manager.hud.skill_slots.size() == 6, "battle_hud_visible_with_6_skill_cards")

	# 3. Shared AtmosphereSystem & WaterSystem synchronization on Cuīhú Battle Stage
	var b_floor_mat: ShaderMaterial = battle_manager.stage.swept_mats[0]
	var b_curb_mat: ShaderMaterial = battle_manager.stage.battle_world_mats[0]
	check.call(b_floor_mat != null and b_floor_mat.shader.resource_path.ends_with("world_season_pbr.gdshader"), "battle_floor_uses_world_season_pbr")
	atmosphere_system.set_season(AtmosphereSystem.Season.WINTER, true)
	var b_snow := float(b_curb_mat.get_shader_parameter("snow_amount"))
	check.call(b_snow >= 0.70 and battle_manager.hud.btn_season.text == "C 冬·踏雪", "battle_shared_winter_snow_sync", "snow=%.2f btn=%s" % [b_snow, battle_manager.hud.btn_season.text])
	atmosphere_system.set_season(AtmosphereSystem.Season.SUMMER, true)
	atmosphere_system.set_weather(AtmosphereSystem.Weather.PRECIP, true)
	var b_wet := float(b_floor_mat.get_shader_parameter("wetness"))
	check.call(b_wet >= 0.70 and battle_manager.hud.btn_weather.text == "T 江南·细雨", "battle_shared_rain_wetness_sync", "wet=%.2f" % b_wet)
	atmosphere_system.set_weather(AtmosphereSystem.Weather.CLEAR, true)
	atmosphere_system.set_dusk(true, true)
	check.call(battle_manager.hud.btn_dusk.text == "L 暮色", "battle_shared_dusk_sync", battle_manager.hud.btn_dusk.text)
	atmosphere_system.set_dusk(false, true)

	# 4. 15x11 Grid coordinates, Y=0.72 / tile Y=0.735, occupation cutout, BFS & A*
	var w_33 := BattleStage.grid_to_world(Vector2i(4, 5))
	var rt_33 := BattleStage.world_to_grid(w_33)
	check.call(rt_33 == Vector2i(4, 5) and absf(w_33.y - 0.72) < 0.001, "grid_world_roundtrip_y072", "w=%s rt=%s" % [str(w_33), str(rt_33)])
	check.call(absf(BattleGrid.TILE_Y - 0.735) < 0.001, "grid_tile_y_0735_no_zfight", "y=%.3f" % BattleGrid.TILE_Y)
	check.call(battle_manager.hero.grid_cell == Vector2i(4, 5) and battle_manager.dummies.size() == 3, "initial_hero_and_3_triangle_dummies")
	check.call(battle_manager.dummies[0].grid_cell == Vector2i(8, 5) and battle_manager.dummies[1].grid_cell == Vector2i(10, 3) and battle_manager.dummies[2].grid_cell == Vector2i(10, 7), "dummies_triangle_formation_cells")
	check.call(battle_manager.dummies[0].max_hp == 600 and battle_manager.dummies[1].max_hp == 950 and battle_manager.dummies[2].max_hp == 520, "dummies_distinct_hp_profiles")

	# Verify BFS occupation cutout: hero (4,5) move=4 reaches (7,5) but MUST carve out (8,5) occupied by dummy_green AND hero's own cell (4,5)!
	var occ := battle_manager.get_occupied_cells(battle_manager.hero)
	var reach := battle_manager.grid.compute_reachable_cells(Vector2i(4, 5), 4, occ)
	check.call(reach.has(Vector2i(7, 5)) and not reach.has(Vector2i(8, 5)) and not reach.has(Vector2i(4, 5)), "bfs_occupation_cutout_verified", "reach_count=%d" % reach.size())
	check.call(battle_manager.grid.get_tile_state(Vector2i(7, 5)) == BattleGrid.TileState.MOVE_BLUE and battle_manager.grid.get_tile_state(Vector2i(8, 5)) == BattleGrid.TileState.HIDDEN, "grid_shader_move_blue_and_cutout")

	# Verify A* path avoids occupied dummy at (8,5) when routing (7,5) -> (9,5)
	var detour := battle_manager.grid.find_astar_path(Vector2i(7, 5), Vector2i(9, 5), occ, 8)
	check.call(detour.size() == 4 and not detour.has(Vector2i(8, 5)) and detour[detour.size() - 1] == Vector2i(9, 5), "astar_detours_around_occupied_dummy", str(detour))
	battle_manager.grid.show_path_preview(Vector2i(4, 5), [Vector2i(5, 5), Vector2i(6, 5)], false)
	check.call(battle_manager.grid.get_visible_path_dot_count() >= 3, "astar_path_dots_visible", "dots=%d" % battle_manager.grid.get_visible_path_dot_count())

	# 5. Same-turn Move + Skill selection + Cancel back to Move + Qinggong free action!
	var mv_ok := battle_manager.execute_hero_move(Vector2i(7, 5), true)
	check.call(mv_ok and battle_manager.hero.grid_cell == Vector2i(7, 5) and battle_manager.has_moved_this_turn and battle_manager.phase == BattleManager.Phase.PLAYER_TURN, "move_keeps_same_turn_for_skill")

	var sel3 := battle_manager.select_skill(2) # 翠湖横扫 3x2 fan
	check.call(sel3 and battle_manager.current_aoe_cells.size() == 6 and battle_manager.grid.get_visible_tile_count(BattleGrid.TileState.AOE_CRIMSON) == 6, "skill3_sweep_6cell_crimson_aoe", "aoe=%d" % battle_manager.current_aoe_cells.size())
	battle_manager.cancel_skill_selection()
	check.call(battle_manager.selected_skill_idx == -1, "cancel_skill_returns_cleanly")

	# Skill 5 (踏雪无痕): vault behind dummy_green to (9, 5), grant 轻身 +2 move, DOES NOT end turn!
	var qg_res := battle_manager.execute_hero_skill(4, Vector2i(9, 5), Vector2i.ZERO, true)
	check.call(bool(qg_res["executed"]) and battle_manager.hero.grid_cell == Vector2i(9, 5) and battle_manager.hero.qinggong_buff_turns == 2 and battle_manager.hero.get_effective_move_range() == 6, "skill5_qinggong_vault_and_move_buff", "cell=%s move=%d" % [str(battle_manager.hero.grid_cell), battle_manager.hero.get_effective_move_range()])
	check.call(battle_manager.phase == BattleManager.Phase.PLAYER_TURN and battle_manager.skill_cooldowns[4] == 2, "skill5_does_not_end_turn_and_sets_cd")

	# 6. Directional Flanking Damage Multipliers (Front 1.00 / Side 1.15 / Back 1.30)
	var d0 := battle_manager.dummies[0] # at (8,5) facing (-1, 0)
	var est_front := battle_manager.estimate_damage(battle_manager.hero, d0, 0, Vector2i(7, 5))
	var est_side := battle_manager.estimate_damage(battle_manager.hero, d0, 0, Vector2i(8, 4))
	var est_back := battle_manager.estimate_damage(battle_manager.hero, d0, 0, Vector2i(9, 5))
	check.call(str((est_front["relation"] as Dictionary)["type"]) == "FRONT" and absf(float((est_front["relation"] as Dictionary)["mult"]) - 1.00) < 0.001, "flank_front_100pct", str(est_front))
	check.call(str((est_side["relation"] as Dictionary)["type"]) == "SIDE" and absf(float((est_side["relation"] as Dictionary)["mult"]) - 1.15) < 0.001, "flank_side_115pct", str(est_side))
	check.call(str((est_back["relation"] as Dictionary)["type"]) == "BACK" and absf(float((est_back["relation"] as Dictionary)["mult"]) - 1.30) < 0.001, "flank_back_130pct", str(est_back))
	check.call(int(est_back["damage"]) > int(est_side["damage"]) and int(est_side["damage"]) > int(est_front["damage"]), "flank_damage_strictly_ordered", "%d < %d < %d" % [int(est_front["damage"]), int(est_side["damage"]), int(est_back["damage"])])

	# Execute Skill 1 (青锋直刺) from behind (8,3) -> BACK +30% + Qi recovery (+25)!
	var qi_before_s1 := battle_manager.hero.qi
	var s1_res := battle_manager.execute_hero_skill(0, Vector2i(8, 5), Vector2i(-1, 0), true)
	check.call(bool(s1_res["executed"]) and (s1_res["hits"] as Array).size() == 1 and str((s1_res["hits"] as Array)[0]["relation"]) == "BACK" and battle_manager.hero.qi == mini(battle_manager.hero.max_qi, qi_before_s1 + 25), "skill1_backstab_hit_and_qi_gain", str(s1_res))

	# 7. Skill 6 (运功聚气): 5-layer QiAuraVFX + heal + +25% damage buff + V 3-style cycle!
	battle_manager.hero.hp = 900
	battle_manager.hero.qi = 150
	battle_manager._begin_hero_turn()
	var dmg_no_qi := int(battle_manager.estimate_damage(battle_manager.hero, d0, 0, Vector2i(7, 5))["damage"])
	var s6_res := battle_manager.execute_hero_skill(5, battle_manager.hero.grid_cell, Vector2i.ZERO, true)
	var dmg_with_qi := int(battle_manager.estimate_damage(battle_manager.hero, d0, 0, Vector2i(7, 5))["damage"])
	check.call(bool(s6_res["executed"]) and battle_manager.hero.hp == 1020 and battle_manager.hero.qi == 110 and battle_manager.hero.qi_buff_turns == 3, "skill6_qi_heal_and_buff", "hp=%d qi=%d buff=%d" % [battle_manager.hero.hp, battle_manager.hero.qi, battle_manager.hero.qi_buff_turns])
	check.call(battle_manager.hero.qi_aura_vfx.is_active and dmg_with_qi >= int(round(float(dmg_no_qi) * 1.22)), "skill6_activates_v7_aura_and_25pct_boost", "no_qi=%d with_qi=%d" % [dmg_no_qi, dmg_with_qi])
	var st_next := battle_manager.cycle_qi_style()
	check.call(st_next == QiAuraVFX.QiStyle.VIOLET_THUNDER and battle_manager.hud.btn_qi_style.text == "V 紫霄玄功", "battle_v_cycles_qi_style", battle_manager.hud.btn_qi_style.text)

	# 8. Skill 2 (游龙穿云 3-cell line) & Skill 4 (翠湖剑阵 3x3 nine-grid ult)
	battle_manager._begin_hero_turn()
	battle_manager.hero.set_grid_cell(Vector2i(6, 5), true)
	var s2_aoe := battle_manager.compute_skill_aoe_cells(1, Vector2i(6, 5), Vector2i(1, 0), Vector2i(7, 5))
	check.call(s2_aoe.size() == 3 and s2_aoe.has(Vector2i(8, 5)), "skill2_pierce_3cell_line", str(s2_aoe))
	var s2_res := battle_manager.execute_hero_skill(1, Vector2i(8, 5), Vector2i(1, 0), true)
	check.call(bool(s2_res["executed"]) and int(s2_res["total_damage"]) > 0 and battle_manager.skill_cooldowns[1] == 1, "skill2_executes_and_sets_cd", str(s2_res))

	battle_manager._begin_hero_turn()
	battle_manager.hero.qi = 300
	battle_manager.hero.set_grid_cell(Vector2i(7, 4), true)
	var ult_aoe := battle_manager.compute_skill_aoe_cells(3, Vector2i(7, 4), Vector2i(1, 0), Vector2i(9, 4))
	check.call(ult_aoe.size() == 9 and ult_aoe.has(Vector2i(8, 5)) and ult_aoe.has(Vector2i(10, 3)), "skill4_ult_3x3_hits_multiple_dummies", "cells=%d" % ult_aoe.size())
	var s4_res := battle_manager.execute_hero_skill(3, Vector2i(9, 4), Vector2i(1, 0), true)
	check.call(bool(s4_res["executed"]) and (s4_res["hits"] as Array).size() == 2 and battle_manager.skill_cooldowns[3] == 3, "skill4_ult_multihit_and_cd3", str(s4_res))

	# 9. HUD Hover Tooltip 5x5 Mini AOE, Auto/x2 Diamonds, Rest (Z), Dummy Counter Mode
	battle_manager.hud.set_tooltip_skill(3)
	check.call(battle_manager.hud.skill_panel.visible and battle_manager.hud.skill_panel.aoe_cells.size() == 9, "hud_tooltip_and_5x5_mini_aoe_diagram")
	battle_manager.toggle_auto_mode()
	battle_manager.toggle_speed_mult()
	check.call(battle_manager.auto_mode and battle_manager.speed_mult >= 1.9 and battle_manager.hud.auto_label.text == "自动" and battle_manager.hud.speed_label.text == "二倍", "hud_diamond_auto_and_x2_toggles")
	battle_manager.toggle_auto_mode()
	battle_manager.toggle_speed_mult()

	# Verify 木人反击 mode actually deals damage to hero!
	battle_manager.toggle_dummy_counter_mode()
	battle_manager.hero.set_grid_cell(Vector2i(7, 5), true)
	var hp_pre_counter := battle_manager.hero.hp
	battle_manager._execute_dummy_turn(d0, true)
	check.call(battle_manager.dummy_counter_mode and battle_manager.hero.hp < hp_pre_counter, "dummy_counter_mode_strikes_hero", "hp %d->%d" % [hp_pre_counter, battle_manager.hero.hp])
	battle_manager.toggle_dummy_counter_mode()

	# 10. Broken dummy Col 3, Victory detection & Restart reset
	for dm in battle_manager.dummies:
		dm.apply_damage(9999, true, battle_manager.hero.position)
	check.call(not d0.is_alive and d0.anim_frame == 3, "defeated_dummy_locks_broken_col3", "alive=%s frame=%d" % [str(d0.is_alive), d0.anim_frame])
	var end_ok := battle_manager._check_battle_end()
	check.call(end_ok and battle_manager.phase == BattleManager.Phase.VICTORY and battle_manager.hud.result_overlay.visible, "victory_detected_and_banner_shown")

	battle_manager.restart_battle(true)
	check.call(battle_manager.hero.hp == 1200 and battle_manager.dummies[0].is_alive and battle_manager.dummies[0].hp == 600 and not battle_manager.hud.result_overlay.visible, "restart_restores_all_units_and_ui")

	# 10b. v8.1 Real-Time Animated Impact, Cinematic Eye-Level Camera, Grid Hide, Hit-Stop, Hit-Flash, Knockback & 3.3s Ult Conservation!
	# (a) Skill 1 (青锋直刺): STRICTLY top-down (~37°), NO eye-level cut, NO ink banner, NO dimming, crisp hit_flash + knockback + hit-stop!
	battle_manager.speed_mult = 1.0
	battle_manager.hero.set_grid_cell(Vector2i(7, 5), true)
	battle_manager.hero.set_facing_dir(Vector2i(1, 0))
	battle_manager.stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
	var pre_s1_pitch := battle_manager.stage.get_current_pitch_deg()
	battle_manager.execute_hero_skill(0, Vector2i(8, 5), Vector2i(1, 0), false)
	var wait_s1 := 0
	while battle_manager.phase == BattleManager.Phase.ANIMATING and wait_s1 < 240:
		await get_tree().process_frame
		wait_s1 += 1
	check.call(not battle_manager.last_skill_used_cinematic_cam and battle_manager.last_skill_min_cam_pitch_deg >= 30.0 and pre_s1_pitch >= 32.0, "v81_basic_thrust_stays_topdown", "pre=%.1f min=%.1f" % [pre_s1_pitch, battle_manager.last_skill_min_cam_pitch_deg])
	check.call(not battle_manager.last_skill_banner_shown and battle_manager.last_skill_max_dim <= 0.01, "v81_basic_thrust_no_banner_no_dim", "banner=%s dim=%.3f" % [str(battle_manager.last_skill_banner_shown), battle_manager.last_skill_max_dim])
	check.call(battle_manager.last_skill_hitstop_count >= 1 and battle_manager.last_skill_peak_hit_flash >= 0.90, "v81_basic_thrust_hitstop_and_white_flash", "hs=%d flash=%.2f" % [battle_manager.last_skill_hitstop_count, battle_manager.last_skill_peak_hit_flash])
	check.call(battle_manager.last_skill_peak_knockback_dist >= 0.14 and battle_manager.last_skill_duration_sec >= 0.30 and battle_manager.last_skill_duration_sec <= 0.95, "v81_basic_thrust_knockback_and_snappy_dur", "kb=%.3f dur=%.2fs" % [battle_manager.last_skill_peak_knockback_dist, battle_manager.last_skill_duration_sec])
	# Let elastic knockback & hit_flash finish cleanly (~0.45s) and verify full recovery!
	for _i in range(30):
		await get_tree().process_frame
	check.call(battle_manager.dummies[0].get_hit_flash_value() <= 0.02 and battle_manager.dummies[0].get_current_knockback_offset().length() <= 0.02, "v81_hit_flash_and_knockback_recover_cleanly", "flash=%.3f kb=%.3f" % [battle_manager.dummies[0].get_hit_flash_value(), battle_manager.dummies[0].get_current_knockback_offset().length()])

	# (b) Skill 6 (心法 · 运功聚气): Eye-level drop, grid hidden, splashed-ink current Qi style name, sky pillar Layer 1, dim restores!
	battle_manager.restart_battle(true)
	battle_manager.hero_qi_style = QiAuraVFX.QiStyle.SOLAR_YANG
	battle_manager.hero.qi_aura_vfx.set_style(QiAuraVFX.QiStyle.SOLAR_YANG, true)
	battle_manager.speed_mult = 2.0
	battle_manager.execute_hero_skill(5, battle_manager.hero.grid_cell, Vector2i.ZERO, false)
	var qi_layer1_ok := true
	var qi_grid_hidden_mid := false
	var wait_s6 := 0
	while battle_manager.phase == BattleManager.Phase.ANIMATING and wait_s6 < 300:
		await get_tree().process_frame
		wait_s6 += 1
		if wait_s6 == 18:
			qi_grid_hidden_mid = battle_manager.grid.is_cinematic_hidden() and battle_manager.grid.get_visible_tile_count() == 0
		if not battle_manager.battle_cinematic_vfx.get_active_layer1_check():
			qi_layer1_ok = false
	check.call(battle_manager.last_skill_used_cinematic_cam and battle_manager.last_skill_min_cam_pitch_deg <= 11.5 and battle_manager.last_skill_min_cam_y >= 2.20 and battle_manager.last_skill_min_cam_y <= 2.70, "v81_qi_channel_eye_level_camera", "min_pitch=%.2f min_y=%.2f" % [battle_manager.last_skill_min_cam_pitch_deg, battle_manager.last_skill_min_cam_y])
	check.call(qi_grid_hidden_mid and not battle_manager.grid.is_cinematic_hidden(), "v81_qi_channel_hides_and_restores_grid", "mid_hidden=%s after_hidden=%s" % [str(qi_grid_hidden_mid), str(battle_manager.grid.is_cinematic_hidden())])
	check.call(battle_manager.hud.cast_banner.skill_name == "纯阳金罡" and qi_layer1_ok, "v81_qi_channel_style_banner_and_layer1_vfx", "banner=%s layer1=%s" % [battle_manager.hud.cast_banner.skill_name, str(qi_layer1_ok)])

	# (c) Skill 4 (绝式 · 翠湖剑阵) at x1 real-time: >=3.0s four-act, ~8.5° low eye-level, dim & restore, 3x hit-stops, exact 3-wave damage conservation!
	battle_manager.restart_battle(true)
	battle_manager.speed_mult = 1.0
	battle_manager.hero.set_grid_cell(Vector2i(7, 4), true)
	battle_manager.hero.qi = 300
	battle_manager.dummies[0].hp = 600
	battle_manager.dummies[1].hp = 950
	var hp_sum_before := battle_manager.dummies[0].hp + battle_manager.dummies[1].hp + battle_manager.dummies[2].hp
	var expected_ult_sum := 0
	for c in battle_manager.compute_skill_aoe_cells(3, Vector2i(7, 4), Vector2i(1, 0), Vector2i(9, 4)):
		var tu := battle_manager.get_unit_at_cell(c)
		if tu != null and not tu.is_player:
			expected_ult_sum += int(battle_manager.estimate_damage(battle_manager.hero, tu, 3, Vector2i(7, 4))["damage"])

	var s4_anim_res := battle_manager.execute_hero_skill(3, Vector2i(9, 4), Vector2i(1, 0), false)
	var ult_layer1_ok := true
	var ult_grid_hidden_mid := false
	var wait_s4 := 0
	while battle_manager.phase == BattleManager.Phase.ANIMATING and wait_s4 < 2400:
		await get_tree().process_frame
		wait_s4 += 1
		if wait_s4 == 24:
			ult_grid_hidden_mid = battle_manager.grid.is_cinematic_hidden() and battle_manager.grid.get_visible_tile_count() == 0
		if not battle_manager.battle_cinematic_vfx.get_active_layer1_check():
			ult_layer1_ok = false
	# Allow final dim & camera blend to settle cleanly
	for _i in range(45):
		await get_tree().process_frame
	var hp_sum_after := battle_manager.dummies[0].hp + battle_manager.dummies[1].hp + battle_manager.dummies[2].hp
	var actual_hp_lost := hp_sum_before - hp_sum_after

	check.call(bool(s4_anim_res["executed"]) and battle_manager.last_skill_duration_sec >= 3.00 and battle_manager.last_skill_duration_sec <= 5.60, "v81_ult_x1_duration_ge_3s", "exec=%s dur=%.2fs" % [str(s4_anim_res["executed"]), battle_manager.last_skill_duration_sec])
	check.call(battle_manager.last_skill_min_cam_pitch_deg <= 10.5 and battle_manager.last_skill_min_cam_y >= 2.20 and battle_manager.last_skill_min_cam_y <= 2.70 and battle_manager.stage.get_current_pitch_deg() >= 30.0, "v81_ult_eye_level_drop_and_lift_restore", "min_pitch=%.2f min_y=%.2f restored_pitch=%.1f" % [battle_manager.last_skill_min_cam_pitch_deg, battle_manager.last_skill_min_cam_y, battle_manager.stage.get_current_pitch_deg()])
	check.call(ult_grid_hidden_mid and not battle_manager.grid.is_cinematic_hidden(), "v81_ult_hides_and_restores_grid", "mid=%s after=%s" % [str(ult_grid_hidden_mid), str(battle_manager.grid.is_cinematic_hidden())])
	check.call(battle_manager.last_skill_max_dim >= 0.50 and atmosphere_system.get_cinematic_dim() <= 0.02, "v81_ult_ambient_dim_and_clean_restore", "peak_dim=%.2f after_dim=%.3f" % [battle_manager.last_skill_max_dim, atmosphere_system.get_cinematic_dim()])
	check.call(battle_manager.last_skill_hitstop_count >= 3 and battle_manager.last_skill_peak_hit_flash >= 0.95 and battle_manager.last_skill_peak_knockback_dist >= 0.24, "v81_ult_3x_hitstop_flash_and_heavy_knockback", "hs=%d flash=%.2f kb=%.3f" % [battle_manager.last_skill_hitstop_count, battle_manager.last_skill_peak_hit_flash, battle_manager.last_skill_peak_knockback_dist])
	check.call(expected_ult_sum > 0 and battle_manager.last_skill_wave_damage_sum == expected_ult_sum and actual_hp_lost == expected_ult_sum, "v81_ult_3wave_damage_strictly_conserved", "expected=%d waves=%d hp_lost=%d" % [expected_ult_sum, battle_manager.last_skill_wave_damage_sum, actual_hp_lost])
	check.call(ult_layer1_ok and battle_manager.hud.cast_banner.skill_name == "翠湖剑阵", "v81_ult_layer1_vfx_and_ink_banner", "layer1=%s banner=%s" % [str(ult_layer1_ok), battle_manager.hud.cast_banner.skill_name])

	# 10b. 任务 #3：黑风寨劫匪小队、敌方 AI、行动顺序条、半透明描边底格（见 bandit_battle_verifier.gd）
	await BanditBattleVerifier.run(battle_manager, check)

	# 11. Exit battle -> 100% restore explore visibility, player pose, camera & HUD
	_exit_battle_immediate()
	await get_tree().process_frame
	check.call(not in_battle_mode and not battle_manager.stage.visible and arch_node.visible and player.visible and not player.controls_locked, "exit_battle_restores_explore_world")
	check.call(player.position.distance_to(pre_pos) < 0.01 and cam_cur_pos.distance_to(pre_cam_pos) < 0.01 and cam_cur_target.distance_to(pre_cam_target) < 0.01, "exit_battle_restores_pose_and_camera")

	if failures.is_empty():
		print("[BATTLE_VERIFY_PASS] All %d battle system checks passed!" % int(stats["passed"]))
		await get_tree().process_frame
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("[BATTLE_VERIFY_FAIL] " + f)
		print("[BATTLE_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), int(stats["passed"])])
		await get_tree().process_frame
		get_tree().quit(1)


func _run_verify_pixel_density() -> void:
	# 等两帧让 GLB 与地形全部挂进场景树
	await get_tree().process_frame
	await get_tree().process_frame
	var report := PixelDensityAudit.collect(self)
	if dump_pixel_density_path != "":
		var f := FileAccess.open(dump_pixel_density_path, FileAccess.WRITE)
		f.store_string(PixelDensityAudit.to_json(report))
		f.close()
		print("[PIXEL_DUMP_OK] %d materials -> %s" % [report.size(), dump_pixel_density_path])
		if not verify_pixel_density_mode:
			get_tree().quit(0)
			return
	var passed := 0
	var failed := 0
	var keys := report.keys()
	keys.sort()
	for key in keys:
		var e: Dictionary = report[key]
		var ratio: float = float(e["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		var line := "%s %dx%d %.4f m/px (%.2fx)" % [key, e["w"], e["h"], e["m_per_px"], ratio]
		if ratio >= PixelDensityAudit.MIN_RATIO and ratio <= PixelDensityAudit.MAX_RATIO:
			print("[PIXEL_OK] " + line)
			passed += 1
		else:
			print("[PIXEL_FAIL] " + line)
			failed += 1
	# 采样规则：所有场景像素贴图必须是 Nearest（不带 mipmap），着色器里的贴图采样器也不许 filter_linear
	var filter_bad := _count_linear_filtered_world_mats(self)
	if filter_bad == 0:
		print("[PIXEL_OK] all scene materials (Standard + Shader) use nearest filtering")
		passed += 1
	else:
		print("[PIXEL_FAIL] %d scene materials use linear filtering" % filter_bad)
		failed += 1
	if report.size() < 20:
		print("[PIXEL_FAIL] only %d textured materials found, scene not built?" % report.size())
		failed += 1
	if failed == 0:
		print("[PIXEL_VERIFY_PASS] All %d pixel density checks passed!" % passed)
		get_tree().quit(0)
	else:
		print("[PIXEL_VERIFY_FAIL] %d failed, %d passed" % [failed, passed])
		get_tree().quit(1)


func _count_linear_filtered_world_mats(n: Node) -> int:
	var bad := 0
	if n is MeshInstance3D and n != player.sprite_mesh:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var m := mi.get_active_material(s)
				if m is StandardMaterial3D:
					var sm := m as StandardMaterial3D
					if sm.albedo_texture != null and sm.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
						print("[PIXEL_FAIL] non-nearest filter: %s" % sm.resource_name)
						bad += 1
				elif m is ShaderMaterial:
					var sh := (m as ShaderMaterial).shader
					if sh != null and _shader_has_linear_texture(sh.code):
						print("[PIXEL_FAIL] shader samples a pixel texture with filter_linear: %s" % sh.resource_path)
						bad += 1
	for c in n.get_children():
		bad += _count_linear_filtered_world_mats(c)
	return bad


## 着色器里像素贴图采样器（*_tex / *_albedo / *_normal）不许线性过滤；
## 屏幕/反射这类渲染目标（hint_screen_texture、reflection_tex）本来就该线性，不算
func _shader_has_linear_texture(code: String) -> bool:
	for line in code.split("\n"):
		var l := line.strip_edges()
		if not l.begins_with("uniform sampler2D") or not l.contains("filter_linear"):
			continue
		if l.contains("hint_screen_texture") or l.contains("reflection_tex"):
			continue
		return true
	return false
## 侠客精灵在当前相机下的屏幕高度（像素），用精灵 quad 的上下边投影
func _player_screen_height(cam_pos: Vector3, cam_target: Vector3, fov: float) -> float:
	var probe := Camera3D.new()
	add_child(probe)
	probe.keep_aspect = camera.keep_aspect
	probe.fov = fov
	probe.position = cam_pos
	probe.look_at(cam_target, Vector3.UP)
	var foot := player.global_position
	var head := foot + Vector3(0.0, PlayerController.CELL_H * PlayerController.PIXEL_SIZE * 0.5, 0.0)
	var h := absf(probe.unproject_position(foot).y - probe.unproject_position(head).y)
	probe.queue_free()
	return h


func _run_verify_camera() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var passed := 0
	var failed := 0
	var checks: Array = []

	# 1. 默认机位是跟随侠客，景深默认开启
	checks.append(["default preset is follow camera", active_preset == 0 and bool(presets[0].get("follow", false))])
	var attrs := camera.attributes as CameraAttributesPractical
	checks.append(["DoF enabled by default (far+near)", dof_enabled and attrs != null and attrs.dof_blur_far_enabled and attrs.dof_blur_near_enabled])
	checks.append(["default DoF is light (amount <=0.12, far margin >=10m)", attrs != null and attrs.dof_blur_amount > 0.05 and attrs.dof_blur_amount <= 0.12
		and attrs.dof_blur_far_distance - _dof_focus_distance() >= 10.0])

	# 2. 侠客占画面高 11%~12.5%（3A 试玩后 Kai 选定的 C 档；任务 #2 是 19%，显得地方小）
	var legacy_h := _player_screen_height(LEGACY_MAIN_POS, LEGACY_MAIN_TARGET, LEGACY_MAIN_FOV)
	var pose0 := get_preset_pose(0)
	var new_h := _player_screen_height(pose0["pos"], pose0["target"], pose0["fov"])
	var ratio := new_h / maxf(legacy_h, 0.001)
	print("[CAM_INFO] sprite height legacy %.1fpx -> follow %.1fpx (%.2fx)" % [legacy_h, new_h, ratio])
	var hero_share := _screen_span_720p(player.position, HERO_BODY_HEIGHT, pose0["pos"], pose0["target"], pose0["fov"]) / 720.0
	print("[CAM_INFO] hero body takes %.1f%% of screen height" % (hero_share * 100.0))
	checks.append(["hero takes 11%%~12.5%% of screen height (%.1f%%)" % (hero_share * 100.0), hero_share >= 0.11 and hero_share <= 0.125])
	var pose1 := get_preset_pose(1)
	var ratio1 := _player_screen_height(pose1["pos"], pose1["target"], pose1["fov"]) / maxf(legacy_h, 0.001)
	checks.append(["close-up preset larger than default (%.2fx)" % ratio1, ratio1 > ratio])

	# 3. 俯角 19° 左右，正对不偏
	var new_pitch := rad_to_deg(asin(((pose0["pos"] as Vector3) - (pose0["target"] as Vector3)).normalized().y))
	print("[CAM_INFO] follow pitch %.1f deg" % new_pitch)
	checks.append(["follow camera pitch in [18, 20] deg", new_pitch >= 18.0 and new_pitch <= 20.0])
	checks.append(["follow camera faces straight north", absf((pose0["pos"] as Vector3).x - (pose0["target"] as Vector3).x) < 0.01])
	_snap_camera_to_preset(0)
	checks.append(["fog thinned for the longer camera distance", is_equal_approx(atmosphere_system.fog_distance_scale, FOG_TUNED_DIST / float(presets[0]["dist"]))])

	# 4. 景深焦点带包住侠客
	_update_dof_focus()
	var focus := _dof_focus_distance()
	checks.append(["swordsman inside DoF focus band", attrs.dof_blur_near_distance < focus and focus < attrs.dof_blur_far_distance])

	# 5. 跟随：侠客走 3 米后相机跟上
	var start := player.position
	player.set_pose(start + Vector3(-3.0, 0.0, 0.5), 2, 0)
	await get_tree().create_timer(2.5).timeout
	var expect := get_preset_pose(0)
	var err := cam_cur_pos.distance_to(expect["pos"])
	checks.append(["camera follows swordsman (err %.2fm)" % err, err < 0.25])
	checks.append(["camera looks at swordsman", cam_cur_target.distance_to(expect["target"]) < 0.25])
	player.set_pose(start, 2, 0)

	# 6. 固定风景机位推近
	checks.append(["bridge preset pushed in >=1.15x", (presets[2]["pos"] as Vector3).distance_to(presets[2]["target"]) * 1.15 <= Vector3(-4.20, 4.85, 11.60).distance_to(Vector3(-3.30, 1.75, -0.60)) + 0.05])
	checks.append(["pier preset pushed in >=1.1x", (presets[3]["pos"] as Vector3).distance_to(presets[3]["target"]) * 1.1 <= Vector3(6.20, 4.55, 12.60).distance_to(Vector3(4.35, 1.25, 2.30)) + 0.05])
	checks.append(["panorama preset kept on key 5", presets.size() == 5 and (presets[4]["pos"] as Vector3).is_equal_approx(LEGACY_MAIN_POS)])

	# 6b. 全景机位：近处清晰带不比原来窄（前景栈桥、小舟、灯笼约在 17~20 m，不能被近景模糊吃掉）
	_on_preset_selected(4)
	_snap_camera_to_preset(4)
	_update_dof_focus()
	checks.append(["panorama keeps foreground sharp (near blur starts <= 15.5m, was 15.0)", attrs.dof_blur_near_distance <= 15.5 and attrs.dof_blur_amount <= 0.16])
	_on_preset_selected(0)
	_snap_camera_to_preset(0)

	# 7. F 键开关景深
	_on_dof_toggled()
	var off_ok := not attrs.dof_blur_far_enabled and not attrs.dof_blur_near_enabled
	_on_dof_toggled()
	checks.append(["F toggles DoF off and back on", off_ok and attrs.dof_blur_far_enabled and attrs.dof_blur_near_enabled])

	# 8. 战斗默认机位、缩放区间、移轴景深与电影切镜落差（任务 #6）
	_on_preset_selected(0)
	_enter_battle_immediate(true)
	for _i in range(4):
		await get_tree().process_frame
	var bstage := battle_manager.stage
	bstage.reset_camera()
	bstage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
	var b_pose_def := bstage.get_tactical_camera_pose_at(0.50)
	var b_dist_def := bstage.get_camera_distance()
	var b_pitch_def := bstage.get_current_pitch_deg()
	var b_hero_world := BattleStage.grid_to_world(BattleManager.HERO_START_CELL)
	var b_old_pos := Vector3(0.0, 0.72, -0.22) + Vector3(-0.35, sin(deg_to_rad(37.0)) * 17.75, cos(deg_to_rad(37.0)) * 17.75)
	var b_old_quad_h := _screen_span_720p(b_hero_world, BattleUnit.CELL_H * BattleUnit.PIXEL_SIZE, b_old_pos, Vector3(0.0, 0.72, -0.22), 27.65)
	var b_new_quad_h := _screen_span_720p(b_hero_world, BattleUnit.CELL_H * BattleUnit.PIXEL_SIZE, b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"]))
	var b_zoom_ratio := b_new_quad_h / maxf(b_old_quad_h, 0.001)
	print("[CAM_INFO] battle hero quad 720p legacy %.1fpx -> default %.1fpx (%.2fx) | dist %.2fm pitch %.1f° fov %.1f°" % [b_old_quad_h, b_new_quad_h, b_zoom_ratio, b_dist_def, b_pitch_def, float(b_pose_def["fov"])])
	var b_hero_share := _screen_span_720p(b_hero_world, HERO_BODY_HEIGHT, b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"])) / 720.0
	checks.append(["battle hero takes 9%%~10.5%% of screen height (%.1f%%, dist %.2fm)" % [b_hero_share * 100.0, b_dist_def],
		is_equal_approx(bstage.cam_zoom_t, 0.50) and b_hero_share >= 0.09 and b_hero_share <= 0.105])
	checks.append(["battle default pitch in [32°, 35.5°] (%.1f°)" % b_pitch_def, b_pitch_def >= 32.0 and b_pitch_def <= 35.5])

	# 8b. 核心交锋区入镜且不撞右上角按钮 / 底部技能卡
	var core_corners := [
		BattleStage.grid_to_world(Vector2i(3, 3)),
		BattleStage.grid_to_world(Vector2i(10, 3)),
		BattleStage.grid_to_world(Vector2i(3, 7)),
		BattleStage.grid_to_world(Vector2i(10, 7)),
	]
	var core_in_frame := true
	for cp in core_corners:
		var sp := _project_720p(cp, b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"]))
		if sp.x < 40.0 or sp.x > 1240.0 or sp.y < 90.0 or sp.y > 580.0:
			core_in_frame = false
	var d1_bar_y := _project_720p(BattleStage.grid_to_world(Vector2i(10, 3)) + Vector3(0.0, 1.65, 0.0), b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"])).y
	var d2_foot_y := _project_720p(BattleStage.grid_to_world(Vector2i(10, 7)), b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"])).y
	checks.append(["battle core combat zone unclipped & HUD clear (d1Bar=%.0f d2Foot=%.0f)" % [d1_bar_y, d2_foot_y], core_in_frame and d1_bar_y >= 102.0 and d2_foot_y <= 565.0])

	# 8b2. 顶部行动顺序条净空：第 0 行所有单位血条与飘字初始顶边均不进入顺序条矩形
	var bar_node: TurnOrderBar = battle_manager.hud.turn_order_bar
	var bar_rect := bar_node.get_global_rect() if bar_node != null else Rect2(392.0, 82.0, 496.0, 80.0)
	var bar_x0 := bar_rect.position.x
	var bar_x1 := bar_rect.end.x
	var bar_bottom := bar_rect.end.y
	var r0_min_hp_y := 9999.0
	var r0_min_flt_y := 9999.0
	for col in range(BattleStage.COLS):
		var hp_head := BattleStage.grid_to_world(Vector2i(col, 0)) + Vector3(0.0, 1.48, 0.0)
		var sp_head := _project_720p(hp_head, b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"]))
		if sp_head.x >= bar_x0 and sp_head.x <= bar_x1:
			# BattleOverheadLayer: backing box starts at sp.y - 19.5; tier-0 floating text spawn top ~ sp.y - 41
			r0_min_hp_y = minf(r0_min_hp_y, sp_head.y - 19.5)
			r0_min_flt_y = minf(r0_min_flt_y, sp_head.y - 41.0)
	checks.append(["battle row 0 HP bar & floating text clear of TurnOrderBar (hp=%.1f flt=%.1f >= %.1f)" % [r0_min_hp_y, r0_min_flt_y, bar_bottom],
		r0_min_hp_y >= bar_bottom and r0_min_flt_y >= bar_bottom])

	# 8b3. 默认机位所有列（含最宽的最南一行）全部入镜不裁切
	var min_col_x := 9999.0
	var max_col_x := -9999.0
	for row in range(BattleStage.ROWS):
		var pl := _project_720p(BattleStage.grid_to_world(Vector2i(0, row)), b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"]))
		var pr := _project_720p(BattleStage.grid_to_world(Vector2i(BattleStage.COLS - 1, row)), b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"]))
		min_col_x = minf(min_col_x, pl.x)
		max_col_x = maxf(max_col_x, pr.x)
	checks.append(["battle default camera frames all %d cols (x=[%.1f, %.1f])" % [BattleStage.COLS, min_col_x, max_col_x], min_col_x >= 10.0 and max_col_x <= 1270.0])
	# 最南一行站的人，脚不能被底部武学栏盖住
	var south_foot_y := _project_720p(BattleStage.grid_to_world(Vector2i(BattleStage.COLS / 2, BattleStage.ROWS - 1)), b_pose_def["pos"], b_pose_def["target"], float(b_pose_def["fov"])).y
	var skill_top := (battle_manager.hud.root.find_child("SkillCardsBar", true, false) as Control).offset_top + 720.0 # 贴底锚定；无头模式的窗口不是 720p，不能读全局矩形
	checks.append(["battle south row clear of skill bar (foot=%.0f <= %.0f)" % [south_foot_y, skill_top], south_foot_y <= skill_top])

	var info_right := (battle_manager.hud.root.find_child("BattleTopLeftInfo", true, false) as Control).get_global_rect().end.x
	checks.append(["battle title panel clear of TurnOrderBar (%.0f <= %.0f)" % [info_right, bar_x0], info_right <= bar_x0 - 12.0])

	# 8c. 滚轮缩放区间：zt=0.0 特写 & zt=1.0 整个盘面俯瞰
	var b_pose_close := bstage.get_tactical_camera_pose_at(0.0)
	var b_pose_wide := bstage.get_tactical_camera_pose_at(1.0)
	var b_close_h := _screen_span_720p(b_hero_world, BattleUnit.CELL_H * BattleUnit.PIXEL_SIZE, b_pose_close["pos"], b_pose_close["target"], float(b_pose_close["fov"]))
	var b_wide_dist := (b_pose_wide["pos"] as Vector3).distance_to(b_pose_wide["target"])
	var last := Vector2i(BattleStage.COLS - 1, BattleStage.ROWS - 1)
	var full_corners := [
		BattleStage.grid_to_world(Vector2i(0, 0)),
		BattleStage.grid_to_world(Vector2i(last.x, 0)),
		BattleStage.grid_to_world(Vector2i(0, last.y)),
		BattleStage.grid_to_world(last),
	]
	var full_in_frame := true
	for fc in full_corners:
		var sp := _project_720p(fc, b_pose_wide["pos"], b_pose_wide["target"], float(b_pose_wide["fov"]))
		if sp.x < 10.0 or sp.x > 1270.0 or sp.y < 10.0 or sp.y > 700.0:
			full_in_frame = false
	checks.append(["battle zoom range close-up (%.0fpx) & full board overview (dist=%.1fm)" % [b_close_h, b_wide_dist],
		b_close_h > b_new_quad_h * 1.25 and b_wide_dist >= 20.5 and full_in_frame])

	# 8d. 战术景深强度与带宽（聚焦棋盘，远景移轴虚化；全盘自动放宽）
	var b_tac_amt := attrs.dof_blur_amount
	var b_tac_far_gap := attrs.dof_blur_far_distance - b_dist_def
	bstage.cam_zoom_t = 1.0
	bstage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
	var b_wide_amt := attrs.dof_blur_amount
	var b_wide_far_gap := attrs.dof_blur_far_distance - bstage.get_camera_distance()
	bstage.cam_zoom_t = 0.50
	bstage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
	checks.append(["battle tactical tilt-shift DoF (def amt=%.2f gap=%.1fm, wide amt=%.2f gap=%.1fm)" % [b_tac_amt, b_tac_far_gap, b_wide_amt, b_wide_far_gap],
		attrs.dof_blur_far_enabled and attrs.dof_blur_near_enabled and b_tac_amt >= 0.14 and b_tac_amt < 0.20 and b_tac_far_gap <= 6.0 and b_wide_amt <= 0.10 and b_wide_far_gap >= 9.0])

	# 8e. 电影平视切镜保持 >=22° 强烈俯角落差与更浅景深
	bstage.enter_cinematic_camera(Vector3(0.5, 0.72, 0.20), 8.5, 9.7, 32.5, 0.35, -0.15, 1.08, 0.23, true)
	bstage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
	var b_cin_pitch := bstage.get_current_pitch_deg()
	var b_cin_amt := attrs.dof_blur_amount
	bstage.exit_cinematic_camera(0.1, true)
	bstage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
	checks.append(["battle cinematic cut drop >=22° (%.1f° -> %.1f°) & deeper DoF (%.2f)" % [b_pitch_def, b_cin_pitch, b_cin_amt],
		(b_pitch_def - b_cin_pitch) >= 22.0 and b_cin_amt > b_tac_amt and b_cin_amt >= 0.21])

	# 9. 进出战斗后回到跟随机位
	_exit_battle_immediate()
	await get_tree().create_timer(2.5).timeout
	checks.append(["after battle exit camera returns to follow pose", cam_cur_pos.distance_to(get_preset_pose(0)["pos"]) < 0.3])

	for c in checks:
		if c[1]:
			print("[CAM_OK] " + str(c[0]))
			passed += 1
		else:
			print("[CAM_FAIL] " + str(c[0]))
			failed += 1
	if failed == 0:
		print("[CAM_VERIFY_PASS] All %d camera checks passed!" % passed)
		get_tree().quit(0)
	else:
		print("[CAM_VERIFY_FAIL] %d failed, %d passed" % [failed, passed])
		get_tree().quit(1)


func _project_720p(world_pt: Vector3, cam_pos: Vector3, cam_target: Vector3, fov_deg: float) -> Vector2:
	var fwd := (cam_target - cam_pos).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd)
	var rel := world_pt - cam_pos
	var cz := maxf(rel.dot(fwd), 0.001)
	var cx := rel.dot(right)
	var cy := rel.dot(up)
	var ty := tan(deg_to_rad(fov_deg) * 0.5)
	var tx := ty * (1280.0 / 720.0)
	return Vector2((cx / (cz * tx) * 0.5 + 0.5) * 1280.0, (0.5 - cy / (cz * ty) * 0.5) * 720.0)


func _screen_span_720p(foot_world: Vector3, world_height: float, cam_pos: Vector3, cam_target: Vector3, fov_deg: float) -> float:
	var p0 := _project_720p(foot_world, cam_pos, cam_target, fov_deg)
	var p1 := _project_720p(foot_world + Vector3(0.0, world_height, 0.0), cam_pos, cam_target, fov_deg)
	return absf(p0.y - p1.y)


func _run_verify_audio() -> void:
	await AudioVerify.run(audio_manager, get_tree())


func _on_primary_vein_changed(vein_id: String, _art_id: String) -> void:
	if qi_aura_vfx != null:
		qi_aura_vfx.apply_vein_preset(vein_id, not player.qi_aura_active)
		if player != null:
			player.qi_style_index = qi_aura_vfx.style_index
	_sync_qi_hud()


func _run_verify_dialogue_world() -> void:
	await DialogueWorldVerify.run(self)


func _run_verify_luoyang() -> void:
	await LuoyangVerify.run(self)


func _run_verify_luoyang_interiors() -> void:
	await LuoyangInteriorsVerify.run(self)


func _run_verify_wudang() -> void:
	await WudangVerify.run(self)


func _run_verify_npc_sprites() -> void:
	await NpcSpritesVerify.run(self)


func _run_verify_portraits() -> void:
	await PortraitsVerify.run(self)


func _run_verify_meridian() -> void:
	await MeridianVerify.run(self)


func _run_verify_sect_loop() -> void:
	await SectLoopVerify.run(self)


func _run_verify_sect_panel() -> void:
	await SectPanelVerify.run(self)


func _run_verify_wudang_sect() -> void:
	await WudangSectVerify.run(self)


func _run_verify_wudang_enemy_sprites() -> void:
	await WudangEnemySpritesVerify.run(self)


func _run_verify_citizen_sprites() -> void:
	await CitizenSpritesVerify.run(self)


func _run_verify_battle_stages() -> void:
	await BattleStagesVerify.run(self)


func _run_verify_save() -> void:
	await SaveVerify.run(self)


func _run_verify_foliage_lib() -> void:
	await FoliageLibVerify.run(self)


func _run_verify_wudang_gate() -> void:
	await WudangGateVerify.run(self)


func _run_verify_wudang_back() -> void:
	await WudangBackVerify.run(self)


func _run_verify_wild_beasts() -> void:
	await WildBeastsVerify.run(self)


func _run_verify_village() -> void:
	await VillageVerify.run(self)


func _run_verify_wudang_wild() -> void:
	await WudangWildVerify.run(self)


func _run_verify_wudang_alchemy() -> void:
	await WudangAlchemyVerify.run(self)


func _run_verify_wudang_rooms() -> void:
	await WudangRoomsVerify.run(self)


func _run_verify_mountain_kit() -> void:
	await MountainKitVerify.run(self)


func _run_capture_mountain_kit() -> void:
	await MountainKitVerify.capture(self, capture_out_path, mountain_kit_view)


func _run_dump_foliage_density() -> void:
	await FoliageLibVerify.dump_density(self, dump_foliage_density_path)


func _run_capture_foliage_lib() -> void:
	await FoliageLibVerify.capture_showcase(self, capture_out_path, foliage_capture_view)


func _run_verify_scene_signs() -> void:
	await SceneSignsVerify.run(self)
