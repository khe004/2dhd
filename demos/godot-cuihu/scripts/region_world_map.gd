class_name RegionWorldMap
extends Node3D

## 能走的江湖大地图（区域 W00_world_map，看板 #67）。缩小的山川，人还是平常大小：走到城门、山口就进那张小图，
## 从小图的大门出来又站回这里。地形和道路见 WorldMapLand，行人和山贼见 WorldMapFolk，走路算日子、自动赶路见 WorldMapTrip。
## 眼下铺了洛阳、黑风官道、翠湖、襄阳渡和武当，小镇见 WorldMapTowns，过江的渡船见 WorldMapFerry；再远的地方罩在云里。

const WATER_Y := -0.28
const CHUNK := 31.0
const CITY_HALF := Vector2(7.2, 5.76) # 城墙中线离城中心
const CITY_SCALE := 0.23
## 城里的房子：模型、离城中心的位置、朝向。中间一条大街空着，南北两片前后错开
const CITY_HOUSES := [
	["ly_house_b", -5.5, -3.9, 0.0], ["ly_shuyuan", -3.0, -4.1, 0.0], ["ly_house_a", 3.1, -4.2, 0.0], ["ly_inn", 5.4, -3.8, 0.0],
	["ly_house_c", -5.7, -1.7, 4.0], ["ly_house_d", -3.4, -1.8, 0.0], ["ly_house_c", -1.6, -1.4, 0.0], ["ly_house_b", 2.6, -1.9, 0.0], ["ly_house_a", 5.0, -1.5, -3.0],
	["ly_house_a", -5.2, 0.8, 0.0], ["ly_inn", -2.9, 0.6, 0.0], ["ly_shuyuan", 3.0, 0.5, 0.0], ["ly_house_d", 5.5, 0.9, 0.0],
	["ly_house_d", -5.4, 3.2, 0.0], ["ly_house_b", -3.0, 3.0, 0.0], ["ly_house_c", 2.7, 3.1, 0.0], ["ly_house_a", 5.0, 3.3, 5.0],
]
## 黑风官道两边的山石：x、z、宽、高、转角。路从中间穿过去，南边的矮，不挡人
const PASS_ROCKS := [
	[220.4, 108.8, 3.0, 3.6, 20.0], [223.2, 110.4, 3.6, 4.8, -14.0], [226.8, 111.2, 4.2, 5.4, 8.0], [230.4, 112.4, 3.6, 4.4, 30.0], [217.2, 106.6, 2.4, 2.6, -30.0],
	[226.6, 119.4, 2.6, 1.7, 60.0], [229.6, 120.2, 3.0, 2.0, 10.0], [223.4, 119.0, 1.8, 1.2, -40.0], [232.4, 119.8, 3.2, 2.4, 100.0],
]
## 路走到头的地方横一道木栅：位置、朝向
const BARRIERS := [[Vector2(149.4, 91.8), 70.0], [Vector2(195.4, 89.9), 62.0], [Vector2(139.4, 146.7), 74.0]]
## 云：把还没开的地方罩住。x、z、铺开的半径
const CLOUDS := [
	[136.0, 88.0, 7.0], [134.0, 104.0, 8.0], [132.0, 72.0, 8.0], [207.0, 75.0, 7.0], [220.0, 80.0, 8.0], [238.0, 92.0, 9.0], [186.0, 60.0, 8.0], [160.0, 60.0, 8.0],
	[254.0, 98.0, 8.0], [272.0, 102.0, 8.0], [290.0, 108.0, 8.0], [308.0, 116.0, 8.0], [320.0, 128.0, 7.0], [322.0, 142.0, 6.0], # 翠湖北边、姑苏
	[122.0, 146.0, 7.0], [124.0, 134.0, 6.0], [120.0, 156.0, 8.0], [118.0, 118.0, 8.0], # 药村一带
	[210.0, 142.0, 7.0], [214.0, 154.0, 8.0], [232.0, 158.0, 8.0], [252.0, 161.0, 8.0], [200.0, 160.0, 8.0], [150.0, 162.0, 7.0], [172.0, 162.0, 7.0], # 南边
]

var player: PlayerController
var router: WorldRouter
var world_mats: Array[ShaderMaterial] = []
var veg_mats: Array[ShaderMaterial] = []
var folk: WorldMapFolk
var trip: WorldMapTrip
var ferry: WorldMapFerry
var _cloud_mats: Array[ShaderMaterial] = []


