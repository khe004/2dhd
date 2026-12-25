class_name SkillDemo
extends RefCounted

## 出招录像：--demo-skill=<招式 id>[,心法 id][,遭遇 id]
## godot --path <工程> --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --demo-skill=taiji_sword

static func run(main_node: Node, spec: String) -> void:
	var arg := spec.split(",")
	var sid := arg[0]
	var art := arg[1] if arg.size() > 1 and arg[1] != "" else "art_wudang_chunyang"
	var enc := arg[2] if arg.size() > 2 and arg[2] != "" else "wudang_spar_array"
	var tree := main_node.get_tree()
	var bm: BattleManager = main_node.get("battle_manager")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	ms.learn_internal_art(art)
	ms.set_primary_internal(art, false)
	bm.use_prototype_hero_stats = false
	bm.set_encounter(enc)
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99) # 不闪避、不暴击
	var slot := 5
	if BattleManager.WUDANG_SKILLS.has(sid):
		var def: Dictionary = BattleManager.WUDANG_SKILLS[sid]
		slot = int(def["index"])
		bm.set_skill_slot(def)
		ms.learn_skill(sid)
	else:
		for i in range(bm.skills.size()):
			if str(bm.skills[i]["id"]) == sid:
				slot = i
		ms.learn_skill(sid)
	var mode := str(bm.skills[slot]["target_mode"])
	bm.hero.set_grid_cell(Vector2i(7, 5) if mode in ["SELF", "CARDINAL_DIR"] else Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	var cells: Array[Vector2i] = [Vector2i(8, 5), Vector2i(6, 6), Vector2i(8, 6), Vector2i(6, 4), Vector2i(8, 4), Vector2i(6, 5)]
	if sid == "iron_palm":
		cells = [Vector2i(8, 5), Vector2i(9, 6), Vector2i(9, 4), Vector2i(10, 5), Vector2i(5, 3), Vector2i(5, 7)]
	elif mode == "GROUND_CELL":
		cells = [Vector2i(8, 5), Vector2i(10, 6), Vector2i(9, 4)]
	elif mode == "EMPTY_CELL":
		cells = [Vector2i(8, 5), Vector2i(10, 7), Vector2i(4, 3)]
	for i in range(bm.dummies.size()):
		bm.dummies[i].set_grid_cell(cells[i % cells.size()], true)
		bm.dummies[i].face_toward_cell(bm.hero.grid_cell)
	if sid == "iron_palm": # 演一下引爆绵劲
		bm.dummies[0].mianjin = 3
		bm.dummies[0].mianjin_turns = 3
	bm.hero.qi = bm.hero.max_qi
	bm._begin_hero_turn()
	bm.skill_cooldowns.fill(0)
	for i in range(40):
		await tree.process_frame
	bm.select_skill(slot)
	for i in range(20):
		await tree.process_frame
	var offset := Vector2i(1, 0)
	match mode:
		"SELF":
			offset = Vector2i.ZERO
		"EMPTY_CELL":
			offset = Vector2i(int(bm.skills[slot]["range"]), 0)
		"GROUND_CELL":
			offset = Vector2i(3, 0)
	bm.execute_hero_skill(slot, bm.hero.grid_cell + offset)
	while bm.phase == BattleManager.Phase.ANIMATING:
		await tree.process_frame
	for i in range(20):
		await tree.process_frame
	print("[SKILL_DEMO] %s 伤害合计 %d / 预估 %d，切镜 %s，%.2f 秒" % [sid, bm.last_skill_wave_damage_sum, bm.last_skill_expected_damage_sum, bm.last_skill_used_cinematic_cam, bm.last_skill_duration_sec])
	tree.quit(0)
