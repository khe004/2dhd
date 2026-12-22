class_name RegionWudangGate
extends Node3D

## 武当山第一张图：山门（看板 #52）。林间山路 → 石坪 → 石牌坊 → 上山石阶，走上七八级就切到下一张。
## 布局尺寸来自 assets_build/51_wudang_mountain/layout/layout_data.py（GATE）；x 向东，z 向南（朝镜头），草地 y = 0。

const COURT_Y := 0.06
const STRIP_Y := 0.09
const STAIR := {"x": 2.6, "z0": -1.7, "y0": 0.06, "z1": -16.0, "y1": 4.8}
const STAIR_WALK_END := -6.6 # 切图点后面一点就封住
const WALK_X := 17.2
const WALK_Z := 19.2
const GATE_Z := -0.2
const PATHS := [
	[Vector3(7.5, 34.0, 1.6), Vector3(5.2, 23.0, 1.5), Vector3(4.5, 19.0, 1.5), Vector3(4.0, 16.5, 1.5), Vector3(1.8, 13.5, 1.45), Vector3(0.2, 10.6, 1.7), Vector3(0.0, 8.0, 2.2)],
	[Vector3(4.0, 16.0, 1.0), Vector3(8.5, 14.6, 1.0), Vector3(13.5, 14.9, 1.0), Vector3(22.0, 14.2, 1.0), Vector3(36.0, 15.0, 1.0)],
	# 石坪底下的土，石板缺角处露出来
	[Vector3(-4.6, 7.2, 1.7), Vector3(4.6, 7.2, 1.7)],
	[Vector3(-4.8, 4.2, 1.7), Vector3(4.8, 4.2, 1.7)],
	[Vector3(-4.8, 1.2, 1.7), Vector3(4.8, 1.2, 1.7)],
	# 石阶顶上继续往山里走的土路
	[Vector3(0.0, -15.0, 2.0), Vector3(0.6, -21.0, 1.5), Vector3(-1.2, -28.0, 1.3)],
]
## 岩石：件、x、z、转角、缩放、埋深
const ROCKS := [
	["WK_Cliff_A", -7.6, -6.6, 12.0, 1.0, 1.2], ["WK_Cliff_A", 8.0, -7.2, 200.0, 1.1, 1.2],
	["WK_Cliff_B", -15.0, -10.5, 14.0, 0.95, 1.8], ["WK_Cliff_B", 16.0, -10.0, -16.0, 0.9, 1.8],
	["WK_Cliff_C", -5.4, -13.5, 60.0, 1.0, 1.0], ["WK_Cliff_C", 5.8, -14.5, 150.0, 1.05, 1.0],
	["WK_Cliff_B", -9.0, -21.0, -8.0, 1.0, 1.5], ["WK_Cliff_B", 9.5, -22.0, 170.0, 1.05, 1.5],
	["WK_Boulder_A", -15.4, 8.4, 20.0, 1.45, 0.35], ["WK_Boulder_B", -13.6, 9.3, 70.0, 1.0, 0.2],
	["WK_Boulder_A", 14.6, 7.0, -35.0, 1.3, 0.3], ["WK_Boulder_B", 7.6, 2.2, 10.0, 0.7, 0.2], ["WK_Boulder_B", -7.7, 7.4, 130.0, 0.75, 0.2],
]
const TREES := [
	["fol_fir_spire", -10.0, -4.2], ["fol_pine_tall", -12.8, -3.4], ["fol_fir_spire", 10.4, -3.6], ["fol_pine_tall", 13.6, -4.2],
	["fol_fir_slender", -5.0, -9.6], ["fol_fir_slender", 5.0, -10.2], ["fol_fir_slender", -4.6, -4.4], ["fol_fir_slender", 4.9, -4.0],
	["fol_pine_gnarled", -9.4, 3.0], ["fol_pine_gnarled", 9.8, 3.4], ["fol_maple_full", -13.8, 4.4],
	["fol_fir_slender", -12.4, 12.4], ["fol_fir_spire", -16.8, 13.6], ["fol_fir_spire", 16.8, 10.6], ["fol_fir_slender", 15.4, 2.6],
	["fol_pine_young", -9.8, 15.8], ["fol_fir_spire", -19.8, 4.0], ["fol_pine_tall", 20.6, 5.0], ["fol_pine_tall", -21.5, 10.0], ["fol_fir_spire", 21.8, 11.0],
	["fol_maple_sapling", 6.9, -2.9], ["fol_fir_spire", -6.4, -18.6], ["fol_fir_slender", 6.4, -19.0], ["fol_fir_spire", 5.8, -26.5], ["fol_pine_tall", -6.0, -26.0],
]
const SHELTER_POS := Vector3(9.2, 0.0, 12.0)
const STELE_POS := Vector3(5.5, 0.0, 13.3)
const EXIT_SIGN_POS := Vector3(6.9, 0.0, 17.0)
const GUARDS := [Vector3(-3.3, 0.06, 1.0), Vector3(3.3, 0.06, 1.0)]
## 石坪上的石灯，入夜点亮
const LAMPS := [Vector3(-3.3, 0.06, 8.2), Vector3(3.3, 0.06, 8.2), Vector3(-6.0, 0.06, 1.3), Vector3(6.0, 0.06, 1.3)]
const OCCLUDERS := ["WG_Tree_*", "WG_Shelter", "WG_Lamp_*", "SceneSign_sign_cuihu_station", "SceneSign_sign_wudang"]

