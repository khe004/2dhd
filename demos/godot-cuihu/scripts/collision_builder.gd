class_name CollisionBuilder
extends RefCounted

# Exact world placement constants matching parts.json & architecture_builder.gd
const LAYER_LOWER := 1
const LAYER_UPPER := 2
const LAYER_SHARED := 3 # Bits 1 | 2 (step cheek walls)

const TEAHOUSE_POS := Vector3(4.2, 0.71, -1.4)
const BARREL_DECK_L_POS := Vector3(2.25, 0.75, 2.06)
const BARREL_DECK_R_POS := Vector3(7.18, 0.75, 2.02)
# Explore-mode interactive training wooden dummy on central cobble plaza (100% clear of route & sprint tests)
const EXPLORE_DUMMY_POS := Vector3(-0.08, 0.72, 0.86)
const EXPLORE_DUMMY_RADIUS := 0.19


static func build(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "SceneCollisions"
	parent.add_child(root)

	var lower_body := StaticBody3D.new()
	lower_body.name = "Layer1_Lower"
	lower_body.collision_layer = LAYER_LOWER
	lower_body.collision_mask = 0
	root.add_child(lower_body)

	var shared_body := StaticBody3D.new()
	shared_body.name = "Layer12_SharedSteps"
	shared_body.collision_layer = LAYER_SHARED
	shared_body.collision_mask = 0
	root.add_child(shared_body)

	var upper_body := StaticBody3D.new()
	upper_body.name = "Layer2_Teahouse"
	upper_body.collision_layer = LAYER_UPPER
	upper_body.collision_mask = 0
	root.add_child(upper_body)

	_build_lower_layer(lower_body)
	_build_shared_steps(shared_body)
	_build_upper_layer(upper_body)

	return root


static func _add_box_col(body: StaticBody3D, center: Vector3, size: Vector3, rot_deg_y: float = 0.0, col_name: String = "BoxCol") -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	cs.rotation_degrees = Vector3(0.0, rot_deg_y, 0.0)
	body.add_child(cs)


static func _add_bounds_col(body: StaticBody3D, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col_name: String = "BoundsCol") -> void:
	var center := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var size := Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	_add_box_col(body, center, size, 0.0, col_name)


static func _add_cyl_col(body: StaticBody3D, center: Vector3, radius: float, height: float, col_name: String = "CylCol") -> void:
	var cs := CollisionShape3D.new()
	cs.name = col_name
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = center
	body.add_child(cs)


static func _add_wall_seg_col(body: StaticBody3D, p0_xz: Vector2, p1_xz: Vector2, y0: float, y1: float, thickness: float, col_name: String = "WallSeg") -> void:
	var delta := p1_xz - p0_xz
	var length := delta.length()
	if length < 0.01:
		return
	var mid := (p0_xz + p1_xz) * 0.5
	var yaw_deg := rad_to_deg(atan2(-delta.y, delta.x))
	_add_box_col(
		body,
		Vector3(mid.x, (y0 + y1) * 0.5, mid.y),
		Vector3(length, absf(y1 - y0), thickness),
		yaw_deg,
		col_name
	)


static func _build_lower_layer(body: StaticBody3D) -> void:
	# 1. Teahouse stone plinth footprint X in [1.43, 6.97], Z in [-3.47, 0.67]
	# Leaving central stone steps opening X in [3.22, 5.18] clear up to Z=0.55
	_add_bounds_col(body, 1.43, 3.22, 0.50, 2.20, -3.47, 0.67, "PlinthLeft")
	_add_bounds_col(body, 5.18, 6.97, 0.50, 2.20, -3.47, 0.67, "PlinthRight")
	_add_bounds_col(body, 3.22, 5.18, 0.50, 2.20, -3.47, 0.55, "PlinthBackSteps")
	# Seal narrow dead-end alley east of plinth (X in [6.95, 7.65], Z in [-0.95, 0.67])
	_add_bounds_col(body, 6.95, 7.65, 0.50, 2.20, -0.95, 0.67, "RightDeadEndBlocker")

	# 2. Crates (CrateIsland_0/1 & CrateDeckR_0/1/2)
	_add_box_col(body, Vector3(0.58, 1.25, 0.42), Vector3(0.48, 1.10, 0.48), 14.0, "CrateIslandCol")
	_add_box_col(body, Vector3(6.88, 1.25, 1.48), Vector3(0.52, 1.10, 0.52), 8.0, "CrateDeckR0Col")
	_add_box_col(body, Vector3(6.36, 1.25, 1.68), Vector3(0.42, 1.00, 0.42), -14.0, "CrateDeckR1Col")

	# 3. Barrels (BarrelDeckL & BarrelDeckR)
	_add_cyl_col(body, Vector3(BARREL_DECK_L_POS.x, 1.25, BARREL_DECK_L_POS.z), 0.22, 1.00, "BarrelDeckLCol")
	_add_cyl_col(body, Vector3(BARREL_DECK_R_POS.x, 1.25, BARREL_DECK_R_POS.z), 0.205, 1.00, "BarrelDeckRCol")

	# 3b. Interactive Martial Training Wooden Dummy on Island Cobble Plaza
	_add_cyl_col(body, Vector3(EXPLORE_DUMMY_POS.x, 1.22, EXPLORE_DUMMY_POS.z), EXPLORE_DUMMY_RADIUS, 1.00, "ExploreWoodDummyCol")

	# 4. Pier Floor Lantern (world 5.96, 0.72, 5.14)
	_add_box_col(body, Vector3(5.96, 1.20, 5.14), Vector3(0.36, 1.00, 0.36), 0.0, "PierLanternCol")

	# 5. Waterside Deck Timber Railings (leaving west entry Z in [0.68, 1.76] & pier entry X in [4.68, 6.18] open)
	_add_bounds_col(body, 1.27, 4.72, 0.65, 2.00, 2.35, 2.46, "DeckRailFrontL")
	_add_bounds_col(body, 6.14, 7.63, 0.65, 2.00, 2.35, 2.46, "DeckRailFrontR")
	_add_bounds_col(body, 1.27, 1.37, 0.65, 2.00, 1.77, 2.45, "DeckRailWestShort")
	_add_bounds_col(body, 1.27, 1.37, 0.65, 2.00, 0.57, 0.68, "DeckPostWestNorth")
	_add_bounds_col(body, 7.53, 7.63, 0.65, 2.00, -0.88, 2.45, "DeckRailEast")

	# 6. Wooden Pier Water-Edge Falloff Walls
	_add_bounds_col(body, 4.62, 4.72, 0.50, 2.00, 2.42, 5.38, "PierEdgeLeft")
	_add_bounds_col(body, 6.14, 6.24, 0.50, 2.00, 2.42, 5.38, "PierEdgeRight")
	_add_bounds_col(body, 4.62, 6.24, 0.50, 2.00, 5.30, 5.42, "PierEdgeFront")

	# 7. Stone Arch Bridge North & South Parapets (world X in [-5.85, -0.55], Z=0.80 & 2.40)
	_add_bounds_col(body, -5.85, -0.55, 0.60, 2.50, 0.72, 0.90, "BridgeParapetN")
	_add_bounds_col(body, -5.85, -0.55, 0.60, 2.50, 2.30, 2.48, "BridgeParapetS")

	# 8. Wooden Fences (matching architecture_builder.gd exact positions & rotations)
	var fences := [
		[Vector3(-11.45, 1.15, 4.95), -19.0, "FenceBankFL_0"],
		[Vector3(-10.00, 1.15, 4.45), -19.0, "FenceBankFL_1"],
		[Vector3(-8.55, 1.15, 3.95), -19.0, "FenceBankFL_2"],
		[Vector3(-10.65, 1.15, 1.53), -9.0, "FenceBankBL_0"],
		[Vector3(-9.18, 1.15, 1.30), -9.0, "FenceBankBL_1"],
		[Vector3(-7.72, 1.15, 1.07), -9.0, "FenceBankBL_2"],
		[Vector3(0.30, 1.20, 0.12), 4.0, "FenceIsland_0"],
	]
	for cfg in fences:
		_add_box_col(body, cfg[0], Vector3(1.50, 1.10, 0.14), cfg[1], cfg[2])

	# 9. Water-Edge & Shoreline Falloff Guards
	_add_wall_seg_col(body, Vector2(-0.58, 2.34), Vector2(1.32, 2.38), 0.50, 2.00, 0.14, "IslandShoreS")
	_add_wall_seg_col(body, Vector2(-0.55, 0.86), Vector2(-0.45, 0.14), 0.50, 2.00, 0.14, "IslandShoreNW")
	_add_wall_seg_col(body, Vector2(1.03, 0.08), Vector2(1.32, 0.62), 0.50, 2.00, 0.14, "IslandShoreNE")
	_add_wall_seg_col(body, Vector2(-7.00, 0.96), Vector2(-5.85, 0.84), 0.50, 2.00, 0.14, "BankShoreN")
	_add_wall_seg_col(body, Vector2(-7.86, 3.72), Vector2(-5.85, 2.36), 0.50, 2.00, 0.14, "BankShoreS")
	_add_wall_seg_col(body, Vector2(-11.39, 1.65), Vector2(-12.16, 5.19), 0.50, 2.00, 0.18, "BankWestCap")


static func _build_shared_steps(body: StaticBody3D) -> void:
	# Sloped carved side cheek walls (垂带石护墙) flanking stone steps X in [3.22, 5.18]
	_add_bounds_col(body, 3.06, 3.23, 0.65, 2.60, 0.56, 1.58, "StepsCheekLeft")
	_add_bounds_col(body, 5.17, 5.34, 0.65, 2.60, 0.56, 1.58, "StepsCheekRight")


static func _build_upper_layer(body: StaticBody3D) -> void:
	# 1. Plinth Perimeter Edge Guards (prevent falling off raised plinth except down steps X in [3.22, 5.18])
	_add_bounds_col(body, 1.43, 3.23, 1.20, 3.00, 0.62, 0.72, "PlinthEdgeFrontL")
	_add_bounds_col(body, 5.17, 6.97, 1.20, 3.00, 0.62, 0.72, "PlinthEdgeFrontR")
	_add_bounds_col(body, 1.40, 1.50, 1.20, 3.00, -3.47, 0.67, "PlinthEdgeLeft")
	_add_bounds_col(body, 6.90, 7.00, 1.20, 3.00, -3.47, 0.67, "PlinthEdgeRight")
	_add_bounds_col(body, 1.43, 6.97, 1.20, 3.00, -3.50, -3.40, "PlinthEdgeBack")

	# 2. Front Veranda Railings & Short Corner Return Railings (local z=1.75 -> world Z=0.35)
	_add_bounds_col(body, 1.88, 3.27, 1.20, 2.80, 0.32, 0.40, "VerandaRailFrontL")
	_add_bounds_col(body, 5.13, 6.52, 1.20, 2.80, 0.32, 0.40, "VerandaRailFrontR")
	_add_bounds_col(body, 1.75, 1.85, 1.20, 2.80, -0.18, 0.28, "VerandaRailSideL")
	_add_bounds_col(body, 6.55, 6.65, 1.20, 2.80, -0.18, 0.28, "VerandaRailSideR")

	# 3. All 10 Redwood Columns & Carved Stone Bases
	var col_xs: Array[float] = [-2.40, -0.85, 0.85, 2.40]
	var col_zs: Array[float] = [-1.70, 0.15, 1.75]
	for lx: float in col_xs:
		for lz: float in col_zs:
			if absf(lz - 0.15) < 0.01 and absf(absf(lx) - 0.85) < 0.01:
				continue
			var wx: float = TEAHOUSE_POS.x + lx
			var wz: float = TEAHOUSE_POS.z + lz
			_add_box_col(body, Vector3(wx, 2.10, wz), Vector3(0.28, 1.80, 0.28), 0.0, "ColumnCol")

	# 4. Teahouse Exterior Walls (leaving front doorway X in [3.50, 4.90] open)
	_add_bounds_col(body, 2.04, 3.50, 1.20, 3.20, -0.32, -0.18, "WallFrontL")
	_add_bounds_col(body, 4.90, 6.36, 1.20, 3.20, -0.32, -0.18, "WallFrontR")
	_add_bounds_col(body, 2.02, 2.18, 1.20, 3.20, -3.02, -0.18, "WallLeft")
	_add_bounds_col(body, 6.22, 6.38, 1.20, 3.20, -3.02, -0.18, "WallRight")
	_add_bounds_col(body, 2.04, 6.36, 1.20, 3.20, -3.04, -2.88, "WallBack")

	# 5. Open Double Lattice Doors angled outward (hinges at local +-0.65, 1.235)
	_add_box_col(body, Vector3(3.378, 2.25, 0.056), Vector3(0.56, 1.72, 0.06), -128.0, "DoorLeafL")
	_add_box_col(body, Vector3(5.022, 2.25, 0.056), Vector3(0.56, 1.72, 0.06), -52.0, "DoorLeafR")

	# 6. Interior Tea Table & 2 Square Wooden Stools
	_add_box_col(body, Vector3(4.20, 1.75, -1.35), Vector3(0.96, 0.70, 0.64), 0.0, "TeaTableCol")
	_add_box_col(body, Vector3(3.50, 1.65, -1.35), Vector3(0.32, 0.50, 0.32), 8.0, "StoolLeftCol")
	_add_box_col(body, Vector3(4.90, 1.65, -1.35), Vector3(0.32, 0.50, 0.32), -11.0, "StoolRightCol")
