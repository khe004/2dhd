class_name RegionWudangWild
extends MountainRegion

## 武当后山（看板 #83），单独一张图：丹房旁的柴门进来 → 三岔路口 → 西边险林 → 爬石阶上采参崖坡 → 下到寒潭 → 过独木桥上松岭 → 石板桥回路口。
## 松岭南边下山去药村的路先用木栅封着。地形、路和高度在 wild_ground.gd。这里没有砌好的石墙和铺地，全是土路、碎石和密林。

const GATE_POS := Vector3(0.0, 2.0, 12.6)
const HUT_POS := Vector3(33.4, 3.6, -13.7)
const FALL_POS := Vector3(2.0, 0.6, -30.5)
const FALL_SIZE := Vector2(2.6, 7.4)
const CHEST_POS := Vector2(1.0, -19.45) # 寒潭边的旧木箱，巨蟒守着；开没开由门派剧情换成敞盖的那件
const BARRIER_POS := Vector3(31.0, 2.5, 8.9)

## 岩壁和大石头：x、z、宽、深、顶面高度、转角。宽到 7 米以上用高崖，3 米以上用矮崖，其余是散石
const PRINTS_ROCK := 27 # ROCKS 里脚印石壁是第几块
const ROCKS := [
	[-30.0, -28.8, 9.0, 4.4, 11.5, 8.0], [-21.0, -29.6, 11.0, 4.6, 12.0, -6.0], [-11.6, -30.6, 8.5, 5.0, 10.6, 10.0], [-5.2, -32.4, 8.4, 4.6, 9.6, -8.0], [9.0, -32.4, 8.4, 4.6, 9.2, 6.0], [2.0, -33.4, 8.4, 5.2, 8.6, 0.0],
	[16.4, -30.6, 8.0, 5.0, 8.6, -12.0], [25.0, -22.4, 7.4, 4.0, 7.0, 6.0], [35.4, -18.6, 7.0, 4.2, 7.4, -10.0],
	[-35.6, -8.0, 4.4, 7.0, 6.8, 80.0], [-32.6, -20.6, 4.2, 5.6, 7.6, 95.0], [-10.0, -26.6, 3.4, 2.6, 5.4, 20.0],
	[-14.6, -11.9, 2.6, 1.8, 3.8, 15.0], [9.9, -11.6, 2.4, 1.6, 2.2, -20.0], [19.0, -13.4, 2.4, 1.7, 3.6, 30.0], [-3.9, 5.6, 1.7, 1.3, 2.8, 0.0], [-7.0, -21.4, 2.2, 1.6, 2.2, 40.0], [9.6, -21.6, 2.0, 1.5, 1.7, 10.0],
	[-1.4, -20.9, 1.5, 1.1, 1.15, 60.0], [4.6, -21.2, 1.8, 1.2, 1.2, -30.0], [13.0, -14.2, 1.6, 1.1, 1.6, 0.0], [17.5, -15.0, 2.6, 1.9, 2.5, 25.0], [17.3, -12.2, 2.8, 2.0, 2.9, -35.0], [17.6, -9.4, 2.2, 1.7, 2.6, 50.0], [18.4, -1.2, 1.7, 1.2, 2.3, 45.0], [38.0, -7.0, 2.4, 1.8, 4.6, 70.0], [-24.6, 0.4, 2.2, 1.5, 3.6, -15.0],
	[26.8, -16.8, 5.2, 3.0, 8.4, 0.0], # 松岭的脚印石壁
]
## 前人练梯云纵踩出来的脚印：一步比一步高，步子越来越大
const FOOTPRINTS := [Vector2(26.1, 0.85), Vector2(26.7, 1.6), Vector2(26.2, 2.5), Vector2(26.9, 3.6), Vector2(26.4, 4.9)]
## 近处要让开镜头的单棵树，成片的林子在 _build_forest 里
const LONE_TREES := [
	["fol_pine_gnarled", 19.4, -11.0], ["fol_pine_gnarled", 36.6, -2.6], ["fol_maple_lean", -30.2, -3.0], ["fol_fir_spire", -13.0, -9.6], ["fol_willow_bank", 10.6, -22.6], ["fol_maple_full", -5.4, -1.6], ["fol_pine_young", 6.6, 0.2],
]
const LOGS := [[Vector2(-28.6, -2.2), 24.0], [Vector2(-14.6, 1.6), -12.0], [Vector2(6.0, 7.0), 8.0]]
const STUMPS := [Vector2(-16.0, -9.6), Vector2(-26.4, -11.6), Vector2(36.0, -10.2), Vector2(24.6, -14.0)]
## 药材：图集第几格、位置。0 雪莲参，1 蛇胆草，2 松茸。先当布景，采药以后再做
const HERBS := [
	[0, -23.4, -25.3], [0, -18.6, -25.7], [0, -14.4, -24.8],
	[1, -5.6, -18.9], [1, 7.6, -19.3], [1, 9.2, -14.6],
	[2, 35.4, -5.2], [2, 21.4, -5.4], [2, 29.8, -13.6],
]
const MOONLIT := [Vector2(0.0, 4.0), Vector2(-10.0, 0.0), Vector2(-22.0, -6.5), Vector2(-28.0, -15.5), Vector2(-18.5, -23.0), Vector2(-7.0, -18.5), Vector2(1.5, -16.0), Vector2(0.4, -6.0), Vector2(15.0, -18.0), Vector2(26.0, -7.6), Vector2(17.0, 3.0), Vector2(31.4, 5.0)]
const OCCLUDERS := ["WW_Gate", "WW_Hut", "WW_HideRack", "WWTree_*", "WWEdge_*", "SceneSign_*"]