var player: PlayerController = null
var region_world_mats: Array[ShaderMaterial] = []
var collision_root: StaticBody3D
var guard_mats: Array[ShaderMaterial] = []
var _fader: OccluderFader = null
var _entries: Array[Dictionary] = []
var lamp_lights: Array[OmniLight3D] = []
var _lamp_mat: StandardMaterial3D
var _time := 0.0


static func stair_y(z: float) -> float:
	return MountainKit.stairs_height(z, STAIR["z0"], STAIR["y0"], STAIR["z1"], STAIR["y1"])


## 地形高度（世界 XZ）：墙外平地，墙后山坡，中间给石阶让出一条槽
static func ground_height(p: Vector2) -> float:
	var wave := 0.35 * sin(p.x * 0.41 + 1.3) + 0.25 * sin(p.x * 0.93 + p.y * 0.37)
	var side := maxf(0.0, absf(p.x) - 18.5)
	var y := side * 0.30 + minf(side, 1.0) * 0.12 * wave
	if p.y < -1.2:
		var d := -1.2 - p.y
		y += d * 0.345 + minf(d * 0.12, 0.8) * wave + maxf(0.0, d - 16.0) * 0.10
		var into := clampf((absf(p.x) - 3.0) / 1.6, 0.0, 1.0)
		if into < 1.0:
			var bed := stair_y(p.y) + (0.06 if absf(p.x) > 2.95 else -0.55)
			if p.y < STAIR["z1"]:
				bed = float(STAIR["y1"]) - 0.02 + maxf(0.0, -20.0 - p.y) * 0.30
			y = lerpf(bed, y, into)
	return y


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	if absf(p.x) <= 2.75 and p.y < -1.2:
		return stair_y(p.y) if p.y >= STAIR_WALK_END else -999.0
	if absf(p.x) > WALK_X or p.y > WALK_Z or p.y < -1.2:
		return -999.0
	if absf(p.x) <= 2.6 and p.y <= 9.0:
		return STRIP_Y
	if absf(p.x) <= 6.5 and p.y <= 9.0:
		return COURT_Y
	return 0.0


func build() -> Dictionary:
	name = "Region_S05_WudangGate"
	collision_root = StaticBody3D.new()
	collision_root.name = "RegionS05GateCollisions"
	collision_root.collision_layer = CollisionBuilder.LAYER_LOWER
	collision_root.collision_mask = 0
	add_child(collision_root)

	var ground := CragFlora.mountain_ground(GroundBlend.make_material(PATHS, 7.0, 1.15, 1.3))
	var spots: Array = []
	for r: Array in ROCKS:
		spots.append(Vector3(r[1], r[2], 1.6 if String(r[0]).begins_with("WK_Cliff") else 0.9))
	GroundBlend.add_rock(ground, spots, 0.10)
	var tuft := GroundBlend.make_tuft_material()
	_build_ground(ground)
	_build_stonework()
	_build_landmarks()
	_build_nature(tuft)
	_build_guards()
	_build_collisions()
	region_world_mats.append(ground)
	region_world_mats.append_array(MountainKit.all_materials()) # 石头、牌坊都摆完了才取得全
	var veg: Array[ShaderMaterial] = GlbLoader.get_vegetation_materials().duplicate()
	veg.append(tuft)
	veg.append_array(CragFlora.world_materials()) # 草要随风动，风的参数只写给植被表
	return {"world_materials": region_world_mats, "veg_materials": veg, "collision_body": collision_root}


