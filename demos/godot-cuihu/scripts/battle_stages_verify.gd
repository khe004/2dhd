class_name BattleStagesVerify
extends RefCounted

## 看板 #30 无头门禁：--verify-battle-stages
## 遭遇表的 stage 字段选对棋盘；每张棋盘地面平整、棋盘内无遮挡、像素密度合规；
## 切换后水面 / 四季 / 昼夜跟着走，离开战斗能还原；剧情遭遇中不能用 N 键换掉对手。
## 截图：--capture-battle-stage=<png>,<遭遇 id>[,default|wide|close|cine|dusk|winter|spring|summer]

const S05 := "S05_wudang_mountain"
const T02 := "T02_heifeng_road_proto"
const WILD := "S05_wudang_wild"
const T01 := "T01_watertown_proto"
const EXPECT := {
	"training": "cuihu",
	"heifeng_bandits": "wild_road",
	"wudang_arena_tiebi": "wudang_arena",
	"wudang_arena_shuangdao": "wudang_arena",
	"wudang_arena_heipao": "wudang_arena",
	"wudang_hunt_squad": "wild_road",
	"wudang_trial_shen": "wudang_arena",
	"wudang_stair_thugs": "houshan_forest",
	"wudang_spar_disciple": "wudang_arena",
	"wudang_spar_array": "wudang_arena",
	"wudang_spar_song": "wudang_arena",
	"wudang_grad_qingxu": "wudang_arena",
	"wudang_gate_brawler": "wild_road",
	"wudang_night_thief": "houshan_forest",
	"houshan_tiger": "houshan_forest",
	"houshan_python": "houshan_pool",
	"houshan_wolves": "houshan_pines",
	"guest_spar_shen": "wudang_arena",
	"guest_snow_wolves": "houshan_pines",
	"guest_snow_robbers": "wudang_arena",
	"guest_boat_thugs": "wudang_arena",
	"guest_qingxu_five": "wudang_arena",
	"guest_qingxu_full": "wudang_arena",
	"wudang_ferry_thugs": "wild_road",
	"road_bandits": "wild_road",
	"road_wolves": "wild_road",
	"road_robbers": "wild_road",
	"road_tiger": "wild_road",
}
const UNIT_TOP := 1.65 # 角色头顶离地高度，算遮挡用


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[STAGES_OK] %s %s" % [label, detail])
		else:
			print("[STAGES_FAIL] %s %s" % [label, detail])
			failures.append(label)

	var bm: BattleManager = main_node.get("battle_manager")
	var router: WorldRouter = main_node.get("world_router")
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var cam: Camera3D = main_node.get("camera")
	var water := main_node.get_node_or_null("Environment/CuihuWater") as Node3D
	var cuihu := bm.stage

	# ---------- 1. 数据：遭遇 → 棋盘
	var wrong: Array[String] = []
	for eid in EXPECT.keys():
		if bm.get_encounter_stage_id(eid) != str(EXPECT[eid]):
			wrong.append(eid)
	check.call(wrong.is_empty(), "encounter_stage_mapping", str(wrong))
	check.call(cuihu.get_stage_id() == "cuihu" and cuihu.name == "BattleStage" and bm._stages.size() == 1, "other_stages_built_on_demand")

	# ---------- 2. 在武当山开擂台：换成武当棋盘，翠湖水面与翠湖棋盘都不出现
	router.travel_to(S05, "from_mountain_gate", true)
	await tree.process_frame
	var t0 := Time.get_ticks_msec()
	bm.set_encounter("wudang_arena_tiebi")
	var build_ms := Time.get_ticks_msec() - t0
	var crowd := bm.stage.find_child("WudangSpectators", true, false).get_children()
	bm.set_encounter("guest_snow_robbers")
	var gone := crowd.all(func(n: Node) -> bool: return not (n as Node3D).visible)
	bm.set_encounter("wudang_arena_tiebi")
	check.call(gone and crowd.size() == 6 and crowd.all(func(n: Node) -> bool: return (n as Node3D).visible), "crowd_sleeps_at_night")
	bm.set_encounter(BattleManager.ENCOUNTER_TRAINING)
	check.call(main_node.request_encounter_battle("wudang_arena_tiebi", true), "arena_battle_starts", "first build %d ms" % build_ms)
	var arena := bm.stage
	check.call(arena is BattleStageWudang and arena.visible and arena.stage_active and not cuihu.visible and not cuihu.stage_active, "arena_uses_wudang_stage", arena.name)
	check.call(not water.visible and not router.active_region_node.visible and not atmo.lotus_root.visible, "arena_hides_cuihu_water_lotus_and_region")
	for part in ["ArenaTaijiMedallion", "ArenaYuxuHall", "ArenaCliffPavilion", "WudangSpectators"]:
		check.call(arena.find_child(part, true, false) != null, "arena_has_" + part)
	check.call(arena.find_child("BattleTeahouse", true, false) == null, "arena_has_no_teahouse")

	# ---------- 3. N 键不能把擂台对手换成木桩
	bm.cycle_encounter()
	check.call(bm.current_encounter == "wudang_arena_tiebi" and bm.stage == arena, "cycle_encounter_locked_in_story_battle", bm.current_encounter)

	# ---------- 4. 四季 / 昼夜挂到当前棋盘
	atmo.set_atmosphere_from_names("winter", "clear", true, true)
	await tree.process_frame
	await tree.process_frame
	var snow := float(arena.battle_world_mats[0].get_shader_parameter("snow_amount"))
	var cloud: Color = (arena as BattleStageWudang).cloud_mats[0].get_shader_parameter("mist_color")
	var deck := arena.swept_mats[0]
	check.call(snow > 0.5 and arena.swept_mats.size() == 2 and float(deck.get_shader_parameter("snow_amount")) == 0.0
		and deck.get_shader_parameter("season_weights") == arena.battle_world_mats[0].get_shader_parameter("season_weights"), "winter_snow_around_arena_deck_swept", "%.2f" % snow)
	check.call(_glb_shelter_is(atmo, arena.get_shelter_box().position), "arena_hall_uses_arena_shelter_box")
	var cliff_mat := (arena as BattleStageWudang).side_cliff_mat
	var grass_mat := (arena as BattleStageWudang).side_grass_mat
	check.call((cliff_mat.get_shader_parameter("albedo_color") as Color).is_equal_approx(BattleStageWudang.CLIFF_TINT_WINTER)
		and (grass_mat.get_shader_parameter("albedo_color") as Color).is_equal_approx(BattleStageWudang.GRASS_TINT_WINTER), "winter_side_cliffs_lifted")
	check.call(cloud.is_equal_approx(BattleStageWudang.CLOUD_DUSK) and arena.dusk_front_fill_light.light_energy > 0.5, "dusk_reaches_clouds_and_fill")
	check.call(arena.lantern_lights.size() == 4 and arena.lantern_lights[0].light_energy > 4.0, "dusk_lanterns_brighten")
	atmo.set_atmosphere_from_names("summer", "clear", false, true)
	await tree.process_frame
	check.call((cliff_mat.get_shader_parameter("albedo_color") as Color).is_equal_approx(BattleStageWudang.CLIFF_TINT)
		and (grass_mat.get_shader_parameter("albedo_color") as Color).is_equal_approx(BattleStageWudang.GRASS_TINT), "summer_side_cliffs_unchanged")
	_check_spectators_clear_of_turn_bar(check, main_node, arena, bm)
	_check_board(check, arena, cam, bm)

	# ---------- 5. 撤出：回到武当山，默认棋盘复位
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	check.call(bm.stage == cuihu and not arena.visible and not cuihu.visible and router.active_region_node.visible, "exit_restores_region_and_default_stage")
	check.call(water.visible == router.region_uses_shared_water(S05) and not bm.encounter_locked, "exit_restores_water_and_unlocks")

	# ---------- 6. 黑风官道追杀：野道棋盘，有河面
	router.travel_to(T02, "from_east", true)
	await tree.process_frame
	check.call(main_node.request_encounter_battle("wudang_hunt_squad", true), "hunt_battle_starts")
	var road := bm.stage
	check.call(road is BattleStageWildRoad and road.visible and not arena.visible and water.visible, "hunt_uses_wild_road_stage", road.name)
	check.call(road.find_child("BattleTeahouse", true, false) == null and road.find_child("ArenaYuxuHall", true, false) == null, "wild_road_has_no_teahouse_or_hall")
	check.call(not atmo.lotus_root.visible, "wild_road_hides_explore_lotus")
	_check_board(check, road, cam, bm)
	main_node.call("_exit_battle_immediate")
	await tree.process_frame

	# 剧情里的劫镖路障走同一张野道棋盘，打完棋盘复位
	check.call(main_node.request_encounter_battle("enc_bandit_heifeng_squad", true), "roadblock_battle_starts")
	check.call(bm.current_encounter == BattleManager.ENCOUNTER_BANDITS and bm.stage == road and road.visible and not cuihu.visible and water.visible, "roadblock_uses_wild_road_stage", bm.stage.name)
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	check.call(bm.stage == cuihu and not road.visible, "roadblock_exit_restores_default_stage")

	# ---------- 6b. 后山三张棋盘：各开一场，场景对得上，盘面干净，四季昼夜跟着走
	router.travel_to(WILD, "from_yard", true)
	await tree.process_frame
	for row: Array in [["houshan_tiger", "houshan_forest", "HoushanWoods"], ["houshan_python", "houshan_pool", "HS_Waterfall"], ["houshan_wolves", "houshan_pines", "WW_Hut"]]:
		check.call(main_node.request_encounter_battle(row[0], true), str(row[0]) + "_starts")
		var hs := bm.stage as BattleStageHoushan
		check.call(hs != null and hs.get_stage_id() == row[1] and hs.visible and not water.visible and not router.active_region_node.visible and hs.find_child(row[2], true, false) != null, str(row[1]) + "_in_use", bm.stage.name)
		check.call(bm._get_stage_title().begins_with("武当后山"), str(row[1]) + "_title", bm._get_stage_title())
		if hs != null:
			_check_board(check, hs, cam, bm)
			_check_houshan_plants(check, hs)
			atmo.set_atmosphere_from_names("winter", "clear", true, true)
			await tree.process_frame
			await tree.process_frame
			var cold := hs.battle_world_mats.filter(func(m: ShaderMaterial) -> bool: return float(m.get_shader_parameter("snow_amount")) < 0.5)
			check.call(cold.is_empty() and hs.battle_world_mats.size() > 6 and hs.night_lights.all(func(l: OmniLight3D) -> bool: return l.light_energy > 1.0), str(row[1]) + "_winter_dusk", "no snow: %d" % cold.size())
			var pool := hs as BattleStageHoushanPool
			var fall_night: Color = pool.fall_mat.get_shader_parameter("foam_tint") if pool != null else Color.BLACK
			atmo.set_atmosphere_from_names("summer", "clear", false, true)
			await tree.process_frame
			await tree.process_frame
			var tuft: ShaderMaterial = hs.battle_world_mats[1]
			var phase0 := float(tuft.get_shader_parameter("wind_phase"))
			await tree.create_timer(0.1).timeout
			check.call(float(tuft.get_shader_parameter("wind_phase")) > phase0, str(row[1]) + "_grass_sways")
			if pool != null:
				var fall_day: Color = pool.fall_mat.get_shader_parameter("foam_tint")
				check.call(fall_night.get_luminance() < fall_day.get_luminance() * 0.7 and pool.spray.emitting, "waterfall_darker_at_night", "%.2f -> %.2f" % [fall_day.get_luminance(), fall_night.get_luminance()])
			check.call(hs.night_lights.all(func(l: OmniLight3D) -> bool: return l.light_energy <= 0.0), str(row[1]) + "_moon_off_by_day")
		main_node.call("_exit_battle_immediate")
		await tree.process_frame
		check.call(bm.stage == cuihu and router.active_region_node.visible, str(row[1]) + "_exit_back_to_mountain")
		if hs != null:
			check.call(hs.night_lights.all(func(l: OmniLight3D) -> bool: return not l.visible) and (not hs is BattleStageHoushanPool or not (hs as BattleStageHoushanPool).spray.emitting), str(row[1]) + "_lights_off_after_exit")
	# 夜捉药贼从太极广场（宋明远那儿）进场：山石材质和大地图共用，战斗中不能吃到玉虚宫的防雪盒，打完要还回去
	router.travel_to(S05, "", true)
	await tree.process_frame
	check.call(main_node.request_encounter_battle("wudang_night_thief", true) and bm.stage.get_stage_id() == "houshan_forest", "thief_caught_in_the_woods")
	await tree.process_frame
	await tree.process_frame
	var boxed := bm.stage.battle_world_mats.filter(func(m: ShaderMaterial) -> bool: return (m.get_shader_parameter("shelter_min") as Vector3).x < 900.0)
	check.call(boxed.is_empty(), "woods_ignore_hall_snow_box", "%d" % boxed.size())
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	await tree.process_frame
	check.call((MountainKit.all_materials()[0].get_shader_parameter("shelter_min") as Vector3).is_equal_approx(atmo.region_shelter_min) and atmo.region_shelter_min.x < 0.0, "hall_snow_box_back_after_battle", str(atmo.region_shelter_min))

	# ---------- 7. 翠湖演武照旧；战斗中切棋盘水面同步；来回切不重复搭建
	router.travel_to(T01, "default", true)
	await tree.process_frame
	main_node.call("_enter_battle_immediate", true)
	check.call(bm.stage == cuihu and cuihu.visible and water.visible, "free_training_uses_cuihu")
	check.call(not atmo.lotus_root.visible and atmo.battle_lotus_root.visible, "cuihu_battle_shows_only_its_own_lotus")
	_check_board(check, cuihu, cam, bm)
	atmo.set_atmosphere_from_names("winter", "clear", false, true)
	await tree.process_frame
	var curb_snow := float(cuihu.battle_world_mats[0].get_shader_parameter("snow_amount"))
	check.call(curb_snow > 0.5 and cuihu.swept_mats.size() == 1 and float(cuihu.swept_mats[0].get_shader_parameter("snow_amount")) == 0.0,
		"winter_snow_around_cuihu_floor_swept", "%.2f" % curb_snow)
	atmo.set_atmosphere_from_names("summer", "clear", false, true)
	bm.cycle_encounter()
	check.call(bm.current_encounter == BattleManager.ENCOUNTER_BANDITS and bm.stage == road and water.visible, "free_training_can_still_cycle")
	atmo.set_atmosphere_from_names("summer", "clear", true, true)
	bm.set_encounter("wudang_arena_heipao")
	var floor_now: Color = (arena as BattleStageWudang).cloud_floor_mat.albedo_color # 不等下一帧
	check.call(floor_now.is_equal_approx(BattleStageWudang.CLOUD_FLOOR_DUSK), "live_switch_dusk_synced_same_frame", str(floor_now))
	atmo.set_atmosphere_from_names("summer", "clear", false, true)
	var swapped := bm.stage == arena and arena.visible and not cuihu.visible and not water.visible
	bm.set_encounter(BattleManager.ENCOUNTER_TRAINING)
	check.call(swapped and bm.stage == cuihu and cuihu.visible and water.visible and not arena.visible, "live_switch_syncs_stage_and_water")
	var n0 := bm.get_child_count()
	for _i in range(3):
		bm.set_encounter("wudang_arena_tiebi")
		bm.set_encounter("wudang_hunt_squad")
		bm.set_encounter(BattleManager.ENCOUNTER_TRAINING)
	check.call(bm.get_child_count() == n0 and bm._stages.size() == 6, "stages_reused_not_rebuilt", "children=%d" % n0)
	main_node.call("_exit_battle_immediate")
	await tree.process_frame
	check.call(atmo.lotus_root.visible and _glb_shelter_is(atmo, AtmosphereSystem.SHELTER_MIN), "exit_restores_explore_lotus_and_shelter")

	# ---------- 8. 六张棋盘都搭好后，用正式像素密度门禁的口径审一遍全场景（--verify-pixel-density 启动时只有翠湖）
	var bad: Array[String] = []
	var rep := PixelDensityAudit.collect(main_node)
	for key in rep.keys():
		var ratio: float = float(rep[key]["m_per_px"]) / PixelDensityAudit.TARGET_M_PER_PX
		if ratio < PixelDensityAudit.MIN_RATIO or ratio > PixelDensityAudit.MAX_RATIO:
			bad.append("%s %.2fx" % [key, ratio])
	check.call(rep.size() >= 40 and bad.is_empty(), "pixel_density_all_stages", "%d materials %s" % [rep.size(), str(bad)])

	if failures.is_empty():
		print("[STAGES_VERIFY_PASS] All %d battle stage checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[STAGES_VERIFY_FAIL] %d failed: %s" % [failures.size(), str(failures)])
		tree.quit(1)