var _edge_trees: Array[Dictionary] = [] # {"id", "node", "aabb"}，"entry" 用到才补


static func sample_walkable_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	return WildGround.walk_height(p)


func build() -> Dictionary:
	begin("Region_S05_WudangWild", "RegionS05WildCollisions", OCCLUDERS)
	_build_ground()
	_build_rocks()
	_build_props()
	_build_water()
	_build_forest()
	_build_undergrowth()
	_build_herbs()
	_build_collisions()
	return result()


## 地面东西分三片，每片的材质只带自己附近的路和露石点：着色器逐像素要把这些点全查一遍，带得越多越慢
func _build_ground() -> void:
	var spots: Array[Vector3] = [Vector3(-3.6, -18.4, 2.0), Vector3(1.5, -18.8, 2.4), Vector3(6.2, -18.2, 2.0), Vector3(-22.4, -24.8, 1.9), Vector3(-18.0, -25.0, 2.0), Vector3(-14.2, -24.4, 1.6), Vector3(12.6, -20.0, 1.4), Vector3(17.6, -15.4, 1.2), Vector3(13.2, -8.0, 1.2), Vector3(18.6, -4.6, 1.2), Vector3(14.0, 0.6, 1.2), Vector3(18.4, 6.0, 1.2)]
	for r: Array in ROCKS:
		if float(r[2]) > 2.0:
			spots.append(Vector3(r[0], r[1], float(r[2]) * 0.42))
	for strip: Array in [["GroundWest", WildGround.X0, -10.0], ["GroundPool", -10.0, 16.0], ["GroundPines", 16.0, WildGround.X1]]:
		var x0 := float(strip[1])
		var x1 := float(strip[2])
		var ground := CragFlora.mountain_ground(GroundBlend.make_material(paths_near(x0, x1), 7.0, 0.9, 1.0))
		GroundBlend.add_rock(ground, spots.filter(func(q: Vector3) -> bool: return q.x > x0 - q.z - 2.0 and q.x < x1 + q.z + 2.0), 0.06)
		if strip[0] == "GroundPines": # 松岭一带地上落满松针
			ground.set_shader_parameter("dirt_tex", TextureLoader.load_tex("ww_needles_albedo.png"))
			ground.set_shader_parameter("dirt_normal_tex", TextureLoader.load_tex("ww_needles_normal.png"))
			ground.set_shader_parameter("dirt_uv_scale", TextureLoader.pixel_uv_scale_for("ww_needles").x)
		region_world_mats.append(ground)
		ground_patch(strip[0], ground, WildGround.Z0, WildGround.Z1, WildGround.lattice, x0, x1)