func _build_ground(mat: Material) -> void:
	var xs: Array[float] = []
	var x := -40.0
	while x <= 40.01:
		xs.append(x)
		x += 1.0
	for extra: float in [-2.9, 2.9, -3.05, 3.05]:
		xs.append(extra)
	xs.erase(-3.0)
	xs.erase(3.0)
	xs.sort()
	var zs: Array[float] = [-1.2, 8.0, 20.0, 40.0]
	var z := -2.0
	while z >= -44.0:
		zs.append(z)
		z -= 1.0
	zs.sort()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(px: float, pz: float) -> Vector3: return Vector3(px, ground_height(Vector2(px, pz)), pz)
	for i in range(xs.size() - 1):
		for k in range(zs.size() - 1):
			var a: Vector3 = at.call(xs[i], zs[k])
			var b: Vector3 = at.call(xs[i + 1], zs[k])
			var c: Vector3 = at.call(xs[i + 1], zs[k + 1])
			var d: Vector3 = at.call(xs[i], zs[k + 1])
			GroundBlend.add_face(st, a, b, c, a.y, Vector3.UP)
			GroundBlend.add_face(st, a, c, d, a.y, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.name = "GateGround"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	add_child(mi)


func _build_stonework() -> void:
	var root := Node3D.new()
	root.name = "GateStonework"
	add_child(root)
	var kit := MountainKit.new(root, collision_root, 52)
	kit.stairs(-STAIR["x"], STAIR["x"], STAIR["z0"], STAIR["y0"], STAIR["z1"], STAIR["y1"], false)
	# 石坪：外圈缺几块，越靠边缺得越多，边线不是直的
	var rng := RandomNumberGenerator.new()
	rng.seed = 521
	var skip := func(c: Vector2) -> bool:
		if absf(c.x) < 2.6:
			return true
		var edge := minf(6.5 - absf(c.x), 9.0 - c.y)
		return rng.randf() < (0.62 if edge < 0.55 else (0.16 if edge < 1.6 else 0.03))
	kit.pave(-6.6, -2.6, -1.0, 9.0, COURT_Y, ["WK_Slab_A", "WK_Slab_B", "WK_Slab_C"], Vector2.ONE, skip)
	kit.pave(2.6, 6.6, -1.0, 9.0, COURT_Y, ["WK_Slab_A", "WK_Slab_B", "WK_Slab_C"], Vector2.ONE, skip)
	kit.pave(-2.6, 2.6, -1.7, 9.0, STRIP_Y, ["WK_Bar_A", "WK_Bar_B"], Vector2(1.2, 0.42), func(c: Vector2) -> bool: return c.y > 8.4 and rng.randf() < 0.35)
	# 牌坊两侧间立石栏，只有中间走人
	for s: float in [-1.0, 1.0]:
		kit.rail(Vector3(s * 2.86, COURT_Y, GATE_Z), Vector3(s * 4.22, COURT_Y, GATE_Z))
	kit.commit()
	for r: Array in ROCKS:
		var k := float(r[4])
		var rock := kit.cliff(r[0], Vector3(r[1], ground_height(Vector2(r[1], r[2])) - float(r[5]), r[2]), r[3], Vector3(k, k, k))
		rock.name = "WG_Rock_%d" % rock.get_index()
		CragFlora.grow(rock, 540 + rock.get_index())


func _build_landmarks() -> void:
	var root := Node3D.new()
	root.name = "GateLandmarks"
	add_child(root)
	GlbLoader.instantiate_kit_part("wd_gate.glb", "WG_Paifang", root, Vector3(0.0, COURT_Y, GATE_Z), Vector3.ZERO, Vector3.ONE, "WG_Paifang")
	var plaque := SceneSign.board(root, "sign_wudang_gate", Vector3(0.0, COURT_Y + 4.89, GATE_Z + 0.15))
	plaque.name = "SceneSign_sign_wudang_gate"
	for s: float in [-1.0, 1.0]:
		for i in range(6):
			GlbLoader.instantiate_kit_part("wd_gate.glb", "WG_Wall", root, Vector3(s * (6.42 + 3.0 * float(i)), 0.0 + maxf(0.0, float(i) - 3.6) * 0.5, GATE_Z), Vector3.ZERO, Vector3.ONE, "WG_Wall_%s%d" % ["W" if s < 0.0 else "E", i])
	GlbLoader.instantiate_kit_part("wd_gate.glb", "WG_Shelter", root, SHELTER_POS, Vector3(0.0, -8.0, 0.0), Vector3.ONE, "WG_Shelter")
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.86, 0.80, 0.66)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.66, 0.30)
	for i in range(LAMPS.size()):
		var lamp := GlbLoader.instantiate_kit_part("wd_gate.glb", "WG_Lamp", root, LAMPS[i], Vector3.ZERO, Vector3.ONE, "WG_Lamp_%d" % i)
		var core := MeshInstance3D.new()
		core.name = "Core"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.29, 0.24)
		core.mesh = bm
		core.material_override = _lamp_mat
		core.position.y = 1.13
		lamp.add_child(core)
		var light := OmniLight3D.new()
		light.position = LAMPS[i] + Vector3(0.0, 1.45, 0.55)
		light.light_color = Color(1.0, 0.74, 0.44)
		light.omni_range = 7.5
		root.add_child(light)
		lamp_lights.append(light)
	for n in root.get_children():
		if String(n.name).begins_with("WG_"):
			MountainKit.own_part(n)
	set_dusk(false)
	SceneSign.stele(root, "sign_wudang", STELE_POS)
	SceneSign.post(root, "sign_cuihu_station", EXIT_SIGN_POS)


