class_name BattleStageHoushan
extends BattleStage

## 武当后山三张棋盘（任务 #84）的共用底子：草皮和土路、岩壁、成片的林子、林下草木，用的都是后山地图（#83）的贴图和模型。
## 坐标直接按现在的盘面写，不参与布景外推。子类给出 _paths()、_plan() 和自己的布景。
## 三条规矩：盘内只长到脚踝的草；盘南正中不立东西（出招镜头很低）；树冠不伸进盘面上空。

## 枝叶伸出多远（植物库的 canopy_radius_m 往上取整），离盘面至少留这么远
const REACH := {
	"fol_pine_gnarled": 3.7, "fol_pine_tall": 3.05, "fol_pine_young": 2.05, "fol_fir_spire": 1.65, "fol_fir_slender": 1.65,
	"fol_bush_round": 0.7, "fol_bush_sprawl": 0.95, "fol_bush_berry": 0.7, "fol_fern_broad": 1.0, "fol_fern_small": 0.65,
	"fol_tallgrass_clump": 0.6, "fol_tallgrass_reed": 0.5, "fol_wildflower_white": 0.4, "fol_wildflower_gold": 0.4,
}
const EXTENT := Rect2(-25.0, -25.0, 50.0, 36.0) # 草木种到哪

var holder: Node3D
var terraces: Array[Dictionary] = [] # {"poly": PackedVector2Array, "y"} 盘外高起来的坡台
var rocks: Array[Rect2] = [] # 石头占的地方，草木避开
var planted: Array[Dictionary] = [] # 合批的东西 {"id", "p", "scl"}，门禁按模型真实大小查有没有伸进盘面
var night_lights: Array[OmniLight3D] = [] # 月光和火塘，白天不亮
var north_edge := -30.0 # 平地到这里为止，再往北由子类接


static func board_rect() -> Rect2:
	return Rect2(-float(COLS) * CELL_SIZE * 0.5, GRID_CENTER_Z - float(ROWS) * CELL_SIZE * 0.5, float(COLS) * CELL_SIZE, float(ROWS) * CELL_SIZE)


## 到盘边的距离，盘内为负
static func off_board(p: Vector2) -> float:
	var r := board_rect()
	var d := (p - r.get_center()).abs() - r.size * 0.5
	return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() + minf(maxf(d.x, d.y), 0.0)


## 土路折线：世界 X、世界 Z、半宽
func _paths() -> Array:
	return []


## 露出碎石的地方：世界 X、世界 Z、半径
func _stony() -> Array:
	return []


func _plan() -> void:
	pass


func uses_shared_water() -> bool:
	return false


func uses_line_grid() -> bool:
	return true


func get_shelter_box() -> AABB:
	return AABB(Vector3(999.0, 999.0, 999.0), Vector3.ZERO)


func _build_scenery() -> void:
	holder = Node3D.new()
	holder.name = "Houshan"
	holder.set_meta(NO_FIT_META, true)
	add_child(holder)
	var ground := CragFlora.mountain_ground(GroundBlend.make_material(_paths(), 5.0, 0.55, 1.0))
	GroundBlend.add_rock(ground, _stony(), 0.04)
	var tuft := GroundBlend.make_tuft_material()
	battle_world_mats = [ground, tuft, CragFlora.material()]
	_plan()
	_build_ground(ground)
	_build_tufts(tuft)
	for m in MountainKit.all_materials(): # 岩壁和木作的材质要等都摆完再取
		battle_world_mats.append(m)


func _build_ground(ground: ShaderMaterial) -> void:
	var g := _add_box(holder, Vector3(0.0, 0.0, (north_edge + 24.0) * 0.5), Vector3(70.0, GRID_Y * 2.0, 24.0 - north_edge), ground, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "WildGround")
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(terraces.size()):
		var t: Dictionary = terraces[i]
		var mi := MeshInstance3D.new()
		mi.name = "Terrace_%d" % i
		mi.mesh = GroundBlend.make_ledge(t["poly"], float(t["y0"]), float(t["y"]), 840 + i)
		mi.material_override = ground
		mi.layers = WaterSystem.LAYER_ABOVE_WATER
		holder.add_child(mi)