## 经过 x0 到 x1（两边各放宽 5 米）的路段
static func paths_near(x0: float, x1: float) -> Array:
	var out := []
	for path: Array in WildGround.dirt_paths():
		var run := []
		for i in range(1, path.size()):
			var a: Vector3 = path[i - 1]
			var b: Vector3 = path[i]
			if maxf(a.x, b.x) > x0 - 5.0 and minf(a.x, b.x) < x1 + 5.0:
				if run.is_empty():
					run.append(a)
				run.append(b)
			elif not run.is_empty():
				out.append(run)
				run = []
		if not run.is_empty():
			out.append(run)
	return out


func _build_rocks() -> void:
	var root := group("WildRocks")
	var kit := MountainKit.new(root, collision_root, 83)
	# 上下采参崖坡的石阶：山里随手垫的石板，大小不齐
	var rng := RandomNumberGenerator.new()
	rng.seed = 831
	for leg: Array in [[Vector2(-28.8, -13.2), Vector2(-29.0, -14.0), Vector2(-27.5, -19.0), Vector2(-24.6, -21.0)], [Vector2(-13.0, -22.8), Vector2(-9.5, -22.0), Vector2(-7.5, -18.5), Vector2(-6.0, -17.7)]]:
		var t := 0.0
		for i in range(1, leg.size()):
			var a: Vector2 = leg[i - 1]
			var b: Vector2 = leg[i]
			while t < a.distance_to(b):
				var p := a.move_toward(b, t) + Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.05, 0.05))
				var yaw := atan2(b.x - a.x, b.y - a.y) + rng.randf_range(-0.22, 0.22)
				var k := Vector3(rng.randf_range(1.05, 1.45), 1.4, rng.randf_range(0.55, 0.72))
				kit._put("WK_Slab_%s" % ["A", "B", "C"][rng.randi_range(0, 2)], Transform3D(Basis(Vector3.UP, yaw).scaled_local(k), Vector3(p.x, WildGround.height(p) + 0.05, p.y)))
				t += rng.randf_range(0.62, 0.78)
			t -= a.distance_to(b)
	# 溪边和潭边的散石，把切得太直的土坎遮掉
	for x in range(WildGround.X0, WildGround.X1):
		for z in range(-31, 18):
			var p := Vector2(x, z) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
			var wet := WildGround.water_at(p).x
			var chance := rng.randf()
			var size := rng.randf_range(0.34, 0.85)
			var spin := rng.randf_range(0.0, TAU)
			if wet < -0.35 or wet > 0.75 or chance > 0.42 or WildGround.off_walk(p) < 0.45:
				continue
			if WildGround.BRIDGES.any(func(b: Array) -> bool: return absf(p.x - float(b[0])) < 3.4 and absf(p.y - float(b[1])) < 1.6):
				continue
			kit._put("WK_Boulder_A" if z % 2 == 0 else "WK_Boulder_B", Transform3D(Basis(Vector3.UP, spin).scaled_local(Vector3(size, size * 0.9, size)), Vector3(p.x, WildGround.height(p) + 0.08, p.y)))
	kit.commit()
	for i in range(ROCKS.size()):
		var r: Array = ROCKS[i]
		var w := float(r[2])
		var part := "WK_Cliff_B" if w >= 7.0 else "WK_Cliff_A" if w > 3.0 else "WK_Boulder_A" if i % 2 == 0 else "WK_Boulder_B"
		var box: AABB = MountainKit.part_mesh(part).get_aabb()
		var base := WildGround.height(Vector2(r[0], r[1])) - (1.4 if w > 3.0 else 0.5)
		var tall := float(r[4]) - base
		var turned := absf(float(r[5])) > 60.0 # 侧着放的：宽和深对调
		var k := Vector3((float(r[3]) if turned else w) / box.size.x, tall / box.size.y, (w if turned else float(r[3])) / box.size.z)
		var rock := kit.cliff(part, Vector3(r[0], base - box.position.y * k.y, r[1]), r[5], k)
		rock.name = "WW_Rock_%d" % i
		CragFlora.grow(rock, 8300 + i, 0.2 if i == PRINTS_ROCK else 0.9) # 脚印石壁少长草，免得盖住脚印
	var foot_y := WildGround.height(Vector2(26.4, -14.8))
	for i in range(FOOTPRINTS.size()):
		var d := Decal.new()
		d.name = "WW_Footprint_%d" % i
		d.texture_albedo = TextureLoader.load_tex("fx_footprint.png")
		d.size = Vector3(0.385, 2.2, 0.665) # 投影盒只到石壁前沿，不伸进能走的空地
		d.normal_fade = 0.0
		root.add_child(d)
		# 投影朝石壁里打，脚尖朝上
		d.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.BACK, 0.14 if i % 2 == 0 else -0.14), Vector3(FOOTPRINTS[i].x, foot_y + FOOTPRINTS[i].y, -16.0))