## 默认机位下，行动顺序条横向范围内的观礼人物，头顶要在条的下沿以下（任务 #32）
static func _check_spectators_clear_of_turn_bar(check: Callable, main_node: Node, stage: BattleStage, bm: BattleManager) -> void:
	var pose := stage.get_tactical_camera_pose_at(0.5)
	var bar := bm.hud.turn_order_bar.get_global_rect()
	var bar_bottom := bar.end.y
	var hits: Array[String] = []
	var min_top := 9999.0
	var root := stage.find_child("WudangSpectators", true, false)
	for mi: MeshInstance3D in root.get_children():
		var mat := mi.material_override as ShaderMaterial
		var fc: Vector2 = mat.get_shader_parameter("frame_coords")
		var img := (mat.get_shader_parameter("albedo_tex") as Texture2D).get_image()
		var used := img.get_region(Rect2i(int(fc.x) * 64, int(fc.y) * 96, 64, 96)).get_used_rect()
		var head := mi.global_position + Vector3(0.0, (48.0 - float(used.position.y)) * PlayerController.PIXEL_SIZE, 0.0)
		var sp: Vector2 = main_node.call("_project_720p", head, pose["pos"], pose["target"], float(pose["fov"]))
		if sp.x < bar.position.x - 12.0 or sp.x > bar.end.x + 12.0:
			continue
		min_top = minf(min_top, sp.y)
		if sp.y < bar_bottom:
			hits.append("%s y=%.0f" % [mi.name, sp.y])
	check.call(root.get_child_count() == 6 and min_top < 9000.0 and hits.is_empty(), "spectators_clear_of_turn_order_bar", "top=%.0f bar=%.0f %s" % [min_top, bar_bottom, str(hits)])


