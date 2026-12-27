class_name WildBeastsVerify
extends RefCounted

## 看板 #87 无头门禁：--verify-wild-beasts
## 后山野兽：地图上站着、走近能开打、狼群同场、每只都能动手、倒地用画好的帧、当天打赢就没了隔天再来。

const REGION := "S05_wudang_wild"
const FIGHTS := {"houshan_tiger": ["houshan_forest", 1], "houshan_python": ["houshan_pool", 1], "houshan_wolves": ["houshan_pines", 5]}


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[WILD_BEASTS_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[WILD_BEASTS_FAIL] %s %s" % [label, detail])
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var bm: BattleManager = main_node.battle_manager
	var gs: GameStateStore = main_node.game_state
	var dqm: DialogueQuestManager = main_node.dialogue_quest_manager
	router.travel_to(REGION, "from_yard", true)
	await tree.physics_frame
	await tree.process_frame

	var beasts := router.dynamic_trigger_root.get_node_or_null("WildBeasts") as WildBeasts
	check.call(beasts != null and beasts.get_child_count() == 3, "three_packs_on_map")
	for eid: String in FIGHTS:
		var want: Array = FIGHTS[eid]
		var pack := beasts.get_node("Beasts_" + eid) as Node3D
		check.call(pack.visible and pack.get_child_count() == want[1], eid + "_stands_on_map", "%d" % pack.get_child_count())
		var bad: Array[String] = []
		for b: StaticBody3D in pack.get_children():
			var at := Vector2(b.position.x, b.position.z)
			var gap := WildGround.off_walk(at)
			if absf(b.position.y - WildGround.height(at)) > 0.12 or gap > 0.0 or WildGround.water_at(at).x < 0.3 or RegionWudangWild._near_rock(at, 0.3):
				bad.append("%s off=%.2f" % [b.name, gap])
		check.call(bad.is_empty(), eid + "_on_open_ground", str(bad))

		# 走近出提示，按键开打
		var ed: Dictionary = router.active_encounters.filter(func(e: Dictionary) -> bool: return e["encounter_id"] == eid)[0]
		var lead := pack.get_child(0) as Node3D
		player.set_pose(lead.position + Vector3(-1.6, 0.0, 0.6), 2, 0)
		var near := dqm.get_nearest_interactable()
		check.call(str(near.get("type", "")) == "encounter" and str(near.get("id", "")) == eid and str(near.get("prompt", "")) == str(ed["interact_prompt"]), eid + "_prompt", str(near.get("prompt", "")))
		# 每一只的四面八方，只要站得住，贴着它都有提示
		var silent: Array[String] = []
		for b: StaticBody3D in pack.get_children():
			for k in range(8):
				var at := b.position + Vector3(0.85, 0.0, 0.0).rotated(Vector3.UP, k * PI / 4.0)
				if WildGround.off_walk(Vector2(at.x, at.z)) <= 0.0 and str(router.get_nearby_encounter(at).get("encounter_id", "")) != eid:
					silent.append("%s@%d" % [b.name, k])
		check.call(silent.is_empty(), eid + "_prompt_beside_every_beast", str(silent))
		check.call(dqm.try_interact_nearby(true), eid + "_interact_key")
		for _i in range(240): # 按键开打有转场
			if main_node.in_battle_mode:
				break
			await tree.process_frame
		check.call(not beasts.is_visible_in_tree(), eid + "_map_beasts_hidden_in_battle")
		check.call(main_node.in_battle_mode and bm.stage.get_stage_id() == want[0] and bm.dummies.size() == want[1], eid + "_battle", "%s x%d" % [bm.stage.get_stage_id(), bm.dummies.size()])
		bm.set_simulation_frozen(true)
		_check_units(check, bm, eid)
		await _check_turns(check, bm, eid)

		# 全部打倒 → 胜利 → 回到后山，野兽不在了，提示也没了
		var fallen := bm.dummies[0]
		for d in bm.dummies:
			d.min_hp = 0
			d.apply_damage(99999, true, bm.hero.position)
		await tree.create_timer(0.6).timeout # 等受击动作结束，倒地帧不能被它盖掉
		check.call(fallen.active_sheet == "combat" and fallen.anim_frame == 3 and is_zero_approx(fallen.sprite_mesh.rotation.z), eid + "_falls_with_drawn_frame")
		check.call(bm._check_battle_end() and bm.phase == BattleManager.Phase.VICTORY, eid + "_victory")
		var mp_before := gs.martial_points
		main_node.call("_exit_battle_immediate")
		await tree.process_frame
		await tree.physics_frame
		check.call(gs.martial_points - mp_before == 30, eid + "_first_win_pays", "+%d" % (gs.martial_points - mp_before))
		check.call(beasts.is_visible_in_tree() and not pack.visible and not router.trigger_encounter(eid) and router.get_nearby_encounter(lead.position).is_empty(), eid + "_gone_today")
		check.call((lead.get_child(1) as CollisionShape3D).disabled, eid + "_no_ghost_collision")

	# 存档读档：打赢以后站在老虎原位存的档，读回来还在原位；没打赢时位置落在老虎身上的旧档，要退回入口
	var sv: SaveManager = main_node.save_manager
	var spot := ((beasts.get_node("Beasts_houshan_tiger") as Node3D).get_child(0) as Node3D).position
	player.set_pose(spot, 0, 0)
	sv.save_slot("slot_1")
	player.set_pose(spot + Vector3(3.0, 0.0, 0.0), 0, 0)
	check.call(sv.load_slot("slot_1", true) == "ok" and player.position.distance_to(spot) < 0.1, "load_on_beaten_tiger_spot", str(player.position))
	gs.advance_day(1)
	await tree.process_frame
	await tree.physics_frame
	player.set_pose(spot, 0, 0)
	sv.save_slot("slot_2")
	check.call(sv.load_slot("slot_1", true) == "ok" and player.position.distance_to(spot) < 0.1, "load_beaten_save_from_unbeaten_run", str(player.position))
	check.call(sv.load_slot("slot_2", true) == "ok" and player.position.distance_to(spot) > 2.0, "load_unbeaten_save_from_beaten_run", str(player.position))
	sv.load_slot("slot_1", true)
	await tree.process_frame
	beasts = router.dynamic_trigger_root.get_node("WildBeasts") as WildBeasts

	# 隔天都回来；人站在老虎待的地方过夜也不会卡住，走开以后才有碰撞
	var tiger := (beasts.get_node("Beasts_houshan_tiger") as Node3D).get_child(0) as Node3D
	var tiger_hull := tiger.get_child(1) as CollisionShape3D
	player.set_pose(tiger.position, 0, 0)
	gs.advance_day(1)
	await tree.process_frame
	await tree.physics_frame
	check.call(beasts.get_children().all(func(p: Node3D) -> bool: return p.visible) and router.active_encounters.all(func(e: Dictionary) -> bool: return router.is_encounter_present(e)), "all_back_next_day")
	check.call(tiger_hull.disabled, "beast_returns_without_trapping_player")
	player.set_pose(tiger.position + Vector3(2.0, 0.0, 0.0), 0, 0)
	await tree.process_frame
	await tree.physics_frame
	check.call(not tiger_hull.disabled and not (main_node.save_manager as SaveManager).can_stand_at(tiger.position), "beast_solid_again_and_saves_avoid_it")

	# 第二天再打赢，不再给武学点，当天照样不再出来
	var mp_next := gs.martial_points
	main_node.request_encounter_battle("houshan_tiger", true)
	bm.set_simulation_frozen(true)
	for d in bm.dummies:
		d.min_hp = 0
		d.apply_damage(99999, true, bm.hero.position)
	var won := bm._check_battle_end() and bm.phase == BattleManager.Phase.VICTORY
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	await tree.physics_frame
	check.call(won and gs.martial_points == mp_next and not (beasts.get_node("Beasts_houshan_tiger") as Node3D).visible, "second_day_win_pays_nothing", "%s +%d %s" % [won, gs.martial_points - mp_next, gs.daily_usage if "daily_usage" in gs else ""])

	# 输了不算打过
	main_node.request_encounter_battle("houshan_wolves", true)
	bm.set_simulation_frozen(true)
	bm.hero.hp = 0
	bm.hero.is_alive = false
	check.call(bm._check_battle_end() and bm.phase == BattleManager.Phase.DEFEAT, "can_lose_to_wolves")
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	check.call((beasts.get_node("Beasts_houshan_wolves") as Node3D).visible, "wolves_stay_after_defeat")

	if fails.is_empty():
		print("[WILD_BEASTS_VERIFY_PASS] All %d wild beast checks passed!" % passed[0])
	else:
		print("[WILD_BEASTS_VERIFY_FAIL] %d failed: %s" % [fails.size(), fails])
	tree.quit(0 if fails.is_empty() else 1)


## 每只：精灵格子按野兽的尺寸来、像素密度不变、脚踩在格子上、有头像、名字对
static func _check_units(check: Callable, bm: BattleManager, eid: String) -> void:
	var bad: Array[String] = []
	var cells := {}
	for d in bm.dummies:
		cells[d.grid_cell] = true
		for sheet in ["walk", "combat"]:
			d.set_sheet(sheet)
			var tex := d.sprite_mat.get_shader_parameter("albedo_tex") as Texture2D
			var q := (d.sprite_mesh.mesh as QuadMesh).size
			if tex == null or not q.is_equal_approx(Vector2(tex.get_size()) / 4.0 * BattleUnit.PIXEL_SIZE) or not is_equal_approx(d.sprite_mesh.position.y - q.y * 0.5, -3.0 * BattleUnit.PIXEL_SIZE):
				bad.append("%s %s" % [d.unit_id, sheet])
			var img := tex.get_image()
			var cw := img.get_width() / 4
			var ch := img.get_height() / 4
			for i in range(16):
				var used := img.get_region(Rect2i(i % 4 * cw, i / 4 * ch, cw, ch)).get_used_rect()
				if used.end.y != ch - 3:
					bad.append("%s %s cell %d foot %d" % [d.unit_id, sheet, i, used.end.y])
		d.set_sheet("walk")
		if d.get_portrait_texture() == null or not d.is_beast:
			bad.append(d.unit_id + " portrait")
	check.call(bad.is_empty() and cells.size() == bm.dummies.size() and not cells.has(bm.hero.grid_cell), eid + "_sprites", str(bad.slice(0, 4)))


## 每只轮流行动几回合：都打得到主角，谁也不叠在谁身上
static func _check_turns(check: Callable, bm: BattleManager, eid: String) -> void:
	bm.set_combat_rng_override(1.0)
	var hit := {}
	var used := {}
	var overlap := false
	for _round in range(6):
		for d in bm.dummies:
			bm.hero.hp = bm.hero.max_hp
			var res: Dictionary = await bm._execute_bandit_turn(d, true)
			if int(res["damage"]) > 0:
				hit[d.unit_id] = true
			used[str(res["plan"]["skill_id"])] = true
			var seen := {bm.hero.grid_cell: true}
			for u in bm.dummies:
				overlap = overlap or seen.has(u.grid_cell)
				seen[u.grid_cell] = true
	bm.clear_combat_rng_hooks()
	var idle := bm.dummies.filter(func(u: BattleUnit) -> bool: return not hit.has(u.unit_id)).map(func(u: BattleUnit) -> String: return u.unit_id)
	used.erase("")
	var skills := {}
	for d in bm.dummies:
		for s in d.enemy_skill_ids:
			skills[s] = true
	check.call(not overlap and idle.size() <= maxi(0, bm.dummies.size() - 4), eid + "_everyone_fights", "idle=%s" % str(idle))
	check.call(used.size() == skills.size(), eid + "_uses_every_move", "%s / %s" % [used.keys(), skills.keys()])
