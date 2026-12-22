class_name BattleStageWildRoad
extends BattleStage

## 荒郊野道棋盘（任务 #30）：叛门追杀发生在黑风官道一类的野外，草地里一条踩出来的土路，背后是崖壁竹林，南侧临河，
## 不出现翠湖小筑或武当山门。网格、镜头、景深沿用 BattleStage，南侧河道用共用水面。

## 土路折线，按现在的盘面写：每点 = 世界 X、世界 Z、半宽。主路从西南斜穿到东边，一条岔路往北进竹林
const ROAD_PATHS := [
	[Vector3(-24.0, 5.2, 1.0), Vector3(-10.0, 4.7, 0.95), Vector3(-6.2, 4.0, 0.75), Vector3(-3.4, 2.6, 0.95), Vector3(-0.4, 1.5, 0.60), Vector3(2.4, 0.2, 0.95), Vector3(4.8, -1.7, 1.15), Vector3(8.0, -2.6, 0.80), Vector3(13.0, -2.2, 1.0), Vector3(24.0, -3.4, 1.1)],
	[Vector3(4.4, -1.6, 0.8), Vector3(3.0, -4.0, 0.55), Vector3(0.6, -5.7, 0.75), Vector3(-1.6, -8.4, 0.7), Vector3(-2.4, -14.0, 0.8)],
]


## 野花丛：世界 X、世界 Z、半宽，全部在棋盘外
const FLOWER_BEDS := [Vector3(-9.8, -6.5, 1.3), Vector3(-5.6, -6.9, 1.0), Vector3(1.9, -6.8, 0.9), Vector3(6.8, -6.8, 1.4), Vector3(11.4, -6.4, 1.2), Vector3(-10.6, -1.5, 1.0), Vector3(10.4, 2.4, 1.1)]


func get_stage_id() -> String:
	return "wild_road"


## 全露天，没有遮雨的地方
func get_shelter_box() -> AABB:
	return AABB(Vector3(999.0, 999.0, 999.0), Vector3.ZERO)


func uses_line_grid() -> bool:
	return true


func _build_scenery() -> void:
	var mat_ground := GroundBlend.make_material(ROAD_PATHS, 3.0, 0.42)
	var mat_under := _make_world_season_mat("cliff", 8, TextureLoader.pixel_uv_scale_for("cliff"), Color(0.32, 0.40, 0.35), 0.94, 0.80)
	var mat_stone := _make_world_season_mat("stone_block", 3, TextureLoader.pixel_uv_scale_for("stone_block"), Color(0.72, 0.74, 0.72), 0.90, 0.70)
	var mat_tuft := GroundBlend.make_tuft_material()
	battle_world_mats = [mat_ground, mat_under, mat_stone, mat_tuft]

	_build_ground(mat_ground, mat_under, mat_stone)
	_build_tufts(mat_tuft)
	_build_cliffs_and_bamboo()
	_build_roadside()


## 整片野地一块平台（顶面 Y=0.72），草和土路都由地面材质画，没有路基和路肩的硬边；南缘临河
func _build_ground(mat_ground: Material, mat_under: Material, mat_stone: Material) -> void:
	var root := Node3D.new()
	root.name = "WildRoadTerrain"
	add_child(root)
	const L := WaterSystem.LAYER_ABOVE_WATER
	_add_box(root, Vector3(0.0, 0.44, -3.50), Vector3(44.0, 0.56, 18.70), mat_ground, L, Vector3.ZERO, "WildGround")
	_add_box(root, Vector3(0.0, 0.09, 1.00), Vector3(44.2, 0.14, 9.90), mat_under, L, Vector3.ZERO, "BankWetTrim")
	_add_box(root, Vector3(0.0, -0.665, 1.00), Vector3(44.4, 1.37, 10.10), mat_under, WaterSystem.LAYER_MAIN_ONLY, Vector3.ZERO, "BankUnderBase", false)
	# 路边界石
	_add_box(root, Vector3(-6.10, 1.16, -4.75), Vector3(0.42, 0.90, 0.20), mat_stone, L, Vector3(0.0, 10.0, 3.0), "Milestone")
	_add_box(root, Vector3(-6.10, 0.80, -4.75), Vector3(0.62, 0.18, 0.40), mat_stone, L, Vector3(0.0, 10.0, 0.0), "MilestoneBase")