static func sample_walkable_height(p: Vector2, is_upper_layer: bool = false) -> float:
	return WorldMapLand.walk_height(p, is_upper_layer)


func build() -> Dictionary:
	name = "Region_W00_WorldMap"
	WorldMapLand.ready()
	_build_ground()
	_build_water()
	_build_city()
	_build_pass()
	WorldMapTowns.build(self)
	_build_road_ends()
	_build_plants()
	_build_clouds()
	folk = WorldMapFolk.new()
	add_child(folk)
	folk.setup(self, player, router)
	ferry = WorldMapFerry.new()
	add_child(ferry)
	ferry.setup(self, player, router)
	trip = WorldMapTrip.new()
	add_child(trip)
	trip.setup(self, player, router)
	veg_mats.append_array(CragFlora.world_materials())
	for m: ShaderMaterial in MiniModels.materials() + MountainKit.all_materials():
		(veg_mats if MiniModels.is_plant(m) else world_mats).append(m)
	return {"world_materials": world_mats, "veg_materials": veg_mats}


## 站在渡口岸边：[E] 坐渡船
func get_nearby_point(p: Vector3) -> Dictionary:
	var bank := ferry.bank_at(Vector2(p.x, p.z))
	if bank < 0 or ferry.riding:
		return {}
	return {"id": WorldMapFerry.POINT_ID, "pos": WorldMapLand.on_ground(ferry.land[bank]), "prompt": "坐渡船 · 过江"}


func interact_point(point_id: String) -> bool:
	if point_id != WorldMapFerry.POINT_ID:
		return false
	trip.stop() # 自己按键上船，就不再自动赶路，不然一靠岸又往回跑
	return ferry.board()


## 自动赶路穿过已经走通的山口，不进小图
func passes_by(portal: Dictionary) -> bool:
	return trip != null and trip.passes_by(portal)


# ---------------------------------------------------------------- 地

func _build_ground() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world_map_ground.gdshader") as Shader
	m.resource_name = "world_map_ground"
	for pair: Array in [["albedo_tex", "wd2_turf_albedo"], ["normal_tex", "wd2_turf_normal"], ["dirt_tex", "wd2_trail_albedo"], ["rock_tex", "../models/cliff_kit_cliff_rock_albedo"], ["rock_normal_tex", "../models/cliff_kit_cliff_rock_normal"]]:
		m.set_shader_parameter(pair[0], TextureLoader.load_tex(pair[1] + ".png"))
	m.set_shader_parameter("uv1_scale", TextureLoader.pixel_uv_scale_for("wd2_turf"))
	m.set_shader_parameter("dirt_uv_scale", TextureLoader.pixel_uv_scale_for("wd2_trail").x)
	m.set_shader_parameter("rock_uv_scale", TextureLoader.pixel_uv_scale_for("../models/cliff_kit_cliff_rock").x)
	world_mats.append(m)
	var root := _group("Ground")
	var area := WorldMapLand.built()
	var x := area.position.x
	while x < area.end.x:
		var z := area.position.y
		while z < area.end.y:
			_ground_chunk(root, m, int(x), int(z), int(minf(x + CHUNK, area.end.x)), int(minf(z + CHUNK, area.end.y)))
			z += CHUNK
		x += CHUNK


func _ground_chunk(root: Node3D, mat: Material, x0: int, z0: int, x1: int, z1: int) -> void:
	var cols := x1 - x0 + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var p := Vector2(ix, iz)
			var n := Vector3(WorldMapLand.node_height(ix - 1, iz) - WorldMapLand.node_height(ix + 1, iz), 2.0, WorldMapLand.node_height(ix, iz - 1) - WorldMapLand.node_height(ix, iz + 1)).normalized()
			var t := Vector3(n.y, -n.x, 0.0).normalized()
			verts.append(Vector3(ix, WorldMapLand.node_height(ix, iz), iz))
			normals.append(n)
			tangents.append_array([t.x, t.y, t.z, -1.0])
			colors.append(Color(minf(WorldMapLand.off_road(p) / 8.0, 1.0), clampf((WorldMapLand.off_water(p) + 2.0) / 8.0, 0.0, 1.0), WorldMapLand.rock(p), WorldMapLand.forest(p)))
			if ix < x1 and iz < z1:
				var a := (iz - z0) * cols + ix - x0
				index.append_array([a, a + 1, a + cols + 1, a, a + cols + 1, a + cols])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Ground_%d_%d" % [x0, z0]
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(mi)


