class_name RegionWudangLinks
extends MountainRegion

## 整张武当山里把各块连起来的部分（看板 #80）：山门石阶顶的半山平台和解剑池、后院下到广场的石阶和林间小路、两边山谷里的林子。
## 坐标就是整张图的坐标；地面网格由 region_wudang_mountain.gd 铺。

const AT := Vector3.ZERO
const LAND_Y := -2.0
const LANDING := Rect2(-7.0, 16.5, 14.0, 9.5)
const POOL := Rect2(-11.6, 18.7, 4.4, 5.2)
const POOL_RIM_Y := LAND_Y + 0.46
const SIDE_X := Vector2(23.5, 25.7)
const SIDE_Z := Vector2(-2.6, -6.5)
const RACK_POS := Vector3(5.3, LAND_Y, 17.3)
const LAMPS := [Vector3(-3.7, LAND_Y, 17.5), Vector3(3.7, LAND_Y, 17.5), Vector3(-5.9, LAND_Y, 25.0), Vector3(5.9, LAND_Y, 25.0), Vector3(22.6, 0.0, -1.9), Vector3(18.2, 0.0, 6.0)]
const CLIFFS := [ # 件、x、z、转角、缩放、埋深
	["WK_Cliff_C", -14.0, 20.4, 60.0, 1.15, 0.7], ["WK_Cliff_A", -16.5, 25.0, 30.0, 0.9, 1.4], ["WK_Cliff_C", 12.4, 21.4, 150.0, 1.0, 0.9], ["WK_Cliff_A", 16.4, 24.2, 200.0, 0.9, 1.4],
	["WK_Boulder_A", -8.6, 25.2, 20.0, 1.0, 0.3], ["WK_Boulder_B", 8.6, 19.6, 70.0, 1.0, 0.2], ["WK_Boulder_B", 20.4, 6.4, 10.0, 0.9, 0.2], ["WK_Boulder_A", 26.8, 0.4, 130.0, 0.9, 0.3],
]
const TREES := [
	["fol_maple_full", 9.8, 17.6], ["fol_pine_gnarled", 9.9, 24.6], ["fol_pine_gnarled", -10.6, 16.4], ["fol_fir_slender", -13.0, 23.8], ["fol_fir_spire", 13.4, 18.6],
	["fol_maple_sapling", 18.6, 2.2], ["fol_fir_slender", 25.6, 4.0],
]
const LOW := ["fol_wildflower_gold", "fol_fern_small", "fol_wildflower_white"]
const OCCLUDERS := ["LKTree_*", "LK_Lamp_*", "LK_Rack", "SceneSign_*"]


## 林间小路的折线，和地面材质用同一条
static func side_path() -> Array:
	return RegionWudangMountain.PATHS[RegionWudangMountain.PATHS.size() - 1]


## 不归这一块管的地方返回 -999
static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if LANDING.has_point(p):
		return LAND_Y
	if p.x >= SIDE_X.x - 0.05 and p.x <= SIDE_X.y + 0.05 and p.y >= RegionWudangMountain.WALL_Z and p.y <= SIDE_Z.x:
		return MountainKit.stairs_height(p.y, SIDE_Z.x, 0.0, SIDE_Z.y, RegionWudangMountain.TERRACE_Y)
	if p.x > 13.0 and p.y > SIDE_Z.x and GroundBlend.path_distance(p, [side_path()]) <= 0.25:
		return 0.0
	return -999.0


func build() -> Dictionary:
	begin("Region_S05_WudangLinks", "RegionS05LinksCollisions", OCCLUDERS)
	_build_landing()
	_build_side_path()
	_build_nature()
	return {"world_materials": region_world_mats, "veg_materials": region_veg_mats, "collision_body": collision_root}


