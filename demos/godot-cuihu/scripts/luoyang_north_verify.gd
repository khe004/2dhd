class_name LuoyangNorthVerify
extends RefCounted
## 洛阳北街（任务 #18）独立无头门禁 --verify-luoyang-north 与实机截图 --capture-luoyang-north=<png>,{overview,mid,north}。

const C01 := "C01_luoyang_city"
const AUTUMN := Vector4(0.0, 0.0, 1.0, 0.0)
const NEW_GLBS := [
	"ly_cloth_shop",
	"ly_escort_bureau",
	"ly_liushanmen",
	"ly_apothecary",
	"ly_blacksmith",
	"ly_north_road",
]
const NORTH_IDS := ["cloth_shop", "escort_bureau", "liushanmen", "apothecary", "blacksmith"]


static func setup_capture(main_node: Node3D, view: String) -> void:
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	router.travel_to(C01, "plaza", true)
	var city := router.active_region_node as RegionLuoyangCity
	var attrs := main_node.camera.attributes as CameraAttributesPractical
	match view:
		"overview":
			# 牌坊北望北街全景：避开牌坊屋脊遮挡，一览布庄、镖局、六扇门、药铺、铁匠铺与北邙门
			player.set_pose(Vector3(4.0, 0.0, -9.2), 3, 0)
			main_node.cam_cur_pos = Vector3(4.0, 6.8, -5.8)
			main_node.cam_cur_target = Vector3(4.0, 2.1, -30.5)
			main_node.cam_cur_fov = 52.0
			main_node._apply_camera_immediate()
			if attrs != null:
				attrs.dof_blur_near_distance = 6.0
				attrs.dof_blur_far_distance = 95.0
				attrs.dof_blur_amount = 0.04
		"mid":
			# 威远镖局与六扇门对峙近景 + [E] 交互对白弹窗（双侧匾额完整入框）
			player.set_pose(Vector3(-3.35, 0.0, -25.0), 2, 0)
			main_node.cam_cur_pos = Vector3(4.0, 5.2, -9.2)
			main_node.cam_cur_target = Vector3(4.0, 2.5, -26.5)
			main_node.cam_cur_fov = 50.0
			main_node._apply_camera_immediate()
			if attrs != null:
				attrs.dof_blur_near_distance = 6.0
				attrs.dof_blur_far_distance = 65.0
				attrs.dof_blur_amount = 0.04
			if city != null:
				city.trigger_interaction("escort_bureau")
		"north", _:
			# 北段药铺 + 铁匠铺炭炉暖光 + 北邙门远景
			player.set_pose(Vector3(4.2, 0.0, -37.2), 3, 0)
			main_node.cam_cur_pos = Vector3(3.8, 4.4, -27.2)
			main_node.cam_cur_target = Vector3(4.2, 2.1, -43.5)
			main_node.cam_cur_fov = 48.0
			main_node._apply_camera_immediate()
			if attrs != null:
				attrs.dof_blur_near_distance = 6.0
				attrs.dof_blur_far_distance = 75.0
				attrs.dof_blur_amount = 0.04


