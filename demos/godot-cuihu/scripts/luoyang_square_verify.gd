class_name LuoyangSquareVerify
extends RefCounted

## 看板 #62 样板门禁：--verify-luoyang-square。走得通、门口到得了、镜头看得见人、摊位有摊主、石板上不长草、夜里亮灯、不漏节点。
## --measure-square=<份数> 是开窗口测帧数用的：份数大于 1 时在旁边再摆几份，估计整座城的开销。

const REGION := "C01_luoyang_square"
## 广场 → 南大街南头 → 回广场 → 上街面 → 东头 → 西头 → 长坡第一个平台
const WALK := [
	Vector2(0.0, 7.0), Vector2(0.0, 12.0), Vector2(0.0, 23.0), Vector2(0.0, 12.0), Vector2(0.0, 6.0), Vector2(13.0, 5.4), Vector2(13.0, 0.0), Vector2(27.6, -1.8), Vector2(13.2, -2.6), Vector2(13.2, -5.6),
	Vector2(13.2, -2.6), Vector2(0.0, -2.6), Vector2(-9.0, -2.6), Vector2(-9.0, -6.2), Vector2(-9.0, -2.6), Vector2(-20.0, -2.6), Vector2(-20.0, -5.8), Vector2(-20.0, -2.6), Vector2(-27.6, -2.4), Vector2(-13.0, -0.4), Vector2(-13.0, 4.0), Vector2(-4.0, 5.6), Vector2(0.0, 4.0),
	Vector2(0.0, -2.0), Vector2(0.0, -10.6),
]
const VENDORS := {"npc_ly_vendor_fruit": "LYS_CounterOchre", "npc_ly_vendor_snack": "LYS_CounterRed", "npc_ly_vendor_silk": "LYS_StallBlue"}


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[LUOYANG_SQUARE_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[LUOYANG_SQUARE_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	check.call(router.validate_data().is_empty(), "regions_json_valid", str(router.validate_data()))
	router.travel_to(REGION, "square", true)
	await tree.physics_frame
	await tree.physics_frame
	var region := router.active_region_node as RegionLuoyangSquare
	check.call(region != null and router.current_region_id == REGION, "enter")
	if region == null:
		tree.quit(1)
		return
	var children := main_node.get_child_count()
	region.ambient.set_process(false) # 走路时别让路人挡道
	for person: Node3D in region.ambient._solids:
		person.position = Vector3(40.0, 0.0, -2.0)
	# 每一站：站得住、镜头看得见
	var hidden: Array[Vector2] = []
	var cam_off := Vector3(0.0, 1.1 + sin(deg_to_rad(19.0)) * 22.8, cos(deg_to_rad(19.0)) * 22.8)
	for p: Vector2 in WALK:
		var y := RegionLuoyangSquare.sample_walkable_height(p)
		if y < -900.0:
			hidden.append(p)
			continue
		var foot := Vector3(p.x, y, p.y)
		region.sync_camera_occlusion(foot + cam_off, foot, true)
		if _covered(region, foot + cam_off, foot + Vector3(0.0, 1.2, 0.0)):
			hidden.append(p)
	region.get_occluder_fader().restore_all()
	check.call(hidden.is_empty(), "hero_visible", str(hidden))
	player.set_pose(Vector3(0.0, RegionLuoyangSquare.SQUARE, 4.4), 0, 0)
	var got: Array = await WudangWildVerify._walk(main_node, WALK)
	check.call(got[0] == null and float(got[1]) < 0.3, "walk_all", "stuck=%s step=%.2f" % got)
	# 摊位后面都有人
	var empty: Array[String] = []
	for sheet: String in VENDORS:
		var stall := region.find_child(VENDORS[sheet], true, false) as Node3D
		var ok := false
		for f: Array in RegionLuoyangSquare.PEOPLE:
			ok = ok or (f[0] == sheet and stall != null and (f[1] as Vector3).distance_to(stall.position) < 1.2)
		if not ok:
			empty.append(sheet)
	check.call(empty.is_empty(), "every_stall_has_vendor", str(empty))
	# 人不能站进墙和东西里
	var space := main_node.get_world_3d().direct_space_state
	var stuck: Array[String] = []
	for f: Array in RegionLuoyangSquare.PEOPLE:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = (f[1] as Vector3) + Vector3(0.0, 0.9, 0.0)
		q.collision_mask = CollisionBuilder.LAYER_LOWER
		if space.intersect_point(q, 8).size() > 1: # 自己的碰撞算一个
			stuck.append(f[0])
	check.call(stuck.is_empty(), "people_clear", str(stuck))
	var weeds: Array[String] = []
	for n in region.find_children("*", "MultiMeshInstance3D", true, false):
		for key: String in [CragFlora.ROOTS_META, PlantBeds.ROOTS_META]:
			if n.has_meta(key):
				for root: Vector3 in n.get_meta(key):
					if is_nan(RegionLuoyangSquare.plant_height(Vector2(root.x, root.z))):
						weeds.append(str(root.snapped(Vector3.ONE * 0.1)))
	check.call(weeds.is_empty(), "no_weeds_on_paving", str(weeds.slice(0, 5)))
	var grain: Array[String] = []
	var density := PixelDensityAudit.collect(region)
	for key: String in density:
		var k := float(density[key]["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if k < PixelDensityAudit.MIN_RATIO or k > PixelDensityAudit.MAX_RATIO:
			grain.append("%s %.2f" % [key, k])
	check.call(grain.is_empty(), "pixel_density", "%d 种材质 %s" % [density.size(), grain])
	region.set_dusk(true)
	var lit := region.lamp_lights.all(func(l: OmniLight3D) -> bool: return l.light_energy > 1.0) and region._glow.all(func(m: StandardMaterial3D) -> bool: return m.emission_energy_multiplier > 0.5)
	region.set_dusk(false)
	check.call(lit and region._glow.size() >= 3, "dusk_lights", "lamps=%d glow=%d" % [region.lamp_lights.size(), region._glow.size()])
	router.travel_to("T02_heifeng_road_proto", "from_west", true)
	await tree.physics_frame
	router.travel_to(REGION, "square", true)
	await tree.physics_frame
	check.call(main_node.get_child_count() == children, "no_leak", "%d -> %d" % [children, main_node.get_child_count()])
	if fails.is_empty():
		print("[LUOYANG_SQUARE_VERIFY_PASS] All %d luoyang square checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[LUOYANG_SQUARE_VERIFY_FAIL] %s" % str(fails))
		tree.quit(1)


## 还显示着的东西里，有没有挡在镜头和头之间的
static func _covered(region: RegionLuoyangSquare, cam: Vector3, head: Vector3) -> bool:
	var v := head - cam
	for part: String in ["Shops", "Props"]:
		for n: Node3D in region.get_node(part).get_children():
			if not n.visible or String(n.name) == "LYS_Paifang" or n is OmniLight3D:
				continue
			var e := OccluderFader.build_entry(n.name, n)
			if not e.is_empty() and OccluderFader.ray_hits_entry(cam, v.normalized(), v.length() - 0.3, e):
				return true
	return false


static func measure(main_node: Node3D, copies: int) -> void:
	var tree := main_node.get_tree()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	main_node.world_router.travel_to(REGION, "square", true)
	for i in range(1, copies): # 前后左右再摆几份，灯、植物、房子都照算
		var extra := RegionLuoyangSquare.new()
		extra.player = main_node.player
		main_node.add_child(extra)
		extra.build()
		extra.position = [Vector3(74.0, 0.0, 0.0), Vector3(-74.0, 0.0, 0.0), Vector3(0.0, 4.0, -46.0), Vector3(74.0, 4.0, -46.0)][(i - 1) % 4]
	for spot: String in ["sq_center", "sq_center@dusk", "sq_inn", "sq_east", "sq_south", "sq_slope"]:
		FollowCapture.setup_capture(main_node, spot)
		for _i in range(60):
			await tree.process_frame
		var worst := 0.0
		var t0 := Time.get_ticks_usec()
		var last := t0
		for _i in range(300):
			await tree.process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, float(now - last) / 1000.0)
			last = now
		print("[SQUARE_FPS] copies=%d %s fps=%.0f worst=%.1fms draws=%d tris=%d" % [copies, spot, 300.0e6 / float(last - t0), worst, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	tree.quit(0)
