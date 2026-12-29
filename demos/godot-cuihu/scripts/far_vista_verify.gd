class_name FarVistaVerify
extends RefCounted

## 看板 #127 无头门禁：--verify-far-vista
## 远景：两张样板图都搭了出来、离镜头不超过可视距离、站在那里天边进得了画面、颜色跟着昼夜走；
## 前景：只在划定的范围里露、不挡侠客、演出时收起。画面本身另外截图看。

const ROAD := "T02_heifeng_road_proto"
const WUDANG := "S05_wudang_mountain"
## [图, 出生点, 站位列表（世界坐标）]
const PLACES := [
	[ROAD, "from_east", [Vector3(-12.2, 0.65, 1.7), Vector3(-6.6, 0.65, 2.3), Vector3(3.0, 0.65, 1.6), Vector3(11.0, 0.65, 1.8)]],
	[WUDANG, "from_moon_gate", [Vector3(53.4, 1.96, -17.0), Vector3(56.5, 1.96, -17.0), Vector3(53.4, 1.96, -12.3)]],
	["S05_wudang_wild", "from_yard", [Vector3(-19.0, 5.6, -23.0), Vector3(-15.0, 5.6, -23.0)]],
	["T01_watertown_proto", "default", [Vector3(-14.6, 4.2, -14.4), Vector3(-10.0, 4.2, -15.7)]],
	["C01_ly_south_gate", "from_road", [Vector3(2.8, 0.0, 15.6), Vector3(-8.0, 0.0, 13.4)]],
]


