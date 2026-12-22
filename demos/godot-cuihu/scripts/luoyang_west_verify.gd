class_name LuoyangWestVerify
extends RefCounted
## 洛阳西坊与夜间暗市（任务 #21）独立无头门禁 --verify-luoyang-west
## 与实机截图 --capture-ly-west=<png>,<视角>（west_day / west_night / lane_day / lane_night / plaza_west_night）。

const C01 := "C01_luoyang_city"
const BANNED_JARGON := ["Phase", "phase", "第二批", "第一批", "后续开放", "后续", "TODO", "占位", "测试", "暂未开放"]
const MAX_DIALOG_LEN := 45
const MIN_BACKDROP_HOUSES := 48


static func follow_pose(main_node: Node3D, hero: Vector3) -> Dictionary:
	var p: Dictionary = main_node.presets[0]
	var look := hero + Vector3(0.0, float(p["look_h"]), 0.0)
	var pitch := deg_to_rad(float(p["pitch"]))
	var yaw := deg_to_rad(float(p["yaw"]))
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	return {"pos": look + dir * float(p["dist"]), "target": look}


static func _snap_follow(main_node: Node3D, city: RegionLuoyangCity) -> void:
	main_node._on_preset_selected(0)
	main_node._snap_camera_to_preset(0)
	main_node._update_dof_focus()
	if city != null and main_node.player != null:
		city.sync_camera_occlusion(main_node.camera.global_position, main_node.player.position)


