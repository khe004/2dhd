extends SceneTree
## 洛阳布局灰模：用游戏默认跟随镜头（22.8 m、俯角 19°、FOV 26）看布局。镜头和基本件沿用 51_wudang_mountain/layout/graybox.gd。
## godot --path <空工程> -s graybox.gd --resolution 1280x720 -- <layout.json> <仓库根目录> <输出目录>
var root3: Node3D
var repo := ""
var proj := ""
var glbs := {}
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_go()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	repo = a[1]
	proj = repo + "/demos/godot-cuihu"
	var maps: Array = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	for m in maps:
		root3 = Node3D.new()
		root.add_child(root3)
		rng.seed = 60
		_light()
		var bd: Array = m["bounds"]
		for it in m["items"]:
			if it["k"] == "box": # 贴着图边的地面和墙往外多铺一段，边上不露底
				if it.x0 <= bd[0]: it.x0 -= 16.0
				if it.x1 >= bd[1]: it.x1 += 16.0
				if it.z1 >= bd[3]: it.z1 += 14.0
			_item(it)
		var hero := _sprite("swordsman_sheet", 3)
		root3.add_child(hero)
		var cam := Camera3D.new()
		cam.fov = 26.0
		cam.far = 200.0
		root3.add_child(cam)
		cam.current = true
		var i := 0
		for v in m["views"]:
			var h := Vector3(v[1], v[3], v[2])
			hero.position = h + Vector3(0, 0.77, 0)
			var tilt: bool = v.size() > 4
			var look := h + (Vector3(0, 6.3, -12.0) if tilt else Vector3(0, 1.1, 0))
			var p := deg_to_rad(2.0 if tilt else 19.0)
			cam.look_at_from_position(look + Vector3(0, sin(p), cos(p)) * (38.0 if tilt else 22.8), look)
			for f in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/view_%s_%d.png" % [a[2], m["id"], i])
			i += 1
		root3.free()
	quit()

func _light() -> void:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-48, 38, 0)
	s.shadow_enabled = true
	s.directional_shadow_max_distance = 90.0
	s.light_energy = 1.2
	s.light_color = Color("fff1d8")
	root3.add_child(s)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("d6d8c6")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d2cdbf")
	e.ambient_light_energy = 0.55
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("d6d8c6")
	e.fog_depth_begin = 45.0
	e.fog_depth_end = 120.0
	we.environment = e
	root3.add_child(we)

func _mat(c: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = 1.0
	return m

func _box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, c: String) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(x1 - x0, y1 - y0, z1 - z0)
	mi.mesh = b
	mi.material_override = _mat(c)
	mi.position = Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5
	root3.add_child(mi)