func _part(root: Node3D, part: String, pos: Vector3, yaw: float = 0.0, node_name: String = "", glb: String = "wd_wild.glb") -> void:
	MountainKit.own_part(GlbLoader.instantiate_kit_part(glb, part, root, pos, Vector3(0.0, yaw, 0.0), Vector3.ONE, part if node_name == "" else node_name))


static func on_ground(p: Vector2) -> Vector3:
	return Vector3(p.x, WildGround.height(p), p.y)


func _build_props() -> void:
	var root := group("WildProps")
	_part(root, "WW_Gate", GATE_POS)
	for i in range(3):
		for s: float in [-1.0, 1.0]:
			var p := Vector2(s * (2.12 + 2.05 * float(i)), GATE_POS.z)
			_part(root, "WW_Fence", on_ground(p), 0.0 if s > 0.0 else 180.0, "WW_Fence_%d" % root.get_child_count())
	var log_b: Array = WildGround.BRIDGES[0]
	var slab_b: Array = WildGround.BRIDGES[1]
	_part(root, "WW_LogBridge", Vector3(log_b[0], log_b[2], log_b[1]))
	_part(root, "WW_SlabBridge", Vector3(slab_b[0], slab_b[2], slab_b[1]))
	_part(root, "WW_Hut", HUT_POS)
	_part(root, "WW_HideRack", on_ground(Vector2(29.9, -14.6)), 8.0)
	_part(root, "WW_FirePit", on_ground(Vector2(33.0, -10.8)))
	_part(root, "WB_Firewood", on_ground(Vector2(36.6, -13.0)), -18.0, "WW_Firewood", "wd_back.glb")
	_part(root, "WW_Barrier", BARRIER_POS, 4.0)
	_part(root, "WW_Chest", on_ground(CHEST_POS), 10.0)
	_part(root, "WW_Chest_Open", on_ground(CHEST_POS), 10.0)
	(root.get_node("WW_Chest_Open") as Node3D).visible = false
	for i in range(LOGS.size()):
		_part(root, "WW_Log", on_ground(LOGS[i][0]), LOGS[i][1], "WW_Log_%d" % i)
	for i in range(STUMPS.size()):
		_part(root, "WW_Stump", on_ground(STUMPS[i]), 70.0 * float(i), "WW_Stump_%d" % i)
	SceneSign.post(root, "sign_xianlin", on_ground(Vector2(-2.7, 1.3)))
	SceneSign.post(root, "sign_songling", on_ground(Vector2(3.0, 1.5)))
	SceneSign.post(root, "sign_yaocun", on_ground(Vector2(32.6, 6.6)))
	add_light(root, on_ground(Vector2(33.0, -10.8)) + Vector3(0.0, 0.7, 0.2), 6.0)
	add_light(root, HUT_POS + Vector3(0.0, 1.7, 0.6), 4.5)
	# 山里没有灯，入夜靠几片月光看路
	for p: Vector2 in MOONLIT:
		add_light(root, on_ground(p) + Vector3(0.0, 4.2, 2.0), 11.0)
		lamp_lights[-1].light_color = Color(0.62, 0.74, 0.96)


func _build_water() -> void:
	var root := group("WildWater")
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/still_pool.gdshader") as Shader
	var pool := MeshInstance3D.new()
	pool.name = "WW_Pool"
	var pm := PlaneMesh.new()
	pm.size = Vector2(19.0, 14.0)
	pool.mesh = pm
	pool.position = Vector3(WildGround.POOL.x, WildGround.POOL_Y, WildGround.POOL.y - 0.6)
	var stream := MeshInstance3D.new()
	stream.name = "WW_Stream"
	stream.mesh = _stream_mesh()
	for mi: MeshInstance3D in [pool, stream]:
		mi.material_override = wm
		mi.layers = WaterSystem.LAYER_MAIN_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/waterfall.gdshader") as Shader
	var fall := MeshInstance3D.new()
	fall.name = "WW_Waterfall"
	var q := QuadMesh.new()
	q.size = FALL_SIZE
	fall.mesh = q
	fall.material_override = fm
	fall.position = FALL_POS + Vector3(0.0, FALL_SIZE.y * 0.5, 0.0)
	fall.layers = WaterSystem.LAYER_MAIN_ONLY
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fall)
	add_mist(root, FALL_POS + Vector3(0.0, 0.7, 1.2), Vector2(6.0, 3.0), 1.5, 1.2, 0.5)
	root.add_child(puff("FallSpray", FALL_POS + Vector3(0.0, 0.3, 0.5), 26, 1.3, 0.07, Color(0.88, 0.95, 0.94, 0.75), 0.8, Vector3(1.2, 0.05, 0.3)))


