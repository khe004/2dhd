class_name WorldMapTowns
extends RefCounted

## 大地图上缩小的翠湖、襄阳渡和武当山（看板 #67）。洛阳城和黑风官道的山口在 RegionWorldMap 里。
## 每行：模型、部件（整个模型写空）、x、z、朝向、缩放、占地半径（草木让开这么远，0 是不让）

const CUIHU := [
	["cv_village", "CV_Gate", 294.2, 139.8, 62.0, 0.44, 0.0],
	["cv_village", "CV_House_A", 294.4, 136.2, 8.0, 0.36, 1.5],
	["cv_village", "CV_House_C", 297.2, 135.2, -6.0, 0.36, 1.5],
	["cv_village", "CV_House_B", 299.6, 137.0, 4.0, 0.36, 1.5],
	["cv_village", "CV_House_D", 302.4, 136.0, -10.0, 0.36, 1.5],
	["cv_village", "CV_House_A", 305.4, 137.0, 12.0, 0.36, 1.5],
	["cv_village", "CV_House_D", 295.4, 132.4, 5.0, 0.36, 1.5],
	["cv_village", "CV_House_B", 298.6, 131.8, -4.0, 0.36, 1.5],
	["cv_village", "CV_House_C", 301.8, 132.6, 9.0, 0.36, 1.5],
	["cv_village", "CV_House_A", 308.4, 134.6, -8.0, 0.36, 1.5],
	["cv_village", "CV_Shrine", 291.4, 135.0, 10.0, 0.40, 0.8],
	["cv_village", "CV_Stable", 295.4, 143.4, 184.0, 0.32, 1.4],
	["cv_village", "CV_House_C", 298.6, 143.2, 175.0, 0.36, 1.5],
	["ly_teahouse", "", 302.2, 142.6, 0.0, 0.30, 1.8],
	["cv_village", "CV_Pavilion", 309.4, 141.4, 0.0, 0.36, 1.0],
	["cv_village", "CV_NetRack", 293.0, 144.2, 10.0, 0.42, 0.8],
	["cv_village", "CV_FishRack", 305.6, 142.6, -20.0, 0.42, 0.7],
	["cv_village", "CV_Cart", 291.6, 141.6, 24.0, 0.44, 0.8],
	["bamboo_cluster", "", 292.4, 132.4, 0.0, 0.30, 0.8], ["bamboo_cluster", "", 293.2, 130.6, 70.0, 0.32, 0.8],
	["bamboo_cluster", "", 304.8, 131.6, 30.0, 0.31, 0.8], ["bamboo_cluster", "", 311.6, 135.0, 140.0, 0.30, 0.8],
]
const XIANGYANG := [
	["ly_inn", "", 183.0, 142.6, -4.0, 0.25, 1.5],
	["ly_house_c", "", 186.0, 144.0, 6.0, 0.25, 1.4],
	["ly_house_a", "", 188.6, 146.2, -6.0, 0.25, 1.4],
	["ly_house_d", "", 183.4, 146.2, 3.0, 0.25, 1.4],
	["ly_house_b", "", 186.2, 148.0, -3.0, 0.25, 1.4],
	["ly_house_c", "", 180.8, 147.8, -5.0, 0.25, 1.4],
	["cv_village", "CV_Stable", 179.8, 144.8, 176.0, 0.30, 1.3],
	["cv_village", "CV_Cart", 176.6, 143.8, 30.0, 0.46, 0.9],
	["cv_village", "CV_NetRack", 174.6, 138.8, 14.0, 0.42, 0.8],
]
const WUDANG := [
	["wd_gate", "WG_Paifang", 138.0, 137.7, 0.0, 0.32, 1.4],
	["wd_taiji_plaza", "", 138.0, 133.4, 0.0, 0.26, 1.6],
	["wd_taiji", "WT_Hall", 138.0, 130.4, 0.0, 0.24, 2.7],
	["wd_taiji", "WT_Dorm", 134.0, 133.0, 58.0, 0.22, 1.3],
	["wd_taiji", "WT_Dorm", 142.0, 133.0, -58.0, 0.22, 1.3],
	["wd_cliff_pavilion", "", 146.0, 137.6, 20.0, 0.32, 1.1],
]
## 湖上、江上的小船：x、z、朝向、缩放
const SKIFFS := [[296.6, 150.2, 14.0, 0.62], [303.6, 147.6, -28.0, 0.62], [310.0, 150.4, 40.0, 0.62], [288.4, 151.2, -8.0, 0.62], [196.4, 143.0, 38.0, 0.62], [160.6, 131.4, 24.0, 0.62]]
const WUDANG_PINES := [[134.8, 137.6, 0.30], [141.2, 137.2, 0.27], [133.6, 135.4, 0.30], [142.6, 135.6, 0.30], [135.0, 129.4, 0.32], [141.2, 129.2, 0.30], [148.0, 138.2, 0.27]]
const ROCKS := [[132.0, 138.6, 2.0, 1.4, 20.0], [130.4, 135.4, 3.6, 3.6, -30.0], [143.8, 137.0, 1.8, 1.2, 50.0], [131.4, 131.0, 3.8, 5.2, 10.0], [144.8, 131.4, 3.8, 4.8, -24.0], [135.4, 127.4, 4.0, 5.6, 40.0], [140.8, 127.2, 4.0, 5.0, -60.0]]


