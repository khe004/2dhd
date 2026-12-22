class_name CameraTrials
extends RefCounted

## 跟随镜头试看档位：只在带 --cam-trial=<档位> 或 --capture-cam 启动时生效，默认镜头不变。
## 室外 A 就是现在的默认参数；室内 A 用各内景自己的 camera_follow。选定后把数值写回默认镜头，再删掉本文件。

## 更轻的景深：焦点带放宽，强度减半
const LIGHT_DOF := {"dof_amount": 0.09, "dof_near_margin": 9.0, "dof_far_margin": 11.0, "dof_near_transition": 6.0, "dof_far_transition": 16.0}

const OUTDOOR := {
	"B": {"dist": 18.5, "pitch": 15.0, "yaw": 0.0, "look_h": 1.1, "fov": 26.0},
	"C": {"dist": 22.8, "pitch": 19.0, "yaw": 0.0, "look_h": 1.1, "fov": 26.0},
	"D": {"dist": 26.5, "pitch": 25.0, "yaw": 0.0, "look_h": 1.1, "fov": 26.0},
}
const INDOOR := {
	"B": {"dist": 13.2, "pitch": 16.5, "yaw": 0.0, "look_h": 1.4, "fov": 28.5},
	"C": {"dist": 17.6, "pitch": 17.0, "yaw": 0.0, "look_h": 1.9, "fov": 28.5},
}
## 雾按相机距离累积，镜头拉远后整屏发灰；按距离等比减薄，让侠客身上的雾量和现在一样
const BASE_DIST := 14.0

## 截图站位：区域、出生点、侠客位置、朝向
const SPOTS := {
	"wudang_taiji": ["S05_wudang_mountain", "from_taiji_plaza", Vector3(0.0, 1.25, 0.6), 3],
	"wudang_gate": ["S05_wudang_mountain", "from_mountain_gate", Vector3(0.0, 0.65, 11.6), 3],
	"luoyang_street": ["C01_luoyang_city", "plaza", Vector3(-1.2, 0.0, 3.2), 3],
	"luoyang_wuguan": ["C01_luoyang_city", "from_wuguan", Vector3(11.0, 0.0, 0.4), 3],
	"heifeng_road": ["T02_heifeng_road_proto", "from_east", Vector3(3.0, 0.65, 1.6), 1],
	"inn": ["C01_ly_inn_hall", "from_city", Vector3(-0.3, 0.0, 0.9), 3],
}

static var active: String = ""
static var keep_old_dof: bool = false
static var hide_gate: bool = false


static func follow_override(region_follow: Dictionary) -> Dictionary:
	var table := INDOOR if not region_follow.is_empty() else OUTDOOR
	if not table.has(active):
		return region_follow
	var out := region_follow.duplicate()
	out.merge(table[active], true)
	return out


static func dof_override(region_dof: Dictionary) -> Dictionary:
	return region_dof if keep_old_dof or active in ["", "A"] else LIGHT_DOF


static func fog_scale() -> float:
	return BASE_DIST / float(OUTDOOR[active]["dist"]) if OUTDOOR.has(active) else 1.0


static func setup_capture(main_node: Node3D, spot_id: String) -> void:
	var spot: Array = SPOTS[spot_id]
	main_node.world_router.travel_to(spot[0], spot[1], true)
	main_node.player.set_pose(spot[2], spot[3], 0)
	main_node.hud.set_hud_visible(false)
	main_node.dialogue_quest_manager.set_hud_visible(false)
	main_node.growth_panel_ui.set_hud_visible(false)
	main_node.hud.set_interact_prompt(false)
	main_node._on_preset_selected(0)
	main_node._snap_camera_to_preset(0)
	main_node._update_dof_focus()
	if hide_gate:
		(main_node.world_router.active_region_node as Node3D).find_child("WD_GatePaifang", true, false).visible = false
	var h: float = main_node._player_screen_height(main_node.cam_cur_pos, main_node.cam_cur_target, main_node.cam_cur_fov)
	print("[CAM_TRIAL] %s %s cell_half=%.1f" % [spot_id, active, h])
