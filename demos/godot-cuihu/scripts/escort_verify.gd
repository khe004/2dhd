class_name EscortVerify
extends RefCounted
## --verify-escort：赵镖头和镖车的下落（看板 #125）。救下的隔天回洛阳，拖太久的按没赶上收场，旧存档直接接上
## 截图：--capture-escort=<png>,<packing|gone|late|toll|bureau|bureau_late>

const Q := DialogueQuestManager.QuestStatus
const ENC := EscortFate.ENCOUNTER
const BOUNTY := EscortFate.QUEST
const T01 := "T01_watertown_proto"

static var _main: Node
static var _dq: DialogueQuestManager
static var _router: WorldRouter
static var _gs: GameStateStore
static var _nv: NewbieVillage
static var _cut: CutscenePlayer
static var _at_once := ""


static func _bind(main_node: Node) -> void:
	_main = main_node
	NewbieVerify._bind(main_node)
	_dq = main_node.get("dialogue_quest_manager")
	_router = main_node.get("world_router")
	_gs = main_node.get("game_state")
	_nv = main_node.get("newbie_village")
	_cut = main_node.get("cutscene_player")


## 教学做完、离开翠湖那天起过了 days 天。bounty 是悬赏的状态，opened 是官道打通没有
static func _start(days: int, bounty: int, opened: bool) -> void:
	_router.travel_to(T01, "default", true)
	NewbieVerify._fresh(_gs, _main.get("martial_meridian_system"))
	_router.cleared_encounters.clear()
	_dq.quest_states[NewbieVillage.QUEST_ID]["status"] = Q.COMPLETED
	_gs.set_flag(NewbieVillage.FLAG_DONE_DAY, _nv._today())
	_dq.quest_states[BOUNTY]["status"] = bounty
	if bounty >= Q.READY_TURNIN:
		_dq.quest_states[BOUNTY]["step_index"] = 2
	if opened:
		_router.mark_encounter_cleared(ENC)
	if days > 0:
		_gs.advance_day(days)
	_nv.sync_world()


static func _go(region: String, spawn: String) -> void:
	_router.travel_to(region, spawn, true)
	if region == EscortFate.ROAD: # 切图当帧就得是对的，不然墨幕拉开会看见车突然换样
		_at_once = (_router.active_region_script_ref as RegionHeifengRoad).wagon
	await NewbieVerify._settle(_main.get_tree())


## [赵镖头在不在、镖车什么样]
static func _road() -> Array:
	await _go(EscortFate.ROAD, "from_east")
	var road := _router.active_region_script_ref as RegionHeifengRoad
	if road.wagon != _at_once:
		return ["切图后又换了样"]
	for k: String in road._wagon_parts: # 看得见的才挡路
		for c: CollisionShape3D in road._wagon_parts[k]["cols"]:
			if c.disabled == (k == road.wagon):
				return ["碰撞没跟着换"]
	return [_dq.is_npc_spawned(EscortFate.NPC), road.wagon]


