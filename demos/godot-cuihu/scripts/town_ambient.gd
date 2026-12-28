class_name TownAmbient
extends Node3D
## 洛阳城街市生活氛围组件（看板 #20）：
##   1. 无名市井平民精灵与专属 OpenGL 法线的行人巡游（严守 0.0175 m/px、foot_y=92、4 向行走切换，不与固定具名 NPC 撞脸）
##   2. 遇玩家 <1.25 m 自动礼让停步并转向玩家，离开后恢复沿闭环路网巡游
##   3. Layer 2 像素化秋日枯黄/赭红落叶随风飘旋落地粒子（0.0175 m/px 基准，上限 <= 1.35x）

const YIELD_DISTANCE_M := 1.25
const RESUME_DISTANCE_M := 1.38
const CELL_W := 64.0
const CELL_H := 96.0
const GAIT_FPS_PER_MPS := 12.0 # 走得越快，步子换得越快

## 谁在哪条路上走，setup 之前填好：{id, sheet, normal, speed, waypoints}
var specs: Array = []
## 洛阳分块不各自带落叶，全城共用广场那一份
var leaves := true
var _player: PlayerController = null
var _npc_root: Node3D = null
var _leaf_particles: CPUParticles3D = null
var _npcs: Array[Dictionary] = []
var _sprite_shader: Shader = null
var _leaf_tex: ImageTexture = null
var _solids: Dictionary = {} # 人 -> 他的碰撞体


func setup(p_player: PlayerController) -> void:
	name = "TownAmbient"
	process_physics_priority = -1
	_player = p_player
	_sprite_shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	_build_pedestrians()
	if leaves:
		_build_autumn_leaves()


func _build_pedestrians() -> void:
	_npc_root = Node3D.new()
	_npc_root.name = "Pedestrians"
	add_child(_npc_root)

	var base_y := PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE
	for i in range(specs.size()):
		var spec: Dictionary = specs[i]
		var wps: Array = spec["waypoints"]
		var start_pos: Vector3 = wps[0]

		var holder := Node3D.new()
		holder.name = "NPC_" + str(spec["id"])
		holder.position = start_pos
		_npc_root.add_child(holder)

		var mi := MeshInstance3D.new()
		mi.name = "Sprite"
		var quad := QuadMesh.new()
		quad.size = Vector2(CELL_W * PlayerController.PIXEL_SIZE, CELL_H * PlayerController.PIXEL_SIZE)
		mi.mesh = quad
		mi.position = Vector3(0.0, base_y, 0.0)
		mi.layers = WaterSystem.LAYER_ABOVE_WATER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

		var mat := ShaderMaterial.new()
		mat.shader = _sprite_shader
		mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(str(spec["sheet"])))
		mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(str(spec["normal"])))
		mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
		mat.set_shader_parameter("frame_coords", Vector2(0.0, 0.0))
		mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
		mat.set_shader_parameter("normal_depth", 1.05)
		mat.set_shader_parameter("roughness_val", 0.85)
		mat.set_shader_parameter("specular_val", 0.12)
		SpriteBreath.enable(mat)
		mi.material_override = mat
		holder.add_child(mi)

		add_solid(holder)
		_npcs.append({
			"id": str(spec["id"]),
			"node": holder,
			"mesh": mi,
			"mat": mat,
			"stand": [TextureLoader.load_tex(str(spec["sheet"])), TextureLoader.load_tex(str(spec["normal"]))],
			"gait": BattleUnit.gait_sheets(str(spec["sheet"]).get_file().trim_suffix("_sheet.png")).get("gait", []),
			"walking": false,
			"waypoints": wps,
			"wp_idx": 1 % wps.size(),
			"speed": float(spec["speed"]),
			"anim_t": float(i) * 4.3,
			"row": 0,
			"yielding": false,
		})


