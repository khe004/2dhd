class_name RegionWudangDorm
extends InteriorRoom

## 武当弟子房室内（区域 S05_wudang_dorm）：北墙一溜通铺睡六个人，西边衣箱和剑架，东边书案和脸盆架，中间火盆。

const HALF_W := 5.8
const Z_NORTH := -4.0
const Z_SOUTH := 4.1
const BED := Vector3(0.0, 0.0, -3.05)
const BED_Y := 0.66
const CHESTS := [Vector3(-5.2, 0.0, -0.2), Vector3(-5.2, 0.0, 1.3)]
const DESK := Vector3(4.6, 0.0, -0.4)
const BASIN := Vector3(5.3, 0.0, 1.5)
const ROBES := Vector3(-5.1, 0.0, -2.8)
const BRAZIER := Vector3(1.2, 0.0, 0.2)
const LAMPS := [Vector3(5.2, 0.0, -2.9), Vector3(-3.4, 0.0, -1.3)]


static func sample_walkable_height(p: Vector2, _is_upper: bool = false) -> float:
	if absf(p.x) > HALF_W or p.y < Z_NORTH or p.y > Z_SOUTH or p.y > 3.7 and absf(p.x) > 1.25:
		return -999.0
	return 0.0


func build() -> Dictionary:
	begin("Region_S05_WudangDorm", "RegionS05DormCollisions", ["WD_SwordRack"])
	kit_glb = "wd_dorm_in.glb"
	var root := group("DormRoom")
	_part(root, "WD_Shell", Vector3.ZERO)
	_part(root, "WD_Bed", BED)
	for i in range(6):
		_part(root, "WD_Bedding" if i in [1, 4] else "WD_Folded", BED + Vector3(-3.55 + i * 1.42, BED_Y, 0.0), 0.0, "WD_Bedding_%d" % i)
	for i in range(CHESTS.size()):
		_part(root, "WD_Chest", CHESTS[i], 90.0, "WD_Chest_%d" % i)
		box_col(CHESTS[i] + Vector3(0.0, 0.5, 0.0), Vector3(0.9, 1.0, 1.4))
	_part(root, "WD_SwordRack", Vector3(-5.62, 0.0, 2.9), 90.0)
	_part(root, "WD_Desk", DESK)
	_part(root, "WT_Cushion", DESK + Vector3(0.0, 0.0, 0.95), 0.0, "WD_Cushion", "wd_taiji.glb")
	_part(root, "WD_Basin", BASIN, -90.0)
	_part(root, "WD_Robes", ROBES)
	_part(root, "WD_Brazier", BRAZIER)
	_glow_box(root, "Coals", BRAZIER + Vector3(0.0, 0.33, 0.0), Vector3(0.44, 0.06, 0.44), _glow_mat(Color(1.0, 0.40, 0.12), 2.4), 0.5)
	_omni(root, BRAZIER + Vector3(0.0, 0.9, 0.2), Color(1.0, 0.56, 0.28), 2.2, 5.0, true)
	root.add_child(puff("BrazierSparks", BRAZIER + Vector3(0.0, 0.4, 0.0), 10, 2.0, 0.03, Color(1.0, 0.55, 0.18), 0.4, Vector3(0.18, 0.02, 0.18)))
	_lamp_stands(root, "WD_LampStand", LAMPS)
	add_idle_figure("WD_Reader", "npc_wudang_disciple", DESK + Vector3(0.0, 0.0, 1.0), 3)
	var kit := MountainKit.new(root, collision_root, 76)
	kit.pave_brick(-5.98, 5.98, -4.18, 3.9, 0.0)
	_forecourt(kit, 6.0, 3.9, [-3.6, 3.6])
	_wall_cols(6.0, -4.2, 3.9, 1.3)
	box_col(BED + Vector3(0.0, 0.8, 0.0), Vector3(8.8, 1.6, 2.3))
	box_col(DESK + Vector3(0.0, 0.5, 0.0), Vector3(1.9, 1.0, 0.86))
	box_col(ROBES + Vector3(0.0, 1.0, 0.0), Vector3(1.9, 2.0, 0.6))
	box_col(Vector3(-5.6, 0.9, 2.9), Vector3(0.7, 1.8, 2.0))
	cyl_col(BASIN, 0.42, 1.5)
	cyl_col(BRAZIER, 0.55, 1.0)
	_omni(root, Vector3(0.0, 3.0, 3.4), Color(0.86, 0.88, 0.90), 1.5, 7.5) # 门口天光
	_omni(root, Vector3(0.0, 3.2, -1.6), Color(1.0, 0.84, 0.62), 1.3, 5.5)
	_omni(root, Vector3(4.2, 2.4, 1.2), Color(1.0, 0.80, 0.54), 1.4, 5.0)
	return enclosed_result(0.78, 0.0)
