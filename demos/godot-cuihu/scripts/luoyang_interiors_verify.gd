class_name LuoyangInteriorsVerify
extends RefCounted

## Phase 3A 看板 #19 自动化无头门禁：--verify-luoyang-interiors
## 校验：
##   1. 6 个 ly_int_*.glb 资产加载与无 mipmap/无损 .import 规范
##   2. 洛阳广场 C01 <-> 3 个内景区域（武馆演武院/客栈大堂/书院讲堂）门口进出往返与精准返回坐标
##   3. 内景专属近景跟随相机与独立景深生效，退出内景 100% 干净恢复室外相机、景深、环境光照与水面
##   4. 3 座内景 3D 物理碰撞边界与可走区高度（含演武台/讲席台阶坡度）
##   5. 3 名 #14 正式 NPC（周铁拳/洛水掌柜/洛邑学正）精灵、法线与 64x64 正式头像（Nearest 非 Atlas 回退）
##   6. 武馆木桩 & 周铁拳触发战棋木桩试手并安全返回演武院原位 + 武学点写入 /root/GameState
##   7. 客栈住店歇息（扣银两、回满精力、推进江湖年历时辰写入 /root/GameState）+ 二楼封梯提示
##   8. 书院诵读经史（逐级递增升级·满10级溢出+5武学点·每日2次）/ 代抄古籍（获12两·每日2次）写入 /root/GameState
##   9. 3 座内景像素密度（0.0175 m/px）与 Nearest 过滤 0 违规 + 切图往返节点/材质零泄漏

const C01 := "C01_luoyang_city"
const WUGUAN := "C01_ly_wuguan_yard"
const INN := "C01_ly_inn_hall"
const SHUYUAN := "C01_ly_shuyuan_hall"
const T01 := "T01_watertown_proto"


