class_name VillageLand
extends WoodedRegion

## 翠湖新手村的地、岸、草木和渡口（看板 #102）。茶楼、石拱桥、老栈桥还在 architecture_builder.gd。
## 和别的地图不同，翠湖一直留在场景里，离开时只是隐藏（world_router.gd）。
## 地形、植物和石头的位置都查 VillageGround，要改就改 assets_build/102_cuihu_village/build_ground.py 再重跑。

const KIT := "cv_village.glb"
const HOUSES := [["CV_House_A", 17.0, -2.4, 0.0], ["CV_House_B", 23.0, -3.8, 0.0], ["CV_House_C", 30.2, -1.2, -4.0]]
const MUD := Color(0.98, 0.80, 0.56)
## 没有灯的地方，入夜靠几片月光看路
const MOONLIT := [Vector2(-8.4, -5.6), Vector2(-4.2, -9.6), Vector2(-3.6, -16.0), Vector2(-12.0, 2.6), Vector2(-24.0, 3.4), Vector2(-34.0, 1.6), Vector2(-43.0, 1.0), Vector2(12.4, 1.6), Vector2(11.0, -7.4), Vector2(-15.6, -14.0), Vector2(-20.6, -8.0), Vector2(20.0, 2.6)]
const CART := Vector2(-12.2, -1.2)
const HITCH := Vector2(-16.2, -1.4)
const LAMP := Vector2(-12.1, -4.5) # 听水石边一盏石灯，夜里照着坐着的人
const TROUGH := Vector2(-23.0, 5.0)
const TRAINING := Vector2(-28.6, 0.3)
const GATE := Vector2(-43.0, -1.2) # 官道在这里拐向北，门楼正对着镜头
const FALL_X := -3.65
const FALL_Z := -13.6
const LAKE := Rect2(-90.0, -34.0, 180.0, 96.0) # 水面和湖底铺多大
const LILIES := [Vector2(-11.8, 9.4), Vector2(16.0, 7.6), Vector2(32.6, 14.4), Vector2(35.2, 14.6), Vector2(-30.0, 14.4), Vector2(-3.6, -4.6)]

## 后山土地庙背后的远景（FarVista，看板 #132）：远山、湖乡、水雾
const VISTA := [
	["far", "far_karst_range", Vector3(-10.0, -9.0, -88.0), {"dist": 98.0, "tiles": 2.0, "offset": 0.3, "haze": 0.35, "foot_haze": 0.6}],
	["far", "far_lake_hills", Vector3(-28.0, -10.4, -66.0), {"dist": 76.0, "tiles": 3.0, "offset": 0.0, "haze": 0.08, "foot_haze": 0.4}],
	["front", "front_bamboo", Vector3(0.0, 2.2, 8.0), {"width": 1.1}],
	["front", "front_grass", Vector3(0.0, -2.15, 8.0), {"width": 1.32, "hang": false}],
]
const VISTA_AREA := Rect2(-21.0, -17.2, 13.5, 4.4)

var fall_mat: ShaderMaterial
var lily_pads: Node3D # 翠湖原来那片荷塘的两组，新的荷叶荷花加进去，跟着一起换季
var lily_flowers: Node3D
var _cart_col: CollisionShape3D


func build() -> Dictionary:
	VillageGround.ensure()
	begin("VillageLand", "VillageCollisions", ["CV_House_*", "CV_Stable", "CV_Pavilion", "CV_Gate", "CV_Shrine", "CV_Desk", "CVTree_*"])
	tree_prefixes = ["CVTree"]
	faint = {"CV_Gate": 0.35}
	_build_ground()
	_build_rocks()
	_build_waterfall()
	_build_ferry()
	_build_listen_stone()
	_build_west()
	_build_collisions()
	_build_plants()
	add_child(FarVista.create(VISTA, VISTA_AREA))
	var moon := group("VillageMoonlight")
	for p: Vector2 in MOONLIT:
		add_light(moon, on_ground(p) + Vector3(0.0, 4.2, 2.0), 11.0)
		lamp_lights[-1].light_color = Color(0.62, 0.74, 0.96)
	return result()


# ---------------------------------------------------------------- 地、湖底、石头

