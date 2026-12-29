class_name LuoyangSquareVerify
extends RefCounted

## 看板 #62 样板门禁：--verify-luoyang-square。走得通、门口到得了、镜头看得见人、摊位有摊主、石板上不长草、夜里亮灯、不漏节点。
## --measure-square=<份数> 是开窗口测帧数用的：份数大于 1 时在旁边再摆几份，估计整座城的开销。

const REGION := "C01_luoyang_city"
## 广场 → 南大街南头 → 回广场 → 上街面 → 东头 → 西头 → 长坡第一个平台
const WALK := [
	Vector2(0.0, 7.0), Vector2(0.0, 12.0), Vector2(0.0, 23.0), Vector2(0.0, 12.0), Vector2(0.0, 6.0), Vector2(13.0, 5.4), Vector2(13.0, 0.0), Vector2(27.6, -1.8),
	# 东市：茶楼 → 粮行 → 瓷器铺 → 嵩阳门 → 东头 → 下码头 → 木栈台 → 从西边踏步上来
	Vector2(38.0, -1.8), Vector2(38.7, -6.4), Vector2(38.0, -1.8), Vector2(49.3, -2.4), Vector2(49.3, -9.3), Vector2(49.3, -2.4), Vector2(60.2, -2.8), Vector2(60.2, -5.4), Vector2(60.2, -2.8), Vector2(71.4, -2.8), Vector2(71.4, -8.6), Vector2(71.4, -2.8), Vector2(81.0, -2.6), Vector2(81.0, -9.4), Vector2(81.0, -2.6),
	Vector2(89.6, -1.0), Vector2(80.0, -0.2), Vector2(73.0, 0.4), Vector2(73.0, 5.6), Vector2(70.7, 5.6), Vector2(69.6, 4.5), Vector2(60.5, 4.5), Vector2(60.5, 8.4), Vector2(60.5, 5.6), Vector2(57.6, 4.4), Vector2(55.8, 5.0), Vector2(54.0, 5.7), Vector2(48.0, 5.6), Vector2(48.0, 0.4), Vector2(38.0, 0.2), Vector2(27.6, -1.8),
	Vector2(13.2, -2.6), Vector2(13.2, -9.8), Vector2(13.2, -2.6), Vector2(24.0, -2.6), Vector2(24.0, -5.6), Vector2(24.0, -2.6),
	Vector2(13.2, -2.6), Vector2(0.0, -2.6), Vector2(-9.0, -2.6), Vector2(-9.0, -9.3), Vector2(-9.0, -2.6), Vector2(-20.0, -2.6), Vector2(-20.0, -5.8), Vector2(-20.0, -2.6), Vector2(-27.6, -2.4),
	# 西坊：当铺 → 杂货铺 → 下幽巷到暗市门口 → 民居院门 → 西头 → 回广场
	Vector2(-35.5, -3.4), Vector2(-35.5, -8.9), Vector2(-35.5, -3.4), Vector2(-45.2, -3.0), Vector2(-47.5, -5.8), Vector2(-46.4, -3.0), Vector2(-56.0, -3.4), Vector2(-56.0, -8.0), Vector2(-56.0, -15.0), Vector2(-56.4, -21.6), Vector2(-56.0, -12.0), Vector2(-56.0, -3.0),
	Vector2(-65.0, -3.0), Vector2(-67.0, -5.6), Vector2(-67.0, -8.5), Vector2(-67.0, -5.6), Vector2(-68.6, -3.0), Vector2(-75.0, -2.6), Vector2(-82.0, -1.0), Vector2(-70.0, 0.6), Vector2(-57.0, 0.6), Vector2(-43.0, 0.6), Vector2(-29.0, -0.4), Vector2(-13.0, -0.4), Vector2(-13.0, 4.0), Vector2(-4.0, 5.6), Vector2(0.0, 4.0),
	Vector2(0.0, -2.0), Vector2(0.0, -10.6),
	# 上到北街：六扇门 → 铁匠铺 → 东头 → 镖局 → 药铺 → 布庄 → 西头 → 北邙门 → 再下坡回广场
	Vector2(0.0, -21.6), Vector2(0.0, -24.6), Vector2(9.6, -25.4), Vector2(9.6, -31.6), Vector2(9.6, -35.6), Vector2(9.6, -31.6), Vector2(9.6, -25.4), Vector2(24.4, -25.6), Vector2(24.4, -30.4), Vector2(24.4, -25.6), Vector2(30.0, -25.6), Vector2(30.0, -32.2), Vector2(31.4, -32.3), Vector2(31.4, -31.8), Vector2(30.0, -32.2), Vector2(30.0, -25.6), Vector2(12.0, -25.8), Vector2(-8.6, -26.2), Vector2(-8.6, -32.2), Vector2(-13.4, -32.4), Vector2(-9.6, -32.4), Vector2(-9.6, -34.9), Vector2(-9.6, -26.4),
	Vector2(-15.6, -25.6), Vector2(-18.4, -25.6), Vector2(-25.4, -26.4), Vector2(-25.4, -32.6), Vector2(-23.8, -34.0), Vector2(-23.8, -36.3), Vector2(-23.8, -34.0), Vector2(-25.4, -32.6), Vector2(-25.4, -26.4), Vector2(-34.0, -26.4), Vector2(-34.0, -30.4), Vector2(-34.0, -26.4), Vector2(-37.4, -26.0), Vector2(-17.0, -25.6), Vector2(0.0, -25.8), Vector2(0.0, -36.8), Vector2(0.0, -24.6), Vector2(0.0, -4.4),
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
	router.travel_to(REGION, "plaza", true)
	await tree.physics_frame
	await tree.physics_frame
	var region := router.active_region_node as RegionLuoyangCity
	check.call(region != null and router.current_region_id == REGION, "enter")
	if region == null:
		tree.quit(1)
		return
	var children := main_node.get_child_count()
	var ward := region.parts.filter(func(b: LuoyangBlock) -> bool: return b is RegionLuoyangWestWard)[0] as RegionLuoyangWestWard
	var guide_home := ward.guide.position
	check.call(not ward.guide.visible and ward._leaves.all(func(n: Node3D) -> bool: return n.rotation.y == 0.0), "dark_market_shut_on_arrival")
	# 走路时别让路人挡道
	for a: TownAmbient in region.find_children("*", "TownAmbient", true, false):
		a.set_process(false)
		for person: Node3D in a._solids:
			person.position = Vector3(-300.0, 0.0, -2.0)
	# 每一站：站得住、镜头看得见
	var hidden: Array[Vector2] = []
	for p: Vector2 in WALK:
		var y := RegionLuoyangCity.sample_walkable_height(p)
		if y < -900.0:
			hidden.append(p)
			continue
		var foot := Vector3(p.x, y, p.y)
		var cam: Vector3 = main_node.follow_pose_at(0, foot)["pos"]
		region.sync_camera_occlusion(cam, foot, true)
		if _covered(region, cam, foot + Vector3(0.0, 1.2, 0.0)):
			hidden.append(p)
	# 站在长坡上：牌坊淡到只剩一点，匾跟着它，不单独消失也不单独留着
	var fader := region.get_occluder_fader()
	for i in range(30): # 往坡上走，走到牌坊真挡住人为止
		var at := Vector2(0.0, -7.0 - i * 0.25)
		var behind := Vector3(0.0, RegionLuoyangCity.sample_walkable_height(at), at.y)
		region.sync_camera_occlusion(main_node.follow_pose_at(0, behind)["pos"], behind, true)
		if fader.get_fade("LYS_Paifang") < 0.5:
			break
	var gate := region.get_node("Shops/LYS_Paifang") as Node3D
	var alphas: Array[float] = []
	for g: Node in [gate] + gate.find_children("*", "GeometryInstance3D", true, false):
		if g is GeometryInstance3D and g.is_visible_in_tree() and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			alphas.append(1.0 - g.transparency)
	var plaque := gate.find_child("SceneSign_lys_plaque_luoyang", true, false) as Node3D
	check.call(plaque != null and plaque.is_visible_in_tree() and alphas.size() >= 3 and alphas.max() - alphas.min() < 0.02 and alphas.max() < 0.5, "paifang_fades_with_plaque", str(alphas))
	region.restore_occluders()
	check.call(hidden.is_empty(), "hero_visible", str(hidden))
	player.set_pose(Vector3(0.0, RegionLuoyangCity.SQUARE, 4.4), 0, 0)
	# 路很长，按四倍速走；每一步的时长不变
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = ticks * 4
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 32
	var got: Array = await WudangWildVerify._walk(main_node, WALK)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = ticks
	Engine.max_physics_steps_per_frame = 8
	check.call(got[0] == null and float(got[1]) < 0.3, "walk_all", "stuck=%s step=%.2f at=%s" % (got + [player.position]))
	# 幽巷往下走，脚要踩在画出来的石阶上
	var off := 0.0
	for i in range(1, RegionLuoyangWestWard.LANE_STEPS):
		var step := ward.find_child("LaneStep_%d" % i, true, false) as MeshInstance3D
		off = maxf(off, absf(step.position.y + (step.mesh as BoxMesh).size.y * 0.5 - RegionLuoyangWestWard.sample_walkable_height(Vector2(0.0, step.position.z))))
	check.call(off < 0.02, "lane_steps_under_feet", "%.3f" % off)
	# 西坊南边人行道走到头有石栏，不能踩到广场的草坡上空
	player.set_pose(Vector3(-30.5, 0.0, 1.8), 0, 0)
	await WudangWildVerify._walk(main_node, [Vector2(-26.0, 1.8)])
	var at_rail := player.position.x > -30.0 and player.position.x < -29.2
	for x: float in [-28.7, 28.7]: # 两头的草坡上空都不算能站的地方
		at_rail = at_rail and RegionLuoyangCity.sample_walkable_height(Vector2(x, 1.8)) < -900.0
	check.call(at_rail, "pavement_ends_closed", "x=%.2f" % player.position.x)
	# 台基边上不能直接掉下来
	var drop := 0.0
	for e: Array in [[Vector3(13.2, 0.6, -9.9), Vector2(9.0, -9.9), Vector2(9.0, -8.5)], [Vector3(24.0, 0.3, -5.5), Vector2(27.6, -5.5), Vector2(27.6, -4.4)], [Vector3(49.3, 0.6, -9.1), Vector2(55.2, -9.1), Vector2(55.2, -7.4)], [Vector3(11.0, 5.2, -35.4), Vector2(16.6, -35.4), Vector2(16.6, -33.6)], [Vector3(-10.1, 5.35, -34.6), Vector2(-15.0, -34.6), Vector2(-15.0, -33.0)], [Vector3(-11.0, 4.9, -32.2), Vector2(-13.4, -31.8), Vector2(-13.4, -29.0)], [Vector3(-35.5, 0.85, -9.2), Vector2(-39.2, -9.2), Vector2(-39.2, -7.6)]]:
		player.set_pose(e[0], 0, 0)
		drop = maxf(drop, float((await WudangWildVerify._walk(main_node, [e[1]]))[1]))
		drop = maxf(drop, float((await WudangWildVerify._walk(main_node, [e[2]]))[1]))
	check.call(drop < 0.25, "no_drop_off_podium", "%.2f" % drop)
	# 摊位后面都有人
	var empty: Array[String] = []
	for sheet: String in VENDORS:
		var stall := region.find_child(VENDORS[sheet], true, false) as Node3D
		var ok := false
		for f: Array in RegionLuoyangCity.PEOPLE:
			ok = ok or (f[0] == sheet and stall != null and (f[1] as Vector3).distance_to(stall.position) < 1.2)
		if not ok:
			empty.append(sheet)
	for s: Array in RegionLuoyangEastMarket.STALLS:
		if not RegionLuoyangEastMarket.PEOPLE.any(func(f: Array) -> bool: return f[0] == s[2] and (f[1] as Vector3).distance_to(Vector3(s[1], 0.0, s[5])) < 1.0):
			empty.append(s[4])
	check.call(empty.is_empty(), "every_stall_has_vendor", str(empty))
	# 人不能站进墙和东西里
	var stuck: Array[String] = []
	var shapes: Array[Node] = [] # 四块的都算，接缝那边的也不能撞上
	for block: LuoyangBlock in [region] + region.parts:
		shapes.append_array(block.collision_root.find_children("*", "CollisionShape3D", true, false))
	for block: LuoyangBlock in [region] + region.parts:
		var folk: Array = (block.get("PEOPLE") as Array).duplicate()
		if block is RegionLuoyangWestWard:
			folk.append(["guide", RegionLuoyangWestWard.GUIDE_POS])
		for f: Array in folk:
			var foot: Vector3 = block.to_global(f[1])
			for cs: CollisionShape3D in shapes:
				var near := cs.global_transform.affine_inverse() * (foot + Vector3(0.0, 0.6, 0.0))
				var gap := INF
				if cs.shape is BoxShape3D:
					var half := (cs.shape as BoxShape3D).size * 0.5
					if absf(near.y) < half.y + 0.5:
						gap = Vector2(maxf(absf(near.x) - half.x, 0.0), maxf(absf(near.z) - half.z, 0.0)).length()
				elif cs.shape is CylinderShape3D and Vector2(near.x, near.z).length() > 0.01: # 正中心的是自己
					var c := cs.shape as CylinderShape3D
					if absf(near.y) < c.height * 0.5 + 0.5:
						gap = Vector2(near.x, near.z).length() - c.radius
				if gap < 0.24:
					stuck.append("%s %.2f" % [f[0], gap])
	check.call(stuck.is_empty(), "people_clear", str(stuck))
	var weeds: Array[String] = []
	for block: LuoyangBlock in [region] + region.parts:
		for n in block.find_children("*", "MultiMeshInstance3D", true, false):
			for key: String in [CragFlora.ROOTS_META, PlantBeds.ROOTS_META]:
				if block.owns(n) and n.has_meta(key):
					for root: Vector3 in n.get_meta(key):
						if is_nan(block.call("plant_height", Vector2(root.x, root.z))):
							weeds.append(str(root.snapped(Vector3.ONE * 0.1)))
	check.call(weeds.is_empty(), "no_weeds_on_paving", str(weeds.slice(0, 5)))
	var grain: Array[String] = []
	var density := PixelDensityAudit.collect(region)
	for key: String in density:
		var k := float(density[key]["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if k < PixelDensityAudit.MIN_RATIO or k > PixelDensityAudit.MAX_RATIO:
			grain.append("%s %.2f" % [key, k])
	var mips: Array[String] = []
	for where: Array in [["res://assets/models/", "ly_square_"], ["res://assets/models/", "lyn_street_"], ["res://assets/models/", "lyn_court_"], ["res://assets/models/", "lye_market_"], ["res://assets/models/", "lyw_ward_"], ["res://assets/models/", "lysg_south_gate_"], ["res://assets/textures/", "lys_"]]:
		for png in DirAccess.get_files_at(where[0]):
			if png.begins_with(where[1]) and png.ends_with(".png.import"):
				var cfg := ConfigFile.new()
				if cfg.load(where[0] + png) != OK or bool(cfg.get_value("params", "mipmaps/generate", true)) or int(cfg.get_value("params", "compress/mode", 1)) != 0 or int(cfg.get_value("params", "detect_3d/compress_to", 1)) != 0:
					mips.append(png)
	var linear: int = main_node._count_linear_filtered_world_mats(region)
	check.call(mips.is_empty() and linear == 0, "nearest_no_mipmaps", "linear=%d %s" % [linear, mips])
	check.call(grain.is_empty(), "pixel_density", "%d 种材质 %s" % [density.size(), grain])
	region.set_dusk(true)
	var told := ward.guide.visible # 分块当场就跟着变
	var lit := region.lamp_lights.all(func(l: OmniLight3D) -> bool: return l.light_energy > 1.0) and region._glow.all(func(m: StandardMaterial3D) -> bool: return m.emission_energy_multiplier > 0.5)
	region.set_dusk(false)
	var dark := region.lamp_lights.all(func(l: OmniLight3D) -> bool: return l.light_energy < 0.01) and region._glow.all(func(m: StandardMaterial3D) -> bool: return m.emission_energy_multiplier < 0.2)
	for key: String in RegionLuoyangCity.PAPER: # 门窗用的每种窗纸都要在里面
		dark = dark and region._glow.any(func(m: StandardMaterial3D) -> bool: return m.resource_name.contains(key))
	check.call(told and not ward.guide.visible and lit and region._glow.size() >= 4 and dark, "dusk_lights", "lamps=%d glow=%d" % [region.lamp_lights.size(), region._glow.size()])
	# 走真的昼夜切换：广场和分块要一起亮、一起灭
	var odd: Array[String] = []
	for dusk: bool in [true, false]:
		main_node.atmosphere_system.set_dusk(dusk)
		for _i in range(3):
			await tree.process_frame
		for block: LuoyangBlock in [region] + region.parts:
			var lamps_ok := block.lamp_lights.all(func(l: OmniLight3D) -> bool: return (l.light_energy > 1.0) == dusk)
			var glow_ok := block._glow.size() >= 3 and block._glow.all(func(m: StandardMaterial3D) -> bool: return (m.emission_energy_multiplier > 0.5) == dusk)
			if not lamps_ok or not glow_ok:
				odd.append("%s dusk=%s" % [block.name, dusk])
	check.call(odd.is_empty(), "blocks_follow_dusk", str(odd))
	# 暗市：白天关门没人，入夜开门、亮青灯、接引人出来，人也挡得住
	player.set_pose(Vector3(-56.0, RegionLuoyangWestWard.LANE, -16.0), 0, 0)
	ward.guide.position = guide_home
	var spot := Vector2(guide_home.x + RegionLuoyangWestWard.AT.x, guide_home.z + RegionLuoyangWestWard.AT.z)
	var market: Array[bool] = [ward._leaves.size() == 2, ward._ghost_lights.size() == RegionLuoyangWestWard.GHOST_LAMPS.size(), ward._ghost_mats.size() == 2]
	for dusk: bool in [true, false]:
		main_node.atmosphere_system.set_dusk(dusk)
		for _i in range(3):
			await tree.process_frame
		market.append(ward.guide.visible == dusk)
		market.append(ward._ghost_mats.all(func(m: StandardMaterial3D) -> bool: return (m.emission_energy_multiplier > 1.0) == dusk))
		player.set_pose(Vector3(-56.0, RegionLuoyangWestWard.LANE, -16.0), 0, 0)
		await tree.physics_frame
		market.append(((await WudangWildVerify._walk(main_node, [spot]))[0] == null) != dusk) # 夜里有人挡着走不到，白天走得到
		market.append(ward._leaves.all(func(n: Node3D) -> bool: return (absf(n.rotation.y) > 0.4) == dusk))
		market.append(ward._ghost_lights.all(func(l: OmniLight3D) -> bool: return (l.light_energy > 1.0) == dusk))
	# 白天正站在他的位置上，入夜他现身，主角走得开
	main_node.atmosphere_system.set_dusk(true)
	for _i in range(3):
		await tree.process_frame
	market.append(ward.guide.visible and (await WudangWildVerify._walk(main_node, [Vector2(-56.0, -16.0)]))[0] == null)
	main_node.atmosphere_system.set_dusk(false)
	await tree.process_frame
	check.call(not market.has(false), "dark_market_night_only", str(market))
	# 倒影：看不见湖就停；回翠湖恢复；在翠湖开打、打完都还在
	var water: WaterSystem = main_node.water_system
	var refl: Array[bool] = [not water.reflecting]
	router.travel_to("T01_watertown_proto", "default", true)
	await tree.process_frame
	refl.append(water.reflecting)
	main_node._enter_battle_immediate()
	await tree.process_frame
	refl.append(water.reflecting)
	main_node._exit_battle_immediate()
	await tree.process_frame
	refl.append(water.reflecting)
	router.travel_to(REGION, "plaza", true)
	await tree.process_frame
	refl.append(not water.reflecting)
	check.call(not refl.has(false), "reflection_follows_lake", str(refl))
	router.travel_to("T02_heifeng_road_proto", "from_west", true)
	await tree.physics_frame
	router.travel_to(REGION, "plaza", true)
	await tree.physics_frame
	check.call(main_node.get_child_count() == children, "no_leak", "%d -> %d" % [children, main_node.get_child_count()])
	if fails.is_empty():
		print("[LUOYANG_SQUARE_VERIFY_PASS] All %d luoyang square checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[LUOYANG_SQUARE_VERIFY_FAIL] %s" % str(fails))
		tree.quit(1)


## 还显示着的东西里，有没有挡在镜头和头之间的
static func _covered(region: RegionLuoyangCity, cam: Vector3, head: Vector3) -> bool:
	var v := head - cam
	for part: String in ["Shops", "Props", "Plants", "Stalls", "Dock", "Lane"]:
		var things: Array[Node] = []
		for block: Node3D in [region] + region.parts:
			if block.has_node(part):
				things.append_array(block.get_node(part).get_children())
		for n: Node3D in things:
			if not n.visible or String(n.name) == "LYS_Paifang" or n is OmniLight3D or (part == "Plants" and not String(n.name).contains("Tree_")):
				continue
			var e := OccluderFader.build_entry(n.name, n)
			if not e.is_empty() and OccluderFader.ray_hits_entry(cam, v.normalized(), v.length() - 0.3, e):
				return true
	return false


static func measure(main_node: Node3D, copies: int) -> void:
	var tree := main_node.get_tree()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_move_to_foreground() # 窗口被挡住时系统不画，数字是假的
	main_node.world_router.travel_to(REGION, "plaza", true)
	for i in range(1, copies): # 前后左右再摆几份，灯、植物、房子都照算
		var extra := RegionLuoyangCity.new()
		extra.player = main_node.player
		main_node.add_child(extra)
		extra.build()
		extra.position = [Vector3(-180.0, 0.0, 0.0), Vector3(180.0, 0.0, 0.0), Vector3(0.0, 0.0, -90.0), Vector3(180.0, 0.0, -90.0)][(i - 1) % 4]
	for spot: String in ["sq_center", "sq_inn", "sq_east", "sq_south", "sq_slope", "nt_center", "nt_escort", "nt_yamen", "nt_west", "nt_gate", "wt_pawn", "wt_grocer", "wt_lane", "wt_market", "wt_yard", "wt_laundry", "et_west", "et_tea", "et_mid", "et_silk", "et_gate", "et_dock", "et_boats", "nt_center@dusk", "et_tea@dusk", "wt_market@dusk"]:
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