func set_dusk(dusk: bool) -> void:
	_lamp_mat.emission_energy_multiplier = 2.6 if dusk else 0.0
	for l in lamp_lights:
		l.light_energy = 2.8 if dusk else 0.0


func _build_nature(tuft: ShaderMaterial) -> void:
	var root := Node3D.new()
	root.name = "GateNature"
	add_child(root)
	var n := 0
	for t: Array in TREES:
		_plant(root, t[0], Vector2(t[1], t[2]), float(n) * 73.0, 0.94 + 0.05 * float(n % 4), "WG_Tree_%02d" % n)
		n += 1
	# 山坡上的林子：离镜头远，越往后越密
	var rng := RandomNumberGenerator.new()
	rng.seed = 5203
	var spots: Array[Vector2] = []
	var kinds := ["fol_fir_spire", "fol_fir_slender", "fol_pine_tall", "fol_fir_spire", "fol_pine_young"]
	for _i in range(900):
		if spots.size() >= 64:
			break
		var p := Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(-34.0, -7.5))
		if absf(p.x) < 4.6 or (absf(p.x) < 6.5 and p.y > -13.0):
			continue
		var ok := true
		for q in spots:
			if q.distance_to(p) < 3.0:
				ok = false
				break
		for r: Array in ROCKS:
			if Vector2(r[1], r[2]).distance_to(p) < 4.2:
				ok = false
		for t: Array in TREES:
			if Vector2(t[1], t[2]).distance_to(p) < 2.6:
				ok = false
		if ok:
			_plant(root, kinds[rng.randi_range(0, kinds.size() - 1)], p, rng.randf_range(0.0, 360.0), rng.randf_range(0.85, 1.1), "WG_Forest_%02d" % spots.size())
			spots.append(p)
	# 石阶尽头的山雾
	for m: Array in [[Vector3(0.0, 6.2, -18.5), Vector2(26.0, 8.0), 1.2, 2.4], [Vector3(-9.0, 6.6, -24.0), Vector2(24.0, 9.0), 1.3, 0.7], [Vector3(10.0, 7.0, -25.0), Vector2(24.0, 9.0), 1.3, 4.1]]:
		var mm := ShaderMaterial.new()
		mm.shader = load("res://shaders/water_mist.gdshader") as Shader
		mm.render_priority = 1
		mm.set_shader_parameter("mist_color", Color(0.84, 0.87, 0.85))
		mm.set_shader_parameter("mist_opacity", 0.42)
		mm.set_shader_parameter("density_scale", m[2])
		mm.set_shader_parameter("flow_dir", Vector2(0.14, 0.04))
		mm.set_shader_parameter("phase_seed", m[3])
		var mi := MeshInstance3D.new()
		mi.name = "WG_Mist"
		var q := QuadMesh.new()
		q.size = m[1]
		mi.mesh = q
		mi.material_override = mm
		mi.position = m[0]
		mi.rotation_degrees.x = -52.0
		mi.layers = WaterSystem.LAYER_MAIN_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	_build_beds(root)
	var h := func(p: Vector2) -> float:
		if absf(p.x) < 3.4 and p.y < 9.2 or (absf(p.x) < 6.7 and p.y < 9.1 and p.y > -1.2):
			return NAN
		if absf(p.y - GATE_Z) < 0.55 or p.distance_to(Vector2(SHELTER_POS.x, SHELTER_POS.z)) < 1.7:
			return NAN
		return ground_mesh_height(p)
	# 平地用山地草丛，山坡高低不平，仍用矮草丛
	var skip := func(p: Vector2) -> bool: return is_nan(float(h.call(p))) or absf(p.x) > 18.0 or GroundBlend.path_distance(p, PATHS) < 0.15
	CragFlora.meadow(root, Rect2(-18.0, 0.4, 36.0, 24.0), 0.0, 3.4, 531, skip, 0.14)
	for sx: float in [-18.0, 7.0]: # 墙脚
		CragFlora.meadow(root, Rect2(sx, 0.35, 11.0, 0.8), 0.0, 8.0, 532 + int(sx), skip, 0.4)
	GroundBlend.scatter_tufts(root, Rect2(-22.0, -16.0, 44.0, 15.0), 0.0, PATHS, 1800, tuft, 523, 0.15, Rect2(), h).name = "TuftsSlope"


