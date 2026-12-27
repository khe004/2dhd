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


static func _apply_follow_capture(main_node: Node3D, city: RegionLuoyangCity, hero_pos: Vector3, facing: int) -> void:
	var player: PlayerController = main_node.player
	player.set_pose(hero_pos, facing, 0)
	main_node._on_preset_selected(0)
	main_node._snap_camera_to_preset(0)
	main_node._update_dof_focus()
	if city != null:
		city.sync_camera_occlusion(main_node.cam_cur_pos, player.position)


static func setup_capture(main_node: Node3D, view: String) -> void:
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	router.travel_to(C01, "plaza", true)
	var city := router.active_region_node as RegionLuoyangCity
	var attrs := main_node.camera.attributes as CameraAttributesPractical
	match view:
		"follow_cloth":
			_apply_follow_capture(main_node, city, Vector3(-1.85, 0.0, -14.0), 2)
		"follow_escort":
			_apply_follow_capture(main_node, city, Vector3(-3.35, 0.0, -25.0), 2)
		"fade_mid":
			# 布庄淡出到一半（任务 #33）
			_apply_follow_capture(main_node, city, Vector3(-3.35, 0.0, -25.0), 2)
			city.restore_all_occluders()
			city.sync_camera_occlusion(main_node.cam_cur_pos, player.position, false)
			city._occluder_fader.advance(OccluderFader.FADE_OUT_SEC * 0.5)
			city.set_process(false)
		"follow_south":
			_apply_follow_capture(main_node, city, Vector3(4.0, 0.0, -13.5), 3)
		"follow_mid":
			_apply_follow_capture(main_node, city, Vector3(4.0, 0.0, -25.0), 3)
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
			if city != null:
				city.sync_camera_occlusion(main_node.cam_cur_pos, player.position)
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
				city.sync_camera_occlusion(main_node.cam_cur_pos, player.position)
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
			if city != null:
				city.sync_camera_occlusion(main_node.cam_cur_pos, player.position)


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

	# 6. 零 backdrop 民居/树木落入北街可走区，且全城 backdrop_house_count >= 45（为 PR #25 合并预留安全垫）
	var in_walk_bad: Array[String] = []
	for c in city.backdrop_root.get_children():
		var n3 := c as Node3D
		if n3 == city.hills_root:
			continue
		if RegionLuoyangNorth.sample_walkable_height_north(Vector2(n3.position.x, n3.position.z)) > -900.0:
			in_walk_bad.append("%s@%s" % [n3.name, str(n3.position)])
	check.call(in_walk_bad.is_empty() and city.backdrop_house_count >= 45, "backdrop_clear_of_north_walkable",
		"houses=%d bad=%s" % [city.backdrop_house_count, str(in_walk_bad)])

	# 7. 物理连通：从中央广场穿过北街牌坊一路走到北邙门前，再验两侧与建筑挡停
	SolidPersonVerify.set_street_people(city, false)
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
	SolidPersonVerify.set_street_people(city, true)
	check.call(west_cloth.x > -2.95 and west_cloth.x < -1.0, "collision_blocks_cloth_shop", "stopped_x=%.2f" % west_cloth.x)

	# 8. 5 处门口 [E] 交互与北邙门提示（零开发用语）
	var forbidden_jargon := ["Phase", "后续", "第二批", "第一批", "面板", "玩法", "内景", "开放", "总镖头门口", "（", "）"]
	var jargon_bad: Array[String] = []
	for pid: String in RegionLuoyangNorth.NORTH_INTERACT_TEXT:
		var t := str(RegionLuoyangNorth.NORTH_INTERACT_TEXT[pid])
		for tok: String in forbidden_jargon:
			if t.contains(tok):
				jargon_bad.append("%s:%s" % [pid, tok])
		if pid == "escort_bureau" and not t.begins_with("威远镖局总镖头："):
			jargon_bad.append("escort_bureau:speaker")
	check.call(jargon_bad.is_empty(), "north_dialog_no_dev_jargon", "bad=%s" % str(jargon_bad))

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
			extra_ok = txt.contains("丐帮") and txt.contains("定鼎门")
		check.call(prompt_ok and opened and not city.is_dialog_open() and extra_ok, "interact_" + pid, txt.left(18))

	# 8b. 默认探索跟随镜头（follow_pose preset 0）0.6m×3高度(0.4/0.9/1.4m)可见三角面求交扫描整条北街：0% 全遮挡 + 回广场 100% 恢复可见性
	var occl_scan := _scan_north_visible_triangle_occlusion(main_node, city)
	check.call(int(occl_scan["total"]) > 0 and int(occl_scan["all3"]) == 0 and int(occl_scan["south_all3"]) == 0,
		"north_follow_cam_zero_full_occlusion",
		"total=%d all3=%d south=%d south_all3=%d blockers=%s" % [
			int(occl_scan["total"]), int(occl_scan["all3"]),
			int(occl_scan["south_total"]), int(occl_scan["south_all3"]),
			str(occl_scan["blockers"])])

	var ip_occl_bad: Array[String] = []
	var target_hidden_bad: Array[String] = []
	var mesh_items := _collect_city_meshes(city)
	for it: Dictionary in RegionLuoyangNorth.NORTH_INTERACTIONS:
		var pid := str(it["id"])
		var ip: Vector3 = it["pos"]
		var pose: Dictionary = LuoyangVerify.follow_pose(main_node, ip)
		var hidden_ids := city.sync_camera_occlusion(pose["pos"] as Vector3, ip)
		if hidden_ids.has(pid):
			target_hidden_bad.append(pid)
		var blocked_h := _count_blocked_heights_visible(pose["pos"] as Vector3, ip, mesh_items)
		if blocked_h > 0:
			ip_occl_bad.append("%s:%d/3" % [pid, blocked_h])
	check.call(ip_occl_bad.is_empty() and target_hidden_bad.is_empty(),
		"north_interactions_clear_and_target_visible",
		"occl_bad=%s target_hidden=%s" % [str(ip_occl_bad), str(target_hidden_bad)])

	# 确认在布庄与镖局实际触发过遮挡让位后，回广场 100% 自动恢复 visible = true
	var cloth_pose: Dictionary = LuoyangVerify.follow_pose(main_node, Vector3(-1.85, 0.0, -14.0))
	var cloth_hidden := city.sync_camera_occlusion(cloth_pose["pos"] as Vector3, Vector3(-1.85, 0.0, -14.0))
	var escort_pose: Dictionary = LuoyangVerify.follow_pose(main_node, Vector3(-3.35, 0.0, -25.0))
	var escort_hidden := city.sync_camera_occlusion(escort_pose["pos"] as Vector3, Vector3(-3.35, 0.0, -25.0))
	var plaza_pose: Dictionary = LuoyangVerify.follow_pose(main_node, Vector3(-1.2, 0.0, 3.4))
	city.sync_camera_occlusion(plaza_pose["pos"] as Vector3, Vector3(-1.2, 0.0, 3.4))
	var still_hidden: Array[String] = []
	var occ_nodes := city.get_occluder_nodes()
	for oid: String in occ_nodes:
		var onode := occ_nodes[oid] as Node3D
		if onode != null and not onode.visible:
			still_hidden.append(oid)
	check.call(cloth_hidden.has("shuyuan") and escort_hidden.has("cloth_shop") and still_hidden.is_empty(),
		"north_occlusion_yields_and_restores_in_plaza",
		"cloth_hid=%s escort_hid=%s still_hidden=%s" % [str(cloth_hidden), str(escort_hidden), str(still_hidden)])

	# 8c. 游戏内走逐帧淡出 / 淡入（任务 #33）
	_check_occluder_fade(check, main_node, city)
	await _check_occluder_battle_round_trip(check, main_node, city)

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