func _build_landing() -> void:
	var root := group("LinksLanding")
	var kit := MountainKit.new(root, collision_root, 80)
	var slabs := ["WK_Slab_A", "WK_Slab_B", "WK_Slab_C"]
	var r := LANDING
	kit.bedding(r.position.x, r.end.x, r.position.y, r.end.y, LAND_Y)
	kit.pave(r.position.x, -2.6, r.position.y, r.end.y, LAND_Y, slabs)
	kit.pave(2.6, r.end.x, r.position.y, r.end.y, LAND_Y, slabs)
	kit.pave(-2.6, 2.6, r.position.y, r.end.y, LAND_Y + 0.02, ["WK_Bar_A", "WK_Bar_B"], Vector2(1.2, 0.42))
	for s: float in [-1.0, 1.0]:
		kit.rail(Vector3(s * 3.3, LAND_Y, 25.75), Vector3(s * 6.8, LAND_Y, 25.75))
		kit.rail(Vector3(s * 3.3, LAND_Y, 16.8), Vector3(s * 6.8, LAND_Y, 16.8))
	kit.rail(Vector3(6.8, LAND_Y, 16.8), Vector3(6.8, LAND_Y, 25.75))
	kit.rail(Vector3(-6.8, LAND_Y, 16.8), Vector3(-6.8, LAND_Y, POOL.position.y - 0.1))
	kit.rail(Vector3(-6.8, LAND_Y, POOL.end.y + 0.1), Vector3(-6.8, LAND_Y, 25.75))
	# 解剑池：石砌的矮池沿，一池静水
	var a := POOL.position
	var b := POOL.end
	for e: Array in [[Vector2(a.x, a.y), Vector2(b.x, a.y)], [Vector2(a.x, b.y), Vector2(b.x, b.y)], [Vector2(a.x, a.y), Vector2(a.x, b.y)], [Vector2(b.x, a.y), Vector2(b.x, b.y)]]:
		var c: Vector2 = (e[0] + e[1]) * 0.5
		var size := Vector3(absf(e[1].x - e[0].x) + 0.34, 0.8, absf(e[1].y - e[0].y) + 0.34)
		var mi := MeshInstance3D.new()
		mi.name = "Kit_PoolRim"
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = kit.wall_mat
		mi.position = Vector3(c.x, POOL_RIM_Y - 0.4, c.y)
		root.add_child(mi)
		kit.cope_line(Vector3(e[0].x, POOL_RIM_Y, e[0].y), Vector3(e[1].x, POOL_RIM_Y, e[1].y))
		box_col(Vector3(c.x, LAND_Y + 0.7, c.y), Vector3(size.x + 0.1, 1.4, size.z + 0.1))
	kit.commit()
	var water := MeshInstance3D.new()
	water.name = "LK_PoolWater"
	var pm := PlaneMesh.new()
	pm.size = POOL.size
	water.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/still_pool.gdshader") as Shader
	water.material_override = wm
	water.position = Vector3(POOL.get_center().x, POOL_RIM_Y - 0.16, POOL.get_center().y)
	root.add_child(water)
	SceneSign.stele(root, "sign_jiejian", Vector3(-5.6, LAND_Y, 17.7))
	MountainKit.own_part(GlbLoader.instantiate_kit_part("wd_taiji.glb", "WT_WeaponRack", root, RACK_POS, Vector3.ZERO, Vector3.ONE, "LK_Rack"))
	box_col(RACK_POS + Vector3(0.0, 0.8, 0.0), Vector3(2.8, 1.6, 0.7))
	add_lamps(root, LAMPS, "LK_Lamp")
	for r2: Array in CLIFFS:
		var k := float(r2[4])
		var p := Vector2(r2[1], r2[2])
		var rock := kit.cliff(r2[0], Vector3(p.x, RegionWudangMountain.ground_mesh_height(p) - float(r2[5]), p.y), r2[3], Vector3(k, k, k))
		rock.name = "LK_Rock_%d" % rock.get_index()
		CragFlora.grow(rock, 800 + rock.get_index())


func _build_side_path() -> void:
	var root := group("LinksPath")
	var kit := MountainKit.new(root, collision_root, 81)
	kit.stairs(SIDE_X.x, SIDE_X.y, SIDE_Z.x, 0.0, SIDE_Z.y, RegionWudangMountain.TERRACE_Y)
	kit.commit()
	SceneSign.post(root, "sign_houyuan", Vector3(14.0, 0.0, 2.9))
	# 小路两侧：灌木里拦一道，走不进林子
	var pts := side_path()
	for i in range(1, pts.size()):
		var a := Vector2(pts[i - 1].x, pts[i - 1].y)
		var b := Vector2(pts[i].x, pts[i].y)
		if i == 1:
			a.x = 13.0
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		for s: float in [-1.0, 1.0]:
			var c := (a + b) * 0.5 + n * s * 1.45
			box_col(Vector3(c.x, 1.0, c.y), Vector3(a.distance_to(b), 2.4, 0.3), rad_to_deg(atan2(-d.y, d.x)))


## 半山平台两边和南边坡上能种东西的地方
static func plant_height(p: Vector2) -> float:
	if p.y < 16.3 or p.y > 25.9 or absf(p.x) < 7.35 or POOL.grow(0.4).has_point(p):
		return NAN
	for r: Array in CLIFFS:
		if String(r[0]).begins_with("WK_Boulder") and p.distance_to(Vector2(r[1], r[2])) < 1.05 * float(r[4]):
			return NAN
	return RegionWudangMountain.ground_mesh_height(p)