## 山坡网格是 1 米一格的三角面，草和树按面上的真实高度摆
static func ground_mesh_height(p: Vector2) -> float:
	if p.y >= -1.2 and absf(p.x) <= 18.0:
		return 0.0
	var x0 := floorf(p.x)
	var z0 := floorf(p.y)
	var z1 := z0 + 1.0
	if p.y > -2.0 and p.y < -1.2:
		z1 = -1.2
	elif p.y >= -1.2:
		return ground_height(Vector2(x0, p.y)) * (1.0 - (p.x - x0)) + ground_height(Vector2(x0 + 1.0, p.y)) * (p.x - x0)
	var fx := p.x - x0
	var fz := (p.y - z0) / (z1 - z0)
	var a := ground_height(Vector2(x0, z0))
	var b := ground_height(Vector2(x0 + 1.0, z0))
	var c := ground_height(Vector2(x0 + 1.0, z1))
	var d := ground_height(Vector2(x0, z1))
	return a + (b - a) * fx + (c - b) * fz if fx >= fz else a + (c - d) * fx + (d - a) * fz


## 成簇的灌木和野花：墙根、石阶两侧、崖脚、树下、路边、石坪边
func _build_beds(root: Node3D) -> void:
	var h := func(p: Vector2) -> float:
		if absf(p.x) < 3.35 and p.y < 9.3 or (absf(p.x) < 6.75 and p.y < 9.2 and p.y > -1.0):
			return NAN # 石阶和石坪
		if absf(p.y - GATE_Z) < 0.62 and absf(p.x) > 4.2 or GroundBlend.path_distance(p, PATHS) < 0.25:
			return NAN # 院墙和土路
		if absf(p.x - SHELTER_POS.x) < 1.7 and absf(p.y - SHELTER_POS.z) < 1.5 or p.distance_to(Vector2(STELE_POS.x, STELE_POS.z + 0.5)) < 0.7 or p.distance_to(Vector2(EXIT_SIGN_POS.x, EXIT_SIGN_POS.z + 0.5)) < 0.7:
			return NAN
		for r: Array in ROCKS:
			if String(r[0]).begins_with("WK_Boulder") and p.distance_to(Vector2(r[1], r[2])) < 1.05 * float(r[4]):
				return NAN
		return ground_mesh_height(p)
	var beds := PlantBeds.new(5204, h)
	for s: float in [-1.0, 1.0]:
		beds.along([Vector2(s * 7.0, 0.85), Vector2(s * 21.0, 0.85)], 0.15, 34, PlantBeds.SHRUB)
		beds.along([Vector2(s * 3.9, -1.6), Vector2(s * 3.9, -15.5)], 0.35, 46, PlantBeds.SHADE)
		beds.fill(Rect2(3.6 if s > 0.0 else -18.0, -6.0, 14.4, 5.0), 60, PlantBeds.SHADE)
		beds.along([Vector2(s * 7.3, 1.8), Vector2(s * 7.3, 9.6)], 0.3, 20, PlantBeds.MEADOW)
	for r: Array in ROCKS:
		var big := String(r[0]).begins_with("WK_Cliff")
		var rad := (3.0 if big else 1.35) * float(r[4])
		for i in range(5 if big else 3):
			beds.along([Vector2(r[1] - rad, r[2] + rad * 0.95), Vector2(r[1] + rad, r[2] + rad * 0.95)], 0.2, 4, PlantBeds.SHADE if big else PlantBeds.MEADOW)
	for t: Array in TREES:
		if float(t[2]) > 0.0:
			beds.fill(Rect2(float(t[1]) - 1.5, float(t[2]) - 0.9, 3.0, 2.2), 9, PlantBeds.SHADE)
	for i in range(2):
		for k in range(1, (PATHS[i] as Array).size()):
			var a: Vector3 = PATHS[i][k - 1]
			var b: Vector3 = PATHS[i][k]
			var len_m := Vector2(a.x, a.y).distance_to(Vector2(b.x, b.y))
			beds.along([Vector2(a.x, a.y), Vector2(b.x, b.y)], maxf(a.z, b.z) + 0.75, int(len_m * 2.4), PlantBeds.MEADOW)
	for c: Array in [[-8.0, 11.5], [-13.0, 9.6], [-15.0, 17.0], [-6.0, 16.5], [-10.0, 20.0], [12.5, 9.2], [13.5, 18.0], [10.5, 21.0], [-1.0, 21.0], [-3.8, 13.2], [15.0, 12.8], [6.6, 10.8]]:
		beds.fill(Rect2(float(c[0]) - 1.3, float(c[1]) - 0.8, 2.6, 1.6), 9, PlantBeds.SHRUB)
	beds.commit(root, collision_root)


