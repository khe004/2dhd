class_name PlayerController
extends CharacterBody3D

signal prompt_changed(show: bool, text: String)
signal qi_burst_triggered(world_pos: Vector3, style_idx: int)
signal qi_state_changed(active: bool, channeling: bool, style_idx: int)
signal battle_interact_requested()

enum State {
	IDLE,
	WALK,
	RUN,
	SIT,
	DRAWING,
	SWORD_IDLE,
	SHEATHING,
	SKILL_SLASH,
	CHANNELING,
}

const CELL_W_STD := 64.0
const CELL_W_RUN := 96.0
const CELL_W_CHANNEL := 80.0
const CELL_W_COMBAT := 128.0
const CELL_W_SWORD := 160.0 # 刺出去那一帧连剑有 93 像素宽，128 放不下
const SWORD_COLS := 6
const CELL_H := 96.0
# Feet bottom anchored at y=92 (bottom edge 93px, 45px below cell center 48px)
const FEET_OFFSET_PX := 45.0
# 74 opaque character pixels * 0.0175 m/px = 1.295 m tall
const PIXEL_SIZE := 0.0175
const UPPER_LAYER_Y_THRESHOLD := 1.06

# 走路表第 0 列是站姿，后面 12 列是一轮步子；跑步表 12 列就是一轮（任务 #98，assets_build/98_hero_gait）
const GAIT_FRAMES := 12
const WALK_COLS := GAIT_FRAMES + 1
const RUN_COLS := GAIT_FRAMES
const WALK_FPS := 15.0
const RUN_FPS := 22.0
const CHANNEL_FPS := 7.0
const SLASH_FRAME_DUR := [0.065, 0.070, 0.135, 0.115] # Col 0 -> 1 -> 2(burst) -> 3(follow-through)
const DRAW_DURATION := 0.12
const SHEATH_DURATION := 0.14
const AUTO_SHEATH_TIME := 5.5
const INTERACT_RADIUS := 0.92
const DUMMY_INTERACT_RADIUS := 1.02

# Leisurely slow tea-drinking phase timings (seconds)
enum TeaPhase {
	REST,   # Col 0: serene seated view-gazing
	LIFT,   # Col 1: gently raising celadon teacup
	SIP,    # Col 2: eyes closed sipping tea (delicate steam rises)
	LOWER,  # Col 3: setting teacup down & savoring
}
const TEA_INITIAL_REST := 1.4
const TEA_REST_MIN := 4.2
const TEA_REST_MAX := 6.5
const TEA_LIFT_DUR := 0.55
const TEA_SIP_DUR := 0.95
const TEA_LOWER_DUR := 0.60

# Exact seat definitions matching teahouse.glb (floor Y=1.40, stool height 0.36 -> seat top Y=1.76)
# Seated hips pixel sits 12px above y=92 -> 0.21m above boot bottom, so stool player Y = 1.76 - 0.21 = 1.55
const SEAT_SPOTS := [
	{
		"id": "stool_left",
		"label": "落座饮茶",
		"pos": Vector3(3.50, 1.40, -1.35),
		"sit_pos": Vector3(3.50, 1.55, -1.26),
		"sit_row": 0, # Row 0: facing right sipping tea
		"facing_after": 2,
		"stand_fallback": Vector3(2.96, 1.40, -1.35),
		"require_upper": true,
	},
	{
		"id": "stool_right",
		"label": "落座饮茶",
		"pos": Vector3(4.90, 1.40, -1.35),
		"sit_pos": Vector3(4.90, 1.55, -1.26),
		"sit_row": 1, # Row 1: facing left sipping tea
		"facing_after": 1,
		"stand_fallback": Vector3(5.46, 1.40, -1.35),
		"require_upper": true,
	},
	{
		"id": "pier_edge",
		"label": "临水品茶",
		"pos": Vector3(5.42, 0.72, 4.95),
		"sit_pos": Vector3(5.42, 0.72, 4.95),
		"sit_row": 2, # Row 2: facing front sipping tea
		"facing_after": 0,
		"stand_fallback": Vector3(5.32, 0.72, 4.46),
		"require_upper": false,
	},
]

@export var move_speed: float = 2.6
@export var run_speed: float = 4.6
@export var normal_depth: float = 1.05
@export var roughness_val: float = 0.85
@export var specular_val: float = 0.12
@export var invert_normal_y: bool = false

var sprite_mesh: MeshInstance3D
var sprite_mat: ShaderMaterial
var dust_particles: CPUParticles3D
var tea_steam_particles: CPUParticles3D
var sword_vfx: SwordVFX
var qi_aura_vfx: QiAuraVFX
var swift_step: SwiftStep # 疾行，main.gd 接上

# Preloaded sprite sheets & OpenGL tangent normal maps
var _tex_walk: Texture2D
var _norm_walk: Texture2D
var _tex_run: Texture2D
var _norm_run: Texture2D
var _tex_combat: Texture2D
var _norm_combat: Texture2D
var _tex_sit: Texture2D
var _norm_sit: Texture2D
var _tex_channel: Texture2D
var _norm_channel: Texture2D

var state: State = State.IDLE
var active_sheet: String = "walk"
var anim_timer: float = 0.0
var anim_frame: int = 0
var facing_row: int = 0 # 0=down, 1=left, 2=right, 3=up
var is_moving: bool = false
var qi_aura_active: bool = false
var qi_style_index: int = QiAuraVFX.QiStyle.CYAN_LOTUS
## 背着药箱（翠湖开场）：换一张走路图，也跑不起来
var carrying: bool = false:
	set(v):
		if v != carrying:
			carrying = v
			_apply_sheet(active_sheet, true)