func _build_ground() -> void:
	var rocks: Array = VillageGround.data["rocks"]
	for strip: Array in [["GroundWest", 0, 56], ["GroundYard", 56, 104], ["GroundTea", 104, 152], ["GroundFerry", 152, VillageGround.nx - 1]]:
		var a := VillageGround.x0 + float(strip[1]) * VillageGround.step
		var b := VillageGround.x0 + float(strip[2]) * VillageGround.step
		var mat := CragFlora.mountain_ground(GroundBlend.make_material(VillageGround.paths_near(a, b), 3.0, 0.75, 0.9))
		var spots: Array[Vector3] = [Vector3(-8.5, -6.1, 2.1), Vector3(-6.6, -9.6, 1.2)]
		for r: Array in rocks:
			spots.append(Vector3(r[0], r[1], float(r[2]) * 0.44))
		GroundBlend.add_rock(mat, spots.filter(func(q: Vector3) -> bool: return q.x > a - q.z - 1.0 and q.x < b + q.z + 1.0), 0.05)
		mat.set_shader_parameter("water_line", 0.0)
		region_world_mats.append(mat)
		_patch(strip[0], mat, int(strip[1]), int(strip[2]))
	# 湖心：地形网格不铺深水，底下垫一大片
	var bed := MeshInstance3D.new()
	bed.name = "LakeBed"
	var pm := PlaneMesh.new()
	pm.size = LAKE.size
	bed.mesh = pm
	bed.position = Vector3(LAKE.get_center().x, -1.40, LAKE.get_center().y)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/pond_bed.gdshader") as Shader
	bm.set_shader_parameter("pebble_albedo", TextureLoader.load_tex("cobble_albedo.png"))
	bm.set_shader_parameter("pebble_normal", TextureLoader.load_tex("cobble_normal.png"))
	bed.material_override = bm
	bed.layers = WaterSystem.LAYER_MAIN_ONLY
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)


