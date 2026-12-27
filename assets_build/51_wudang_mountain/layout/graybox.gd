extends SceneTree
## 布局灰模：用游戏默认跟随镜头（22.8 m、俯角 19°、FOV 26）看布局。
## godot --path <空工程> -s graybox.gd --resolution 1280x720 -- <layout.json> <godot 工程目录> <输出目录>
var root3: Node3D
var proj := ""
var trees := {} # 树的模型，读一次反复摆

func _initialize() -> void:
	_go()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	proj = a[1]
	var maps: Array = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	for m in maps:
		root3 = Node3D.new()
		root.add_child(root3)
		_light()
		for it in m["items"]:
			_item(it)
		var hero := _sprite(true)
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
			var look := h + Vector3(0, 1.1, 0)
			var p := deg_to_rad(19.0)
			cam.look_at_from_position(look + Vector3(0, sin(p), cos(p)) * 22.8, look)
			for f in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.save_png("%s/view_%s_%d.png" % [a[2], m["id"], i])
			i += 1
		root3.free()
	quit()

func _light() -> void:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-48, 38, 0)
	s.shadow_enabled = true
	s.directional_shadow_max_distance = 90.0
	s.light_energy = 1.15
	root3.add_child(s)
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
	e.fog_depth_begin = 30.0
	e.fog_depth_end = 75.0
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

func _sprite(hero: bool, id: String = "") -> Sprite3D:
	var f := "swordsman_walk_sheet.png" if hero else ((id if id != "" else "npc_wudang_disciple") + "_sheet.png")
	var path := proj + "/assets/textures/" + f
	if hero and not FileAccess.file_exists(path):
		path = proj + "/assets/textures/swordsman_sheet.png"
	var s := Sprite3D.new()
	var img := Image.load_from_file(path)
	s.texture = ImageTexture.create_from_image(img)
	s.pixel_size = 0.0175
	s.region_enabled = true
	s.region_rect = Rect2(0, 288 if hero else 0, 64, 96)
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	return s