func _roof(x0: float, x1: float, z0: float, z1: float, y: float, h: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zc := (z0 + z1) * 0.5
	var ins := (z1 - z0) * 0.3
	var a := Vector3(x0, y, z1); var b := Vector3(x1, y, z1); var c := Vector3(x1, y, z0); var d := Vector3(x0, y, z0)
	var r0 := Vector3(x0 + ins, y + h, zc); var r1 := Vector3(x1 - ins, y + h, zc)
	for t in [[a, r0, r1], [a, r1, b], [c, r1, r0], [c, r0, d], [b, r1, c], [d, r0, a]]:
		for p in t:
			st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat("4d5f68")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	root3.add_child(mi)

func _sprite(sheet: String, row: int = 0) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(Image.load_from_file(proj + "/assets/textures/" + sheet + ".png"))
	s.pixel_size = 0.0175
	s.region_enabled = true
	s.region_rect = Rect2(0, row * 96, 64, 96)
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	return s

## 匾额直接用已有的书法字贴图，高度放大到 want_h
func _plaque(sign_name: String, pos: Vector3, want_h: float) -> void:
	if sign_name == "":
		return
	for d in ["12_luoyang", "17_luoyang_north", "18_luoyang_east", "21_luoyang_west"]:
		var path := "%s/assets_build/%s/textures/%s_albedo.png" % [repo, d, sign_name]
		if not FileAccess.file_exists(path):
			continue
		var img := Image.load_from_file(path)
		var w := want_h * img.get_width() / float(img.get_height())
		_box(pos.x - w * 0.5 - 0.06, pos.x + w * 0.5 + 0.06, pos.y - want_h * 0.5 - 0.06, pos.y + want_h * 0.5 + 0.06, pos.z - 0.08, pos.z, "3a2c22")
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(w, want_h)
		q.mesh = qm
		var mt := _mat("ffffff")
		mt.albedo_texture = ImageTexture.create_from_image(img)
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		q.material_override = mt
		q.position = pos + Vector3(0, 0, 0.02)
		root3.add_child(q)
		return
	push_error("找不到匾额贴图 " + sign_name)

func _glb(id: String, pos: Vector3, yaw: float, k: float = 1.0) -> void:
	if not glbs.has(id):
		var doc := GLTFDocument.new()
		var gs := GLTFState.new()
		if doc.append_from_file(proj + "/assets/models/" + id + ".glb", gs) != OK:
			push_error("读不到 " + id)
			return
		glbs[id] = doc.generate_scene(gs)
	var n := (glbs[id] as Node3D).duplicate() as Node3D
	n.position = pos
	n.rotation_degrees.y = yaw
	n.scale = Vector3.ONE * k
	root3.add_child(n)

func _lantern(x: float, y: float, z: float) -> void:
	_box(x - 0.17, x + 0.17, y - 0.42, y, z - 0.17, z + 0.17, "b8402e")

func _house(o: Dictionary) -> void:
	var ov: float = o.over
	var top: float = o.y0 + o.h
	_box(o.x0, o.x1, o.y0, top, o.z0, o.z1, o.tone)
	var bays := maxi(3, int(round((o.x1 - o.x0) / 2.4)))
	if bays % 2 == 0:
		bays += 1
	for i in bays + 1:
		var x: float = lerpf(o.x0, o.x1, float(i) / bays)
		_box(x - 0.14, x + 0.14, o.y0, top, o.z1 - 0.1, o.z1 + 0.2, "70452f")
	var half: float = (o.x1 - o.x0) / bays * 0.5 - 0.2
	for i in bays:
		var x: float = lerpf(o.x0, o.x1, (i + 0.5) / bays)
		var mid: bool = i == bays / 2
		var dark: bool = mid or o.open
		_box(x - half, x + half, o.y0 + (0.0 if dark else 0.85), o.y0 + 2.2, o.z1, o.z1 + 0.06, "4a3024" if dark else "e2d3a6")
		if not dark:
			for g in 3:
				_box(x - half, x + half, o.y0 + 1.15 + g * 0.35, o.y0 + 1.2 + g * 0.35, o.z1 + 0.06, o.z1 + 0.09, "7a5238")
	_roof(o.x0 - ov, o.x1 + ov, o.z0 - ov, o.z1 + ov, top, 1.4 if o.two else 2.4)
	if o.two:
		_box(o.x0 + 0.7, o.x1 - 0.7, top + 0.4, top + 2.8, o.z0 + 0.6, o.z1 - 0.5, "c8b48f")
		for i in bays:
			var x: float = lerpf(o.x0 + 0.7, o.x1 - 0.7, (i + 0.5) / bays)
			_box(x - half * 0.8, x + half * 0.8, top + 1.3, top + 2.4, o.z1 - 0.5, o.z1 - 0.44, "e2d3a6")
		_roof(o.x0 - 0.1, o.x1 + 0.1, o.z0 - 0.2, o.z1 + 0.3, top + 2.8, 2.4)
	if o.get("awn", "") != "":
		for sx in [-1.0, 1.0]:
			var ax: float = lerpf(o.x0, o.x1, 0.5 + sx * 0.33)
			_slab(Vector3(ax, o.y0 + 2.45, o.z1 + 0.65), Vector3((o.x1 - o.x0) * 0.27, 0.06, 1.25), 20.0, o.awn)
	if o.sign != "":
		_plaque(o.sign, Vector3((o.x0 + o.x1) * 0.5, top + 0.12, o.z1 + ov + 0.12), 1.0 if o.sign == "ly_sign_wine" else 0.8)
		for sx in [-1.0, 1.0]:
			_lantern((o.x0 + o.x1) * 0.5 + sx * 2.0, top - 0.05, o.z1 + ov - 0.1)

func _item(o: Dictionary) -> void:
	match o["k"]:
		"box": _box(o.x0, o.x1, o.y0, o.y1, o.z0, o.z1, o.c)
		"house": _house(o)
		"stairsx":
			for i in 3:
				_box(minf(o.xt, lerpf(o.xb, o.xt, i / 3.0)), maxf(o.xt, lerpf(o.xb, o.xt, i / 3.0)), o.yb - 0.2, lerpf(o.yb, o.yt, (i + 1) / 3.0), o.z0, o.z1, "b4b6ac" if i % 2 == 0 else "9fa299")
		"banner":
			_box(o.x - 0.05, o.x + 0.05, o.y0, o.y0 + 3.1, o.z - 0.05, o.z + 0.05, "6a4a34")
			_box(o.x - 0.05, o.x + 0.75, o.y0 + 2.95, o.y0 + 3.02, o.z - 0.03, o.z + 0.03, "6a4a34")
			_plaque(o.sign, Vector3(o.x + 0.42, o.y0 + 2.3, o.z), 1.15)
		"lamp":
			_box(o.x - 0.2, o.x + 0.2, o.y0, o.y0 + 0.25, o.z - 0.2, o.z + 0.2, "a9aaa0")
			_box(o.x - 0.1, o.x + 0.1, o.y0 + 0.25, o.y0 + 0.6, o.z - 0.1, o.z + 0.1, "b9bab0")
			_box(o.x - 0.18, o.x + 0.18, o.y0 + 0.6, o.y0 + 0.92, o.z - 0.18, o.z + 0.18, "f0d28a")
			_box(o.x - 0.27, o.x + 0.27, o.y0 + 0.92, o.y0 + 1.05, o.z - 0.27, o.z + 0.27, "9a9b92")
		"plaque": _plaque(o.sign, Vector3(o.x, o.y, o.z), 0.6)
		"citygate":
			var z1: float = o.z + o.d * 0.5
			var z0: float = o.z - o.d * 0.5
			var w: float = o.w * 0.5
			var g: float = o.open * 0.5
			var clear: float = o.y0 + o.h * 0.72
			var top: float = o.y0 + o.h
			_box(o.x - w, o.x - g, o.y0 - 1.0, top, z0, z1, "868b88")
			_box(o.x + g, o.x + w, o.y0 - 1.0, top, z0, z1, "868b88")
			_box(o.x - g, o.x + g, clear, top, z0, z1, "868b88")
			_box(o.x - g, o.x + g, o.y0 - 1.0, clear, z0 + 0.2, z0 + 0.4, "2a2826" if o.d > 3.5 else "5e3428")
			for i in int(o.w / 1.1):
				var bx: float = o.x - w + 0.55 + i * 1.1
				_box(bx - 0.32, bx + 0.32, top, top + 0.45, z1 - 0.35, z1, "7b807d")
			_plaque(o.sign, Vector3(o.x, clear + (top - clear) * 0.5, z1 + 0.12), minf(0.95, (top - clear) * 0.8))
			if o.tower:
				_box(o.x - w * 0.72, o.x + w * 0.72, top, top + 2.6, z0 + 0.6, z1 - 0.8, "a5573f")
				for i in 6:
					var cx: float = lerpf(o.x - w * 0.72, o.x + w * 0.72, i / 5.0)
					_box(cx - 0.15, cx + 0.15, top, top + 2.6, z1 - 0.8, z1 - 0.55, "6a3626")
				_roof(o.x - w * 0.9, o.x + w * 0.9, z0 - 0.4, z1 + 0.3, top + 2.6, 1.2)
				_box(o.x - w * 0.55, o.x + w * 0.55, top + 3.4, top + 5.2, z0 + 1.0, z1 - 1.2, "a5573f")
				_roof(o.x - w * 0.75, o.x + w * 0.75, z0, z1, top + 5.2, 2.2)
		"paifang":
			for q in [-0.5, -0.29, 0.29, 0.5]:
				var tall: float = o.clear + (0.0 if absf(q) < 0.4 else -0.7)
				_box(o.x + o.w * q - 0.22, o.x + o.w * q + 0.22, 0, tall, o.z - 0.22, o.z + 0.22, "8a3b2c")
				_box(o.x + o.w * q - 0.4, o.x + o.w * q + 0.4, 0, 0.7, o.z - 0.4, o.z + 0.4, "b9bab0")
			_box(o.x - o.w * 0.29, o.x + o.w * 0.29, o.clear, o.clear + 0.85, o.z - 0.14, o.z + 0.14, "7a4a34")
			for sx in [-1.0, 1.0]:
				_box(o.x + sx * o.w * 0.395 - o.w * 0.105, o.x + sx * o.w * 0.395 + o.w * 0.105, o.clear - 1.2, o.clear - 0.7, o.z - 0.12, o.z + 0.12, "7a4a34")
				_roof(o.x + sx * o.w * 0.4 - 1.2, o.x + sx * o.w * 0.4 + 1.2, o.z - 0.7, o.z + 0.7, o.clear - 0.7, 0.6)
			_roof(o.x - o.w * 0.36, o.x + o.w * 0.36, o.z - 0.8, o.z + 0.8, o.clear + 0.85, 0.9)
			_plaque(o.sign, Vector3(o.x, o.clear + 0.43, o.z + 0.3), 0.8)
		"stall":
			_box(o.x - 1.5, o.x + 1.5, o.y0, o.y0 + 0.5, o.z, o.z + 0.75, "8a6244")
			for i in 5:
				_box(o.x - 1.4 + i * 0.58, o.x - 0.95 + i * 0.58, o.y0 + 0.5, o.y0 + 0.64, o.z + 0.12, o.z + 0.6, ["b5603c", "c8a050", "7f8d62", "a8503c", "d0c4a0"][i])
			for sx in [-1.5, 1.5]:
				_box(o.x + sx - 0.05, o.x + sx + 0.05, o.y0, o.y0 + 2.3, o.z + 0.7, o.z + 0.8, "6a4a34")
				_box(o.x + sx - 0.05, o.x + sx + 0.05, o.y0, o.y0 + 2.7, o.z - 1.2, o.z - 1.1, "6a4a34")
			_slab(Vector3(o.x, o.y0 + 2.5, o.z - 0.1), Vector3(3.6, 0.07, 2.3), 11.0, o.c)
			_plaque(o.sign, Vector3(o.x + 1.95, o.y0 + 1.75, o.z + 0.85), 0.85)
		"awning":
			_slab(Vector3((o.x0 + o.x1) * 0.5, o.y0 + o.h, (o.z0 + o.z1) * 0.5), Vector3(o.x1 - o.x0, 0.12, o.z1 - o.z0 + 0.3), 9.0, o.c)
			for x in [o.x0 + 0.2, o.x1 - 0.2]:
				for z in [o.z0 + 0.2, o.z1 - 0.2]:
					_box(x - 0.07, x + 0.07, o.y0, o.y0 + o.h, z - 0.07, z + 0.07, "6a4a34")
		"boat":
			_box(o.x - 2.6, o.x + 2.6, o.y, o.y + 0.55, o.z - 0.8, o.z + 0.8, "6f4f38")
			_box(o.x - 3.1, o.x - 2.6, o.y + 0.25, o.y + 0.75, o.z - 0.55, o.z + 0.55, "6f4f38")
			_box(o.x + 2.6, o.x + 3.1, o.y + 0.25, o.y + 0.75, o.z - 0.55, o.z + 0.55, "6f4f38")
			_box(o.x - 1.2, o.x + 1.2, o.y + 0.55, o.y + 1.35, o.z - 0.65, o.z + 0.65, "4a4a40")
		"laundry":
			for x in [o.x0, o.x1]:
				_box(x - 0.05, x + 0.05, o.y0, o.y0 + 2.0, o.z - 0.05, o.z + 0.05, "8a7a4a")
			_box(o.x0, o.x1, o.y0 + 1.9, o.y0 + 1.95, o.z - 0.03, o.z + 0.03, "8a7a4a")
			for i in 5:
				var x: float = lerpf(o.x0 + 0.5, o.x1 - 0.5, i / 4.0)
				_box(x - 0.36, x + 0.36, o.y0 + 0.85 + 0.15 * (i % 2), o.y0 + 1.9, o.z - 0.02, o.z + 0.02, ["5d7284", "d8cfb8", "a5673a", "d8cfb8", "7a8a80"][i])
		"vines":
			var x: float = o.x0
			while x < o.x1:
				var l := rng.randf_range(0.3, 1.5)
				if rng.randf() < 0.62:
					_box(x, x + 0.4, o.y - l, o.y + 0.08, o.z - 0.02, o.z + 0.06, ["5c7048", "6d8052", "4f6340"][rng.randi() % 3])
				x += 0.4
		"bed":
			var kinds := ["fol_tallgrass_clump", "fol_wildflower_gold", "fol_fern_small", "fol_bush_round", "fol_wildflower_white", "fol_tallgrass_clump", "fol_bush_sprawl"]
			for i in int(o.n):
				var k: String = kinds[rng.randi() % kinds.size()]
				if k.begins_with("fol_bush") and o.z1 - o.z0 < 1.0:
					k = "fol_tallgrass_clump"
				_glb(k, Vector3(rng.randf_range(o.x0, o.x1), o.y - 0.02, rng.randf_range(o.z0, o.z1)), rng.randf_range(0, 360), rng.randf_range(0.8, 1.1))
		"prop": _box(o.x - o.w * 0.5, o.x + o.w * 0.5, o.y0, o.y0 + o.h, o.z - o.d * 0.5, o.z + o.d * 0.5, o.c)
		"person":
			if o.get("hero", false): return
			var s := _sprite(o.id + "_sheet", int(o.row))
			s.position = Vector3(o.x, o.y0 + 0.79, o.z)
			root3.add_child(s)
		"stairs":
			var n := maxi(1, int(round((o.yt - o.yb) / 0.15)))
			for i in n:
				var z1: float = lerpf(o.zb, o.zt, float(i) / n)
				_box(o.x0, o.x1, o.yb - 0.4, lerpf(o.yb, o.yt, float(i + 1) / n), minf(o.zt, z1), maxf(o.zt, z1), "b4b6ac" if i % 2 == 0 else "9fa299")
		"rail":
			var l := Vector2(o.x1 - o.x0, o.z1 - o.z0).length()
			_box(minf(o.x0, o.x1) - 0.08, maxf(o.x0, o.x1) + 0.08, o.y0, o.y0 + 0.62, minf(o.z0, o.z1) - 0.08, maxf(o.z0, o.z1) + 0.08, "d0d1c6")
			var n := maxi(1, int(round(l / 1.8)))
			for i in n + 1:
				var x: float = lerpf(o.x0, o.x1, float(i) / n)
				var z: float = lerpf(o.z0, o.z1, float(i) / n)
				_box(x - 0.13, x + 0.13, o.y0, o.y0 + 0.95, z - 0.13, z + 0.13, "e2e2d8")
		"path":
			var pts: Array = o.pts
			for i in pts.size() - 1:
				for j in 12:
					var x: float = lerpf(pts[i][0], pts[i + 1][0], j / 11.0)
					var z: float = lerpf(pts[i][1], pts[i + 1][1], j / 11.0)
					_cyl(x, z, o.y - 0.1, o.y, o.w * 0.5, o.c)
		"tree": _glb(o.t, Vector3(o.x, o.y0, o.z), fmod(absf(o.x * 47.0 + o.z * 31.0), 360.0))

func _slab(c: Vector3, size: Vector3, tilt: float, col: String) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _mat(col)
	mi.position = c
	mi.rotation_degrees.x = tilt
	root3.add_child(mi)

func _cyl(x: float, z: float, y0: float, y1: float, r: float, c: String) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = y1 - y0
	mi.mesh = m
	mi.material_override = _mat(c)
	mi.position = Vector3(x, (y0 + y1) * 0.5, z)
	root3.add_child(mi)
