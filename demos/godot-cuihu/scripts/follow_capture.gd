class_name FollowCapture
extends RefCounted

## 默认跟随镜头的实机截图站位：--capture-follow=<png>,<站位>[@spring|summer|autumn|winter|dusk]。改镜头、景深、雾或遮挡后用它看效果。

## 区域、出生点、侠客位置、朝向
const SPOTS := {
	"wdgate_road": ["S05_wudang_mountain", "from_road", Vector3(3.3, -6.8, 57.2), 3],
	"wdgate_court": ["S05_wudang_mountain", "from_road", Vector3(0.4, -6.71, 49.2), 3],
	"wdgate_front": ["S05_wudang_mountain", "from_road", Vector3(-0.6, -6.71, 44.2), 3],
	"wdgate_stairs": ["S05_wudang_mountain", "from_road", Vector3(0.0, -5.85, 37.8), 3],
	"wdgate_shelter": ["S05_wudang_mountain", "from_road", Vector3(8.6, -6.8, 56.8), 1],
	"wdgate_west": ["S05_wudang_mountain", "from_road", Vector3(-10.0, -6.8, 49.5), 1],
	"wudang_taiji": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(0.0, 0.05, 4.2), 3],
	"wudang_south": ["S05_wudang_mountain", "from_mountain_gate", Vector3(0.0, 0.06, 9.4), 3],
	"wudang_terrace": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(-0.8, 1.82, -8.6), 3],
	"wudang_porch": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(2.8, 2.31, -12.4), 3],
	"wudang_moon": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(12.4, 1.8, -12.2), 2],
	"wudang_pine": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(-11.8, 1.8, -8.9), 1],
	"wudang_yard": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(-14.5, 0.0, 3.2), 1],
	"wdhall_door": ["S05_wudang_hall", "from_yard", Vector3(0.0, 0.0, 4.0), 3],
	"wdhall_master": ["S05_wudang_hall", "from_yard", Vector3(0.9, 0.0, 0.4), 3],
	"wdhall_talk": ["S05_wudang_hall", "from_yard", Vector3(1.5, 0.0, -0.6), 3, "npc_wudang_qingxu"],
	"wdhall_altar": ["S05_wudang_hall", "from_yard", Vector3(1.7, 0.0, -0.6), 3],
	"wdfolk_gate": ["S05_wudang_mountain", "from_road", Vector3(-1.8, -6.71, 43.9), 1],
	"wdfolk_steps": ["S05_wudang_mountain", "from_mountain", Vector3(3.2, -2.0, 24.8), 2],
	"wdfolk_yard": ["S05_wudang_mountain", "from_moon_gate", Vector3(26.4, 1.8, -16.6), 1],
	"wdfolk_terrace": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(-9.0, 1.8, -8.9), 1],
	"wdfolk_talk": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(-9.4, 1.8, -9.2), 1, "npc_wd_laotian"],
	"wdwild_gate": ["S05_wudang_wild", "from_yard", Vector3(0.0, 2.0, 9.0), 3],
	"wdwild_fork": ["S05_wudang_wild", "from_yard", Vector3(0.2, 2.0, 3.4), 3],
	"wdwild_woods": ["S05_wudang_wild", "from_yard", Vector3(-22.0, 2.9, -5.6), 1],
	"wdwild_climb": ["S05_wudang_wild", "from_yard", Vector3(-28.6, 4.0, -14.6), 3],
	"wdwild_herbs": ["S05_wudang_wild", "from_yard", Vector3(-19.0, 5.6, -23.0), 3],
	"wdwild_pool": ["S05_wudang_wild", "from_yard", Vector3(1.5, 1.3, -15.4), 3],
	"wdwild_chest": ["S05_wudang_wild", "from_yard", Vector3(-0.1, 1.3, -18.4), 2],
	"wdwild_log": ["S05_wudang_wild", "from_yard", Vector3(14.8, 1.95, -18.0), 2],
	"wdwild_pines": ["S05_wudang_wild", "from_yard", Vector3(27.6, 3.6, -7.2), 2],
	"wdwild_prints": ["S05_wudang_wild", "from_yard", Vector3(26.4, 3.4, -13.6), 3],
	"wdwild_slab": ["S05_wudang_wild", "from_yard", Vector3(16.0, 2.0, 3.0), 2],
	"wdwild_block": ["S05_wudang_wild", "from_yard", Vector3(31.0, 2.5, 6.6), 0],
	"wdback_wild": ["S05_wudang_mountain", "from_wild", Vector3(30.6, 3.96, -27.6), 3],
	"wddorm_door": ["S05_wudang_dorm", "from_yard", Vector3(0.0, 0.0, 2.6), 3],
	"wdalch_talk": ["S05_wudang_alchemy", "from_yard", Vector3(1.8, 0.0, 2.0), 3, "npc_wudang_songhe"],
	"wdalch_door": ["S05_wudang_alchemy", "from_yard", Vector3(0.0, 0.0, 3.3), 3],
	"wdalch_furnace": ["S05_wudang_alchemy", "from_yard", Vector3(-1.0, 0.4, 0.2), 3],
	"wdalch_desk": ["S05_wudang_alchemy", "from_yard", Vector3(3.0, 0.0, 1.0), 2],
	"wdback_enter": ["S05_wudang_mountain", "from_moon_gate", Vector3(17.4, 1.8, -12.8), 2],
	"wdback_yard": ["S05_wudang_mountain", "from_moon_gate", Vector3(32.0, 1.8, -14.6), 3],
	"wdback_stairs": ["S05_wudang_mountain", "from_moon_gate", Vector3(34.0, 1.8, -17.2), 3],
	"wdback_furnace": ["S05_wudang_mountain", "from_moon_gate", Vector3(38.0, 3.96, -25.9), 3],
	"wdback_herbs": ["S05_wudang_mountain", "from_moon_gate", Vector3(39.7, 1.8, -13.6), 0],
	"wdback_path": ["S05_wudang_mountain", "from_moon_gate", Vector3(46.8, 1.8, -15.4), 2],
	"wdback_pavilion": ["S05_wudang_mountain", "from_moon_gate", Vector3(52.4, 2.1, -15.6), 3],
	"wudang_landing": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(-1.0, -2.0, 21.0), 1],
	"wudang_climb": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(0.0, -3.4, 30.0), 3],
	"wudang_pool": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(-5.6, -2.0, 21.4), 1],
	"wudang_lane": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(19.4, 0.0, 4.0), 2],
	"wudang_lane_top": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(24.6, 0.0, -1.6), 3],
	"wudang_lane_yard": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(24.6, 1.8, -9.0), 0],
	"wudang_slope": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(2.0, -2.7, 27.8), 1],
	"wudang_paifang": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(0.0, -5.6, 36.5), 3],
	"wudang_east": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(10.0, 0.04, 2.4), 2],
	"map_luoyang": ["W00_world_map", "from_luoyang", Vector3(168.0, 0.64, 93.8), 0],
	"map_road": ["W00_world_map", "from_luoyang", Vector3(186.0, 0.66, 97.8), 2],
	"map_bandits": ["W00_world_map", "from_luoyang", Vector3(199.4, 0.69, 103.6), 2],
	"map_cuihu": ["W00_world_map", "from_cuihu", Vector3(290.6, 0.68, 138.8), 2],
	"map_cuihu_road": ["W00_world_map", "from_cuihu", Vector3(256.0, 0.66, 126.0), 2],
	"map_ferry": ["W00_world_map", "from_wudang", Vector3(178.4, 0.45, 138.9), 3],
	"map_wudang": ["W00_world_map", "from_wudang", Vector3(138.6, 0.83, 140.8), 3],
	"map_tiger": ["W00_world_map", "from_wudang", Vector3(154.4, 0.79, 144.2), 1],
	"map_heifeng": ["W00_world_map", "from_heifeng", Vector3(221.6, 0.82, 113.3), 2],
	"sg_bridge": ["C01_ly_south_gate", "from_road", Vector3(0.0, 0.32, 4.6), 3],
	"sg_sight": ["C01_ly_south_gate", "from_road", Vector3(0.6, 0.0, 12.6), 3, "scene:ly_first_sight:4.6"],
	"sg_road": ["C01_ly_south_gate", "from_road", Vector3(2.8, 0.0, 15.6), 3],
	"sg_gate": ["C01_ly_south_gate", "from_city", Vector3(0.0, 0.32, -2.4), 3],
	"sg_tea": ["C01_ly_south_gate", "from_city", Vector3(-10.4, 0.32, -1.4), 3],
	"sg_carts": ["C01_ly_south_gate", "from_city", Vector3(12.0, 0.32, -0.6), 3],
	"sg_bank": ["C01_ly_south_gate", "from_road", Vector3(-8.0, 0.0, 13.4), 1],
	"sq_center": ["C01_luoyang_city", "plaza", Vector3(0.0, -0.45, 4.4), 3],
	"sq_gate": ["C01_luoyang_city", "from_east_road", Vector3(0.0, -1.05, 21.4), 3],
	"sq_inn": ["C01_luoyang_city", "plaza", Vector3(-14.0, 0.0, -2.0), 3],
	"sq_wuguan": ["C01_luoyang_city", "plaza", Vector3(13.2, 0.0, -2.0), 3],
	"sq_south": ["C01_luoyang_city", "plaza", Vector3(0.0, -1.05, 18.5), 3],
	"sq_slope": ["C01_luoyang_city", "plaza", Vector3(0.0, 1.3, -10.6), 0],
	"sq_west": ["C01_luoyang_city", "plaza", Vector3(-25.0, 0.0, -1.6), 3],
	"sq_east": ["C01_luoyang_city", "plaza", Vector3(24.0, 0.0, -1.6), 3],
	"nt_center": ["C01_luoyang_city", "plaza", Vector3(0.0, 4.0, -24.5), 3],
	"nt_escort": ["C01_luoyang_city", "plaza", Vector3(-8.6, 4.0, -26.7), 3],
	"nt_yamen": ["C01_luoyang_city", "plaza", Vector3(10.2, 4.0, -27.2), 3],
	"nt_west": ["C01_luoyang_city", "plaza", Vector3(-25.6, 4.45, -26.7), 3],
	"nt_cloth": ["C01_luoyang_city", "plaza", Vector3(-32.6, 4.45, -26.2), 3],
	"nt_court": ["C01_luoyang_city", "plaza", Vector3(-25.0, 4.45, -33.4), 3],
	"nt_podium": ["C01_luoyang_city", "plaza", Vector3(-11.6, 4.9, -32.0), 1],
	"nt_steps": ["C01_luoyang_city", "plaza", Vector3(-18.0, 4.45, -23.4), 1],
	"nt_side": ["C01_luoyang_city", "plaza", Vector3(-20.0, 4.45, -21.8), 0],
	"nt_smith": ["C01_luoyang_city", "plaza", Vector3(24.4, 4.0, -26.9), 3],
	"sq_yard": ["C01_luoyang_city", "plaza", Vector3(11.8, 0.0, -7.2), 3],
	"sq_school": ["C01_luoyang_city", "plaza", Vector3(-9.0, 0.0, -5.0), 3],
	"nt_yard": ["C01_luoyang_city", "plaza", Vector3(30.0, 4.0, -31.4), 1],
	"nt_lions": ["C01_luoyang_city", "plaza", Vector3(9.6, 5.2, -35.4), 0],
	"et_snack": ["C01_luoyang_city", "plaza", Vector3(38.4, 0.0, -6.2), 3],
	"et_terrace": ["C01_luoyang_city", "plaza", Vector3(52.0, 0.0, -6.4), 0],
	"et_east": ["C01_luoyang_city", "plaza", Vector3(89.6, 0.0, -2.4), 3],
	"wt_well": ["C01_luoyang_city", "plaza", Vector3(-65.6, 0.0, -6.6), 3],
	"nt_gate": ["C01_luoyang_city", "plaza", Vector3(0.0, 4.0, -34.0), 3],
	"wt_pawn": ["C01_luoyang_city", "plaza", Vector3(-36.0, 0.0, -2.4), 3],
	"wt_grocer": ["C01_luoyang_city", "plaza", Vector3(-46.4, 0.0, -2.2), 3],
	"wt_lane": ["C01_luoyang_city", "plaza", Vector3(-56.0, 0.0, -2.4), 3],
	"wt_market": ["C01_luoyang_city", "plaza", Vector3(-56.0, -0.9, -18.0), 3],
	"wt_yard": ["C01_luoyang_city", "plaza", Vector3(-67.0, 0.0, -2.4), 3],
	"wt_laundry": ["C01_luoyang_city", "plaza", Vector3(-77.0, 0.0, -2.2), 3],
	"wt_field": ["C01_luoyang_city", "plaza", Vector3(-70.0, 0.0, 1.8), 0],
	"et_west": ["C01_luoyang_city", "plaza", Vector3(36.0, 0.0, -1.9), 3],
	"et_tea": ["C01_luoyang_city", "plaza", Vector3(49.3, 0.0, -1.8), 3],
	"et_mid": ["C01_luoyang_city", "plaza", Vector3(62.0, 0.0, -1.8), 3],
	"et_silk": ["C01_luoyang_city", "plaza", Vector3(74.0, 0.0, -1.4), 3],
	"et_gate": ["C01_luoyang_city", "plaza", Vector3(81.0, 0.0, -6.0), 3],
	"et_dock": ["C01_luoyang_city", "plaza", Vector3(60.2, -1.2, 5.0), 0],
	"et_boats": ["C01_luoyang_city", "plaza", Vector3(74.0, -1.2, 5.4), 3],
	"et_quay": ["C01_luoyang_city", "plaza", Vector3(44.0, -1.2, 5.2), 0],
	"ly_talk_xu": ["C01_luoyang_city", "plaza", Vector3(9.4, 5.2, -35.8), 2, ["许照雪", "六扇门", "npc_ly_xu", "叫什么，从哪儿来，进城做什么。一样一样说，我记得慢。"]],
	"ly_talk_gu": ["C01_luoyang_city", "plaza", Vector3(-4.0, 0.0, -3.7), 1, ["顾砚舟", "洛邑书院", "npc_ly_gu", "武当来的？正好，我这本闲书里就缺一个武当弟子，你坐，我请茶。茶钱你出。"]],
	"ly_talk_pei": ["C01_luoyang_city", "plaza", Vector3(-9.3, 0.0, -3.6), 2, "npc_ly_pei"],
	"ly_pei": ["C01_luoyang_city", "plaza", Vector3(-9.0, 0.0, -2.8), 2],
	"ly_talk_tiebi": ["C01_ly_south_gate", "from_city", Vector3(8.6, 0.0, 12.9), 2, "npc_ly_tiebi"],
	"ly_tiebi": ["C01_ly_south_gate", "from_city", Vector3(4.0, 0.0, 14.2), 2],
	"ly_talk_scholar": ["C01_ly_shuyuan_hall", "from_city", Vector3(1.35, 0.0, -0.9), 3, "npc_luoyang_scholar"],
	"heifeng_road": ["T02_heifeng_road_proto", "from_east", Vector3(3.0, 0.65, 1.6), 1],
	"heifeng_west": ["T02_heifeng_road_proto", "from_west", Vector3(-12.2, 0.65, 1.7), 2],
	"heifeng_wreck": ["T02_heifeng_road_proto", "from_west", Vector3(-6.6, 0.65, 2.3), 2],
	"heifeng_east": ["T02_heifeng_road_proto", "from_east", Vector3(11.0, 0.65, 1.8), 1],
	"cuihu": ["T01_watertown_proto", "default", Vector3(0.95, 0.72, 1.25), 2],
	"cuihu_house": ["T01_watertown_proto", "default", Vector3(4.18, 1.40, -0.42), 0],
	"cv_ferry": ["T01_watertown_proto", "default", Vector3(25.8, 0.74, 8.6), 3],
	"cv_homes": ["T01_watertown_proto", "default", Vector3(19.6, 0.67, 2.2), 1],
	"cv_deck_east": ["T01_watertown_proto", "default", Vector3(9.4, 0.7, 2.0), 1],
	"cv_zhou": ["T01_watertown_proto", "default", Vector3(-26.0, 0.7, 2.6), 1],
	"cv_field": ["T01_watertown_proto", "default", Vector3(-33.0, 0.7, 1.6), 1],
	"cv_bridge": ["T01_watertown_proto", "default", Vector3(0.5, 0.72, 1.6), 1],
	"cv_yard": ["T01_watertown_proto", "default", Vector3(-16.6, 0.67, 2.6), 1],
	"cv_stone": ["T01_watertown_proto", "default", Vector3(-9.1, 0.80, -6.0), 2],
	"cv_log": ["T01_watertown_proto", "default", Vector3(-3.6, 4.02, -16.4), 1],
	"cv_shrine": ["T01_watertown_proto", "default", Vector3(-14.6, 4.2, -14.4), 1],
	"cv_west": ["T01_watertown_proto", "default", Vector3(-42.4, 0.67, 1.0), 1],
	"inn": ["C01_ly_inn_hall", "from_city", Vector3(-0.3, 0.0, 0.9), 3],
	"wuguan_yard": ["C01_ly_wuguan_yard", "from_city", Vector3(0.0, 0.0, 1.2), 3],
	"shuyuan": ["C01_ly_shuyuan_hall", "from_city", Vector3(0.0, 0.0, 0.9), 3],
	"inn_corner": ["C01_ly_inn_hall", "from_city", Vector3(-4.5, 0.0, 3.0), 3],
	"wuguan_corner": ["C01_ly_wuguan_yard", "from_city", Vector3(-4.0, 0.0, 4.0), 3],
	"shuyuan_corner": ["C01_ly_shuyuan_hall", "from_city", Vector3(4.0, 0.0, 3.0), 3],
}


