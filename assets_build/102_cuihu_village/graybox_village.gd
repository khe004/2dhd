extends SceneTree
## 翠湖扩建粗模：用游戏默认跟随镜头（22.8 m、俯角 19°、FOV 26）截图。房子和植物先用现成模型站位。
## godot --path <空工程> -s graybox_village.gd --resolution 1280x720 -- <village.json> <godot 工程目录> <输出目录>
var world: Node3D
var proj := ""
var lib := {}
var data: Dictionary

func _initialize() -> void:
	_go()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	proj = a[1]
	data = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	world = Node3D.new()
	root.add_child(world)
	_light()
	_terrain()
	_buildings()
	for p in data.plants:
		var n := _model(p.t, Vector3(p.x, p.y, p.z), p.s)
		if n: n.rotation_degrees.y = fmod(absf(p.x * 47.0 + p.z * 31.0), 360.0)
	var hero := _sprite("swordsman", 3)
	world.add_child(hero)
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.far = 200.0
	world.add_child(cam)
	cam.current = true
	var i := 0
	for v in data.views:
		var extra: Array[Node] = []
		for q in v[4]:
			var s := _sprite(q[0], int(q[3]))
			s.position = Vector3(q[1], q[4] + 0.77, q[2])
			world.add_child(s)
			extra.append(s)
		var h := Vector3(v[1], v[3], v[2])
		hero.position = h + Vector3(0, 0.77, 0)
		var look := h + Vector3(0, 1.1, 0)
		var p := deg_to_rad(19.0)
		cam.look_at_from_position(look + Vector3(0, sin(p), cos(p)) * 22.8, look)
		for f in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/village_%d.png" % [a[2], i])
		for s in extra: s.free()
		i += 1
	quit()

func _light() -> void:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-48, 38, 0)
	s.shadow_enabled = true
	s.directional_shadow_max_distance = 90.0
	s.light_energy = 1.15
	world.add_child(s)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("c9d2c8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c4ccd0")
	e.ambient_light_energy = 0.55
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("c9d2c8")
	e.fog_depth_begin = 32.0
	e.fog_depth_end = 80.0
	we.environment = e
	world.add_child(we)

