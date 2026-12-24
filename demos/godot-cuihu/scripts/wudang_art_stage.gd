class_name WudangArtStage
extends RefCounted

## 武当场景贴图样板院（看板 #72）：--capture-mountain-kit=<png>,{court,herbs,vista,drill,qingxu,shen}
## 用方块搭一个小院，只为把整套贴图放在同一画面里看颜色和像素大小；正式建筑在 #53、#54 建模。
## 顺序：先摆件，再 kit.commit()，最后才登记 kit.world_materials()；提前登记会漏掉石阶、石栏的材质。

const PX := 0.0175


static func build(stage: Node3D, kit: MountainKit, props: bool = true) -> void:
	var mats := {}
	for n: String in ["wd2_paving", "wd2_path_stone", "wd2_plaster", "wd2_roof_tile", "wd2_timber", "wd2_bronze"]:
		mats[n] = MountainKit.world_material(n, 3, Color.WHITE)
	var box := func(mat: String, center: Vector3, size: Vector3, rot_x: float = 0.0) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.position = center
		mi.rotation_degrees.x = rot_x
		mi.material_override = kit.wall_mat if mat == "" else mats[mat]
		stage.add_child(mi)
		return mi
	# 地面：大方砖广场，中间一条甬道，正中太极图
	box.call("wd2_paving", Vector3(0.0, -0.25, 2.0), Vector3(30.0, 0.5, 20.0))
	box.call("wd2_path_stone", Vector3(0.0, -0.235, 9.0), Vector3(3.4, 0.5, 6.0))
	box.call("wd2_path_stone", Vector3(0.0, -0.235, -3.0), Vector3(3.4, 0.5, 3.0))
	_card(stage, "wd2_taiji", Vector3(0.0, 0.02, 2.4), Vector2(8.96, 8.96), Vector3(-90.0, 0.0, 0.0))
	# 台基和殿身
	kit.stairs(-2.2, 2.2, -4.4, 0.0, -7.0, 0.9, true)
	kit.wall(-11.0, -2.66, -7.0, 0.0, 0.9)
	kit.wall(2.66, 11.0, -7.0, 0.0, 0.9)
	kit.rail(Vector3(-10.4, 0.9, -7.35), Vector3(-2.7, 0.9, -7.35))
	kit.rail(Vector3(2.7, 0.9, -7.35), Vector3(10.4, 0.9, -7.35))
	box.call("wd2_paving", Vector3(0.0, 0.65, -12.3), Vector3(22.0, 0.5, 10.0))
	box.call("wd2_plaster", Vector3(0.0, 2.5, -11.6), Vector3(14.6, 3.2, 3.0))
	for i in range(6):
		var x := -7.0 + 2.8 * float(i)
		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.2
		cm.bottom_radius = 0.22
		cm.height = 3.2
		cm.radial_segments = 12
		col.mesh = cm
		col.position = Vector3(x, 2.5, -9.3)
		col.material_override = mats["wd2_timber"]
		stage.add_child(col)
	box.call("wd2_timber", Vector3(0.0, 4.0, -9.3), Vector3(14.8, 0.32, 0.3))
	box.call("wd2_timber", Vector3(0.0, 0.98, -10.06), Vector3(14.6, 0.16, 0.12))
	for i in range(-2, 2):
		_card(stage, "wd2_door_lattice", Vector3((float(i) + 0.5) * 1.3, 2.36, -10.08), Vector2(74.0, 149.0) * PX)
	for x: float in [-4.9, -3.6, 3.6, 4.9]:
		_card(stage, "wd2_window_lattice", Vector3(x, 2.6, -10.08), Vector2(74.0, 80.0) * PX)
	# 屋面用自带 UV 的斜板，瓦垄才会顺着坡走
	for side: float in [1.0, -1.0]:
		var roof := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(17.4, 4.6)
		roof.mesh = pm
		roof.position = Vector3(0.0, 5.45, -11.4 + side * 1.95)
		roof.rotation_degrees.x = 32.0 * side
		roof.material_override = _flat("wd2_roof_tile", pm.size / (128.0 * PX))
		stage.add_child(roof)
	box.call("wd2_roof_tile", Vector3(0.0, 6.75, -11.4), Vector3(17.2, 0.45, 0.45))
	# 院墙：白灰墙身、砖石墙脚、瓦顶
	for side: float in [-1.0, 1.0]:
		box.call("wd2_plaster", Vector3(side * 13.0, 1.4, -7.4), Vector3(4.0, 2.8, 0.5))
		box.call("", Vector3(side * 13.0, 0.35, -7.35), Vector3(4.1, 0.7, 0.6))
		box.call("wd2_roof_tile", Vector3(side * 13.0, 2.95, -7.4), Vector3(4.3, 0.25, 0.9))
	if not props:
		return
	# 铜香炉
	for part: Array in [[0.55, 0.42, 0.6, 0.75], [0.66, 0.66, 0.1, 1.08], [0.12, 0.5, 0.35, 1.55]]:
		var urn := MeshInstance3D.new()
		var um := CylinderMesh.new()
		um.top_radius = part[0]
		um.bottom_radius = part[1]
		um.height = part[2]
		um.radial_segments = 16
		urn.mesh = um
		urn.position = Vector3(-6.6, part[3], -1.8)
		urn.material_override = mats["wd2_bronze"]
		stage.add_child(urn)
	for a: float in [0.5, 2.6, 4.7]:
		box.call("wd2_bronze", Vector3(-6.6 + cos(a) * 0.36, 0.24, -1.8 + sin(a) * 0.36), Vector3(0.16, 0.48, 0.16))
	# 药圃：三种草药各两行
	var bed := box.call("", Vector3(7.6, 0.1, 0.6), Vector3(4.4, 0.3, 3.0)) as MeshInstance3D
	bed.name = "HerbBed"
	var soil := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(4.0, 0.3, 2.6)
	soil.mesh = sm
	soil.position = Vector3(7.6, 0.13, 0.6)
	soil.material_override = MountainKit.world_material("wd2_trail", 3, Color(0.72, 0.68, 0.64))
	stage.add_child(soil)
	for row in range(3):
		for i in range(7):
			_card(stage, "wd2_herb_" + "abc"[row], Vector3(5.95 + float(i) * 0.55 + 0.1 * float(row % 2), 0.28 + 24.0 * PX, -0.25 + float(row) * 0.8), Vector2(32.0, 48.0) * PX)


