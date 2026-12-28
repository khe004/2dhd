class_name MountainRegion
extends Node3D

## 山地地图的公用底子（看板 #53）：地面网格、碰撞、石灯、站岗弟子、种树、山雾、遮挡淡出。
## 地图脚本继承它，在 build() 里先调 begin()，再摆自己的东西。

const X_HALF := 40.0

var player: PlayerController = null
var region_world_mats: Array[ShaderMaterial] = []
## 会随风动的草木材质，风的参数只写给这张表
var region_veg_mats: Array[ShaderMaterial] = []
var collision_root: StaticBody3D
var lamp_lights: Array[OmniLight3D] = []
var idle_mats: Array[ShaderMaterial] = []
var _idle_rows: Array[int] = []
var _idle_sword: Array[bool] = []
var _lamp_mat: StandardMaterial3D
var _fader: OccluderFader = null
var _entries: Array[Dictionary] = []
var _occluder_patterns: Array = []
var _time := 0.0


func begin(node_name: String, col_name: String, occluders: Array) -> void:
	name = node_name
	_occluder_patterns = occluders
	collision_root = StaticBody3D.new()
	collision_root.name = col_name
	collision_root.collision_layer = CollisionBuilder.LAYER_LOWER
	collision_root.collision_mask = 0
	add_child(collision_root)


## 全部摆完之后再调用：石头、建筑、草木的材质在这里一次登记齐
func result() -> Dictionary:
	_add_new(region_world_mats, MountainKit.all_materials())
	_add_new(region_veg_mats, CragFlora.world_materials())
	_add_new(region_veg_mats, GlbLoader.get_vegetation_materials())
	return {"world_materials": region_world_mats, "veg_materials": region_veg_mats, "collision_body": collision_root}


## 同一份材质只登记一次
static func _add_new(to: Array[ShaderMaterial], more: Array) -> void:
	for m: ShaderMaterial in more:
		if not to.has(m):
			to.append(m)


func group(node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	add_child(n)
	return n


# ---------------------------------------------------------------- 地面

## z0 到 z1 之间的网格线：两端加中间的整数
static func grid_lines(z0: float, z1: float) -> Array[float]:
	var out: Array[float] = [z0]
	var z := floorf(z0) + 1.0
	while z < z1 - 0.01:
		out.append(z)
		z += 1.0
	out.append(z1)
	return out


## 一片地：x 一米一格，从 x0 到 x1（整数），height(Vector2) 给格点高度
func ground_patch(node_name: String, mat: Material, z0: float, z1: float, height: Callable, x0: float = -X_HALF, x1: float = X_HALF) -> void:
	var cols := int(x1 - x0)
	var zs := grid_lines(z0, z1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[PackedVector3Array] = []
	for z in zs:
		var row := PackedVector3Array()
		for i in range(cols + 1):
			var x := x0 + float(i)
			row.append(Vector3(x, float(height.call(Vector2(x, z))), z))
		rows.append(row)
	for k in range(zs.size() - 1):
		for i in range(cols):
			var a := rows[k][i]
			var b := rows[k][i + 1]
			var c := rows[k + 1][i + 1]
			var d := rows[k + 1][i]
			GroundBlend.add_face(st, a, b, c, a.y, Vector3.UP)
			GroundBlend.add_face(st, a, c, d, a.y, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	add_child(mi)


## 两片地在一条线上高度不一样时，沿线竖着补一条，不然从缝里看得见天。两面都有，不管哪边高
func ground_seam(node_name: String, mat: Material, from: Vector2, to: Vector2, ha: Callable, hb: Callable) -> void:
	var n := int(roundf(from.distance_to(to)))
	var side := Vector3(to.y - from.y, 0.0, from.x - to.x).normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var p := from.lerp(to, float(i) / float(n))
		var q := from.lerp(to, float(i + 1) / float(n))
		var a := Vector3(p.x, float(ha.call(p)), p.y)
		var b := Vector3(q.x, float(ha.call(q)), q.y)
		var c := Vector3(q.x, float(hb.call(q)), q.y)
		var d := Vector3(p.x, float(hb.call(p)), p.y)
		if maxf(absf(a.y - d.y), absf(b.y - c.y)) < 0.01:
			continue
		for f: Vector3 in [side, -side]:
			GroundBlend.add_face(st, a, b, c, maxf(a.y, d.y), f)
			GroundBlend.add_face(st, a, c, d, maxf(a.y, d.y), f)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


## 地面材质按世界坐标找土路和露石点；分块平移过，折线要跟着平移
static func shifted(points: Array, at: Vector3) -> Array:
	var out: Array = []
	for p: Variant in points:
		out.append(shifted(p, at) if p is Array else (p as Vector3) + Vector3(at.x, at.z, 0.0))
	return out


## 上面那片网格在 p 处三角面上的真实高度，种植物用
static func patch_height(p: Vector2, z0: float, z1: float, height: Callable) -> float:
	var x0 := floorf(p.x)
	var za := maxf(z0, floorf(p.y))
	var zb := minf(z1, floorf(p.y) + 1.0)
	var fx := p.x - x0
	var fz := (p.y - za) / maxf(zb - za, 0.001)
	var a := float(height.call(Vector2(x0, za)))
	var b := float(height.call(Vector2(x0 + 1.0, za)))
	var c := float(height.call(Vector2(x0 + 1.0, zb)))
	var d := float(height.call(Vector2(x0, zb)))
	return a + (b - a) * fx + (c - b) * fz if fx >= fz else a + (c - d) * fx + (d - a) * fz


# ---------------------------------------------------------------- 摆设

func add_lamps(root: Node3D, spots: Array, tag: String) -> void:
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.86, 0.80, 0.66)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.66, 0.30)
	_lamp_mat.emission_energy_multiplier = 0.0
	for i in range(spots.size()):
		var lamp := GlbLoader.instantiate_kit_part("wd_gate.glb", "WG_Lamp", root, spots[i], Vector3.ZERO, Vector3.ONE, "%s_%d" % [tag, i])
		MountainKit.own_part(lamp)
		var core := MeshInstance3D.new()
		core.name = "Core"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.29, 0.24)
		core.mesh = bm
		core.material_override = _lamp_mat
		core.position.y = 1.13
		lamp.add_child(core)
		add_light(root, spots[i] + Vector3(0.0, 1.45, 0.55), 7.5)
		cyl_col(spots[i], 0.32, 1.7)


