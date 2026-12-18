class_name PlayerController
extends CharacterBody3D

const CELL_W := 64.0
const CELL_H := 96.0
# Feet bottom anchored at y=92 (bottom edge 93px, 45px below cell center 48px)
const FEET_OFFSET_PX := 45.0
# 74 opaque character pixels * 0.0175 m/px = 1.295 m tall
const PIXEL_SIZE := 0.0175
const UPPER_LAYER_Y_THRESHOLD := 1.06

@export var move_speed: float = 2.6
@export var normal_depth: float = 1.05
@export var roughness_val: float = 0.85
@export var specular_val: float = 0.12
@export var invert_normal_y: bool = false

var sprite_mesh: MeshInstance3D
var sprite_mat: ShaderMaterial
var anim_timer: float = 0.0
var anim_frame: int = 0
var facing_row: int = 0 # 0=down, 1=left, 2=right, 3=up
var is_moving: bool = false

# Automated verification input hook (executes inside real _physics_process)
var use_forced_input: bool = false
var forced_input: Vector2 = Vector2.ZERO


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	collision_layer = 4

	sprite_mesh = get_node_or_null("SpriteMesh") as MeshInstance3D
	if sprite_mesh != null:
		var quad := sprite_mesh.mesh as QuadMesh
		if quad != null:
			quad.size = Vector2(CELL_W * PIXEL_SIZE, CELL_H * PIXEL_SIZE)
		sprite_mesh.position = Vector3(0.0, FEET_OFFSET_PX * PIXEL_SIZE, 0.0)
		sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

		sprite_mat = sprite_mesh.get_surface_override_material(0) as ShaderMaterial
		if sprite_mat == null:
			sprite_mat = sprite_mesh.material_override as ShaderMaterial
		if sprite_mat != null:
			var albedo_tex := TextureLoader.load_tex("swordsman_sheet.png")
			var normal_tex := TextureLoader.load_tex("swordsman_normal.png")
			if albedo_tex != null:
				sprite_mat.set_shader_parameter("albedo_tex", albedo_tex)
			if normal_tex != null:
				sprite_mat.set_shader_parameter("normal_tex", normal_tex)
			sprite_mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
			sprite_mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
			sprite_mat.set_shader_parameter("normal_depth", normal_depth)
			sprite_mat.set_shader_parameter("roughness_val", roughness_val)
			sprite_mat.set_shader_parameter("specular_val", specular_val)
			sprite_mat.set_shader_parameter("invert_normal_y", invert_normal_y)
			_apply_frame()

	# Snap initial Y to walkable surface
	var h := sample_walkable_height(Vector2(position.x, position.z), position.y >= UPPER_LAYER_Y_THRESHOLD)
	if h > -900.0:
		position.y = h
	_sync_collision_mask()


func _physics_process(delta: float) -> void:
	var input_vec := Vector2.ZERO
	if use_forced_input:
		input_vec = forced_input
	else:
		if Input.is_action_pressed("move_left"):
			input_vec.x -= 1.0
		if Input.is_action_pressed("move_right"):
			input_vec.x += 1.0
		if Input.is_action_pressed("move_up"):
			input_vec.y -= 1.0
		if Input.is_action_pressed("move_down"):
			input_vec.y += 1.0

	_sync_collision_mask()
	is_moving = input_vec.length_squared() > 0.0001
	if is_moving:
		input_vec = input_vec.normalized()
		_update_facing(input_vec)
		var prev_pos := position
		var prev_upper := prev_pos.x >= 1.40 and prev_pos.z <= 1.25 and prev_pos.y >= UPPER_LAYER_Y_THRESHOLD
		velocity = Vector3(input_vec.x * move_speed, 0.0, input_vec.y * move_speed)
		move_and_slide()

		# Keep vertical height smoothly bound to walkable terrain / bridge / threshold / steps
		var h := sample_walkable_height(Vector2(position.x, position.z), prev_upper)
		if h > -900.0:
			position.y = h
		else:
			# Secondary safety clamp if grazing outside walkable polygons
			var hx := sample_walkable_height(Vector2(position.x, prev_pos.z), prev_upper)
			var hz := sample_walkable_height(Vector2(prev_pos.x, position.z), prev_upper)
			if hx > -900.0:
				position = Vector3(position.x, hx, prev_pos.z)
			elif hz > -900.0:
				position = Vector3(prev_pos.x, hz, position.z)
			else:
				position = prev_pos

		anim_timer += delta * 8.0
		anim_frame = int(anim_timer) % 4
	else:
		velocity = Vector3.ZERO
		anim_frame = 0
		anim_timer = 0.0

	_sync_collision_mask()
	_apply_frame()


func _sync_collision_mask() -> void:
	var in_teahouse_zone := position.x >= 1.40 and position.z <= 1.25 and position.y >= UPPER_LAYER_Y_THRESHOLD
	collision_mask = CollisionBuilder.LAYER_UPPER if in_teahouse_zone else CollisionBuilder.LAYER_LOWER


func set_pose(pos: Vector3, row: int = 0, frame_idx: int = 0) -> void:
	var in_teahouse_zone := pos.x >= 1.40 and pos.z <= 1.25 and pos.y >= UPPER_LAYER_Y_THRESHOLD
	var h := sample_walkable_height(Vector2(pos.x, pos.z), in_teahouse_zone)
	position = Vector3(pos.x, h if h > -900.0 else pos.y, pos.z)
	velocity = Vector3.ZERO
	_sync_collision_mask()
	facing_row = clampi(row, 0, 3)
	anim_frame = clampi(frame_idx, 0, 3)
	_apply_frame()


func _apply_frame() -> void:
	if sprite_mat != null:
		sprite_mat.set_shader_parameter("frame_coords", Vector2(float(anim_frame), float(facing_row)))


func _update_facing(v: Vector2) -> void:
	if absf(v.x) > absf(v.y):
		facing_row = 1 if v.x < 0.0 else 2
	else:
		facing_row = 3 if v.y < 0.0 else 0


# Returns exact walkable Y at world (x, z), or -999.0 if outside walkable zones
static func sample_walkable_height(p: Vector2, is_upper_layer: bool = false) -> float:
	var x := p.x
	var z := p.y

	# 1. Left bank cobblestone path & meadow (bounded physically by fences & shore barriers)
	if x >= -13.0 and x <= -5.80 and z >= 0.0 and z <= 5.6:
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

	# 6. Lower Layer: Waterside Wooden Deck (left wing, center apron, right wing strictly Z >= 0.67)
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

	return -999.0