func _build_tufts(mat: ShaderMaterial) -> void:
	var board := board_rect()
	var y := GRID_Y - 0.01
	GroundBlend.scatter_tufts(holder, board, y, _paths(), 170, mat, 21).name = "TuftsBoard"
	GroundBlend.scatter_tufts(holder, Rect2(-14.0, board.end.y, 28.0, 4.5), y, _paths(), 260, mat, 22, 0.12).name = "TuftsSouth"


func terrace(points: Array, y: float, y0: float = 0.4) -> void:
	terraces.append({"poly": PackedVector2Array(points), "y": y, "y0": y0})


## 某处地面多高；坡台边沿和水里返回 NAN（不种东西）
func ground_y(p: Vector2) -> float:
	var out := GRID_Y if p.y > north_edge else NAN
	for t: Dictionary in terraces:
		var poly: PackedVector2Array = t["poly"]
		var rim := INF
		for i in range(poly.size()):
			rim = minf(rim, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])))
		var inside := Geometry2D.is_point_in_polygon(p, poly)
		if rim < 0.55 and absf(float(t["y"]) - GRID_Y) > 0.05 or rim < 0.3 and not inside:
			return NAN
		if inside and (is_nan(out) or float(t["y"]) > out):
			out = t["y"]
	return out


## 一块岩石：中心、宽深、露出地面多高、转角。大的用崖壁件，小的用散石；上面自动长草
func rock(p: Vector2, size: Vector2, tall: float, yaw: float = 0.0, base_y: float = GRID_Y) -> void:
	var kit := MountainKit.new(holder)
	var part := "WK_Cliff_B" if size.x >= 7.0 else "WK_Cliff_A" if size.x > 3.0 else "WK_Boulder_A" if rocks.size() % 2 == 0 else "WK_Boulder_B"
	var box: AABB = MountainKit.part_mesh(part).get_aabb()
	var sunk := 1.2 if size.x > 3.0 else 0.4
	var k := Vector3(size.x / box.size.x, (tall + sunk) / box.size.y, size.y / box.size.z)
	var n := kit.cliff(part, Vector3(p.x, base_y - sunk - box.position.y * k.y, p.y), yaw, k)
	n.name = "HS_Rock_%d" % rocks.size()
	CragFlora.grow(n, 8400 + rocks.size(), 0.9)
	rocks.append(Rect2(p - size * 0.5, size))


func part(name_in_glb: String, p: Vector2, yaw: float = 0.0, node_name: String = "", glb: String = "wd_wild.glb") -> void:
	MountainKit.own_part(GlbLoader.instantiate_kit_part(glb, name_in_glb, holder, Vector3(p.x, GRID_Y, p.y), Vector3(0.0, yaw, 0.0), Vector3.ONE, name_in_glb if node_name == "" else node_name))
	rocks.append(Rect2(p - Vector2(0.9, 0.7), Vector2(1.8, 1.4)))


func night_light(pos: Vector3, reach: float, color: Color = Color(1.0, 0.64, 0.28), glow: float = 3.0) -> void:
	var l := OmniLight3D.new()
	l.name = "HoushanLight_%d" % night_lights.size()
	l.position = pos
	l.light_color = color
	l.omni_range = reach
	l.light_energy = 0.0
	l.omni_attenuation = 0.7
	l.set_meta("glow", glow)
	holder.add_child(l)
	night_lights.append(l)


func set_stage_active(active: bool) -> void:
	super(active)
	for l in night_lights:
		l.visible = active


func sync_dusk_fill(is_dusk: bool, is_winter: bool) -> void:
	super(is_dusk, is_winter)
	for l in night_lights:
		l.light_energy = float(l.get_meta("glow")) if is_dusk else 0.0