func _mat(c: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = 1.0
	return m

func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: Array = data.h
	for j in h.size():
		for i in (h[0] as Array).size():
			st.set_color(Color(data.c[j][i]).srgb_to_linear())
			st.add_vertex(Vector3(data.x0 + i * data.step, h[j][i], data.z0 + j * data.step))
	var w: int = h[0].size()
	for j in h.size() - 1:
		for i in w - 1:
			var k := j * w + i
			for q in [k, k + 1, k + w + 1, k, k + w + 1, k + w]: st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat("ffffff")
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	world.add_child(mi)
	_box(Vector3(-5, -0.05, 0), Vector3(160, 0.1, 90), "5f9ba0") # 湖面
	for q in [[7.0, 17.6, 3.2, 1.0], [-15.0, 17.0, 2.4, 0.8], [26.0, 18.4, 2.8, 0.9]]:
		var c := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		c.mesh = s
		c.scale = Vector3(q[2], 0.35, q[3])
		c.position = Vector3(q[0], 0, q[1])
		c.material_override = _mat("68874c")
		world.add_child(c)
	var f: Array = data.fall
	_box(Vector3(f[0], f[2] * 0.5, f[1] + 0.9), Vector3(2.0, f[2], 0.3), "cfe3e6") # 瀑布
	var bk: Array = data.brook
	var w2 := SurfaceTool.new()
	w2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in bk.size() - 1:
		var p0 := Vector3(f[0], bk[i][1], bk[i][0])
		var p1 := Vector3(f[0], bk[i + 1][1], bk[i + 1][0])
		var r := Vector3(1.7, 0, 0)
		for v in [p0 - r, p1 - r, p1 + r, p0 - r, p1 + r, p0 + r]: w2.add_vertex(v)
	w2.generate_normals()
	var wm := MeshInstance3D.new()
	wm.mesh = w2.commit()
	wm.material_override = _mat("8fbcc2")
	(wm.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	world.add_child(wm)

func _box(c: Vector3, s: Vector3, col: String, yaw: float = 0.0, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.material_override = _mat(col)
	mi.position = c
	mi.rotation_degrees.y = yaw
	(parent if parent else world).add_child(mi)

func _roof(c: Vector3, w: float, d: float, h: float, col: String) -> void:
	var mi := MeshInstance3D.new()
	var p := PrismMesh.new()
	p.size = Vector3(d, h, w)
	mi.mesh = p
	mi.rotation_degrees.y = 90.0
	mi.position = c + Vector3(0, h * 0.5, 0)
	mi.material_override = _mat(col)
	world.add_child(mi)

func _shed(x: float, y: float, z: float, w: float, d: float, h: float, col: String, back: bool) -> void:
	for sx in [-0.5, 0.0, 0.5]:
		for sz in [-0.5, 0.5]:
			_box(Vector3(x + sx * w, y + h * 0.5, z + sz * d), Vector3(0.18, h, 0.18), "7c5a3c")
	if back: _box(Vector3(x, y + h * 0.5, z - d * 0.5), Vector3(w, h, 0.12), "8a6a48")
	_roof(Vector3(x, y + h, z), w + 1.0, d + 1.2, 1.2, col)

func _model(id: String, pos: Vector3, s: float = 1.0) -> Node3D:
	if not lib.has(id):
		var doc := GLTFDocument.new()
		var gs := GLTFState.new()
		lib[id] = doc.generate_scene(gs) if doc.append_from_file(proj + "/assets/models/" + id + ".glb", gs) == OK else null
		if lib[id] == null: push_error("缺模型 " + id)
	if lib[id] == null: return null
	var n := (lib[id] as Node3D).duplicate() as Node3D
	n.position = pos
	n.scale = Vector3.ONE * s
	world.add_child(n)
	return n

func _crag(part: String, x: float, z: float, y: float, w: float, h: float, d: float) -> void:
	if not lib.has("wd_kit"): _model("wd_kit", Vector3(0, -500, 0))
	var src := (lib["wd_kit"] as Node).find_child(part, true, false) as MeshInstance3D
	var bb := src.mesh.get_aabb()
	var c := MeshInstance3D.new()
	c.mesh = src.mesh
	c.scale = Vector3(w / bb.size.x, h / bb.size.y, d / bb.size.z)
	c.position = Vector3(x, y, z) - (bb.position + Vector3(bb.size.x, 0, bb.size.z) * 0.5) * c.scale
	world.add_child(c)

func _sprite(id: String, row: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(Image.load_from_file(proj + "/assets/textures/" + id + "_sheet.png"))
	s.pixel_size = 0.0175
	s.region_enabled = true
	s.region_rect = Rect2(0, 96 * row, 64, 96)
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	return s

func _y(x: float, z: float) -> float:
	var i := clampi(int((x - data.x0) / data.step), 0, (data.h[0] as Array).size() - 1)
	return data.h[clampi(int((z - data.z0) / data.step), 0, (data.h as Array).size() - 1)][i]

func _buildings() -> void:
	# 原样保留的
	_model("teahouse", Vector3(4.2, 0.71, -1.4))
	_model("stone_arch_bridge", Vector3(-3.2, 0, 1.6))
	_model("waterside_dock_pier", Vector3(4.2, 0, 1.4))
	_box(Vector3(-0.08, 1.3, 0.86), Vector3(0.22, 1.2, 0.22), "8a5f3c")
	var b := _model("wooden_boat", Vector3(3.45, 0.05, 4.15))
	b.rotation_degrees.y = -24
	# 渔家、老屋
	for q in [["ly_house_a", 17.0, -2.2, 0.8], ["ly_house_c", 23.0, -3.4, 0.8], ["ly_house_a", 30.4, -0.6, 0.75], ["ly_house_c", -24.8, -3.0, 0.85]]:
		_model(q[0], Vector3(q[1], _y(q[1], q[2]) - 0.05, q[2]), q[3])
	_shed(-15, _y(-15, -4), -4, 5.4, 2.6, 2.3, "8d7a4e", true) # 马棚
	_shed(-38, _y(-38, -1.4), -1.4, 2.8, 2.2, 2.4, "5a6468", false) # 歇脚亭
	var ty := _y(-16.4, -16.4)
	_box(Vector3(-16.4, ty + 0.8, -16.6), Vector3(1.8, 1.6, 1.4), "a5573f")
	_roof(Vector3(-16.4, ty + 1.6, -16.6), 2.6, 2.2, 0.9, "4d5f68")
	for z in [-1.3, 2.5]: _box(Vector3(-44.2, 2.2, z), Vector3(0.36, 3.2, 0.36), "7c4a34") # 村口木牌坊
	_box(Vector3(-44.2, 3.3, 0.6), Vector3(0.24, 0.5, 4.6), "8b5a3a")
	for sx in [-1, 1]: _box(Vector3(-44.2 + sx * 0.45, 3.95, 0.6), Vector3(1.1, 0.14, 5.4), "4d5f68")
	# 渡口：栈桥、横头、客船
	_box(Vector3(26, 0.66, 8.3), Vector3(2.4, 0.16, 7.0), "9a7148")
	_box(Vector3(26, 0.66, 11.0), Vector3(7.0, 0.16, 2.0), "9a7148")
	for x in [22.8, 24.9, 27.1, 29.2]:
		_box(Vector3(x, 0.4, 11.9), Vector3(0.2, 1.9, 0.2), "6f4f34")
	for z in [6.5, 9.0]:
		for x in [24.9, 27.1]: _box(Vector3(x, 0.3, z), Vector3(0.18, 1.4, 0.18), "6f4f34")
	var big := _model("wooden_boat", Vector3(31.8, 0.1, 9.6), 2.5)
	big.rotation_degrees.y = 82
	_box(Vector3(31.9, 1.55, 9.6), Vector3(2.6, 1.3, 1.5), "a58a55", -8)
	_roof(Vector3(31.9, 2.15, 9.6), 3.2, 2.1, 0.5, "7d6a4c")
	var small := _model("wooden_boat", Vector3(20.6, 0.05, 9.4), 1.1)
	small.rotation_degrees.y = 60
	_model("wooden_boat", Vector3(13.6, 0.05, 6.4), 1.0).rotation_degrees.y = -70
	# 药箱、镖车
	for q in [[24.0, 4.2, 0], [24.6, 4.4, 0], [24.3, 4.3, 0.5], [-21.4, 1.0, 0], [-16.2, 0.4, 0], [-15.6, 0.6, 0], [-13.4, -1.2, 0]]:
		_model("prop_crate", Vector3(q[0], 0.68 + q[2], q[1]))
	for q in [[21.4, 2.0], [28.4, 2.2], [-12.6, -1.4]]: _model("prop_barrel", Vector3(q[0], 0.68, q[1]), 1.2)
	_box(Vector3(-19.7, 1.35, 1.3), Vector3(2.4, 0.14, 1.2), "8a5f3c")
	for x in [-20.3, -19.0]: _box(Vector3(x, 1.1, 1.95), Vector3(0.86, 0.86, 0.1), "5f452d", 0)
	_box(Vector3(-17.8, 1.2, 1.3), Vector3(1.6, 0.08, 0.08), "6f4f34")
	for x in [-20.4, -19.8, -19.2]: _model("prop_crate", Vector3(x, 1.42, 1.3), 0.95)
	# 篱笆、菜地、听水石、独木桥
	for i in 5: _model("prop_fence_seg", Vector3(-35.0 + i * 1.5, 0.66, 5.0))
	for i in 5: _box(Vector3(-32.2, 0.72, 5.9 + i * 0.75), Vector3(5.6, 0.2, 0.4), "7a5c3c")
	for i in 4: _model("prop_fence_seg", Vector3(15.0 + i * 1.5, 0.66, 1.0) if i != 1 else Vector3(0, -99, 0))
	_box(Vector3(-8.6, 0.68, -5.5), Vector3(3.8, 0.14, 2.4), "a9aca0", 6)
	_box(Vector3(-3.6, data.log - 0.1, -16.4), Vector3(5.6, 0.22, 1.1), "7c5a3c")
	# 石崖：瀑布两边，北坡几处
	for q in [["WK_Cliff_A", -7.0, -12.4, 0.2, 5.0, 4.6, 2.6], ["WK_Cliff_A", -0.6, -12.2, 0.0, 4.4, 4.7, 2.6], ["WK_Cliff_B", 5.4, -20.5, 3.6, 9.0, 7.0, 4.0], ["WK_Cliff_B", -10.5, -22.0, 3.6, 9.0, 7.5, 4.0], ["WK_Cliff_A", 15.0, -16.4, 3.4, 8.0, 5.0, 3.6], ["WK_Cliff_B", 24.0, -19.0, 3.6, 9.0, 7.0, 4.4], ["WK_Cliff_A", -27.0, -18.0, 3.6, 8.0, 5.6, 4.2], ["WK_Cliff_A", -37.0, -14.5, 3.0, 7.0, 5.0, 3.8], ["WK_Cliff_A", 34.0, -12.0, 2.0, 7.0, 5.0, 3.8], ["WK_Boulder_A", -10.6, 5.6, 0.4, 1.8, 1.0, 1.2], ["WK_Boulder_A", 21.4, 5.9, 0.2, 2.0, 1.0, 1.3], ["WK_Boulder_A", 9.6, 3.2, 0.2, 1.4, 0.9, 1.0]]:
		_crag(q[0], q[1], q[2], q[3] - 0.6, q[4], q[5] + 0.6, q[6])