## 淡出中途半透明 → 完全隐藏但影子还在 → 短暂不挡时不急着回来 → 淡入复原；再沿西侧店铺走一趟，确认不闪
static func _check_occluder_fade(check: Callable, main_node: Node3D, city: RegionLuoyangCity) -> void:
	const DT := 1.0 / 30.0
	city.set_process(false) # 只由这里推进
	city.restore_all_occluders()
	var fader := city._occluder_fader
	var hero := Vector3(-3.35, 0.0, -25.0)
	var cam_p: Vector3 = LuoyangVerify.follow_pose(main_node, hero)["pos"]
	var shop := city.get_occluder_nodes()["cloth_shop"] as Node3D
	var geom := shop.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	city.sync_camera_occlusion(cam_p, hero, false)
	fader.advance(OccluderFader.FADE_OUT_SEC * 0.5)
	var mid := geom.transparency
	fader.advance(OccluderFader.FADE_OUT_SEC)
	check.call(mid > 0.2 and mid < 0.8 and not shop.visible and fader.has_shadow_stand_in("cloth_shop"),
		"occluder_fades_out_and_keeps_shadow", "mid=%.2f" % mid)
	fader.set_blocked({}, false)
	fader.advance(OccluderFader.HOLD_SEC * 0.5)
	var held := not shop.visible
	fader.advance(OccluderFader.HOLD_SEC)
	fader.advance(OccluderFader.FADE_IN_SEC * 0.5)
	var mid_in := geom.transparency
	fader.advance(OccluderFader.FADE_IN_SEC)
	check.call(held and mid_in > 0.2 and mid_in < 0.8 and shop.visible and geom.transparency == 0.0 and not fader.has_shadow_stand_in("cloth_shop"),
		"occluder_holds_then_fades_in", "mid=%.2f" % mid_in)

	# 沿西侧店铺以步行速度走几趟（贴檐下到街心）：raw = 视线判定翻转次数，seen = 建筑真正隐藏 / 出现的次数
	var raw := 0
	var seen := 0
	var worst := 0
	var max_step := 0.0
	var lines: Array[String] = []
	var ids_all := city.get_occluder_nodes().keys()
	var step_z := (main_node.player as PlayerController).move_speed * DT
	for x: float in [-4.6, -4.0, -3.35, -2.6, -1.85]:
		city.restore_all_occluders()
		var blocked_was := {}
		var shown_was := {}
		var fade_was := {}
		var raw_by := {}
		var seen_by := {}
		var z := -9.0
		while z > -44.0:
			var p := Vector3(x, 0.0, z)
			z -= step_z
			if RegionLuoyangNorth.sample_walkable_height_north(Vector2(p.x, p.z)) < -900.0:
				continue
			var ids := city.sync_camera_occlusion(LuoyangVerify.follow_pose(main_node, p)["pos"] as Vector3, p, false)
			fader.advance(DT)
			for id: String in ids_all:
				var shown := (city.get_occluder_nodes()[id] as Node3D).visible
				if ids.has(id) != bool(blocked_was.get(id, false)):
					raw_by[id] = int(raw_by.get(id, 0)) + 1
				if shown != bool(shown_was.get(id, true)):
					seen_by[id] = int(seen_by.get(id, 0)) + 1
				max_step = maxf(max_step, absf(fader.get_fade(id) - float(fade_was.get(id, 1.0))))
				blocked_was[id] = ids.has(id)
				shown_was[id] = shown
				fade_was[id] = fader.get_fade(id)
		lines.append("x=%.2f raw=%s seen=%s" % [x, str(raw_by), str(seen_by)])
		for id: String in raw_by:
			raw += int(raw_by[id])
			seen += int(seen_by.get(id, 0))
			worst = maxi(worst, int(seen_by.get(id, 0)))
	print("[LYN_INFO] " + " | ".join(lines))
	check.call(raw > 0 and worst <= 3 and max_step < 0.16, "occluders_do_not_flicker_along_west_side", "raw=%d seen=%d worst=%d max_step=%.3f" % [raw, seen, worst, max_step])
	city.restore_all_occluders()
	city.set_process(true)