## 一张棋盘的通用几何检查：格子下有地、格子上没东西、镜头到角色不被挡
static func _check_board(check: Callable, stage: BattleStage, cam: Camera3D, bm: BattleManager) -> void:
	var sid := stage.get_stage_id()
	var solids: Array[MeshInstance3D] = []
	_collect_meshes(stage, solids)

	var floating: Array[Vector2i] = []
	for r in range(BattleStage.ROWS):
		for c in range(BattleStage.COLS):
			var w := BattleStage.grid_to_world(Vector2i(c, r))
			var top := -99.0
			for mi in solids:
				if mi.mesh is BoxMesh:
					var bb := mi.global_transform * mi.get_aabb()
					if bb.position.x <= w.x and bb.end.x >= w.x and bb.position.z <= w.z and bb.end.z >= w.z:
						top = maxf(top, bb.end.y)
			if absf(top - BattleStage.GRID_Y) > 0.002:
				floating.append(Vector2i(c, r))
	check.call(floating.is_empty(), sid + "_ground_flat_under_every_cell", str(floating))

	# 翠湖是既有棋盘，南角石灯和柳枝本来就略微探进边格，这里只约束新棋盘
	var is_new := sid != BattleManager.DEFAULT_STAGE
	var a := BattleStage.grid_to_world(Vector2i(0, 0)) - Vector3(0.55, 0.0, 0.55)
	var b := BattleStage.grid_to_world(Vector2i(BattleStage.COLS - 1, BattleStage.ROWS - 1)) + Vector3(0.55, 0.0, 0.55)
	# 高于地面 1 cm 的东西不许进棋盘（太极拼花只高 4 mm，在格子层 0.735 之下）
	var volume := AABB(Vector3(a.x, BattleStage.GRID_Y + 0.010, a.z), Vector3(b.x - a.x, 2.2, b.z - a.z))
	var intruders: Array[String] = []
	for mi in solids:
		if _mesh_hits_box(mi, volume):
			intruders.append(str(mi.name))
	check.call(intruders.is_empty() or not is_new, sid + "_nothing_inside_board", str(intruders))

	if stage is BattleStageWildRoad or stage is BattleStageHoushan:
		var paths: Array = BattleStageWildRoad.ROAD_PATHS if stage is BattleStageWildRoad else (stage as BattleStageHoushan)._paths()
		_check_wild_ground(check, stage, paths, AABB(volume.position - Vector3(0.0, 0.02, 0.0), volume.size))

	var blockers := {}
	for zt in [0.0, 0.5, 1.0]:
		var pose := stage.get_tactical_camera_pose_at(zt)
		for r in range(BattleStage.ROWS):
			for c in range(BattleStage.COLS):
				var head := BattleStage.grid_to_world(Vector2i(c, r)) + Vector3(0.0, UNIT_TOP, 0.0)
				for h in [head, head - Vector3(0.0, UNIT_TOP - 0.1, 0.0)]:
					for mi in solids:
						if _segment_hits_mesh(mi, pose["pos"], h):
							blockers["%s@%.1f" % [mi.name, zt]] = true
	check.call(blockers.is_empty(), sid + "_camera_sees_every_cell", str(blockers.keys()))

	# 出招 / 绝式的低俯角镜头（参数取自 battle_manager 的演出）：对准每一格，头脚都要看得见
	var low_blockers := {}
	for shot in [[10.0, 9.4, 0.0, 1.08], [8.5, 9.7, -0.15, 1.08], [8.4, 10.2, -0.10, 1.26]]:
		for r in range(BattleStage.ROWS):
			for c in range(BattleStage.COLS):
				var foot := BattleStage.grid_to_world(Vector2i(c, r)) + Vector3(0.0, 0.1, 0.0)
				for dx in [-1.5, 0.0, 1.5]:
					stage.enter_cinematic_camera(foot + Vector3(dx, 0.0, 0.0), shot[0], shot[1], 32.0, 0.1, shot[2], shot[3])
					var from: Vector3 = stage._compute_cinematic_camera()["pos"]
					for h in [foot, foot + Vector3(0.0, UNIT_TOP - 0.1, 0.0)]:
						for mi in solids:
							if _segment_hits_mesh(mi, from, h):
								low_blockers["%s@%.1f(%d,%d)" % [mi.name, shot[0], c, r]] = true
	stage.exit_cinematic_camera(0.1, true)
	check.call(low_blockers.is_empty() or not is_new, sid + "_cinematic_camera_sees_every_cell", str(low_blockers.keys()))

	check.call(cam.position.distance_to(stage.get_tactical_camera_pose_at(0.5)["pos"]) < 0.5 and bm.stage == stage, sid + "_default_camera_pose")