## 只在入夜后亮的暖光
func add_light(root: Node3D, pos: Vector3, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = Color(1.0, 0.74, 0.44)
	light.omni_range = reach
	light.light_energy = 0.0
	root.add_child(light)
	lamp_lights.append(light)


func set_dusk(dusk: bool) -> void:
	if _lamp_mat != null:
		_lamp_mat.emission_energy_multiplier = 2.6 if dusk else 0.0
	for l in lamp_lights:
		l.light_energy = 2.8 if dusk else 0.0


## 舞剑一套十四格，每格停多少秒：过渡一带而过，定式稍停，看得出劲道
const SWORD_FORM := [0.42, 0.26, 0.12, 0.42, 0.14, 0.34, 0.30, 0.14, 0.55, 0.14, 0.45, 0.16, 0.50, 0.18]
const SWORD_GRID := Vector2(14.0, 2.0)


## 舞剑到第 t 秒时用哪一格
static func sword_frame(t: float) -> int:
	var total := 0.0
	for d: float in SWORD_FORM:
		total += d
	t = fposmod(t, total)
	for i in range(SWORD_FORM.size()):
		t -= float(SWORD_FORM[i])
		if t < 0.0:
			return i
	return SWORD_FORM.size() - 1


## 只当布景的弟子：站着呼吸，row 0 朝镜头 1 朝左 2 朝右 3 背面。*_sword 是舞剑，row 0 朝右 1 朝左
func add_idle_figure(node_name: String, sheet: String, pos: Vector3, row: int, solid: bool = true) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(sheet + "_sheet.png"))
	mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(sheet + "_normal.png"))
	var sword := sheet.ends_with("_sword")
	mat.set_shader_parameter("grid_size", SWORD_GRID if sword else Vector2(4.0, 4.0))
	mat.set_shader_parameter("frame_coords", Vector2(0.0, float(row)))
	mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	mat.set_shader_parameter("normal_depth", 1.05)
	mat.set_shader_parameter("roughness_val", 0.85)
	mat.set_shader_parameter("specular_val", 0.12)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var q := QuadMesh.new()
	q.size = Vector2(160.0 if sword else 64.0, 96.0) * PlayerController.PIXEL_SIZE
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos + Vector3(0.0, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE, 0.0)
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mi)
	mi.add_to_group("idle_figures")
	if not sword:
		SpriteBreath.enable(mat)
	idle_mats.append(mat)
	_idle_rows.append(row)
	_idle_sword.append(sword)
	if solid: # 会来会走的人另挂 SolidPerson
		cyl_col(pos, 0.28, 1.6)


## 坡太陡的地方不种树：根一边悬空一边埋得很深
static func gentle(p: Vector2, height: Callable, limit: float = 0.9) -> bool:
	var lo := INF
	var hi := -INF
	for o: Vector2 in [Vector2.ZERO, Vector2(1.1, 0.0), Vector2(-1.1, 0.0), Vector2(0.0, 1.1), Vector2(0.0, -1.1)]:
		var y := float(height.call(p + o))
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return hi - lo <= limit