func _build_water() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Rivers"
	var pm := PlaneMesh.new()
	pm.size = WorldMapLand.built().size
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/still_pool.gdshader") as Shader
	m.set_shader_parameter("deep_color", Color("24443f"))
	m.set_shader_parameter("light_color", Color("3f6a60"))
	mi.material_override = m
	var c := WorldMapLand.built().get_center()
	mi.position = Vector3(c.x, WATER_Y, c.y)
	mi.layers = WaterSystem.LAYER_MAIN_ONLY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- 城和山口

func _group(node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	add_child(n)
	return n


static func _place_pos(id: String) -> Vector2:
	var a: Array = WorldMapLand.place(id)["pos"]
	return Vector2(a[0], a[1])


func _build_city() -> void:
	var c := _place_pos("luoyang")
	var mini := MiniModels.new()
	var y := WorldMapLand.height(c) - 0.03
	var seg := CITY_HALF.x * 2.0 / 6.0
	for i in range(6):
		var t := -CITY_HALF.x + seg * (float(i) + 0.5)
		mini.put("ly_wall_seg", Vector3(c.x + t, y, c.y - CITY_HALF.y), 0.0, seg / 10.0)
		if i != 2 and i != 3:
			mini.put("ly_wall_seg", Vector3(c.x + t, y, c.y + CITY_HALF.y), 0.0, seg / 10.0)
		var side := CITY_HALF.y * 2.0 / 6.0
		for s: float in [-1.0, 1.0]:
			mini.put("ly_wall_seg", Vector3(c.x + s * CITY_HALF.x, y, c.y - CITY_HALF.y + side * (float(i) + 0.5)), 90.0, seg / 10.0)
	mini.put("ly_city_gate", Vector3(c.x, y, c.y + CITY_HALF.y), 0.0, 0.30)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		mini.put("ly_watchtower", Vector3(c.x + s.x * CITY_HALF.x, y, c.y + s.y * CITY_HALF.y), 0.0, 0.2)
	for h: Array in CITY_HOUSES:
		mini.put(h[0], Vector3(c.x + float(h[1]), y, c.y + float(h[2])), h[3], CITY_SCALE)
	mini.put("ly_paifang", Vector3(c.x, y, c.y + 2.0), 0.0, 0.28)
	mini.put("wd_yuxu_hall", Vector3(c.x, y, c.y - 3.6), 0.0, 0.26)
	mini.commit(self, "Luoyang")
	SceneSign.post(self, "sign_luoyang", WorldMapLand.on_ground(Vector2(c.x + 2.7, c.y + CITY_HALF.y + 1.9)), 0.75)


func _build_pass() -> void:
	var root := _group("HeifengPass")
	var kit := MountainKit.new(root, null, 67)
	for i in range(PASS_ROCKS.size()):
		var r: Array = PASS_ROCKS[i]
		var part := "WK_Cliff_B" if float(r[3]) > 4.0 else "WK_Cliff_A" if float(r[3]) > 2.2 else "WK_Boulder_A"
		var box: AABB = MountainKit.part_mesh(part).get_aabb()
		var k := Vector3(float(r[2]) / box.size.x, (float(r[3]) + 0.5) / box.size.y, float(r[2]) * 0.8 / box.size.z)
		var foot := WorldMapLand.height(Vector2(r[0], r[1])) - 0.5
		var rock := kit.cliff(part, Vector3(r[0], foot - box.position.y * k.y, r[1]), r[4], k)
		CragFlora.grow(rock, 670 + i, 0.5)
	var mini := MiniModels.new()
	mini.put("ly_watchtower", WorldMapLand.on_ground(Vector2(221.2, 111.0)) - Vector3(0, 0.05, 0), 12.0, 0.17)
	mini.put("ly_paifang", WorldMapLand.on_ground(Vector2(224.9, 114.4)) - Vector3(0, 0.05, 0), 66.0, 0.36)
	mini.commit(root, "HeifengGate")
	SceneSign.post(root, "sign_heifeng_road", WorldMapLand.on_ground(Vector2(219.0, 110.6)), 0.75)


func _build_road_ends() -> void:
	var mini := MiniModels.new()
	for b: Array in BARRIERS:
		mini.put("wd_wild", WorldMapLand.on_ground(b[0]), b[1], 0.62, "WW_Barrier")
	mini.commit(self, "RoadEnds")


# ---------------------------------------------------------------- 草木

## 树种在 p 会不会挡住人：正北（画面上方）几米内有能走的地方就算
static func hides_walkers(p: Vector2, tall: float) -> bool:
	var reach := (tall + maxf(0.0, WorldMapLand.height(p) - 0.9)) * 1.35 # 长在坡上的更挡人
	var s := 0.0
	while s <= reach:
		if WorldMapLand.off_walk(p - Vector2(0.0, s)) < 0.1:
			return true
		s += 0.5
	return false


func _build_plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6701
	var area := WorldMapLand.built().grow(-1.0)
	var trees := MiniModels.new()
	var bushes := MiniModels.new()
	var roots := PackedVector3Array()
	var step := 1.25
	for iz in range(int(area.size.y / step)):
		for ix in range(int(area.size.x / step)):
			var p := area.position + Vector2((float(ix) + 0.5 * float(iz % 2)) * step, float(iz) * step) + Vector2(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.5, 0.5))
			var roll := rng.randf()
			var pick := rng.randf()
			var size := rng.randf_range(0.8, 1.25)
			var yaw := rng.randf_range(0.0, 360.0)
			if WorldMapTowns.is_taken(p):
				continue
			var thick := WorldMapLand.forest(p)
			var wet := WorldMapLand.off_water(p)
			if WorldMapLand.off_walk(p) > 0.25 and WorldMapLand.off_road(p) > 1.5 and wet > 0.7 and roll > 0.80 - 0.10 * thick: # 空地上散着矮树丛
				bushes.put("fol_bush_round" if pick < 0.36 else "fol_bush_berry" if pick < 0.56 else "fol_bush_sprawl", WorldMapLand.on_ground(p) - Vector3(0.0, 0.03, 0.0), yaw, 0.42 * size)
				continue
			if WorldMapLand.off_walk(p) < 0.7 or wet < 0.7 or roll > maxf(thick * 0.80, 0.42 * WorldMapLand.rock(p)) or not area.has_point(p) or PASS_ROCKS.any(func(r: Array) -> bool: return p.distance_to(Vector2(r[0], r[1])) < float(r[2]) * 0.45):
				continue
			var id := "fol_pine_tall"
			var k := 0.27
			if wet < 4.0:
				id = "fol_willow_weeping" if pick < 0.88 else "fol_maple_full"
				k = 0.31
			elif p.x > 205.0 and p.x < 262.0 or p.x < 156.0 and p.y > 120.0 or WorldMapLand.height(p) > 2.6: # 黑风岭和山上多松杉
				id = "fol_fir_slender" if pick < 0.35 else "fol_pine_tall" if pick < 0.75 else "fol_pine_young"
			else:
				id = "fol_maple_full" if pick < 0.13 else "fol_pine_young" if pick < 0.40 else "fol_willow_weeping" if pick < 0.68 else "fol_pine_tall"
			if id == "fol_pine_young" or id == "fol_maple_full":
				k = 0.34
			k *= size
			if hides_walkers(p, k * 6.0):
				if WorldMapLand.off_walk(p) > 0.9 and pick < 0.7:
					bushes.put("fol_bush_round" if pick < 0.35 else "fol_bush_sprawl", WorldMapLand.on_ground(p) - Vector3(0.0, 0.03, 0.0), yaw, 0.55 * size)
				continue
			roots.append(WorldMapLand.on_ground(p))
			trees.put(id, WorldMapLand.on_ground(p) - Vector3(0.0, 0.04, 0.0), yaw, k)
	trees.commit(self, "Trees", true, 22.0)
	set_meta("tree_roots", roots) # 无头模式读不回 MultiMesh，门禁看这里
	bushes.commit(self, "Bushes", true, 22.0)
	_build_meadow(rng, area)
	# 矮草和小花：按原来的像素大小长，离路越近越密
	var tuft := GroundBlend.make_tuft_material()
	veg_mats.append(tuft)
	var root := _group("Grass")
	var grow := func(p: Vector2) -> float:
		if WorldMapLand.off_road(p) < 1.15 or WorldMapLand.off_water(p) < 0.8 or WorldMapLand.rock(p) > 0.45 or absf(p.x - 168.0) < 7.9 and p.y > 77.4 and p.y < 90.6 or WorldMapTowns.is_taken(p):
			return NAN
		return WorldMapLand.height(p) - 0.02
	var n := 0
	for r: Rect2 in [Rect2(138, 78, 24, 34), Rect2(162, 89, 24, 36), Rect2(186, 78, 24, 36), Rect2(210, 92, 28, 34),
		Rect2(238, 108, 26, 34), Rect2(264, 114, 24, 34), Rect2(288, 126, 24, 20), Rect2(128, 128, 26, 26), Rect2(154, 136, 24, 18), Rect2(178, 136, 16, 16), Rect2(162, 125, 24, 8)]:
		GroundBlend.scatter_tufts(root, r, 0.0, [], int(r.get_area() * 2.6), tuft, 6710 + n, 0.16, Rect2(), grow)
		n += 1