func near_rock(p: Vector2, gap: float) -> bool:
	return rocks.any(func(r: Rect2) -> bool: return r.grow(gap).has_point(p))


## 成片的树，按种类合批。open 里的地方不种（Rect2，留出看远景的口子）
func woods(kinds: Array, step: float, rng_seed: int, open: Array = []) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var beds := PlantBeds.new(rng_seed, ground_y)
	for iz in range(int(EXTENT.size.y / step)):
		for ix in range(int(EXTENT.size.x / step)):
			var p := EXTENT.position + Vector2((float(ix) + 0.5 * float(iz % 2)) * step, float(iz) * step) + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7))
			var id: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			var yaw := rng.randf_range(0.0, TAU)
			var scl := rng.randf_range(0.9, 1.2)
			var y := ground_y(p)
			if off_board(p) > 7.0 and rng.randf() < 0.55: # 外圈被前排挡住，种密了只费帧
				continue
			if is_nan(y) or off_board(p) < float(REACH[id]) * scl + 0.2 or p.y > 5.0 and absf(p.x) < 13.0:
				continue
			if near_rock(p, 0.4) or GroundBlend.path_distance(p, _paths()) < 0.6 or open.any(func(r: Rect2) -> bool: return r.has_point(p)):
				continue
			beds.put(id, Vector3(p.x, y - 0.05, p.y), yaw, scl)
			planted.append({"id": id, "p": p, "scl": scl})
	var root := Node3D.new()
	root.name = "HoushanWoods"
	holder.add_child(root)
	beds.commit(root)


## 单独点名的一棵树
func tree(id: String, p: Vector2, yaw: float, scl: float = 1.0) -> void:
	var y := ground_y(p)
	if is_nan(y):
		push_error("后山棋盘：%s 种在坡台边沿或水里 %s" % [id, p])
		y = GRID_Y
	GlbLoader.instantiate_glb(id + ".glb", holder, Vector3(p.x, y - 0.05, p.y), Vector3(0.0, yaw, 0.0), Vector3.ONE * scl, "HSTree_%d_%s" % [rocks.size(), id])
	rocks.append(Rect2(p - Vector2(0.5, 0.5), Vector2.ONE))


## 林下的灌木、蕨和高草；盘南只在两侧种
func undergrowth(kinds: Array, share: float, rng_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var beds := PlantBeds.new(rng_seed, ground_y)
	var step := 1.15
	for iz in range(int(EXTENT.size.y / step)):
		for ix in range(int(EXTENT.size.x / step)):
			var p := EXTENT.position + Vector2(ix, iz) * step + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
			var id: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			var yaw := rng.randf_range(0.0, TAU)
			var scl := rng.randf_range(0.85, 1.15)
			var y := ground_y(p)
			if rng.randf() > share or is_nan(y) or _blocks_low_view(p, maxf(0.75, float(REACH[id]) * scl)) or near_rock(p, 0.1) or GroundBlend.path_distance(p, _paths()) < 0.35:
				continue
			beds.put(id, Vector3(p.x, y - 0.05, p.y), yaw, scl)
			planted.append({"id": id, "p": p, "scl": scl})
	var root := Node3D.new()
	root.name = "HoushanUndergrowth"
	holder.add_child(root)
	beds.commit(root)
	for n in root.get_children():
		if not String(n.name).begins_with("Bed_fol_bush"):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	CragFlora.meadow(holder, EXTENT, GRID_Y, 1.5, rng_seed + 1, func(p: Vector2) -> bool:
		return _blocks_low_view(p, 0.65) or is_nan(ground_y(p)) or near_rock(p, 0.0) or GroundBlend.path_distance(p, _paths()) < 0.15, 0.3, ground_y)


## 齐膝以上的草木不能种的地方：盘内、盘边 gap 米内、盘南正中
static func _blocks_low_view(p: Vector2, gap: float) -> bool:
	return off_board(p) < gap or p.y > board_rect().end.y - 0.5 and absf(p.x) < board_rect().end.x + 1.6