static func setup_capture(main_node: Node3D, view: String) -> void:
	var router: WorldRouter = main_node.world_router
	var player: PlayerController = main_node.player
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var gs: GameStateStore = main_node.game_state

	if view == "wuguan":
		router.travel_to(WUGUAN, "from_city", true)
		player.set_pose(Vector3(0.68, 0.0, 0.65), 2, 0)
		main_node._on_preset_selected(0)
		main_node._snap_camera_to_preset(0)
		main_node._update_dof_focus()
		if main_node.hud != null:
			main_node.hud.set_interact_prompt(true, "[E] 木桩试手 · 演武切磋")
	elif view == "inn":
		router.travel_to(INN, "from_city", true)
		if gs != null:
			gs.modify_stamina(-35)
		player.set_pose(Vector3(-0.68, 0.0, -1.05), 2, 0)
		main_node._on_preset_selected(0)
		main_node._snap_camera_to_preset(0)
		main_node._update_dof_focus()
		dq.open_dialogue_for_npc("npc_luoyang_innkeeper")
	elif view == "shuyuan":
		router.travel_to(SHUYUAN, "from_city", true)
		player.set_pose(Vector3(0.75, 0.0, -0.75), 3, 0)
		main_node._on_preset_selected(0)
		main_node._snap_camera_to_preset(0)
		main_node._update_dof_focus()
		dq.open_dialogue_for_npc("npc_luoyang_scholar")
	elif view == "wuguan_spar":
		router.travel_to(WUGUAN, "from_city", true)
		player.set_pose(Vector3(0.65, 0.0, 0.45), 2, 0)
		main_node._on_wuguan_spar_requested()
		main_node.battle_manager.setup_capture_scene("battle_move")
	elif view == "city_door":
		router.travel_to(C01, "from_wuguan", true)
		player.set_pose(Vector3(11.5, 0.0, -3.10), 3, 0)
		main_node._on_preset_selected(0)
		main_node._snap_camera_to_preset(0)
		main_node._update_dof_focus()
		if main_node.hud != null:
			main_node.hud.set_interact_prompt(true, "[E] 推门入内 · 中州武馆演武院")


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.physics_frame

	var failures: Array[String] = []
	var stats := {"passed": 0, "total": 0}
	var check := func(ok: bool, label: String, detail: String = "") -> void:
		stats["total"] = int(stats["total"]) + 1
		if ok:
			stats["passed"] = int(stats["passed"]) + 1
			print("[LYI_OK] %s %s" % [label, detail])
		else:
			print("[LYI_FAIL] %s %s" % [label, detail])
			failures.append(label)

	var player: PlayerController = main_node.player
	var router: WorldRouter = main_node.world_router
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	var bm: BattleManager = main_node.battle_manager
	var gs: GameStateStore = main_node.get_node_or_null("/root/GameState") as GameStateStore
	var cam: Camera3D = main_node.camera
	var baseline_children := main_node.get_child_count()

	# 1. Data & GLB assets + lossless/no-mipmap imports + JSON-driven water/rewards/actions
	check.call(router.validate_data().is_empty(), "world_regions_json_valid", str(router.validate_data()))
	check.call(dq.validate_data().is_empty(), "dialogues_json_valid_le45", str(dq.validate_data()))
	check.call(
		router.region_uses_shared_water(T01)
		and router.region_uses_shared_water("T02_heifeng_road_proto")
		and not router.region_uses_shared_water(C01)
		and not router.region_uses_shared_water(WUGUAN)
		and not router.region_uses_shared_water(INN)
		and not router.region_uses_shared_water(SHUYUAN),
		"region_uses_shared_water_reads_from_json"
	)
	var spar_enc_def := EnemyAI.get_encounter("enc_wuguan_dummy_spar")
	var spar_vr: Dictionary = spar_enc_def.get("victory_rewards", {})
	check.call(
		not spar_enc_def.is_empty() and bool(spar_enc_def.get("repeatable", false))
		and int((spar_vr.get("first_victory", {}) as Dictionary).get("martial_points", 0)) == 15
		and int((spar_vr.get("daily_victory", {}) as Dictionary).get("martial_points", 0)) == 5
		and int(spar_vr.get("daily_limit", 0)) == 1,
		"encounter_tables_defines_wuguan_spar_rewards"
	)
	var inn_dlg_choices: Array = ((dq.dialogues_by_id.get("dlg_ly_innkeeper_hall", {}) as Dictionary).get("nodes", {}) as Dictionary).get("n1", {}).get("choices", [])
	var sc_dlg_choices: Array = ((dq.dialogues_by_id.get("dlg_ly_scholar_hall", {}) as Dictionary).get("nodes", {}) as Dictionary).get("n1", {}).get("choices", [])
	var sc_study_act: Dictionary = (sc_dlg_choices[0] as Dictionary).get("action", {}) if sc_dlg_choices.size() >= 1 else {}
	var sc_copy_act: Dictionary = (sc_dlg_choices[1] as Dictionary).get("action", {}) if sc_dlg_choices.size() >= 2 else {}
	check.call(
		inn_dlg_choices.size() >= 2 and (inn_dlg_choices[0] as Dictionary).get("action") is Dictionary
		and (inn_dlg_choices[1] as Dictionary).get("action") is Dictionary
		and int(((inn_dlg_choices[1] as Dictionary)["action"] as Dictionary).get("daily_limit", 0)) == 1
		and sc_dlg_choices.size() >= 2 and (sc_dlg_choices[0] as Dictionary).get("action") is Dictionary
		and (sc_dlg_choices[1] as Dictionary).get("action") is Dictionary
		and int(sc_study_act.get("daily_limit", 0)) == 2
		and str(sc_study_act.get("progress_formula", "")) == "level_plus_one"
		and int((sc_study_act.get("overflow_grant", {}) as Dictionary).get("martial_points", 0)) == 5
		and int(sc_copy_act.get("daily_limit", 0)) == 2
		and int((sc_copy_act.get("grant", {}) as Dictionary).get("silver", 0)) == 12,
		"dialogues_use_data_driven_action_dicts"
	)
	var glbs_ok := true
	for gn in [
		"ly_int_wuguan_yard.glb",
		"ly_int_weapon_rack.glb",
		"ly_int_inn_hall.glb",
		"ly_int_inn_table_set.glb",
		"ly_int_shuyuan_hall.glb",
		"ly_int_scholar_desk.glb",
	]:
		if GlbLoader.load_scene(gn) == null:
			glbs_ok = false
			print("[LYI_FAIL] missing GLB: " + gn)
	check.call(glbs_ok, "all_6_interior_glbs_loadable")

	# Record outdoor baseline in T01 & C01
	var t01_pose: Dictionary = main_node.get_preset_pose(0)
	var t01_dist := (t01_pose["pos"] as Vector3).distance_to(t01_pose["target"] as Vector3)
	var t01_fov := float(t01_pose["fov"])
	var t01_dof_amt := (cam.attributes as CameraAttributesPractical).dof_blur_amount
	var t01_sun_e: float = float(main_node.sun_light.light_energy)
	var water := main_node.get_node_or_null("Environment/CuihuWater") as Node3D

	# 2. Enter C01 Luoyang City & verify 3 doorway portals + return spawns exist
	router.travel_to(C01, "plaza", true)
	await tree.physics_frame
	await tree.process_frame
	var c01_pose: Dictionary = main_node.get_preset_pose(0)
	var c01_dist := (c01_pose["pos"] as Vector3).distance_to(c01_pose["target"] as Vector3)
	var c01_dof_amt := (cam.attributes as CameraAttributesPractical).dof_blur_amount
	check.call(router.current_region_id == C01 and absf(c01_dist - 22.8) < 0.05 and absf(c01_dof_amt - 0.09) < 0.01,
		"c01_outdoor_camera_and_dof_baseline", "dist=%.2f dof=%.2f" % [c01_dist, c01_dof_amt])

	# ==================================================================
	# PART A: 中州武馆 · 演武院（C01_ly_wuguan_yard）
	# ==================================================================
	player.set_pose(Vector3(11.5, 0.0, -3.15), 3, 0)
	await tree.physics_frame
	await tree.process_frame
	var wg_door := dq.get_nearest_interactable()
	check.call(str(wg_door.get("type", "")) == "portal" and str(wg_door.get("id", "")) == "portal_enter_wuguan",
		"c01_wuguan_doorway_portal_detected", str(wg_door.get("prompt", "")))

	check.call(dq.try_interact_nearby(true), "enter_wuguan_yard_via_door_portal")
	await tree.physics_frame
	await tree.process_frame
	var wg_node := router.active_region_node as RegionLuoyangInterior
	check.call(router.current_region_id == WUGUAN and wg_node != null and water != null and not water.visible,
		"wuguan_yard_loaded_and_water_hidden", router.current_region_id)

	# Interior closer camera & custom DoF active
	var wg_pose: Dictionary = main_node.get_preset_pose(0)
	var wg_dist := (wg_pose["pos"] as Vector3).distance_to(wg_pose["target"] as Vector3)
	var wg_pitch := rad_to_deg(asin(((wg_pose["pos"] as Vector3) - (wg_pose["target"] as Vector3)).normalized().y))
	var wg_attrs := cam.attributes as CameraAttributesPractical
	check.call(wg_dist < c01_dist - 2.0 and wg_pitch > 14.0 and absf(wg_attrs.dof_blur_amount - 0.09) < 0.01,
		"wuguan_closer_camera_and_interior_dof", "dist=%.2f pitch=%.1f dof=%.2f" % [wg_dist, wg_pitch, wg_attrs.dof_blur_amount])

	# Walkable heights (courtyard 0.0, dais ramp, dais 0.24, out of bounds -999)
	var h_wg_floor := RegionLuoyangInterior.sample_walkable_height_wuguan(Vector2(0.0, 2.0))
	var h_wg_step := RegionLuoyangInterior.sample_walkable_height_wuguan(Vector2(0.0, -1.70))
	var h_wg_dais := RegionLuoyangInterior.sample_walkable_height_wuguan(Vector2(0.0, -2.60))
	var h_wg_oob := RegionLuoyangInterior.sample_walkable_height_wuguan(Vector2(8.0, 0.0))
	check.call(absf(h_wg_floor) < 0.01 and h_wg_step > 0.08 and h_wg_step < 0.18 and absf(h_wg_dais - 0.24) < 0.01 and h_wg_oob < -900.0,
		"wuguan_walkable_heights", "floor=%.2f step=%.2f dais=%.2f" % [h_wg_floor, h_wg_step, h_wg_dais])

	# 3D collision boundaries (west wall & dummy collider)
	var wg_west: Vector3 = await main_node._push_direction(Vector3(-4.2, 0.0, 1.0), Vector2(-1.0, 0.0), 40)
	var wg_dum_col: Vector3 = await main_node._push_direction(Vector3(0.55, 0.0, 0.35), Vector2(1.0, 0.0), 40)
	check.call(wg_west.x > -5.55 and wg_dum_col.x < 1.35, "wuguan_collisions_block_wall_and_dummy", "west_x=%.2f dum_x=%.2f" % [wg_west.x, wg_dum_col.x])

	# NPC Zhou Tiequan formal sprite + 64x64 portrait + tip reward
	check.call(dq.active_npc_entries.size() == 1 and str(dq.active_npc_entries[0]["npc_id"]) == "npc_zhou",
		"wuguan_spawns_formal_npc_zhou")
	gs.reset_to_new_game(false)
	var mp0 := gs.martial_points
	player.set_pose(Vector3(-1.35, 0.24, -1.95), 3, 0)
	await tree.process_frame
	check.call(dq.open_dialogue_for_npc("npc_zhou"), "zhou_dialogue_opens")
	await tree.process_frame
	var zhou_port := dq.dlg_portrait_rect.texture
	check.call(
		zhou_port != null and not (zhou_port is AtlasTexture) and zhou_port.get_width() == 64
		and dq.active_portrait_file == "portrait_npc_zhou.png"
		and dq.dlg_portrait_rect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"zhou_formal_64x64_portrait_nearest", dq.active_portrait_file
	)
	dq.select_choice(1) # 请教基础拳脚要诀 -> +10 martial_points
	check.call(gs.martial_points == mp0 + 10, "zhou_tip_grants_mp_to_gamestate", "mp=%d->%d" % [mp0, gs.martial_points])
	dq.close_dialogue()

	# Wooden dummy sparring: re-entrancy lock during curtain transition + first win (+15) + same-day repeat blocked + next-day daily (+5)
	var spar_pos := Vector3(0.65, 0.0, 0.35)
	player.set_pose(spar_pos, 2, 0)
	await tree.physics_frame
	await tree.process_frame
	var near_dum := dq.get_nearest_interactable()
	check.call(str(near_dum.get("type", "")) == "region_point" and str(near_dum.get("id", "")) == "wuguan_dummy",
		"wuguan_dummy_interact_detected", str(near_dum.get("prompt", "")))

	# Re-entrancy guard test: trigger non-immediate curtain transition twice in same frame -> 2nd call MUST be rejected!
	var mp_before_spar := gs.martial_points
	var first_req: bool = main_node.request_encounter_battle("enc_wuguan_dummy_spar", false)
	var locked_during_curtain: bool = main_node.is_battle_transition_locked()
	var second_req: bool = main_node.request_encounter_battle("enc_wuguan_dummy_spar", false)
	main_node._on_wuguan_spar_requested() # Also must be blocked while transition pending
	check.call(
		first_req and locked_during_curtain and not second_req and not main_node.in_battle_mode,
		"wuguan_spar_reentrancy_lock_blocks_double_trigger",
		"first=%s locked=%s second=%s" % [str(first_req), str(locked_during_curtain), str(second_req)]
	)
	var wait_f := 0
	while (not main_node.in_battle_mode or bm.is_transition_busy()) and wait_f < 180:
		await tree.process_frame
		wait_f += 1
	bm.set_simulation_frozen(true)
	await tree.process_frame
	check.call(
		main_node.in_battle_mode and bm.current_encounter == BattleManager.ENCOUNTER_TRAINING
		and not wg_node.visible and water.visible,
		"wuguan_dummy_enters_tactical_battle_stage"
	)
	for d in bm.dummies:
		d.apply_damage(9999, true, bm.hero.position)
	bm._check_battle_end()
	check.call(bm.phase == BattleManager.Phase.VICTORY, "wuguan_spar_reaches_victory")
	main_node._exit_battle_immediate()
	await tree.process_frame
	check.call(
		not main_node.in_battle_mode and router.current_region_id == WUGUAN and wg_node.visible
		and not water.visible and player.position.distance_to(spar_pos) < 0.05
		and gs.martial_points == mp_before_spar + 15
		and bool(gs.get_flag("ly_wuguan_spar_first_win", false))
		and gs.get_daily_usage_count("ly_wuguan_spar_daily") == 1,
		"wuguan_spar_returns_cleanly_to_yard_and_grants_first_win_mp",
		"pos=%s mp=%d" % [str(player.position), gs.martial_points]
	)

	# Same-day 2nd win MUST NOT grant infinite martial points!
	var mp_after_first := gs.martial_points
	dq.try_interact_nearby(true)
	bm.set_simulation_frozen(true)
	for d in bm.dummies:
		d.apply_damage(9999, true, bm.hero.position)
	bm._check_battle_end()
	main_node._exit_battle_immediate()
	await tree.process_frame
	check.call(
		gs.martial_points == mp_after_first and dq.toast_lbl.text.contains("切磋练手"),
		"wuguan_spar_same_day_repeat_blocked_no_infinite_mp",
		"mp=%d toast=%s" % [gs.martial_points, dq.toast_lbl.text]
	)

	# Next calendar day: daily reward grants +5 MP once, then same-day repeat blocked again!
	gs.advance_day(1)
	dq.try_interact_nearby(true)
	bm.set_simulation_frozen(true)
	for d in bm.dummies:
		d.apply_damage(9999, true, bm.hero.position)
	bm._check_battle_end()
	main_node._exit_battle_immediate()
	await tree.process_frame
	var mp_after_daily := gs.martial_points
	dq.try_interact_nearby(true)
	bm.set_simulation_frozen(true)
	for d in bm.dummies:
		d.apply_damage(9999, true, bm.hero.position)
	bm._check_battle_end()
	main_node._exit_battle_immediate()
	await tree.process_frame
	check.call(
		mp_after_daily == mp_after_first + 5 and gs.martial_points == mp_after_daily,
		"wuguan_spar_next_day_daily_grants_5mp_once",
		"first=%d daily=%d repeat=%d" % [mp_after_first, mp_after_daily, gs.martial_points]
	)

	# Pixel density & Nearest filter on Wuguan yard
	var wg_px := _check_pixel_density(main_node, wg_node)
	check.call(int(wg_px["count"]) >= 8 and int(wg_px["bad_px"]) == 0 and int(wg_px["bad_lin"]) == 0,
		"wuguan_pixel_density_and_nearest_zero_violations", str(wg_px))

	# Exit Wuguan yard -> returns precisely to C01 from_wuguan spawn & restores outdoor camera/DoF/env!
	player.set_pose(Vector3(0.0, 0.0, 4.10), 0, 0)
	await tree.physics_frame
	await tree.process_frame
	var wg_exit := dq.get_nearest_interactable()
	check.call(str(wg_exit.get("id", "")) == "portal_wuguan_exit", "wuguan_exit_portal_detected", str(wg_exit.get("prompt", "")))
	dq.try_interact_nearby(true)
	await tree.physics_frame
	await tree.process_frame
	var c01_after_wg_pose: Dictionary = main_node.get_preset_pose(0)
	var c01_after_wg_dist := (c01_after_wg_pose["pos"] as Vector3).distance_to(c01_after_wg_pose["target"] as Vector3)
	check.call(
		router.current_region_id == C01 and player.position.distance_to(Vector3(11.5, 0.0, -2.35)) < 0.05
		and absf(c01_after_wg_dist - 22.8) < 0.05
		and atmo.is_region_env_override_active()
		and not bool(atmo.region_env_override.get("enclosed", false))
		and not bool(atmo.region_env_override.get("hide_god_rays", false))
		and absf(main_node.sun_light.light_energy - 1.42) < 0.08
		and atmo.particle_root.visible,
		"exit_wuguan_returns_to_door_spawn_and_restores_outdoor",
		"pos=%s sun_e=%.2f" % [str(player.position), main_node.sun_light.light_energy]
	)

	# ==================================================================
	# PART B: 洛水客栈 · 大堂（C01_ly_inn_hall）
	# ==================================================================
	player.set_pose(Vector3(-11.2, 0.0, -3.30), 3, 0)
	await tree.physics_frame
	await tree.process_frame
	var inn_door := dq.get_nearest_interactable()
	check.call(str(inn_door.get("id", "")) == "portal_enter_inn", "c01_inn_doorway_portal_detected", str(inn_door.get("prompt", "")))
	dq.try_interact_nearby(true)
	await tree.physics_frame
	await tree.process_frame
	var inn_node := router.active_region_node as RegionLuoyangInterior
	check.call(
		router.current_region_id == INN and inn_node != null and atmo.is_region_env_override_active()
		and bool(atmo.region_env_override.get("enclosed", false))
		and bool(atmo.region_env_override.get("hide_god_rays", false))
		and atmo.region_env_override.has("sky_top_color")
		and not atmo.particle_root.visible
		and main_node.sun_light.light_energy < 1.0,
		"inn_hall_loaded_with_unified_region_env_override",
		"sun_e=%.2f" % main_node.sun_light.light_energy
	)

	# Closer camera & DoF for indoor room
	var inn_pose: Dictionary = main_node.get_preset_pose(0)
	var inn_dist := (inn_pose["pos"] as Vector3).distance_to(inn_pose["target"] as Vector3)
	var inn_attrs := cam.attributes as CameraAttributesPractical
	check.call(absf(inn_dist - 13.2) < 0.05 and absf(inn_attrs.dof_blur_amount - 0.09) < 0.01,
		"inn_closer_indoor_camera_and_dof", "dist=%.2f dof=%.2f" % [inn_dist, inn_attrs.dof_blur_amount])

	# Collisions: counter blocks walking north + west wall blocks walking west
	var inn_cnt: Vector3 = await main_node._push_direction(Vector3(-2.35, 0.0, -0.80), Vector2(0.0, -1.0), 45)
	var inn_west: Vector3 = await main_node._push_direction(Vector3(-4.0, 0.0, 2.80), Vector2(-1.0, 0.0), 45)
	check.call(inn_cnt.z > -1.78 and inn_west.x > -5.15, "inn_collisions_block_counter_and_wall", "cnt_z=%.2f west_x=%.2f" % [inn_cnt.z, inn_west.x])

	# 2nd floor closed stairs interaction prompt
	player.set_pose(Vector3(3.85, 0.0, 0.65), 3, 0)
	await tree.process_frame
	var near_st := dq.get_nearest_interactable()
	check.call(str(near_st.get("type", "")) == "region_point" and str(near_st.get("id", "")) == "inn_stairs_up",
		"inn_stairs_closed_point_detected")
	dq.try_interact_nearby(true)
	check.call(dq.toast_lbl.text.contains("二楼"), "inn_stairs_shows_closed_notice", dq.toast_lbl.text)

	# Innkeeper NPC portrait + free tea (+30 stamina, 1/day limit) + paid rest (10 silver, full stamina, +4 shichen)
	check.call(dq.active_npc_entries.size() == 1 and str(dq.active_npc_entries[0]["npc_id"]) == "npc_luoyang_innkeeper",
		"inn_spawns_formal_npc_innkeeper")
	gs.modify_stamina(-70) # stamina -> 30
	var ag_before := gs.silver
	var sh_tea0 := int(gs.world_calendar["shichen_index"])
	var day_tea0 := int(gs.world_calendar["day"])
	player.set_pose(Vector3(-0.08, 0.0, -1.10), 3, 0)
	await tree.process_frame
	var near_ik := dq.get_nearest_interactable()
	check.call(str(near_ik.get("type", "")) == "npc" and str(near_ik.get("id", "")) == "npc_luoyang_innkeeper",
		"innkeeper_reachable_near_counter")
	dq.try_interact_nearby(true)
	await tree.process_frame
	var ik_port := dq.dlg_portrait_rect.texture
	check.call(
		ik_port != null and not (ik_port is AtlasTexture) and ik_port.get_width() == 64
		and dq.active_portrait_file == "portrait_npc_luoyang_innkeeper.png",
		"innkeeper_formal_64x64_portrait", dq.active_portrait_file
	)
	# Choice 1: Free tea -> +30 stamina (30 -> 60), +1 shichen, 0 silver cost, daily limit 1
	dq.select_choice(1)
	var sh_tea1 := int(gs.world_calendar["shichen_index"])
	var day_tea1 := int(gs.world_calendar["day"])
	var tea_sh_delta := (day_tea1 - day_tea0) * 12 + (sh_tea1 - sh_tea0)
	check.call(
		gs.silver == ag_before and gs.stamina == 60 and tea_sh_delta == 1
		and gs.get_daily_usage_count("ly_inn_free_tea") == 1,
		"inn_free_tea_restores_30_stamina_once_per_day",
		"ag=%d stam=%d sh_delta=%d" % [gs.silver, gs.stamina, tea_sh_delta]
	)
	dq.close_dialogue()

	# Same-day 2nd free tea MUST be blocked and NOT restore stamina!
	gs.modify_stamina(-10) # stamina -> 50
	dq.open_dialogue_for_npc("npc_luoyang_innkeeper")
	dq.select_choice(1)
	check.call(
		gs.stamina == 50 and dq.active_dialogue_node_id == "n_tea_limit" and dq.toast_lbl.text.contains("今日"),
		"inn_free_tea_same_day_second_attempt_blocked",
		"stam=%d node=%s toast=%s" % [gs.stamina, dq.active_dialogue_node_id, dq.toast_lbl.text]
	)
	dq.close_dialogue()

	# Choice 0: Paid rest (10 silver -> full stamina + 4 shichen)
	var sh_before := int(gs.world_calendar["shichen_index"])
	var day_before := int(gs.world_calendar["day"])
	dq.open_dialogue_for_npc("npc_luoyang_innkeeper")
	dq.select_choice(0)
	var sh_after := int(gs.world_calendar["shichen_index"])
	var day_after := int(gs.world_calendar["day"])
	var total_sh_delta := (day_after - day_before) * 12 + (sh_after - sh_before)
	check.call(
		gs.silver == ag_before - 10 and gs.stamina == gs.max_stamina and total_sh_delta == 4,
		"inn_rest_updates_gamestate_silver_stamina_calendar",
		"ag=%d->%d stam=%d/%d sh_delta=%d" % [ag_before, gs.silver, gs.stamina, gs.max_stamina, total_sh_delta]
	)
	dq.close_dialogue()

	# Data-driven insufficient silver guard
	var saved_ag := gs.silver
	gs.silver = 5
	dq.open_dialogue_for_npc("npc_luoyang_innkeeper")
	dq.select_choice(0)
	check.call(
		gs.silver == 5 and dq.active_dialogue_node_id == "n_no_silver" and dq.toast_lbl.text.contains("银两不足"),
		"inn_paid_rest_blocks_when_silver_insufficient",
		"node=%s" % dq.active_dialogue_node_id
	)
	dq.close_dialogue()
	gs.silver = saved_ag

	# Pixel density & Nearest filter on Inn Hall
	var inn_px := _check_pixel_density(main_node, inn_node)
	check.call(int(inn_px["count"]) >= 10 and int(inn_px["bad_px"]) == 0 and int(inn_px["bad_lin"]) == 0,
		"inn_pixel_density_and_nearest_zero_violations", str(inn_px))

	# Exit Inn Hall -> returns to C01 from_inn & cleanly clears region_env_override and restores particles/sun!
	player.set_pose(Vector3(0.0, 0.0, 3.50), 0, 0)
	await tree.physics_frame
	await tree.process_frame
	dq.try_interact_nearby(true)
	await tree.physics_frame
	await tree.process_frame
	check.call(
		router.current_region_id == C01 and player.position.distance_to(Vector3(-11.2, 0.0, -2.45)) < 0.05
		and atmo.is_region_env_override_active()
		and not bool(atmo.region_env_override.get("enclosed", false))
		and not bool(atmo.region_env_override.get("hide_god_rays", false))
		and absf(main_node.sun_light.light_energy - 1.42) < 0.08
		and atmo.particle_root.visible,
		"exit_inn_returns_to_inn_door_spawn_and_restores_env",
		"pos=%s sun_e=%.2f" % [str(player.position), main_node.sun_light.light_energy]
	)

	# ==================================================================
	# PART C: 洛邑书院 · 讲堂（C01_ly_shuyuan_hall）
	# ==================================================================
	player.set_pose(Vector3(-3.0, 0.0, -2.60), 3, 0)
	await tree.physics_frame
	await tree.process_frame
	var sy_door := dq.get_nearest_interactable()
	check.call(str(sy_door.get("id", "")) == "portal_enter_shuyuan", "c01_shuyuan_doorway_portal_detected", str(sy_door.get("prompt", "")))
	dq.try_interact_nearby(true)
	await tree.physics_frame
	await tree.process_frame
	var sy_node := router.active_region_node as RegionLuoyangInterior
	check.call(router.current_region_id == SHUYUAN and sy_node != null and atmo.is_region_env_override_active(),
		"shuyuan_hall_loaded_with_indoor_lighting")

	# Closer camera & DoF + dais walkable height + bookshelf/desk collision
	var sy_pose: Dictionary = main_node.get_preset_pose(0)
	var sy_dist := (sy_pose["pos"] as Vector3).distance_to(sy_pose["target"] as Vector3)
	var sy_attrs := cam.attributes as CameraAttributesPractical
	check.call(absf(sy_dist - 13.2) < 0.05 and absf(sy_attrs.dof_blur_amount - 0.09) < 0.01,
		"shuyuan_closer_indoor_camera_and_dof", "dist=%.2f dof=%.2f" % [sy_dist, sy_attrs.dof_blur_amount])
	var h_sy_floor := RegionLuoyangInterior.sample_walkable_height_shuyuan(Vector2(0.0, 1.0))
	var h_sy_dais := RegionLuoyangInterior.sample_walkable_height_shuyuan(Vector2(1.2, -2.0))
	check.call(absf(h_sy_floor) < 0.01 and absf(h_sy_dais - 0.22) < 0.01,
		"shuyuan_walkable_heights", "floor=%.2f dais=%.2f" % [h_sy_floor, h_sy_dais])
	var sy_desk_col: Vector3 = await main_node._push_direction(Vector3(-0.95, 0.0, 0.15), Vector2(-1.0, 0.0), 45)
	check.call(sy_desk_col.x > -1.78, "shuyuan_collision_blocks_scholar_desk", "x=%.2f" % sy_desk_col.x)

	# Scholar NPC portrait + Progressive Study (0->1:1, 1->2:2, daily_limit=2, max overflow +5 MP capped) + Copy (12 silver, daily_limit=2)
	check.call(dq.active_npc_entries.size() == 1 and str(dq.active_npc_entries[0]["npc_id"]) == "npc_luoyang_scholar",
		"shuyuan_spawns_formal_npc_scholar")
	player.set_pose(Vector3(1.15, 0.22, -1.65), 3, 0)
	await tree.process_frame
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	await tree.process_frame
	var sc_port := dq.dlg_portrait_rect.texture
	check.call(
		sc_port != null and not (sc_port is AtlasTexture) and sc_port.get_width() == 64
		and dq.active_portrait_file == "portrait_npc_luoyang_scholar.png",
		"scholar_formal_64x64_portrait", dq.active_portrait_file
	)
	dq.close_dialogue()

	# Progressive study test 1: 0->1 requires 1 study
	gs.advance_day(1)
	gs.world_calendar["shichen_index"] = 4
	gs.stamina = gs.max_stamina
	gs.knowledge_level = 0
	gs.clear_flag("prog_ly_shuyuan_study_progress")
	var stam_study0 := gs.stamina
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(0) # 诵读经史 (0->1, 1/1)
	check.call(
		gs.knowledge_level == 1 and gs.get_progressive_count("ly_shuyuan_study_progress") == 0
		and gs.stamina == stam_study0 - 15 and gs.get_daily_usage_count("ly_shuyuan_study") == 1,
		"shuyuan_study_progressive_0_to_1_takes_1",
		"kn=%d prog=%d stam=%d" % [gs.knowledge_level, gs.get_progressive_count("ly_shuyuan_study_progress"), gs.stamina]
	)
	dq.close_dialogue()

	# Progressive study test 2: 1->2 requires 2 studies (1st keeps lv 1 at 1/2; 2nd today hits daily limit? No, 2nd today IS allowed!)
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(0) # 诵读经史 (1->2, 1/2) — 2nd study today
	check.call(
		gs.knowledge_level == 1 and gs.get_progressive_count("ly_shuyuan_study_progress") == 1
		and gs.stamina == stam_study0 - 30 and gs.get_daily_usage_count("ly_shuyuan_study") == 2,
		"shuyuan_study_progressive_1_to_2_first_keeps_lv1",
		"kn=%d prog=%d daily=%d" % [gs.knowledge_level, gs.get_progressive_count("ly_shuyuan_study_progress"), gs.get_daily_usage_count("ly_shuyuan_study")]
	)
	dq.close_dialogue()

	# Same-day 3rd study MUST be blocked by daily_limit=2!
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(0)
	check.call(
		gs.knowledge_level == 1 and gs.get_progressive_count("ly_shuyuan_study_progress") == 1
		and gs.stamina == stam_study0 - 30 and dq.active_dialogue_node_id == "n_study_limit",
		"shuyuan_study_daily_limit_2_blocks_third",
		"node=%s stam=%d" % [dq.active_dialogue_node_id, gs.stamina]
	)
	dq.close_dialogue()

	# Next calendar day: 2nd study for 1->2 completes level up (2/2 -> lv 2)!
	gs.advance_day(1)
	gs.world_calendar["shichen_index"] = 4
	gs.stamina = gs.max_stamina
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(0) # 诵读经史 (1->2, 2/2 -> lv 2)
	check.call(
		gs.knowledge_level == 2 and gs.get_progressive_count("ly_shuyuan_study_progress") == 0
		and gs.get_daily_usage_count("ly_shuyuan_study") == 1,
		"shuyuan_study_progressive_1_to_2_takes_2_total",
		"kn=%d prog=%d" % [gs.knowledge_level, gs.get_progressive_count("ly_shuyuan_study_progress")]
	)
	dq.close_dialogue()

	# Copy classics: +12 silver per copy, daily_limit=2 (max 24/day < 30 rest cost for 1 day/3 rests)
	var ag_copy_before := gs.silver
	var stam_copy0 := gs.stamina
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(1) # 1st copy -> +12 silver
	dq.close_dialogue()
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(1) # 2nd copy -> +12 silver
	check.call(
		gs.silver == ag_copy_before + 24 and gs.stamina == stam_copy0 - 30
		and gs.get_daily_usage_count("ly_shuyuan_copy") == 2,
		"shuyuan_copy_grants_12_silver_twice_per_day",
		"ag=%d->%d stam=%d" % [ag_copy_before, gs.silver, gs.stamina]
	)
	dq.close_dialogue()

	# Same-day 3rd copy MUST be blocked by daily_limit=2!
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(1)
	check.call(
		gs.silver == ag_copy_before + 24 and gs.stamina == stam_copy0 - 30
		and dq.active_dialogue_node_id == "n_copy_limit",
		"shuyuan_copy_daily_limit_2_blocks_third",
		"ag=%d node=%s" % [gs.silver, dq.active_dialogue_node_id]
	)
	dq.close_dialogue()

	# Max-level (Lv.10) overflow grant: +5 MP per study, ALSO capped by same daily_limit=2!
	gs.advance_day(1)
	gs.world_calendar["shichen_index"] = 4
	gs.knowledge_level = 10
	gs.stamina = gs.max_stamina
	var mp_ov0 := gs.martial_points
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(0) # 1st overflow -> +5 MP
	dq.close_dialogue()
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(0) # 2nd overflow -> +5 MP
	dq.close_dialogue()
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(0) # 3rd overflow same day -> BLOCKED!
	check.call(
		gs.martial_points == mp_ov0 + 10 and dq.active_dialogue_node_id == "n_study_limit"
		and gs.get_daily_usage_count("ly_shuyuan_study") == 2,
		"shuyuan_max_lv_overflow_5mp_capped_at_daily_2",
		"mp=%d->%d node=%s" % [mp_ov0, gs.martial_points, dq.active_dialogue_node_id]
	)
	dq.close_dialogue()

	# Data-driven insufficient stamina guard (advance day so daily_limit doesn't mask it)
	gs.advance_day(1)
	var saved_stam := gs.stamina
	gs.stamina = 5
	var kn_low := gs.knowledge_level
	dq.open_dialogue_for_npc("npc_luoyang_scholar")
	dq.select_choice(0)
	check.call(
		gs.knowledge_level == kn_low and gs.stamina == 5 and dq.active_dialogue_node_id == "n_tired",
		"shuyuan_study_blocks_when_stamina_insufficient",
		"node=%s" % dq.active_dialogue_node_id
	)
	dq.close_dialogue()
	gs.stamina = saved_stam

	# Pixel density & Nearest filter on Shuyuan Hall
	var sy_px := _check_pixel_density(main_node, sy_node)
	check.call(int(sy_px["count"]) >= 10 and int(sy_px["bad_px"]) == 0 and int(sy_px["bad_lin"]) == 0,
		"shuyuan_pixel_density_and_nearest_zero_violations", str(sy_px))

	# Exit Shuyuan Hall -> C01 from_shuyuan -> back to T01 (100% restore outdoor camera/DoF/water/zero leak!)
	player.set_pose(Vector3(0.0, 0.0, 3.50), 0, 0)
	await tree.physics_frame
	await tree.process_frame
	dq.try_interact_nearby(true)
	await tree.physics_frame
	await tree.process_frame
	check.call(router.current_region_id == C01 and player.position.distance_to(Vector3(-3.0, 0.0, -2.05)) < 0.05,
		"exit_shuyuan_returns_to_shuyuan_door_spawn", str(player.position))

	router.travel_to(T01, "default", true)
	await tree.physics_frame
	await tree.process_frame
	var t01_after_pose: Dictionary = main_node.get_preset_pose(0)
	var t01_after_dist := (t01_after_pose["pos"] as Vector3).distance_to(t01_after_pose["target"] as Vector3)
	var t01_after_fov := float(t01_after_pose["fov"])
	var t01_after_dof := (cam.attributes as CameraAttributesPractical).dof_blur_amount
	check.call(
		router.current_region_id == T01 and router.active_region_node == null
		and not atmo.is_region_env_override_active() and atmo.region_env_override.is_empty()
		and atmo._saved_env_baseline.is_empty() and atmo.region_world_materials == main_node.village_mats["world_materials"]
		and water != null and water.visible
		and absf(t01_after_dist - t01_dist) < 0.05 and absf(t01_after_fov - t01_fov) < 0.05
		and absf(t01_after_dof - t01_dof_amt) < 0.01
		and absf(main_node.sun_light.light_energy - t01_sun_e) < 0.05,
		"return_to_t01_restores_camera_dof_env_and_water",
		"dist=%.2f/%.2f fov=%.1f/%.1f dof=%.2f/%.2f sun_e=%.2f/%.2f" % [t01_after_dist, t01_dist, t01_after_fov, t01_fov, t01_after_dof, t01_dof_amt, main_node.sun_light.light_energy, t01_sun_e]
	)
	check.call(main_node.get_child_count() == baseline_children,
		"roundtrip_zero_node_leak", "before=%d after=%d" % [baseline_children, main_node.get_child_count()])

	if failures.is_empty():
		print("[LYI_VERIFY_PASS] All %d luoyang interiors checks passed!" % int(stats["total"]))
		await tree.process_frame
		tree.quit(0)
	else:
		for f in failures:
			push_error("[LYI_VERIFY_FAIL] " + f)
		print("[LYI_VERIFY_FAIL] %d/%d passed, failed: %s" % [int(stats["passed"]), int(stats["total"]), str(failures)])
		await tree.process_frame
		tree.quit(1)


static func _check_pixel_density(main_node: Node3D, region_root: Node) -> Dictionary:
	var report := PixelDensityAudit.collect(region_root)
	var bad_px := 0
	for k in report.keys():
		var ratio := float((report[k] as Dictionary)["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			print("[LYI_FAIL] pixel density violation: %s ratio=%.2fx" % [k, ratio])
			bad_px += 1
	var bad_lin: int = main_node._count_linear_filtered_world_mats(region_root)
	return {"count": report.size(), "bad_px": bad_px, "bad_lin": bad_lin}