static func setup_capture(main_node: Node3D, view: String) -> void:
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	router.travel_to(C01, "plaza", true)
	var city := router.active_region_node as RegionLuoyangCity
	match view:
		"west_day":
			atmo.set_dusk(false, true)
			city.set_dusk_visuals(false, true)
			player.set_pose(Vector3(-25.8, 0.0, 0.5), 1, 0)
			_snap_follow(main_node, city)
		"west_night":
			atmo.set_dusk(true, true)
			city.set_dusk_visuals(true, true)
			player.set_pose(Vector3(-25.8, 0.0, 0.5), 1, 0)
			_snap_follow(main_node, city)
		"lane_day":
			atmo.set_dusk(false, true)
			city.set_dusk_visuals(false, true)
			player.set_pose(Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.0, -23.6), 3, 0)
			_snap_follow(main_node, city)
		"lane_mid_night":
			atmo.set_dusk(true, true)
			city.set_dusk_visuals(true, true)
			player.set_pose(Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.0, -14.0), 3, 0)
			_snap_follow(main_node, city)
		"lane_night":
			atmo.set_dusk(true, true)
			city.set_dusk_visuals(true, true)
			player.set_pose(Vector3(RegionLuoyangWest.LANE_CENTER_X - 0.15, 0.0, -23.8), 3, 0)
			_snap_follow(main_node, city)
		"lane_wall_night":
			atmo.set_dusk(true, true)
			city.set_dusk_visuals(true, true)
			player.set_pose(Vector3(-38.2, 0.0, -17.5), 3, 0)
			_snap_follow(main_node, city)
		"plaza_night":
			atmo.set_dusk(true, true)
			city.set_dusk_visuals(true, true)
			player.set_pose(Vector3(-6.8, 0.0, 0.6), 3, 0)
			_snap_follow(main_node, city)
		"plaza_west_night":
			atmo.set_dusk(true, true)
			city.set_dusk_visuals(true, true)
			player.set_pose(Vector3(-18.5, 0.0, 0.8), 1, 0)
			city.restore_all_occluders()
			main_node.cam_cur_pos = Vector3(-16.5, 13.5, 29.0)
			main_node.cam_cur_target = Vector3(-20.0, 1.4, -7.5)
			main_node.cam_cur_fov = 38.0
			main_node._apply_camera_immediate()
			var attrs := main_node.camera.attributes as CameraAttributesPractical
			if attrs != null:
				attrs.dof_blur_near_distance = 12.0
				attrs.dof_blur_far_distance = 90.0
				attrs.dof_blur_amount = 0.05
		_:
			atmo.set_dusk(false, true)
			city.set_dusk_visuals(false, true)
			player.set_pose(Vector3(-25.8, 0.0, 0.5), 1, 0)
			_snap_follow(main_node, city)
	main_node._sync_atmosphere_hud()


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
			print("[LYW_OK] %s %s" % [label, detail])
		else:
			print("[LYW_FAIL] %s %s" % [label, detail])
			failures.append(label)

	var player: PlayerController = main_node.player
	var router: WorldRouter = main_node.world_router
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var baseline_children := main_node.get_child_count()
	var baseline_sun_rot: Vector3 = atmo.sun_light.rotation_degrees if atmo.sun_light != null else Vector3.ZERO
	var baseline_sun_e: float = atmo.sun_light.light_energy if atmo.sun_light != null else 0.0

	# 1. 进城与西坊结构加载
	router.travel_to(C01, "plaza", true)
	await tree.physics_frame
	await tree.process_frame
	var city := router.active_region_node as RegionLuoyangCity
	var west: RegionLuoyangWest = city.west_district if city != null else null
	check.call(city != null and west != null, "west_district_mounted")
	if west == null:
		_finish(tree, failures, stats)
		return

	var mesh_count := west.find_children("*", "MeshInstance3D", true, false).size()
	var blds_ok := true
	for bid: String in ["west_pawnshop", "west_grocer", "west_courtyard", "west_lane_arch", "dark_market_frame"]:
		if not west.building_nodes.has(bid) or west.building_nodes[bid] == null:
			blds_ok = false
	check.call(blds_ok and mesh_count >= 16 and west.lane_wall_nodes.size() >= 6, "west_glbs_loaded",
		"meshes=%d lane_walls=%d" % [mesh_count, west.lane_wall_nodes.size()])

	# 2. 空间边界红线：严格限定 x ∈ [-48.0, -15.0], z ∈ [-36.0, 8.0]，不侵入北街/东市/广场
	var redline_ok := true
	var x := -55.0
	while x <= 20.0:
		var z := -42.0
		while z <= 12.0:
			var in_west := RegionLuoyangWest.sample_walkable_height(Vector2(x, z)) > -900.0
			if in_west:
				if x < -48.0 or x > -15.0 or z < -36.0 or z > 8.0:
					redline_ok = false
				if x > -14.0 and z < -9.0:
					redline_ok = false
			z += 1.0
		x += 1.0
	check.call(redline_ok, "west_spatial_boundary_redline")

	# 3. 补景房屋安全垫 >= 48 且零挡镜头
	var occl_plaza := city.scan_occluded_spots(func(h: Vector3) -> Dictionary: return follow_pose(main_node, h), 1.0)
	var house_block := 0
	for o: Array in occl_plaza:
		if str(o[1]).begins_with("backdrop:") and not str(o[1]).contains("willow") and not str(o[1]).contains("bamboo"):
			house_block += 1
	check.call(city.backdrop_house_count >= MIN_BACKDROP_HOUSES and house_block == 0,
		"backdrop_cushion_and_zero_block",
		"houses=%d (min %d) blocked=%d" % [city.backdrop_house_count, MIN_BACKDROP_HOUSES, house_block])

	# 4. 像素密度、Closest 过滤与全部新资产无损无 mipmap .import
	var report := PixelDensityAudit.collect(west)
	var pd_bad: Array[String] = []
	var west_tex_rows := 0
	for key: String in report:
		var e: Dictionary = report[key]
		var fname := str(e["tex"]).get_file()
		if fname.begins_with("ly_west_") or fname.begins_with("ly_dark_market_"):
			west_tex_rows += 1
		var ratio := float(e["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			pd_bad.append("%s=%.2f" % [key, ratio])
	check.call(west_tex_rows >= 5 and pd_bad.is_empty() and main_node._count_linear_filtered_world_mats(west) == 0,
		"west_pixel_density_and_nearest", "rows=%d bad=%s" % [west_tex_rows, str(pd_bad)])

	var imp_bad: Array[String] = []
	var imp_checked := 0
	for sub in ["res://assets/models", "res://assets/textures"]:
		var dir := DirAccess.open(sub)
		if dir == null:
			continue
		for fn in dir.get_files():
			if not fn.ends_with(".png.import"):
				continue
			if not (fn.begins_with("ly_west_") or fn.begins_with("ly_dark_market_") or fn.begins_with("npc_west_dm_guide_")):
				continue
			imp_checked += 1
			var txt := FileAccess.get_file_as_string(sub + "/" + fn)
			if not txt.contains("compress/mode=0") or not txt.contains("mipmaps/generate=false"):
				imp_bad.append(fn)
			if fn.contains("_normal.") and not txt.contains("compress/normal_map=1"):
				imp_bad.append(fn + ":nrm")
	check.call(imp_checked >= 20 and imp_bad.is_empty(), "west_imports_lossless_no_mipmap",
		"checked=%d bad=%s" % [imp_checked, str(imp_bad)])

	# 5. 无名斗笠暗市接引人精灵与法线校验
	var gs_tex := TextureLoader.load_tex(RegionLuoyangWest.GUIDE_SHEET)
	var gn_tex := TextureLoader.load_tex(RegionLuoyangWest.GUIDE_NORMAL)
	var gs_ok := gs_tex != null and gn_tex != null and gs_tex.get_width() == 256 and gs_tex.get_height() == 384
	var foot_ok := false
	var alpha_bin_ok := true
	var sat_max := 0.0
	var nrm_ok := false
	if gs_ok:
		var img := gs_tex.get_image()
		var nimg := gn_tex.get_image()
		var min_nrm_z := 1.0
		var max_fy := -1
		for py in range(96):
			for px in range(64):
				var c := img.get_pixel(px, py)
				if c.a > 0.02 and c.a < 0.98:
					alpha_bin_ok = false
				if c.a > 0.5:
					if py > max_fy:
						max_fy = py
					var hsv_s := c.s
					if hsv_s > sat_max:
						sat_max = hsv_s
					var nc := nimg.get_pixel(px, py)
					var nz := nc.b * 2.0 - 1.0
					if nz < min_nrm_z:
						min_nrm_z = nz
		foot_ok = (max_fy == 92)
		nrm_ok = (min_nrm_z > 0.0)
	check.call(gs_ok and foot_ok and alpha_bin_ok and sat_max <= 0.55 and nrm_ok,
		"dm_guide_sprite_and_normal_ok",
		"size_ok=%s foot_ok=%s bin=%s sat=%.3f nrm_ok=%s" % [str(gs_ok), str(foot_ok), str(alpha_bin_ok), sat_max, str(nrm_ok)])

	# 6. 碰撞与广场↔西大街无缝连通
	var walk_in: Vector3 = await main_node._push_direction(Vector3(-12.5, 0.0, 1.8), Vector2(-1.0, 0.0), 120)
	check.call(walk_in.x < -16.5, "plaza_to_west_street_seamless", "x=%.2f" % walk_in.x)
	var stop_w: Vector3 = await main_node._push_direction(Vector3(-42.0, 0.0, 1.0), Vector2(-1.0, 0.0), 180)
	check.call(stop_w.x > RegionLuoyangWest.STREET_MIN_X - 0.1 and stop_w.x < -44.0, "collision_west_screen_wall", "x=%.2f" % stop_w.x)
	var stop_s: Vector3 = await main_node._push_direction(Vector3(-25.0, 0.0, 0.5), Vector2(0.0, 1.0), 150)
	check.call(stop_s.z < RegionLuoyangWest.STREET_MAX_Z + 0.1 and stop_s.z > 2.0, "collision_west_street_south", "z=%.2f" % stop_s.z)
	var walk_lane: Vector3 = await main_node._push_direction(Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.0, -1.5), Vector2(0.0, -1.0), 160)
	check.call(walk_lane.z < -6.0, "west_street_enters_lane_arch", "z=%.2f" % walk_lane.z)
	var stop_dm: Vector3 = await main_node._push_direction(Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.0, -21.0), Vector2(0.0, -1.0), 180)
	check.call(stop_dm.z > RegionLuoyangWest.LANE_MIN_Z - 0.1 and stop_dm.z < -24.5, "collision_dark_market_north", "z=%.2f" % stop_dm.z)
	var stop_lw: Vector3 = await main_node._push_direction(Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.0, -15.0), Vector2(-1.0, 0.0), 120)
	check.call(stop_lw.x > RegionLuoyangWest.LANE_MIN_X - 0.1, "collision_lane_west_wall", "x=%.2f" % stop_lw.x)

	# 7. 全西坊 0.6m × 3 高度可见三角面求交：0% 全遮挡 + 让位后回广场 100% 恢复
	var scan := _scan_west_visible_occlusion(main_node, city)
	check.call(int(scan["all3"]) == 0 and int(scan["total"]) >= 200,
		"west_follow_cam_zero_full_occlusion",
		"total=%d all3=%d street=%d lane=%d interact_bad=%s" % [
			int(scan["total"]), int(scan["all3"]), int(scan["street_all3"]), int(scan["lane_all3"]), str(scan["interact_bad"])])

	var lane_pose := follow_pose(main_node, Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.0, -16.5))
	city.sync_camera_occlusion(lane_pose["pos"], Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.0, -16.5))
	var arch_hid := not west.lane_arch_node.visible
	city.sync_camera_occlusion(follow_pose(main_node, Vector3(-10.0, 0.0, 2.0))["pos"], Vector3(-10.0, 0.0, 2.0))
	var still_hid: Array[String] = []
	var occ_nodes := city.get_occluder_nodes()
	for k in occ_nodes.keys():
		if not (occ_nodes[k] as Node3D).visible:
			still_hid.append(str(k))
	check.call(arch_hid and still_hid.is_empty(), "west_occlusion_yields_and_restores_in_plaza",
		"arch_hid=%s still_hid=%s" % [str(arch_hid), str(still_hid)])

	# 7b. 壁灯挂在院墙上，院墙让位时灯体一起消失、点光源还在（PR #29 复审 S5）
	var lamp_pos := Vector3(-38.2, 0.0, -17.5)
	city.restore_all_occluders()
	var lamps_mounted := west.lane_sconce_nodes.size() == 2
	for lamp: Node3D in west.lane_sconce_nodes:
		var wall := lamp.get_parent() as Node3D
		var off := lamp.global_position - wall.global_position
		lamps_mounted = lamps_mounted and west.lane_wall_nodes.has(wall) and lamp.is_visible_in_tree() \
			and absf(off.x) < 0.3 and absf(off.z) < 3.0 and absf(absf(lamp.global_position.x - RegionLuoyangWest.LANE_CENTER_X) - 2.03) < 0.01 \
			and lamp.global_basis.is_equal_approx(Basis.IDENTITY)
	city.sync_camera_occlusion(follow_pose(main_node, lamp_pos)["pos"], lamp_pos)
	var lamp_w := west.lane_sconce_nodes[0]
	var lamp_hid := not west.lane_wall_nodes[0].visible and not lamp_w.is_visible_in_tree() and west.mid_lane_lights[0].is_visible_in_tree()
	city.restore_all_occluders()
	check.call(lamps_mounted and lamp_hid and lamp_w.is_visible_in_tree(), "lane_sconces_fade_with_their_wall",
		"mounted=%s hid=%s" % [str(lamps_mounted), str(lamp_hid)])

	# 8. 昼夜光照 + 灯笼/格窗点亮 + 暗市昼闭夜开双态切换
	atmo.set_dusk(false, true)
	city.set_dusk_visuals(false, true)
	await tree.process_frame
	var env := main_node.world_env.environment as Environment
	var day_sky := (env.sky.sky_material as ProceduralSkyMaterial).sky_top_color
	var day_lat_e: float = city._local_lattice_mats[0].emission_energy_multiplier if not city._local_lattice_mats.is_empty() else -1.0
	var day_plaza_l: float = city.lantern_lights[0].light_energy if not city.lantern_lights.is_empty() else -1.0
	var day_ghost_l: float = west.ghost_lantern_lights[0].light_energy if not west.ghost_lantern_lights.is_empty() else -1.0
	var day_ghost_m: float = west.ghost_lantern_mats[0].emission_energy_multiplier if not west.ghost_lantern_mats.is_empty() else -1.0
	var day_mid_l: float = west.mid_lane_lights[0].light_energy if not west.mid_lane_lights.is_empty() else -1.0
	var day_fill_l: float = west.front_fill_light.light_energy if west.front_fill_light != null else -1.0
	var day_ok := (
		day_lat_e <= 0.05
		and day_plaza_l <= 0.8
		and day_ghost_l <= 0.05
		and day_ghost_m <= 0.05
		and day_mid_l <= 0.05
		and day_fill_l <= 0.05
		and absf(west.left_door_pivot.rotation_degrees.y) < 0.5
		and not west.inner_glow_mesh.visible
		and not west.guide_node.visible
		and not west.is_dark_market_open
	)
	check.call(day_ok, "day_state_closed_and_unlit",
		"lat=%.2f plaza_l=%.2f ghost_l=%.2f ghost_m=%.2f mid_l=%.2f fill_l=%.2f door=%.1f" % [
			day_lat_e, day_plaza_l, day_ghost_l, day_ghost_m, day_mid_l, day_fill_l, west.left_door_pivot.rotation_degrees.y])

	# 切换至秋夜（模拟按 L 键 / set_dusk(true)）
	atmo.set_dusk(true, true)
	city.set_dusk_visuals(true, true)
	await tree.process_frame
	var night_sky := (env.sky.sky_material as ProceduralSkyMaterial).sky_top_color
	var night_sun_e: float = atmo.sun_light.light_energy
	var night_lat_e: float = city._local_lattice_mats[0].emission_energy_multiplier if not city._local_lattice_mats.is_empty() else 0.0
	var night_plaza_l: float = city.lantern_lights[0].light_energy if not city.lantern_lights.is_empty() else 0.0
	var night_west_l: float = west.warm_lantern_lights[0].light_energy if not west.warm_lantern_lights.is_empty() else 0.0
	var night_ghost_l: float = west.ghost_lantern_lights[0].light_energy if not west.ghost_lantern_lights.is_empty() else 0.0
	var night_ghost_m: float = west.ghost_lantern_mats[0].emission_energy_multiplier if not west.ghost_lantern_mats.is_empty() else 0.0
	var night_dark_p: float = west.dark_plaque_mats[0].emission_energy_multiplier if not west.dark_plaque_mats.is_empty() else 0.0
	var night_ok := (
		night_sky.b > night_sky.r * 1.4 and night_sky.r < day_sky.r * 0.6
		and night_sun_e < 0.65
		and night_lat_e >= 0.65 and night_lat_e <= 1.15
		and night_plaza_l >= 3.5
		and night_west_l >= 3.5
		and night_ghost_l >= 1.8
		and night_ghost_m >= 0.85 and night_ghost_m <= 1.6
		and night_dark_p >= 0.9 and night_dark_p <= 1.8
		and absf(west.left_door_pivot.rotation_degrees.y) >= 32.0
		and absf(west.right_door_pivot.rotation_degrees.y) >= 32.0
		and west.inner_glow_mesh.visible
		and west.guide_node.visible
		and west.is_dark_market_open
	)
	check.call(night_ok, "night_state_lit_and_dark_market_open",
		"sky=%s sun=%.2f lat=%.2f plaza_l=%.2f west_l=%.2f ghost_l=%.2f ghost_m=%.2f plaque=%.2f door=%.1f" % [
			str(night_sky), night_sun_e, night_lat_e, night_plaza_l, night_west_l, night_ghost_l, night_ghost_m, night_dark_p, west.left_door_pivot.rotation_degrees.y])

	# 8b. 偏巷夜间补光门禁断言：沿偏巷中线每隔 2m 均落在有效夜间灯光照射范围内，且暗市门前有南侧正面补光
	var all_west_lights: Array[OmniLight3D] = []
	all_west_lights.append_array(west.warm_lantern_lights)
	all_west_lights.append_array(west.mid_lane_lights)
	all_west_lights.append_array(west.ghost_lantern_lights)
	if west.front_fill_light != null:
		all_west_lights.append(west.front_fill_light)
	var unlit_z: Array[float] = []
	var lz := -25.0
	while lz <= -3.0:
		var sample_p := Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.9, lz)
		var lit := false
		for l in all_west_lights:
			if l != null and l.light_energy >= 1.2 and l.position.distance_to(sample_p) <= l.omni_range * 0.85:
				lit = true
				break
		if not lit:
			unlit_z.append(lz)
		lz += 2.0
	var fill_ok := false
	if west.front_fill_light != null and west.guide_node != null:
		var fl := west.front_fill_light
		var guide_front := Vector3(west.guide_node.position.x, 0.9, west.guide_node.position.z)
		var hero_front := Vector3(RegionLuoyangWest.LANE_CENTER_X - 0.15, 0.9, -23.8)
		fill_ok = (
			fl.position.z > west.guide_node.position.z + 1.0
			and fl.light_energy >= 1.0
			and fl.position.distance_to(guide_front) <= fl.omni_range * 0.85
			and fl.position.distance_to(hero_front) <= fl.omni_range * 0.85
		)
	check.call(unlit_z.is_empty() and fill_ok, "lane_night_lighting_coverage_and_front_fill",
		"unlit_z=%s fill_ok=%s mid_lights=%d" % [str(unlit_z), str(fill_ok), west.mid_lane_lights.size()])

	# 8c. 发光材质均使用 EMISSION_OP_MULTIPLY + 遮罩贴图（防过曝白板与格栅冲白）
	var mul_bad: Array[String] = []
	for lm in city._local_lattice_mats:
		if lm.emission_operator != BaseMaterial3D.EMISSION_OP_MULTIPLY or lm.emission_texture == null:
			mul_bad.append("lattice:" + lm.resource_name)
	for lm in city._local_lantern_mats:
		if lm.emission_operator != BaseMaterial3D.EMISSION_OP_MULTIPLY or lm.emission_texture == null:
			mul_bad.append("lantern:" + lm.resource_name)
	for pm in city._local_plaque_mats:
		if pm.emission_operator != BaseMaterial3D.EMISSION_OP_MULTIPLY or pm.emission_texture == null:
			mul_bad.append("plaque:" + pm.resource_name)
	for gm in west.ghost_lantern_mats:
		if gm.emission_operator != BaseMaterial3D.EMISSION_OP_MULTIPLY or gm.emission_texture == null:
			mul_bad.append("ghost:" + gm.resource_name)
	for pm in west.dark_plaque_mats:
		if pm.emission_operator != BaseMaterial3D.EMISSION_OP_MULTIPLY or pm.emission_texture == null:
			mul_bad.append("dark_plaque:" + pm.resource_name)
	check.call(mul_bad.is_empty() and city._local_plaque_mats.size() >= 6,
		"emissive_mats_use_multiply_masks", "plaques=%d bad=%s" % [city._local_plaque_mats.size(), str(mul_bad)])

	# 8d. 切回白天过渡期间（dusk_f=0.5, is_night=false）暗市门扉与接引人平滑过渡，不瞬间合拢或消失
	west.apply_dusk_state(0.5, false, 1.0)
	var mid_door := absf(west.left_door_pivot.rotation_degrees.y)
	var smooth_ok := mid_door > 8.0 and mid_door < 30.0 and west.guide_node.visible and west.guide_sprite_mesh.transparency > 0.05 and west.guide_sprite_mesh.transparency < 0.95
	check.call(smooth_ok, "dark_market_day_transition_smooth",
		"door=%.1f guide_vis=%s transp=%.2f" % [mid_door, str(west.guide_node.visible), west.guide_sprite_mesh.transparency])
	city.set_dusk_visuals(true, true)

	# 验证 L 键真实切换昼夜并恢复白昼
	main_node._on_lighting_toggled()
	atmo.apply_immediate()
	city.set_dusk_visuals(atmo.is_dusk, true)
	check.call(not atmo.is_dusk and not west.is_dark_market_open and not west.guide_node.visible,
		"key_l_toggles_back_to_day")

	# 9. 全西坊 5 处 [E] 交互、纯古风<=45字、零开发用语、暗市昼闭夜开文案
	var jargon_bad: Array[String] = []
	var len_bad: Array[String] = []
	var all_texts := [
		RegionLuoyangWest.LANE_ARCH_DAY_TEXT,
		RegionLuoyangWest.LANE_ARCH_NIGHT_TEXT,
		RegionLuoyangWest.DARK_MARKET_DAY_TEXT,
	]
	for t: String in RegionLuoyangWest.INTERACT_TEXT.values():
		all_texts.append(t)
	for t: String in RegionLuoyangWest.DARK_MARKET_NIGHT_RUMORS:
		all_texts.append(t)
	for txt: String in all_texts:
		if txt.length() > MAX_DIALOG_LEN:
			len_bad.append("%d:%s" % [txt.length(), txt.left(10)])
		for j: String in BANNED_JARGON:
			if txt.contains(j):
				jargon_bad.append(j)
	check.call(all_texts.size() >= 7 and len_bad.is_empty() and jargon_bad.is_empty(),
		"west_dialog_ancient_and_no_jargon",
		"count=%d len_bad=%s jargon=%s" % [all_texts.size(), str(len_bad), str(jargon_bad)])

	# 白昼逐一触发 5 处交互
	var pts_ok := true
	var dm_day_text := ""
	for it: Dictionary in RegionLuoyangWest.INTERACTIONS:
		var pid := str(it["id"])
		player.set_pose(it["pos"], 0, 0)
		await tree.process_frame
		var near := dq.get_nearest_interactable()
		if str(near.get("id", "")) != pid:
			pts_ok = false
		_press_e(main_node)
		await tree.process_frame
		var opened := city.is_dialog_open() and city.last_triggered == pid and city.dialog_lbl.text != ""
		if pid == "dark_market_gate":
			dm_day_text = city.dialog_lbl.text
		_press_e(main_node)
		await tree.process_frame
		if not opened or city.is_dialog_open():
			pts_ok = false
	check.call(pts_ok and dm_day_text.contains("紧闭"), "west_5_interactions_day_ok", dm_day_text.left(16))

	# 夜间触发暗市接引人交互
	atmo.set_dusk(true, true)
	city.set_dusk_visuals(true, true)
	player.set_pose(Vector3(RegionLuoyangWest.LANE_CENTER_X, 0.0, -24.7), 0, 0)
	await tree.process_frame
	var near_n := dq.get_nearest_interactable()
	_press_e(main_node)
	await tree.process_frame
	var dm_night_text := city.dialog_lbl.text
	_press_e(main_node)
	await tree.process_frame
	check.call(str(near_n.get("prompt", "")).contains("接引人") and dm_night_text.contains("接引人"),
		"dark_market_night_guide_dialog", dm_night_text.left(18))

	# 10. 切回 T01 翠湖零节点泄漏，光照完全还原
	atmo.set_dusk(false, true)
	router.travel_to("T01_watertown_proto", "default", true)
	await tree.process_frame
	await tree.process_frame
	var sun_restored := atmo.sun_light.rotation_degrees.distance_to(baseline_sun_rot) < 0.5 and absf(atmo.sun_light.light_energy - baseline_sun_e) < 0.1
	check.call(router.active_region_node == null and main_node.get_child_count() == baseline_children and sun_restored,
		"west_roundtrip_zero_leak", "before=%d after=%d sun_ok=%s" % [baseline_children, main_node.get_child_count(), str(sun_restored)])

	_finish(tree, failures, stats)


