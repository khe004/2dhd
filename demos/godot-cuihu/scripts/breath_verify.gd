class_name BreathVerify
extends RefCounted

## 看板 #98 无头门禁：--verify-breath。地图上的人和野兽站着都在呼吸，战斗里等待的人在呼吸，一动手一迈步就停；狼和老虎会踱步，踱到哪儿都站得住。
## 录像：--demo-motion=<站位>|battle:<遭遇>|walk[:站位]|run[:站位]|street:<路人 id>,<秒>，配 --write-movie，站位名见 follow_capture.gd

const REGIONS := ["T01_watertown_proto", "T02_heifeng_road_proto", "C01_luoyang_city", "C01_ly_south_gate", "C01_ly_inn_hall", "C01_ly_shuyuan_hall", "S05_wudang_mountain", "S05_wudang_alchemy", "S05_wudang_hall", "S05_wudang_dorm", "S05_wudang_wild"]
const FIGHTS := ["wudang_trial_shen", "wudang_spar_song", "houshan_python", "houshan_wolves"]


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[BREATH_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[BREATH_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var bm: BattleManager = main_node.battle_manager

	for rid: String in REGIONS:
		router.travel_to(rid, "default", true)
		for _i in range(3):
			await tree.process_frame
		var still: Array[String] = []
		var phases := {}
		var n := 0
		for mi: MeshInstance3D in main_node.find_children("*", "MeshInstance3D", true, false):
			var mat := mi.material_override as ShaderMaterial
			if mat == null or mat.shader == null or not mat.shader.resource_path.ends_with("pixel_sprite_normal.gdshader") or not mi.is_visible_in_tree() or mi == player.sprite_mesh:
				continue
			var tex := mat.get_shader_parameter("albedo_tex") as Texture2D
			var file := tex.resource_path.get_file() if tex != null else "?"
			if file.begins_with("wood_dummy") or file.begins_with("npc_wudang_sword"): # 木桩不是活的，舞剑的一直在动
				continue
			if mi.get_parent().get_parent() != null and mi.get_parent().get_parent().name == "Pedestrians": # 行人走着，停步让路时才呼吸
				continue
			n += 1
			phases[mat.get_shader_parameter("breath_offset")] = true
			if not SpriteBreath.is_breathing(mat):
				still.append("%s(%s)" % [mi.get_path(), file])
		check.call(still.is_empty() and phases.size() == n, rid + "_everyone_breathes", "%d 个 %s" % [n, still.slice(0, 5)])
		if rid == "C01_luoyang_city":
			_check_walkers(main_node, player, check)

	# 主角：站定呼吸，迈步就停
	router.travel_to("S05_wudang_mountain", "default", true)
	player.use_forced_input = true
	player.forced_input = Vector2.ZERO
	await tree.create_timer(0.9).timeout
	check.call(SpriteBreath.is_breathing(player.sprite_mat), "hero_breathes_when_idle")
	player.forced_input = Vector2(1.0, 0.0)
	for _i in range(4):
		await tree.physics_frame
		await tree.process_frame
	check.call(not SpriteBreath.is_breathing(player.sprite_mat), "hero_stops_breathing_when_walking")
	# 走和跑各 12 帧，一轮里每帧都轮得到，朝左朝右一直用侧身那两行
	for c: Array in [["walk", false, 1.0, 2], ["walk", false, -1.0, 1], ["run", true, 1.0, 2], ["run", true, -1.0, 1]]:
		router.travel_to("S05_wudang_mountain", "default", true)
		player.forced_input = Vector2(float(c[2]), 0.0)
		player.forced_sprint = bool(c[1])
		var cols := {}
		var rows := {}
		for _i in range(75):
			await tree.physics_frame
			await tree.process_frame
			if player.active_sheet == c[0]:
				var shown: Vector2 = player.sprite_mat.get_shader_parameter("frame_coords")
				cols[int(shown.x)] = true
				rows[int(shown.y)] = true
		var first := 0 if bool(c[1]) else 1
		check.call(cols.size() == PlayerController.GAIT_FRAMES and cols.keys().min() == first and rows.keys() == [int(c[3])], "hero_%s_%s_full_cycle" % [c[0], "right" if float(c[2]) > 0.0 else "left"], "cols=%s rows=%s" % [cols.keys(), rows.keys()])
	player.forced_sprint = false
	player.forced_input = Vector2.ZERO
	player.use_forced_input = false

	for eid: String in FIGHTS:
		main_node.request_encounter_battle(eid, true)
		bm.set_simulation_frozen(true)
		await tree.create_timer(0.9).timeout
		var units: Array[BattleUnit] = [bm.hero]
		units.append_array(bm.dummies)
		check.call(units.all(func(u: BattleUnit) -> bool: return SpriteBreath.is_breathing(u.sprite_mat)), eid + "_all_breathe_while_waiting", "%d 人" % units.size())
		check.call(units.all(func(u: BattleUnit) -> bool: return u.is_beast or (u._in_stance and _shown_col(u) == int(u.stance[1]) and is_equal_approx((u.sprite_mesh.mesh as QuadMesh).size.x, 128.0 * BattleUnit.PIXEL_SIZE))), eid + "_everyone_holds_a_stance")
		bm.dummies[0].set_sheet("combat")
		bm.hero.set_frame(1)
		await tree.process_frame
		await tree.process_frame
		check.call(not SpriteBreath.is_breathing(bm.dummies[0].sprite_mat) and not SpriteBreath.is_breathing(bm.hero.sprite_mat), eid + "_no_breath_while_acting")
		check.call(_shown_col(bm.hero) == 1 and is_equal_approx((bm.hero.sprite_mesh.mesh as QuadMesh).size.x, 64.0 * BattleUnit.PIXEL_SIZE), eid + "_steps_out_of_stance")
		main_node.call("_exit_battle_immediate")
		await tree.process_frame

	await _check_moving_foe(check, tree, main_node, bm)

	# 没佩剑就用空手的架势
	var gs: GameStateStore = main_node.game_state
	var worn: String = str(gs.equipment_slots["weapon"])
	gs.equip_item("weapon", "")
	main_node.request_encounter_battle(FIGHTS[0], true)
	check.call(bm.hero.stance == ["fist", 1], "bare_hand_stance_without_sword", str(bm.hero.stance))
	main_node.call("_exit_battle_immediate")
	gs.equip_item("weapon", worn)
	main_node.request_encounter_battle(FIGHTS[0], true)
	check.call(bm.hero.stance == ["combat", 1], "sword_stance_with_sword", str(bm.hero.stance))
	main_node.call("_exit_battle_immediate")

	await _check_pacing(check, tree, router, player)

	if fails.is_empty():
		print("[BREATH_VERIFY_PASS] All %d breath checks passed!" % passed[0])
	else:
		print("[BREATH_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
	tree.quit(0 if fails.is_empty() else 1)


## 真走位、真跳斩、真挨打：一动就收架势，半空不呼吸，倒地不再摆回去
static func _check_moving_foe(check: Callable, tree: SceneTree, main_node: Node3D, bm: BattleManager) -> void:
	main_node.request_encounter_battle(FIGHTS[0], true)
	bm.set_simulation_frozen(true)
	await tree.create_timer(0.9).timeout
	var foe := bm.dummies[0]
	var was := foe._in_stance
	for leap: bool in [false, true]:
		var done := [false]
		var go := func() -> void:
			if leap:
				await bm._animate_unit_leap(foe, foe.grid_cell + Vector2i(0, 1), bm._cast_generation)
			else:
				await bm._animate_unit_path(foe, [foe.grid_cell + Vector2i(0, -1)] as Array[Vector2i], bm._cast_generation)
			done[0] = true
		go.call()
		await tree.process_frame
		var bad := 0
		var n := 0
		while not done[0]:
			n += 1
			if n > 1 and (foe._in_stance or SpriteBreath.is_breathing(foe.sprite_mat)):
				bad += 1
			await tree.process_frame
		check.call(was and n > 1 and bad == 0, "no_stance_while_%s" % ("leaping" if leap else "walking"), "bad=%d/%d" % [bad, n])
		await tree.create_timer(0.9).timeout
		check.call(foe._in_stance and SpriteBreath.is_breathing(foe.sprite_mat), "stance_back_after_%s" % ("leap" if leap else "walk"))
	foe.is_alive = false
	foe.play_defeat_fall()
	await tree.create_timer(0.9).timeout
	check.call(not SpriteBreath.is_breathing(foe.sprite_mat), "no_breath_after_defeat")
	main_node.call("_exit_battle_immediate")
	await tree.process_frame


static func _shown_col(u: BattleUnit) -> int:
	return int((u.sprite_mat.get_shader_parameter("frame_coords") as Vector2).x)


## 踱步：快进一分钟，都挪过窝、没走远、脚下是能站的地、贴着还能开打；人靠近就停
static func _check_pacing(check: Callable, tree: SceneTree, router: WorldRouter, player: PlayerController) -> void:
	router.travel_to("S05_wudang_wild", "from_yard", true)
	await tree.process_frame
	var beasts := router.dynamic_trigger_root.get_node("WildBeasts") as WildBeasts
	var bad := {}
	var far := {}
	for _i in range(1200):
		beasts._process(0.05)
		for p: Dictionary in beasts._pacers:
			var b := p["body"] as StaticBody3D
			var at := Vector2(b.position.x, b.position.z)
			far[b.name] = maxf(float(far.get(b.name, 0.0)), absf(at.x - (p["home"] as Vector3).x))
			if WildGround.off_walk(at) > 0.0 or absf(b.position.y - WildGround.height(at)) > 0.12 or RegionWudangWild._near_rock(at, 0.3):
				bad[b.name] = at
			for side: float in [-0.85, 0.85]:
				var beside := b.position + Vector3(side, 0.0, 0.0)
				if WildGround.off_walk(Vector2(beside.x, beside.z)) <= 0.0 and router.get_nearby_encounter(beside).is_empty():
					bad[str(b.name) + "_prompt"] = beside
	check.call(bad.is_empty(), "beasts_pace_on_open_ground", str(bad))
	check.call(far.size() == 6 and far.values().all(func(d: float) -> bool: return d > 0.2 and d <= WildBeasts.PACE_M + 0.01), "wolves_and_tiger_pace_near_home", str(far))
	var p0: Dictionary = beasts._pacers[0]
	var body := p0["body"] as StaticBody3D
	player.set_pose(body.position + Vector3(1.2, 0.0, 0.0), 1, 0)
	beasts._process(0.05)
	var x := body.position.x
	for _i in range(400):
		beasts._process(0.05)
	check.call(is_equal_approx(body.position.x, x) and SpriteBreath.is_breathing(p0["mat"]), "beast_holds_still_near_player")


## 街上的行人：走着用 12 帧的走路表，十二格都轮到，身子不上下跳；主角靠近就停步，换回四格的站姿表
static func _check_walkers(main_node: Node3D, player: PlayerController, check: Callable) -> void:
	var bad: Array[String] = []
	var n := 0
	player.set_pose(Vector3(0.0, 0.0, 500.0), 0, 0)
	for a: TownAmbient in main_node.find_children("*", "TownAmbient", true, false):
		a.set_process(false)
		for npc: Dictionary in a._npcs:
			n += 1
			var mat := npc["mat"] as ShaderMaterial
			var mi := npc["mesh"] as MeshInstance3D
			var y := mi.position.y
			var cols := {}
			for _i in range(60):
				a.step_simulation(0.05)
				cols[int((mat.get_shader_parameter("frame_coords") as Vector2).x)] = true
				if not is_equal_approx(mi.position.y, y):
					bad.append(str(npc["id"]) + "_hops")
					break
			if not (mat.get_shader_parameter("albedo_tex") as Texture2D).resource_path.ends_with("_gait_sheet.png") or cols.size() != PlayerController.GAIT_FRAMES:
				bad.append("%s_gait(%d)" % [npc["id"], cols.size()])
			if not _walks(npc):
				bad.append(str(npc["id"]) + "_walk")
			player.global_position = (npc["node"] as Node3D).global_position + Vector3(0.6, 0.0, 0.0)
			a.step_simulation(0.01)
			if mat.get_shader_parameter("albedo_tex") != npc["stand"][0] or mat.get_shader_parameter("normal_tex") != npc["stand"][1] or mat.get_shader_parameter("grid_size") != Vector2(4.0, 4.0) or (mat.get_shader_parameter("frame_coords") as Vector2).x != 0.0 or not SpriteBreath.is_breathing(mat):
				bad.append(str(npc["id"]) + "_stand")
			player.global_position = Vector3(0.0, 0.0, 500.0)
			a.step_simulation(0.05)
			if not _walks(npc):
				bad.append(str(npc["id"]) + "_resume")
		a.set_process(true)
	check.call(n >= 10 and bad.is_empty(), "luoyang_walkers_step", "%d 人 %s" % [n, bad])


static func _walks(npc: Dictionary) -> bool:
	var mat := npc["mat"] as ShaderMaterial
	if (npc["gait"] as Array).size() < 2:
		return false
	return mat.get_shader_parameter("albedo_tex") == npc["gait"][0] and mat.get_shader_parameter("normal_tex") == npc["gait"][1] and mat.get_shader_parameter("grid_size") == Vector2(float(PlayerController.GAIT_FRAMES), 4.0) and not SpriteBreath.is_breathing(mat)



static func demo(main_node: Node3D, spec: String) -> void:
	var arg := spec.split(",")
	var sec := float(arg[1]) if arg.size() > 1 else 4.0
	var tree := main_node.get_tree()
	var player: PlayerController = main_node.player
	var kind := arg[0].get_slice(":", 0)
	var rest := arg[0].get_slice(":", 1) if arg[0].contains(":") else ""
	if kind == "battle":
		var bm: BattleManager = main_node.battle_manager
		if rest.ends_with("@bare"): # 没佩剑
			main_node.game_state.equip_item("weapon", "")
			rest = rest.trim_suffix("@bare")
		main_node.request_encounter_battle(rest, true)
		bm.set_simulation_frozen(true)
	elif kind == "street": # 镜头跟着洛阳街上的一个路人走，主角藏起来
		main_node.world_router.travel_to("C01_luoyang_city", "plaza", true)
		player.set_physics_process(false)
		player.visible = false
		var who: Node3D = null
		for n: Node3D in main_node.find_children("NPC_" + rest, "Node3D", true, false):
			who = n
		if who == null:
			push_error("街上没有这个路人：" + rest)
			tree.quit(1)
			return
		var until := Time.get_ticks_msec() + 600000
		var t := 0.0
		while t < sec and Time.get_ticks_msec() < until:
			player.global_position = who.global_position + Vector3(0.0, 0.0, 1.6)
			t += main_node.get_process_delta_time()
			await tree.process_frame
		tree.quit(0)
		return
	else:
		var moving := kind == "walk" or kind == "run"
		var s: Array = FollowCapture.SPOTS[(rest if rest != "" else "wudang_taiji") if moving else kind]
		main_node.world_router.travel_to(s[0], s[1], true)
		player.set_pose(s[2], s[3], 0)
		if moving: # 右、左、下、上各走四分之一
			player.use_forced_input = true
			player.forced_sprint = kind == "run"
			for dir: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				player.forced_input = dir
				await tree.create_timer(sec / 4.0).timeout
			tree.quit(0)
			return
	await tree.create_timer(sec).timeout
	tree.quit(0)
