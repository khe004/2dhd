class_name DialogueWorldVerify
extends RefCounted

## 看板 #5 自动化无头门禁：--verify-dialogue-world
## 校验 JSON Schema/引用/45字上限、3 名 NPC 对话与任务闭环、T01↔T02 切图与碰撞围栏、
## T02 像素密度合规、解耦遭遇战桥接与切图节点零泄漏。

static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[DW_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[DW_FAIL] " + msg)
			failures.append(msg)

	var player: PlayerController = main_node.player
	var hud: CuihuHUD = main_node.hud
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var bm: BattleManager = main_node.battle_manager
	var router: WorldRouter = main_node.world_router
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager

	# 1. Core subsystems & JSON schema / reference / <=45-char validation
	check.call(router != null and dq != null, "subsystems_initialized")
	var reg_errs := router.validate_data()
	check.call(reg_errs.is_empty(), "world_regions_json_v3_valid", str(reg_errs))
	var dq_errs := dq.validate_data()
	check.call(dq_errs.is_empty(), "dialogues_and_quests_json_valid_le45", str(dq_errs))

	# Verify 3 NPC sheets & OpenGL normals are 256x384
	var sprites_ok := true
	for base_n in ["npc_zhou", "npc_envoy", "npc_zhao"]:
		var s := TextureLoader.load_tex(base_n + "_sheet.png")
		var n := TextureLoader.load_tex(base_n + "_normal.png")
		if s == null or n == null or s.get_width() != 256 or s.get_height() != 384 or n.get_width() != 256 or n.get_height() != 384:
			sprites_ok = false
	check.call(sprites_ok, "three_npc_sprites_and_normals_256x384")

	# 2. T01 NPC spawning, Layer 1 compliance, west road portal
	check.call(dq.active_npc_entries.size() == 7, "t01_spawns_all_npcs", str(dq.active_npc_entries.map(func(e: Dictionary) -> String: return str(e["npc_id"]))))
	var npc_visuals_ok := true
	for entry in dq.active_npc_entries:
		var nd: Node3D = entry["node"]
		var mi := nd.get_node_or_null("NPCSprite") as MeshInstance3D
		if mi == null or mi.layers != WaterSystem.LAYER_ABOVE_WATER:
			npc_visuals_ok = false
		elif not (mi.mesh as QuadMesh).size.is_equal_approx(Vector2(1.12, 1.68)):
			npc_visuals_ok = false
		elif absf(mi.position.y - PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE) > 0.001:
			npc_visuals_ok = false
	check.call(npc_visuals_ok, "t01_npcs_00175_foot92_layer1")

	var west_portal_area := main_node.get_node_or_null("T01WestPortalRoot/PortalArea3D_ToHeifeng") as Area3D
	check.call(west_portal_area != null and west_portal_area.collision_layer == 0 and VillageGround.walk_height(Vector2(west_portal_area.position.x, west_portal_area.position.z)) > 0.0, "t01_portal_area3d_on_west_road", str(west_portal_area.position if west_portal_area else Vector3.ZERO))

	# 3. E-key & prompt arbitration: zero interference with T01 tea stool & explore dummy
	player.set_pose(Vector3(2.96, 1.40, -1.35), 2, 0)
	await tree.physics_frame
	await tree.process_frame
	check.call(player.has_native_prompt() and hud.prompt_panel.visible and hud.prompt_label.text.contains("饮茶"), "arbitration_yields_to_tea_stool", hud.prompt_label.text)

	player.set_pose(Vector3(0.55, 0.72, 0.92), 1, 0)
	await tree.physics_frame
	await tree.process_frame
	check.call(player.has_native_prompt() and hud.prompt_panel.visible and hud.prompt_label.text.contains("演武"), "arbitration_yields_to_explore_dummy", hud.prompt_label.text)

	# 4. NPC #2 (门派接引人 清风使) multi-page dialogue & sect coordinates marking
	player.set_pose(Vector3(2.15, 0.75, 1.15), 2, 0)
	await tree.physics_frame
	await tree.process_frame
	var near_envoy := dq.get_nearest_interactable()
	check.call(str(near_envoy.get("id", "")) == "npc_sect_envoy" and hud.prompt_label.text.contains("清风使"), "proximity_detects_sect_envoy", hud.prompt_label.text)
	check.call(dq.try_interact_nearby(true) and dq.is_dialogue_open and dq.active_dialogue_id == "dlg_envoy_intro", "envoy_dialogue_opens")
	check.call(dq.select_choice(0) and dq.active_dialogue_node_id == "n_wudang", "envoy_branch_views_wudang_info")
	dq.advance_dialogue() # -> n_luoyang
	check.call(dq.active_dialogue_node_id == "n_luoyang", "envoy_linear_advances_to_how_they_choose")
	dq.advance_dialogue() # -> n_others
	check.call(dq.select_choice(0) and dq.world_sects_marked, "envoy_marks_world_sect_coords")
	dq.advance_dialogue() # close
	check.call(not dq.is_dialogue_open and dq.get_quest_status("q_sect_waypoints") == DialogueQuestManager.QuestStatus.COMPLETED, "envoy_dialogue_closes_and_records_guide")

	# 5. NPC #1 (武馆教头 周铁拳) branch choices & accepting [悬赏] 肃清黑风官道
	player.set_pose(Vector3(3.95, 1.40, -2.45), 2, 0)
	await tree.physics_frame
	await tree.process_frame
	var near_zhou := dq.get_nearest_interactable()
	check.call(str(near_zhou.get("id", "")) == "npc_master_zhou" and hud.prompt_label.text.contains("周铁拳"), "proximity_detects_master_zhou_upper_layer", hud.prompt_label.text)
	var guided_dummy := {"fired": false}
	dq.guide_dummy_requested.connect(func(): guided_dummy["fired"] = true)
	check.call(dq.try_interact_nearby(true) and dq.active_dialogue_id == "dlg_zhou_intro", "zhou_intro_dialogue_opens")
	check.call(dq.select_choice(0) and bool(guided_dummy["fired"]), "zhou_branch1_guides_dummy")
	dq.advance_dialogue() # close
	# Reopen and accept bounty quest (choice index 1)
	check.call(dq.open_dialogue_for_npc("npc_master_zhou") and dq.select_choice(1), "zhou_branch2_accepts_bounty")
	check.call(dq.get_quest_status("q_bounty_heifeng_road") == DialogueQuestManager.QuestStatus.ACTIVE and dq.get_quest_step_index("q_bounty_heifeng_road") == 0, "bounty_quest_active_step0")
	check.call(dq.tracker_title_lbl.text.contains("肃清黑风官道"), "quest_tracker_displays_bounty", dq.tracker_title_lbl.text)
	dq.advance_dialogue() # close

	# 6. O-key Quest Journal modal toggle (physical_keycode) & J-key sword attack non-conflict
	var ev_j := InputEventKey.new()
	ev_j.pressed = true
	ev_j.physical_keycode = KEY_J
	ev_j.keycode = KEY_J
	var pages: MenuPages = main_node.get("menu_pages")
	var dq_consumed_j := dq.handle_input(ev_j)
	check.call(not dq_consumed_j and not pages.is_open, "j_key_not_intercepted_by_quest_page")
	player.set_pose(Vector3(1.65, 0.75, 1.32), 2, 0)
	player._unhandled_input(ev_j)
	check.call(player.state == PlayerController.State.SKILL_SLASH, "j_key_triggers_player_sword_slash", player.get_state_name())
	player.set_pose(Vector3(1.65, 0.75, 1.32), 2, 0)

	SaveVerify._press(main_node, KEY_O)
	check.call(pages.current == "quest" and player.controls_locked, "o_key_physical_keycode_opens_quest_page_and_locks_player")
	pages.quest_page.set_tab(1)
	await tree.process_frame
	await tree.process_frame
	var heard := InkUIVerify._text(pages.quest_page.stage).replace("\n", "")
	check.call(router.sect_summaries.size() >= 5 and router.sect_summaries.all(func(s: Dictionary) -> bool: return heard.contains(str(s["name"]).get_slice("（", 0))), "places_tab_lists_every_sect", heard.left(60))
	SaveVerify._press(main_node, KEY_O)
	check.call(not pages.is_open and not player.controls_locked, "o_key_closes_quest_page_and_unlocks_player")
	check.call(hud.icon_bar.buttons.has("quest"), "hud_icon_bar_lists_quest")

	# 7. T01 -> T02 WorldRouter transition via West Portal
	var baseline_main_children := main_node.get_child_count()
	player.set_pose(Vector3(-43.0, 0.67, -3.2), 3, 0)
	await tree.physics_frame
	await tree.process_frame
	var near_portal := dq.get_nearest_interactable()
	check.call(str(near_portal.get("type", "")) == "portal" and str(near_portal.get("id", "")) == "portal_to_heifeng", "t01_west_portal_proximity_detected", str(near_portal.get("prompt", "")))

	check.call(dq.try_interact_nearby(true) and router.current_region_id == "W00_world_map", "portal_leads_to_the_world_map") # 出村先上大路，走到山口再进官道
	router.travel_to("T02_heifeng_road_proto", "from_east", true)
	await tree.physics_frame
	await tree.process_frame

	check.call(router.current_region_id == "T02_heifeng_road_proto" and router.active_region_node != null, "arrived_in_t02_heifeng_road")
	check.call(player.position.distance_to(Vector3(14.5, 0.65, 1.8)) < 0.05 and player.facing_row == 1, "t02_east_spawn_pos_and_facing", "pos=%s row=%d" % [str(player.position), player.facing_row])
	check.call(atmo.get_season_name() == "SPRING" and atmo.get_weather_name() == "MISTY", "t02_atmosphere_synced_calendar_misty", "%s/%s" % [atmo.get_season_name(), atmo.get_weather_name()])
	if main_node.audio_manager != null:
		check.call(main_node.audio_manager.resolved_region_id == "zhongyuan", "t02_audio_region_synced_zhongyuan", main_node.audio_manager.resolved_region_id)
	check.call(dq.get_quest_step_index("q_bounty_heifeng_road") == 1, "quest_auto_advanced_on_t02_entry", "step=%d" % dq.get_quest_step_index("q_bounty_heifeng_road"))
	check.call(dq.active_npc_entries.size() == 1 and str(dq.active_npc_entries[0]["npc_id"]) == "npc_escort_zhao", "t02_spawns_only_zhao_biaotou")

	# Verify T01 native dummy does NOT leak into T02 at (-0.08, 0.65, 0.86)
	player.set_pose(Vector3(-0.08, 0.65, 0.86), 0, 0)
	await tree.physics_frame
	check.call(not player.is_near_explore_dummy() and not player.has_native_prompt(), "t01_native_interacts_disabled_in_t02")

	# 8. T02 Pixel Density Audit (0 violations at 0.0175 m/px & 0 linear materials!)
	var t02_report := PixelDensityAudit.collect(router.active_region_node)
	var t02_px_bad := 0
	for k in t02_report.keys():
		var ratio := float((t02_report[k] as Dictionary)["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			print("[DW_FAIL] T02 pixel density violation: %s ratio=%.2fx" % [k, ratio])
			t02_px_bad += 1
	var t02_linear_bad: int = main_node._count_linear_filtered_world_mats(router.active_region_node)
	check.call(t02_report.size() >= 6 and t02_px_bad == 0 and t02_linear_bad == 0, "t02_pixel_density_and_nearest_zero_violations", "mats=%d px_bad=%d lin_bad=%d" % [t02_report.size(), t02_px_bad, t02_linear_bad])

	# 9. T02 3D Collision Fences & Wagon/Roadblock Colliders
	var north_end: Vector3 = await main_node._push_direction(Vector3(0.0, 0.65, -0.45), Vector2(0.0, -1.0), 28)
	check.call(north_end.z >= -0.82, "t02_collision_north_cliff_wall", "z=%.3f" % north_end.z)

	var south_end: Vector3 = await main_node._push_direction(Vector3(0.0, 0.65, 3.85), Vector2(0.0, 1.0), 28)
	check.call(south_end.z <= 4.22, "t02_collision_south_river_fence", "z=%.3f" % south_end.z)

	var east_end: Vector3 = await main_node._push_direction(Vector3(16.05, 0.65, 1.80), Vector2(1.0, 0.0), 28)
	check.call(east_end.x <= 16.52, "t02_collision_east_cap", "x=%.3f" % east_end.x)

	var west_end: Vector3 = await main_node._push_direction(Vector3(-16.05, 0.65, 1.50), Vector2(-1.0, 0.0), 28)
	check.call(west_end.x >= -16.52, "t02_collision_west_cap", "x=%.3f" % west_end.x)

	var wagon_end: Vector3 = await main_node._push_direction(Vector3(-2.90, 0.65, 0.15), Vector2(-1.0, 0.0), 28)
	check.call(wagon_end.x >= -3.65, "t02_collision_overturned_wagon", "x=%.3f" % wagon_end.x)

	var rb_end: Vector3 = await main_node._push_direction(Vector3(1.75, 0.65, 2.20), Vector2(-1.0, 0.0), 28)
	check.call(rb_end.x >= 1.10, "t02_collision_active_roadblock", "x=%.3f" % rb_end.x)

	# West Luoyang Signpost：洛阳城（任务 #12）接入后，西端路碑通到大地图上的大路；到了以后再回到 T02 西端继续后面的检查
	player.set_pose(Vector3(-15.70, 0.65, 1.50), 1, 0)
	await tree.physics_frame
	await tree.process_frame
	var west_ok := dq.try_interact_nearby(true) and router.current_region_id == "W00_world_map"
	router.travel_to("T02_heifeng_road_proto", "from_west", true)
	await tree.physics_frame
	await tree.process_frame
	check.call(west_ok and router.current_region_id == "T02_heifeng_road_proto", "t02_west_luoyang_signpost_works", router.current_region_id)

	# 10. NPC #3 (遇险镖师 赵镖头) pre-battle distress dialogue
	player.set_pose(Vector3(-2.20, 0.65, 0.70), 1, 0)
	await tree.physics_frame
	await tree.process_frame
	check.call(dq.try_interact_nearby(true) and dq.active_dialogue_id == "dlg_zhao_distress", "zhao_pre_battle_distress_dialogue")
	dq.select_choice(0) # "我这就去击退劫匪"
	dq.advance_dialogue() # close

	# 11. Decoupled encounter_triggered(encounter_id) -> Battle Victory -> Quest Turn-in Loop!
	var enc_captured := {"id": ""}
	router.encounter_triggered.connect(func(eid: String, _meta: Dictionary): enc_captured["id"] = eid)
	player.set_pose(Vector3(1.65, 0.65, 1.90), 1, 0)
	await tree.physics_frame
	await tree.process_frame
	var near_enc := dq.get_nearest_interactable()
	check.call(str(near_enc.get("type", "")) == "encounter" and str(near_enc.get("id", "")) == "enc_bandit_heifeng_squad", "t02_roadblock_encounter_detected")
	# Trigger encounter via WorldRouter (bridges into #3 Heifeng Bandit Squad!)
	router.trigger_encounter("enc_bandit_heifeng_squad")
	# Note: main.gd uses immediate battle entry during verify mode
	bm.set_simulation_frozen(true)
	await tree.process_frame
	check.call(str(enc_captured["id"]) == "enc_bandit_heifeng_squad" and main_node.in_battle_mode and not router.active_region_node.visible, "encounter_signal_emitted_and_battle_entered")

	# Verify #5 <-> #3 integration: battlefield MUST spawn the 3 real Heifeng bandits!
	var bandit_ids: Array[String] = []
	var all_bandits := true
	for d in bm.dummies:
		bandit_ids.append(d.unit_id)
		if d.unit_kind != "bandit":
			all_bandits = false
	check.call(
		bm.current_encounter == BattleManager.ENCOUNTER_BANDITS
		and bm.dummies.size() == 3
		and all_bandits
		and ",".join(bandit_ids) == "heifeng_leibiao,heifeng_blade_01,heifeng_spear_01"
		and bm.hud.lbl_battle_title.text.contains("黑风寨"),
		"t02_encounter_spawns_3_heifeng_bandits",
		"enc=%s units=%s title=%s" % [bm.current_encounter, str(bandit_ids), bm.hud.lbl_battle_title.text]
	)

	# Defeat battle enemies -> exit battle -> verify roadblock cleared & quest READY_TURNIN!
	for d in bm.dummies:
		d.apply_damage(9999, true, bm.hero.position)
	bm._check_battle_end()
	check.call(bm.phase == BattleManager.Phase.VICTORY, "encounter_battle_reaches_victory")
	var gs0: GameStateStore = main_node.game_state
	var mp_before_win := gs0.martial_points
	main_node._exit_battle_immediate()
	await tree.process_frame
	check.call(gs0.martial_points - mp_before_win == 40 and dq.toast_lbl.text.contains("武学点 +40") and dq._toast_queue.any(func(t: String) -> bool: return t.contains("复命")), "leibiao_first_win_pays_and_toast_waits_its_turn", "mp+%d 「%s」 %s" % [gs0.martial_points - mp_before_win, dq.toast_lbl.text, dq._toast_queue])
	EnemyAI.grant_encounter_victory_rewards(BattleManager.ENCOUNTER_BANDITS, gs0)
	check.call(gs0.martial_points - mp_before_win == 40, "leibiao_pays_only_once")
	var firsts := {"wudang_arena_tiebi": 20, "wudang_arena_shuangdao": 20, "wudang_spar_disciple": 20, "wudang_spar_array": 20, "wudang_spar_song": 40, "wudang_arena_heipao": 40}
	check.call(firsts.keys().all(func(e: String) -> bool: return int(EnemyAI.get_encounter(e)["victory_rewards"]["first_victory"]["martial_points"]) == firsts[e]), "named_rivals_pay_on_first_win")
	dq._process(5.0)
	check.call(dq.toast_panel.visible and dq.toast_lbl.text.contains("复命"), "queued_toast_shows_after_reward", dq.toast_lbl.text)
	check.call(not main_node.in_battle_mode and router.active_region_node.visible and bm.current_encounter == BattleManager.ENCOUNTER_TRAINING, "battle_exit_restores_t02_and_training_encounter")
	check.call(router.is_encounter_cleared("enc_bandit_heifeng_squad") and not router.active_region_script_ref.roadblock_visual_root.visible, "encounter_victory_clears_t02_roadblock")
	check.call(dq.get_quest_status("q_bounty_heifeng_road") == DialogueQuestManager.QuestStatus.READY_TURNIN, "encounter_victory_advances_quest_ready_turnin")

	# Turn in quest to Zhao Biaotou -> verify COMPLETED & rewards granted directly to /root/GameState (single source of truth)!
	var gs: GameStateStore = main_node.get_node_or_null("/root/GameState") as GameStateStore
	var mp_before_turnin := gs.martial_points if gs != null else dq.martial_points
	var ag_before_turnin := gs.silver if gs != null else dq.silver
	var mor_before_turnin := gs.morality if gs != null else dq.morality
	player.set_pose(Vector3(-2.20, 0.65, 0.70), 1, 0)
	await tree.physics_frame
	await tree.process_frame
	check.call(dq.try_interact_nearby(true) and dq.active_dialogue_id == "dlg_zhao_victory", "zhao_post_battle_victory_dialogue")
	check.call(dq.select_choice(0) and dq.get_quest_status("q_bounty_heifeng_road") == DialogueQuestManager.QuestStatus.COMPLETED, "bounty_quest_completed_on_turnin")
	check.call(
		gs != null
		and dq.martial_points == gs.martial_points and gs.martial_points - mp_before_turnin == 60
		and dq.silver == gs.silver and gs.silver - ag_before_turnin == 180
		and dq.morality == gs.morality and gs.morality - mor_before_turnin == 8
		and gs.inventory_items.has("威远镖局举荐信") and dq.inventory_items.has("威远镖局举荐信"),
		"bounty_rewards_granted",
		"mp=%d(+%d) ag=%d(+%d) mor=%d(+%d)" % [
			dq.martial_points, (gs.martial_points - mp_before_turnin) if gs != null else 0,
			dq.silver, (gs.silver - ag_before_turnin) if gs != null else 0,
			dq.morality, (gs.morality - mor_before_turnin) if gs != null else 0,
		]
	)
	dq.advance_dialogue() # close

	# 12. T02 -> T01 return portal + zero leaked nodes & full restoration
	player.set_pose(Vector3(15.65, 0.65, 1.80), 2, 0)
	await tree.physics_frame
	await tree.process_frame
	var near_ret := dq.get_nearest_interactable()
	check.call(str(near_ret.get("id", "")) == "portal_return_hub", "t02_east_return_portal_detected")
	check.call(dq.try_interact_nearby(true) and router.current_region_id == "W00_world_map", "portal_returns_to_the_world_map")
	router.travel_to("T01_watertown_proto", "from_west_road", true)
	await tree.physics_frame
	await tree.process_frame

	check.call(router.current_region_id == "T01_watertown_proto" and router.active_region_node == null, "returned_to_t01_and_freed_t02_node")
	check.call(main_node.get_node_or_null("Region_T02_HeifengRoad") == null and atmo.region_world_materials == main_node.village_mats["world_materials"], "t02_cleanup_zero_node_and_material_leak")
	check.call(player.position.distance_to(Vector3(-42.6, 0.67, 1.3)) < 0.05 and player.facing_row == 2, "t01_return_spawn_pos_and_facing", "pos=%s row=%d" % [str(player.position), player.facing_row])
	var col_l1 := main_node.get_node_or_null("SceneCollisions/Layer1_Lower") as StaticBody3D
	check.call(col_l1 != null and col_l1.collision_layer == CollisionBuilder.LAYER_LOWER, "t01_collisions_restored")
	check.call(atmo.get_season_name() == "SPRING" and atmo.get_weather_name() == "CLEAR", "t01_atmosphere_restored_clear")
	if main_node.audio_manager != null:
		check.call(main_node.audio_manager.resolved_region_id == "jiangnan", "t01_audio_region_restored_jiangnan", main_node.audio_manager.resolved_region_id)
	check.call(dq.resolve_dialogue_id_for_npc("npc_master_zhou") == "dlg_zhou_done", "zhou_dialogue_reflects_completed_bounty")

	# Extra roundtrip T01 -> T02 -> T01 to prove zero child count leak across repeated switches
	router.travel_to("T02_heifeng_road_proto", "from_east", true)
	await tree.process_frame
	router.travel_to("T01_watertown_proto", "from_west_road", true)
	await tree.process_frame
	var final_main_children := main_node.get_child_count()
	check.call(final_main_children == baseline_main_children, "repeated_roundtrip_zero_node_leak", "before=%d after=%d" % [baseline_main_children, final_main_children])

	if failures.is_empty():
		print("[DW_VERIFY_PASS] All %d dialogue-world checks passed!" % int(stats["passed"]))
		await tree.process_frame
		tree.quit(0)
	else:
		for f in failures:
			push_error("[DW_VERIFY_FAIL] " + f)
		print("[DW_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), int(stats["passed"])])
		await tree.process_frame
		tree.quit(1)