static func _bureau() -> String:
	await _go(EscortFate.CITY, "from_east_road")
	return _dq.resolve_dialogue_id_for_npc(EscortFate.NPC) if _dq.is_npc_spawned(EscortFate.NPC) else ""


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			passed[0] += 1
			print("[ESCORT_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[ESCORT_FAIL] %s %s" % [label, detail])
	_bind(main_node)
	var sv: SaveManager = main_node.get("save_manager")
	var player: PlayerController = main_node.get("player")
	var bm: BattleManager = main_node.get("battle_manager")
	var hint := func() -> String: return str((_dq.quests_by_id[BOUNTY]["steps"] as Array)[2]["text"])

	# ---------- 1. 旧存档：镖车早救下了，档里没有任何新旗标，人还停在官道上。一读进来就该是对的
	for bounty: int in [Q.COMPLETED, Q.READY_TURNIN]:
		_start(180, bounty, true)
		await _go(EscortFate.ROAD, "from_east")
		sv.save_slot("slot_2")
		_start(0, Q.NOT_STARTED, false)
		sv.load_slot("slot_2", true)
		await NewbieVerify._settle(tree)
		var road := _router.active_region_script_ref as RegionHeifengRoad
		var state := road.wagon
		var at := _router.current_region_id
		var standing := _dq.is_npc_spawned(EscortFate.NPC)
		var solid := (road._wagon_parts["wreck"]["cols"] as Array).filter(func(c: CollisionShape3D) -> bool: return not c.disabled).size()
		var said: String = await _bureau()
		check.call(at == EscortFate.ROAD and not standing and state == "gone" and solid == 0 and said == ("dlg_zhao_home_done" if bounty == Q.COMPLETED else "dlg_zhao_home_turnin"), "old_save_brings_him_home_%d" % bounty, "%s %s" % [state, said])
	check.call(hint.call().contains("洛阳"), "quest_points_to_the_bureau", hint.call())
	var bureau_node: Node3D = NewbieVerify._entry(EscortFate.NPC)["node"]
	var floor_y := RegionLuoyangCity.sample_walkable_height(Vector2(bureau_node.position.x, bureau_node.position.z))
	check.call(absf(floor_y - bureau_node.position.y) < 0.05, "stands_on_the_street", "%.2f / %.2f" % [bureau_node.position.y, floor_y])
	player.set_pose(bureau_node.position + Vector3(0.0, 0.0, 1.1), 3, 0)
	await tree.physics_frame
	_dq.try_interact_nearby(true)
	await tree.process_frame
	check.call(_dq.active_dialogue_id == "dlg_zhao_home_turnin" and _dq.select_choice(0) and _dq.get_quest_status(BOUNTY) == Q.COMPLETED, "turn_in_at_the_bureau")
	_dq.close_dialogue()
	var city := _router.active_region_node as RegionLuoyangCity
	check.call(city.points.road_open and not city.points._text("notice_board").contains("雷彪") and city.points._text("escort_bureau").contains("总算通了") and range(6).all(func(_i: int) -> bool: return _night_rumor(city.points).find("黑风官道") < 0), "city_talk_follows")
	check.call(not RegionLuoyangNorthStreet.PEOPLE.any(func(f: Array) -> bool: return f[0] == "npc_zhao"), "only_one_of_him")

	# ---------- 2. 刚救下：人还在修车；离开官道再回来，或者过一夜，就上路了
	for how: String in ["leave", "sleep"]:
		_start(3, Q.ACTIVE, false)
		var before: Array = await _road()
		_dq.on_encounter_victory(ENC)
		_nv.on_encounter_finished(ENC, true)
		await NewbieVerify._settle(tree)
		var just := [_dq.is_npc_spawned(EscortFate.NPC), (_router.active_region_script_ref as RegionHeifengRoad).wagon, _dq.resolve_dialogue_id_for_npc(EscortFate.NPC)]
		if how == "sleep":
			_gs.advance_day(1)
			await NewbieVerify._settle(tree)
		else:
			await _go(T01, "default")
			await _go(EscortFate.ROAD, "from_east")
		var after := [_dq.is_npc_spawned(EscortFate.NPC), (_router.active_region_script_ref as RegionHeifengRoad).wagon]
		var said: String = await _bureau()
		check.call(before == [true, "wreck"] and just == [true, "wreck", "dlg_zhao_victory"] and after == [false, "gone"] and said == "dlg_zhao_home_turnin", "packs_up_then_" + how, "%s %s %s %s" % [before, just, after, said])

	# ---------- 3. 一直没去救：先捎口信，再过一个月才算没赶上；教学没做完不算日子
	_start(0, Q.ACTIVE, false)
	var seen: Array[String] = []
	for days: int in [29, 1, 29, 1]:
		_gs.advance_day(days)
		await NewbieVerify._settle(tree)
		seen.append("%s%s" % [_nv.escort.phase(), "!" if bool(_gs.get_flag(EscortFate.FLAG_WARNED, false)) else ""])
	check.call(",".join(seen) == "waiting,waiting!,waiting!,late!", "warned_a_month_ahead", str(seen))
	var late_road: Array = await _road()
	var toll: Array = (_cut.groups.get("heifeng_toll", {}) as Dictionary).keys()
	check.call(late_road == [false, "remains"] and toll.size() == 3 and not _cut.groups.has("heifeng_robbery"), "bandits_hold_an_empty_road", "%s %s" % [late_road, toll])
	check.call(_dq.get_quest_status(BOUNTY) == Q.ACTIVE and hint.call().contains("洛阳") and str(_dq.quests_by_id[BOUNTY]["summary"]) == EscortFate.SUMMARY_MISSED, "bounty_stays_open", hint.call())
	NewbieVerify._enter(BattleManager.ENCOUNTER_BANDITS)
	check.call(bm.allies.is_empty() and bm.dummies.size() == 3, "he_is_not_in_the_fight")
	NewbieVerify._leave()
	await NewbieVerify._settle(tree)
	for won: bool in [false, true]: # 走进去开演，输一回，再赢一回
		_cut.auto_trigger = true
		player.set_pose(Vector3(4.6, 0.65, 1.7), 1, 0)
		var opened := _cut.check_triggers() and _cut.scene_id == "heifeng_toll"
		CutsceneVerify._run_to(_cut, "choice")
		_cut.choose(1) # 先退开：手脚松开，人站在圈外
		CutsceneVerify._play_through(_cut)
		opened = opened and not player.controls_locked and not _cut.check_triggers()
		if won:
			_dq.on_encounter_victory(ENC)
		_nv.on_encounter_finished(ENC, won)
		_cut.on_encounter_finished(ENC, won)
		var next := _cut.scene_id
		var playing := _cut.is_playing
		_cut.skip()
		_cut.auto_trigger = false
		await NewbieVerify._settle(tree)
		check.call(opened and playing and next == ("heifeng_toll_won" if won else "heifeng_toll_lost") and not _cut.is_playing, "toll_scene_%s" % ("won" if won else "lost"), next)
	check.call(_dq.get_quest_status(BOUNTY) == Q.READY_TURNIN and _cut.groups.is_empty() and not _dq.is_npc_spawned(EscortFate.NPC) and (_router.active_region_script_ref as RegionHeifengRoad).wagon == "remains", "road_opens_without_him")
	sv.save_slot("slot_2")
	_start(0, Q.NOT_STARTED, false)
	check.call(not hint.call().contains("洛阳") and str(_dq.quests_by_id[BOUNTY]["summary"]) != EscortFate.SUMMARY_MISSED, "new_game_puts_the_words_back", hint.call())
	sv.load_slot("slot_2", true)
	await NewbieVerify._settle(tree)
	var talk: Array[String] = [await _bureau()]
	_dq.open_dialogue_for_npc(EscortFate.NPC)
	_dq.select_choice(0)
	_dq.close_dialogue()
	talk.append(_dq.resolve_dialogue_id_for_npc(EscortFate.NPC))
	check.call(",".join(talk) == "dlg_zhao_late_turnin,dlg_zhao_late_done" and _dq.get_quest_status(BOUNTY) == Q.COMPLETED, "late_bounty_pays", str(talk))

	# 没接悬赏就错过了：镖局和武馆都能接，接了照样能做
	for who: String in [EscortFate.NPC, NewbieVillage.NPC_ZHOU_LUOYANG]:
		_start(EscortFate.LIMIT_DAYS, Q.NOT_STARTED, false)
		await _go(EscortFate.CITY if who == EscortFate.NPC else "C01_ly_wuguan_yard", "from_east_road" if who == EscortFate.NPC else "from_city")
		var id := _dq.resolve_dialogue_id_for_npc(who)
		_dq.open_dialogue_for_npc(who)
		var acts: Array = _dq.active_dialogue_choices.map(func(c: Dictionary) -> String: return str(c.get("action", "")))
		_dq.select_choice(acts.find("ensure_quest:" + BOUNTY))
		_dq.close_dialogue()
		check.call(id == ("dlg_zhao_late" if who == EscortFate.NPC else "dlg_ly_zhou_late") and _dq.get_quest_status(BOUNTY) == Q.ACTIVE, "late_bounty_from_" + who, id)

	# 教学还没做完，日子过得再久也不算；做完那天才开始数
	_start(0, Q.NOT_STARTED, false)
	_dq.quest_states[NewbieVillage.QUEST_ID]["status"] = Q.ACTIVE
	_gs.global_flags.erase(NewbieVillage.FLAG_DONE_DAY)
	_gs.advance_day(200)
	_nv.sync_world()
	var during := _nv.escort.phase()
	_dq.quest_states[NewbieVillage.QUEST_ID]["status"] = Q.COMPLETED # 也是改版前做完教学、没记日子的旧档
	await NewbieVerify._settle(tree)
	check.call(during == "waiting" and _nv.escort.phase() == "waiting" and _nv._days_since_trouble() == 0, "tutorial_does_not_count")

	# 没做过教学的旧档：没赶上，周铁拳还在茶楼，也能接；没接就直接打赢，照样去洛阳交
	_start(EscortFate.LIMIT_DAYS, Q.NOT_STARTED, false)
	_dq.quest_states[NewbieVillage.QUEST_ID]["status"] = Q.NOT_STARTED
	_gs.global_flags.erase(NewbieVillage.FLAG_DONE_DAY)
	_router.visited_regions = {T01: true}
	_nv.sync_world()
	sv.save_slot("slot_2")
	_dq._toast_queue.clear()
	sv.load_slot("slot_2", true)
	await NewbieVerify._settle(tree)
	check.call(_dq.is_npc_spawned(NewbieVillage.NPC_ZHOU) and _dq.resolve_dialogue_id_for_npc(NewbieVillage.NPC_ZHOU) == "dlg_zhou_late", "zhou_knows_without_tutorial")
	check.call(_dq.toast_lbl.text.contains("已读取") and _dq._toast_queue.any(func(t: String) -> bool: return t.contains("镖车没保住")), "news_waits_for_its_turn", str(_dq._toast_queue))
	_dq.on_encounter_victory(ENC)
	_nv.on_encounter_finished(ENC, true)
	check.call(_dq.get_quest_status(BOUNTY) == Q.READY_TURNIN and not _gs.has_flag(EscortFate.FLAG_PACKING), "late_win_without_the_bounty")

	# 到期那天没等到空闲帧就打完了，也算没赶上
	_start(EscortFate.LIMIT_DAYS - 1, Q.ACTIVE, false)
	_gs.advance_day(1)
	_dq.on_encounter_victory(ENC)
	_nv.on_encounter_finished(ENC, true)
	check.call(_nv.escort.missed() and not _gs.has_flag(EscortFate.FLAG_PACKING), "expires_in_the_middle_of_a_fight")

	# 悬赏已经交了，档里却没记打赢过：不再摆劫镖的人
	_start(180, Q.COMPLETED, false)
	var odd: Array = await _road()
	check.call(odd == [false, "gone"] and _cut.groups.is_empty(), "no_robbery_after_the_bounty", str(odd))

	# 官道早打通了，档里却没有这桩悬赏：照样能领，不会再喊救命
	_start(180, Q.NOT_STARTED, true)
	var bare: String = await _bureau()
	_dq.open_dialogue_for_npc(EscortFate.NPC)
	_dq.select_choice(0)
	_dq.close_dialogue()
	check.call(bare == "dlg_zhao_home_turnin" and _dq.get_quest_status(BOUNTY) == Q.COMPLETED, "cleared_road_without_the_bounty", bare)

	# 同一场仗重开：错过以后帮手要撤下
	_start(3, Q.ACTIVE, false)
	NewbieVerify._enter(BattleManager.ENCOUNTER_BANDITS)
	var with_him := bm.allies.size()
	_gs.set_flag(EscortFate.FLAG_MISSED, true)
	bm.restart_battle(true)
	var without := bm.allies.size()
	NewbieVerify._leave()
	check.call(with_him == 1 and without == 0, "ally_leaves_on_a_rematch", "%d %d" % [with_him, without])

	# 没赶上那场，从演出里选动手，真进战斗、真打赢、真退出来
	_start(EscortFate.LIMIT_DAYS, Q.ACTIVE, false)
	await _road()
	_cut.play("heifeng_toll", "west")
	CutsceneVerify._run_to(_cut, "choice")
	_cut.choose(0)
	CutsceneVerify._run_to(_cut, "battle")
	for i in range(600): # 开战的转场走真实时间
		if bool(main_node.get("in_battle_mode")) and not bool(main_node.call("is_battle_transition_locked")):
			break
		await tree.process_frame
	bm.set_simulation_frozen(true)
	var fighting := bool(main_node.get("in_battle_mode")) and bm.allies.is_empty()
	for d in bm.dummies:
		d.apply_damage(99999, true, bm.hero.position)
	bm._check_battle_end()
	_cut.auto_trigger = true
	main_node.call("_exit_battle_immediate")
	_cut.auto_trigger = false
	var after_fight := _cut.scene_id
	CutsceneVerify._play_through(_cut)
	await NewbieVerify._settle(tree)
	check.call(fighting and after_fight == "heifeng_toll_won" and not player.controls_locked and _dq.get_quest_status(BOUNTY) == Q.READY_TURNIN and (_router.active_region_script_ref as RegionHeifengRoad).wagon == "remains", "late_fight_from_the_scene", after_fight)

	# 修车那天存档再读，他还在修车；过一夜才走
	_start(3, Q.ACTIVE, false)
	await _go(EscortFate.ROAD, "from_east")
	_dq.on_encounter_victory(ENC)
	_dq.complete_quest(BOUNTY, false)
	_nv.on_encounter_finished(ENC, true)
	sv.save_slot("slot_2")
	_start(0, Q.NOT_STARTED, false)
	sv.load_slot("slot_2", true)
	await NewbieVerify._settle(tree)
	var mending := [_nv.escort.phase(), _dq.resolve_dialogue_id_for_npc(EscortFate.NPC)]
	_gs.advance_day(1)
	await NewbieVerify._settle(tree)
	check.call(mending == ["packing", "dlg_zhao_done"] and not _dq.is_npc_spawned(EscortFate.NPC), "packing_survives_a_save", str(mending))

	# ---------- 4. 翠湖的人也往前过日子
	var folk := func() -> Array: return ["npc_cv_liusao", "npc_cv_qin", "npc_cv_cook"].map(func(n: String) -> String: return _dq.resolve_dialogue_id_for_npc(n))
	_start(3, Q.ACTIVE, false)
	_dq.on_encounter_victory(ENC)
	_dq.complete_quest(BOUNTY, false)
	_nv.on_encounter_finished(ENC, true)
	_nv.sync_world()
	var fresh: Array = folk.call()
	var zhou_here := _dq.is_npc_spawned(NewbieVillage.NPC_ZHOU)
	_gs.advance_day(NewbieVillage.ZHOU_LEAVES_DAYS)
	await NewbieVerify._settle(tree)
	var old: Array = folk.call()
	check.call(fresh == ["dlg_cv_liusao_open", "dlg_cv_qin_open", "dlg_cv_cook_open"] and old == ["dlg_cv_liusao_later", "dlg_cv_qin_later", "dlg_cv_cook_later"], "village_talk_moves_on", str(old))
	check.call(zhou_here and not _dq.is_npc_spawned(NewbieVillage.NPC_ZHOU), "zhou_goes_home_too")

	if fails.is_empty():
		print("[ESCORT_VERIFY_PASS] All %d escort checks passed!" % passed[0])
	else:
		print("[ESCORT_VERIFY_FAIL] %d failed: %s" % [fails.size(), ", ".join(fails)])
	tree.quit(0 if fails.is_empty() else 1)