## 种一棵树；height 是地面高度，坡上取树根四周最低的一点
func plant_tree(root: Node3D, id: String, p: Vector2, yaw: float, scl: float, node_name: String, height: Callable) -> void:
	var y := float(height.call(p))
	for o: Vector2 in [Vector2(0.95, 0.0), Vector2(-0.95, 0.0), Vector2(0.0, 0.95), Vector2(0.67, 0.67), Vector2(-0.67, 0.67)]:
		y = minf(y, float(height.call(p + o)))
	GlbLoader.instantiate_glb(id + ".glb", root, Vector3(p.x, y - 0.02, p.y), Vector3(0.0, yaw, 0.0), Vector3(scl, scl, scl), node_name)


static func add_mist(root: Node3D, pos: Vector3, size: Vector2, density: float, phase: float, opacity: float = 0.42) -> void:
	var mm := ShaderMaterial.new()
	mm.shader = load("res://shaders/water_mist.gdshader") as Shader
	mm.render_priority = 1
	mm.set_shader_parameter("mist_color", Color(0.84, 0.87, 0.85))
	mm.set_shader_parameter("mist_opacity", opacity)
	mm.set_shader_parameter("density_scale", density)
	mm.set_shader_parameter("flow_dir", Vector2(0.14, 0.04))
	mm.set_shader_parameter("phase_seed", phase)
	var mi := MeshInstance3D.new()
	mi.name = "Mist"
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = mm
	mi.position = pos
	mi.rotation_degrees.x = -52.0
	mi.layers = WaterSystem.LAYER_MAIN_ONLY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## 一缕往上飘的烟或火星
static func puff(node_name: String, pos: Vector3, count: int, life: float, size: float, color: Color, rise: float, area: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.position = pos
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = area
	p.direction = Vector3.UP
	p.spread = 14.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = rise * 0.7
	p.initial_velocity_max = rise * 1.3
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = g
	return p


## 压顶石比墙面探出一截，垂草照着探出后的边沿长，不然全藏在压顶石下面
func hang_vines(root: Node3D, w: Array, rng_seed: int) -> void:
	var guide := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(float(w[1]) - float(w[0]) - 0.3, float(w[4]) - float(w[3]), 0.12)
	guide.mesh = bm
	root.add_child(guide)
	guide.position = Vector3((float(w[0]) + float(w[1])) * 0.5, (float(w[3]) + float(w[4])) * 0.5 + 0.03, float(w[2]) + 0.05)
	var vines := CragFlora.grow(guide, rng_seed, 0.62)
	if vines != null:
		vines.reparent(root, true)
	root.remove_child(guide)
	guide.free()


func box_col(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = center
	cs.rotation_degrees.y = yaw
	collision_root.add_child(cs)


func cyl_col(foot: Vector3, radius: float, height: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	cs.shape = c
	cs.position = foot + Vector3(0.0, height * 0.5, 0.0)
	collision_root.add_child(cs)


# ---------------------------------------------------------------- 每帧：昼夜、待机、遮挡淡出

## 分块挂在整张图下面，再往上才是 main
static func host_of(part: Node) -> Node:
	var p := part.get_parent()
	return p.get_parent() if p is MountainRegion else p


func _ready() -> void:
	_fader = OccluderFader.new()
	_fader.name = "OccluderFader"
	add_child(_fader)
	visibility_changed.connect(_fader.sync_shadow_visibility)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var atmo: Variant = host_of(self).get("atmosphere_system")
	if atmo is AtmosphereSystem:
		set_dusk((atmo as AtmosphereSystem).is_dusk)
	var sword_col := sword_frame(_time)
	for i in range(idle_mats.size()):
		var col := sword_col if _idle_sword[i] else 0 # 舞剑的弟子齐着走
		idle_mats[i].set_shader_parameter("frame_coords", Vector2(float(col), float(_idle_rows[i])))
	var cam := get_viewport().get_camera_3d()
	if cam == null or player == null:
		return
	sync_camera_occlusion(cam.global_position, player.position, false)
	_fader.advance(delta)


## 这个节点的淡出归不归自己管；下面挂了分块的整张图要把分块里的让出去
func owns(_n: Node) -> bool:
	return true


func sync_camera_occlusion(cam_pos: Vector3, hero_pos: Vector3, immediate: bool = true) -> Array[String]:
	if _entries.is_empty():
		for pattern: String in _occluder_patterns:
			for n in find_children(pattern, "Node3D", true, false):
				if not owns(n):
					continue
				var e := OccluderFader.build_entry(n.name, n as Node3D)
				if not e.is_empty():
					_fader.register(n.name, n as Node3D)
					_entries.append(e)
	var blocked: Dictionary = {}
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


func get_occluder_fader() -> OccluderFader:
	return _fader
