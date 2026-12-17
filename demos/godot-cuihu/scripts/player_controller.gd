class_name PlayerController
extends Node3D

const CELL_W := 64.0
const CELL_H := 96.0
# Feet bottom anchored at y=92 (bottom edge 93px, 45px below cell center 48px)
const FEET_OFFSET_PX := 45.0
# 74 opaque character pixels * 0.0175 m/px = 1.295 m tall
const PIXEL_SIZE := 0.0175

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


func _ready() -> void:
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
	var h := sample_walkable_height(Vector2(position.x, position.z))
	if h > -900.0:
		position.y = h


func _process(delta: float) -> void:
	var input_vec := Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		input_vec.x -= 1.0
	if Input.is_action_pressed("move_right"):
		input_vec.x += 1.0
	if Input.is_action_pressed("move_up"):
		input_vec.y -= 1.0
	if Input.is_action_pressed("move_down"):
		input_vec.y += 1.0

	is_moving = input_vec.length_squared() > 0.01
	if is_moving:
		input_vec = input_vec.normalized()
		_update_facing(input_vec)
		var step := input_vec * move_speed * delta
		_try_move(step)

		anim_timer += delta * 8.0
		anim_frame = int(anim_timer) % 4
	else:
		anim_frame = 0
		anim_timer = 0.0

	_apply_frame()


func set_pose(pos: Vector3, row: int = 0, frame_idx: int = 0) -> void:
	var h := sample_walkable_height(Vector2(pos.x, pos.z))
	position = Vector3(pos.x, h if h > -900.0 else pos.y, pos.z)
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


func _try_move(step: Vector2) -> void:
	var cur := Vector2(position.x, position.z)
	var cand := cur + step
	var h := sample_walkable_height(cand)
	if h > -900.0:
		position = Vector3(cand.x, h, cand.y)
		return
	# Axis slide X
	var cand_x := Vector2(cur.x + step.x, cur.y)
	var hx := sample_walkable_height(cand_x)
	if hx > -900.0:
		position = Vector3(cand_x.x, hx, cand_x.y)
		return
	# Axis slide Z
	var cand_z := Vector2(cur.x, cur.y + step.y)
	var hz := sample_walkable_height(cand_z)
	if hz > -900.0:
		position = Vector3(cand_z.x, hz, cand_z.y)


# Returns exact walkable Y at world (x, z), or -999.0 if outside walkable zones
static func sample_walkable_height(p: Vector2) -> float:
	var x := p.x
	var z := p.y

	# 1. Left bank cobblestone path & meadow
	if x >= -12.4 and x <= -5.8:
		var path_center_z := 1.65 + clampf((-5.8 - x) * 0.44, 0.0, 3.2)
		if absf(z - path_center_z) <= 1.25:
			return 0.67

	# 2. Curved Stone Arch Bridge (X: -5.8 .. -0.6, Z: 0.95 .. 2.25)
	if x >= -5.8 and x <= -0.6 and z >= 0.95 and z <= 2.25:
		var t := (x - (-3.2)) / 2.6
		return 0.67 + 0.94 * (1.0 - t * t)

	# 3. Central Island Plaza (X: -0.6 .. 1.30, Z: 0.45 .. 2.25)
	if x >= -0.6 and x <= 1.30 and z >= 0.45 and z <= 2.25:
		return 0.72

	# 4. Waterside Wooden Deck (left, center apron, right wing)
	if x >= 1.30 and x <= 3.05 and z >= 0.75 and z <= 2.22:
		return 0.75
	if x >= 3.05 and x <= 5.35 and z >= 1.55 and z <= 2.22:
		return 0.75
	if x >= 5.35 and x <= 7.35 and z >= -0.65 and z <= 2.22:
		return 0.75

	# 5. Wooden Pier (木栈桥)
	if x >= 4.92 and x <= 5.95 and z >= 2.20 and z <= 5.08:
		return 0.72

	# 6. Front Stone Steps (石阶) ramp from deck (Z=1.55, Y=0.75) to plinth (Z=0.60, Y=1.38)
	if x >= 3.25 and x <= 5.15 and z >= 0.60 and z <= 1.55:
		var frac := clampf((1.55 - z) / 0.95, 0.0, 1.0)
		return lerpf(0.75, 1.38, frac)

	# 7. Teahouse Porch & Open Interior
	if x >= 1.95 and x <= 6.45 and z >= -0.05 and z <= 0.60:
		return 1.38
	if x >= 3.65 and x <= 4.75 and z >= -2.55 and z <= -0.05:
		if absf(x - 4.2) < 0.55 and absf(z - (-1.35)) < 0.42:
			return -999.0
		return 1.40

	return -999.0