## 在北街进出战斗（PR #28 审查 M1）：战斗镜头不能改写遮挡状态。分别从完全淡出、淡出一半时进战，
## 回来后布庄不闪回、影子还在，战斗里影子替身也藏起来
static func _check_occluder_battle_round_trip(check: Callable, main_node: Node3D, city: RegionLuoyangCity) -> void:
	var tree := main_node.get_tree()
	var fader := city._occluder_fader
	var shop := city.get_occluder_nodes()["cloth_shop"] as Node3D
	var spot := Vector3(-3.35, 0.0, -25.0) # 默认镜头下布庄会挡住的位置
	for half: bool in [false, true]:
		city.set_process(false)
		_apply_follow_capture(main_node, city, spot, 2)
		if half:
			city.restore_all_occluders()
			city.sync_camera_occlusion(main_node.cam_cur_pos, spot, false)
			fader.advance(OccluderFader.FADE_OUT_SEC * 0.5)
		city.set_process(true)
		var before := {}
		for id: String in city.get_occluder_nodes():
			before[id] = fader.get_fade(id)
		main_node.call("_enter_battle_immediate")
		var kept := not city.is_visible_in_tree()
		var shadows_hidden := fader.shadows_visible_count() == 0
		for _i in range(90):
			await tree.process_frame
			shadows_hidden = shadows_hidden and fader.shadows_visible_count() == 0
			for id: String in before:
				kept = kept and is_equal_approx(fader.get_fade(id), float(before[id]))
		main_node.call("_exit_battle_immediate")
		var popped := false
		for _i in range(60):
			await tree.process_frame
			popped = popped or fader.get_fade("cloth_shop") > float(before["cloth_shop"]) + 0.01
		if half: # 无头模式帧时长不固定，补足剩下的淡出时间
			fader.advance(OccluderFader.FADE_OUT_SEC)
		var tag := "half_faded" if half else "faded"
		check.call(kept and shadows_hidden, "battle_keeps_occluder_state_" + tag, "kept=%s shadows_hidden=%s" % [kept, shadows_hidden])
		check.call(not popped and not shop.visible and fader.has_shadow_stand_in("cloth_shop") and fader.shadows_visible_count() > 0,
			"battle_exit_no_pop_and_shadow_kept_" + tag, "popped=%s visible=%s shadow=%s" % [popped, shop.visible, fader.has_shadow_stand_in("cloth_shop")])
	city.restore_all_occluders()


