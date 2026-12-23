class_name FollowCapture
extends RefCounted

## 默认跟随镜头的实机截图站位：--capture-follow=<png>,<站位>[@spring|summer|autumn|winter|dusk]。改镜头、景深、雾或遮挡后用它看效果。

## 区域、出生点、侠客位置、朝向
const SPOTS := {
	"wdgate_road": ["S05_wudang_gate", "from_road", Vector3(3.3, 0.0, 15.2), 3],
	"wdgate_court": ["S05_wudang_gate", "from_road", Vector3(0.4, 0.09, 7.2), 3],
	"wdgate_front": ["S05_wudang_gate", "from_road", Vector3(-0.6, 0.09, 2.2), 3],
	"wdgate_stairs": ["S05_wudang_gate", "from_road", Vector3(0.0, 0.95, -4.2), 3],
	"wdgate_shelter": ["S05_wudang_gate", "from_road", Vector3(8.6, 0.0, 14.8), 1],
	"wdgate_west": ["S05_wudang_gate", "from_road", Vector3(-10.0, 0.0, 7.5), 1],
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
	"wddorm_door": ["S05_wudang_dorm", "from_yard", Vector3(0.0, 0.0, 2.6), 3],
	"wdalch_talk": ["S05_wudang_alchemy", "from_yard", Vector3(1.8, 0.0, 2.0), 3, "npc_wudang_songhe"],
	"wdalch_door": ["S05_wudang_alchemy", "from_yard", Vector3(0.0, 0.0, 3.3), 3],
	"wdalch_furnace": ["S05_wudang_alchemy", "from_yard", Vector3(-1.0, 0.4, 0.2), 3],
	"wdalch_desk": ["S05_wudang_alchemy", "from_yard", Vector3(3.0, 0.0, 1.0), 2],
	"wdback_enter": ["S05_wudang_back", "from_moon_gate", Vector3(-13.6, 0.04, 3.4), 2],
	"wdback_yard": ["S05_wudang_back", "from_moon_gate", Vector3(1.0, 0.04, 1.6), 3],
	"wdback_stairs": ["S05_wudang_back", "from_moon_gate", Vector3(3.0, 0.04, -1.0), 3],
	"wdback_furnace": ["S05_wudang_back", "from_moon_gate", Vector3(7.0, 2.2, -9.7), 3],
	"wdback_herbs": ["S05_wudang_back", "from_moon_gate", Vector3(8.7, 0.04, 2.6), 0],
	"wdback_path": ["S05_wudang_back", "from_moon_gate", Vector3(15.8, 0.04, 0.8), 2],
	"wdback_pavilion": ["S05_wudang_back", "from_moon_gate", Vector3(21.4, 0.34, 0.6), 3],
	"wudang_east": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(10.0, 0.04, 2.4), 2],
	"luoyang_street": ["C01_luoyang_city", "plaza", Vector3(-1.2, 0.0, 3.2), 3],
	"luoyang_wuguan": ["C01_luoyang_city", "from_wuguan", Vector3(11.0, 0.0, 0.4), 3],
	"luoyang_north": ["C01_luoyang_city", "plaza", Vector3(4.0, 0.0, -18.0), 3],
	"heifeng_road": ["T02_heifeng_road_proto", "from_east", Vector3(3.0, 0.65, 1.6), 1],
	"heifeng_west": ["T02_heifeng_road_proto", "from_west", Vector3(-12.2, 0.65, 1.7), 2],
	"heifeng_wreck": ["T02_heifeng_road_proto", "from_west", Vector3(-6.6, 0.65, 2.3), 2],
	"heifeng_east": ["T02_heifeng_road_proto", "from_east", Vector3(11.0, 0.65, 1.8), 1],
	"cuihu": ["T01_watertown_proto", "default", Vector3(0.95, 0.72, 1.25), 2],
	"cuihu_house": ["T01_watertown_proto", "default", Vector3(4.18, 1.40, -0.42), 0],
	"luoyang_south": ["C01_luoyang_city", "plaza", Vector3(0.0, 0.0, 13.0), 3],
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
	if spot[0] != main_node.world_router.current_region_id:
		main_node.world_router.travel_to(spot[0], spot[1], true)
	if spec.contains("@"):
		var look := spec.get_slice("@", 1)
		main_node.atmosphere_system.set_atmosphere_from_names("autumn" if look == "dusk" else look, "clear", look == "dusk", true)
	main_node.player.set_pose(spot[2], spot[3], 0)
	main_node.hud.set_interact_prompt(false)
	if spot.size() > 4: # 第五项：和谁说话
		main_node.dialogue_quest_manager.open_dialogue_for_npc(spot[4])
	main_node._on_preset_selected(0)
	main_node._snap_camera_to_preset(0)
	main_node._update_dof_focus()
	var region: Node = main_node.world_router.active_region_node
	if region != null and region.has_method("sync_camera_occlusion"):
		region.call("sync_camera_occlusion", main_node.cam_cur_pos, main_node.player.position, true)