func _build_autumn_leaves() -> void:
	_leaf_tex = _make_pixel_leaf_tex()
	_leaf_particles = CPUParticles3D.new()
	_leaf_particles.name = "LuoyangAutumnLeaves"
	# 严格放在 Layer 2 主相机可见层，不污染水面倒影或阴影
	_leaf_particles.layers = WaterSystem.LAYER_MAIN_ONLY
	_leaf_particles.position = Vector3(16.0, 8.2, 0.8)
	_leaf_particles.amount = 156
	_leaf_particles.lifetime = 6.2
	_leaf_particles.preprocess = 5.2
	_leaf_particles.local_coords = false
	_leaf_particles.emitting = true
	_leaf_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaf_particles.emission_box_extents = Vector3(31.5, 1.8, 11.2)
	_leaf_particles.direction = Vector3(0.76, -0.72, 0.30)
	_leaf_particles.spread = 28.0
	_leaf_particles.initial_velocity_min = 1.15
	_leaf_particles.initial_velocity_max = 2.05
	_leaf_particles.gravity = Vector3(0.28, -0.32, 0.12)
	_leaf_particles.angular_velocity_min = -125.0
	_leaf_particles.angular_velocity_max = 125.0
	_leaf_particles.scale_amount_min = 0.75
	_leaf_particles.scale_amount_max = 1.35

	var quad := QuadMesh.new()
	# 8x8 像素贴图对应 0.14m = 0.0175 m/px (1.00x)；缩放范围 0.75x..1.35x（上限 <= 1.40x）
	quad.size = Vector2(0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = _leaf_tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = mat
	_leaf_particles.mesh = quad

	# 先设首尾两点再 add_point：add_point 之后索引 1 就不再是末尾点
	var init_ramp := Gradient.new()
	init_ramp.set_color(0, Color(0.70, 0.50, 0.18, 1.0))      # 枯黄
	init_ramp.set_color(1, Color(0.66, 0.52, 0.22, 1.0))      # 枯金
	init_ramp.add_point(0.36, Color(0.58, 0.24, 0.16, 1.0))   # 赭红
	init_ramp.add_point(0.70, Color(0.68, 0.38, 0.16, 1.0))   # 褐橙
	_leaf_particles.color_initial_ramp = init_ramp

	var life_ramp := Gradient.new()
	life_ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	life_ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	life_ramp.add_point(0.12, Color(1.0, 1.0, 1.0, 0.96))
	life_ramp.add_point(0.86, Color(1.0, 1.0, 1.0, 0.88))
	_leaf_particles.color_ramp = life_ramp

	add_child(_leaf_particles)


func _make_pixel_leaf_tex() -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var rows := [
		"...##...",
		"..####..",
		".######.",
		"########",
		".######.",
		"..####..",
		"...##...",
		"...#....",
	]
	for y in range(8):
		var line: String = rows[y]
		for x in range(8):
			if line[x] == "#":
				var v := 0.90 if (x + y) % 2 == 0 else 1.0
				img.set_pixel(x, y, Color(v, v, v, 1.0))
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	step_simulation(delta)


## 主角靠近时路人会停步让路（YIELD_DISTANCE_M），所以不会撞着人往前推
func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	for person: Node3D in _solids:
		SolidPerson.sync(_solids[person], person, _player)


## 街上别处站着的人也交给这里管实心
func add_solid(person: Node3D) -> void:
	_solids[person] = SolidPerson.add_to(person)


func step_simulation(delta: float) -> void:
	var player_pos := _player.position - global_position if _player != null else Vector3(9999.0, 0.0, 9999.0)
	for i in range(_npcs.size()):
		var npc: Dictionary = _npcs[i]
		var holder := npc["node"] as Node3D
		var mat := npc["mat"] as ShaderMaterial

		var d_player := Vector2(player_pos.x - holder.position.x, player_pos.z - holder.position.z).length()
		var was_yielding := bool(npc["yielding"])
		var yielding := d_player < (RESUME_DISTANCE_M if was_yielding else YIELD_DISTANCE_M)
		npc["yielding"] = yielding

		if yielding:
			var to_p := Vector2(player_pos.x - holder.position.x, player_pos.z - holder.position.z)
			var row := _dir_to_row(to_p)
			npc["row"] = row
			_show_sheet(npc, false)
			mat.set_shader_parameter("frame_coords", Vector2(0.0, float(row)))
			SpriteBreath.set_amount(mat, 1.0)
			_npcs[i] = npc
			continue

		var wps: Array = npc["waypoints"]
		var wp_idx := int(npc["wp_idx"])
		var target: Vector3 = wps[wp_idx]
		var delta_xz := Vector2(target.x - holder.position.x, target.z - holder.position.z)
		var dist := delta_xz.length()
		if dist < 0.16:
			wp_idx = (wp_idx + 1) % wps.size()
			npc["wp_idx"] = wp_idx
			target = wps[wp_idx]
			delta_xz = Vector2(target.x - holder.position.x, target.z - holder.position.z)
			dist = delta_xz.length()

		if dist > 0.001:
			var move_d := minf(dist, float(npc["speed"]) * delta)
			var step_dir := delta_xz / dist
			holder.position.x += step_dir.x * move_d
			holder.position.z += step_dir.y * move_d
			holder.position.y = 0.0

			var row := _dir_to_row(step_dir)
			npc["row"] = row
			var anim_t := float(npc["anim_t"]) + delta * float(npc["speed"]) * GAIT_FPS_PER_MPS
			npc["anim_t"] = anim_t
			_show_sheet(npc, true)
			var frame_col := int(anim_t) % PlayerController.GAIT_FRAMES if not (npc["gait"] as Array).is_empty() else 0
			mat.set_shader_parameter("frame_coords", Vector2(float(frame_col), float(row)))
			SpriteBreath.set_amount(mat, 0.0)
		_npcs[i] = npc


## 站着用四格的站姿表，走起来换成一轮 12 帧的走路表（assets_build/npc_gait）
func _show_sheet(npc: Dictionary, walking: bool) -> void:
	if bool(npc["walking"]) == walking or (npc["gait"] as Array).is_empty():
		return
	npc["walking"] = walking
	var mat := npc["mat"] as ShaderMaterial
	var pair: Array = npc["gait" if walking else "stand"]
	mat.set_shader_parameter("albedo_tex", pair[0])
	mat.set_shader_parameter("normal_tex", pair[1])
	mat.set_shader_parameter("grid_size", Vector2(float(PlayerController.GAIT_FRAMES) if walking else 4.0, 4.0))


## catalog row_order = ["front", "left", "right", "back"]
static func _dir_to_row(dir_xz: Vector2) -> int:
	if absf(dir_xz.x) > absf(dir_xz.y):
		return 2 if dir_xz.x >= 0.0 else 1
	return 0 if dir_xz.y >= 0.0 else 3


func get_npc_count() -> int:
	return _npcs.size()


func get_npc_position(idx: int) -> Vector3:
	if idx < 0 or idx >= _npcs.size():
		return Vector3.ZERO
	return (_npcs[idx]["node"] as Node3D).position


func get_npc_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for npc in _npcs:
		out.append((npc["node"] as Node3D).position)
	return out


func is_npc_yielding(idx: int) -> bool:
	if idx < 0 or idx >= _npcs.size():
		return false
	return bool(_npcs[idx]["yielding"])


func get_any_yielding() -> bool:
	for npc in _npcs:
		if bool(npc["yielding"]):
			return true
	return false


func get_npc_root() -> Node3D:
	return _npc_root


func get_leaf_emitter() -> CPUParticles3D:
	return _leaf_particles
