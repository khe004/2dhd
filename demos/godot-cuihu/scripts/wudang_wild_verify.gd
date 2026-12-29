class_name WudangWildVerify
extends RefCounted

## 看板 #83 无头门禁：--verify-wudang-wild
## 武当后山：从后院柴门走进走出、绕一整圈走得通、去药村的路封着、松岭空地够大、镜头看得见人、草木落地、换季、不漏节点。

const REGION := "S05_wudang_wild"
const YARD := "S05_wudang_mountain"
## 顺着走一圈：路口 → 险林 → 石阶 → 采参崖坡 → 寒潭 → 独木桥 → 松岭 → 石板桥 → 路口 → 寒潭 → 路口
const LOOP := [
	Vector2(0.0, 3.0), Vector2(-7.0, 2.2), Vector2(-12.0, -1.5), Vector2(-17.5, -5.0), Vector2(-22.0, -6.5), Vector2(-26.0, -9.5), Vector2(-29.0, -14.0), Vector2(-27.5, -19.0), Vector2(-23.0, -22.0), Vector2(-18.5, -22.8), Vector2(-14.0, -23.0),
	Vector2(-9.5, -22.0), Vector2(-7.5, -18.5), Vector2(-4.5, -17.0), Vector2(1.5, -15.6), Vector2(8.0, -17.0), Vector2(12.4, -18.0), Vector2(17.6, -18.0), Vector2(20.0, -17.6), Vector2(24.0, -12.0), Vector2(27.0, -7.8), Vector2(25.0, -4.0),
	Vector2(21.4, 0.6), Vector2(18.8, 3.0), Vector2(13.8, 3.0), Vector2(8.0, 4.0), Vector2(0.0, 3.0), Vector2(1.8, -3.0), Vector2(-1.2, -8.0), Vector2(1.0, -13.0), Vector2(-1.2, -8.0), Vector2(1.8, -3.0), Vector2(0.0, 3.0),
]