func _plant(root: Node3D, id: String, p: Vector2, yaw: float, scl: float, node_name: String) -> void:
	# 坡上取树根四周最低的一点，下坡一侧的根也埋得住
	var y := ground_mesh_height(p)
	if p.y < -1.2 or absf(p.x) > 18.0:
		for o: Vector2 in [Vector2(0.95, 0.0), Vector2(-0.95, 0.0), Vector2(0.0, 0.95), Vector2(0.67, 0.67), Vector2(-0.67, 0.67)]:
			y = minf(y, ground_mesh_height(p + o))
	GlbLoader.instantiate_glb(id + ".glb", root, Vector3(p.x, y - 0.02, p.y), Vector3(0.0, yaw, 0.0), Vector3(scl, scl, scl), node_name)


## 守门弟子先只是布景；真打 / 日常那批合并后，再把可对话的武当外门弟子搬过来
func _build_guards() -> void:
	for i in range(GUARDS.size()):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
		mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex("npc_wudang_disciple_sheet.png"))
		mat.set_shader_parameter("normal_tex", TextureLoader.load_tex("npc_wudang_disciple_normal.png"))
		mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
		mat.set_shader_parameter("frame_coords", Vector2.ZERO)
		mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
		mat.set_shader_parameter("normal_depth", 1.05)
		mat.set_shader_parameter("roughness_val", 0.85)
		mat.set_shader_parameter("specular_val", 0.12)
		var mi := MeshInstance3D.new()
		mi.name = "WG_Guard_%d" % i
		var q := QuadMesh.new()
		q.size = Vector2(64.0, 96.0) * PlayerController.PIXEL_SIZE
		mi.mesh = q
		mi.material_override = mat
		mi.position = GUARDS[i] + Vector3(0.0, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE, 0.0)
		mi.layers = WaterSystem.LAYER_ABOVE_WATER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		add_child(mi)
		guard_mats.append(mat)
		_cyl(GUARDS[i], 0.28, 1.6)