## 半米一格的地面。全在深水里的格子跳过
func _patch(node_name: String, mat: Material, i0: int, i1: int) -> void:
	var step := VillageGround.step
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var rims := PackedVector2Array()
	var index := PackedInt32Array()
	var w := i1 - i0 + 1
	for iz in range(VillageGround.nz):
		for ix in range(i0, i1 + 1):
			var y := VillageGround.lattice(ix, iz)
			verts.append(Vector3(VillageGround.x0 + float(ix) * step, y, VillageGround.z0 + float(iz) * step))
			normals.append(Vector3(VillageGround.lattice(ix - 1, iz) - VillageGround.lattice(ix + 1, iz), step * 2.0, VillageGround.lattice(ix, iz - 1) - VillageGround.lattice(ix, iz + 1)).normalized())
			var top := y # 陡面从多高往下是石头，草从那里垂下来
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				top = maxf(top, VillageGround.lattice(ix + o.x, iz + o.y))
			rims.append(Vector2(0.0, top - y))
	for iz in range(VillageGround.nz - 1):
		for ix in range(w - 1):
			var a := iz * w + ix
			var d := a + w
			if maxf(maxf(verts[a].y, verts[a + 1].y), maxf(verts[d].y, verts[d + 1].y)) < -1.41:
				continue
			index.append_array([a, a + 1, d + 1, a, d + 1, d])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV2] = rims
	arr[Mesh.ARRAY_INDEX] = index
	var tangents := PackedFloat32Array()
	for n in normals:
		var t := (Vector3.RIGHT - n * n.x).normalized()
		tangents.append_array([t.x, t.y, t.z, 1.0])
	arr[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	add_child(mi)


func _build_rocks() -> void:
	var root := group("VillageRocks")
	var kit := MountainKit.new(root, null, 102)
	for s: Array in VillageGround.data["stones"]:
		kit._put(s[0], Transform3D(Basis(Vector3.UP, deg_to_rad(float(s[4]))).scaled_local(Vector3(s[5], s[6], s[7])), Vector3(s[1], s[2], s[3])))
	kit.commit()
	var rocks: Array = VillageGround.data["rocks"]
	for i in range(rocks.size()):
		var r: Array = rocks[i]
		var w := float(r[2])
		var part := "WK_Cliff_B" if w >= 7.0 else "WK_Cliff_A" if w > 3.0 else "WK_Boulder_A" if i % 2 == 0 else "WK_Boulder_B"
		var box: AABB = MountainKit.part_mesh(part).get_aabb()
		var base := VillageGround.height(Vector2(r[0], r[1])) - (2.2 if w > 3.0 else 0.5)
		if absf(float(r[0]) - FALL_X) < 5.0 and float(r[1]) < -12.0: # 瀑布两边的崖脚一直到潭底
			base = -0.8
		var k := Vector3(w / box.size.x, (float(r[4]) - base) / box.size.y, float(r[3]) / box.size.z)
		var rock := kit.cliff(part, Vector3(r[0], base - box.position.y * k.y, r[1]), r[5], k)
		rock.name = "CV_Rock_%d" % i
		CragFlora.grow(rock, 10200 + i, 0.9)


func _part(root: Node3D, part: String, pos: Vector3, yaw: float = 0.0, node_name: String = "") -> Node3D:
	var n := GlbLoader.instantiate_kit_part(KIT, part, root, pos, Vector3(0.0, yaw, 0.0), Vector3.ONE, part if node_name == "" else node_name)
	MountainKit.own_part(n)
	if part in ["CV_House_A", "CV_House_C"]: # 草顶和木板顶的渔家是黄泥墙，瓦房刷白灰
		var mud := MountainKit.world_material("wd2_plaster", 5, MUD)
		var mi := n as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			if mi.get_active_material(i).resource_name.contains("plaster"):
				mi.set_surface_override_material(i, mud)
	return n


static func on_ground(p: Vector2) -> Vector3:
	return Vector3(p.x, VillageGround.height(p), p.y)


# ---------------------------------------------------------------- 瀑布、溪

func _build_waterfall() -> void:
	var root := group("VillageFalls")
	fall_mat = ShaderMaterial.new()
	fall_mat.shader = load("res://shaders/waterfall.gdshader") as Shader
	var crest := VillageGround.height(Vector2(FALL_X, FALL_Z - 1.0)) + 0.42
	var fall := MeshInstance3D.new()
	fall.name = "WaterfallRibbon"
	var q := QuadMesh.new()
	q.size = Vector2(2.3, crest + 0.25)
	fall.mesh = q
	fall.material_override = fall_mat
	fall.position = Vector3(FALL_X, crest * 0.5 - 0.1, FALL_Z + 0.55)
	fall.rotation_degrees.x = -6.0
	fall.layers = WaterSystem.LAYER_ABOVE_WATER
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fall)
	# 上头的溪：沿溪沟一条带子
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last: Array[Vector3] = []
	var z := FALL_Z + 0.35
	while z > -44.0:
		var c := Vector2(FALL_X + 0.35 * sin(z * 0.35), z)
		var y := maxf(crest, VillageGround.height(c) + 0.42) if z < FALL_Z - 1.0 else crest
		var half := lerpf(1.12, 1.7, clampf((FALL_Z - z) / 2.0, 0.0, 1.0))
		var now: Array[Vector3] = [Vector3(c.x - half, y, z), Vector3(c.x + half, y, z)]
		if not last.is_empty():
			GroundBlend.add_face(st, last[0], last[1], now[1], 0.0, Vector3.UP)
			GroundBlend.add_face(st, last[0], now[1], now[0], 0.0, Vector3.UP)
		last = now
		z -= 1.0
	var brook := MeshInstance3D.new()
	brook.name = "Brook"
	brook.mesh = st.commit()
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/still_pool.gdshader") as Shader
	brook.material_override = wm
	brook.layers = WaterSystem.LAYER_ABOVE_WATER
	brook.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(brook)
	root.add_child(puff("FallSpray", Vector3(FALL_X, 0.15, FALL_Z + 1.2), 30, 1.3, 0.07, Color(0.88, 0.95, 0.94, 0.75), 0.8, Vector3(1.2, 0.05, 0.35)))
	add_mist(root, Vector3(FALL_X, 0.7, FALL_Z + 2.6), Vector2(6.0, 3.4), 1.5, 1.2, 0.45)
	GlbLoader.instantiate_kit_part("wd_wild.glb", "WW_LogBridge", root, Vector3(VillageGround.LOG[0], VillageGround.LOG[2], VillageGround.LOG[1]))
	MountainKit.own_part(root.get_node("WW_LogBridge"))


# ---------------------------------------------------------------- 渡口和渔家