# Action timers & combo state
var state_timer: float = 0.0
var sword_idle_timer: float = 0.0
var _still_sec: float = 0.0 # 站着不动多久了，呼吸用
var slash_stage: int = 0
var slash_vfx_fired: bool = false
var slash_combo_queued: bool = false
var combo_index: int = 0

# Sitting & slow tea-drinking state
var active_seat: Dictionary = {}
var safe_stand_pos: Vector3 = Vector3.ZERO
var tea_phase: TeaPhase = TeaPhase.REST
var tea_phase_timer: float = 0.0
var tea_rest_target: float = TEA_INITIAL_REST
var _tea_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_prompt_visible: bool = false
var npc_in_talk_range: Callable # () -> bool，对话系统接上
var _last_prompt_text: String = ""

# Automated verification input hooks (execute inside real _physics_process)
var use_forced_input: bool = false
var forced_input: Vector2 = Vector2.ZERO
var forced_sprint: bool = false
# Locked during v8 tactical battle mode or dialogue / full-screen pages so explore input & physics remain paused cleanly
var demo_controls: bool = false # 运功、换斗气是演示功能，--demo-controls 才响应按键（#47）
var controls_locked: bool = false
# Optional cross-region walkable height callback (set by WorldRouter when leaving T01; empty = default T01)
var walkable_height_provider: Callable = Callable()
# Native T01 seats & wooden dummy only apply inside T01
var t01_native_interacts_enabled: bool = true


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	collision_layer = 4

	_tex_walk = TextureLoader.load_tex("swordsman_sheet.png")
	_norm_walk = TextureLoader.load_tex("swordsman_normal.png")
	_tex_run = TextureLoader.load_tex("swordsman_run_sheet.png")
	_norm_run = TextureLoader.load_tex("swordsman_run_normal.png")
	_tex_combat = TextureLoader.load_tex("swordsman_combat_sheet.png")
	_norm_combat = TextureLoader.load_tex("swordsman_combat_normal.png")
	_tex_sit = TextureLoader.load_tex("swordsman_sit_sheet.png")
	_norm_sit = TextureLoader.load_tex("swordsman_sit_normal.png")
	_tex_channel = TextureLoader.load_tex("swordsman_channel_sheet.png")
	_norm_channel = TextureLoader.load_tex("swordsman_channel_normal.png")

	sprite_mesh = get_node_or_null("SpriteMesh") as MeshInstance3D
	if sprite_mesh != null:
		sprite_mesh.layers = WaterSystem.LAYER_ABOVE_WATER
		var quad := sprite_mesh.mesh as QuadMesh
		if quad != null:
			quad.size = Vector2(CELL_W_STD * PIXEL_SIZE, CELL_H * PIXEL_SIZE)
		sprite_mesh.position = Vector3(0.0, FEET_OFFSET_PX * PIXEL_SIZE, 0.0)
		sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

		sprite_mat = sprite_mesh.get_surface_override_material(0) as ShaderMaterial
		if sprite_mat == null:
			sprite_mat = sprite_mesh.material_override as ShaderMaterial
		if sprite_mat != null:
			sprite_mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
			sprite_mat.set_shader_parameter("normal_depth", normal_depth)
			sprite_mat.set_shader_parameter("roughness_val", roughness_val)
			sprite_mat.set_shader_parameter("specular_val", specular_val)
			sprite_mat.set_shader_parameter("invert_normal_y", invert_normal_y)
			SpriteBreath.enable(sprite_mat)
			_apply_sheet("walk", true)
			_apply_frame()

	_tea_rng.randomize()
	_build_dust_particles()
	_build_tea_steam_particles()

	# Snap initial Y to walkable surface
	var h := sample_walkable_height(Vector2(position.x, position.z), on_teahouse_floor(position))
	if h > -900.0:
		position.y = h
	_sync_collision_mask()
	_refresh_prompt()