func _build_collisions() -> void:
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 11.2, 1.4, GATE_Z), Vector3(13.2, 2.8, 0.75)) # 院墙
		_box(Vector3(s * (WALK_X + 0.3), 1.4, 9.5), Vector3(0.6, 2.8, 22.0))
		for x: float in [2.48, 4.6]:
			_box(Vector3(s * x, 1.4, GATE_Z), Vector3(0.84, 2.8, 1.7))
	_box(Vector3(0.0, 2.6, STAIR_WALK_END - 0.3), Vector3(5.6, 5.0, 0.6))
	_box(Vector3(0.0, 1.4, WALK_Z + 0.3), Vector3(WALK_X * 2.0 + 1.0, 2.8, 0.6))
	for l: Vector3 in LAMPS:
		_cyl(l, 0.32, 1.7)
	for t: Array in TREES:
		if float(t[2]) > 0.0 and absf(float(t[1])) < WALK_X:
			_cyl(Vector3(t[1], 0.0, t[2]), 0.42, 2.4)
	for r: Array in ROCKS:
		if float(r[2]) > 0.0:
			_cyl(Vector3(r[1], 0.0, r[2]), (0.95 if r[0] == "WK_Boulder_A" else 0.58) * float(r[4]), 2.0)
	# 草亭：四根柱子和坐凳，亭子里能进
	var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(-8.0)), SHELTER_POS)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_cyl(turn * Vector3(sx * 1.25, 0.0, sz * 0.95), 0.18, 2.0)
	_box(turn * Vector3(0.0, 0.4, -0.95), Vector3(2.5, 0.8, 0.4), -8.0)
	_box(turn * Vector3(-1.25, 0.4, 0.0), Vector3(0.4, 0.8, 1.9), -8.0)


func _box(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = center
	cs.rotation_degrees.y = yaw
	collision_root.add_child(cs)


func _cyl(foot: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	cs.shape = c
	cs.position = foot + Vector3(0.0, height * 0.5, 0.0)
	collision_root.add_child(cs)


# ---------------------------------------------------------------- 挡住侠客的树和亭子淡出

func _ready() -> void:
	_fader = OccluderFader.new()
	_fader.name = "OccluderFader"
	add_child(_fader)
	visibility_changed.connect(_fader.sync_shadow_visibility)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var atmo: Variant = get_parent().get("atmosphere_system")
	if atmo is AtmosphereSystem:
		set_dusk((atmo as AtmosphereSystem).is_dusk)
	for i in range(guard_mats.size()):
		guard_mats[i].set_shader_parameter("frame_coords", Vector2(float(int(_time / 0.55 + 0.37 * float(i)) % 2), 0.0))
	var cam := get_viewport().get_camera_3d()
	if cam == null or player == null:
		return
	sync_camera_occlusion(cam.global_position, player.position, false)
	_fader.advance(delta)


func sync_camera_occlusion(cam_pos: Vector3, hero_pos: Vector3, immediate: bool = true) -> Array[String]:
	if _entries.is_empty():
		for pattern: String in OCCLUDERS:
			for n in find_children(pattern, "Node3D", true, false):
				if (n as Node3D).position.z < 0.0:
					continue
				var e := OccluderFader.build_entry(n.name, n as Node3D)
				if not e.is_empty():
					_fader.register(n.name, n as Node3D)
					_entries.append(e)
	var blocked: Dictionary = {}
	for e: Dictionary in _entries:
		for h: float in [0.5, 1.2]:
			var v := hero_pos + Vector3(0.0, h, 0.0) - cam_pos
			if OccluderFader.ray_hits_entry(cam_pos, v.normalized(), v.length(), e):
				blocked[e["id"]] = true
				break
	_fader.set_blocked(blocked, immediate)
	var out: Array[String] = []
	out.assign(blocked.keys())
	return out


func get_occluder_fader() -> OccluderFader:
	return _fader