func _build_ferry() -> void:
	var root := group("VillageFerry")
	_part(root, "CV_Jetty", Vector3(26.0, 0.0, 8.05))
	_part(root, "CV_Ferry", Vector3(19.6, 0.02, 11.0), 5.0)
	_part(root, "CV_Gangplank", Vector3(24.9, VillageGround.JETTY_Y, 10.9), 5.0)
	_part(root, "CV_Skiff", Vector3(31.6, 0.02, 11.6), -38.0)
	_part(root, "CV_Skiff", Vector3(12.6, 0.02, 7.5), -10.0, "CV_Skiff_2")
	for i in range(HOUSES.size()):
		var h: Array = HOUSES[i]
		var p := Vector2(h[1], h[2])
		_part(root, h[0], on_ground(p), h[3], "CV_House_%d" % i)
		root.add_child(puff("Smoke_%d" % i, on_ground(p) + Vector3(-1.2, 3.5, -0.4), 14, 4.2, 0.34, Color(0.80, 0.82, 0.80, 0.30), 0.45, Vector3(0.06, 0.02, 0.06)))
		add_light(root, on_ground(p) + Vector3(-0.4, 1.7, 2.1), 5.0)
	_part(root, "CV_Desk", on_ground(Vector2(28.8, 2.6)), -6.0)
	_part(root, "CV_NetRack", on_ground(Vector2(26.7, -1.5)), 4.0)
	_part(root, "CV_NetRack", on_ground(Vector2(34.0, 0.4)), -12.0, "CV_NetRack_2")
	_part(root, "CV_FishRack", on_ground(Vector2(20.1, 0.0)), 3.0)
	for b: Array in [["CV_Basket", 21.6, 1.0, 20.0], ["CV_Basket", 28.3, -0.2, 80.0], ["CV_Basket", 22.0, 1.45, 130.0], ["CV_Jar", 18.6, 0.1, 0.0], ["CV_Jar", 19.15, 0.3, 40.0], ["CV_Jar", 25.2, -1.5, 90.0], ["CV_Basket", 28.9, 11.5, 10.0], ["CV_Jar", 14.6, -1.0, 10.0]]:
		var p := Vector2(b[1], b[2])
		var at := on_ground(p)
		if p.y > 6.0: # 栈桥横台上的
			at.y = VillageGround.JETTY_Y
		_part(root, b[0], at, b[3], "%s_%d" % [b[0], root.get_child_count()])
	for c: Array in [[23.3, 4.0, 12.0, 0.95], [23.95, 4.15, -20.0, 0.8], [23.5, 4.05, 30.0, 0.7], [28.7, 10.5, 8.0, 0.8]]: # 清风使带来的药箱
		var p := Vector2(c[0], c[1])
		var at := on_ground(p)
		if p.y > 6.0:
			at.y = VillageGround.JETTY_Y
		elif c[3] == 0.7: # 摞在上面
			at.y += 0.48
		GlbLoader.instantiate_glb("prop_crate.glb", root, at, Vector3(0.0, c[2], 0.0), Vector3.ONE * float(c[3]), "Crate_%d" % root.get_child_count())
	for f: Array in [[15.2, 0.05, 0.0], [18.9, -0.35, 6.0], [21.3, -1.5, 0.0], [24.9, -1.85, -4.0]]:
		_part_from("wd_wild.glb", "WW_Fence", root, on_ground(Vector2(f[0], f[1])), f[2])
	SceneSign.post(root, "sign_cuihudu", on_ground(Vector2(27.9, 4.9)), 0.55)
	add_light(root, Vector3(27.2, 2.2, 5.2), 7.0)
	_lilies()

## 车马场、周家、菜地、歇脚亭、西村口、土地庙
func _build_west() -> void:
	var root := group("VillageWest")
	_part(root, "CV_Stable", on_ground(Vector2(-15.0, -4.0)))
	add_light(root, on_ground(Vector2(-13.4, -3.2)) + Vector3(0.0, 1.7, 0.6), 6.0)
	_part(root, "CV_Cart", on_ground(CART), 8.0)
	_part(root, "CV_Hitch", on_ground(HITCH), -4.0)
	_part(root, "CV_Trough", on_ground(TROUGH), 6.0)
	_part(root, "CV_House_D", on_ground(Vector2(-25.2, -3.0)), 0.0, "CV_House_3")
	add_light(root, on_ground(Vector2(-24.8, -0.9)) + Vector3(0.0, 1.7, 0.0), 5.0)
	root.add_child(puff("Smoke_3", on_ground(Vector2(-26.2, -3.6)) + Vector3(0.0, 3.4, 0.0), 14, 4.2, 0.34, Color(0.80, 0.82, 0.80, 0.30), 0.45, Vector3(0.06, 0.02, 0.06)))
	_part(root, "CV_Training", on_ground(TRAINING))
	_part(root, "CV_Jar", on_ground(Vector2(-27.5, -1.1)), 0.0, "CV_Jar_Zhou")
	_part(root, "CV_Basket", on_ground(Vector2(-22.3, -1.1)), 30.0, "CV_Basket_Zhou")
	for f: Array in [[-34.6, 4.1, 0.0], [-32.2, 4.0, 3.0], [-29.8, 4.2, -5.0]]:
		_part_from("wd_wild.glb", "WW_Fence", root, on_ground(Vector2(f[0], f[1])), f[2])
	_part(root, "CV_Pavilion", on_ground(Vector2(-38.0, -1.4)))
	add_light(root, on_ground(Vector2(-38.0, -1.0)) + Vector3(0.0, 2.0, 0.6), 6.0)
	var gate := _part(root, "CV_Gate", on_ground(GATE))
	SceneSign.board(gate, "sign_cuihu", Vector3(0.0, 2.96, 0.06))
	_part(root, "CV_Shrine", on_ground(Vector2(-16.4, -16.6)), 6.0)
	var shrine := root.get_node("CV_Shrine") as Node3D
	add_light(root, shrine.position + Vector3(0.0, 0.9, 1.0), 3.5)
	root.add_child(puff("Incense", shrine.position + Vector3(0.0, 0.8, 0.74), 8, 2.4, 0.10, Color(0.85, 0.86, 0.84, 0.35), 0.30, Vector3(0.02, 0.01, 0.02)))