static func _check_imports_lossless() -> Dictionary:
	var checked := 0
	var bad: Array[String] = []
	var dir := DirAccess.open("res://assets/models")
	if dir == null:
		return {"checked": 0, "bad": ["cannot_open_models_dir"]}
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".png.import"):
			var match_prefix := false
			for p: String in NEW_GLBS:
				if fname.begins_with(p + "_"):
					match_prefix = true
					break
			if match_prefix:
				checked += 1
				var f := FileAccess.open("res://assets/models/" + fname, FileAccess.READ)
				if f != null:
					var txt := f.get_as_text()
					f.close()
					if not txt.contains("compress/mode=0") or not txt.contains("mipmaps/generate=false"):
						bad.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	return {"checked": checked, "bad": bad}


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0, "total": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		stats["total"] = int(stats["total"]) + 1
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[LYN_OK] %s %s" % [label, detail])
		else:
			print("[LYN_FAIL] %s %s" % [label, detail])
			failures.append(label)

	var player: PlayerController = main_node.player
	var router: WorldRouter = main_node.world_router
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var baseline_children := main_node.get_child_count()

	# 1. 进入洛阳并确认北街模块挂载
	router.travel_to(C01, "plaza", true)
	await tree.physics_frame
	await tree.process_frame
	var city := router.active_region_node as RegionLuoyangCity
	check.call(city != null and city.north_street != null, "north_street_mounted")
	var north := city.north_street

	# 2. 5 座建筑节点 + 路面 + 碰撞盒
	for id: String in NORTH_IDS:
		var node: Node3D = north.landmark_nodes.get(id)
		var mc := 0
		if node != null:
			mc = node.find_children("*", "MeshInstance3D", true, false).size()
		check.call(node != null and mc > 0, "landmark_" + id, "meshes=%d" % mc)
	check.call(north.get_node_or_null("NorthRoad") != null, "north_road_mounted")
	check.call(north.forge_light != null and north.lantern_lights.size() >= 8, "north_lights_mounted",
		"lanterns=%d forge=%s" % [north.lantern_lights.size(), str(north.forge_light != null)])

	# 3. 空间红线：PLAZA_MAX.x 未变动、北街建筑全部位于 x <= 20.5 内
	var east_redline_ok := RegionLuoyangCity.PLAZA_MAX.x == 15.0
	for id: String in NORTH_IDS:
		var n: Node3D = north.landmark_nodes.get(id)
		if n != null and n.position.x > 20.5:
			east_redline_ok = false
	check.call(east_redline_ok, "spatial_redline_preserved", "plaza_max_x=%.1f" % RegionLuoyangCity.PLAZA_MAX.x)

	# 4. 全部新增 GLB 与无损无 mipmap .png.import 合规
	var missing_glb: Array[String] = []
	for p: String in NEW_GLBS:
		if not ResourceLoader.exists("res://assets/models/%s.glb" % p):
			missing_glb.append(p)
	var imp := _check_imports_lossless()
	check.call(missing_glb.is_empty() and int(imp["checked"]) >= 80 and (imp["bad"] as Array).is_empty(),
		"new_glb_and_imports_lossless", "missing=%s checked=%d bad=%s" % [str(missing_glb), int(imp["checked"]), str(imp["bad"])])

	# 5. 材质接入 world_season_pbr + 点采样 + 像素密度达标 + 秋季驱动
	var north_world_mats := 0
	var north_ember_ok := false
	var north_plaques := {}
	for n in north.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in range(mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var mat := mi.get_active_material(s)
			if mat == null:
				continue
			if mat.resource_name.begins_with("ly_plaque_"):
				north_plaques[mat.resource_name] = true
			if mat.resource_name.contains("ember_emissive") and mat is StandardMaterial3D and (mat as StandardMaterial3D).emission_enabled:
				north_ember_ok = true
			if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and (mat as ShaderMaterial).shader.resource_path.contains("world_season_pbr"):
				north_world_mats += 1
	check.call(north_world_mats >= 6 and atmo.region_world_materials.size() >= north_world_mats, "world_season_pbr_wired",
		"north_mats=%d city_atmo=%d" % [north_world_mats, atmo.region_world_materials.size()])
	check.call(north_plaques.size() == 5 and north_ember_ok, "north_plaques_and_ember_ready",
		"plaques=%s ember=%s" % [str(north_plaques.keys()), str(north_ember_ok)])
	check.call(main_node._count_linear_filtered_world_mats(north) == 0, "north_textures_nearest_filter")
	var audit := PixelDensityAudit.collect(north)
	var dens_bad: Array[String] = []
	for key: String in audit:
		var ratio := float(audit[key]["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			dens_bad.append("%s=%.2f" % [key, ratio])
	check.call(dens_bad.is_empty(), "north_pixel_density_in_range", "bad=%s" % str(dens_bad))

	# 6. 零 backdrop 民居/树木落入北街可走区，且全城 backdrop_house_count >= 40 不回归
	var in_walk_bad: Array[String] = []
	for c in city.backdrop_root.get_children():
		var n3 := c as Node3D
		if n3 == city.hills_root:
			continue
		if RegionLuoyangNorth.sample_walkable_height_north(Vector2(n3.position.x, n3.position.z)) > -900.0:
			in_walk_bad.append("%s@%s" % [n3.name, str(n3.position)])
	check.call(in_walk_bad.is_empty() and city.backdrop_house_count >= 40, "backdrop_clear_of_north_walkable",
		"houses=%d bad=%s" % [city.backdrop_house_count, str(in_walk_bad)])

	# 7. 物理连通：从中央广场穿过北街牌坊一路走到北邙门前，再验两侧与建筑挡停
	var walk_through: Vector3 = await main_node._push_direction(Vector3(4.0, 0.0, -1.8), Vector2(0.0, -1.0), 180)
	check.call(walk_through.z < -7.5, "walk_through_paifang_open", "stopped_z=%.2f" % walk_through.z)
	var walk_north_end: Vector3 = await main_node._push_direction(Vector3(4.0, 0.0, -10.0), Vector2(0.0, -1.0), 1100)
	check.call(walk_north_end.z < -45.5 and walk_north_end.z > -47.6, "walk_street_to_north_gate_bound", "stopped_z=%.2f" % walk_north_end.z)

	var west_escort: Vector3 = await main_node._push_direction(Vector3(1.0, 0.0, -25.0), Vector2(-1.0, 0.0), 220)
	check.call(west_escort.x > -4.9 and west_escort.x < -3.0, "collision_blocks_escort_bureau", "stopped_x=%.2f" % west_escort.x)
	var east_yamen: Vector3 = await main_node._push_direction(Vector3(7.0, 0.0, -25.0), Vector2(1.0, 0.0), 220)
	check.call(east_yamen.x < 10.75 and east_yamen.x > 8.5, "collision_blocks_liushanmen", "stopped_x=%.2f" % east_yamen.x)
	var east_smith: Vector3 = await main_node._push_direction(Vector3(7.0, 0.0, -40.5), Vector2(1.0, 0.0), 220)
	check.call(east_smith.x < 10.85 and east_smith.x > 8.8, "collision_blocks_blacksmith", "stopped_x=%.2f" % east_smith.x)
	var west_apoth: Vector3 = await main_node._push_direction(Vector3(1.0, 0.0, -40.5), Vector2(-1.0, 0.0), 220)
	check.call(west_apoth.x > -2.85 and west_apoth.x < -1.0, "collision_blocks_apothecary", "stopped_x=%.2f" % west_apoth.x)
	var west_cloth: Vector3 = await main_node._push_direction(Vector3(1.0, 0.0, -14.0), Vector2(-1.0, 0.0), 220)
	check.call(west_cloth.x > -2.95 and west_cloth.x < -1.0, "collision_blocks_cloth_shop", "stopped_x=%.2f" % west_cloth.x)

	# 8. 5 处门口 [E] 交互与北邙门暂锁提示
	for it: Dictionary in RegionLuoyangNorth.NORTH_INTERACTIONS:
		var pid := str(it["id"])
		var ip: Vector3 = it["pos"]
		player.set_pose(ip, 0, 0)
		await tree.process_frame
		await tree.process_frame
		var near := dq.get_nearest_interactable()
		var prompt_ok := str(near.get("type", "")) == "region_point" and str(near.get("id", "")) == pid
		_press_e(main_node)
		await tree.process_frame
		var opened: bool = city.is_dialog_open() and city.last_triggered == pid and city.dialog_lbl.text != ""
		var txt: String = city.dialog_lbl.text
		_press_e(main_node)
		await tree.process_frame
		var extra_ok := true
		if pid == "north_gate":
			extra_ok = txt.contains("丐帮") and txt.contains("Phase 4")
		check.call(prompt_ok and opened and not city.is_dialog_open() and extra_ok, "interact_" + pid, txt.left(18))

	# 9. 离城零残留
	router.travel_to("T01_watertown_proto", "default", true)
	await tree.process_frame
	await tree.process_frame
	check.call(router.active_region_node == null and main_node.get_child_count() == baseline_children
		and main_node.find_child("NorthStreet", true, false) == null,
		"leave_city_zero_north_residue", "before=%d after=%d" % [baseline_children, main_node.get_child_count()])

	if failures.is_empty():
		print("[LUOYANG_NORTH_VERIFY_PASS] All %d luoyang north street checks passed!" % int(stats["total"]))
		await tree.process_frame
		tree.quit(0)
	else:
		print("[LUOYANG_NORTH_VERIFY_FAIL] %d/%d passed, failed: %s" % [int(stats["passed"]), int(stats["total"]), str(failures)])
		await tree.process_frame
		tree.quit(1)


static func _press_e(main_node: Node3D) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	main_node.get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	main_node.get_viewport().push_input(up)