static func setup_capture(main_node: Node3D, spec: String) -> void:
	var spot_id := spec.get_slice("@", 0)
	if not SPOTS.has(spot_id):
		push_error("--capture-follow 没有这个站位：" + spot_id)
		return
	var spot: Array = SPOTS[spot_id]
	main_node.cutscene_player.abort() # 上一个站位的演出
	if spot[0] != main_node.world_router.current_region_id:
		main_node.world_router.travel_to(spot[0], spot[1], true)
	if spec.contains("@"):
		var look := spec.get_slice("@", 1).trim_prefix("rain").trim_prefix("-") # 季节、dusk，或者“季节-dusk”
		var dark := look.ends_with("dusk")
		look = look.trim_suffix("dusk").trim_suffix("-")
		var month := ["spring", "summer", "autumn", "winter"].find(look)
		if month >= 0 and str(main_node.world_router.get_region_data(spot[0]).get("region_type", "")) != "interior_room": # 跟着日历走的图：直接把日子拨过去，左上角的日期也对得上
			main_node.game_state.world_calendar["season_index"] = month
			main_node.game_state.world_calendar["day"] = GameStateStore.DAYS_PER_MONTH * 2 + 1
			main_node.world_router.refresh_atmosphere()
			main_node.hud.refresh_status()
		main_node.atmosphere_system.set_atmosphere_from_names(look if look != "" else main_node.atmosphere_system.get_season_name(), "precip" if spec.contains("@rain") else "clear", dark, true)
	main_node.player.set_pose(spot[2], spot[3], 0)
	main_node.atmosphere_system.snap_particles() # 不留上一季还没落完的
	main_node.hud.set_interact_prompt(false)
	main_node.newbie_village.escort.announce()
	main_node.dialogue_quest_manager.clear_toast() # 拨日子带出来的消息别挡画面
	if spot.size() > 4 and spot[4] is Array: # 剧情还没接上的人：名字、身份、立绘、一句话，只用来看立绘摆位
		var line: Array = spot[4]
		var view: SpeechView = main_node.dialogue_quest_manager.speech
		view.show_speech(line[0], line[1], null, line[2], line[3])
		view.complete_text()
	elif spot.size() > 4 and str(spot[4]).begins_with("scene:"): # 演到第几秒：scene:<演出>:<秒>
		main_node.cutscene_player.play(str(spot[4]).get_slice(":", 1))
		for _i in range(roundi(float(str(spot[4]).get_slice(":", 2)) * 30.0)):
			main_node.cutscene_player.tick(1.0 / 30.0)
		return
	elif spot.size() > 4: # 第五项：和谁说话
		main_node.dialogue_quest_manager.open_dialogue_for_npc(spot[4])
	main_node._on_preset_selected(0)
	main_node._snap_camera_to_preset(0)
	main_node._update_dof_focus()
	if OS.has_environment("DEMO_NO_DOF"): # 同 skill_demo.gd：云端软件渲染，景深会糊掉整张
		main_node._apply_dof(false)
	var region: Node = main_node.world_router.active_region_node
	if region == null and spot[0] == "T01_watertown_proto":
		region = main_node.village_land
	if region != null and region.has_method("sync_camera_occlusion"):
		region.call("sync_camera_occlusion", main_node.cam_cur_pos, main_node.player.position, true)


## 量帧数：--measure-spots=站位,站位@季节-dusk…。每处热身 60 帧、量 300 帧；窗口要在最前面，被挡住时系统不画，数字是假的
static func measure(main_node: Node3D, spots: String) -> void:
	var tree := main_node.get_tree()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	for spot: String in spots.split(","):
		setup_capture(main_node, spot)
		for _i in range(60):
			await tree.process_frame
		var worst := 0.0
		var t0 := Time.get_ticks_usec()
		var last := t0
		for _i in range(300):
			await tree.process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, float(now - last) / 1000.0)
			last = now
		print("[SPOT_FPS] %s fps=%.0f worst=%.1fms draws=%d" % [spot, 300.0e6 / float(last - t0), worst, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	tree.quit(0)