## 翠湖的地留在场景里不拆（village_land），别的图在当前地图节点下
static func _vistas(main_node: Node3D) -> Array[Node]:
	var router: WorldRouter = main_node.world_router
	var root: Node = main_node.get("village_land") if router.current_region_id == "T01_watertown_proto" else router.active_region_node
	return root.find_children("*", "FarVista", true, false)


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[FAR_VISTA_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[FAR_VISTA_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var ink := main_node.get_node("Environment/DistantInkMountains") as Node3D

	for place: Array in PLACES:
		var id: String = place[0]
		router.travel_to(id, place[1], true)
		await tree.process_frame
		var found := _vistas(main_node)
		check.call(found.size() == 1, "vista_built", id)
		if found.is_empty():
			continue
		var vista := found[0] as FarVista
		check.call(not ink.visible, "old_ink_mountains_out_of_the_way", id)
		for hero: Vector3 in place[2]:
			player.set_pose(hero, 0, 0)
			main_node._on_preset_selected(0)
			main_node._snap_camera_to_preset(0)
			vista.sync()
			var cam: Camera3D = main_node.camera
			var at := "%s x=%.1f" % [id, hero.x]
			var top := rad_to_deg(asin(-cam.global_transform.basis.z.y)) + cam.fov * 0.5
			check.call(top > 1.5, "sky_line_in_frame", "%s 画面上沿仰角 %.1f 度" % [at, top])
			var deepest := 0.0
			var last := INF
			var ordered := true
			for n: Node in vista.get_children():
				if n.name.begins_with("Far_"):
					var d := cam.global_position.z - (n as Node3D).global_position.z
					deepest = maxf(deepest, d)
					ordered = ordered and d < last
					last = d
			check.call(deepest > 60.0 and deepest < cam.far - 4.0, "layers_inside_camera_range", "%s 最远 %.0f 米" % [at, deepest])
			check.call(ordered, "far_layers_listed_back_to_front", at)
			check.call(is_equal_approx(vista.front_weight(hero), 1.0), "front_shown_here", at)
			check.call(_covered(vista, cam, hero) == 0, "front_never_covers_the_hero", at)
		var far_mat := (vista.get_node("Far_0") as MeshInstance3D).material_override as ShaderMaterial
		atmo.set_atmosphere_from_names("autumn", "clear", false, true)
		vista.sync()
		var day: Vector3 = far_mat.get_shader_parameter("light")
		atmo.set_atmosphere_from_names("autumn", "clear", true, true)
		vista.sync()
		var night: Vector3 = far_mat.get_shader_parameter("light")
		check.call(night.length() < day.length() * 0.6, "vista_gets_dark_at_night", "%s 白天 %.2f 夜里 %.2f" % [id, day.length(), night.length()])
		var cs: CutscenePlayer = main_node.cutscene_player
		cs.casts["_fv"] = {"region": id, "actors": {"hero": {"player": true}}, "marks": {}}
		cs.scenes["_fv"] = {"cast": "_fv", "steps": [{"do": "wait", "time": 9.0}]} # 一个镜头也不切的戏
		cs.play("_fv")
		vista.sync()
		check.call(vista.find_children("Front_*", "", false, false).all(func(n: Node) -> bool: return not (n as Node3D).visible), "front_hidden_in_cutscenes", id)
		cs.abort()
		cs.casts.erase("_fv")
		cs.scenes.erase("_fv")
		cs.groups.erase("_fv")
		var area := vista.front_area
		var away := (vista.get_parent() as Node3D).global_position + Vector3(area.position.x - vista.front_ease - 1.0, 0.0, area.get_center().y)
		check.call(is_zero_approx(vista.front_weight(away)), "front_gone_outside_its_area", id)
		var cam_now: Camera3D = main_node.camera
		player.position = away + Vector3(1.3, 0.0, 0.0) # 刚好还剩一丝
		vista.sync()
		var gone := true
		for f: Dictionary in vista._fronts:
			var node := f["node"] as MeshInstance3D
			var y := (cam_now.global_transform.affine_inverse() * node.global_position).y
			gone = gone and node.visible and absf(y) - (node.mesh as QuadMesh).size.y * 0.5 > (f["at"] as Vector3).z * tan(deg_to_rad(cam_now.fov) * 0.5) * 0.9
		check.call(gone, "front_slides_right_off_the_screen", "%s 还露 %.3f" % [id, vista.front_weight(player.position)])

	# 打起来以后棋盘照旧用那排水墨山，打完远景回来
	for place: Array in [PLACES[0], PLACES[2], PLACES[3]]:
		var id: String = place[0]
		var spot: Vector3 = place[2][1]
		router.travel_to(id, place[1], true)
		await tree.process_frame
		var vista := _vistas(main_node)[0] as FarVista
		var fronts := vista.find_children("Front_*", "", false, false)
		var shown := func() -> int: return fronts.filter(func(n: Node) -> bool: return (n as Node3D).is_visible_in_tree()).size()
		player.set_pose(spot, 0, 0)
		vista.sync()
		var before: int = shown.call()
		main_node._enter_battle_immediate(false)
		await tree.process_frame
		check.call(ink.visible and not vista.is_visible_in_tree() and shown.call() == 0, "battle_board_as_before", id)
		main_node._exit_battle_immediate()
		player.set_pose(spot, 0, 0)
		await tree.process_frame
		await tree.process_frame
		check.call(not ink.visible and vista.is_visible_in_tree() and before > 0 and shown.call() == before, "vista_back_after_battle", "%s %d / %d" % [id, shown.call(), before])

	# 翠湖的地一直留在场景里，离开以后剪影要收干净
	var left := _vistas(main_node)[0].find_children("Front_*", "", false, false)
	router.travel_to(ROAD, "from_east", true)
	await tree.process_frame
	await tree.process_frame
	check.call(not left.is_empty() and left.all(func(n: Node) -> bool: return not (n as Node3D).visible), "front_gone_after_leaving_village")

	# 定鼎门外单独放宽了景深，进城以后要还原
	var base: float = main_node._preset_dof("dof_far_margin", 0.0)
	router.travel_to("C01_ly_south_gate", "from_road", true)
	await tree.process_frame
	var wide: float = main_node._preset_dof("dof_far_margin", 0.0)
	router.travel_to("C01_luoyang_city", "", true)
	await tree.process_frame
	check.call(wide > base + 5.0 and is_equal_approx(main_node._preset_dof("dof_far_margin", 0.0), base), "gate_focus_stays_outside_the_city", "%.1f / %.1f" % [wide, base])

	for f in DirAccess.get_files_at("res://assets/textures"):
		if f.ends_with(".import") and (f.begins_with("far_") or f.begins_with("front_")):
			var conf := FileAccess.get_file_as_string("res://assets/textures/" + f)
			check.call(conf.contains("compress/mode=0") and conf.contains("mipmaps/generate=false") and conf.contains("detect_3d/compress_to=0"), "texture_stays_lossless", f)

	if fails.is_empty():
		print("[FAR_VISTA_VERIFY_PASS] All %d checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[FAR_VISTA_VERIFY_FAIL] ", fails)
		tree.quit(1)


## 侠客全身在画面上的那一块，有多少个取样点落在前景不透明的地方
static func _covered(vista: FarVista, cam: Camera3D, hero: Vector3) -> int:
	var hits := 0
	for f: Dictionary in vista._fronts:
		var node := f["node"] as MeshInstance3D
		var img := ((node.material_override as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var size := (node.mesh as QuadMesh).size
		for ix in range(-4, 5):
			for iy in range(0, 9):
				var p := hero + Vector3(ix * 0.15, iy * 0.17, 0.0)
				var dir := (p - cam.global_position).normalized()
				var hit: Variant = Plane(node.global_basis.z, node.global_position).intersects_ray(cam.global_position, dir)
				if hit == null:
					continue
				var q: Vector3 = node.global_transform.affine_inverse() * (hit as Vector3)
				var uv := Vector2(q.x / size.x + 0.5, 0.5 - q.y / size.y)
				if uv.x < 0.0 or uv.x >= 1.0 or uv.y < 0.0 or uv.y >= 1.0:
					continue
				if float((node.material_override as ShaderMaterial).get_shader_parameter("flip")) < 0.0:
					uv.x = 1.0 - uv.x - 0.0001
				if img.get_pixel(int(uv.x * img.get_width()), int(uv.y * img.get_height())).a > 0.5:
					hits += 1
	return hits
