class_name SkillDemo
extends RefCounted

## 出招录像：--demo-skill=<招式 id>[,心法 id][,遭遇 id][,季节]
## 录对手的招写 foe:<敌人招式 id>,,<遭遇 id>，由第一个对手出招；按顺序出招的对手写 foe:all 连着录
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
	if arg.size() > 3: # 第四项是季节，例如 winter；切季前还飘着的叶子藏起来
		var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
		atmo.set_atmosphere_from_names(arg[3], "clear", false, true)
		for p in [atmo.spring_petals, atmo.spring_catkins, atmo.autumn_maple_leaves, atmo.snow_particles]:
			p.visible = p.emitting
	if sid.begins_with("foe:"):
		await _run_foe(bm, sid.trim_prefix("foe:"))
		tree.quit(0)
		return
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
		cells = [Vector2i(8, 5), Vector2i(9, 6), Vector2i(9, 4), Vector2i(8, 4), Vector2i(5, 3), Vector2i(5, 7)]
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


static func _run_foe(bm: BattleManager, sid: String) -> void:
	var foe := bm.dummies[0]
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	foe.set_grid_cell(Vector2i(8, 5), true) # 隔一格、只让走一步，正好停在面前
	foe.set_facing_dir(Vector2i(-1, 0))
	bm.hero.set_facing_dir(Vector2i(1, 0))
	for i in range(1, bm.dummies.size()):
		bm.dummies[i].set_grid_cell(Vector2i(11, 3 + i * 2), true)
	foe.base_move = 1
	if sid == "all":
		if not foe.scripted:
			push_error("foe:all 只给按顺序出招的对手用，例如 wudang_trial_shen")
			return
		while not foe.script_done() and bm.hero.is_alive:
			await bm.get_tree().create_timer(0.8).timeout
			await bm._execute_bandit_turn(foe, false)
			print("[SKILL_DEMO] foe %s 主角剩 %d/%d" % [bm.last_enemy_plan.get("skill_id", ""), bm.hero.hp, bm.hero.max_hp])
		await bm.get_tree().create_timer(1.6).timeout
		return
	foe.enemy_skill_ids.assign([sid])
	foe.enemy_cooldowns = {sid: 0}
	foe.qi = foe.max_qi
	if str(EnemyAI.get_skill(sid).get("shape", "")) == "SELF":
		foe.hp = int(foe.max_hp * 0.65)
	for i in range(30):
		await bm.get_tree().process_frame
	await bm._execute_bandit_turn(foe, false)
	print("[SKILL_DEMO] foe %s 实际出招 %s，伤害 %d" % [sid, bm.last_enemy_plan.get("skill_id", ""), bm.hero.max_hp - bm.hero.hp])
	for i in range(30):
		await bm.get_tree().process_frame
