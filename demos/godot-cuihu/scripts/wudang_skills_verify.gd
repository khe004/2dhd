class_name WudangSkillsVerify
extends RefCounted

## 武当武功门禁（任务 #89）：太极剑的范围、伤害、演出收尾，运功光柱跟着主修心法变色

static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	var bm: BattleManager = main_node.get("battle_manager")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WUDANG_SKILLS_OK] %s %s" % [label, detail])
		else:
			failures.append(label)
			push_error("[WUDANG_SKILLS_FAIL] %s %s" % [label, detail])

	# 1. 平时的六个出招格不变
	check.call(bm.skills == BattleManager.SKILLS, "default_slots_unchanged")

	# 2. 主修哪一脉，运功光柱就是哪一脉的颜色；五脉互不相同
	bm.use_prototype_hero_stats = false
	bm.set_encounter("wudang_spar_array")
	var arts := {"jingang": "art_luohan_jingang", "jinglei": "art_taihua_yangqi", "xuanyin": "art_emei_shierzhuang", "guiyuan": "art_tuna_basic", "chunyang": "art_wudang_chunyang"}
	var mids: Array[Color] = []
	for vein: String in arts:
		ms.learn_internal_art(arts[vein])
		ms.set_primary_internal(arts[vein], false)
		main_node.call("_enter_battle_immediate", true)
		var mid: Color = bm._get_cinematic_palette("qi_channel")["mid"]
		if not mids.has(mid):
			mids.append(mid)
		if vein != "chunyang":
			bm.exit_battle_immediate()
			main_node.set("in_battle_mode", false)
	var gold: Color = bm._get_cinematic_palette("qi_channel")["mid"]
	check.call(mids.size() == 5, "five_vein_pillars_distinct", str(mids.size()))
	check.call(gold.r > gold.g and gold.g > gold.b * 2.0, "chunyang_pillar_warm_gold", str(gold))

	# 3. 有心法时，运功之后每一招仍是自己的颜色
	var before := bm._get_cinematic_palette("dragon_pierce")
	bm.hero.qi_buff_turns = 3
	check.call(bm._get_cinematic_palette("dragon_pierce") == before and before != bm._get_cinematic_palette("cuihu_sweep"), "skills_keep_own_color_when_buffed")
	bm.hero.qi_buff_turns = 0

	# 4. 太极剑打周身 8 格，边角不越界，不打自己
	var def: Dictionary = BattleManager.WUDANG_SKILLS["taiji_sword"]
	var slot := int(def["index"])
	bm._begin_hero_turn()
	bm.select_skill(0)
	var was_selected := bm.selected_skill_idx == 0
	bm.set_skill_slot(BattleManager.SKILLS[0])
	check.call(was_selected and bm.selected_skill_idx == -1, "swap_cancels_aiming")
	bm.set_skill_slot(def)
	check.call(bm.hud.skill_slots[slot]._name.text == "太极剑", "hud_slot_renamed")
	check.call(bm.compute_skill_aoe_cells(slot, Vector2i(7, 5), Vector2i(1, 0), Vector2i(7, 5)).size() == 8, "ring_has_8_cells")
	check.call(bm.compute_skill_aoe_cells(slot, Vector2i.ZERO, Vector2i(1, 0), Vector2i.ZERO).size() == 3, "ring_clipped_at_corner")
	ms.learned_skill_ranks.erase("taiji_sword")
	check.call(not bm.is_skill_learned(slot), "locked_until_learned")
	ms.learned_skill_ranks["taiji_sword"] = 1

	# 5. 真打一遍：圈里的都挨打，圈外的不挨，两段伤害合起来等于预估，演完全部复原
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99)
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	bm.dummies[0].set_grid_cell(Vector2i(8, 6), true)
	bm.dummies[1].set_grid_cell(Vector2i(9, 5), true)
	bm.hero.qi = bm.hero.max_qi
	bm._begin_hero_turn()
	bm.skill_cooldowns.fill(0)
	bm.speed_mult = 2.0
	var hp0 := bm.dummies[0].hp
	var hp1 := bm.dummies[1].hp
	var est := int(bm.estimate_damage(bm.hero, bm.dummies[0], slot, bm.hero.grid_cell)["damage"])
	var dir0 := bm.hero.facing_dir
	var summary := bm.execute_hero_skill(slot, bm.hero.grid_cell)
	var layers_ok := true
	var saw_fx := false
	var t0 := Time.get_ticks_msec()
	while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
		for n: VisualInstance3D in bm.wudang_vfx.find_children("*", "VisualInstance3D", true, false):
			saw_fx = true
			if not (n is Light3D) and n.layers != WaterSystem.LAYER_ABOVE_WATER:
				layers_ok = false
		await tree.process_frame
	check.call(bool(summary["executed"]) and hp0 - bm.dummies[0].hp == est and int(summary["total_damage"]) == est, "ring_target_takes_estimated_damage", "%d / %d" % [hp0 - bm.dummies[0].hp, est])
	check.call(bm.last_skill_wave_damage_sum == bm.last_skill_expected_damage_sum, "two_stage_damage_conserved")
	check.call(bm.dummies[1].hp == hp1, "outside_ring_untouched")
	check.call(saw_fx and layers_ok, "vfx_on_layer_1")
	check.call(bm.last_skill_used_cinematic_cam and bm.last_skill_hitstop_count >= 1, "cinematic_cam_and_hitstop")
	check.call(bm.phase != BattleManager.Phase.ANIMATING and bm.hero.facing_dir == dir0, "facing_restored_after_spin")
	for i in range(240):
		if bm.wudang_vfx.get_child_count() == 0:
			break
		await tree.process_frame
	check.call(bm.wudang_vfx.get_child_count() == 0, "vfx_cleaned_up", str(bm.wudang_vfx.get_child_count()))

	# 6. 真的运功之后再出剑：有心法剑光留本色，没心法照旧染斗气色
	bm.hero.qi = bm.hero.max_qi
	bm.hero.qi_buff_turns = 3
	bm.hero.qi_aura_vfx.activate()
	var vein := bm.hero.qi_aura_vfx.active_vein_id
	for has_vein: bool in [true, false]:
		bm.hero.qi_aura_vfx.active_vein_id = vein if has_vein else ""
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		bm.hero.qi_buff_turns = 3
		bm.dummies[0].hp = bm.dummies[0].max_hp
		bm.execute_hero_skill(0, bm.hero.grid_cell + Vector2i(1, 0), Vector2i(1, 0))
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		var tinted := bool(bm.battle_sword_vfx.get_last_slash_palette().get("qi_enhanced", false))
		check.call(tinted != has_vein, "slash_keeps_own_color_with_art" if has_vein else "slash_tinted_without_art")
	bm.hero.qi_aura_vfx.active_vein_id = vein

	# 7. 血量低于第一段：留到震开那一下才倒，伤害仍等于预估
	var reset := func() -> void:
		bm.hero.qi = bm.hero.max_qi
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		bm.hero.qi_buff_turns = 0
	reset.call()
	bm.dummies[0].min_hp = 0 # 切磋打不倒人，这里要真打倒
	bm.dummies[0].hp = 5
	var died_in_pull := false
	bm.execute_hero_skill(slot, bm.hero.grid_cell)
	t0 = Time.get_ticks_msec()
	while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
		if not bm.dummies[0].is_alive and bm.last_skill_wave_damage_sum < bm.last_skill_expected_damage_sum:
			died_in_pull = true
		await tree.process_frame
	check.call(not died_in_pull and not bm.dummies[0].is_alive and bm.last_skill_wave_damage_sum == bm.last_skill_expected_damage_sum, "low_hp_falls_on_release")

	# 8. 自动战斗会用太极剑
	bm.dummies[0].hp = bm.dummies[0].max_hp
	bm.dummies[0].is_alive = true
	bm.dummies[0].visible = true
	reset.call()
	for i in range(3):
		bm.skill_cooldowns[i] = 9
	bm.skill_cooldowns[4] = 9
	bm.skill_cooldowns[5] = 9
	bm.has_moved_this_turn = true
	bm._run_auto_ai_step(true)
	check.call(bm.skill_cooldowns[slot] > 0, "auto_battle_uses_ring_skill")

	# 9. 演到一半切快又切慢：剑气不会留到下一回合
	bm.dummies[0].hp = bm.dummies[0].max_hp
	bm.dummies[0].is_alive = true
	bm.dummies[0].visible = true
	reset.call()
	bm.speed_mult = 1.0
	bm.execute_hero_skill(slot, bm.hero.grid_cell)
	t0 = Time.get_ticks_msec()
	while bm.wudang_vfx.find_child("TaijiYang", false, false) == null and Time.get_ticks_msec() - t0 < 5000:
		await tree.process_frame
	var saw_yang := bm.wudang_vfx.find_child("TaijiYang", false, false) != null
	bm.speed_mult = 2.0
	while bm.wudang_vfx.find_child("TaijiRelease", false, false) == null and Time.get_ticks_msec() - t0 < 10000:
		await tree.process_frame
	while bm.hitstop_active:
		await tree.process_frame
	bm.speed_mult = 1.0
	var drops := bm.wudang_vfx.find_children("*", "CPUParticles3D", true, false)
	var drops_ok := drops.size() == 2 and drops.all(func(p: CPUParticles3D) -> bool: return is_equal_approx(p.speed_scale, 1.0))
	while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
		await tree.process_frame
	bm.speed_mult = 2.0
	check.call(saw_yang and drops_ok and bm.phase != BattleManager.Phase.ANIMATING and bm.wudang_vfx.get_child_count() == 0, "speed_change_leaves_no_fx", str(bm.wudang_vfx.get_child_count()))

	# 9b. 四门绝式打中后都慢放，二倍速按比例缩短，演完时间放回原速、镜头已经切回来；慢放到一半重开也一样；没打中不慢放
	for sid: String in ["sword_array_ult", "taiji_sword", "zhenwu_sword", "taiji_fist"]:
		bm.set_skill_slot(BattleManager.SKILLS[slot] if sid == "sword_array_ult" else BattleManager.WUDANG_SKILLS[sid])
		ms.learned_skill_ranks[sid] = 1
		var at := bm.hero.grid_cell if sid == "taiji_sword" else bm.dummies[0].grid_cell
		for how: String in ["hit", "miss", "cut"]:
			bm.dummies[0].hp = bm.dummies[0].max_hp
			bm.dummies[0].is_alive = true
			bm.dummies[0].visible = true
			reset.call()
			for d in bm.dummies:
				d.dodge_rate = 100.0 if how == "miss" else 0.0
			bm.set_combat_rng_override(0.0 if how == "miss" else 0.99)
			bm.last_skill_slow_sec = 0.0
			var slowest := 1.0
			var numbers := 0
			var cast := bm.execute_hero_skill(slot, at)
			t0 = Time.get_ticks_msec()
			while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
				slowest = minf(slowest, Engine.time_scale)
				if Engine.time_scale < 0.2: # 慢放时前几段的数字已经收掉
					for c in bm.hud.float_text_layer.get_children():
						numbers += int(c.get("is_part"))
				if how == "cut" and slowest < 0.5:
					bm.restart_battle(true)
					check.call(is_equal_approx(Engine.time_scale, 1.0), "slow_motion_%s_restart_resets_at_once" % sid, str(Engine.time_scale))
					bm.set_simulation_frozen(true)
					await tree.process_frame
					break
				await tree.process_frame
			await tree.process_frame
			var slowed := is_equal_approx(slowest, BattleManager.SLOW_SCALE) and absf(bm.last_skill_slow_sec - BattleManager.SLOW_SEC / 2.0) < 0.1
			check.call((slowed if how == "hit" else (slowest > 0.9) == (how == "miss")) and is_equal_approx(Engine.time_scale, 1.0) and not bm.stage.is_cinematic_active(), "slow_motion_%s_%s" % [sid, how], "最慢 %.2f，%.2f 秒" % [slowest, bm.last_skill_slow_sec])
			if how == "hit":
				check.call(numbers == 0 and int(cast["total_damage"]) > 0, "slow_motion_%s_no_old_numbers" % sid, str(numbers))
			if how == "cut": # 重开后各回各位，摆回来
				bm.hero.set_grid_cell(Vector2i(7, 5), true)
				bm.dummies[0].set_grid_cell(Vector2i(8, 6), true)
				bm.dummies[1].set_grid_cell(Vector2i(9, 5), true)
	for d in bm.dummies:
		d.dodge_rate = 0.0
	bm.set_combat_rng_override(0.99)
	bm.set_skill_slot(def)

	# 10. 演到一半退出战斗：特效、顿帧、棋盘都复原
	bm.dummies[0].hp = bm.dummies[0].max_hp
	bm.dummies[0].is_alive = true
	bm.dummies[0].visible = true
	reset.call()
	bm.execute_hero_skill(slot, bm.hero.grid_cell)
	t0 = Time.get_ticks_msec()
	while not bm.hitstop_active and Time.get_ticks_msec() - t0 < 5000: # 等到顿帧那一下再退
		await tree.process_frame
	var had_fx := bm.wudang_vfx.get_child_count() > 0 and bm.hitstop_active and bm.wudang_vfx.is_paused
	bm.exit_battle_immediate()
	await tree.process_frame
	await tree.process_frame
	check.call(had_fx and bm.wudang_vfx.get_child_count() == 0 and not bm.wudang_vfx.is_paused and not bm.hitstop_active and not bm.grid.is_cinematic_hidden() and bm.atmosphere_system.get_cinematic_dim() < 0.01 and not bm.stage.is_cinematic_active(), "mid_cast_exit_cleans_up")

	# 10b. 慢到一半切二倍速，剩下的时间跟着缩；慢到一半撤离或退出，时间当场放回原速；沈青鸢的太极剑留手打出 0 伤也慢放
	var enc := bm.current_encounter
	var slow_enough := func() -> bool: return Engine.time_scale < 0.2
	for how: String in ["switch", "leave", "leave_early", "exit"]:
		main_node.set("in_battle_mode", false)
		main_node.call("_enter_battle_immediate", true)
		bm.set_simulation_frozen(true)
		bm.set_combat_rng_override(0.99)
		bm.set_skill_slot(def)
		ms.learned_skill_ranks["taiji_sword"] = 1
		bm.hero.set_grid_cell(Vector2i(7, 5), true)
		bm.dummies[0].set_grid_cell(Vector2i(8, 6), true)
		reset.call()
		bm.speed_mult = 1.0
		bm.execute_hero_skill(slot, bm.hero.grid_cell)
		t0 = Time.get_ticks_msec()
		while not (bm.last_skill_wave_damage_sum >= bm.last_skill_expected_damage_sum and bm.last_skill_expected_damage_sum > 0 and not bm.hitstop_active if how == "leave_early" else slow_enough.call()) and Time.get_ticks_msec() - t0 < 10000:
			await tree.process_frame
		var was_slow := bool(slow_enough.call())
		if how == "switch":
			for i in range(6):
				await tree.process_frame
			bm.speed_mult = 2.0
			while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
				await tree.process_frame
			check.call(was_slow and bm.last_skill_slow_sec > 0.74 and bm.last_skill_slow_sec < 1.4 and is_equal_approx(Engine.time_scale, 1.0), "slow_motion_follows_speed_switch", "%.2f 秒" % bm.last_skill_slow_sec)
		elif how.begins_with("leave"): # 走 B 键那条路；一次在慢放里撤，一次在打中、还没开始慢时撤
			main_node.call("_on_battle_exit_requested")
			var lowest := Engine.time_scale
			while bm.is_active and Time.get_ticks_msec() - t0 < 15000:
				await tree.process_frame
				lowest = minf(lowest, Engine.time_scale)
			while bm._transition_busy and Time.get_ticks_msec() - t0 < 15000:
				await tree.process_frame
			check.call(was_slow == (how == "leave") and lowest > 0.99 and not bm.is_active and not bm._transition_busy, "curtain_never_slowed_%s" % how, "最慢 %.2f" % lowest)
			continue
		bm.exit_battle_immediate()
		if how == "exit":
			check.call(was_slow and is_equal_approx(Engine.time_scale, 1.0), "slow_motion_exit_resets_at_once", str(Engine.time_scale))
	bm.speed_mult = 2.0
	bm.set_encounter("wudang_trial_shen")
	main_node.set("in_battle_mode", false)
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99)
	var shen := bm.dummies[0]
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	shen.set_grid_cell(Vector2i(8, 5), true)
	shen.enemy_skill_ids.assign(["wd_shen_taiji"])
	shen.enemy_cooldowns = {"wd_shen_taiji": 0}
	bm.hero.hp = int(bm.hero.max_hp * 0.1)
	var hp_kept := bm.hero.hp
	bm.last_skill_slow_sec = 0.0
	await bm._execute_bandit_turn(shen, false)
	check.call(bm.last_skill_slow_sec > 0.7 and bm.hero.hp == hp_kept and is_equal_approx(Engine.time_scale, 1.0), "slow_motion_for_shen_even_when_she_spares", "%.2f 秒，血 %d" % [bm.last_skill_slow_sec, bm.hero.hp])
	# 收数字只收前几段的伤害，破体这些字留着
	bm.hud.clear_floating_texts()
	await tree.process_frame
	bm.hud.spawn_floating_text(bm.hero.get_head_world_pos(), bm.camera, "破体!", Color.WHITE)
	bm.hud.spawn_floating_text(bm.hero.get_head_world_pos(), bm.camera, "-40", Color.WHITE, true, false, 2, Vector2.ZERO, 0.0, true)
	bm.hud.retire_part_numbers()
	t0 = Time.get_ticks_msec()
	while bm.hud.float_text_layer.get_child_count() > 1 and Time.get_ticks_msec() - t0 < 2000:
		await tree.process_frame
	check.call(bm.hud.float_text_layer.get_child_count() == 1 and str(bm.hud.float_text_layer.get_child(0).get("text_str")) == "破体!", "only_part_numbers_retire")
	bm.exit_battle_immediate()
	bm.set_encounter(enc)
	await tree.process_frame

	# 11. 武学页面里装的招，开战就放进出招格；换回来再开战也跟着换；战斗中不能换
	ms.reset_to_showcase_state(false)
	var saved := ms.export_state()
	main_node.set("in_battle_mode", false) # 第 10 项是半路退出的
	bm.set_skill_slot(BattleManager.SKILLS[slot])
	ms.equip_skill("taiji_sword")
	main_node.call("_enter_battle_immediate", true)
	check.call(str(bm.skills[slot]["id"]) == "taiji_sword" and bm.hud.skill_slots[slot]._name.text == "太极剑" and bm.hud.skill_slots[slot]._glyph.texture == InkUI.tex("skills/taiji_sword") and bm.is_skill_learned(slot), "loadout_enters_battle")
	check.call(not (main_node.get("menu_pages") as MenuPages).open("martial") and not bool(ms.equip_skill("sword_array_ult", true)["ok"]) and ms.equipped_in_slot(slot) == "taiji_sword", "no_swap_in_battle")
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)
	ms.equip_skill("sword_array_ult")
	main_node.call("_enter_battle_immediate", true)
	check.call(range(5).all(func(i: int) -> bool: return bm.skills[i] == BattleManager.SKILLS[i]) and bm.skills[5]["id"] == "qi_channel" and bm.hud.skill_slots[slot]._name.text == str(BattleManager.SKILLS[slot]["name"]), "loadout_swaps_back")
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)

	# 11b. 剑气：打中就叠、最多 5 层、没打中不叠；太极剑引爆后清空，预估里算上
	ms.reset_to_showcase_state(false)
	for sid: String in ["taiyi_sword", "liuyun_sword", "liangyi_sword", "taiji_sword"]:
		ms.equip_skill(sid)
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99)
	bm.speed_mult = 2.0
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	for i in range(bm.dummies.size()):
		bm.dummies[i].set_grid_cell(Vector2i(8, 5 + i), true)
	var foe := bm.dummies[0]
	foe.max_hp = 99999
	var trail: Array[int] = []
	for cast: Array in [[0, false, 0], [1, false, 1], [2, false, 3], [0, false, 5], [0, true, 0], [1, true, 1], [2, true, 3]]: # [招, 瞬间, 出招前的层数]
		bm.hero.sword_qi = cast[2]
		foe.hp = foe.max_hp
		bm.hero.qi = bm.hero.max_qi
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		bm.last_skill_wave_damage_sum = 0
		var want := int(bm.estimate_damage(bm.hero, foe, cast[0], bm.hero.grid_cell)["damage"])
		bm.execute_hero_skill(cast[0], Vector2i(8, 5), Vector2i(1, 0), cast[1])
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		trail.append(bm.hero.sword_qi if foe.max_hp - foe.hp == want else -1)
	check.call(trail == [1, 3, 5, 5, 1, 3, 5], "sword_qi_builds_to_five", str(trail))
	# 打空、全被闪开：不叠，也不引爆
	var kept: Array[int] = []
	for miss: Array in [[0, false, false], [0, true, false], [0, false, true], [0, true, true], [1, false, false], [1, true, true], [2, false, false], [2, true, true], [3, false, false], [3, true, false], [3, false, true], [3, true, true]]: # [招, 瞬间, 是不是被闪开]
		bm.hero.sword_qi = 2
		foe.hp = foe.max_hp
		bm.hero.qi = bm.hero.max_qi
		bm.hero.set_grid_cell(Vector2i(7, 5) if miss[2] else Vector2i(2, 5), true)
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		for u: BattleUnit in bm.dummies:
			u.dodge_rate = 1.0 if miss[2] else 0.0
		bm.set_combat_rng_override(0.0 if miss[2] else 0.99)
		var res := bm.execute_hero_skill(miss[0], bm.hero.grid_cell + (Vector2i(1, 0) if miss[0] != 3 else Vector2i.ZERO), Vector2i(1, 0), miss[1])
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		kept.append(bm.hero.sword_qi if bool(res.get("executed", false)) and foe.hp == foe.max_hp else -1)
	check.call(kept.size() == 12 and kept.all(func(n: int) -> bool: return n == 2), "miss_or_dodge_keeps_sword_qi", str(kept))
	for u: BattleUnit in bm.dummies:
		u.dodge_rate = 0.0
	bm.set_combat_rng_override(0.99)
	bm.hero.set_grid_cell(Vector2i(7, 5), true)
	bm.hero.sword_qi = 5
	bm.hero.neili_by_vein = {"guiyuan": 80.0} # 太极剑要的混元给够
	bm._refresh_hud_all()
	bm.hud.set_tooltip_skill(3)
	var panel_text := ""
	for l: Label in bm.hud.skill_panel.find_children("*", "Label", true, false):
		panel_text += l.text
	check.call(panel_text.contains("255%") and panel_text.contains("引爆剑气"), "panel_counts_sword_qi", panel_text)
	bm.hud.set_tooltip_skill(99)
	var boosted := int(bm.estimate_damage(bm.hero, foe, 3, bm.hero.grid_cell)["damage"])
	bm.hero.sword_qi = 0
	var plain := int(bm.estimate_damage(bm.hero, foe, 3, bm.hero.grid_cell)["damage"])
	bm.hero.sword_qi = 5
	for inst: bool in [false, true]:
		bm.hero.sword_qi = 5
		foe.hp = foe.max_hp
		bm.hero.qi = bm.hero.max_qi
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		bm.execute_hero_skill(3, bm.hero.grid_cell, Vector2i.ZERO, inst)
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		check.call(boosted > plain and foe.max_hp - foe.hp == boosted and bm.hero.sword_qi == 0, "taiji_detonates_sword_qi", "%d / 不带剑气 %d" % [boosted, plain])
	check.call(bm.compute_skill_aoe_cells(1, Vector2i(7, 5), Vector2i(1, 0), Vector2i(8, 5)) == [Vector2i(8, 5), Vector2i(9, 5)], "liuyun_hits_two_cells")
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)

	# 11c. 荡魔剑打远处 3×3 并引爆；鹤云步的加伤只管下一招；梯云纵越过敌人；太极功运功回护体、叠太极
	for sid: String in ["zhenwu_sword", "heyun_step"]:
		ms.learn(sid)
		ms.equip_skill(sid)
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99)
	bm.speed_mult = 2.0
	foe = bm.dummies[0]
	foe.max_hp = 99999
	for inst: bool in [false, true]:
		bm.hero.set_grid_cell(Vector2i(4, 5), true)
		for i in range(bm.dummies.size()):
			bm.dummies[i].set_grid_cell(Vector2i(8, 5 + i), true)
		foe.hp = foe.max_hp
		bm.hero.qi = bm.hero.max_qi
		bm.hero.sword_qi = 5
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		var far := int(bm.estimate_damage(bm.hero, foe, 3, bm.hero.grid_cell)["damage"])
		bm.execute_hero_skill(3, Vector2i(7, 5), Vector2i(1, 0), inst)
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		check.call(foe.max_hp - foe.hp == far and bm.hero.sword_qi == 0 and bm.skill_cooldowns[3] > 0, "zhenwu_hits_far_square_%s" % ("instant" if inst else "animated"), "%d / 预估 %d" % [foe.max_hp - foe.hp, far])

		bm.hero.set_grid_cell(Vector2i(6, 5), true)
		foe.hp = foe.max_hp
		bm.hero.qi = bm.hero.max_qi
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		bm.execute_hero_skill(4, Vector2i(7, 5), Vector2i(1, 0), inst)
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		var landed := bm.hero.grid_cell == Vector2i(7, 5) and bm.hero.visible and bm.hero.position.distance_to(BattleStage.grid_to_world(Vector2i(7, 5))) < 0.02
		var eager := int(bm.estimate_damage(bm.hero, foe, 0, bm.hero.grid_cell)["damage"])
		bm.execute_hero_skill(0, Vector2i(8, 5), Vector2i(1, 0), inst)
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		var calm := int(bm.estimate_damage(bm.hero, foe, 0, bm.hero.grid_cell)["damage"])
		check.call(landed and eager > calm and foe.max_hp - foe.hp == eager and is_zero_approx(bm.hero.next_hit_bonus), "heyun_step_boosts_one_hit_%s" % ("instant" if inst else "animated"), "%d / 平时 %d" % [eager, calm])
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)

	ms.learn("tiyun_zong")
	ms.equip_skill("tiyun_zong")
	ms.learn("art_wudang_taiji")
	ms.learned_internal_ranks["art_wudang_taiji"] = maxi(1, ms.get_internal_rank("art_wudang_taiji"))
	var had := ms.primary_internal_id
	ms.primary_internal_id = "art_wudang_taiji"
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.speed_mult = 2.0
	for inst: bool in [false, true]:
		bm.hero.set_grid_cell(Vector2i(4, 5), true)
		for i in range(bm.dummies.size()):
			bm.dummies[i].set_grid_cell(Vector2i(6, 4 + i), true)
		bm.hero.qi = bm.hero.max_qi
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		InnerArts.end_buff(bm.hero)
		bm.hero.taiji = 0
		Ward.setup(bm.hero, 60, 100)
		bm.hero.ward = 20
		bm.execute_hero_skill(4, Vector2i(9, 5), Vector2i(1, 0), inst)
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		check.call(bm.hero.grid_cell == Vector2i(9, 5) and absf(bm.hero.position.y - BattleStage.grid_to_world(Vector2i(9, 5)).y) < 0.02, "tiyun_zong_leaps_over_foes_%s" % ("instant" if inst else "animated"), str(bm.hero.grid_cell))
		bm.execute_hero_skill(5, bm.hero.grid_cell, Vector2i.ZERO, inst)
		t0 = Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - t0 < 15000:
			await tree.process_frame
		check.call(bm.hero.qi_buff_turns == 3 and bm.hero.ward == 70 and bm.hero.taiji == 2 and is_equal_approx(InnerArts.break_mult(bm.dummies[0], bm.hero), 0.7), "taiji_art_guards_%s" % ("instant" if inst else "animated"), "护体 %d，太极 %d" % [bm.hero.ward, bm.hero.taiji])
		for i in range(3):
			bm._begin_hero_turn()
			bm._finish_hero_turn()
		bm._begin_hero_turn()
		check.call(bm.hero.qi_buff_turns == 0 and is_equal_approx(InnerArts.break_mult(bm.dummies[0], bm.hero), 1.0), "taiji_guard_wears_off_%s" % ("instant" if inst else "animated"))
		bm.skill_cooldowns.fill(0)
		bm.hero.qi = bm.hero.max_qi
		var stood := bm.hero.grid_cell
		check.call(not bool(bm.execute_hero_skill(4, bm.dummies[0].grid_cell, Vector2i(1, 0), inst).get("executed", false)) and bm.hero.grid_cell == stood, "tiyun_zong_needs_empty_cell_%s" % ("instant" if inst else "animated"))
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)
	ms.primary_internal_id = had
	main_node.call("_enter_battle_immediate", true)
	check.call(int(bm.skills[5]["cd"]) == int(BattleManager.SKILLS[5]["cd"]) and not bm.skills[5].has("guard"), "other_arts_keep_normal_channel")
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)

	# 11d. 拳掌：长拳打退、绵劲掉血、扣脉停手、太极拳一大圈、震山铁掌引爆绵劲
	ms.reset_to_showcase_state(false)
	for sid: String in ["wudang_fist", "cotton_palm", "taiji_fist", "iron_palm"]:
		ms.learn(sid)
		ms.equip_skill(sid)
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99)
	bm.speed_mult = 2.0
	foe = bm.dummies[0]
	for u: BattleUnit in bm.dummies:
		u.max_hp = 99999
		u.hp = 99999
	var cast := func(idx: int, inst: bool) -> Dictionary:
		bm.hero.qi = bm.hero.max_qi
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		var res := bm.execute_hero_skill(idx, Vector2i(8, 5), Vector2i(1, 0), inst)
		var since := Time.get_ticks_msec()
		while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - since < 15000:
			await tree.process_frame
		return res
	var place := func() -> void:
		bm.hero.set_grid_cell(Vector2i(7, 5), true)
		for i in range(bm.dummies.size()):
			bm.dummies[i].set_grid_cell(Vector2i(8, 5) if i == 0 else Vector2i(12, 1 + i), true)
		foe.hp = foe.max_hp
	for inst: bool in [false, true]:
		var how := "instant" if inst else "animated"
		place.call()
		await cast.call(0, inst)
		if not inst:
			await tree.create_timer(0.3).timeout
		check.call(foe.grid_cell == Vector2i(9, 5) and foe.position.distance_to(BattleStage.grid_to_world(Vector2i(9, 5))) < 0.02, "fist_shoves_one_cell_%s" % how, str(foe.grid_cell))
		place.call()
		bm.dummies[1].set_grid_cell(Vector2i(9, 5), true)
		await cast.call(0, inst)
		check.call(foe.grid_cell == Vector2i(8, 5), "fist_blocked_shove_stays_%s" % how)
		# 绵劲：最多三层，自己回合开始掉血，三回合散掉
		place.call()
		foe.mianjin = 0
		for i in range(4):
			await cast.call(1, inst)
		var layers := foe.mianjin
		var ticks: Array[int] = []
		bm.dummy_counter_mode = false
		for i in range(4):
			var tick_hp := foe.hp
			bm._execute_dummy_turn(foe, true)
			ticks.append(tick_hp - foe.hp)
		var per := roundi(bm.hero.atk * BattleManager.MIANJIN_MULT * 3)
		check.call(layers == 3 and ticks == [per, per, per, 0] and foe.mianjin == 0, "mianjin_ticks_three_turns_%s" % how, "%d 层 %s" % [layers, ticks])
		# 太极拳：3 格内一大圈 21 格，连磨带甩；自己站在圈里不挨打
		place.call()
		bm.dummies[1].set_grid_cell(Vector2i(10, 5), true)
		var disc := bm.compute_skill_aoe_cells(3, Vector2i(2, 2), Vector2i(1, 0), Vector2i(5, 5))
		var own := bm.compute_skill_aoe_cells(3, bm.hero.grid_cell, Vector2i(1, 0), Vector2i(8, 5))
		var hp_was: Array[int] = [foe.hp, bm.dummies[1].hp]
		var spun: Dictionary = await cast.call(3, inst)
		var lost := hp_was[0] - foe.hp + hp_was[1] - bm.dummies[1].hp
		check.call(disc.size() == 21 and not disc.has(Vector2i(3, 3)) and not own.has(bm.hero.grid_cell) and foe.hp < hp_was[0] and bm.dummies[1].hp < hp_was[1] and lost == int(spun["total_damage"]) and bm.phase != BattleManager.Phase.ANIMATING, "taiji_fist_grinds_a_wide_ring_%s" % how, "%d 格，掉血 %d / 记账 %d" % [disc.size(), lost, int(spun["total_damage"])])
		# 震山铁掌：打身前六格，绵劲引爆后清空、伤害更高，前后两人都退两格
		place.call()
		bm.dummies[1].set_grid_cell(Vector2i(9, 5), true)
		foe.mianjin = 0
		var iron_plain := int(bm.estimate_damage(bm.hero, foe, 2, bm.hero.grid_cell)["damage"])
		foe.mianjin = 3
		foe.mianjin_turns = 3
		var soft := int(bm.estimate_damage(bm.hero, foe, 2, bm.hero.grid_cell)["damage"])
		var reach := bm.compute_skill_aoe_cells(2, bm.hero.grid_cell, Vector2i(1, 0), Vector2i(8, 5))
		await cast.call(2, inst)
		var shoved := [foe.grid_cell, bm.dummies[1].grid_cell]
		check.call(shoved == [Vector2i(10, 5), Vector2i(11, 5)] and soft > iron_plain and foe.mianjin + foe.mianjin_turns == 0 and reach.size() == 6 and reach.has(Vector2i(9, 6)) and bm.phase != BattleManager.Phase.ANIMATING, "iron_palm_bursts_mianjin_%s" % how, "%s，%d → %d" % [shoved, iron_plain, soft])
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)
	# 虎爪手：两下扣死，停一回合；绵劲掉血掉死了，战斗照样往下走
	ms.learn("tiger_claw")
	ms.equip_skill("tiger_claw")
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99)
	bm.speed_mult = 2.0
	foe = bm.dummies[0]
	foe.max_hp = 99999
	bm.dummy_counter_mode = true
	for inst: bool in [false, true]:
		place.call()
		foe.pulse_locks = 0
		await cast.call(1, inst)
		var one := foe.pulse_locks == 1 and foe.stun_turns == 0
		await cast.call(1, inst)
		var locked := foe.pulse_locks == 0 and foe.stun_turns == 1
		var hero_hp := bm.hero.hp
		bm._execute_dummy_turn(foe, true)
		var idle := bm.hero.hp == hero_hp and foe.stun_turns == 0 and bm.active_unit == null and bm.phase == BattleManager.Phase.ATB_TICK
		check.call(one and locked and idle, "two_pulse_locks_stop_a_turn_%s" % ("instant" if inst else "animated"))
	# 真正的敌人回合也一样：扣死了停一下，演完接着走行动条
	foe.stun_turns = 1
	var stood_at := foe.grid_cell
	var skipped: Dictionary = await bm._execute_bandit_turn(foe, false)
	var skip_t := Time.get_ticks_msec()
	while bm.phase == BattleManager.Phase.ANIMATING and Time.get_ticks_msec() - skip_t < 5000:
		await tree.process_frame
	check.call(bool(skipped.get("skipped", false)) and foe.stun_turns == 0 and foe.grid_cell == stood_at and bm.phase == BattleManager.Phase.ATB_TICK, "locked_enemy_skips_real_turn")
	# 铁掌把人打死，绵劲照样引爆清掉
	ms.learn("iron_palm")
	bm.set_skill_slot(BattleManager.WUDANG_SKILLS["iron_palm"])
	for inst: bool in [false, true]:
		place.call()
		foe.is_alive = true
		foe.visible = true
		foe.min_hp = 0
		foe.hp = 1
		foe.mianjin = 3
		foe.mianjin_turns = 3
		await cast.call(2, inst)
		check.call(not foe.is_alive and foe.mianjin + foe.mianjin_turns == 0, "iron_palm_kill_still_bursts_%s" % ("instant" if inst else "animated"))
	foe.is_alive = true
	foe.visible = true
	place.call()
	foe.mianjin = 1
	foe.mianjin_turns = 2
	foe.hp = 1
	bm._execute_dummy_turn(foe, true)
	check.call(not foe.is_alive and bm.active_unit == null and bm.phase == BattleManager.Phase.ATB_TICK, "mianjin_kill_keeps_battle_going")
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)
	main_node.call("_enter_battle_immediate", true)
	check.call(bm.dummies.all(func(u: BattleUnit) -> bool: return u.mianjin + u.pulse_locks + u.stun_turns == 0), "marks_gone_in_next_battle")
	# 演到一半退出、再重开：姿势、位移、位置都要收回来
	bm.set_simulation_frozen(true)
	var turned := func() -> bool: return bm.hero.active_sheet == "taiji_b" and bm.hero.facing_row != BattleUnit.facing_dir_to_row(bm.hero.facing_dir)
	var pulled := func() -> bool: return bm.dummies[0]._lunge_offset != Vector3.ZERO
	var sliding := func() -> bool: return bm.dummies[0].grid_cell != Vector2i(8, 5) and bm.dummies[0].position.distance_to(BattleStage.grid_to_world(bm.dummies[0].grid_cell)) > 0.05
	for spec: Array in [["taiji_fist", turned], ["tiger_claw", pulled], ["iron_palm", sliding], ["wudang_fist", sliding]]:
		ms.learn(spec[0])
		bm.set_skill_slot(BattleManager.WUDANG_SKILLS[spec[0]])
		place.call()
		bm.dummies[0].max_hp = 99999
		bm.dummies[0].hp = 99999
		bm.hero.qi = bm.hero.max_qi
		bm._begin_hero_turn()
		bm.skill_cooldowns.fill(0)
		var aim := Vector2i(7, 3) if spec[0] == "taiji_fist" else Vector2i(8, 5) # 太极拳朝北打，起手侧身和朝向才不一样
		bm.execute_hero_skill(int(BattleManager.WUDANG_SKILLS[spec[0]]["index"]), aim, Vector2i(1, 0))
		var cast_t := Time.get_ticks_msec()
		while not (spec[1] as Callable).call() and Time.get_ticks_msec() - cast_t < 5000: # 等到正扭着、正拽着、正往后滑的时候再退
			await tree.process_frame
		var midway: bool = bm.phase == BattleManager.Phase.ANIMATING and (spec[1] as Callable).call()
		bm.exit_battle_immediate()
		var tidy := bm.hero.active_sheet == "walk" and bm.hero._lunge_offset == Vector3.ZERO and bm.hero.facing_row == BattleUnit.facing_dir_to_row(bm.hero.facing_dir) and bm.dummies.all(func(u: BattleUnit) -> bool: return u._lunge_offset == Vector3.ZERO)
		main_node.set("in_battle_mode", false)
		main_node.call("_enter_battle_immediate", true)
		bm.set_simulation_frozen(true)
		await tree.create_timer(0.3).timeout
		var home := bm.dummies.all(func(u: BattleUnit) -> bool: return u.position.distance_to(BattleStage.grid_to_world(u.grid_cell)) < 0.02)
		check.call(midway and tidy and home and bm.wudang_vfx.get_child_count() == 0, "mid_%s_exit_is_tidy" % spec[0], "演到一半 %s，收好 %s，归位 %s" % [midway, tidy, home])
	bm.exit_battle_immediate()
	main_node.set("in_battle_mode", false)
	# 换回剑法，后面的检查照旧
	ms.reset_to_showcase_state(false)

	# 12. 存档：装着的招读回来不变；没有装配、同一格装了两招、装了没学会的，都能补成每格一招
	ms.equip_skill("taiji_sword")
	ms.import_state(JSON.parse_string(JSON.stringify(ms.export_state())))
	check.call(ms.equipped_in_slot(slot) == "taiji_sword" and ms.equipped_skill_ids.size() == 6, "loadout_survives_save")
	var fixed := true
	for bad: Array in [[], ["taiji_sword", "sword_array_ult"], ["basic_thrust", "basic_thrust", "nope"]]:
		saved["equipped_skill_ids"] = bad
		ms.import_state(JSON.parse_string(JSON.stringify(saved)))
		var slots := ms.equipped_skill_ids.map(func(s: String) -> int: return ms.slot_of(s))
		fixed = fixed and slots == [0, 1, 2, 3, 4, 5]
	check.call(fixed, "odd_saves_get_one_move_per_slot", str(ms.equipped_skill_ids))
	ms.reset_to_starter_state(false)
	ms.learn_skill("taiji_sword")
	check.call(ms.equipped_skill_ids == ["taiji_sword"] and not bool(ms.equip_skill("basic_thrust")["ok"]), "first_move_fills_its_slot_unlearned_refused")

	if failures.is_empty():
		print("[WUDANG_SKILLS_VERIFY_PASS] All %d wudang skill checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[WUDANG_SKILLS_VERIFY_FAIL] %s" % ", ".join(failures))
		tree.quit(1)