func _build_nature() -> void:
	var root := group("LinksNature")
	var ground := RegionWudangMountain.ground_mesh_height
	var n := 0
	for t: Array in TREES:
		plant_tree(root, t[0], Vector2(t[1], t[2]), float(n) * 73.0, 0.94 + 0.05 * float(n % 4), "LKTree_%02d" % n, ground)
		n += 1
	# 山脊两边和后院南边的谷里长满树，树顶低过视线
	var rng := RandomNumberGenerator.new()
	rng.seed = 8003
	var spots: Array[Vector2] = []
	var kinds := ["fol_fir_spire", "fol_fir_slender", "fol_pine_tall", "fol_fir_spire", "fol_pine_young", "fol_maple_full"]
	for _i in range(3000):
		if spots.size() >= 110:
			break
		var p := Vector2(rng.randf_range(-32.0, 60.0), rng.randf_range(0.0, 26.0))
		if ground.call(p) > -3.0 or absf(p.x) < 15.0 or p.x < 0.0 and p.y < 12.0 or absf(p.y - RegionWudangMountain.EDGE_Z) < 1.0:
			continue
		var ok := gentle(p, ground)
		for q in spots:
			ok = ok and q.distance_to(p) > 3.0
		for r: Array in CLIFFS:
			ok = ok and Vector2(r[1], r[2]).distance_to(p) > 3.6
		if ok:
			plant_tree(root, kinds[rng.randi_range(0, kinds.size() - 1)], p, rng.randf_range(0.0, 360.0), rng.randf_range(0.85, 1.1), "LK_Forest_%03d" % spots.size(), ground)
			spots.append(p)
	# 深谷东边山脊上也有一片
	var ridge := func(p: Vector2) -> float:
		return ground.call(p) if p.y > RegionWudangMountain.WALL_Z else RegionWudangBack.ground_mesh_height(p - Vector2(RegionWudangBack.AT.x, RegionWudangBack.AT.z)) + RegionWudangBack.AT.y
	for i in range(18):
		var p := Vector2(62.0 + 3.6 * float(i % 3) + rng.randf_range(-0.8, 0.8), -24.5 + 4.2 * float(i / 3) + rng.randf_range(-1.0, 1.0))
		var clear := true
		for r: Array in RegionWudangBack.CLIFFS:
			clear = clear and p.distance_to(Vector2(float(r[1]) + RegionWudangBack.AT.x, float(r[2]) + RegionWudangBack.AT.z)) > 4.6
		if clear:
			plant_tree(root, kinds[i % kinds.size()], p, rng.randf_range(0.0, 360.0), rng.randf_range(0.85, 1.1), "LK_Forest_E%02d" % i, ridge)
	for m: Array in [[Vector3(-27.0, -4.6, 21.0), Vector2(22.0, 9.0), 0.7], [Vector3(27.0, -4.6, 21.0), Vector2(24.0, 9.0), 2.6], [Vector3(48.0, -4.0, 6.0), Vector2(26.0, 10.0), 4.2]]:
		add_mist(root, m[0], m[1], 1.1, m[2], 0.30)
	var beds := PlantBeds.new(8004, plant_height)
	for s: float in [-1.0, 1.0]:
		beds.along([Vector2(s * 7.7, 16.6), Vector2(s * 7.7, 25.6)], 0.3, 26, PlantBeds.MEADOW)
		beds.fill(Rect2(8.0 if s > 0.0 else -14.0, 16.4, 6.0, 9.4), 50, PlantBeds.SHRUB)
	beds.along([Vector2(POOL.position.x - 0.7, 17.6), Vector2(POOL.position.x - 0.7, 25.0)], 0.25, 16, PlantBeds.SHADE)
	var edge := PlantBeds.new(8005, RegionWudangMountain.plant_height)
	var pts := side_path()
	for i in range(1, pts.size()):
		var a := Vector2(maxf(pts[i - 1].x, 13.6), pts[i - 1].y)
		var b := Vector2(pts[i].x, pts[i].y)
		var d := (b - a).normalized()
		var n2 := Vector2(d.y, -d.x) # 朝北的一侧
		edge.along([a + n2 * 1.75, b + n2 * 1.75], 0.45, int(a.distance_to(b) * 3.0), PlantBeds.SHRUB)
		edge.along([a - n2 * 1.95, b - n2 * 1.95], 0.4, int(a.distance_to(b) * 3.0), LOW) # 靠镜头一侧只种矮的，不挡人
	edge.fill(Rect2(14.0, -5.6, 8.6, 6.4), 40, PlantBeds.SHADE)
	edge.fill(Rect2(26.6, -5.6, 7.0, 8.0), 30, PlantBeds.SHADE)
	beds.commit(root, collision_root)
	edge.commit(root, collision_root)
	var skip := func(p: Vector2) -> bool: return is_nan(plant_height(p))
	CragFlora.meadow(root, Rect2(7.4, 16.3, 5.0, 9.6), RegionWudangMountain.SOUTH_Y, 3.8, 811, skip, 0.18)
	CragFlora.meadow(root, Rect2(-12.4, 16.3, 5.0, 9.6), RegionWudangMountain.SOUTH_Y, 3.8, 812, skip, 0.18)