static func _collect_city_meshes(city: RegionLuoyangCity) -> Array:
	var out: Array = []
	for n in city.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var pname := String(mi.get_parent().name) if mi.get_parent() != null else ""
		if pname == "Ground" or pname == "NorthRoad" or pname == "DistantHillsSkyline":
			continue
		var faces := mi.mesh.get_faces()
		if faces.is_empty():
			continue
		var xf := mi.global_transform
		var w_aabb := xf * mi.get_aabb()
		var w_faces := PackedVector3Array()
		w_faces.resize(faces.size())
		for i in range(faces.size()):
			w_faces[i] = xf * faces[i]
		var owner_tag := pname
		var p: Node = mi
		while p != null and p != city:
			var gp := p.get_parent()
			if gp != null and (gp.name == "Landmarks" or gp.name == "NorthStreet" or gp.name == "Props" or gp.name == "Backdrop"):
				owner_tag = String(gp.name) + "/" + String(p.name)
				break
			p = gp
		out.append({"mi": mi, "owner": owner_tag, "aabb": w_aabb, "faces": w_faces})
	return out


static func _ray_hits_visible_mesh(orig: Vector3, dir: Vector3, max_t: float, item: Dictionary) -> bool:
	var mi := item["mi"] as MeshInstance3D
	if mi == null or not mi.is_visible_in_tree():
		return false
	var aabb: AABB = item["aabb"]
	if not aabb.has_point(orig) and not aabb.intersects_segment(orig, orig + dir * max_t):
		return false
	var faces: PackedVector3Array = item["faces"]
	var i := 0
	var n := faces.size()
	while i + 2 < n:
		var hit = Geometry3D.ray_intersects_triangle(orig, dir, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			var t := (hit as Vector3).distance_to(orig)
			if t > 0.001 and t < max_t - 0.001:
				return true
		i += 3
	return false


static func _count_blocked_heights_visible(cam_p: Vector3, hero: Vector3, items: Array, blockers: Dictionary = {}) -> int:
	var blocked_cnt := 0
	for h in RegionLuoyangCity.OCCLUSION_SAMPLE_HEIGHTS:
		var tgt := hero + Vector3(0.0, float(h), 0.0)
		var dvec := tgt - cam_p
		var max_t := dvec.length()
		if max_t < 0.05:
			continue
		var dir := dvec / max_t
		for it: Dictionary in items:
			if _ray_hits_visible_mesh(cam_p, dir, max_t, it):
				blocked_cnt += 1
				var o := str(it["owner"])
				blockers[o] = int(blockers.get(o, 0)) + 1
				break
	return blocked_cnt


static func _scan_north_visible_triangle_occlusion(main_node: Node3D, city: RegionLuoyangCity) -> Dictionary:
	var items := _collect_city_meshes(city)
	var total := 0
	var all3 := 0
	var south_total := 0
	var south_all3 := 0
	var blockers := {}
	var x := -5.0
	while x <= 11.0:
		var z := -47.6
		while z <= -9.0:
			if RegionLuoyangNorth.sample_walkable_height_north(Vector2(x, z)) > -900.0:
				total += 1
				var is_south := z >= -20.0 and z <= -10.0
				if is_south:
					south_total += 1
				var hero := Vector3(x, 0.0, z)
				var pose: Dictionary = LuoyangVerify.follow_pose(main_node, hero)
				var cam_p: Vector3 = pose["pos"]
				city.sync_camera_occlusion(cam_p, hero)
				var blocked_cnt := _count_blocked_heights_visible(cam_p, hero, items, blockers)
				if blocked_cnt == 3:
					all3 += 1
					if is_south:
						south_all3 += 1
			z += 0.6
		x += 0.6
	city.restore_all_occluders()
	return {
		"total": total,
		"all3": all3,
		"south_total": south_total,
		"south_all3": south_all3,
		"blockers": blockers,
	}


static func _press_e(main_node: Node3D) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	main_node.get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	main_node.get_viewport().push_input(up)