# ---------------------------------------------------------------- 碰撞：路边和岸边查高度表就走不出去，这里只挡摆在路上的东西

func _build_collisions() -> void:
	for c: Array in [[23.62, 4.08, 1.5, 0.7], [28.7, 10.5, 0.55, 0.55], [28.9, 11.5, 0.5, 0.5], [28.8, 2.4, 1.6, 1.2], [HITCH.x, HITCH.y, 2.6, 0.3], [TROUGH.x, TROUGH.y, 1.6, 0.6], [TRAINING.x, TRAINING.y, 3.2, 1.0], [20.1, 0.0, 2.6, 0.4], [21.8, 1.2, 0.9, 0.9], [27.9, 4.9, 0.4, 0.3]]:
		var at := on_ground(Vector2(c[0], c[1]))
		if float(c[1]) > 6.0: # 栈桥上的，地面在水底
			at.y = VillageGround.JETTY_Y
		box_col(at + Vector3(0.0, 0.7, 0.0), Vector3(c[2], 2.4, c[3]))
	box_col(on_ground(CART) + Vector3(-0.3, 0.7, 0.0), Vector3(3.0, 2.4, 1.3))
	_cart_col = collision_root.get_child(-1) as CollisionShape3D
	for s: float in [-1.0, 1.0]:
		cyl_col(on_ground(GATE) + Vector3(2.35 * s, 0.0, 0.0), 0.36, 2.4)


## 赵镖头的镖车在不在场
func set_cart(on: bool) -> void:
	(get_node("VillageWest/CV_Cart") as Node3D).visible = on
	_cart_col.disabled = not on


## 官道封着，渡口多泊一条走不了的船
func set_boats_waiting(on: bool) -> void:
	(get_node("VillageFerry/CV_Skiff") as Node3D).visible = on


func _part_from(glb: String, part: String, root: Node3D, pos: Vector3, yaw: float) -> void:
	MountainKit.own_part(GlbLoader.instantiate_kit_part(glb, part, root, pos, Vector3(0.0, yaw, 0.0), Vector3.ONE, "%s_%d" % [part, root.get_child_count()]))


## 湖面上几片荷叶，照原来荷塘的贴图和换季材质
func _lilies() -> void:
	var pad_mat := (lily_pads.get_child(0) as MeshInstance3D).material_override
	var flower_mat := (lily_flowers.get_child(0) as MeshInstance3D).material_override
	var rng := RandomNumberGenerator.new()
	rng.seed = 1021
	for c: Vector2 in LILIES:
		for i in range(11):
			var p := c + Vector2(rng.randfn(0.0, 1.5), rng.randfn(0.0, 0.75))
			var size := rng.randf_range(0.62, 1.02)
			if VillageGround.shore(p) > -0.5:
				continue
			var pad := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(size, size)
			pad.mesh = q
			pad.material_override = pad_mat
			pad.position = Vector3(p.x, 0.03 + 0.002 * float(i), p.y)
			pad.rotation_degrees = Vector3(-90.0, rng.randf_range(0.0, 360.0), 0.0)
			lily_pads.add_child(pad)
			if i % 4 == 0:
				for yaw: float in [-25.0, 45.0]:
					var f := MeshInstance3D.new()
					var fq := QuadMesh.new()
					fq.size = Vector2(0.54, 0.54)
					f.mesh = fq
					f.material_override = flower_mat
					f.position = Vector3(p.x, 0.23, p.y)
					f.rotation_degrees.y = yaw
					lily_flowers.add_child(f)