## 溪水：沿折线一条带子，水面跟着往南一点点低下去
func _stream_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = WildGround.STREAM
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for i in range(pts.size()):
		var a := Vector2(pts[maxi(i - 1, 0)][0], pts[maxi(i - 1, 0)][1])
		var b := Vector2(pts[mini(i + 1, pts.size() - 1)][0], pts[mini(i + 1, pts.size() - 1)][1])
		var side := (b - a).normalized().orthogonal() * 2.5
		var c := Vector3(pts[i][0], pts[i][2], pts[i][1])
		left.append(c + Vector3(side.x, 0.0, side.y))
		right.append(c - Vector3(side.x, 0.0, side.y))
	for i in range(1, pts.size()):
		GroundBlend.add_face(st, left[i - 1], right[i - 1], right[i], 0.0, Vector3.UP)
		GroundBlend.add_face(st, left[i - 1], right[i], left[i], 0.0, Vector3.UP)
	return st.commit()


# ---------------------------------------------------------------- 草木

static func _near_rock(p: Vector2, gap: float) -> bool:
	for r: Array in ROCKS:
		var half := Vector2(float(r[2]), float(r[3])) * 0.5
		if absf(p.x - float(r[0])) < half.x + gap and absf(p.y - float(r[1])) < half.y + gap:
			return true
	return false


## 高树种在 p 会不会挡住镜头：2 不能种，1 可能挡（单棵、会淡出），0 不挡
static func tree_blocks(p: Vector2) -> int:
	if WildGround.area_distance(p, [WildGround.POOL.x, WildGround.POOL.y, WildGround.POOL.z, WildGround.POOL.w, 0.0, 6.0]) < 12.0 and p.y > WildGround.POOL.y and absf(p.x - WildGround.POOL.x) < 9.0:
		return 2 # 寒潭水面前头不挡
	var out := 0
	for s in range(1, 20):
		for dx: float in [0.0, -2.4, 2.4, -4.8, 4.8]:
			if absf(dx) > view_half(float(s)):
				continue
			var q := p + Vector2(dx, -float(s))
			if WildGround.off_walk(q) > 0.3:
				continue
			if s <= 3 and dx == 0.0:
				return 2
			if s <= 4 and absf(dx) < 3.0:
				for a: Array in WildGround.AREAS:
					if WildGround.area_distance(q, a) < 0.3:
						return 2
			out = 1
	return out


## 主角南边 dz 米处，画面中间要让开多宽（半宽）：越靠近镜头，同一棵树占的画面越大
static func view_half(dz: float, cam_dist: float = 21.5) -> float:
	return 1.6 + 0.24 * maxf(0.0, cam_dist - dz)