static func build(map: Node3D) -> void:
	_town(map, "Cuihu", CUIHU)
	_town(map, "Xiangyang", XIANGYANG)
	var wd := _town(map, "Wudang", WUDANG)
	_wudang_steps(wd)
	var boats := MiniModels.new()
	for b: Array in SKIFFS:
		boats.put("cv_village", Vector3(b[0], RegionWorldMap.WATER_Y + 0.03, b[1]), b[2], b[3], "CV_Skiff")
	boats.commit(map, "Skiffs")
	SceneSign.post(map, "sign_cuihu_station", WorldMapLand.on_ground(Vector2(291.8, 137.6)), 0.75)
	SceneSign.post(map, "sign_xiangyangdu", WorldMapLand.on_ground(Vector2(180.8, 141.8)), 0.75)
	SceneSign.post(map, "sign_wudang", WorldMapLand.on_ground(Vector2(135.4, 139.2)), 0.6)
	SceneSign.post(map, "sign_heifeng_road", WorldMapLand.on_ground(Vector2(235.6, 116.0)), 0.75)


static func _town(map: Node3D, node_name: String, rows: Array) -> Node3D:
	var mini := MiniModels.new()
	for r: Array in rows:
		mini.put(r[0], WorldMapLand.on_ground(Vector2(r[2], r[3])) - Vector3(0.0, 0.04, 0.0), r[4], r[5], r[1])
	return mini.commit(map, node_name)


## 山门到太极广场的石阶，一级一级贴着坡铺；两边的山石和老松
static func _wudang_steps(root: Node3D) -> void:
	var mini := MiniModels.new()
	var z := 137.4
	while z > 134.8:
		mini.put("wd_kit", WorldMapLand.on_ground(Vector2(138.0, z)) - Vector3(0.0, 0.05, 0.0), 0.0, 0.8, "WK_Step_A")
		z -= 0.26
	for p: Array in WUDANG_PINES:
		mini.put("fol_pine_gnarled", WorldMapLand.on_ground(Vector2(p[0], p[1])) - Vector3(0.0, 0.05, 0.0), p[0] * 47.0, p[2])
	mini.commit(root, "Steps")
	var kit := MountainKit.new(root, null, 68)
	for i in range(ROCKS.size()):
		var r: Array = ROCKS[i]
		var part := "WK_Cliff_B" if float(r[3]) > 3.0 else "WK_Boulder_A"
		var box: AABB = MountainKit.part_mesh(part).get_aabb()
		var k := Vector3(float(r[2]) / box.size.x, (float(r[3]) + 0.5) / box.size.y, float(r[2]) * 0.8 / box.size.z)
		var foot := WorldMapLand.height(Vector2(r[0], r[1])) - 0.5
		CragFlora.grow(kit.cliff(part, Vector3(r[0], foot - box.position.y * k.y, r[1]), r[4], k), 680 + i, 0.5)


## 房子、石阶占着的地方，草木不往上长
static func is_taken(p: Vector2) -> bool:
	if absf(p.x - 138.0) < 1.0 and p.y > 130.0 and p.y < 138.0:
		return true
	for rows: Array in [CUIHU, XIANGYANG, WUDANG]:
		for r: Array in rows:
			if absf(p.x - float(r[2])) < float(r[6]) and absf(p.y - float(r[3])) < float(r[6]):
				return true
	return ROCKS.any(func(r: Array) -> bool: return p.distance_to(Vector2(r[0], r[1])) < float(r[2]) * 0.45)