## GLB 材质（玉虚宫、小筑等）的防雪盒是不是指定的那个
static func _glb_shelter_is(atmo: AtmosphereSystem, want_min: Vector3) -> bool:
	for m in atmo.world_materials:
		if not (m.get_shader_parameter("shelter_min") as Vector3).is_equal_approx(want_min):
			return false
	return not atmo.world_materials.is_empty()


static func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	# 云海、水雾这类半透明面片不算实体
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and not str(n.name).begins_with("ArenaCloud"):
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		_collect_meshes(c, out)


## 先用包围盒粗筛，再逐三角形确认（松枝之类的包围盒会伸进棋盘，但枝叶未必）
static func _mesh_hits_box(mi: MeshInstance3D, box: AABB) -> bool:
	if not (mi.global_transform * mi.get_aabb()).intersects(box):
		return false
	var f := mi.mesh.get_faces()
	for i in range(0, f.size(), 3):
		var tri := AABB(mi.global_transform * f[i], Vector3.ZERO).expand(mi.global_transform * f[i + 1]).expand(mi.global_transform * f[i + 2])
		if tri.intersects(box):
			return true
	return false


## 野外地面（任务 #40 第一版）：草打底、土路穿过，格子只画细线；盘内草丛只到脚踝，不能挡人
static func _check_wild_ground(check: Callable, stage: BattleStage, paths: Array, board: AABB) -> void:
	var sid := stage.get_stage_id()
	var ground := stage.find_child("WildGround", true, false) as MeshInstance3D
	var mat: ShaderMaterial = null
	if ground != null:
		mat = ground.get_active_material(0) as ShaderMaterial
	check.call(mat != null and mat.resource_name == "ground_blend" and stage.battle_world_mats.has(mat), sid + "_ground_is_blended", "")
	if mat == null:
		return
	var dirt := 0
	for r in range(BattleStage.ROWS):
		for c in range(BattleStage.COLS):
			var w := BattleStage.grid_to_world(Vector2i(c, r))
			if GroundBlend.path_distance(Vector2(w.x, w.z), paths) < 0.0:
				dirt += 1
	var share := float(dirt) / float(BattleStage.ROWS * BattleStage.COLS)
	check.call(share >= 0.10 and share <= (0.70 if sid == "houshan_pines" else 0.40), sid + "_dirt_share", "dirt cells %.0f%%" % (share * 100.0))
	var dirt_tex := mat.get_shader_parameter("dirt_tex") as Texture2D
	var m_per_px := 1.0 / (float(dirt_tex.get_width()) * float(mat.get_shader_parameter("dirt_uv_scale")))
	check.call(absf(m_per_px - PixelDensityAudit.TARGET_M_PER_PX) < 0.0002, sid + "_dirt_pixel_density", "%.4f m/px" % m_per_px)

	var inside := 0
	var tallest := 0.0
	var off_ground := 0
	for n in stage.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if not mmi.has_meta(GroundBlend.ROOTS_META):
			continue
		var h := (mmi.multimesh.mesh as QuadMesh).size.y
		for root: Vector3 in mmi.get_meta(GroundBlend.ROOTS_META):
			var o := mmi.global_transform * root
			if o.y > BattleStage.GRID_Y + 0.001 or o.y < BattleStage.GRID_Y - 0.03:
				off_ground += 1
			if board.has_point(o + Vector3(0.0, h, 0.0)):
				inside += 1
				tallest = maxf(tallest, o.y + h - BattleStage.GRID_Y)
	check.call(inside > 0 and tallest <= 0.30, sid + "_board_tufts_ankle_high", "%d tufts, %.2f m" % [inside, tallest])
	check.call(off_ground == 0, sid + "_tufts_rooted", str(off_ground))