## 草丛直接按现在的盘面撒，挂在带偏移的节点下，不参与布景外推。盘内稀一些，只盖住一点格子边
func _build_tufts(mat_tuft: ShaderMaterial) -> void:
	var board := Rect2(-float(COLS) * CELL_SIZE * 0.5, GRID_CENTER_Z - float(ROWS) * CELL_SIZE * 0.5, float(COLS) * CELL_SIZE, float(ROWS) * CELL_SIZE)
	var y := GRID_Y - 0.01
	var holder := Node3D.new()
	holder.name = "WildTufts"
	add_child(holder)
	holder.set_meta(NO_FIT_META, true)
	GroundBlend.scatter_tufts(holder, board, y, ROAD_PATHS, 190, mat_tuft, 11).name = "TuftsBoard"
	GroundBlend.scatter_tufts(holder, Rect2(-20.0, -13.0, 40.0, board.position.y + 13.0), y, ROAD_PATHS, 620, mat_tuft, 12, 0.30).name = "TuftsNorth"
	GroundBlend.scatter_tufts(holder, Rect2(-20.0, board.end.y, 40.0, 1.6), y, ROAD_PATHS, 130, mat_tuft, 13, 0.15).name = "TuftsSouth"
	for side in [-1.0, 1.0]:
		var x0 := board.end.x if side > 0.0 else -20.0
		GroundBlend.scatter_tufts(holder, Rect2(x0, board.position.y, 20.0 - board.end.x, board.size.y), y, ROAD_PATHS, 260, mat_tuft, 14 + int(side), 0.22).name = "TuftsSide%d" % (1 if side > 0.0 else 0)
	# 石头和护栏脚下成片的野花
	for i in range(FLOWER_BEDS.size()):
		var f: Vector3 = FLOWER_BEDS[i]
		GroundBlend.scatter_tufts(holder, Rect2(f.x - f.z, f.y - 0.45, f.z * 2.0, 0.9), y, ROAD_PATHS, int(f.z * 26.0), mat_tuft, 30 + i, 0.75, board).name = "WildFlowers_%d" % i


func _build_cliffs_and_bamboo() -> void:
	var root := Node3D.new()
	root.name = "WildRoadCliffs"
	add_child(root)
	var parts := ["Cliff_Left", "Cliff_Right", "Cliff_Gorge"]
	for i in range(6):
		var x := -19.0 + 7.6 * float(i)
		GlbLoader.instantiate_kit_part("cliff_kit.glb", parts[i % 3], root, Vector3(x, -0.20, -11.2 - 0.5 * float(i % 2)), Vector3(0.0, [10.0, -8.0, 6.0][i % 3], 0.0), Vector3(1.30, 1.34, 1.18), "WildCliff_%d" % i)

	# 竹丛避开正中，留出能看见崖壁的口子
	var bamboo := [
		[-15.0, -6.2, 22.0], [-12.4, -7.4, 108.0], [-10.2, -5.9, -36.0], [-7.8, -7.0, 74.0], [-5.0, -7.6, -112.0],
		[4.6, -7.4, 42.0], [7.2, -6.4, -68.0], [9.6, -7.2, 128.0], [12.0, -5.9, 16.0], [14.8, -7.0, -84.0],
	]
	for i in range(bamboo.size()):
		var b: Array = bamboo[i]
		GlbLoader.instantiate_glb("bamboo_cluster.glb", root, Vector3(b[0], 0.70, b[1]), Vector3(0.0, b[2], 0.0), Vector3.ONE * (1.0 + 0.04 * float(i % 3)), "WildBamboo_%02d" % i)
	GlbLoader.instantiate_glb("willow_left.glb", root, Vector3(-9.60, 0.68, -5.10), Vector3(0.0, 18.0, 0.0), Vector3.ONE * 0.96, "WildWillow")
	# 远处两侧各一棵老松，挡住平直的地平线
	GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_AncientPine", root, Vector3(-13.2, 0.70, -8.6), Vector3(0.0, 40.0, 0.0), Vector3.ONE * 0.9, "WildPine_0")
	GlbLoader.instantiate_kit_part("wd_pine_steps.glb", "WD_AncientPine", root, Vector3(3.0, 0.70, -9.0), Vector3(0.0, 200.0, 0.0), Vector3.ONE * 0.8, "WildPine_1")