static func _scan_west_visible_occlusion(main_node: Node3D, city: RegionLuoyangCity) -> Dictionary:
	var west := city.west_district
	var total := 0
	var all3 := 0
	var street_all3 := 0
	var lane_all3 := 0
	var interact_bad: Array[String] = []
	var heights := [0.4, 0.9, 1.4]

	# 收集西坊外非 let-yield 节点（广场建筑/补景房屋）的世界空间三角面（用于交叉核查补景屋挡视线）
	var fixed_tris: Array = []
	var fixed_aabbs: Array = []
	var occ_set := {}
	for n in city.get_occluder_nodes().values():
		occ_set[n] = true
	for n in city.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var pnode := mi.get_parent()
		if pnode != null and (pnode.name == "Ground" or pnode.name == "WestGround" or str(pnode.name).contains("Ground")):
			continue
		# 跳过已在让位清单下的子节点
		var is_occ := false
		for onode in occ_set.keys():
			if onode == mi or (onode as Node).is_ancestor_of(mi):
				is_occ = true
				break
		if is_occ:
			continue
		if pnode != null and str(pnode.name).begins_with("Willow"):
			continue
		# 只扫可能挡西坊的 AABB
		var waabb := mi.global_transform * mi.get_aabb()
		if waabb.end.x < -52.0 or waabb.position.x > -10.0 or waabb.end.y < 0.35:
			continue
		var tlist: Array = []
		var xf := mi.global_transform
		for s in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(s)
			if arr.is_empty():
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx_v: Variant = arr[Mesh.ARRAY_INDEX]
			if idx_v != null:
				var idx: PackedInt32Array = idx_v
				var i := 0
				while i + 2 < idx.size():
					tlist.append([xf * verts[idx[i]], xf * verts[idx[i + 1]], xf * verts[idx[i + 2]]])
					i += 3
			else:
				var i := 0
				while i + 2 < verts.size():
					tlist.append([xf * verts[i], xf * verts[i + 1], xf * verts[i + 2]])
					i += 3
		if not tlist.is_empty():
			fixed_aabbs.append(waabb)
			fixed_tris.append(tlist)

	var test_pt := func(hero: Vector3) -> int:
		var pose := follow_pose(main_node, hero)
		var cam_p: Vector3 = pose["pos"]
		city.sync_camera_occlusion(cam_p, hero)
		var blocked_cnt := 0
		for h in heights:
			var tp := hero + Vector3(0.0, h, 0.0)
			var seg_dir := tp - cam_p
			var seg_len := seg_dir.length()
			var dir_n := seg_dir / seg_len
			var hit_any := false
			for bi in range(fixed_aabbs.size()):
				var ab: AABB = fixed_aabbs[bi]
				if not ab.intersects_segment(cam_p, tp):
					continue
				for tri: Array in fixed_tris[bi]:
					var hit: Variant = Geometry3D.ray_intersects_triangle(cam_p, dir_n, tri[0], tri[1], tri[2])
					if hit != null:
						var hd := (hit as Vector3).distance_to(cam_p)
						if hd > 0.1 and hd < seg_len - 0.15:
							hit_any = true
							break
				if hit_any:
					break
			if hit_any:
				blocked_cnt += 1
		return blocked_cnt

	# 0.6 m 网格扫全西坊（西大街 + 偏巷）
	var gx := -45.6
	while gx <= -15.4:
		var gz := -25.4
		while gz <= 2.8:
			if RegionLuoyangWest.sample_walkable_height(Vector2(gx, gz)) > -900.0:
				total += 1
				var b: int = test_pt.call(Vector3(gx, 0.0, gz))
				if b == 3:
					all3 += 1
					if gz < -2.2:
						lane_all3 += 1
					else:
						street_all3 += 1
			gz += 0.6
		gx += 0.6

	for it: Dictionary in RegionLuoyangWest.INTERACTIONS:
		var b: int = test_pt.call(it["pos"])
		if b == 3:
			interact_bad.append(str(it["id"]))

	city.restore_all_occluders()
	return {
		"total": total,
		"all3": all3,
		"street_all3": street_all3,
		"lane_all3": lane_all3,
		"interact_bad": interact_bad,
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


static func _finish(tree: SceneTree, failures: Array[String], stats: Dictionary) -> void:
	if failures.is_empty():
		print("[LUOYANG_WEST_VERIFY_PASS] All %d luoyang west quarter checks passed!" % int(stats["total"]))
		await tree.process_frame
		tree.quit(0)
	else:
		print("[LUOYANG_WEST_VERIFY_FAIL] %d/%d passed, failed: %s" % [int(stats["passed"]), int(stats["total"]), str(failures)])
		await tree.process_frame
		tree.quit(1)