func _make_pixel_puff_texture(size_px: int, alpha_grid: Array) -> ImageTexture:
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	for y in range(size_px):
		for x in range(size_px):
			var a: float = float(alpha_grid[y * size_px + x])
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _build_dust_particles() -> void:
	# Restrained, low-saturation warm-gray pixel ground dust (no bright golden bubbles)
	dust_particles = CPUParticles3D.new()
	dust_particles.name = "RunDustParticles"
	dust_particles.amount = 14
	dust_particles.lifetime = 0.42
	dust_particles.one_shot = false
	dust_particles.local_coords = false
	dust_particles.emitting = false
	dust_particles.position = Vector3(0.0, 0.05, 0.0)
	dust_particles.layers = WaterSystem.LAYER_ABOVE_WATER

	var quad := QuadMesh.new()
	quad.size = Vector2(0.105, 0.105)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = _make_pixel_puff_texture(4, [
		0.00, 0.60, 0.60, 0.00,
		0.60, 1.00, 1.00, 0.60,
		0.60, 1.00, 1.00, 0.60,
		0.00, 0.55, 0.55, 0.00,
	])
	mat.albedo_color = Color(0.84, 0.82, 0.78, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	dust_particles.mesh = quad

	dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust_particles.emission_box_extents = Vector3(0.11, 0.02, 0.11)
	dust_particles.direction = Vector3(0.0, 0.35, 0.0)
	dust_particles.spread = 38.0
	dust_particles.initial_velocity_min = 0.24
	dust_particles.initial_velocity_max = 0.56
	dust_particles.gravity = Vector3(0.0, -0.15, 0.0)
	dust_particles.scale_amount_min = 0.72
	dust_particles.scale_amount_max = 1.15

	var grad := Gradient.new()
	grad.set_color(0, Color(0.74, 0.72, 0.67, 0.62))
	grad.add_point(0.55, Color(0.66, 0.64, 0.60, 0.32))
	grad.set_color(1, Color(0.60, 0.58, 0.54, 0.0))
	dust_particles.color_ramp = grad

	add_child(dust_particles)


func _build_tea_steam_particles() -> void:
	# Ultra-delicate, sparse cool-white pixel wisps drifting gently away from the teacup lip (Layer 1)
	tea_steam_particles = CPUParticles3D.new()
	tea_steam_particles.name = "TeaSteamParticles"
	tea_steam_particles.amount = 6
	tea_steam_particles.lifetime = 1.75
	tea_steam_particles.one_shot = false
	tea_steam_particles.local_coords = false
	tea_steam_particles.emitting = false
	tea_steam_particles.position = Vector3(0.20, 0.72, 0.12)
	tea_steam_particles.layers = WaterSystem.LAYER_ABOVE_WATER

	var quad := QuadMesh.new()
	quad.size = Vector2(0.065, 0.065)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = _make_pixel_puff_texture(4, [
		0.00, 0.45, 0.45, 0.00,
		0.45, 0.90, 0.90, 0.45,
		0.45, 0.90, 0.90, 0.45,
		0.00, 0.35, 0.35, 0.00,
	])
	mat.albedo_color = Color(0.97, 0.99, 0.98, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	tea_steam_particles.mesh = quad

	tea_steam_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	tea_steam_particles.emission_box_extents = Vector3(0.02, 0.015, 0.015)
	tea_steam_particles.direction = Vector3(0.32, 1.0, 0.0)
	tea_steam_particles.spread = 10.0
	tea_steam_particles.initial_velocity_min = 0.22
	tea_steam_particles.initial_velocity_max = 0.32
	tea_steam_particles.gravity = Vector3(0.08, 0.05, 0.0)
	tea_steam_particles.scale_amount_min = 0.85
	tea_steam_particles.scale_amount_max = 1.55

	var grad := Gradient.new()
	grad.set_color(0, Color(0.86, 0.92, 0.91, 0.56))
	grad.add_point(0.45, Color(0.90, 0.95, 0.94, 0.36))
	grad.add_point(0.80, Color(0.92, 0.96, 0.95, 0.16))
	grad.set_color(1, Color(0.94, 0.97, 0.96, 0.0))
	tea_steam_particles.color_ramp = grad

	add_child(tea_steam_particles)


func _unhandled_input(event: InputEvent) -> void:
	if use_forced_input or controls_locked:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action("interact") or event.physical_keycode == KEY_E:
			action_interact()
			get_viewport().set_input_as_handled()
		elif event.is_action("toggle_sword") or event.physical_keycode == KEY_Q:
			action_toggle_sword()
			get_viewport().set_input_as_handled()
		elif event.is_action("attack_skill") or event.physical_keycode == KEY_J:
			action_slash()
			get_viewport().set_input_as_handled()
		elif demo_controls and event.physical_keycode == KEY_U:
			action_toggle_qi()
			get_viewport().set_input_as_handled()
		elif demo_controls and event.physical_keycode == KEY_V:
			action_cycle_qi_style()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_SPACE:
			if action_sip_tea():
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Double guard: only trigger slash when not hovering/clicking any HUD Control
		if get_viewport().gui_get_hovered_control() == null:
			action_slash()


## 站定（收剑、持剑都算）就呼吸，一动就停
func _process(delta: float) -> void:
	_still_sec = _still_sec + delta if state == State.IDLE or state == State.SWORD_IDLE else 0.0
	if sprite_mat != null:
		SpriteBreath.set_amount(sprite_mat, SpriteBreath.settle(_still_sec))


func _physics_process(delta: float) -> void:
	if controls_locked:
		return
	var input_vec := _read_move_input()
	var has_move := input_vec.length_squared() > 0.0001
	var swift := swift_step != null and swift_step.tick(has_move and not state in [State.SIT, State.SKILL_SLASH, State.DRAWING, State.SHEATHING], delta)
	var sprint_held := _is_sprint_held() or swift

	match state:
		State.SIT:
			velocity = Vector3.ZERO
			is_moving = false
			collision_mask = 0
			_set_dust_emitting(false)
			if has_move:
				_stand_up()
				_process_locomotion(input_vec, sprint_held, delta)
			else:
				_update_tea(delta)

		State.DRAWING:
			velocity = Vector3.ZERO
			is_moving = false
			_set_dust_emitting(false)
			state_timer += delta
			anim_frame = 0
			if state_timer >= DRAW_DURATION:
				state = State.SWORD_IDLE
				state_timer = 0.0
				sword_idle_timer = 0.0
				anim_frame = 1

		State.SHEATHING:
			velocity = Vector3.ZERO
			is_moving = false
			_set_dust_emitting(false)
			state_timer += delta
			anim_frame = 0
			if state_timer >= SHEATH_DURATION:
				state = State.IDLE
				state_timer = 0.0
				_apply_sheet("walk")
				anim_frame = 0

		State.SWORD_IDLE:
			velocity = Vector3.ZERO
			is_moving = false
			_set_dust_emitting(false)
			if has_move:
				# Smoothly transition straight into walk/run and sheath naturally
				_apply_sheet("run" if sprint_held else "walk")
				state = State.RUN if sprint_held else State.WALK
				_process_locomotion(input_vec, sprint_held, delta)
			else:
				anim_frame = 1
				sword_idle_timer += delta
				if sword_idle_timer >= AUTO_SHEATH_TIME:
					_enter_sheathing()

		State.SKILL_SLASH:
			velocity = Vector3.ZERO
			is_moving = false
			_set_dust_emitting(false)
			_update_slash(delta)

		State.CHANNELING:
			velocity = Vector3.ZERO
			is_moving = false
			_set_dust_emitting(false)
			_sync_collision_mask()
			if has_move:
				# Keep refined guard Qi aura (~72%) flowing continuously during walk/run!
				if qi_aura_active and qi_aura_vfx != null:
					qi_aura_vfx.set_guard_mode(true)
				_process_locomotion(input_vec, sprint_held, delta)
				qi_state_changed.emit(qi_aura_active, false, qi_style_index)
			else:
				_apply_sheet("channel")
				anim_timer += delta * CHANNEL_FPS
				anim_frame = int(anim_timer) % 4
				if qi_aura_active and qi_aura_vfx != null:
					qi_aura_vfx.set_guard_mode(false)

		State.IDLE, State.WALK, State.RUN:
			_sync_collision_mask()
			if has_move:
				_process_locomotion(input_vec, sprint_held, delta)
			else:
				velocity = Vector3.ZERO
				is_moving = false
				state = State.IDLE
				_apply_sheet("walk")
				anim_frame = 0
				anim_timer = 0.0
				_set_dust_emitting(false)

	if state != State.SIT:
		_set_tea_steam_emitting(false)
		_sync_collision_mask()
	_apply_frame()
	_refresh_prompt()


func _read_move_input() -> Vector2:
	if use_forced_input:
		return forced_input
	var v := Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		v.x -= 1.0
	if Input.is_action_pressed("move_right"):
		v.x += 1.0
	if Input.is_action_pressed("move_up"):
		v.y -= 1.0
	if Input.is_action_pressed("move_down"):
		v.y += 1.0
	return v


func _is_sprint_held() -> bool:
	if carrying:
		return false
	if use_forced_input:
		return forced_sprint
	return Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)


func _process_locomotion(input_vec: Vector2, sprint_held: bool, delta: float) -> void:
	is_moving = true
	var dir := input_vec.normalized()
	_update_facing(dir)

	var prev_pos := position
	var prev_upper := on_teahouse_floor(prev_pos)
	var swift := swift_step != null and swift_step.active
	var speed := run_speed if sprint_held else move_speed
	if swift:
		speed *= SwiftStep.SPEED_MULT
	velocity = Vector3(dir.x * speed, 0.0, dir.y * speed)
	move_and_slide()

	# Bind vertical Y smoothly to walkable geometry
	var h := _sample_current_walkable_height(Vector2(position.x, position.z), prev_upper)
	if h > -900.0:
		position.y = h
	else:
		var hx := _sample_current_walkable_height(Vector2(position.x, prev_pos.z), prev_upper)
		var hz := _sample_current_walkable_height(Vector2(prev_pos.x, position.z), prev_upper)
		if hx > -900.0:
			position = Vector3(position.x, hx, prev_pos.z)
		elif hz > -900.0:
			position = Vector3(prev_pos.x, hz, position.z)
		else:
			position = prev_pos

	if sprint_held:
		state = State.RUN
		_apply_sheet("run")
		anim_timer += delta * RUN_FPS * (1.25 if swift else 1.0)
		anim_frame = gait_col(anim_timer, true)
		_set_dust_emitting(true)
	else:
		state = State.WALK
		_apply_sheet("walk")
		anim_timer += delta * WALK_FPS
		anim_frame = gait_col(anim_timer, false)
		_set_dust_emitting(false)


func _set_dust_emitting(enabled: bool) -> void:
	if dust_particles != null and dust_particles.emitting != enabled:
		dust_particles.emitting = enabled
	if dust_particles != null and enabled:
		# Aim dust slightly behind running direction
		var back := Vector3(0.0, 0.25, 0.0)
		match facing_row:
			0: back.z = -0.70
			1: back.x = 0.70
			2: back.x = -0.70
			3: back.z = 0.70
		dust_particles.direction = back.normalized()


func _set_tea_steam_emitting(enabled: bool) -> void:
	if tea_steam_particles == null:
		return
	if enabled:
		# Offset slightly outside teacup lip & drift diagonally upward so steam never crosses face/forehead
		match facing_row:
			0:
				tea_steam_particles.position = Vector3(0.20, 0.72, 0.12)  # facing right
				tea_steam_particles.direction = Vector3(0.32, 1.0, 0.0)
				tea_steam_particles.gravity = Vector3(0.08, 0.05, 0.0)
			1:
				tea_steam_particles.position = Vector3(-0.20, 0.72, 0.12) # facing left
				tea_steam_particles.direction = Vector3(-0.32, 1.0, 0.0)
				tea_steam_particles.gravity = Vector3(-0.08, 0.05, 0.0)
			_:
				tea_steam_particles.position = Vector3(0.09, 0.73, 0.16)  # facing front
				tea_steam_particles.direction = Vector3(0.22, 1.0, 0.0)
				tea_steam_particles.gravity = Vector3(0.06, 0.05, 0.0)
	if tea_steam_particles.emitting != enabled:
		tea_steam_particles.emitting = enabled


func _update_tea(delta: float) -> void:
	tea_phase_timer += delta
	match tea_phase:
		TeaPhase.REST:
			anim_frame = 0
			_set_tea_steam_emitting(false)
			if tea_phase_timer >= tea_rest_target:
				tea_phase = TeaPhase.LIFT
				tea_phase_timer = 0.0
				anim_frame = 1
				_set_tea_steam_emitting(true)
		TeaPhase.LIFT:
			anim_frame = 1
			_set_tea_steam_emitting(true)
			if tea_phase_timer >= TEA_LIFT_DUR:
				tea_phase = TeaPhase.SIP
				tea_phase_timer = 0.0
				anim_frame = 2
				_set_tea_steam_emitting(true)
		TeaPhase.SIP:
			anim_frame = 2
			_set_tea_steam_emitting(true)
			if tea_phase_timer >= TEA_SIP_DUR:
				tea_phase = TeaPhase.LOWER
				tea_phase_timer = 0.0
				anim_frame = 3
				_set_tea_steam_emitting(false)
		TeaPhase.LOWER:
			anim_frame = 3
			_set_tea_steam_emitting(false)
			if tea_phase_timer >= TEA_LOWER_DUR:
				tea_phase = TeaPhase.REST
				tea_phase_timer = 0.0
				tea_rest_target = _tea_rng.randf_range(TEA_REST_MIN, TEA_REST_MAX)
				anim_frame = 0


func action_sip_tea() -> bool:
	if state != State.SIT or tea_phase != TeaPhase.REST:
		return false
	tea_phase = TeaPhase.LIFT
	tea_phase_timer = 0.0
	anim_frame = 1
	_set_tea_steam_emitting(true)
	_apply_frame()
	return true


func action_interact() -> bool:
	if state == State.SIT:
		_stand_up()
		return true
	if state == State.SKILL_SLASH or state == State.DRAWING or state == State.SHEATHING:
		return false
	var seat := _get_offered_seat()
	if not seat.is_empty():
		_sit_down(seat)
		return true
	if is_near_explore_dummy():
		battle_interact_requested.emit()
		return true
	return false


func is_near_explore_dummy() -> bool:
	if not t01_native_interacts_enabled:
		return false
	var on_upper := on_teahouse_floor(position)
	if on_upper:
		return false
	var d := Vector2(position.x - CollisionBuilder.EXPLORE_DUMMY_POS.x, position.z - CollisionBuilder.EXPLORE_DUMMY_POS.z).length()
	return d <= DUMMY_INTERACT_RADIUS


func action_toggle_sword() -> bool:
	if state == State.SIT or state == State.SKILL_SLASH or state == State.DRAWING or state == State.SHEATHING:
		return false
	if state == State.SWORD_IDLE:
		_enter_sheathing()
		return true
	if state == State.CHANNELING and qi_aura_active and qi_aura_vfx != null:
		qi_aura_vfx.set_guard_mode(true)
		qi_state_changed.emit(true, false, qi_style_index)
	state = State.DRAWING
	state_timer = 0.0
	_apply_sheet("combat")
	anim_frame = 0
	_set_dust_emitting(false)
	return true


func action_toggle_qi() -> bool:
	if state == State.SKILL_SLASH or state == State.DRAWING or state == State.SHEATHING:
		return false
	if qi_aura_active:
		_deactivate_qi_aura(QiAuraVFX.DEFAULT_FADE_OUT_SEC, false)
		return true
	if state == State.SIT:
		_stand_up()
	state = State.CHANNELING
	velocity = Vector3.ZERO
	is_moving = false
	anim_timer = 0.0
	anim_frame = 0
	_apply_sheet("channel")
	_set_dust_emitting(false)
	_set_tea_steam_emitting(false)
	_sync_collision_mask()
	qi_aura_active = true
	if qi_aura_vfx != null:
		qi_aura_vfx.activate(qi_style_index, true)
	qi_burst_triggered.emit(position, qi_style_index)
	qi_state_changed.emit(true, true, qi_style_index)
	_apply_frame()
	_refresh_prompt()
	return true


func action_cycle_qi_style() -> int:
	qi_style_index = posmod(qi_style_index + 1, QiAuraVFX.STYLES.size())
	if qi_aura_vfx != null:
		qi_aura_vfx.set_style(qi_style_index, not qi_aura_active)
	qi_state_changed.emit(qi_aura_active, state == State.CHANNELING, qi_style_index)
	_refresh_prompt()
	return qi_style_index


func _deactivate_qi_aura(fade_dur: float = QiAuraVFX.DEFAULT_FADE_OUT_SEC, immediate: bool = false) -> void:
	var was_active := qi_aura_active
	qi_aura_active = false
	if state == State.CHANNELING:
		state = State.IDLE
		anim_timer = 0.0
		anim_frame = 0
		_apply_sheet("walk")
	if qi_aura_vfx != null:
		qi_aura_vfx.deactivate(fade_dur, immediate)
	if was_active or immediate:
		qi_state_changed.emit(false, false, qi_style_index)
	_apply_frame()
	_refresh_prompt()


func action_slash() -> bool:
	if state == State.SIT:
		return false
	if state == State.SKILL_SLASH:
		# Allow silky combo chaining during burst (Col 2) or recovery (Col 3)
		if slash_stage >= 2:
			slash_combo_queued = true
			return true
		return false

	if state == State.CHANNELING and qi_aura_active and qi_aura_vfx != null:
		qi_aura_vfx.set_guard_mode(true)
		qi_state_changed.emit(true, false, qi_style_index)
	var start_stage := 1 if state == State.SWORD_IDLE else 0
	_enter_slash(start_stage)
	return true


func _enter_sheathing() -> void:
	state = State.SHEATHING
	state_timer = 0.0
	_apply_sheet("combat")
	anim_frame = 0


func _enter_slash(start_stage: int = 0) -> void:
	state = State.SKILL_SLASH
	slash_stage = start_stage
	state_timer = 0.0
	slash_vfx_fired = false
	slash_combo_queued = false
	sword_idle_timer = 0.0
	_apply_sheet("combat")
	anim_frame = slash_stage
	_set_dust_emitting(false)


func _update_slash(delta: float) -> void:
	state_timer += delta
	var dur: float = SLASH_FRAME_DUR[slash_stage]
	if slash_stage == 2 and not slash_vfx_fired:
		slash_vfx_fired = true
		if sword_vfx != null:
			var qi_ov := qi_aura_vfx.get_sword_qi_override() if (qi_aura_active and qi_aura_vfx != null) else {}
			sword_vfx.trigger_slash(position, facing_row, combo_index, qi_ov)

	anim_frame = slash_stage
	if state_timer >= dur:
		state_timer -= dur
		if slash_stage < 3:
			slash_stage += 1
			anim_frame = slash_stage
			if slash_stage == 2 and not slash_vfx_fired:
				slash_vfx_fired = true
				if sword_vfx != null:
					var qi_ov := qi_aura_vfx.get_sword_qi_override() if (qi_aura_active and qi_aura_vfx != null) else {}
					sword_vfx.trigger_slash(position, facing_row, combo_index, qi_ov)
		else:
			combo_index += 1
			if slash_combo_queued:
				_enter_slash(1)
			else:
				state = State.SWORD_IDLE
				state_timer = 0.0
				sword_idle_timer = 0.0
				anim_frame = 1


func _sit_down(seat: Dictionary) -> void:
	# Smoothly dissolve Qi Aura over 0.35s when sitting down to sip tea
	if qi_aura_active:
		qi_aura_active = false
		if qi_aura_vfx != null:
			qi_aura_vfx.deactivate(QiAuraVFX.DEFAULT_FADE_OUT_SEC, false)
		qi_state_changed.emit(false, false, qi_style_index)

	# Record safe stand-up spot (always guaranteed clear of stool/table)
	safe_stand_pos = seat["stand_fallback"]
	var cur_xz := Vector2(position.x, position.z)
	var seat_xz := Vector2((seat["pos"] as Vector3).x, (seat["pos"] as Vector3).z)
	if cur_xz.distance_to(seat_xz) >= 0.42:
		var cand_upper: bool = bool(seat["require_upper"])
		var h := sample_walkable_height(cur_xz, cand_upper)
		if h > -900.0:
			safe_stand_pos = Vector3(position.x, h, position.z)

	active_seat = seat
	state = State.SIT
	collision_mask = 0
	velocity = Vector3.ZERO
	position = seat["sit_pos"]
	facing_row = clampi(int(seat["sit_row"]), 0, 2)
	_apply_sheet("sit")
	tea_phase = TeaPhase.REST
	tea_phase_timer = 0.0
	tea_rest_target = TEA_INITIAL_REST
	anim_timer = 0.0
	anim_frame = 0
	_set_dust_emitting(false)
	_set_tea_steam_emitting(false)
	_refresh_prompt()


func _stand_up() -> void:
	_set_tea_steam_emitting(false)
	tea_phase = TeaPhase.REST
	tea_phase_timer = 0.0
	if active_seat.is_empty():
		state = State.IDLE
		_apply_sheet("walk")
		_sync_collision_mask()
		return
	var restore_facing := int(active_seat.get("facing_after", 0))
	position = safe_stand_pos
	active_seat = {}
	state = State.IDLE
	facing_row = restore_facing
	anim_frame = 0
	anim_timer = 0.0
	_apply_sheet("walk")
	_sync_collision_mask()
	_refresh_prompt()


func get_nearby_seat_info() -> Dictionary:
	if not t01_native_interacts_enabled:
		return {}
	var best: Dictionary = {}
	var best_d := INTERACT_RADIUS
	var on_upper := on_teahouse_floor(position)
	for seat: Dictionary in SEAT_SPOTS:
		if bool(seat["require_upper"]) != on_upper:
			continue
		var sp: Vector3 = seat["pos"]
		var d := Vector2(position.x - sp.x, position.z - sp.z).length()
		if d <= best_d:
			best_d = d
			best = seat
	return best


## 旁边有人能说话时先让人说话，从他身前按 E 才不会坐到凳子上；绕到凳子外侧照样能坐
func _get_offered_seat() -> Dictionary:
	if npc_in_talk_range.is_valid() and bool(npc_in_talk_range.call()):
		return {}
	return get_nearby_seat_info()


func has_native_prompt() -> bool:
	return _last_prompt_visible


func _sample_current_walkable_height(p: Vector2, is_upper_layer: bool = false) -> float:
	if walkable_height_provider.is_valid():
		return float(walkable_height_provider.call(p, is_upper_layer))
	return sample_walkable_height(p, is_upper_layer)


## 读档用：存档里的位置现在还能不能站人（地图改过就可能不能）
func is_walkable_at(pos: Vector3) -> bool:
	var upper := t01_native_interacts_enabled and on_teahouse_floor(pos)
	return _sample_current_walkable_height(Vector2(pos.x, pos.z), upper) > -900.0


func _refresh_prompt() -> void:
	var vis := false
	var txt := ""
	if state == State.SIT:
		vis = true
		txt = "[Space] 品茶  ·  [E / WASD] 起身"
	elif state == State.SKILL_SLASH or state == State.DRAWING or state == State.SHEATHING:
		vis = false
		txt = ""
	elif state == State.CHANNELING:
		var sname := qi_aura_vfx.get_style_name() if qi_aura_vfx != null else "真气"
		vis = true
		txt = "运功聚气 · %s  |  [V] 换功  ·  [U] 收功" % sname
	else:
		var seat := _get_offered_seat()
		if not seat.is_empty():
			vis = true
			txt = "[E] " + str(seat["label"])
		elif is_near_explore_dummy():
			vis = true
			txt = "[E] 演武切磋"

	if vis != _last_prompt_visible or txt != _last_prompt_text:
		_last_prompt_visible = vis
		_last_prompt_text = txt
		prompt_changed.emit(vis, txt)


func _sync_collision_mask() -> void:
	var in_teahouse_zone := t01_native_interacts_enabled and on_teahouse_floor(position)
	collision_mask = CollisionBuilder.LAYER_UPPER if in_teahouse_zone else CollisionBuilder.LAYER_LOWER


func set_pose(pos: Vector3, row: int = 0, frame_idx: int = 0) -> void:
	var in_teahouse_zone := t01_native_interacts_enabled and on_teahouse_floor(pos)
	var h := _sample_current_walkable_height(Vector2(pos.x, pos.z), in_teahouse_zone)
	position = Vector3(pos.x, h if h > -900.0 else pos.y, pos.z)
	velocity = Vector3.ZERO
	state = State.IDLE
	active_seat = {}
	if qi_aura_active or (qi_aura_vfx != null and qi_aura_vfx.aura_strength > 0.0):
		qi_aura_active = false
		if qi_aura_vfx != null:
			qi_aura_vfx.deactivate(0.0, true)
		qi_state_changed.emit(false, false, qi_style_index)
	_apply_sheet("walk")
	_sync_collision_mask()
	facing_row = clampi(row, 0, 3)
	anim_frame = clampi(frame_idx, 0, WALK_COLS - 1)
	_set_dust_emitting(false)
	_set_tea_steam_emitting(false)
	_apply_frame()
	_refresh_prompt()


func set_qi_capture_pose(
	sheet_name: String,
	pos: Vector3,
	row: int,
	frame_idx: int,
	target_state: State,
	style_idx: int,
	guard_mode: bool = false,
	phase_val: float = 1.35,
	burst_prog: float = 0.24
) -> void:
	set_action_pose(sheet_name, pos, row, frame_idx, target_state, true)
	qi_aura_active = true
	qi_style_index = posmod(style_idx, QiAuraVFX.STYLES.size())
	if qi_aura_vfx != null:
		qi_aura_vfx.set_deterministic_pose(qi_style_index, guard_mode, phase_val, burst_prog)
	qi_state_changed.emit(true, target_state == State.CHANNELING, qi_style_index)
	_refresh_prompt()


# Direct pose helper for deterministic screenshot captures
func set_action_pose(sheet_name: String, pos: Vector3, row: int, frame_idx: int, target_state: State = State.IDLE, snap_ground: bool = true) -> void:
	if snap_ground:
		var in_teahouse_zone := on_teahouse_floor(pos)
		var h := sample_walkable_height(Vector2(pos.x, pos.z), in_teahouse_zone)
		position = Vector3(pos.x, h if h > -900.0 else pos.y, pos.z)
	else:
		position = pos
	velocity = Vector3.ZERO
	state = target_state
	_apply_sheet(sheet_name)
	facing_row = clampi(row, 0, 2 if sheet_name == "sit" else 3)
	anim_frame = clampi(frame_idx, 0, sheet_cols(sheet_name) - 1)
	_set_dust_emitting(target_state == State.RUN)
	if target_state == State.SIT:
		collision_mask = 0
		match anim_frame:
			1:
				tea_phase = TeaPhase.LIFT
				_set_tea_steam_emitting(true)
			2:
				tea_phase = TeaPhase.SIP
				_set_tea_steam_emitting(true)
			3:
				tea_phase = TeaPhase.LOWER
				_set_tea_steam_emitting(false)
			_:
				tea_phase = TeaPhase.REST
				_set_tea_steam_emitting(false)
		tea_phase_timer = 0.0
		tea_rest_target = TEA_INITIAL_REST
	else:
		_set_tea_steam_emitting(false)
		_sync_collision_mask()
	_apply_frame()
	_refresh_prompt()


## 走或跑到第几帧该取哪一列
static func gait_col(frame: float, running: bool) -> int:
	return int(frame) % GAIT_FRAMES + (0 if running else 1)


static func sheet_cols(sheet_name: String) -> int:
	match sheet_name:
		"walk":
			return WALK_COLS
		"run":
			return RUN_COLS
		"thrust", "sweep", "form":
			return SWORD_COLS
	return 4


func _apply_sheet(sheet_name: String, force: bool = false) -> void:
	if not force and active_sheet == sheet_name:
		return
	active_sheet = sheet_name

	var albedo_tex: Texture2D = _tex_walk
	var normal_tex: Texture2D = _norm_walk
	var grid := Vector2(float(sheet_cols(sheet_name)), 4.0)
	var cell_w := CELL_W_STD

	match sheet_name:
		"run":
			albedo_tex = _tex_run
			normal_tex = _norm_run
			cell_w = float(_tex_run.get_width()) / RUN_COLS if _tex_run != null else CELL_W_RUN
		"channel":
			albedo_tex = _tex_channel
			normal_tex = _norm_channel
			cell_w = float(_tex_channel.get_width()) / 4.0 if _tex_channel != null else CELL_W_CHANNEL
		"combat":
			albedo_tex = _tex_combat
			normal_tex = _norm_combat
			cell_w = float(_tex_combat.get_width()) / 4.0 if _tex_combat != null else CELL_W_COMBAT
		"sit":
			albedo_tex = _tex_sit
			normal_tex = _norm_sit
			grid = Vector2(4.0, 3.0)
			cell_w = float(_tex_sit.get_width()) / 4.0 if _tex_sit != null else CELL_W_STD
		"thrust", "sweep", "form":
			albedo_tex = TextureLoader.load_tex("swordsman_%s_sheet.png" % sheet_name)
			normal_tex = TextureLoader.load_tex("swordsman_%s_normal.png" % sheet_name)
			cell_w = CELL_W_SWORD
		"fist", "palm", "claw", "iron", "taiji_a", "taiji_b": # 战斗里的空手招式，演出时借来用
			albedo_tex = TextureLoader.load_tex("swordsman_%s_sheet.png" % sheet_name)
			normal_tex = TextureLoader.load_tex("swordsman_%s_normal.png" % sheet_name)
			cell_w = CELL_W_COMBAT
		_:
			albedo_tex = TextureLoader.load_tex("swordsman_carry_sheet.png") if carrying else _tex_walk
			normal_tex = TextureLoader.load_tex("swordsman_carry_normal.png") if carrying else _norm_walk
			cell_w = float(_tex_walk.get_width()) / WALK_COLS if _tex_walk != null else CELL_W_STD

	if sprite_mesh != null:
		var quad := sprite_mesh.mesh as QuadMesh
		if quad != null:
			quad.size = Vector2(cell_w * PIXEL_SIZE, CELL_H * PIXEL_SIZE)
		# Feet bottom y=92 stays anchored identically for BOTH 64x96 and 128x96 cells!
		sprite_mesh.position = Vector3(0.0, FEET_OFFSET_PX * PIXEL_SIZE, 0.0)

	if sprite_mat != null:
		if albedo_tex != null:
			sprite_mat.set_shader_parameter("albedo_tex", albedo_tex)
		if normal_tex != null:
			sprite_mat.set_shader_parameter("normal_tex", normal_tex)
		sprite_mat.set_shader_parameter("grid_size", grid)


func _apply_frame() -> void:
	if sprite_mat != null:
		var max_row := 2 if active_sheet == "sit" else 3
		sprite_mat.set_shader_parameter("frame_coords", Vector2(float(clampi(anim_frame, 0, sheet_cols(active_sheet) - 1)), float(clampi(facing_row, 0, max_row))))


func _update_facing(v: Vector2) -> void:
	if absf(v.x) > absf(v.y):
		facing_row = 1 if v.x < 0.0 else 2
	else:
		facing_row = 3 if v.y < 0.0 else 0


func get_state_name() -> String:
	return State.keys()[state]


func get_tea_phase_name() -> String:
	return TeaPhase.keys()[tea_phase]


func get_quad_size() -> Vector2:
	if sprite_mesh != null and sprite_mesh.mesh is QuadMesh:
		return (sprite_mesh.mesh as QuadMesh).size
	return Vector2.ZERO


## 站在茶楼的台基、廊下或屋里。北坡也比这高，所以要连同茶楼占的地方一起看
static func on_teahouse_floor(pos: Vector3) -> bool:
	return pos.y >= UPPER_LAYER_Y_THRESHOLD and pos.x >= 1.40 and pos.x <= 7.10 and pos.z >= -3.60 and pos.z <= 1.25


# Returns exact walkable Y at world (x, z), or -999.0 if outside walkable zones
static func sample_walkable_height(p: Vector2, is_upper_layer: bool = false) -> float:
	var x := p.x
	var z := p.y

	# 1. Left bank cobblestone path & meadow
	if x >= -7.0 and x <= -5.80 and z >= 0.9 and z <= 2.4:
		return 0.67

	# 2. Curved Stone Arch Bridge (X: -5.80 .. -0.60, Z: 0.70 .. 2.50)
	if x >= -5.80 and x < -0.60 and z >= 0.70 and z <= 2.50:
		var t := (x - (-3.2)) / 2.6
		return 0.67 + 0.94 * (1.0 - t * t)

	# 2b. Bridge east threshold smooth blend into island cobble plaza (0.67 -> 0.72)
	if x >= -0.60 and x <= -0.50 and z >= 0.70 and z <= 2.50:
		var bfrac := clampf((x - (-0.60)) / 0.10, 0.0, 1.0)
		return lerpf(0.67, 0.72, bfrac)

	# 3. Central Island Plaza (X: -0.50 .. 1.14, Z: 0.0 .. 2.48)
	if x > -0.50 and x < 1.14 and z >= 0.0 and z <= 2.48:
		return 0.72

	# 3b. West Entry Wooden Threshold Ramp (X: 1.14 .. 1.32, Z: 0.64 .. 1.82)
	if x >= 1.14 and x <= 1.32 and z >= 0.64 and z <= 1.82:
		var wfrac := clampf((x - 1.14) / 0.18, 0.0, 1.0)
		return lerpf(0.72, 0.75, wfrac)

	# 4. Front Stone Steps (石阶) ramp from deck (Z=1.55, Y=0.75) to plinth (Z=0.60, Y=1.38)
	if x >= 3.18 and x <= 5.22 and z >= 0.60 and z <= 1.55:
		var sfrac := clampf((1.55 - z) / 0.95, 0.0, 1.0)
		return lerpf(0.75, 1.38, sfrac)

	# 5. Upper Layer: Teahouse Porch & Open Interior
	if is_upper_layer:
		if x >= 1.43 and x <= 6.97 and z >= -0.18 and z <= 0.67:
			return 1.38
		if x >= 2.04 and x <= 6.36 and z >= -3.02 and z < -0.18:
			return 1.40
		return -999.0

	# 6. Lower Layer: Waterside Wooden Deck
	if x >= 1.32 and x <= 3.05 and z >= 0.55 and z <= 2.45:
		return 0.75
	if x > 3.05 and x < 5.35 and z >= 1.52 and z <= 2.45:
		return 0.75
	if x >= 5.35 and x <= 7.65 and z >= 0.67 and z <= 2.45:
		return 0.75

	# 7. Wooden Pier (木栈桥) with smooth 0.75 -> 0.72 transition
	if x >= 4.68 and x <= 6.18 and z > 2.45 and z <= 5.38:
		var pfrac := clampf((z - 2.45) / 0.14, 0.0, 1.0)
		return lerpf(0.75, 0.72, pfrac)

	# 8. 其余的路、空地、渡口栈桥、北坡
	return VillageGround.walk_height(p)
