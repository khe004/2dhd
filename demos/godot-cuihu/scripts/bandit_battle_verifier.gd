class_name BanditBattleVerifier
extends RefCounted

## --verify-battle 的黑风寨劫匪小节（任务 #3）。由 main.gd 的 _run_verify_battle() 调用，
## 复用同一个 check 回调，所以通过数计入 [BATTLE_VERIFY_PASS] 的总数。
## 覆盖 STORY_OUTLINE.md 4.3 的三条建议断言：
##   ① AI 寻路不踏入已占格且攻毕朝向正确
##   ② 雷彪架招后正面 0.65×、侧 / 背照常 1.15× / 1.30×（不翻倍）
##   ③ 顶部行动顺序条顺位与 (ATB_MAX - atb) / max(1, spd) 一致


static func run(bm: BattleManager, check: Callable) -> void:
	var tree := bm.get_tree()

	# ---------------- 遭遇切换与小队数据
	bm.set_encounter(BattleManager.ENCOUNTER_BANDITS)
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	await tree.process_frame
	var ids: Array[String] = []
	for d in bm.dummies:
		ids.append(d.unit_id)
	check.call(bm.dummies.size() == 3 and ",".join(ids) == "heifeng_leibiao,heifeng_blade_01,heifeng_spear_01", "bandit_squad_three_units", str(ids))
	var lb := bm.dummies[0]
	var bl := bm.dummies[1]
	var sp := bm.dummies[2]
	check.call(lb.grid_cell == Vector2i(9, 5) and bl.grid_cell == Vector2i(8, 3) and sp.grid_cell == Vector2i(10, 7), "bandit_squad_start_cells")
	check.call(lb.max_hp == 760 and bl.max_hp == 430 and sp.max_hp == 400 and lb.spd == 116 and sp.spd == 124 and sp.base_move == 3, "bandit_squad_stats_from_json")
	var tex_ok := true
	for d in bm.dummies:
		var alb: Texture2D = d.sprite_mat.get_shader_parameter("albedo_tex")
		var q := d.sprite_mesh.mesh as QuadMesh
		if d.unit_kind != "bandit" or alb == null or alb.get_width() != 256 or absf(q.size.x - 64.0 * BattleUnit.PIXEL_SIZE) > 0.0001 or d.sprite_mesh.layers != WaterSystem.LAYER_ABOVE_WATER:
			tex_ok = false
	check.call(tex_ok, "bandit_sprites_pixel_density_and_layer1")

	# ---------------- 任务 #16 正式精灵与专属 OpenGL 法线断言
	var hero_walk_img: Image = TextureLoader.load_tex("swordsman_sheet.png").get_image()
	var hero_walk_nrm: Texture2D = TextureLoader.load_tex("swordsman_normal.png")
	var hero_combat_nrm: Texture2D = TextureLoader.load_tex("swordsman_combat_normal.png")
	var sheets_dim_ok := true
	var norms_dedicated_ok := true
	var alpha_mag_ok := true
	var distinct_silhouette_ok := true
	var foot_y_ok := true
	var portraits_and_imports_ok := true
	for d in bm.dummies:
		var sv := d.sprite_variant
		var w_tex := TextureLoader.load_tex("enemy_heifeng_%s_walk_sheet.png" % sv)
		var c_tex := TextureLoader.load_tex("enemy_heifeng_%s_combat_sheet.png" % sv)
		var wn_tex := TextureLoader.load_tex("enemy_heifeng_%s_walk_normal.png" % sv)
		var cn_tex := TextureLoader.load_tex("enemy_heifeng_%s_combat_normal.png" % sv)
		var p_tex := TextureLoader.load_tex("portrait_heifeng_%s.png" % sv)
		if w_tex == null or c_tex == null or w_tex.get_width() != 256 or w_tex.get_height() != 384 or c_tex.get_width() != 512 or c_tex.get_height() != 384:
			sheets_dim_ok = false
		if wn_tex == null or cn_tex == null or wn_tex == hero_walk_nrm or cn_tex == hero_combat_nrm:
			norms_dedicated_ok = false
		elif d._norm_walk != wn_tex or d._norm_combat != cn_tex or d.sprite_mat.get_shader_parameter("normal_tex") != wn_tex or wn_tex.get_size() != Vector2(256, 384) or cn_tex.get_size() != Vector2(512, 384):
			norms_dedicated_ok = false
		elif not wn_tex.resource_path.ends_with("enemy_heifeng_%s_walk_normal.png" % sv) or not cn_tex.resource_path.ends_with("enemy_heifeng_%s_combat_normal.png" % sv):
			norms_dedicated_ok = false
		if p_tex == null or p_tex.get_width() != 256 or p_tex.get_height() != 256:
			portraits_and_imports_ok = false
		for imp_raw in [
			"enemy_heifeng_%s_walk_sheet.png.import" % sv,
			"enemy_heifeng_%s_combat_sheet.png.import" % sv,
			"enemy_heifeng_%s_walk_normal.png.import" % sv,
			"enemy_heifeng_%s_combat_normal.png.import" % sv,
			"portrait_heifeng_%s.png.import" % sv,
		]:
			var imp_name: String = str(imp_raw)
			var imp_path: String = "res://assets/textures/" + imp_name
			if not FileAccess.file_exists(imp_path):
				portraits_and_imports_ok = false
				continue
			var imp_txt: String = FileAccess.get_file_as_string(imp_path)
			if not imp_txt.contains("compress/mode=0") or not imp_txt.contains("mipmaps/generate=false"):
				portraits_and_imports_ok = false
			if imp_name.contains("_normal.png.import") and not imp_txt.contains("compress/normal_map=1"):
				portraits_and_imports_ok = false
		for tex_raw in [w_tex, c_tex]:
			var tex: Texture2D = tex_raw as Texture2D
			if tex == null:
				alpha_mag_ok = false
				foot_y_ok = false
				continue
			var img: Image = tex.get_image()
			if img == null or img.is_empty():
				alpha_mag_ok = false
				foot_y_ok = false
				continue
			var tw: int = img.get_width()
			var th: int = img.get_height()
			var cw: int = tw / 4
			for r in range(4):
				for c in range(4):
					var max_y: int = -1
					for py in range(r * 96, (r + 1) * 96):
						for px in range(c * cw, (c + 1) * cw):
							var col: Color = img.get_pixel(px, py)
							if col.a > 0.02 and col.a < 0.98:
								alpha_mag_ok = false
							elif col.a >= 0.98:
								if py - r * 96 > max_y:
									max_y = py - r * 96
								if col.r > 0.82 and col.g < 0.24 and col.b > 0.82:
									alpha_mag_ok = false
								elif (0.5 * (col.r + col.b) - col.g) > 0.14 and (col.b - col.g) > 0.10:
									alpha_mag_ok = false
					if max_y < 91 or max_y > 93:
						foot_y_ok = false
		if w_tex != null and hero_walk_img != null:
			var w_img := w_tex.get_image()
			var diff_alpha := 0
			for py in range(96):
				for px in range(64):
					var ha := hero_walk_img.get_pixel(px, py).a > 0.5
					var ba := w_img.get_pixel(px, py).a > 0.5
					if ha != ba:
						diff_alpha += 1
			if diff_alpha < 80:
				distinct_silhouette_ok = false
	check.call(sheets_dim_ok, "bandit_formal_sheets_dimensions_256x384_512x384")
	check.call(norms_dedicated_ok, "bandit_dedicated_opengl_normals_loaded_and_matched")
	check.call(alpha_mag_ok, "bandit_formal_sheets_binary_alpha_and_zero_magenta")
	check.call(foot_y_ok, "bandit_formal_sheets_foot_y_locked_92")
	check.call(portraits_and_imports_ok, "bandit_portraits_256_and_lossless_no_mipmap_imports")
	check.call(distinct_silhouette_ok, "bandit_formal_sprites_non_hero_silhouette")
	# v2 头领体型断言：雷彪站立身高(r0c0)显著高于刀客(r0c0)与枪哨(r1c0本体，避开竖直枪尖)且肩宽更魁梧；头像框完整包住发髻
	var _measure_cell_bbox := func(img: Image, row: int, col: int, cw: int) -> Rect2i:
		var min_x := cw
		var max_x := -1
		var min_y := 96
		var max_y := -1
		for py in range(96):
			for px in range(cw):
				if img.get_pixel(col * cw + px, row * 96 + py).a >= 0.98:
					if px < min_x: min_x = px
					if px > max_x: max_x = px
					if py < min_y: min_y = py
					if py > max_y: max_y = py
		if max_x < min_x:
			return Rect2i()
		return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	var lb_w_img: Image = TextureLoader.load_tex("enemy_heifeng_leibiao_walk_sheet.png").get_image()
	var bl_w_img: Image = TextureLoader.load_tex("enemy_heifeng_blade_walk_sheet.png").get_image()
	var sp_w_img: Image = TextureLoader.load_tex("enemy_heifeng_spear_walk_sheet.png").get_image()
	var lb_r0: Rect2i = _measure_cell_bbox.call(lb_w_img, 0, 0, 64)
	var bl_r0: Rect2i = _measure_cell_bbox.call(bl_w_img, 0, 0, 64)
	var sp_r1: Rect2i = _measure_cell_bbox.call(sp_w_img, 1, 0, 64)
	var lb_boss_size_ok := lb_r0.size.y >= 85 and lb_r0.size.y >= bl_r0.size.y + 10 and lb_r0.size.y >= sp_r1.size.y + 10 and lb_r0.size.x >= bl_r0.size.x + 6
	var enc_json_txt := FileAccess.get_file_as_string("res://data/encounter_tables.json")
	var enc_parsed: Variant = JSON.parse_string(enc_json_txt)
	var lb_pr_ok := false
	if enc_parsed is Dictionary:
		for u_raw in ((enc_parsed as Dictionary).get("encounters", {}) as Dictionary).get("heifeng_bandits", {}).get("units", []):
			if u_raw is Dictionary and str((u_raw as Dictionary).get("id", "")) == "heifeng_leibiao":
				var pr: Array = (u_raw as Dictionary).get("portrait_region", [])
				if pr.size() == 4:
					var rx := int(pr[0]); var ry := int(pr[1]); var rw := int(pr[2]); var rh := int(pr[3])
					lb_pr_ok = rx >= 0 and ry >= 0 and rx + rw <= 64 and ry + rh <= 96 and ry <= lb_r0.position.y and ry + rh >= lb_r0.position.y + 32
	check.call(lb_boss_size_ok, "leibiao_v2_boss_height_and_width_above_mooks", "lb=%s bl=%s sp_body=%s" % [str(lb_r0.size), str(bl_r0.size), str(sp_r1.size)])
	check.call(lb_pr_ok, "leibiao_v2_portrait_region_covers_head", "lb_top=%d" % lb_r0.position.y)
	check.call(bm.hud.btn_encounter.text.contains("黑风寨") and bm.hud.lbl_battle_title.text.contains("黑风寨"), "bandit_hud_encounter_label", bm.hud.lbl_battle_title.text)

	# ---------------- ③ 行动顺序条
	bm.active_unit = null
	bm.phase = BattleManager.Phase.ATB_TICK
	bm.hero.atb = 300.0
	var order := bm.compute_turn_order(BattleManager.TURN_ORDER_SLOTS)
	var best_u: BattleUnit = null
	var best_t := INF
	for u in bm.all_units:
		if not u.is_alive: # 请下场的赵镖头不算
			continue
		var t := (BattleUnit.ATB_MAX - u.atb) / maxf(1.0, float(u.spd))
		if t < best_t:
			best_t = t
			best_u = u
	check.call(order.size() == BattleManager.TURN_ORDER_SLOTS and order[0] == best_u, "turn_order_first_matches_atb_formula", "first=%s expect=%s" % [order[0].unit_id, best_u.unit_id])
	var mono := true
	for i in range(1, 4):
		var a: BattleUnit = order[i - 1]
		var b: BattleUnit = order[i]
		if a == b and a.spd < 130:
			mono = false # 慢速单位不可能在别人之前连续行动两次
	check.call(mono and order.has(sp) and order.has(bm.hero), "turn_order_contains_all_sides")
	bm._refresh_hud_all()
	var bar_ids := bm.hud.turn_order_bar.get_slot_ids()
	check.call(bar_ids.size() == order.size() and bar_ids[0] == order[0].unit_id and bm.hud.turn_order_bar.entries[0]["tex"] != null, "turn_order_bar_hud_matches", str(bar_ids))
	bm.active_unit = sp
	var order_act := bm.compute_turn_order(4)
	check.call(order_act[0] == sp and order_act[1] != sp, "turn_order_active_unit_first")
	bm.active_unit = null

	# ---------------- 半透明描边底格
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.grid.clear_all_tiles()
	var base_state := bm.grid.get_rendered_tile_state(Vector2i(0, 0))
	var mat := bm.grid.get_tiles_material()
	check.call(base_state == BattleGrid.TileState.BASE_OUTLINE and bm.grid.get_visible_tile_count() == 0, "grid_base_outline_on_every_empty_cell", "state=%d" % base_state)
	check.call(float(mat.get_shader_parameter("fill_scale")) < 0.9 and float(mat.get_shader_parameter("base_rim_alpha")) <= 0.4, "grid_fill_translucent_params")
	bm._enter_move_mode()
	var move_state := bm.grid.get_rendered_tile_state(bm.hero.grid_cell + Vector2i(1, 0))
	check.call(move_state == BattleGrid.TileState.MOVE_BLUE, "grid_move_tiles_override_base", "state=%d" % move_state)

	# ---------------- ② 铁臂架招减伤公式
	bm.hero.qi_buff_turns = 0
	lb.set_facing_dir(Vector2i(-1, 0))
	var base := maxf(28.0, float(bm.hero.atk) * 1.0 - float(lb.def_stat) * 0.55)
	var e_front0 := int(bm.estimate_damage(bm.hero, lb, 0, Vector2i(8, 5))["damage"])
	lb.guard_turns = 2
	var e_front := int(bm.estimate_damage(bm.hero, lb, 0, Vector2i(8, 5))["damage"])
	var e_side := int(bm.estimate_damage(bm.hero, lb, 0, Vector2i(9, 4))["damage"])
	var e_back := int(bm.estimate_damage(bm.hero, lb, 0, Vector2i(10, 5))["damage"])
	check.call(e_front0 == int(round(base)) and e_front == int(round(base * 0.65)), "guard_front_reduction_0_65", "base=%.1f front=%d" % [base, e_front])
	check.call(e_side == int(round(base * 1.15)) and e_back == int(round(base * 1.30)), "guard_side_back_not_double_multiplied", "side=%d back=%d" % [e_side, e_back])
	lb.guard_turns = 0

	# ---------------- ① AI：P2 出招，不踏占位格，攻毕朝向目标
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(5, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	var no_overlap := true
	var facing_ok := true
	var any_hit := false
	var hp0 := bm.hero.hp
	for u in [bl, sp, lb]:
		var r: Dictionary = await bm._execute_bandit_turn(u, true)
		var occ := bm.get_occupied_cells(u)
		if occ.has(u.grid_cell):
			no_overlap = false
		var plan: Dictionary = r["plan"]
		if str(plan["skill_id"]) != "":
			var shape := str(EnemyAI.get_skill(str(plan["skill_id"])).get("shape", ""))
			if shape != "SELF":
				var aoe := EnemyAI.compute_shape_cells(shape, u.grid_cell, u.facing_dir)
				if u.facing_dir != plan["dir"] or not (aoe.has(bm.hero.grid_cell) or bool(r["knockback"])):
					facing_ok = false
				if int(r["damage"]) > 0:
					any_hit = true
	check.call(no_overlap, "bandit_ai_never_steps_into_occupied_cell")
	check.call(facing_ok and any_hit and bm.hero.hp < hp0, "bandit_ai_attacks_and_faces_target", "hp %d->%d" % [hp0, bm.hero.hp])

	# 刀客：从侧 / 背贴身时破甲（断浪劈属于雷彪），这里验证锁步刺减移动
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(5, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	lb.set_grid_cell(Vector2i(11, 2), true)
	bl.set_grid_cell(Vector2i(12, 8), true)
	sp.set_grid_cell(Vector2i(8, 5), true)
	var sp_plan := EnemyAI.plan_turn(sp, bm)
	check.call(str(sp_plan["skill_id"]) in ["spear_pin", "spear_thrust_2"] and BattleGrid.manhattan(sp_plan["move_to"], bm.hero.grid_cell) == 2, "spear_keeps_two_cell_line", "plan=%s to=%s" % [str(sp_plan["skill_id"]), str(sp_plan["move_to"])])
	await bm._execute_bandit_turn(sp, true)
	check.call(Statuses.layers(bm.hero, "root") == 1 and bm.hero.get_effective_move_range() == 3, "spear_pin_slows_hero_move", "move=%d" % bm.hero.get_effective_move_range())

	# 雷彪猛虎跳斩：跃至邻格 + 击退 1 格
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	lb.set_grid_cell(Vector2i(9, 5), true)
	bl.set_grid_cell(Vector2i(12, 2), true)
	sp.set_grid_cell(Vector2i(12, 8), true)
	lb.qi = 180
	var lp := EnemyAI.plan_turn(lb, bm)
	var leap_to: Vector2i = lp["leap_to"]
	check.call(str(lp["skill_id"]) == "tiger_leap_slam" and BattleGrid.manhattan(leap_to, bm.hero.grid_cell) == 1 and BattleGrid.manhattan(leap_to, Vector2i(9, 5)) in [2, 3], "leibiao_tiger_leap_plan", "to=%s" % str(leap_to))
	var hero_cell0 := bm.hero.grid_cell
	var hp1 := bm.hero.hp
	var lr: Dictionary = await bm._execute_bandit_turn(lb, true)
	var pushed: Vector2i = bm.hero.grid_cell - hero_cell0
	check.call(bool(lr["knockback"]) and BattleGrid.manhattan(pushed, Vector2i.ZERO) == 1 and hp1 - bm.hero.hp == int(lr["damage"]) and lb.qi == 135, "leibiao_tiger_leap_knockback_1_cell", "push=%s dmg=%d qi=%d" % [str(pushed), int(lr["damage"]), lb.qi])

	# 身后受阻：追加 15% 撞击伤
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(0, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	lb.set_grid_cell(Vector2i(4, 5), true)
	bl.set_grid_cell(Vector2i(12, 2), true)
	sp.set_grid_cell(Vector2i(12, 8), true)
	lb.qi = 180
	var bp := EnemyAI.plan_turn(lb, bm)
	var br: Dictionary = await bm._execute_bandit_turn(lb, true)
	var est_b := EnemyAI.estimate_enemy_damage(lb, bm.hero, "tiger_leap_slam", lb.grid_cell)
	check.call(str(bp["skill_id"]) == "tiger_leap_slam" and bool(br["blocked"]) and bm.hero.grid_cell == Vector2i(0, 5) and int(br["damage"]) == int(est_b["damage"]) + int(round(float(est_b["base"]) * 0.15)), "leibiao_blocked_knockback_bonus_15pct", "dmg=%d" % int(br["damage"]))

	# P1 保命架招
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(5, 5), true)
	lb.hp = 250
	lb.qi = 180
	var gp := EnemyAI.plan_turn(lb, bm)
	await bm._execute_bandit_turn(lb, true)
	var gdist := BattleGrid.manhattan(lb.grid_cell, bm.hero.grid_cell)
	check.call(str(gp["tier"]) == "P1" and str(gp["skill_id"]) == "iron_guard_stance" and lb.guard_turns == 2 and lb.hp == 370 and gdist >= 1 and gdist <= 2, "leibiao_p1_guard_stance_at_low_hp", "hp=%d dist=%d" % [lb.hp, gdist])
	check.call(lb.facing_dir == BattleManager._dominant_cardinal(bm.hero.grid_cell - lb.grid_cell) and absf(lb.get_atk_buff_mult() - 1.15) < 0.001, "leibiao_guard_faces_target_and_atk_buff")

	# P4 逼近调息
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(0, 0), true)
	bl.set_grid_cell(Vector2i(12, 8), true)
	bl.qi = 30
	var p4 := EnemyAI.plan_turn(bl, bm)
	var d_before := BattleGrid.manhattan(bl.grid_cell, bm.hero.grid_cell)
	await bm._execute_bandit_turn(bl, true)
	check.call(str(p4["tier"]) == "P4" and bl.qi == 50 and BattleGrid.manhattan(bl.grid_cell, bm.hero.grid_cell) == d_before - 4, "bandit_p4_approach_and_rest_qi", "qi=%d" % bl.qi)

	# 动画回合能完整播完并回到 ATB
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(5, 5), true)
	bm.speed_mult = 2.0
	bm._execute_bandit_turn(bl, false)
	var waited := 0
	while bm.phase == BattleManager.Phase.ANIMATING and waited < 600:
		await tree.process_frame
		waited += 1
	check.call(bm.phase == BattleManager.Phase.ATB_TICK and bm.active_unit == null and bl.active_sheet == "walk", "bandit_animated_turn_completes", "frames=%d" % waited)
	bm.speed_mult = 1.0

	# 雷彪黑风断浪劈：从背后命中附破甲 10%，防御实际下降；主角两次行动后过期
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	lb.set_grid_cell(Vector2i(5, 5), true)
	bl.set_grid_cell(Vector2i(12, 2), true)
	sp.set_grid_cell(Vector2i(12, 8), true)
	lb.qi = 0
	var def0 := bm.hero.get_effective_def()
	var rc: Dictionary = await bm._execute_bandit_turn(lb, true)
	var shred_ok := str(rc["plan"]["skill_id"]) == "iron_arm_cleave" and bm.hero.armor_shred_turns == 2 and bm.hero.get_effective_def() < def0
	bm._finish_hero_turn()
	var still := bm.hero.armor_shred_turns > 0
	bm.phase = BattleManager.Phase.PLAYER_TURN
	bm._finish_hero_turn()
	check.call(shred_ok and still and bm.hero.armor_shred_turns == 0, "leibiao_cleave_flank_armor_shred", "skill=%s def %.1f->%.1f" % [str(rc["plan"]["skill_id"]), def0, bm.hero.get_effective_def()])

	# 架招中受击：闪白结束后仍保持金色描边
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm._apply_guard_stance(lb, EnemyAI.get_skill("iron_guard_stance"))
	lb.apply_damage(5, false, bm.hero.position)
	await tree.create_timer(0.35).timeout
	var glow: Variant = lb.sprite_mat.get_shader_parameter("qi_glow_strength")
	check.call(glow != null and absf(float(glow) - 0.55) < 0.001, "guard_rim_survives_hit_flash", "glow=%s" % str(glow))

	# 敌人动画途中按 R 重开 / 按 N 切遭遇：旧协程作废，不会改写回合状态或访问已释放单位
	bm.restart_battle(true)
	_solo(bm)
	bm.set_simulation_frozen(true)
	bm.hero.set_grid_cell(Vector2i(3, 5), true)
	bl.set_grid_cell(Vector2i(10, 5), true)
	bm._execute_bandit_turn(bl, false)
	for _i in range(6):
		await tree.process_frame
	bm.cycle_encounter()
	var n_blocked := bm.current_encounter == BattleManager.ENCOUNTER_BANDITS
	bm.restart_battle(true)
	_solo(bm)
	for _i in range(90):
		await tree.process_frame
	check.call(n_blocked and bm.phase == BattleManager.Phase.PLAYER_TURN and bm.active_unit == bm.hero, "bandit_turn_cancelled_by_restart", "phase=%d" % bm.phase)
	bm._execute_bandit_turn(bm.dummies[1], false)
	for _i in range(6):
		await tree.process_frame
	bm.set_encounter(BattleManager.ENCOUNTER_TRAINING)
	for _i in range(90):
		await tree.process_frame
	var cancel_ok := bm.phase == BattleManager.Phase.PLAYER_TURN and bm.dummies[0].unit_kind == "dummy"
	bm.set_encounter(BattleManager.ENCOUNTER_BANDITS)
	bm.set_simulation_frozen(true)
	lb = bm.dummies[0]
	bl = bm.dummies[1]
	sp = bm.dummies[2]
	check.call(cancel_ok and lb.unit_kind == "bandit", "bandit_turn_cancelled_by_encounter_switch", "phase=%d" % bm.phase)

	# 胜利条件与重开
	for d in bm.dummies:
		d.apply_damage(9999, true, bm.hero.position)
	bm._finish_hero_turn()
	check.call(bm.phase == BattleManager.Phase.VICTORY and bm.hud.result_sub_lbl.text.contains("黑风寨"), "bandit_victory_banner", bm.hud.result_sub_lbl.text)
	await tree.create_timer(0.9).timeout
	check.call(not bm.dummies[0].visible, "bandit_defeat_fall_hides_unit")
	bm.restart_battle(true)
	_solo(bm)
	check.call(bm.dummies[0].is_alive and bm.dummies[0].visible and bm.dummies[0].hp == 760 and bm.dummies[0].sprite_mesh.rotation.z == 0.0, "bandit_restart_restores_squad")

	# 切回演武木桩，后续检查和退出流程不受影响
	bm.set_simulation_frozen(false)
	bm.set_encounter(BattleManager.ENCOUNTER_TRAINING)
	check.call(bm.dummies.size() == 3 and bm.dummies[0].unit_kind == "dummy" and bm.dummies[0].grid_cell == Vector2i(8, 5), "encounter_switch_back_to_training")


## 这套只试敌人对主角一个人的打法，赵镖头先请下场（他的在 ally_verify.gd）
static func _solo(bm: BattleManager) -> void:
	for al in bm.allies:
		al.is_alive = false
		al.visible = false