static func _night_rumor(points: LuoyangPoints) -> String:
	points.night = true
	return points._text("dark_market_gate")


static func capture(main_node: Node, out_path: String, view: String) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	_bind(main_node)
	_cut.auto_trigger = false
	var late := view in ["late", "toll", "bureau_late"]
	_start(EscortFate.LIMIT_DAYS if late else 180, Q.ACTIVE if late else Q.COMPLETED, not late)
	var player: PlayerController = main_node.get("player")
	if view.begins_with("bureau"):
		await _go(EscortFate.CITY, "from_east_road")
		player.set_pose(Vector3(-8.9, 4.0, -27.3), 1, 0)
		_dq.open_dialogue_for_npc(EscortFate.NPC)
		_dq.speech.complete_text()
	else:
		await _go(EscortFate.ROAD, "from_west")
		if view == "packing":
			_gs.set_flag(EscortFate.FLAG_PACKING, _nv._today())
			_nv.sync_world()
		player.set_pose(Vector3(-7.4, 0.65, 2.3), 2, 0)
		if view == "toll":
			_cut.play("heifeng_toll", "east")
			for i in range(1200):
				if _cut._waiting == "choice":
					break
				if i % 90 == 89:
					_cut.advance()
				await tree.process_frame
	main_node.call("_on_preset_selected", 0)
	if view != "toll":
		main_node.call("_snap_camera_to_preset", 0)
	for i in range(40):
		await tree.process_frame
	await RenderingServer.frame_post_draw
	main_node.get_viewport().get_texture().get_image().save_png(out_path)
	print("[CAPTURE_OK] " + out_path)
	tree.quit()