## 除了正好挡住人的，镜头前面正中的高树也淡掉，不然虚化的一大团占掉半个画面
func sync_camera_occlusion(cam_pos: Vector3, hero_pos: Vector3, immediate: bool = true) -> Array[String]:
	if _entries.is_empty() and _edge_trees.is_empty():
		_register_occluders()
	var blocked: Dictionary = {}
	# 镜头可能拉远、被夹偏或被玩家转开，前景按镜头到人的真实方向和距离算
	var back := Vector2(cam_pos.x - hero_pos.x, cam_pos.z - hero_pos.z)
	var reach := back.length()
	var axis := back / maxf(reach, 0.01)
	for t: Dictionary in _edge_trees:
		var node := t["node"] as Node3D
		var d := Vector2(node.global_position.x - hero_pos.x, node.global_position.z - hero_pos.z)
		var along := d.dot(axis)
		if along > 1.0 and along < reach and absf(d.cross(axis)) < view_half(along, reach):
			blocked[t["id"]] = true
			continue
		for h: float in [0.5, 0.85, 1.0, 1.2]:
			var aim := hero_pos + Vector3(0.0, h, 0.0)
			if not (t["aabb"] as AABB).intersects_segment(cam_pos, aim):
				continue
			if not t.has("entry"): # 三角面用到了才算，两百棵一起算太慢
				t["entry"] = OccluderFader.build_entry(t["id"], node)
			var v := aim - cam_pos
			if not (t["entry"] as Dictionary).is_empty() and OccluderFader.ray_hits_entry(cam_pos, v.normalized(), v.length(), t["entry"]):
				blocked[t["id"]] = true
				break
	for e: Dictionary in _entries:
		for h: float in [0.5, 0.85, 1.2]:
			var v := hero_pos + Vector3(0.0, h, 0.0) - cam_pos
			if OccluderFader.ray_hits_entry(cam_pos, v.normalized(), v.length(), e):
				blocked[e["id"]] = true
				break
	_fader.set_blocked(blocked, immediate)
	var out: Array[String] = []
	out.assign(blocked.keys())
	return out


func _register_occluders() -> void:
	for pattern: String in OCCLUDERS:
		for n: Node3D in find_children(pattern, "Node3D", true, false):
			var id := String(n.name)
			if id.begins_with("WWEdge") or id.begins_with("WWTree"):
				var box := AABB()
				for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
					if mi.mesh == null:
						continue
					var part := mi.global_transform * mi.get_aabb()
					box = part if box.size == Vector3.ZERO else box.merge(part)
				_edge_trees.append({"id": id, "node": n, "aabb": box})
				_fader.register(id, n)
				continue
			var e := OccluderFader.build_entry(id, n)
			if not e.is_empty():
				_fader.register(id, n, 0.35 if id == "WW_Gate" else 0.0) # 从门底下走过，留一层影子
				_entries.append(e)


func _build_forest() -> void:
	var root := group("WildForest")
	for i in range(LONE_TREES.size()):
		var t: Array = LONE_TREES[i]
		plant_tree(root, t[0], Vector2(t[1], t[2]), float(i) * 73.0, 1.0, "WWTree_%d" % i, WildGround.height)
	var rng := RandomNumberGenerator.new()
	rng.seed = 832
	var woods := {} # 按 14 米见方分堆合批：看不见的整堆不画，近的先画，后面被挡住的树叶不用重复上色
	var kinds := [
		["fol_fir_spire", "fol_fir_slender", "fol_fir_spire", "fol_fir_slender", "fol_fir_spire", "fol_fir_spire", "fol_pine_tall", "fol_fir_slender"],
		["fol_fir_slender", "fol_fir_spire", "fol_pine_young", "fol_fir_slender"],
		["fol_pine_tall", "fol_pine_gnarled", "fol_pine_tall", "fol_pine_young"],
	]
	var edge := 0
	var step := 2.5
	for iz in range(int((WildGround.Z1 - WildGround.Z0) / step)):
		for ix in range(int((WildGround.X1 - WildGround.X0) / step)):
			var p := Vector2(WildGround.X0 + (float(ix) + 0.5 + 0.5 * float(iz % 2)) * step, WildGround.Z0 + (float(iz) + 0.5) * step) + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7))
			var zone := 0 if p.x < -9.5 else 2 if p.x > 18.0 else 1
			var id: String = kinds[zone][rng.randi_range(0, (kinds[zone] as Array).size() - 1)]
			var yaw := rng.randf_range(0.0, 360.0)
			var scl := rng.randf_range(0.88, 1.18)
			if p.y > 18.0 or p.y < -44.0 or p.x > WildGround.X1 - 1.0 or WildGround.off_walk(p) < 1.5 or WildGround.water_at(p).x < 1.7 or _near_rock(p, 0.5) or not gentle(p, WildGround.height, 1.3):
				continue
			if absf(p.x) < 5.0 and p.y > 5.0 or absf(p.x - 32.0) < 2.6 and p.y > 5.0:
				continue
			if LONE_TREES.any(func(t: Array) -> bool: return p.distance_to(Vector2(t[1], t[2])) < 2.2):
				continue
			match tree_blocks(p):
				0:
					var y := WildGround.height(p)
					for o: Vector2 in [Vector2(0.8, 0.0), Vector2(-0.8, 0.0), Vector2(0.0, 0.8)]:
						y = minf(y, WildGround.height(p + o))
					var cell := Vector2i(floori(p.x / 14.0), floori(p.y / 14.0))
					if not woods.has(cell):
						woods[cell] = PlantBeds.new(1, WildGround.height)
					(woods[cell] as PlantBeds).put(id, Vector3(p.x, y - 0.02, p.y), deg_to_rad(yaw), scl)
				1:
					plant_tree(root, id, p, yaw, scl, "WWEdge_%02d" % edge, WildGround.height)
					edge += 1
	for cell: Vector2i in woods:
		var holder := Node3D.new()
		holder.name = "Woods_%d_%d" % [cell.x + 9, cell.y + 9]
		root.add_child(holder)
		(woods[cell] as PlantBeds).commit(holder)


