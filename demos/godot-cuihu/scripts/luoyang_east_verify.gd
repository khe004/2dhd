class_name LuoyangEastVerify
extends RefCounted
## 洛阳东市与街市生活（看板 #20）无头门禁 --verify-luoyang-east 与截图 --capture-luoyang-east=<png>,{overview,teahouse,stalls}。

const C01 := "C01_luoyang_city"
const T01 := "T01_watertown_proto"
const INN_INT := "C01_ly_inn_hall"

const EAST_GLB_PREFIXES := [
	"ly_teahouse_",
	"ly_stall_fruit_",
	"ly_stall_snack_",
	"ly_stall_curio_",
	"ly_stall_silk_",
	"ly_east_road_",
]


static func setup_capture(main_node: Node3D, view: String) -> void:
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	router.travel_to(C01, "from_east_road", true)
	var city := router.active_region_node as RegionLuoyangCity
	if main_node.dialogue_quest_manager != null and main_node.dialogue_quest_manager.toast_panel != null:
		main_node.dialogue_quest_manager.toast_panel.visible = false
	# 预热若干帧让行人自然分散到东大街与摊贩街上
	if city != null and city.town_ambient != null:
		for _k in range(18):
			city.town_ambient.step_simulation(0.12)

	var cam_pos := Vector3(14.5, 11.8, 21.5)
	var cam_tgt := Vector3(31.8, 1.6, -0.2)
	var fov := 40.0
	var hero_pos := Vector3(24.5, 0.0, 0.6)
	var hero_row := 2 # 朝东

	if view == "teahouse":
		hero_pos = Vector3(30.0, 0.0, -4.1)
		hero_row = 3 # 面向茶楼大门
		cam_pos = Vector3(25.2, 5.2, 6.4)
		cam_tgt = Vector3(30.2, 2.75, -7.8)
		fov = 40.0
		if city != null:
			city.trigger_interaction("teahouse")
	elif view == "stalls":
		hero_pos = Vector3(41.7, 0.0, -1.85)
		hero_row = 3 # 面向北侧摊位
		cam_pos = Vector3(33.5, 4.8, 7.2)
		cam_tgt = Vector3(42.0, 1.35, -3.6)
		fov = 42.0
		if city != null and city.town_ambient != null:
			for _m in range(14):
				city.town_ambient.step_simulation(0.15)
	elif view.begins_with("follow_"):
		var follow_spots := {
			"follow_fruit": [Vector3(21.0, 0.0, -1.85), 3, "stall_fruit"],
			"follow_snack": [Vector3(37.9, 0.0, -1.85), 3, "stall_snack"],
			"follow_curio": [Vector3(41.7, 0.0, -1.85), 3, "stall_curio"],
			"follow_silk": [Vector3(45.4, 0.0, -1.85), 3, "stall_silk"],
			"follow_street": [Vector3(28.0, 0.0, 4.8), 3, ""],
			"follow_teahouse": [Vector3(30.0, 0.0, -4.1), 3, "teahouse"],
		}
		var fs: Array = follow_spots.get(view, [Vector3(41.7, 0.0, -1.85), 3, ""])
		hero_pos = fs[0] as Vector3
		hero_row = int(fs[1])
		player.set_pose(hero_pos, hero_row, 0)
		main_node._on_preset_selected(0)
		main_node._snap_camera_to_preset(0)
		main_node._update_dof_focus()
		if str(fs[2]) != "" and city != null:
			city.trigger_interaction(str(fs[2]))
		return

	player.set_pose(hero_pos, hero_row, 0)
	main_node.cam_cur_pos = cam_pos
	main_node.cam_cur_target = cam_tgt
	main_node.cam_cur_fov = fov
	main_node._apply_camera_immediate()
	var attrs := main_node.camera.attributes as CameraAttributesPractical
	if attrs != null:
		var focus := cam_pos.distance_to(cam_tgt)
		attrs.dof_blur_near_distance = maxf(2.0, focus - 12.0)
		attrs.dof_blur_far_distance = focus + 24.0
		attrs.dof_blur_amount = 0.06


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0, "total": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		stats["total"] = int(stats["total"]) + 1
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[LYE_OK] %s %s" % [label, detail])
		else:
			print("[LYE_FAIL] %s %s" % [label, detail])
			failures.append(label)

	var player: PlayerController = main_node.player
	var router: WorldRouter = main_node.world_router
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var am: AudioManager = main_node.audio_manager
	var baseline_children := main_node.get_child_count()

	# 1. 进入洛阳城并验证东市组件挂载
	router.travel_to(C01, "from_east_road", true)
	await tree.physics_frame
	await tree.process_frame
	var city := router.active_region_node as RegionLuoyangCity
	check.call(city != null and city.east_market != null and city.town_ambient != null, "east_market_and_town_ambient_mounted")
	if city == null or city.east_market == null or city.town_ambient == null:
		_finish(tree, failures, stats)
		return

	var em := city.east_market
	var ta := city.town_ambient

	# 2. 茶楼、路面、4 组差异化摊位节点与网格
	var th_meshes := em.teahouse_node.find_children("*", "MeshInstance3D", true, false).size() if em.teahouse_node != null else 0
	var rd_meshes := em.road_node.find_children("*", "MeshInstance3D", true, false).size() if em.road_node != null else 0
	check.call(em.teahouse_node != null and th_meshes > 0, "teahouse_mounted", "meshes=%d" % th_meshes)
	check.call(em.road_node != null and rd_meshes > 0, "east_road_mounted", "meshes=%d" % rd_meshes)
	for sid in ["stall_fruit", "stall_snack", "stall_curio", "stall_silk"]:
		var sn := em.stall_nodes.get(sid) as Node3D
		var sc := sn.find_children("*", "MeshInstance3D", true, false).size() if sn != null else 0
		check.call(sn != null and sc > 0, "stall_mounted_" + sid, "meshes=%d" % sc)

	# 3. 无损无 mipmap .import 校验 & Nearest 过滤校验
	var imp_checked := 0
	var imp_bad: Array[String] = []
	var da := DirAccess.open("res://assets/models")
	if da != null:
		da.list_dir_begin()
		var fname := da.get_next()
		while fname != "":
			if fname.ends_with(".png.import"):
				var matched := false
				for pref in EAST_GLB_PREFIXES:
					if fname.begins_with(pref):
						matched = true
						break
				if matched:
					imp_checked += 1
					var txt := FileAccess.get_file_as_string("res://assets/models/" + fname)
					if not txt.contains("compress/mode=0") or not txt.contains("mipmaps/generate=false") or not txt.contains("detect_3d/compress_to=0"):
						imp_bad.append(fname)
			fname = da.get_next()
		da.list_dir_end()
	check.call(imp_checked >= 20 and imp_bad.is_empty(), "east_png_imports_lossless_nomip", "checked=%d bad=%s" % [imp_checked, str(imp_bad)])
	check.call(main_node._count_linear_filtered_world_mats(em) == 0, "east_textures_nearest_filter")

	# 4. 像素密度校验（东市贴图 + TownAmbient 及其秋叶粒子）
	var p_report := PixelDensityAudit.collect(em)
	var p_bad: Array[String] = []
	var p_count := 0
	for k: String in p_report:
		var e: Dictionary = p_report[k]
		if str(e["tex"]).get_file().begins_with("ly_"):
			p_count += 1
		var ratio := float(e["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			p_bad.append("%s=%.2f" % [k, ratio])
	check.call(p_count >= 5 and p_bad.is_empty(), "east_pixel_density_ok", "tex=%d bad=%s" % [p_count, str(p_bad)])

	var ta_report := PixelDensityAudit.collect(ta)
	var ta_bad: Array[String] = []
	for k: String in ta_report:
		var e: Dictionary = ta_report[k]
		var ratio := float(e["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			ta_bad.append("%s=%.2f" % [k, ratio])
	var leaves_pd := ta.get_leaf_emitter()
	var leaf_quad := leaves_pd.mesh as QuadMesh if leaves_pd != null else null
	var leaf_mat := leaf_quad.material as StandardMaterial3D if leaf_quad != null else null
	var leaf_tex := leaf_mat.albedo_texture if leaf_mat != null else null
	var leaf_base_mpp := (leaf_quad.size.x / float(leaf_tex.get_width())) if (leaf_quad != null and leaf_tex != null and leaf_tex.get_width() > 0) else 999.0
	var leaf_min_ratio := (leaf_base_mpp * leaves_pd.scale_amount_min) / PixelDensityAudit.TARGET_M_PER_PX if leaves_pd != null else 999.0
	var leaf_max_ratio := (leaf_base_mpp * leaves_pd.scale_amount_max) / PixelDensityAudit.TARGET_M_PER_PX if leaves_pd != null else 999.0
	check.call(ta_bad.is_empty() and leaf_min_ratio >= PixelDensityAudit.MIN_RATIO and leaf_max_ratio <= 1.40,
		"town_ambient_pixel_density_ok", "ta_bad=%s leaf_ratio=[%.2f,%.2f]" % [str(ta_bad), leaf_min_ratio, leaf_max_ratio])

	# 街上走动的人也是实心的
	var walkers: Array[Node3D] = []
	for n in ta.get_node("Pedestrians").get_children():
		walkers.append(n as Node3D)
	var ghosts := await SolidPersonVerify.ghosts(main_node, walkers)
	check.call(walkers.size() == ta.get_npc_count() and ghosts.is_empty(), "street_people_are_solid", "%d, %s" % [walkers.size(), ghosts])

	# 4b. 默认跟随镜头 0.6m 网格 × 3 高度（0.4/0.9/1.4m）三角面射线全遮挡门禁（覆盖东市全可走区与全部交互点）
	var occ := _scan_east_triangle_occlusion(city, main_node)
	check.call(int(occ["total_samples"]) >= 200 and int(occ["full_blocked"]) == 0 and int(occ["interact_full"]) == 0,
		"east_follow_cam_zero_full_occlusion",
		"samples=%d full=%d stall_zone=%d/%d interact_full=%d any=%d by=%s" % [
			int(occ["total_samples"]), int(occ["full_blocked"]),
			int(occ["stall_full"]), int(occ["stall_samples"]),
			int(occ["interact_full"]), int(occ["any_blocked"]), str(occ["by_blocker"])
		])

	# 5. 补景隔离红线：无 backdrop 民居侵入东市或全城可走区，且数量 >= 46（为合 PR #26 留足余量）
	var house_in_walk := false
	for c in city.backdrop_root.get_children():
		var n3 := c as Node3D
		if n3 == city.hills_root:
			continue
		if RegionLuoyangCity.sample_walkable_height(Vector2(n3.position.x, n3.position.z)) > -900.0 and not str(n3.name).contains("Gate"):
			house_in_walk = true
	check.call(not house_in_walk and city.backdrop_house_count >= 46, "no_backdrop_in_walkable_and_count_ok", "houses=%d in_walk=%s" % [city.backdrop_house_count, str(house_in_walk)])

	# 6. 物理连通与碰撞边界：广场 -> 东大街 -> 东门前 & 茶楼/北侧摊位挡停
	SolidPersonVerify.set_street_people(city, false)
	var cross_east: Vector3 = await main_node._push_direction(Vector3(13.5, 0.0, 0.0), Vector2(1.0, 0.0), 220)
	check.call(cross_east.x > 20.0, "plaza_connected_to_east_street", "x=%.2f" % cross_east.x)
	var to_gate: Vector3 = await main_node._push_direction(Vector3(41.0, 0.0, 0.0), Vector2(1.0, 0.0), 240)
	check.call(to_gate.x > 45.5 and to_gate.x < 47.7, "east_street_reaches_locked_gate", "x=%.2f" % to_gate.x)
	var th_stop: Vector3 = await main_node._push_direction(Vector3(30.0, 0.0, -3.4), Vector2(0.0, -1.0), 180)
	check.call(th_stop.z > -6.3 and th_stop.z < -4.2, "collision_blocks_teahouse", "z=%.2f" % th_stop.z)
	var st_stop: Vector3 = await main_node._push_direction(Vector3(37.9, 0.0, -0.5), Vector2(0.0, -1.0), 180)
	SolidPersonVerify.set_street_people(city, true)
	check.call(st_stop.z > -3.0 and st_stop.z < -1.5, "collision_blocks_stall_snack", "z=%.2f" % st_stop.z)

	# 7. 交互点：清茗茶楼 + 4 摊贩全可交互 + 嵩阳东门暂锁
	var stall_ids_seen := {}
	for spec: Dictionary in RegionLuoyangEast.EAST_INTERACTIONS:
		var id := str(spec["id"])
		if id.begins_with("stall_"):
			stall_ids_seen[id] = true
		player.set_pose(spec["pos"] as Vector3, 0, 0)
		await tree.process_frame
		await tree.process_frame
		var near := dq.get_nearest_interactable()
		var prompt_ok := str(near.get("id", "")) == id
		city.interact_point(id)
		var dlg_txt := city.dialog_lbl.text
		var opened := city.is_dialog_open() and dlg_txt != ""
		var len_ok := dlg_txt.length() <= 45
		var no_dev := not id.begins_with("stall_") or (not dlg_txt.contains("TODO") and not dlg_txt.contains("暂未") and not dlg_txt.contains("占位"))
		city.interact_point(id)
		check.call(prompt_ok and opened and len_ok and no_dev and not city.is_dialog_open(),
			"east_interaction_" + id, "%s len=%d" % [str(near.get("prompt", "")), dlg_txt.length()])
	check.call(stall_ids_seen.size() == 4, "all_4_stalls_interactive", str(stall_ids_seen.keys()))

	# 8. TownAmbient 行人巡游：全为无名平民精灵、无损导入、数量 >= 6、真实位移 > 0.5m、遇玩家 < 1.25m 礼让停步、离开恢复
	var civ_bad: Array[String] = []
	var civ_imp_bad: Array[String] = []
	var named_tokens := ["innkeeper", "scholar", "song", "zhou", "zhao", "envoy", "qingxu", "songhe", "disciple"]
	for pspec: Dictionary in TownAmbient.PEDESTRIAN_SPECS:
		var sh_name := str(pspec["sheet"])
		var nm_name := str(pspec["normal"])
		if not sh_name.begins_with("npc_civ_") or not nm_name.begins_with("npc_civ_"):
			civ_bad.append(sh_name)
		for tok in named_tokens:
			if sh_name.contains(tok) or nm_name.contains(tok):
				civ_bad.append(sh_name + ":named")
		for fn in [sh_name, nm_name]:
			var itxt := FileAccess.get_file_as_string("res://assets/textures/" + fn + ".import")
			if not itxt.contains("compress/mode=0") or not itxt.contains("mipmaps/generate=false") or not itxt.contains("detect_3d/compress_to=0"):
				civ_imp_bad.append(fn)
	check.call(civ_bad.is_empty() and civ_imp_bad.is_empty(), "pedestrians_unnamed_civilians_lossless",
		"bad=%s imp_bad=%s" % [str(civ_bad), str(civ_imp_bad)])
	var npc_count := ta.get_npc_count()
	check.call(npc_count >= 6, "pedestrian_count_ge_6", "count=%d" % npc_count)
	player.set_pose(Vector3(0.0, 0.0, 10.0), 0, 0) # 先站远避免礼让干扰位移测试
	var start_positions := ta.get_npc_positions()
	for _s in range(12):
		ta.step_simulation(0.1)
	var end_positions := ta.get_npc_positions()
	var moved_ok_count := 0
	var min_disp := INF
	for i in range(npc_count):
		var d := start_positions[i].distance_to(end_positions[i])
		min_disp = minf(min_disp, d)
		if d > 0.5:
			moved_ok_count += 1
	check.call(moved_ok_count == npc_count, "pedestrians_move_over_0_5m", "moved=%d/%d min=%.2fm" % [moved_ok_count, npc_count, min_disp])

	# 验证礼让停步：把玩家贴到 0 号行人旁边 0.5m
	var p0 := ta.get_npc_position(0)
	player.set_pose(p0 + Vector3(0.45, 0.0, 0.0), 0, 0)
	ta.step_simulation(0.05)
	var yielded := ta.is_npc_yielding(0)
	var hold_before := ta.get_npc_position(0)
	for _h in range(5):
		ta.step_simulation(0.1)
	var hold_after := ta.get_npc_position(0)
	player.set_pose(Vector3(0.0, 0.0, 10.0), 0, 0)
	ta.step_simulation(0.1)
	var resumed := not ta.is_npc_yielding(0)
	check.call(yielded and hold_before.distance_to(hold_after) < 0.02 and resumed, "pedestrian_yields_and_resumes", "yield=%s drift=%.3f resumed=%s" % [str(yielded), hold_before.distance_to(hold_after), str(resumed)])

	# 9. 秋叶飘落粒子（Layer 2）
	var leaves := ta.get_leaf_emitter()
	check.call(leaves != null and leaves.emitting and leaves.layers == WaterSystem.LAYER_MAIN_ONLY and leaves.amount >= 100,
		"autumn_leaves_layer2_emitting", "amt=%d layers=%d" % [leaves.amount if leaves else 0, leaves.layers if leaves else 0])

	# 9b. 秋叶渐变：初始色全程为低亮度秋色（不得混入默认纯白），生命周期首尾透明、中段可见
	var leaf_white := 0
	var leaf_fade_ok := false
	if leaves != null and leaves.color_initial_ramp != null and leaves.color_ramp != null:
		for li in range(21):
			var lc := leaves.color_initial_ramp.sample(float(li) / 20.0)
			if lc.b > 0.4:
				leaf_white += 1
		leaf_fade_ok = leaves.color_ramp.sample(0.0).a < 0.05 and leaves.color_ramp.sample(0.5).a > 0.8 and leaves.color_ramp.sample(1.0).a < 0.05
	else:
		leaf_white = -1
	check.call(leaf_white == 0 and leaf_fade_ok, "autumn_leaves_color_ramps_ok", "white=%d fade=%s" % [leaf_white, str(leaf_fade_ok)])

	# 10. 市井环境声加载、靠近东市增强、进室内/战斗淡出停止
	var has_market_stream := AudioManager.AUDIO_PATHS.has("amb_luoyang_market") and ResourceLoader.exists(str(AudioManager.AUDIO_PATHS["amb_luoyang_market"]))
	var m_stream := load(str(AudioManager.AUDIO_PATHS["amb_luoyang_market"])) as AudioStreamOggVorbis if has_market_stream else null
	player.set_pose(Vector3(0.0, 0.0, 2.0), 0, 0)
	city._sync_market_audio(true)
	var plaza_lvl := am.get_ambient_target_gain("amb_luoyang_market")
	player.set_pose(Vector3(30.0, 0.0, 0.0), 0, 0)
	city._sync_market_audio(true)
	var east_lvl := am.get_ambient_target_gain("amb_luoyang_market")
	am.set_battle_mode(true, true)
	var battle_lvl := am.get_ambient_target_gain("amb_luoyang_market")
	am.set_battle_mode(false, true)
	check.call(m_stream != null and m_stream.loop and east_lvl > plaza_lvl + 0.3 and battle_lvl == 0.0,
		"market_ambient_proximity_and_battle_mute", "loop=%s plaza=%.2f east=%.2f battle=%.2f" % [str(m_stream.loop if m_stream else false), plaza_lvl, east_lvl, battle_lvl])

	# 进室内（客栈大堂）应触发离城淡出置 0
	router.travel_to(INN_INT, "from_city", true)
	await tree.process_frame
	await tree.process_frame
	var indoor_lvl := am.get_ambient_target_gain("amb_luoyang_market")
	check.call(indoor_lvl == 0.0, "market_ambient_stops_in_interior", "indoor=%.2f" % indoor_lvl)

	# 11. 离城回翠湖，零残留节点泄漏
	router.travel_to(T01, "default", true)
	await tree.process_frame
	await tree.process_frame
	check.call(router.active_region_node == null and main_node.get_child_count() == baseline_children and am.get_ambient_target_gain("amb_luoyang_market") == 0.0,
		"leave_city_zero_leak", "before=%d after=%d" % [baseline_children, main_node.get_child_count()])

	_finish(tree, failures, stats)


static func _scan_east_triangle_occlusion(city: RegionLuoyangCity, main_node: Node3D) -> Dictionary:
	# 预收集东市与全城静态网格三角面（跳过 Ground / EastRoad / 远山 / 行人 / 秋叶粒子）
	var meshes: Array = []
	for n in city.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if city.hills_root != null and city.hills_root.is_ancestor_of(mi):
			continue
		if city.town_ambient != null and city.town_ambient.is_ancestor_of(mi):
			continue
		var pname := mi.get_parent().name
		if pname == "Ground" or pname == "EastRoad":
			continue
		var xf := mi.global_transform
		var aabb := xf * mi.get_aabb()
		var tris := PackedVector3Array()
		for s in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(s)
			if arr.is_empty():
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx_v: Variant = arr[Mesh.ARRAY_INDEX]
			var idx: PackedInt32Array = idx_v if idx_v != null else PackedInt32Array()
			if idx.is_empty():
				var k := 0
				while k + 2 < verts.size():
					tris.append(xf * verts[k])
					tris.append(xf * verts[k + 1])
					tris.append(xf * verts[k + 2])
					k += 3
			else:
				var k := 0
				while k + 2 < idx.size():
					tris.append(xf * verts[idx[k]])
					tris.append(xf * verts[idx[k + 1]])
					tris.append(xf * verts[idx[k + 2]])
					k += 3
		if tris.size() >= 3:
			meshes.append({"aabb": aabb, "tris": tris, "name": "%s@%s" % [pname, str(mi.get_parent().get("position"))]})

	var heights := [0.4, 0.9, 1.4]
	var stats := {
		"total_samples": 0,
		"full_blocked": 0,
		"any_blocked": 0,
		"stall_samples": 0,
		"stall_full": 0,
		"interact_full": 0,
		"by_blocker": {},
	}

	var probe_point := func(hero: Vector3, is_stall_zone: bool, is_interact: bool) -> void:
		var pose := LuoyangVerify.follow_pose(main_node, hero)
		var from: Vector3 = pose["pos"]
		var hit_count := 0
		var first_blocker := ""
		for h: float in heights:
			var to := hero + Vector3(0.0, h, 0.0)
			var hit_name := ""
			for m: Dictionary in meshes:
				var aabb: AABB = m["aabb"]
				if aabb.has_point(to) or not aabb.intersects_segment(from, to):
					continue
				var tris: PackedVector3Array = m["tris"]
				var t := 0
				var found := false
				while t + 2 < tris.size():
					if Geometry3D.segment_intersects_triangle(from, to, tris[t], tris[t + 1], tris[t + 2]) != null:
						found = true
						break
					t += 3
				if found:
					hit_name = str(m["name"])
					break
			if hit_name != "":
				hit_count += 1
				if first_blocker == "":
					first_blocker = hit_name
		stats["total_samples"] = int(stats["total_samples"]) + 1
		if is_stall_zone:
			stats["stall_samples"] = int(stats["stall_samples"]) + 1
		if hit_count > 0:
			stats["any_blocked"] = int(stats["any_blocked"]) + 1
		if hit_count == heights.size():
			stats["full_blocked"] = int(stats["full_blocked"]) + 1
			if is_stall_zone:
				stats["stall_full"] = int(stats["stall_full"]) + 1
			if is_interact:
				stats["interact_full"] = int(stats["interact_full"]) + 1
			var bb: Dictionary = stats["by_blocker"]
			bb[first_blocker] = int(bb.get(first_blocker, 0)) + 1

	# 东市全可走区 0.6m 网格（严格包含摊贩街 x∈[21.5,46.5], z∈[2.8,6.8]）
	var x := 15.2
	while x <= 47.4:
		var z := -6.2
		while z <= 11.4:
			if RegionLuoyangEast.sample_walkable_height_east(Vector2(x, z)) > -900.0:
				var in_stall_zone := x >= 21.5 and x <= 46.5 and z >= 2.8 and z <= 6.8
				probe_point.call(Vector3(x, 0.0, z), in_stall_zone, false)
			z += 0.6
		x += 0.6

	# 全部东市交互点
	for spec: Dictionary in RegionLuoyangEast.EAST_INTERACTIONS:
		probe_point.call(spec["pos"] as Vector3, false, true)

	return stats


static func _finish(tree: SceneTree, failures: Array[String], stats: Dictionary) -> void:
	if failures.is_empty():
		print("[LUOYANG_EAST_VERIFY_PASS] All %d luoyang east checks passed!" % int(stats["total"]))
		await tree.process_frame
		tree.quit(0)
	else:
		print("[LUOYANG_EAST_VERIFY_FAIL] %d/%d passed, failed: %s" % [int(stats["passed"]), int(stats["total"]), str(failures)])
		await tree.process_frame
		tree.quit(1)