# ---------------------------------------------------------------- 听水石

func _build_listen_stone() -> void:
	var root := group("VillageListenStone")
	var s: Array = VillageGround.STONE
	_part(root, "CV_ListenStone", Vector3(s[0], s[4], s[1]))
	add_lamps(root, [on_ground(LAMP)], "CV_Lamp")
	SceneSign.stele(root, "sign_tingshui", on_ground(Vector2(-10.9, -5.0)) - Vector3(0.0, 0.05, 0.0), 14.0)


# ---------------------------------------------------------------- 草木

func _build_plants() -> void:
	var root := group("VillagePlants")
	var list: Dictionary = VillageGround.plants
	var n := 0
	for t: Array in list["tree"]:
		GlbLoader.instantiate_glb(str(t[0]) + ".glb", root, Vector3(t[1], t[3], t[2]), Vector3(0.0, t[5], 0.0), Vector3.ONE * float(t[4]), "CVTree_%02d" % n)
		n += 1
	for kind: String in ["wood", "bed"]: # 按 16 米见方分堆合批，看不见的整堆不画
		var cells := {}
		for t: Array in list[kind]:
			var cell := Vector2i(floori(float(t[1]) / 16.0), floori(float(t[2]) / 16.0))
			if not cells.has(cell):
				cells[cell] = PlantBeds.new(1, VillageGround.height)
			(cells[cell] as PlantBeds).put(t[0], Vector3(t[1], t[3], t[2]), deg_to_rad(float(t[5])), t[4])
		for cell: Vector2i in cells:
			var holder := Node3D.new()
			holder.name = "%s_%d_%d" % [kind.capitalize(), cell.x + 9, cell.y + 9]
			root.add_child(holder)
			(cells[cell] as PlantBeds).commit(holder)
			if kind == "wood" and cell.y <= -2: # z < -16 的林子在坡顶后面，倒影里被坡和近处的树挡住，不进倒影
				WaterSystem.set_subtree_visual_layer(holder, WaterSystem.LAYER_MAIN_ONLY)
	for m in root.find_children("Bed_*", "MultiMeshInstance3D", true, false):
		var id := String(m.name)
		if id.contains("fern") or id.contains("grass") or id.contains("flower"): # 矮草小花的影子看不出来
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not id.contains("reed"): # 水里照不出矮草，不进倒影，省一遍绘制；芦苇、灌木和树照旧
				(m as VisualInstance3D).layers = WaterSystem.LAYER_MAIN_ONLY
	var solid: Array = VillageGround.data["solid"]
	var paths := VillageGround.paths
	var skip := func(p: Vector2) -> bool:
		var h := VillageGround.height(p)
		if h < 0.0 or [Vector2(0.0, -0.5), Vector2(0.5, 0.0), Vector2(-0.5, 0.0)].any(func(o: Vector2) -> bool: return absf(h - VillageGround.height(p + o)) > 0.8):
			return true # 土地庙背后挖开的崖壁和崖底
		if VillageGround.shore(p) < 0.30 or GroundBlend.path_distance(p, paths) < 0.15:
			return true
		if Vector2((p.x + 8.5) / 2.05, (p.y + 6.1) / 1.35).length() < 1.0:
			return true
		return solid.any(func(b: Array) -> bool: return absf(p.x - float(b[0])) < float(b[2]) - 0.3 and absf(p.y - float(b[1])) < float(b[3]) - 0.3)
	var i := 0
	for r: Rect2 in [Rect2(-50, -12, 20, 26), Rect2(-30, -12, 18, 22), Rect2(-12, -12, 11, 19), Rect2(-1, -12, 15, 15), Rect2(14, -10, 14, 16), Rect2(28, -10, 16, 24), Rect2(-24, -21, 20, 9), Rect2(-4, -21, 20, 9)]:
		CragFlora.meadow(root, r, 0.0, 3.4, 10240 + i, skip, 0.2, VillageGround.height).layers = WaterSystem.LAYER_MAIN_ONLY
		i += 1
	var mist := group("VillageMist")
	add_mist(mist, Vector3(-20.0, 7.0, -26.0), Vector2(30.0, 7.0), 1.1, 0.7, 0.28)
	add_mist(mist, Vector3(18.0, 7.0, -25.0), Vector2(30.0, 7.0), 1.1, 3.1, 0.28)