## 让侠客自己走过去，返回 [到没到, 一帧里最大的高低差]
static func _walk(main_node: Node3D, goals: Array) -> Array:
	var player: PlayerController = main_node.player
	var worst := 0.0
	player.use_forced_input = true
	var stuck: Variant = null
	for goal: Vector2 in goals:
		var there := false
		for _i in range(500):
			var to := goal - Vector2(player.position.x, player.position.z)
			if to.length() < 0.25:
				there = true
				break
			player.forced_input = to.normalized()
			var y0 := player.position.y
			await main_node.get_tree().physics_frame
			worst = maxf(worst, absf(player.position.y - y0))
		if not there:
			stuck = goal
			break
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false
	return [stuck, worst]


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[WUDANG_WILD_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[WUDANG_WILD_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var save: SaveManager = main_node.save_manager
	check.call(router.validate_data().is_empty(), "regions_json_valid", str(router.validate_data()))
	var children := main_node.get_child_count()

	# 从丹房旁走进柴门
	router.travel_to(YARD, "from_alchemy", true)
	for _i in range(10):
		await tree.physics_frame
	player.set_pose(Vector3(30.6, 3.96, -27.0), 3, 0)
	await main_node._push_direction(player.position, Vector2(0.0, -1.0), 120)
	for _i in range(90):
		await tree.physics_frame
	check.call(router.current_region_id == REGION and player.position.distance_to(Vector3(0.0, 2.0, 10.8)) < 1.5, "yard_gate_leads_to_wild", "%s %s" % [router.current_region_id, player.position])
	if router.current_region_id != REGION:
		router.travel_to(REGION, "from_yard", true)
	for _i in range(10):
		await tree.physics_frame
	check.call(router.current_region_id == REGION and not router.is_transition_busy(), "arrival_does_not_bounce_back")
	var region := router.active_region_node as RegionWudangWild
	var missing: Array[String] = []
	for ln in ["WW_Gate", "WW_LogBridge", "WW_SlabBridge", "WW_Hut", "WW_FirePit", "WW_Barrier", "WW_Waterfall", "WW_Pool", "WW_Stream", "WW_Herbs", "WW_HideRack"]:
		if region.find_child(ln, true, false) == null:
			missing.append(ln)
	check.call(missing.is_empty(), "landmarks_built", str(missing))
	check.call(not (main_node.get_node("Environment/CuihuWater") as Node3D).visible, "no_shared_water")
	check.call(atmo.get_season_name() == "SPRING" and atmo.get_weather_name() == "CLEAR", "default_spring_clear")

	# 像素密度、点采样
	var density := PixelDensityAudit.collect(region)
	var coarse: Array[String] = []
	for k: Variant in density.keys():
		var ratio := float((density[k] as Dictionary)["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			coarse.append("%s %.2fx" % [k, ratio])
	var linear: int = main_node._count_linear_filtered_world_mats(region)
	check.call(density.size() >= 8 and coarse.is_empty() and linear == 0, "pixel_density_and_nearest", "mats=%d off=%s linear=%d" % [density.size(), coarse, linear])

	# 换季
	atmo.set_atmosphere_from_names("WINTER", "PRECIP", false, true)
	await tree.process_frame
	await tree.process_frame
	var au := WudangGateVerify.season_audit(region, atmo, ["WW_Gate", "WW_Fence", "WW_LogBridge", "WW_SlabBridge", "WW_Hut", "WW_Rock", "WW_Log", "WW_Stump", "Kit_"], 999.0)
	check.call(int(au["checked"]) > 40 and (au["stale"] as Array).is_empty(), "all_stone_and_wood_follow_season", "%d surfaces, stale=%s" % [au["checked"], (au["stale"] as Array).slice(0, 8)])
	check.call(atmo.region_veg_materials.has(CragFlora.material()), "grass_gets_wind")
	atmo.set_atmosphere_from_names("SUMMER", "CLEAR", false, true)

	# 一整圈真走一遍，两座桥都从桥面上过
	player.set_pose(Vector3(0.0, 2.0, 10.8), 3, 0)
	var walked: Array = await _walk(main_node, LOOP)
	check.call(walked[0] == null and router.current_region_id == REGION, "walk_whole_loop", "stuck=%s at %s" % [walked[0], player.position])
	check.call(float(walked[1]) < 0.12, "loop_has_no_jumps", "max step %.3f" % walked[1])
	for b: Array in WildGround.BRIDGES:
		check.call(absf(WildGround.walk_height(Vector2(b[0], b[1])) - float(b[2])) < 0.02 and WildGround.water_at(Vector2(b[0], b[1])).x < 0.0, "bridge_spans_water_%d" % int(b[0]))
	for e: Array in [["herb_cliff", Vector3(-19.0, 5.6, -24.6), Vector2(0.0, -1.0)], ["pool", Vector3(1.5, 1.3, -18.6), Vector2(0.0, -1.0)], ["stream_west", Vector3(8.0, 1.4, -14.6), Vector2(1.0, 0.0)], ["stream_east", Vector3(20.0, 3.5, -8.0), Vector2(-1.0, 0.0)], ["log_bridge_side", Vector3(15.0, 1.95, -18.0), Vector2(0.0, 1.0)], ["slab_bridge_side", Vector3(16.3, 2.0, 3.0), Vector2(0.0, -1.0)], ["ledge", Vector3(-18.0, 5.6, -22.6), Vector2(0.0, 1.0)]]:
		var end: Vector3 = await main_node._push_direction(e[1], e[2], 70)
		check.call(router.current_region_id == REGION and WildGround.walk_height(Vector2(end.x, end.z)) > -900.0 and (absf(end.x - 15.0) < 3.0 or WildGround.water_at(Vector2(end.x, end.z)).x > 0.5) and end.distance_to(e[1]) < 5.5, "blocked_" + String(e[0]), str(end))

	# 去药村：路走到木栅为止，提示写明过不去
	player.set_pose(Vector3(29.5, 3.5, -4.0), 0, 0)
	var road: Array = await _walk(main_node, [Vector2(32.0, 3.0), Vector2(31.0, 7.4)])
	check.call(road[0] == null, "road_to_barrier_walks", str(road[0]))
	var past: Vector3 = await main_node._push_direction(player.position, Vector2(0.0, 1.0), 90)
	var closed := router.active_portals.filter(func(p: Dictionary) -> bool: return str(p["portal_id"]) == "portal_wudang_wild_village")
	check.call(past.z < 8.8 and router.current_region_id == REGION and closed.size() == 1 and not bool(closed[0]["enabled"]) and str(closed[0]["blocked_message"]) != "", "village_road_is_closed", str(past))

	var told: Array[String] = []
	var on_blocked := func(id: String, msg: String) -> void: told.append(id + msg)
	router.portal_blocked.connect(on_blocked)
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var near := dq.get_nearest_interactable()
	dq.try_interact_nearby(true)
	router.portal_blocked.disconnect(on_blocked)
	check.call(str(near.get("prompt", "")).contains("药村") and told.size() == 1 and told[0].contains("木栅") and router.current_region_id == REGION, "barrier_says_why", "%s %s" % [near.get("prompt", ""), told])

	# 松岭：中间空出一块，八个方向 5 米外都站得下人，几只狼围得上来
	var centre := Vector2(27.6, -8.0)
	var ring := 0
	for i in range(8):
		var q := centre + Vector2.from_angle(TAU * float(i) / 8.0) * 5.0
		if save.can_stand_at(Vector3(q.x, WildGround.walk_height(q), q.y)):
			ring += 1
	check.call(ring == 8, "pine_clearing_fits_a_pack", "%d / 8" % ring)
	for sp: Dictionary in router.get_region_data(REGION)["spawns"].values():
		var a: Array = sp["pos"]
		check.call(save.can_stand_at(Vector3(a[0], a[1], a[2])), "spawn_is_free", str(a))

	# 镜头：能走的地方都看得见人；合批的高树不会淡出，得种在挡不着的地方
	region.set_process(false)
	var solid := WudangGateVerify.solids(region)
	var spots: Array[Vector3] = []
	var hidden: Array[String] = []
	for gx in range(-34, 40):
		for gz in range(-28, 14):
			var gy := WildGround.walk_height(Vector2(gx, gz))
			if gy < -900.0:
				continue
			var hero := Vector3(gx, gy, gz)
			if not save.can_stand_at(hero):
				continue
			spots.append(hero)
			var cam: Vector3 = main_node.follow_pose_at(0, hero)["pos"]
			region.sync_camera_occlusion(cam, hero)
			var by := WudangGateVerify.hidden_by(cam, hero, solid)
			if by != "":
				hidden.append("%d,%d:%s" % [gx, gz, by])
	check.call(spots.size() > 350 and hidden.size() <= 3, "hero_visible_everywhere", "spots=%d hidden=%s" % [spots.size(), hidden.slice(0, 12)])
	# 从门底下走过：门慢慢淡到留一层影子，不会整个闪没
	var fader := region.get_occluder_fader()
	fader.restore_all()
	var gate := region.find_child("WW_Gate", true, false) as Node3D
	var under := Vector3(0.0, 2.0, 8.2)
	var gate_cam: Vector3 = main_node.follow_pose_at(0, under)["pos"]
	region.sync_camera_occlusion(gate_cam, under, false)
	var gate_first := fader.get_fade("WW_Gate")
	for _i in range(40):
		fader.advance(0.02)
	check.call(gate_first > 0.99 and absf(fader.get_fade("WW_Gate") - 0.35) < 0.01 and gate.visible, "gate_fades_to_a_ghost", "%.2f -> %.2f" % [gate_first, fader.get_fade("WW_Gate")])
	# 贴着单棵树的北边站，树不能把人盖住
	var tucked: Array[String] = []
	for t: Array in RegionWudangWild.LONE_TREES:
		for off_by: Vector2 in [Vector2(0.0, 0.7), Vector2(0.0, 1.0), Vector2(0.0, 1.6), Vector2(-0.6, 0.5), Vector2(0.6, 0.5), Vector2(-0.6, 0.9), Vector2(0.6, 0.9), Vector2(-1.0, 0.3), Vector2(1.0, 0.3)]:
			var q := Vector2(float(t[1]) + off_by.x, float(t[2]) - off_by.y)
			var h := Vector3(q.x, WildGround.walk_height(q), q.y)
			if h.y < -900.0 or not save.can_stand_at(h):
				continue
			var c: Vector3 = main_node.follow_pose_at(0, h)["pos"]
			region.sync_camera_occlusion(c, h)
			var by := WudangGateVerify.hidden_by(c, h, solid)
			if by != "":
				tucked.append("%s:%s" % [q, by])
	check.call(tucked.is_empty(), "close_trees_fade_too", str(tucked))
	fader.restore_all()
	region.set_process(true)
	region.set_dusk(true)
	var lit := region.lamp_lights.filter(func(l: OmniLight3D) -> bool: return l.light_energy > 1.0).size()
	region.set_dusk(false)
	var unlit := region.lamp_lights.filter(func(l: OmniLight3D) -> bool: return l.light_energy <= 0.0).size()
	check.call(lit == RegionWudangWild.MOONLIT.size() + 2 and unlit == lit, "moonlight_only_at_night", "%d lit, %d off" % [lit, unlit])
	var trees := 0
	var in_way: Array[String] = []
	for n in region.get_node("WildForest").find_children("Bed_*", "MultiMeshInstance3D", true, false):
		var roots: PackedVector3Array = n.get_meta(PlantBeds.ROOTS_META)
		trees += roots.size()
		for r in roots:
			for h in spots:
				if r.z - h.z > 0.0 and r.z - h.z < 17.0 and absf(r.x - h.x) < 1.2:
					in_way.append("%s>%s" % [r, h])
					break
	check.call(trees > 200 and in_way.is_empty(), "forest_dense_and_clear_of_camera", "%d meshes' trees, in way=%s" % [trees, in_way.slice(0, 4)])

	# 草木落地、不长在路上和水里
	var plants := 0
	var off: Array[String] = []
	for n in region.get_node("WildUndergrowth").find_children("Bed_*", "MultiMeshInstance3D", true, false):
		for r: Vector3 in n.get_meta(PlantBeds.ROOTS_META):
			plants += 1
			var p := Vector2(r.x, r.z)
			if absf(r.y - WildGround.height(p)) > 0.1 or WildGround.off_walk(p) < 0.3 or WildGround.water_at(p).x < 0.2:
				off.append(str(r))
	check.call(plants > 900 and off.is_empty(), "undergrowth_dense_and_grounded", "%d plants, off=%s" % [plants, off.slice(0, 5)])
	var herbs := region.find_child("WW_Herbs", true, false).get_meta(CragFlora.ROOTS_META) as PackedVector3Array
	var bad_herbs: Array[String] = []
	for r in herbs:
		if absf(r.y - WildGround.height(Vector2(r.x, r.z))) > 0.06 or WildGround.water_at(Vector2(r.x, r.z)).x < 0.2:
			bad_herbs.append(str(r))
	check.call(herbs.size() == RegionWudangWild.HERBS.size() * 3 and bad_herbs.is_empty(), "herbs_on_ground", str(bad_herbs))

	# 地名跟着走；出柴门回到丹房旁
	check.call(router.area_name(REGION, Vector3(-22.0, 2.9, -6.0)) == "险林" and router.area_name(REGION, Vector3(1.5, 1.3, -16.0)) == "寒潭" and router.area_name(REGION, Vector3(27.0, 3.6, -8.0)) == "松岭" and router.area_name(REGION, Vector3(-19.0, 5.6, -23.0)) == "采参崖坡" and router.area_name(REGION, Vector3(0.0, 2.0, 3.0)) == "岔路口" and router.area_name(REGION, Vector3(0.0, 2.0, 10.8)) == "岔路口", "area_names")
	await main_node._push_direction(Vector3(0.0, 2.0, 10.0), Vector2(0.0, 1.0), 120)
	for _i in range(90):
		await tree.physics_frame
	check.call(router.current_region_id == YARD and player.position.distance_to(Vector3(30.6, 3.96, -28.4)) < 1.5, "gate_leads_back_to_yard", "%s %s" % [router.current_region_id, player.position])
	router.travel_to("T01_watertown_proto", "from_wudang", true)
	await tree.physics_frame
	await tree.process_frame
	check.call(main_node.get_child_count() == children and atmo.region_world_materials == main_node.village_mats["world_materials"], "no_leak_after_round_trip", "%d -> %d" % [children, main_node.get_child_count()])

	if fails.is_empty():
		print("[WUDANG_WILD_VERIFY_PASS] All %d wudang back mountain checks passed!" % passed[0])
	else:
		print("[WUDANG_WILD_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
	tree.quit(0 if fails.is_empty() else 1)