## 人物：drill 是弟子舞剑的十四格；qingxu 是清虚道长走路一帧加出招四帧；shen 是沈青鸢说话、走路、扮小贩、出剑
static func add_people(stage: Node3D, view: String) -> void:
	if view == "drill":
		for i in range(14):
			person(stage, "npc_wudang_sword", 160, Vector3(-7.8 + 2.6 * float(i % 7), 0.0, 1.0 + 2.6 * float(i / 7)), 0, i, MountainRegion.SWORD_GRID)
		person(stage, "enemy_wudang_qingxu_walk", 64, Vector3(0.0, 0.0, -2.2), 0, 1)
	elif view == "shen":
		for c in range(4):
			person(stage, "npc_wudang_shen", 64, Vector3(-4.6 + 1.25 * float(c), 0.0, 1.6), 0, c)
			person(stage, "npc_wudang_shen_casual", 64, Vector3(1.0 + 1.25 * float(c), 0.0, 1.6), 0, c)
			person(stage, "enemy_wudang_shen_walk", 64, Vector3(-4.6 + 1.25 * float(c), 0.0, 4.0), 2, c)
		person(stage, "enemy_wudang_shen_combat", 128, Vector3(0.9, 0.0, 4.0), 0, 0)
		person(stage, "enemy_wudang_shen_combat", 128, Vector3(3.4, 0.0, 4.0), 2, 2)
	else:
		person(stage, "enemy_wudang_qingxu_walk", 64, Vector3(-4.4, 0.0, 1.6), 2, 0)
		for c in range(4):
			person(stage, "enemy_wudang_qingxu_combat", 128, Vector3(-2.2 + 2.2 * float(c), 0.0, 1.6), 2, c)
			person(stage, "enemy_wudang_qingxu_combat", 128, Vector3(-2.2 + 2.2 * float(c), 0.0, 4.0), 0, c)


static func person(stage: Node3D, stem: String, cell_w: int, foot: Vector3, row: int, col: int, grid: Vector2 = Vector2(4.0, 4.0)) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(stem + "_sheet.png"))
	mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(stem + "_normal.png"))
	mat.set_shader_parameter("grid_size", grid)
	mat.set_shader_parameter("frame_coords", Vector2(col, row))
	mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	mat.set_shader_parameter("normal_depth", 1.05)
	mat.set_shader_parameter("roughness_val", 0.85)
	mat.set_shader_parameter("specular_val", 0.12)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(cell_w, 96.0) * PX
	mi.mesh = q
	mi.material_override = mat
	mi.position = foot + Vector3(0.0, PlayerController.FEET_OFFSET_PX * PX, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	stage.add_child(mi)


## 平台边：石栏外就是云海和远山
static func build_lookout(stage: Node3D, kit: MountainKit) -> void:
	var floor_box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(40.0, 0.5, 16.0)
	floor_box.mesh = bm
	floor_box.position = Vector3(0.0, -0.25, 4.0)
	floor_box.material_override = MountainKit.world_material("wd2_paving", 3, Color.WHITE)
	stage.add_child(floor_box)
	kit.rail(Vector3(-13.0, 0.0, -3.6), Vector3(13.0, 0.0, -3.6))
	GlbLoader.instantiate_glb("fol_pine_gnarled.glb", stage, Vector3(-6.2, 0.0, -2.2))


## 远山两层、云海两层，按画面从远到近排
static func backdrop(stage: Node3D, base_y: float, z: float) -> void:
	for l: Array in [["wd2_far_ridge_b", 0.0, 4.5, 0.052, 0.0], ["wd2_far_ridge_a", 4.0, 0.0, 0.036, 0.31], ["wd2_cloud_sea_a", 10.0, -3.0, 0.034, 0.1], ["wd2_cloud_sea_b", 15.0, -4.5, 0.030, 0.6]]:
		var tex := TextureLoader.load_tex(String(l[0]) + "_albedo.png")
		var h := float(tex.get_height()) * float(l[3])
		var mi := _card(stage, l[0], Vector3(0.0, base_y + float(l[2]) + h * 0.5, z + float(l[1])), Vector2(90.0, h))
		var m := mi.material_override as StandardMaterial3D
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.normal_enabled = false
		m.uv1_scale = Vector3(90.0 / (float(tex.get_width()) * float(l[3])), 1.0, 1.0)
		m.uv1_offset = Vector3(l[4], 0.0, 0.0)
		m.render_priority = int(l[1]) - 20
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _flat(prefix: String, repeat: Vector2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = TextureLoader.load_tex(prefix + "_albedo.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(repeat.x, repeat.y, 1.0)
	m.roughness = 0.9
	if ResourceLoader.exists("res://assets/textures/%s_normal.png" % prefix):
		m.normal_enabled = true
		m.normal_texture = TextureLoader.load_tex(prefix + "_normal.png")
	return m


static func _card(stage: Node3D, prefix: String, pos: Vector3, size: Vector2, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.position = pos
	mi.rotation_degrees = rot
	var m := _flat(prefix, Vector2.ONE)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	stage.add_child(mi)
	return mi