## 后山棋盘的合批草木不是 MeshInstance3D，上面的遮挡检查看不到：按模型真实大小和种下时的缩放另查，枝叶不进盘面，盘南正中不立东西，根落在地上
static func _check_houshan_plants(check: Callable, stage: BattleStageHoushan) -> void:
	var reach: Dictionary = {}
	for mmi: MultiMeshInstance3D in stage.find_children("Bed_*", "MultiMeshInstance3D", true, false):
		for id: String in BattleStageHoushan.REACH:
			if String(mmi.name).begins_with("Bed_%s_" % id):
				reach[id] = maxf(reach.get(id, 0.0), _flat_reach(mmi.multimesh.mesh.get_aabb()))
	var trees := 0
	var bad: Array[String] = []
	for it in stage.planted:
		var id: String = it["id"]
		var p: Vector2 = it["p"]
		if id.begins_with("WK_") and not reach.has(id):
			reach[id] = _flat_reach(MountainKit.part_mesh(id).get_aabb())
		trees += 1 if float(BattleStageHoushan.REACH.get(id, 0.0)) > 1.5 else 0
		if not reach.has(id) or BattleStageHoushan.off_board(p) < float(reach[id]) * float(it["scl"]) or p.y > BattleStageHoushan.board_rect().end.y and absf(p.x) < 9.0:
			bad.append("%s %s" % [id, p])
	var roots := 0
	for mmi in stage.find_children("*", "MultiMeshInstance3D", true, false):
		var key := PlantBeds.ROOTS_META if mmi.has_meta(PlantBeds.ROOTS_META) else CragFlora.ROOTS_META
		if not mmi.has_meta(key) or String(mmi.get_parent().name).begins_with("HS_Rock"):
			continue
		for r: Vector3 in mmi.get_meta(key):
			roots += 1
			var p := Vector2(r.x, r.z)
			var ground := stage.ground_y(p)
			if BattleStageHoushan.off_board(p) < 0.4 or is_nan(ground) or absf(r.y - ground) > 0.1:
				bad.append("%s root %s" % [mmi.name, r])
	check.call(trees >= 30 and stage.planted.size() >= 250 and roots > 1000 and bad.is_empty(), stage.get_stage_id() + "_plants_clear_of_board", "%d trees, %d planted, %d roots, bad=%d %s" % [trees, stage.planted.size(), roots, bad.size(), bad.slice(0, 4)])