## 林下的灌木、蕨和高草，铺满走不到的地方；路边和空地边上矮一些
func _build_undergrowth() -> void:
	var root := group("WildUndergrowth")
	var rng := RandomNumberGenerator.new()
	rng.seed = 833
	var beds: Array[PlantBeds] = [PlantBeds.new(4, WildGround.height), PlantBeds.new(5, WildGround.height), PlantBeds.new(6, WildGround.height)]
	var tall := [
		["fol_fern_broad", "fol_bush_sprawl", "fol_fern_broad", "fol_bush_round", "fol_fern_small", "fol_tallgrass_clump"],
		["fol_fern_broad", "fol_tallgrass_clump", "fol_bush_sprawl", "fol_fern_small", "fol_wildflower_white"],
		["fol_bush_round", "fol_tallgrass_clump", "fol_bush_berry", "fol_fern_small", "fol_wildflower_gold"],
	]
	var low := ["fol_fern_small", "fol_wildflower_white", "fol_tallgrass_clump", "fol_wildflower_gold", "fol_fern_small"]
	var step := 1.2
	for iz in range(int((WildGround.Z1 - WildGround.Z0) / step)):
		for ix in range(int((WildGround.X1 - WildGround.X0) / step)):
			var p := Vector2(WildGround.X0 + float(ix) * step, WildGround.Z0 + float(iz) * step) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
			var r := rng.randf()
			var pick := rng.randi()
			var yaw := rng.randf_range(0.0, TAU)
			var off := WildGround.off_walk(p)
			if off < 0.45 or p.y > 17.0 or p.y < -40.0 or absf(p.x) > 43.0 or r > (0.85 if off < 5.0 else 0.6):
				continue
			var wet := WildGround.water_at(p).x
			if wet < 0.35 or _near_rock(p, 0.0) or p.distance_to(Vector2(HUT_POS.x, HUT_POS.z)) < 2.7 or absf(p.y - GATE_POS.z) < 0.5 and absf(p.x) < 7.5 or p.y > 8.0 and GroundBlend.path_distance(p, WildGround.FAR_TRAILS) < 0.3 or p.distance_to(Vector2(29.9, -14.6)) < 1.3 or p.distance_to(Vector2(36.6, -13.0)) < 1.3 or p.distance_to(Vector2(BARRIER_POS.x, BARRIER_POS.z)) < 1.6:
				continue
			var zone := 0 if p.x < -9.5 else 2 if p.x > 18.0 else 1
			var from: Array = low if off < 0.95 else tall[zone]
			var id: String = from[pick % from.size()]
			if wet < 1.4 and pick % 5 < 2:
				id = "fol_tallgrass_reed"
			beds[zone].put(id, Vector3(p.x, WildGround.height(p) - 0.05, p.y), yaw, rng.randf_range(0.85, 1.2))
	for i in range(beds.size()):
		var holder := Node3D.new()
		holder.name = "Beds_%d" % i
		root.add_child(holder)
		beds[i].commit(holder)
	for n in root.find_children("Bed_*", "MultiMeshInstance3D", true, false):
		if not String(n.name).begins_with("Bed_fol_bush"): # 矮草小花的影子看不出来，省下来
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 能走的地方长草，只空出踩出来的路
	var paths := WildGround.dirt_paths()
	var skip := func(p: Vector2) -> bool: return WildGround.water_at(p).x < 0.4 or GroundBlend.path_distance(p, paths) < 0.2 or _near_rock(p, -0.2)
	var n := 0
	for m: Array in [
		[Rect2(-34.0, -14.0, 24.0, 15.0), 3.6, 0.12], [Rect2(-10.0, -5.0, 24.0, 17.0), 4.0, 0.25], [Rect2(-10.0, -21.0, 25.0, 16.0), 3.2, 0.2],
		[Rect2(-31.0, -28.0, 21.0, 14.0), 2.6, 0.3], [Rect2(18.0, -16.0, 21.0, 25.0), 2.2, 0.12],
	]:
		CragFlora.meadow(root, m[0], 0.0, m[1], 8340 + n, skip, m[2], WildGround.height)
		n += 1
	add_mist(root, Vector3(-24.0, 8.0, -34.0), Vector2(26.0, 7.0), 1.1, 0.7, 0.3)
	add_mist(root, Vector3(26.0, 8.0, -30.0), Vector2(26.0, 7.0), 1.1, 3.1, 0.3)