## 按 grid 高度铺一张起伏的地面（2 米一格，从 -46,-48 起）
func _ground(g: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in g.size() - 1:
		for i in (g[0] as Array).size() - 1:
			var v := func(a: int, b: int) -> Vector3: return Vector3(-46 + a * 2, g[b][a], -48 + b * 2)
			for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				st.add_vertex(v.call(i + q[0], j + q[1]))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat("6b8a4e")
	root3.add_child(mi)

func _poly(pts: Array, y: float, c: String) -> void:
	var p := CSGPolygon3D.new()
	var v := PackedVector2Array()
	for q in pts:
		v.append(Vector2(q[0], q[1]))
	p.polygon = v
	p.depth = 3.0
	p.rotation_degrees.x = 90.0
	p.position.y = y - 3.0
	p.material = _mat(c)
	root3.add_child(p)

func _item(o: Dictionary) -> void:
	match o["k"]:
		"ground": _ground(o.grid)
		"poly": _poly(o.pts, o.y, o.c)
		"trail", "stream":
			var pts: Array = o.pts
			var total := 0.0
			for i in pts.size() - 1:
				total += Vector2(pts[i][0], pts[i][1]).distance_to(Vector2(pts[i + 1][0], pts[i + 1][1]))
			var gone := 0.0
			for i in pts.size() - 1:
				var a := Vector2(pts[i][0], pts[i][1])
				var b := Vector2(pts[i + 1][0], pts[i + 1][1])
				var n := int(a.distance_to(b) / 0.35)
				for j in n:
					var q := a.lerp(b, float(j) / n)
					if o.has("gap") and q.distance_to(Vector2(o.gap[0], o.gap[1])) < 2.3: # 桥底下不铺土
						continue
					var y: float = o.y if o["k"] == "stream" else lerpf(o.y0, o.y1, (gone + a.distance_to(q)) / total)
					_cyl(q.x, q.y, y - 2.0, y + 0.02, o.w * 0.5, "6f9a98" if o["k"] == "stream" else o.c)
				gone += a.distance_to(b)
		"gate2":
			for sx in [-1.3, 1.3]:
				_box(o.x + sx - 0.12, o.x + sx + 0.12, o.y0, o.y0 + 2.5, o.z - 0.12, o.z + 0.12, "7c5a3c")
			_box(o.x - 1.9, o.x + 1.9, o.y0 + 2.4, o.y0 + 2.7, o.z - 0.7, o.z + 0.7, "a08a55")
			for i in 14:
				var x: float = o.x + (-6.0 + i * 0.35 if i < 7 else 1.7 + (i - 7) * 0.35 + 0.0)
				_box(x, x + 0.12, o.y0, o.y0 + 1.1, o.z - 0.05, o.z + 0.05, "8a6a48")
		"bridge": _box(o.x - o.l * 0.5, o.x + o.l * 0.5, o.y0 - 0.25, o.y0, o.z - o.w * 0.5, o.z + o.w * 0.5, "7c5a3c" if o.log else "a9aca3")
		"hut":
			for sx in [-1.3, 1.3]:
				_box(o.x + sx - 0.1, o.x + sx + 0.1, o.y0, o.y0 + 2.0, o.z + 0.9, o.z + 1.1, "7c5a3c")
			_box(o.x - 1.5, o.x + 1.5, o.y0, o.y0 + 2.0, o.z - 1.2, o.z - 1.0, "8a6a48")
			_roof(o.x - 2.0, o.x + 2.0, o.z - 1.6, o.z + 1.6, o.y0 + 2.0, 1.1)
		"post":
			_box(o.x - 0.07, o.x + 0.07, o.y0, o.y0 + 1.7, o.z - 0.07, o.z + 0.07, "7c5a3c")
			_box(o.x - 0.6, o.x + 0.6, o.y0 + 1.1, o.y0 + 1.5, o.z + 0.07, o.z + 0.12, "b08a5a")
		"herb":
			for i in 5:
				_cyl(o.x + cos(i * 1.3) * 0.35, o.z + sin(i * 1.3) * 0.25, o.y0, o.y0 + 0.4, 0.1, {"lotus": "f4f4ff", "snake": "e0b23c", "wood": "c86a4a"}[o.kind])
		"box": _box(o.x0, o.x1, o.y0, o.y1, o.z0, o.z1, o.c)
		"stairs":
			var n := int(round((o.yt - o.yb) / 0.15))
			for i in n:
				var z1: float = lerpf(o.zb, o.zt, float(i) / n)
				_box(o.x0, o.x1, o.yb - 0.4, lerpf(o.yb, o.yt, float(i + 1) / n), o.zt, z1, "b4b6ac" if i % 2 == 0 else "9fa299")
		"house":
			var ov: float = o.over
			_box(o.x0, o.x1, o.y0, o.y0 + o.h, o.z0, o.z1, "d3c7ae")
			var bays := int(round((o.x1 - o.x0) / 2.6))
			for i in bays + 1:
				var x: float = lerpf(o.x0, o.x1, float(i) / bays)
				_box(x - 0.16, x + 0.16, o.y0, o.y0 + o.h, o.z1 - 0.1, o.z1 + 0.25, "7c4a34")
			for i in bays:
				var x: float = lerpf(o.x0, o.x1, (i + 0.5) / bays)
				_box(x - 0.85, x + 0.85, o.y0 + (0.0 if i == bays / 2 else 0.9), o.y0 + o.h * 0.68, o.z1, o.z1 + 0.06, "8a5a40")
			_roof(o.x0 - ov, o.x1 + ov, o.z0 - ov, o.z1 + ov + 0.4, o.y0 + o.h, 1.5 if o.two else 2.4)
			if o.two:
				_box(o.x0 + 2, o.x1 - 2, o.y0 + o.h + 0.6, o.y0 + o.h + 2.6, o.z0 + 1.2, o.z1 - 1.2, "a5573f")
				_roof(o.x0 + 0.8, o.x1 - 0.8, o.z0 + 0.2, o.z1 - 0.2, o.y0 + o.h + 2.6, 2.6)
		"rail":
			var l := Vector2(o.x1 - o.x0, o.z1 - o.z0).length()
			_box(minf(o.x0, o.x1) - 0.08, maxf(o.x0, o.x1) + 0.08, o.y0, o.y0 + 0.62, minf(o.z0, o.z1) - 0.08, maxf(o.z0, o.z1) + 0.08, "d0d1c6")
			var n := maxi(1, int(round(l / 1.8)))
			for i in n + 1:
				var x: float = lerpf(o.x0, o.x1, float(i) / n)
				var z: float = lerpf(o.z0, o.z1, float(i) / n)
				_box(x - 0.13, x + 0.13, o.y0, o.y0 + 0.95, z - 0.13, z + 0.13, "e2e2d8")
		"cliff": # 用现成的石崖模型，拉到布局里的大小
			if not trees.has("kit"):
				var doc := GLTFDocument.new()
				var gs := GLTFState.new()
				if doc.append_from_file(proj + "/assets/models/wd_kit.glb", gs) == OK:
					trees["kit"] = doc.generate_scene(gs)
			var src := (trees["kit"] as Node).find_child(o.part, true, false) as MeshInstance3D
			var c := MeshInstance3D.new()
			c.mesh = src.mesh
			var bb := src.mesh.get_aabb()
			c.scale = Vector3(o.w / bb.size.x, o.h / bb.size.y, o.d / bb.size.z)
			c.position = Vector3(o.x, o.y0, o.z) - (bb.position + Vector3(bb.size.x, 0, bb.size.z) * 0.5) * c.scale
			root3.add_child(c)
		"rock":
			for i in 3:
				var k := 1.0 - i * 0.24
				var dx := (i - 1) * 0.5
				_box(o.x - o.w * 0.5 * k + dx, o.x + o.w * 0.5 * k + dx, o.y0, o.y0 + o.h * (i + 1) / 3.0, o.z - o.d * 0.5 * k, o.z + o.d * 0.5 * k, ["7d7a70", "878478", "8f9a7a"][i])
		"path":
			var pts: Array = o.pts
			for i in pts.size() - 1:
				for j in 12:
					var x: float = lerpf(pts[i][0], pts[i + 1][0], j / 11.0)
					var z: float = lerpf(pts[i][1], pts[i + 1][1], j / 11.0)
					_cyl(x, z, o.y - 0.1, o.y, o.w * 0.5, o.c)
		"disc":
			_cyl(o.x, o.z, 0.0, o.y, o.r, "e4e4da")
			var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
			for py in 256:
				for px in 256:
					var u := (px - 127.5) / 118.0
					var v := (py - 127.5) / 118.0
					if u * u + v * v > 1.0: continue
					var dark := v > 0.0
					if (u - 0.5) * (u - 0.5) + v * v < 0.25: dark = true
					if (u + 0.5) * (u + 0.5) + v * v < 0.25: dark = false
					if (u - 0.5) * (u - 0.5) + v * v < 0.02: dark = false
					if (u + 0.5) * (u + 0.5) + v * v < 0.02: dark = true
					img.set_pixel(px, py, Color("3c4346") if dark else Color("f2f2ea"))
			var q := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(o.r * 2, o.r * 2)
			q.mesh = pm
			var mt := _mat("ffffff")
			mt.albedo_texture = ImageTexture.create_from_image(img)
			mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			q.material_override = mt
			q.position = Vector3(o.x, o.y + 0.02, o.z)
			root3.add_child(q)
		"gate":
			var w: float = o.w
			for px in [-0.5, -0.27, 0.27, 0.5]:
				var tall: float = o.h if absf(px) < 0.4 else o.h - 1.2
				_box(o.x + w * px - 0.27, o.x + w * px + 0.27, 0, tall, o.z - 0.27, o.z + 0.27, "d8d8cc")
				_box(o.x + w * px - 0.5, o.x + w * px + 0.5, 0, 0.8, o.z - 0.6, o.z + 0.6, "c4c5b9")
			_box(o.x - w * 0.27, o.x + w * 0.27, o.clear, o.clear + 1.1, o.z - 0.16, o.z + 0.16, "c9cabd")
			_box(o.x - 1.7, o.x + 1.7, o.clear + 0.15, o.clear + 0.95, o.z + 0.16, o.z + 0.2, "3b4245")
			var l := Label3D.new()
			l.text = "山当武"
			l.font_size = 96
			l.pixel_size = 0.0085
			l.outline_size = 0
			l.modulate = Color("e6cf94")
			l.position = Vector3(o.x, o.clear + 0.55, o.z + 0.24)
			root3.add_child(l)
			for sx in [-1, 1]:
				_box(o.x + sx * w * 0.385 - w * 0.115, o.x + sx * w * 0.385 + w * 0.115, o.clear - 0.9, o.clear - 0.1, o.z - 0.14, o.z + 0.14, "c9cabd")
		"pavilion":
			var hw: float = o.w * 0.5
			_box(o.x - hw - 0.3, o.x + hw + 0.3, o.y0, o.y0 + 0.25, o.z - hw - 0.3, o.z + hw + 0.3, "dcdcd2")
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_box(o.x + sx * hw - 0.14, o.x + sx * hw + 0.14, o.y0, o.y0 + o.h, o.z + sz * hw - 0.14, o.z + sz * hw + 0.14, "7c4a34")
			_roof(o.x - hw - 0.8, o.x + hw + 0.8, o.z - hw - 0.8, o.z + hw + 0.8, o.y0 + o.h, 2.0)
		"cloud": _box(o.x0 - 1, o.x1 + 12, o.y - 0.2, o.y, o.z0, o.z1, "e8ece8")
		"fall": _box(o.x - o.w * 0.5, o.x + o.w * 0.5, o.y0, o.y1, o.z - 0.3, o.z, "a9c6cc")
		"prop": _box(o.x - o.w * 0.5, o.x + o.w * 0.5, o.get("y0", 0.0), o.get("y0", 0.0) + o.h, o.z - o.d * 0.5, o.z + o.d * 0.5, o.c)
		"person":
			if o.get("hero", false): return
			var s := _sprite(false, o.get("id", ""))
			s.position = Vector3(o.x, o.get("y0", 0.08) + 0.77, o.z)
			root3.add_child(s)
		"tree":
			if not trees.has(o.t):
				var doc := GLTFDocument.new()
				var gs := GLTFState.new()
				if doc.append_from_file(proj + "/assets/models/" + o.t + ".glb", gs) == OK:
					trees[o.t] = doc.generate_scene(gs)
			if trees.has(o.t):
				var n := (trees[o.t] as Node3D).duplicate() as Node3D
				n.position = Vector3(o.x, o.y0, o.z)
				n.rotation_degrees.y = fmod(absf(o.x * 47.0 + o.z * 31.0), 360.0)
				root3.add_child(n)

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
