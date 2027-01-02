class_name BattleUIVerify
extends RefCounted

## 看板 #50 无头门禁：--verify-battle-ui
## 战斗界面各块不盖棋盘格子、互不重叠；六招颜色各不相同；用不了的招式写明原因；
## 选招时的预计伤害、消耗和规则一致；演示按钮和按键默认收起。

const BOARD_MARGIN := 2.0


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[BATTLE_UI_OK] %s %s" % [label, detail])
		else:
			print("[BATTLE_UI_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)

	var bm: BattleManager = main_node.get("battle_manager")
	var hud := bm.hud
	_setup_scene(main_node)
	await tree.process_frame
	await tree.process_frame

	# ---------- 1. 演示控件收起，按键不响应
	check.call(not hud.demo_root.visible and not hud.demo_controls, "demo_row_hidden_by_default")
	var enc := bm.current_encounter
	var style := bm.hero_qi_style
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var season := atmo.get_season_name()
	for k: Key in [KEY_V, KEY_N, KEY_F, KEY_C, KEY_T, KEY_L]:
		SaveVerify._press(main_node, k)
	check.call(bm.current_encounter == enc and bm.hero_qi_style == style and atmo.get_season_name() == season and bm.dof_enabled, "demo_keys_do_nothing_in_battle")

	# ---------- 2. 顶部、底部
	check.call(hud.round_label.text == "第三回合", "round_number_in_chinese", hud.round_label.text)
	check.call(hud.turn_order_bar.entries.size() == BattleManager.TURN_ORDER_SLOTS and hud.turn_order_bar.entries.all(func(e: Dictionary) -> bool: return e["tex"] != null), "turn_order_has_portraits")
	check.call(hud.hero_hp_bar.value == bm.hero.hp and hud.hero_qi_bar.value == bm.hero.qi and hud.hero_qi_bar.max_value == bm.hero.max_qi, "hero_bars_match_unit")

	# ---------- 3. 六招：颜色、图标、用不了的原因
	var close: Array[String] = []
	for i in range(6):
		for j in range(i):
			var a := BattleSkillSlot.color_of(i)
			var b := BattleSkillSlot.color_of(j)
			var d := Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
			if d < 0.35:
				close.append("%d-%d %.2f" % [j + 1, i + 1, d])
	check.call(close.is_empty(), "six_skills_have_distinct_colors", str(close))
	var no_art := BattleManager.SKILLS.filter(func(sk: Dictionary) -> bool: return InkUI.tex("skills/" + str(sk["id"])) == null)
	check.call(no_art.is_empty(), "every_skill_has_an_icon", str(no_art))
	var s := hud.skill_slots
	check.call(s[0].hint_text == "不耗真气" and s[1].hint_text == "真气 35" and s[3].hint_text == "真气不足" and s[5].hint_text == "冷却 1 回合", "slots_show_cost_or_reason", str(s.map(func(x: BattleSkillSlot) -> String: return x.hint_text)))
	check.call(s[1].is_usable() and not s[3].is_usable() and not s[5].is_usable(), "slots_know_if_usable")
	check.call(not bm.select_skill(3) and bm.selected_skill_idx == -1, "unusable_skill_cannot_be_selected")
	hud.skill_hovered.emit(3)
	check.call(hud.skill_panel.visible and hud.skill_panel.get_text().contains("真气还差 12"), "hover_explains_why_unusable", hud.skill_panel.get_text().replace("\n", " "))
	hud.skill_hovered.emit(-1)
	check.call(not hud.skill_panel.visible, "panel_closes_when_not_hovering")

	# ---------- 4. 选招：左右竖幅、消耗、每个目标的预计伤害
	bm.hovered_cell = bm.dummies[0].grid_cell
	bm.select_skill(1)
	check.call(s[1].is_selected and hud.skill_panel.visible and hud.skill_panel.aoe_cells.size() == 3 and hud.hero_qi_bar.cost == 35, "selecting_shows_range_and_cost", hud.skill_panel.get_text().replace("\n", " "))
	var hits: Dictionary = hud.overhead_layer.hits
	var want := {}
	for u in bm.dummies:
		if bm.current_aoe_cells.has(u.grid_cell):
			want[u.unit_id] = int(bm.estimate_damage(bm.hero, u, 1, bm.hero.grid_cell)["damage"])
	var same := hits.size() == want.size() and want.keys().all(func(id: String) -> bool: return int(hits[id]["damage"]) == int(want[id]))
	check.call(want.size() == 2 and same, "every_target_shows_expected_damage", str(want))
	var et := hud.enemy_panel.get_text()
	check.call(hud.enemy_panel.visible and et.contains("雷彪") and et.contains("架招 · 2 回合"), "enemy_panel_shows_guard", et.replace("\n", " "))
	hud.skill_hovered.emit(0)
	check.call(hud.skill_panel.get_text().contains("青锋直刺") or hud.skill_panel.get_text().contains(str(BattleManager.SKILLS[0]["name"])), "hover_peeks_other_skill")
	hud.skill_hovered.emit(-1)
	check.call(hud.skill_panel.get_text().contains("游龙穿云"), "panel_returns_to_selected_skill")
	bm.cancel_skill_selection()
	check.call(not hud.skill_panel.visible and hud.overhead_layer.hits.is_empty() and hud.hero_qi_bar.cost == 0 and not s[1].is_selected, "cancel_clears_preview")

	# 减耗的心法、经脉要反映在武学栏上
	var mult_before := bm.hero.qi_cost_mult
	bm.hero.qi_cost_mult = 0.8
	bm._refresh_hud_all()
	check.call(s[1].hint_text == "真气 28" and s[3].is_usable() == (bm.hero.qi >= bm.get_effective_skill_qi_cost(3)), "slots_use_discounted_cost", s[1].hint_text)
	bm.hero.qi_cost_mult = mult_before
	bm._refresh_hud_all()

	# ---------- 5. 默认机位下不盖格子（两侧竖幅按每一招、每个敌人都量一遍）
	var bad: Array[String] = []
	for i in range(6):
		hud.set_tooltip_skill(i)
		_check_clear(main_node, bm, hud.skill_panel, "skill%d" % (i + 1), bad)
		_check_text_fits(hud.skill_panel, "skill%d" % (i + 1), bad)
	# 带红字原因的是最高的一种，每招都量冷却中和缺真气
	var qi_before := bm.hero.qi
	for i in range(6):
		var sk := BattleManager.SKILLS[i]
		for cd in [int(sk["cd"]), 0]:
			bm.hero.qi = bm.hero.max_qi if cd > 0 else 0
			bm.skill_cooldowns[i] = cd
			bm._refresh_hud_all()
			hud.set_tooltip_skill(i)
			var tag := "skill%d_%s" % [i + 1, "cooldown" if cd > 0 else "no_qi"]
			_check_clear(main_node, bm, hud.skill_panel, tag, bad)
			_check_text_fits(hud.skill_panel, tag, bad)
	bm.hero.qi = qi_before
	bm.skill_cooldowns = [0, 0, 0, 0, 0, 1]
	bm._refresh_hud_all()
	hud.set_tooltip_skill(-1)
	for eid: String in _all_enemies():
		var u := BattleUnit.new()
		bm.units_root.add_child(u)
		u.setup_bandit(_all_enemies()[eid])
		for state: Array in [[0, 0], [2, 0], [0, 3], [2, 3]]: # 架招、绵劲加扣死，两两都试
			u.guard_turns = state[0]
			Ward.setup(u, 99, 99) # 多一条护体是最高的样子
			u.mianjin = state[1]
			u.stun_turns = mini(state[1], 1)
			for id: String in Statuses.ORDER:
				Statuses.add(u, id, 1 if state[1] > 0 else 0)
			hud.update_enemy_card(u)
			_check_clear(main_node, bm, hud.enemy_panel, eid, bad)
			_check_text_fits(hud.enemy_panel, eid, bad)
		u.queue_free()
	hud.update_enemy_card(null)
	# 武当招式带剑气说明，冷却中和真气不够时最长
	var longest := BattleManager.WUDANG_SKILLS.duplicate()
	for aid: String in InnerArts.CHANNEL:
		longest[aid] = BattleManager.skill_def("qi_channel").merged(InnerArts.channel_def(aid, 10), true)
	var moves := BattleManager.WUDANG_SKILLS.merged(JianghuArts.SKILLS)
	for sid: String in moves: # 练满了字最多
		longest[sid + "_10"] = MovePerks.apply(moves[sid], 10)
	bm.hero.taiji = 3
	var keep: Dictionary = bm.hero.neili_by_vein
	var keep_neili := bm.hero.neili
	bm.hero.neili = 10 # 五行真气也不够，多出一行
	bm.hero.neili_by_vein = {}
	for sid: String in longest:
		var sk: Dictionary = longest[sid]
		for state: Array in [[2, 999], [0, 0], [0, 999]]:
			hud.skill_panel.show_skill(sk, maxi(12, int(sk["qi_cost"])), maxf(float(sk["mult"]), 0.0) + (BattleManager.SWORD_QI_MULT * BattleUnit.MAX_SWORD_QI if bool(sk.get("detonate", false)) else 0.0), state[0], state[1], false, 240 if float(sk["mult"]) > 0.0 else 0, bm.hero)
			await main_node.get_tree().process_frame
			_check_clear(main_node, bm, hud.skill_panel, sid, bad)
			_check_text_fits(hud.skill_panel, sid, bad)
	bm.hero.neili_by_vein = keep
	bm.hero.neili = keep_neili
	hud._refresh_skill_panel()
	for n: String in ["BattleTopLeftInfo", "BattleTopRightBar", "HeroStatusCard", "SkillCardsBar", "BattleActions", "TurnOrderBar"]:
		_check_clear(main_node, bm, hud.root.find_child(n, true, false) as Control, n, bad)
	check.call(bad.is_empty(), "nothing_covers_the_board", str(bad))

	# ---------- 6. 出招后收起说明，剧情战斗不能重开
	bm.select_skill(0)
	bm.execute_hero_skill(0, bm.dummies[0].grid_cell, Vector2i(1, 0), true)
	check.call(not hud.skill_panel.visible and hud.overhead_layer.hits.is_empty() and not hud.enemy_panel.visible, "cast_clears_panels")
	hud.show_result_banner(true, "黑风寨劫匪尽数伏诛")
	hud.set_story_locked(true)
	check.call(hud.result_overlay.visible and hud._restart_buttons.all(func(b: Control) -> bool: return not b.visible) and hud._leave_btn.visible, "story_result_only_offers_leave")
	hud.set_story_locked(false)

	# ---------- 7. 选着招时调息、移动、重开、撤离再进，头顶预计伤害和片头都要收掉
	var left: Array[String] = []
	for how: String in ["rest", "move", "restart", "reenter"]:
		_setup_scene(main_node)
		bm.hovered_cell = bm.dummies[0].grid_cell
		bm.select_skill(1)
		if hud.overhead_layer.hits.size() != 2:
			left.append(how + " had no preview")
		hud.play_intro()
		hud._intro.modulate.a = 1.0
		match how:
			"rest":
				bm.action_rest()
			"move":
				if not bm.execute_hero_move(bm.reachable_cells[0], true):
					left.append("move refused")
			"restart":
				bm.restart_battle(false)
			"reenter":
				bm.exit_battle_immediate()
				if hud._intro.modulate.a > 0.0:
					left.append("exit kept intro")
				bm.enter_battle(-1, true)
		if not hud.overhead_layer.hits.is_empty() or hud._selected_idx != -1:
			left.append(how)
		if how == "restart" and hud._intro.modulate.a > 0.0:
			left.append("restart kept intro")
	check.call(left.is_empty(), "leaving_aim_clears_preview", str(left))

	# ---------- 8. 自动战斗按实际消耗选招：增耗时原价够、实价不够的绝式不能选，否则会一直重试
	_setup_scene(main_node)
	bm.hero.qi_cost_mult = 1.24
	bm.hero.qi = 95
	bm.hero.qi_buff_turns = 3
	bm.skill_cooldowns = [0, 0, 0, 0, 0, 1]
	var steps := 0
	while bm.phase == BattleManager.Phase.PLAYER_TURN and steps < 4:
		bm.has_moved_this_turn = true
		bm._run_auto_ai_step()
		steps += 1
	check.call(95 < bm.get_effective_skill_qi_cost(3) and steps == 1, "auto_uses_effective_cost", "%d step(s)" % steps)
	bm.hero.qi_cost_mult = mult_before

	# ---------- 9. 四个状态同时在也不压名字
	_setup_scene(main_node)
	bm.hero.qi_buff_turns = 3
	bm.hero.qinggong_buff_turns = 2
	bm.hero.armor_shred_turns = 2
	Statuses.add(bm.hero, "root", 1)
	bm._refresh_hud_all()
	var bl := hud.hero_buff_label
	var nl := hud.hero_name_label
	var buff_left := bl.position.x + bl.size.x - bl.get_minimum_size().x
	check.call(bl.get_minimum_size().x <= bl.size.x + 0.5 and nl.position.x + nl.get_minimum_size().x <= buff_left and bl.position.y + bl.get_minimum_size().y <= hud.hero_hp_bar.position.y + 4.0, "four_buffs_clear_of_name", "%s %s" % [bl.get_minimum_size(), bl.position])

	# ---------- 10. 右侧出招大字：运功写主修心法名；所有名字不断档、不冲出墨迹
	_setup_scene(main_node)
	var mm: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var primary_before := mm.primary_internal_id
	var qi_style_before := bm.hero_qi_style
	var wrong: Array[String] = []
	var names: Array[String] = []
	var cast_title := func() -> String:
		bm.phase = BattleManager.Phase.PLAYER_TURN
		bm.skill_cooldowns[5] = 0
		bm.execute_hero_skill(5, bm.hero.grid_cell, Vector2i.ZERO, true)
		return hud.cast_banner.skill_name
	bm.use_prototype_hero_stats = false # 走真实开战流程，由开战时同步脉系
	for id: String in mm.internal_arts_by_id:
		mm.primary_internal_id = id
		bm.restart_battle(true)
		names.append(mm.display_name_of(id))
		var got: String = cast_title.call()
		if got != names[-1]:
			wrong.append("%s -> %s" % [names[-1], got])
	check.call(wrong.is_empty() and names.size() >= 7, "qi_banner_names_primary_art", str(wrong))
	mm.primary_internal_id = ""
	bm.restart_battle(true)
	var no_art_title: String = cast_title.call()
	bm.cycle_qi_style()
	var style_title: String = cast_title.call()
	check.call(no_art_title == str(BattleManager.SKILLS[5]["name"]) and style_title == bm.hero.qi_aura_vfx.get_style_name() and not style_title.contains(" "), "qi_banner_without_art", "%s / %s" % [no_art_title, style_title])
	mm.primary_internal_id = primary_before
	bm.hero_qi_style = qi_style_before
	bm.use_prototype_hero_stats = true
	bm.restart_battle(true)
	for sk: Dictionary in BattleManager.SKILLS:
		names.append(str(sk["name"]))
	for sk: Dictionary in (EnemyAI.load_data()["enemy_skills"] as Dictionary).values():
		names.append(str(sk["name"]))
	names.append("归元 · 素白玉") # 以前中间空一大块的写法
	var broken: Array[String] = []
	var banner_h := hud.cast_banner.size.y
	for nm in names:
		var lay := BattleHUD.VerticalCalligraphyBanner.layout_text(nm, banner_h)
		var ys: PackedFloat32Array = lay["ys"]
		var fs: float = lay["font_size"]
		var ok := ys.size() > 0 and ys[0] - fs * 0.8 >= banner_h * 0.05 and ys[-1] + fs * 0.2 <= banner_h * 0.95
		for i in range(1, ys.size()):
			ok = ok and ys[i] - ys[i - 1] <= fs * 1.4
		if not ok or "".join(lay["chars"] as PackedStringArray).contains(" "):
			broken.append(nm)
	check.call(broken.is_empty(), "cast_banner_text_has_no_gap_and_fits", "%d names %s" % [names.size(), broken])

	if failures.is_empty():
		print("[BATTLE_UI_VERIFY_PASS] All %d battle UI checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		push_error("[BATTLE_UI_VERIFY_FAIL] " + str(failures))
		tree.quit(1)


## 遭遇表里的全部敌人：id -> 配置
static func _all_enemies() -> Dictionary:
	var out := {}
	for enc: Dictionary in (EnemyAI.load_data()["encounters"] as Dictionary).values():
		for u: Dictionary in enc.get("units", []):
			out[str(u["id"])] = u
	return out


## 控件在 1280×720 画布上的矩形。无头模式的窗口不是 720p，按锚点自己算
static func _rect_720p(c: Control) -> Rect2:
	var o := Vector2.ZERO
	var n: Node = c
	while n is Control:
		var p := n.get_parent()
		if p == null or p.name == "BattleHUDRoot":
			var ctl := n as Control
			o += Vector2(ctl.anchor_left * 1280.0 + ctl.offset_left, ctl.anchor_top * 720.0 + ctl.offset_top)
			break
		o += (n as Control).position
		n = p
	return Rect2(o, c.size)


static func _check_clear(main_node: Node, bm: BattleManager, c: Control, label: String, bad: Array[String]) -> void:
	var r := _rect_720p(c)
	if not Rect2(-40, 0, 1360, 721).encloses(r):
		bad.append("%s off screen %s" % [label, r])
	var pose := bm.stage.get_tactical_camera_pose_at(0.5)
	var quad := PackedVector2Array()
	for cc: Vector2 in [Vector2(-0.5, -0.5), Vector2(BattleStage.COLS - 0.5, -0.5), Vector2(BattleStage.COLS - 0.5, BattleStage.ROWS - 0.5), Vector2(-0.5, BattleStage.ROWS - 0.5)]:
		var w0 := BattleStage.grid_to_world(Vector2i.ZERO)
		var w := w0 + Vector3(cc.x, 0, cc.y) * BattleStage.CELL_SIZE
		quad.append(main_node.call("_project_720p", w, pose["pos"], pose["target"], float(pose["fov"])))
	r = r.grow(-BOARD_MARGIN)
	var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	if not Geometry2D.intersect_polygons(quad, box).is_empty():
		bad.append("%s covers cells %s" % [label, r])


static func _check_text_fits(panel: BattleScrollPanel, label: String, bad: Array[String]) -> void:
	for l: Label in panel.find_children("*", "Label", true, false):
		if l.get_minimum_size().x > l.size.x + 0.5 or l.position.x + l.get_minimum_size().x > panel.size.x and l.get_parent() == panel:
			bad.append("%s text too wide: %s" % [label, l.text])


## 和 2026-12-22 效果图同一局面：侠客贴着架招的雷彪，刀客和枪哨在后
static func _setup_scene(main_node: Node) -> void:
	var bm: BattleManager = main_node.get("battle_manager")
	bm.use_prototype_hero_stats = true # 断言按原型数值写，不受心法减耗影响
	bm.set_encounter(BattleManager.ENCOUNTER_BANDITS)
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	var cells: Array[Vector2i] = [Vector2i(7, 5), Vector2i(9, 5), Vector2i(8, 6)]
	for i in range(3):
		bm.dummies[i].set_grid_cell(cells[i], true)
		bm.dummies[i].face_toward_cell(bm.hero.grid_cell)
	bm.dummies[0].hp = 640
	bm.dummies[0].guard_turns = 2
	bm.dummies[1].hp = 372
	bm.skill_cooldowns[5] = 2 # 回合开始时减 1
	bm.round_number = 3
	bm.hero.hp = 905
	bm.hero.qi = 78
	bm._begin_hero_turn()
	bm.grid.sync_unit_facing_markers(bm.all_units)


## 实机截图：--capture-battle-ui=<png>,<turn|ready|s1..s6|enemy|intro|result|cast_心法id|say_招名>
static func setup_capture(main_node: Node, view: String) -> void:
	var bm: BattleManager = main_node.get("battle_manager")
	_setup_scene(main_node)
	if view == "ready": # 真气充足、没有冷却，六招全亮
		bm.hero.qi = bm.hero.max_qi
		bm.skill_cooldowns[5] = 0
		bm._refresh_hud_all()
	elif view.begins_with("cast_"): # 换上这门主修心法再运功，看右侧大字
		var mm: MartialMeridianSystem = main_node.get("martial_meridian_system")
		var art_id := view.substr("cast_".length())
		mm.learn_internal_art(art_id)
		if not bool(mm.set_primary_internal(art_id, false).get("ok", false)):
			push_warning("cast_%s：换不上这门心法" % art_id)
		mm.sync_qi_aura_vfx(bm.hero.qi_aura_vfx, true)
		bm.skill_cooldowns[5] = 0
		bm.execute_hero_skill(5, bm.hero.grid_cell, Vector2i.ZERO, false)
	elif view.begins_with("say_"):
		bm.hud.show_cast_banner(view.substr("say_".length()), Color.WHITE, true)
	elif view.begins_with("s"):
		var i := int(view.substr(1)) - 1
		bm.hovered_cell = bm.dummies[0].grid_cell if i != 4 else Vector2i(8, 4)
		if not bm.select_skill(i):
			bm.hud.clear_floating_texts()
			bm.hud.set_tooltip_skill(i)
	elif view == "enemy":
		bm.hovered_cell = bm.dummies[2].grid_cell
		bm._refresh_hover_feedback()
	elif view == "intro":
		bm.hud._intro.modulate.a = 1.0
	elif view == "result":
		bm.hud.show_result_banner(true, "黑风寨劫匪尽数伏诛")
	bm.stage.apply_camera(bm.camera, bm.water_system, 0.0, true, bm.dof_enabled)