func _build_roadside() -> void:
	var root := Node3D.new()
	root.name = "WildRoadside"
	add_child(root)
	# 歪倒的护栏、弃置的货箱，全部在棋盘之外（棋盘 Z 为 -3.65 ~ 4.05）。
	# 护栏只放北侧：出招时镜头压得很低，南侧立起来的东西会挡住南排的脚
	var fences := [
		[Vector3(-4.30, 0.72, -4.45), Vector3(0.0, 4.0, 0.0)], [Vector3(-2.70, 0.72, -4.50), Vector3(0.0, -6.0, 0.0)],
		[Vector3(-0.70, 0.68, -4.75), Vector3(20.0, -24.0, 10.0)], [Vector3(6.30, 0.72, -4.45), Vector3(0.0, 0.0, 0.0)], [Vector3(7.85, 0.72, -4.45), Vector3(0.0, 5.0, 0.0)],
	]
	for i in range(fences.size()):
		GlbLoader.instantiate_glb("prop_fence_seg.glb", root, fences[i][0], fences[i][1], Vector3.ONE, "WildFence_%d" % i)
	GlbLoader.instantiate_glb("prop_crate.glb", root, Vector3(3.10, 0.72, -4.85), Vector3(0.0, 24.0, 0.0), Vector3.ONE, "WildCrate_0")
	GlbLoader.instantiate_glb("prop_crate.glb", root, Vector3(3.95, 0.72, -5.15), Vector3(0.0, -18.0, 0.0), Vector3.ONE * 0.86, "WildCrate_1")
	GlbLoader.instantiate_glb("prop_barrel.glb", root, Vector3(2.25, 0.94, -4.95), Vector3(84.0, 32.0, 0.0), Vector3.ONE * 0.92, "WildBarrel")

	var rocks := [
		[Vector3(-7.90, 0.52, -5.20), 20.0, 1.20], [Vector3(1.00, 0.50, -5.90), 130.0, 1.25], [Vector3(5.20, 0.52, -5.60), 52.0, 1.10], [Vector3(9.60, 0.50, -4.90), -95.0, 1.25],
		[Vector3(-8.40, -0.08, 6.10), 35.0, 1.15], [Vector3(-2.00, -0.08, 6.15), 115.0, 1.20], [Vector3(3.60, -0.08, 6.10), -55.0, 1.10], [Vector3(8.80, -0.08, 6.10), 22.0, 1.18],
	]
	for i in range(rocks.size()):
		GlbLoader.instantiate_kit_part("shore_rock_kit.glb", "ShoreRock_0%d" % (i % 5 + 1), root, rocks[i][0], Vector3(0.0, rocks[i][1], 0.0), Vector3.ONE * float(rocks[i][2]), "WildRock_%d" % i)
	var shrubs := [[-5.20, -5.30], [-1.80, -5.60], [6.90, -5.20], [11.20, -4.80], [-11.40, -4.90]]
	for i in range(shrubs.size()):
		GlbLoader.instantiate_kit_part("shrub_kit.glb", "Shrub_0%d" % (i % 3 + 1), root, Vector3(shrubs[i][0], 0.70, shrubs[i][1]), Vector3(0.0, 47.0 * float(i), 0.0), Vector3.ONE * 1.1, "WildShrub_%d" % i)