## 草甸：长草、野花、蕨和小灌木一丛一丛地长，踩得过去，不占路
func _build_meadow(rng: RandomNumberGenerator, area: Rect2) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 6705
	noise.frequency = 0.11
	var herbs := MiniModels.new()
	var step := 0.72
	for iz in range(int(area.size.y / step)):
		for ix in range(int(area.size.x / step)):
			var p := area.position + Vector2(float(ix) + rng.randf(), float(iz) + rng.randf()) * step
			var roll := rng.randf()
			var pick := rng.randf()
			var size := rng.randf_range(0.8, 1.2)
			var lush := smoothstep(-0.35, 0.45, noise.get_noise_2dv(p))
			var c := _place_pos("luoyang")
			var in_city := absf(p.x - c.x) < CITY_HALF.x + 0.9 and p.y > c.y - CITY_HALF.y - 0.9 and p.y < c.y + CITY_HALF.y + 0.9
			if WorldMapLand.off_road(p) < 1.45 or WorldMapLand.off_water(p) < 0.5 or WorldMapLand.off_walk(p) > 16.0 or in_city or WorldMapTowns.is_taken(p) or roll > 0.10 + 0.62 * lush:
				continue
			if WorldMapLand.rock(p) > 0.55 and pick > 0.3:
				continue
			var id := "fol_tallgrass_clump"
			var k := 0.62
			if noise.get_noise_2d(p.x * 1.7 + 90.0, p.y * 1.7) > 0.12:
				id = "fol_wildflower_gold" if pick < 0.4 else "fol_wildflower_white" if pick < 0.72 else "fol_tallgrass_clump"
			elif pick > 0.72:
				id = "fol_bush_round" if pick < 0.80 else "fol_bush_berry" if pick < 0.86 else "fol_bush_sprawl"
				k = 0.34
			elif pick > 0.45:
				id = "fol_fern_small"
				k = 0.55
			herbs.put(id, WorldMapLand.on_ground(p) - Vector3(0.0, 0.02, 0.0), rng.randf_range(0.0, 360.0), k * size)
	herbs.commit(self, "Meadow", true, 22.0)


# ---------------------------------------------------------------- 云

func _build_clouds() -> void:
	var root := _group("Clouds")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6720
	var quad := QuadMesh.new()
	quad.size = Vector2(9.0, 4.5)
	for v in range(3):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/world_map_cloud.gdshader") as Shader
		m.set_shader_parameter("seed", float(v) * 7.3)
		_cloud_mats.append(m)
	for c: Array in CLOUDS:
		for i in range(7):
			var o := Vector2.from_angle(rng.randf_range(0.0, TAU)) * float(c[2]) * sqrt(rng.randf()) * Vector2(1.0, 0.6)
			var p := Vector2(c[0], c[1]) + o
			var mi := MeshInstance3D.new()
			mi.name = "Cloud_%d" % root.get_child_count()
			mi.mesh = quad
			mi.material_override = _cloud_mats[rng.randi_range(0, 2)]
			mi.position = Vector3(p.x, maxf(WorldMapLand.height(p), 0.0) + rng.randf_range(1.2, 2.6), p.y)
			mi.scale = Vector3.ONE * rng.randf_range(0.8, 1.35)
			mi.rotation_degrees.x = -35.0 # 正对俯视的镜头
			mi.layers = WaterSystem.LAYER_MAIN_ONLY
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
