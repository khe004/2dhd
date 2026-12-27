class_name EquipmentVerify
extends RefCounted

## 装备占位门禁（任务 #96）：剑法要佩剑、没剑时普攻换拳、换装和存档、旧存档补木剑


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var bm: BattleManager = main_node.get("battle_manager")
	var pages: MenuPages = main_node.get("menu_pages")
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[EQUIPMENT_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[EQUIPMENT_FAIL] %s %s" % [label, detail])

	# 1. 五种出身的兵器格：只放得下兵器，其余东西都在背包里不丢
	for oid: String in gs.origin_order:
		gs.reset_to_new_game(false)
		gs.apply_origin(oid)
		var od: CharacterOriginData = gs.origins_by_id[oid]
		var worn := str(gs.equipment_slots["weapon"])
		check.call((worn == "" or GameStateStore.gear_slot_of(worn) == "weapon") and Array(od.starting_items).all(func(it: String) -> bool: return gs.inventory_items.has(it)), "origin_%s" % oid, worn)
		check.call(gs.has_sword_equipped() == (worn == "良品长剑"), "only_swords_count_%s" % oid)

	# 2. 拿木剑：没有剑就佩上；已有好剑不换下；改出身不丢；新开一局不带过去
	gs.reset_to_new_game(false)
	gs.receive_practice_sword()
	check.call(gs.equipment_slots["weapon"] == "良品长剑" and gs.inventory_items.has("练功木剑"), "better_sword_stays_on")
	gs.reset_to_new_game(false)
	check.call(not gs.inventory_items.has("练功木剑"), "new_game_has_no_leftover_sword")
	var no_sword: String = gs.origin_order.filter(func(o: String) -> bool: return not Array((gs.origins_by_id[o] as CharacterOriginData).starting_items).has("良品长剑"))[-1]
	gs.apply_origin(no_sword)
	gs.receive_practice_sword()
	check.call(gs.equipment_slots["weapon"] == "练功木剑", "first_sword_goes_on")
	gs.apply_origin(gs.origin_order[1])
	check.call(gs.has_sword_equipped() and gs.inventory_items.has("练功木剑"), "sword_kept_when_origin_changes", str(gs.equipment_slots["weapon"]))

	gs.apply_origin("wulin_heir")
	check.call(gs.equipment_slots["weapon"] == "良品长剑" and gs.inventory_items.has("练功木剑"), "heir_sword_not_replaced_by_wood", str(gs.equipment_slots["weapon"]))
	gs.apply_origin("border_orphan")
	check.call(gs.equip_item("weapon", "粗铁朴刀") and not gs.has_sword_equipped() and gs.equip_item("weapon", "练功木剑") and gs.inventory_items.count("粗铁朴刀") == 1 and gs.inventory_items.count("练功木剑") == 1, "swap_two_weapons")
	check.call(not gs.equip_item("weapon", "良品长剑") and gs.equipment_slots["weapon"] == "练功木剑", "cannot_wear_what_you_do_not_own")

	# 3. 换装：放错格子不行，卸下和换下的都回背包
	check.call(not gs.equip_item("robe", "练功木剑") and not gs.equip_item("weapon", "行军干粮"), "wrong_slot_refused")
	var robe := str(gs.equipment_slots["robe"])
	gs.equip_item("robe", "")
	check.call(gs.equipment_slots["robe"] == "" and gs.inventory_items.has(robe), "taken_off_goes_to_bag", robe)
	gs.equip_item("robe", robe)
	check.call(gs.inventory_items.count(robe) == 1, "no_duplicates_after_swap")

	# 4. 战斗：没佩剑，剑招都用不了；普攻换成拳；轻功和运功照旧
	ms.reset_to_showcase_state(false)
	gs.equip_item("weapon", "")
	ms.learned_skill_ranks.erase("wudang_fist")
	ms.equip_skill("basic_thrust")
	_enter(main_node, bm)
	check.call(bm.skills[0]["id"] == "bare_fist" and not bm.is_sword_missing(0), "bare_fist_replaces_sword_attack")
	for i in [1, 2, 3]:
		check.call(bm.is_sword_missing(i) and not bm.select_skill(i) and not bool(bm.execute_hero_skill(i, Vector2i(8, 5), Vector2i(1, 0), true)["executed"]) and bm.hud.skill_slots[i].hint_text == "缺剑", "sword_slot_%d_blocked" % (i + 1), bm.hud.skill_slots[i].hint_text)
	bm._on_hud_skill_hovered(1)
	check.call(_text(bm.hud.skill_panel).contains("没佩剑"), "hover_says_why")
	bm._on_hud_skill_hovered(-1)
	check.call(not bm.is_sword_missing(4) and not bm.is_sword_missing(5) and bm.hud.skill_slots[4].is_usable(), "qinggong_and_channel_still_work")
	for inst: bool in [true, false]:
		var foe := bm.dummies[0]
		bm.hero.set_grid_cell(Vector2i(7, 5), true)
		foe.set_grid_cell(Vector2i(8, 5), true)
		foe.max_hp = 99999
		foe.hp = 99999
		bm._begin_hero_turn()
		bm.set_combat_rng_override(0.99)
		var res := bm.execute_hero_skill(0, Vector2i(8, 5), Vector2i(1, 0), inst)
		var since := Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - since < 10000:
			await tree.process_frame
		check.call(bool(res["executed"]) and foe.hp < 99999, "bare_fist_hits_%s" % ("instant" if inst else "animated"), str(99999 - foe.hp))
	# 自动出招也不会去用缺剑的招
	bm._begin_hero_turn()
	bm.skill_cooldowns.fill(0)
	bm.hero.qi_buff_turns = 3
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	bm.dummies[0].set_grid_cell(Vector2i(8, 5), true)
	var hp0 := bm.dummies.reduce(func(s: int, u: BattleUnit) -> int: return s + u.hp, 0) as int
	for i in range(3): # 先走位再出招，最多三步
		if bm.phase == BattleManager.Phase.PLAYER_TURN:
			bm._run_auto_ai_step(true)
	check.call((bm.dummies.reduce(func(s: int, u: BattleUnit) -> int: return s + u.hp, 0) as int) < hp0, "auto_mode_punches")
	check.call([1, 2, 3].all(func(i: int) -> bool: return bm.skill_cooldowns[i] == 0), "auto_mode_skips_sword_moves")
	_leave(main_node, bm)
	ms.learn_skill("wudang_fist")
	ms.equip_skill("basic_thrust")
	_enter(main_node, bm)
	check.call(bm.skills[0]["id"] == "wudang_fist", "known_fist_art_preferred")
	_leave(main_node, bm)
	check.call(ms.equipped_in_slot(0) == "basic_thrust", "loadout_itself_untouched")
	gs.equip_item("weapon", "练功木剑")
	_enter(main_node, bm)
	check.call(bm.skills[0]["id"] == "basic_thrust" and range(6).all(func(i: int) -> bool: return not bm.is_sword_missing(i)) and bm.select_skill(1), "sword_brings_everything_back")
	_leave(main_node, bm)

	# 5. 界面：人物页能卸能佩，武学页写缺剑；常用搭配连兵器一起换
	pages.open("character")
	var ch := pages.character_page
	ch.select("练功木剑")
	await _settle(tree)
	check.call(ch.gear_btn != null and ch.gear_btn.text == "卸下", "worn_item_offers_take_off")
	ch.gear_btn.pressed.emit()
	await _settle(tree)
	check.call(not gs.has_sword_equipped() and ch.gear_btn.text == "佩戴" and ch.bag_items.has("练功木剑"), "take_off_from_page")
	ch.gear_btn.pressed.emit()
	await _settle(tree)
	check.call(gs.has_sword_equipped(), "put_on_from_page")
	ch.select("行军干粮")
	await _settle(tree)
	check.call(ch.gear_btn == null, "food_has_no_wear_button")
	pages.close()
	pages.open("martial")
	var mp := pages.martial_page
	mp.set_tab(1)
	mp.save_preset(0)
	gs.equip_item("weapon", "")
	mp.pick_skill("basic_thrust")
	await _settle(tree)
	check.call(_text(mp.stage).contains("缺剑") and _text(mp.stage).contains("去人物页佩剑"), "martial_page_says_sword_missing")
	mp.apply_preset(0)
	await _settle(tree)
	check.call(gs.equipment_slots["weapon"] == "练功木剑" and not _text(mp.stage).contains("缺剑"), "preset_restores_weapon")
	pages.close()

	# 6. 存档：佩着什么读回来还是什么；旧存档兵器格里的药镰回背包，会剑法的补木剑；只补一次
	gs.equip_item("weapon", "")
	var slot := gs.export_save_slot("slot_1", ms)
	gs.import_save_slot(slot, ms)
	check.call(gs.equipment_slots["weapon"] == "" and gs.inventory_items.has("练功木剑"), "bare_hands_survive_save")
	gs.inventory_items.erase("练功木剑")
	gs.inventory_items.erase("良品长剑")
	gs.equipment_slots["weapon"] = "采药镰"
	slot = gs.export_save_slot("slot_1", ms)
	gs.import_save_slot(slot, ms)
	check.call(gs.equipment_slots["weapon"] == "练功木剑" and gs.inventory_items.has("采药镰"), "old_save_gets_practice_sword", str(gs.inventory_items))
	# 存档里没有武学数据，就不拿内存里会的剑法当依据去补剑
	var full := gs.export_save_slot("slot_1", ms)
	var bare := gs.export_save_slot("slot_1", ms)
	bare.martial_meridian = {}
	bare.equipment_slots["weapon"] = ""
	bare.character_data["inventory_items"] = []
	gs.import_save_slot(bare, ms)
	check.call(ms.knows_sword_art() and gs.equipment_slots["weapon"] == "" and not gs.inventory_items.has("练功木剑"), "no_gift_without_arts_in_save")
	gs.import_save_slot(full, ms)
	# 走一遍真的存档文件：再读一次不会又补，卸下的还是卸下的
	gs.equip_item("weapon", "")
	var path := "user://equipment_verify.json"
	gs.save_to_json(path, ms)
	for i in range(2):
		gs.load_from_json(path, ms)
	check.call(gs.equipment_slots["weapon"] == "" and gs.inventory_items.count("练功木剑") == 1, "second_load_adds_nothing", str(gs.inventory_items))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	ms.reset_to_starter_state(false)
	gs.inventory_items.erase("练功木剑")
	gs.equipment_slots["weapon"] = "采药镰"
	slot = gs.export_save_slot("slot_1", ms)
	gs.import_save_slot(slot, ms)
	check.call(gs.equipment_slots["weapon"] == "" and not gs.inventory_items.has("练功木剑"), "no_sword_without_sword_art")

	if failures.is_empty():
		print("[EQUIPMENT_VERIFY_PASS] All %d equipment checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[EQUIPMENT_VERIFY_FAIL] %s" % ", ".join(failures))
		tree.quit(1)


static func _enter(main_node: Node, bm: BattleManager) -> void:
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm._begin_hero_turn()


static func _leave(main_node: Node, bm: BattleManager) -> void:
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)