func _build_herbs() -> void:
	var mat := CragFlora.material().duplicate() as ShaderMaterial
	mat.resource_name = "ww_herbs"
	mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex("ww_herbs_albedo.png"))
	region_veg_mats.append(mat)
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	for h: Array in HERBS:
		for o: Vector2 in [Vector2.ZERO, Vector2(0.55, 0.22), Vector2(-0.42, 0.34)]:
			var p := Vector2(h[1], h[2]) + o
			var k := 1.0 if o == Vector2.ZERO else 0.72
			xfs.append(Transform3D(Basis().scaled(Vector3(k, k, k)), on_ground(p) - Vector3(0.0, 0.03, 0.0)))
			cols.append(Color(float(h[0]) / 8.0, 1.0, 0.0, 0.0 if o.x >= 0.0 else 1.0))
	var mmi := CragFlora._commit(group("WildHerbs"), "WW_Herbs", xfs, cols)
	mmi.material_override = mat


func _build_collisions() -> void:
	# 能走的地方外圈一道看不见的边；高的崖坡和低的潭边都用同一圈
	for seg: Array in WildGround.outline():
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var c := (a + b) * 0.5 + (seg[2] as Vector2) * 0.2
		box_col(Vector3(c.x, WildGround.height(c) + 0.6, c.y), Vector3(a.distance_to(b) + 0.12, 3.4, 0.3), rad_to_deg(-(b - a).angle()))
	for s: float in [-1.0, 1.0]:
		cyl_col(GATE_POS + Vector3(s * 1.05, 0.0, 0.0), 0.2, 2.4)
	box_col(HUT_POS + Vector3(0.0, 1.0, -0.2), Vector3(3.9, 2.4, 2.8))
	cyl_col(on_ground(Vector2(33.0, -10.8)), 0.55, 0.8)
	cyl_col(on_ground(Vector2(36.6, -13.0)), 0.9, 1.4)
	box_col(on_ground(CHEST_POS) + Vector3(0.0, 0.4, 0.0), Vector3(1.0, 1.4, 0.7), 10.0)
	box_col(on_ground(Vector2(29.9, -14.6)) + Vector3(0.0, 0.9, 0.0), Vector3(2.4, 2.4, 0.5), 8.0)
	box_col(BARRIER_POS + Vector3(0.0, 0.8, 0.0), Vector3(3.6, 2.4, 0.5))
	for i in range(LOGS.size()):
		box_col(on_ground(LOGS[i][0]) + Vector3(0.0, 0.4, 0.0), Vector3(4.0, 1.6, 0.75), LOGS[i][1])
	for s: Vector2 in STUMPS:
		cyl_col(on_ground(s), 0.4, 1.4)
	for t: Array in LONE_TREES:
		cyl_col(on_ground(Vector2(t[1], t[2])), 0.35, 2.4)
	for i in range(ROCKS.size()):
		var r: Array = ROCKS[i]
		if float(r[2]) <= 3.0:
			cyl_col(on_ground(Vector2(r[0], r[1])) - Vector3(0.0, 0.4, 0.0), minf(float(r[2]), float(r[3])) * 0.5 + 0.05, 2.4)