static func _flat_reach(b: AABB) -> float:
	return maxf(maxf(-b.position.x, b.end.x), maxf(-b.position.z, b.end.z))


static func _segment_hits_mesh(mi: MeshInstance3D, from: Vector3, to: Vector3) -> bool:
	if not (mi.global_transform * mi.get_aabb()).intersects_segment(from, to):
		return false
	var inv := mi.global_transform.affine_inverse()
	var tm := mi.mesh.generate_triangle_mesh()
	return tm != null and not tm.intersect_segment(inv * from, inv * to).is_empty()


static func setup_capture(main_node: Node, spec: PackedStringArray) -> void:
	var eid := spec[0] if spec.size() > 0 else "wudang_arena_tiebi"
	var view := spec[1] if spec.size() > 1 else "default"
	var bm: BattleManager = main_node.get("battle_manager")
	var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
	var region := {"wudang_arena": S05, "wild_road": T02, "houshan_forest": WILD, "houshan_pool": WILD, "houshan_pines": WILD}.get(bm.get_encounter_stage_id(eid), T01) as String
	if region == WILD:
		(main_node.get("world_router") as WorldRouter).travel_to(WILD, "from_yard", true)
	elif region != T01:
		(main_node.get("world_router") as WorldRouter).travel_to(region, "from_east" if region == T02 else "from_mountain_gate", true)
	if view in ["dusk", "winter", "spring", "summer"]:
		atmo.set_atmosphere_from_names("autumn" if view == "dusk" else view, "clear", view == "dusk", true)
	main_node.request_encounter_battle(eid, true)
	bm.set_simulation_frozen(true)
	# 藏起切季之前还飘着的花瓣落叶
	for p in [atmo.spring_petals, atmo.spring_catkins, atmo.autumn_maple_leaves, atmo.snow_particles]:
		p.visible = p.emitting
	var st := bm.stage
	match view:
		"wide":
			st.cam_zoom_t = 1.0
		"close":
			st.cam_zoom_t = 0.0
		"cine":
			bm.hero.set_grid_cell(Vector2i(5, 5), true)
			bm.dummies[0].set_grid_cell(Vector2i(7, 5), true)
			st.enter_cinematic_camera((bm.hero.position + bm.dummies[0].position) * 0.5, 8.8, 9.6, 31.5, 0.08, 0.0, 1.08, 0.22, true)
			bm.grid.set_cinematic_hidden(true)
		"strike", "down": # 贴到侠客跟前摆出招或倒地的姿势，看野兽的动作帧
			for i in mini(bm.dummies.size(), 3):
				var u: BattleUnit = bm.dummies[i]
				u.set_grid_cell([Vector2i(7, 5), Vector2i(7, 3), Vector2i(4, 7)][i], true)
				u.face_toward_cell(bm.hero.grid_cell)
				u.set_sheet("combat")
				u.set_frame(3 if view == "down" else [2, 1, 2][i])
	st.apply_camera(main_node.get("camera"), main_node.get("water_system"), 0.0, true, bm.dof_enabled)