static func _settle(tree: SceneTree) -> void:
	for i in range(3):
		await tree.process_frame


static func _text(n: Node) -> String:
	var out := ""
	for c in n.find_children("*", "Label", true, false):
		out += (c as Label).text + "\n"
	return out


## 实机截图：人物页、武学页、战斗，都是没佩剑的样子
static func capture(main_node: Node, dir: String) -> void:
	var tree := main_node.get_tree()
	var gs: GameStateStore = main_node.get("game_state")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var bm: BattleManager = main_node.get("battle_manager")
	var pages: MenuPages = main_node.get("menu_pages")
	ms.reset_to_showcase_state(false)
	ms.equip_skill("basic_thrust")
	gs.receive_practice_sword()
	gs.equip_item("weapon", "")
	pages.open("character")
	pages.character_page.select("练功木剑")
	await _shot(tree, dir + "/equipment-character.png")
	pages.close()
	pages.open("martial")
	pages.martial_page.set_tab(1)
	pages.martial_page.pick_skill("dragon_pierce")
	await _shot(tree, dir + "/equipment-martial.png")
	pages.close()
	_enter(main_node, bm)
	await _shot(tree, dir + "/equipment-battle.png")
	tree.quit(0)


static func _shot(tree: SceneTree, path: String) -> void:
	await tree.create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)
