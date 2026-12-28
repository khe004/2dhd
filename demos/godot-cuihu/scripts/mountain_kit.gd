class_name MountainKit
extends RefCounted

## 山地通用件（看板 #51）：石阶、石栏、挡土墙、崖壁，按坐标拼接，任意宽度和高度都能用。
## 用法：
##   var kit := MountainKit.new(parent, static_body)      # static_body 可为 null（只要画面不要碰撞）
##   kit.stairs(-2.6, 2.6, -1.2, 0.0, -6.5, 1.8, true)    # 左右 x、下端 z 和 y、上端 z 和 y、两侧要不要石栏
##   kit.rail(Vector3(3, 1.8, -6.7), Vector3(8, 1.8, -6.7))
##   kit.wall(-13, 13, -6.5, 0.0, 1.8)                    # 朝南的挡土墙，带压顶石
##   kit.cliff("WK_Cliff_A", Vector3(-9, 0, -12), 30.0)
##   kit.commit()                                         # 最后调用一次，合批生成
##   mats.append_array(kit.world_materials())             # 必须登记成区域材质，换季、落雪才跟得上
## 走路高度用 stairs_height()，和画面同一套数，脚不会悬空或陷进去。

const GLB := "wd_kit.glb"
const RISE := 0.15 # 每级高度的目标值，实际按总高取整
const STEP_LEN := 1.2
const COPE_LEN := 0.8
const RAIL_PITCH := 1.74
const CHEEK_W := 0.46
const COPE_H := 0.16 # 压顶石原点在底面
const PAVED_META := "paved_cells" # 挂在 parent 上：每块铺地 [Rect2, 顶面高度]，门禁用；灰浆层不算，免得盖住缺砖
const RAIL_H := 1.0

var parent: Node3D
var body: StaticBody3D
var wall_mat: ShaderMaterial
var batches: Dictionary = {}
var _rng := RandomNumberGenerator.new()

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {} # 名字 -> 材质，全局共用一份；不进 GlbLoader 的全局表，由各区域自己登记


func _init(p_parent: Node3D, p_body: StaticBody3D = null, rng_seed: int = 7) -> void:
	parent = p_parent
	body = p_body
	_rng.seed = rng_seed
	wall_mat = world_material("wd2_wall_brick", 3, Color.WHITE)


## 合批用的网格：从 GLB 取出，材质换成会换季的场景材质
static func part_mesh(part: String) -> ArrayMesh:
	if _meshes.has(part):
		return _meshes[part]
	var holder := Node3D.new()
	var node := GlbLoader.instantiate_kit_part(GLB, part, holder, Vector3.ZERO)
	var mi := node as MeshInstance3D
	var out: ArrayMesh = null
	if mi != null and mi.mesh is ArrayMesh:
		out = mi.mesh.duplicate() as ArrayMesh
		for s in range(out.get_surface_count()):
			out.surface_set_material(s, _own(mi.get_active_material(s)))
	holder.free()
	if out == null:
		push_error("MountainKit: 取不到 " + part)
		return null
	_meshes[part] = out
	return out


## 通用件自己的一份材质：GLB 全局材质带着翠湖茶楼的防雪范围，用在山上会缺一块雪
static func _own(src: Material, shared: bool = false) -> Material:
	if not src is ShaderMaterial:
		return src
	var key := src.resource_name
	if not _mats.has(key):
		var m := src.duplicate() as ShaderMaterial
		m.set_shader_parameter("shelter_min", Vector3(999.0, 999.0, 999.0))
		m.set_shader_parameter("shelter_max", Vector3(999.0, 999.0, 999.0))
		_mats[key] = m
	if not shared:
		GlbLoader.get_world_materials().erase(src) # 原件没人用了，别留在全局表里每帧更新
	return _mats[key]


## 别的 GLB 部件（牌坊、大殿、石灯）也换成自己的材质，之后随 world_materials() 一起登记。
## 别处（战斗棋盘）也在用的 GLB 传 shared = true，原件留在全局表里，不然那边不换季
static func own_part(node: Node, shared: bool = false) -> void:
	var list := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		list.append(node)
	for mi: MeshInstance3D in list:
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(s, _own(mi.get_active_material(s), shared))


## 用到的全部材质。要等石阶、崖壁、own_part 都摆完再取，漏掉的不会换季积雪；交给 AtmosphereSystem.register_region_materials
func world_materials() -> Array[ShaderMaterial]:
	return all_materials()


static func all_materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	out.assign(_mats.values())
	return out


static func world_material(prefix: String, role: int, tint: Color) -> ShaderMaterial:
	var key := "wk_tri_%s_%d_%s" % [prefix, role, tint.to_html()]
	if _mats.has(key):
		return _mats[key]
	var std := StandardMaterial3D.new()
	std.resource_name = key
	std.albedo_color = tint
	std.albedo_texture = TextureLoader.load_tex(prefix + "_albedo.png")
	std.normal_enabled = true
	std.normal_texture = TextureLoader.load_tex(prefix + "_normal.png")
	std.normal_scale = 0.85
	std.roughness = 0.9
	std.uv1_triplanar = true
	std.uv1_scale = TextureLoader.pixel_uv_scale_for(prefix)
	var up := GlbLoader.upgrade_standard_to_world_season(std, role)
	GlbLoader.get_world_materials().erase(up)
	return _own(up) as ShaderMaterial


static func step_count(y_bottom: float, y_top: float) -> int:
	return maxi(1, int(round((y_top - y_bottom) / RISE)))


## 石阶上某个 z 的走路高度（连续斜坡，压在踏面上）
static func stairs_height(z: float, z_bottom: float, y_bottom: float, z_top: float, y_top: float) -> float:
	var n := step_count(y_bottom, y_top)
	var tread := (z_bottom - z_top) / float(n)
	# 第一级踏面中点对应第一级高度，最后一级踏面就是台面
	return clampf(y_bottom + ((z_bottom - z) / tread + 0.5) * (y_top - y_bottom) / float(n), y_bottom, y_top)


func _put(part: String, xf: Transform3D) -> void:
	if not batches.has(part):
		batches[part] = [] as Array[Transform3D]
	(batches[part] as Array).append(xf)


## 向北上升的石阶。返回级数
func stairs(x0: float, x1: float, z_bottom: float, y_bottom: float, z_top: float, y_top: float, with_rail: bool = false, cheeks: bool = true) -> int:
	var n := step_count(y_bottom, y_top)
	var rise := (y_top - y_bottom) / float(n)
	var tread := (z_bottom - z_top) / float(n)
	if tread <= 0.0:
		push_error("MountainKit: 石阶只能向北上升，z_bottom 要比 z_top 大")
	if tread > 0.49:
		push_error("MountainKit: 踏面 %.2f m 太深，石块会露缝；把石阶缩短或加高" % tread)
	var count := maxi(1, int(round((x1 - x0) / STEP_LEN)))
	var last := ""
	for i in range(n):
		# 每行石块宽窄错开，竖缝不会对成一条线
		var widths: Array[float] = []
		var sum := 0.0
		for k in range(count):
			widths.append(_rng.randf_range(0.86, 1.14))
			sum += widths[k]
		var x := x0
		for k in range(count):
			var w := widths[k] / sum * (x1 - x0)
			var pick: String = "WK_Step_" + "ABCD"[_rng.randi_range(0, 3)]
			if pick == last:
				pick = "WK_Step_B" if last != "WK_Step_B" else "WK_Step_C"
			last = pick
			var xf := Transform3D(Basis.from_scale(Vector3(w / STEP_LEN, rise / 0.15, 1.0)), Vector3(x + w * 0.5, y_bottom + float(i) * rise, z_bottom - float(i) * tread))
			if _rng.randf() < 0.5: # 转 180° 换个样子，保持面朝外
				xf = xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -0.5))
			_put(pick, xf)
			x += w
	_wedge(x0, x1, z_bottom - tread, y_bottom, z_top, y_top - rise, -0.02)
	if cheeks:
		for side: float in [-1.0, 1.0]:
			var xi := x0 if side < 0.0 else x1
			var xo := xi + side * CHEEK_W
			_wedge(minf(xi, xo), maxf(xi, xo), z_bottom + 0.25, y_bottom, z_top, y_top, 0.0)
			var a := Vector3((xi + xo) * 0.5, y_bottom + 0.02, z_bottom + 0.25)
			var b := Vector3((xi + xo) * 0.5, y_top + 0.02, z_top)
			_copes(a, b)
			if with_rail:
				rail(a + Vector3(0.0, 0.14, -0.15), b + Vector3(0.0, 0.14, 0.0))
			if body != null:
				_box_col(Vector3(a.x, (a.y + b.y) * 0.5 + 0.6, (a.z + b.z) * 0.5), Vector3(CHEEK_W, absf(b.y - a.y) + 1.2, absf(a.z - b.z)), 0.0)
	return n


## 铺地：顶面在 y。parts 是同一尺寸 cell 的几种石板；skip(中心点) 返回 true 的格子不铺，露出草土
func pave(x0: float, x1: float, z0: float, z1: float, y: float, parts: Array, cell: Vector2 = Vector2.ONE, skip: Callable = Callable()) -> int:
	var nz := maxi(1, int(round((z1 - z0) / cell.y)))
	var nx := maxi(1, int(round((x1 - x0) / cell.x)))
	var step := Vector2((x1 - x0) / float(nx), (z1 - z0) / float(nz))
	var laid := 0
	for iz in range(nz):
		var shift := 0.5 if iz % 2 == 1 else 0.0 # 隔行错缝
		for ix in range(nx + (1 if shift > 0.0 else 0)):
			var a := maxf(x0, x0 + (float(ix) - shift) * step.x)
			var b := minf(x1, x0 + (float(ix) + 1.0 - shift) * step.x)
			var c := Vector2((a + b) * 0.5, z0 + (float(iz) + 0.5) * step.y)
			if skip.is_valid() and skip.call(c):
				continue
			var flip := PI if _rng.randf() < 0.5 else 0.0
			var basis := Basis(Vector3.UP, flip) * Basis.from_scale(Vector3((b - a) / cell.x, 1.0, step.y / cell.y))
			_put(parts[_rng.randi_range(0, parts.size() - 1)], Transform3D(basis, Vector3(c.x, y + _rng.randf_range(-0.012, 0.0), c.y)))
			mark_paved(Rect2(a, c.y - step.y * 0.5, b - a, step.y), y)
			laid += 1
	return laid


## 铺青灰方砖：0.56 米一块，和贴图的砖缝对齐，拼成一整块网格；skip 让它缺角。用在大殿台面和后院
func pave_brick(x0: float, x1: float, z0: float, z1: float, y: float, skip: Callable = Callable()) -> int:
	const CELL := 0.56
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var laid := 0
	for iz in range(int(floorf(z0 / CELL)), int(ceilf(z1 / CELL))):
		for ix in range(int(floorf(x0 / CELL)), int(ceilf(x1 / CELL))):
			var a := Vector2(maxf(x0, ix * CELL), maxf(z0, iz * CELL))
			var b := Vector2(minf(x1, (ix + 1) * CELL), minf(z1, (iz + 1) * CELL))
			var c := (a + b) * 0.5
			if b.x - a.x < 0.02 or b.y - a.y < 0.02 or (skip.is_valid() and skip.call(c)):
				continue
			var brick := BoxMesh.new()
			brick.size = Vector3(b.x - a.x, 0.08, b.y - a.y)
			st.append_from(brick, 0, Transform3D(Basis.IDENTITY, Vector3(c.x, y - 0.04, c.y)))
			mark_paved(Rect2(a, b - a), y)
			laid += 1
	var mi := MeshInstance3D.new()
	mi.name = "Kit_Brick_%d" % parent.get_child_count()
	mi.mesh = st.commit()
	mi.material_override = world_material("wd2_paving", 3, Color.WHITE)
	parent.add_child(mi)
	return laid


## 石板底下的灰浆层，比石板顶面低 3 厘米：板缝里看到的是灰缝，不是土
func bedding(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0, z1 - z0)
	var mi := MeshInstance3D.new()
	mi.name = "Kit_Bedding_%d" % parent.get_child_count()
	mi.mesh = pm
	mi.material_override = world_material("wd2_paving", 3, Color(0.62, 0.62, 0.58))
	mi.position = Vector3((x0 + x1) * 0.5, y - 0.03, (z0 + z1) * 0.5)
	parent.add_child(mi)


## 登记一块铺地；不经 pave 铺的（例如太极图圆盘）自己来登记
func mark_paved(r: Rect2, y: float) -> void:
	if not parent.has_meta(PAVED_META):
		parent.set_meta(PAVED_META, [])
	(parent.get_meta(PAVED_META) as Array).append([r, y])


## 铺地干不干净：weeds 是根扎在石板上的草木（贴着外沿不到 0.1 米的不算），holes 是被石板围死的缺口（外沿和石阶口敞着，灌水法看不出来，靠截图）
static func paving_audit(region: Node) -> Dictionary:
	const STEP := 0.1
	var count := 0
	var levels := {} # 高度档 -> {"grid": {小格: true}, "lo", "hi"}
	for n in region.find_children("*", "Node3D", true, false):
		if not n.has_meta(PAVED_META):
			continue
		var at := (n as Node3D).global_position
		for c: Array in n.get_meta(PAVED_META):
			count += 1
			var r := Rect2((c[0] as Rect2).position + Vector2(at.x, at.z), (c[0] as Rect2).size)
			var y := float(c[1]) + at.y
			var lv: Dictionary = levels.get_or_add(roundi(y * 2.0), {"grid": {}, "lo": y, "hi": y})
			lv["lo"] = minf(lv["lo"], y)
			lv["hi"] = maxf(lv["hi"], y)
			# 小格中心落在石板里就算铺了；四边放宽 2 厘米，拼接误差不算缝
			r = r.grow(0.02)
			for ix in range(ceili(r.position.x / STEP - 0.5), floori(r.end.x / STEP - 0.5) + 1):
				for iz in range(ceili(r.position.y / STEP - 0.5), floori(r.end.y / STEP - 0.5) + 1):
					lv["grid"][Vector2i(ix, iz)] = true
	var weeds: Array[String] = []
	for n in region.find_children("*", "MultiMeshInstance3D", true, false):
		if String(n.name).begins_with("CragFlora"):
			continue # 崖石自己身上的草不算
		for key: String in [CragFlora.ROOTS_META, GroundBlend.ROOTS_META, PlantBeds.ROOTS_META]:
			if not n.has_meta(key):
				continue
			for root: Vector3 in n.get_meta(key):
				var p := (n as Node3D).to_global(root)
				var k := Vector2i(floori(p.x / STEP), floori(p.z / STEP))
				for lv: Dictionary in levels.values():
					var grid: Dictionary = lv["grid"]
					if p.y < float(lv["lo"]) - 0.35 or p.y > float(lv["hi"]) + 0.25 or not (grid.has(k) and grid.has(k + Vector2i.LEFT) and grid.has(k + Vector2i.RIGHT) and grid.has(k + Vector2i.UP) and grid.has(k + Vector2i.DOWN)):
						continue
					weeds.append("%s %s" % [n.name, p.snapped(Vector3.ONE * 0.01)])
	var holes: Array[Vector2] = []
	for lv: Dictionary in levels.values():
		var grid: Dictionary = lv["grid"]
		if grid.is_empty():
			continue
		var box := Rect2i(grid.keys()[0], Vector2i.ZERO)
		for k: Vector2i in grid:
			box = box.expand(k)
		box = box.grow(1)
		# 从外面灌水，灌不到又没铺的就是缺口
		var wet := {box.position: true}
		var queue: Array[Vector2i] = [box.position]
		while not queue.is_empty():
			var k: Vector2i = queue.pop_back()
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var q := k + d
				if q.x >= box.position.x and q.y >= box.position.y and q.x <= box.end.x and q.y <= box.end.y and not grid.has(q) and not wet.has(q):
					wet[q] = true
					queue.append(q)
		for ix in range(box.position.x, box.end.x + 1):
			for iz in range(box.position.y, box.end.y + 1):
				if not grid.has(Vector2i(ix, iz)) and not wet.has(Vector2i(ix, iz)):
					holes.append(Vector2(ix, iz) * STEP)
	return {"cells": count, "weeds": weeds, "holes": holes}


## 铺地的收边石：沿折线走一圈，顶面和石板齐平（略高一点，压住石板的切口）
func edging(points: Array[Vector2], y: float) -> void:
	for i in range(points.size() - 1):
		mark_paved(Rect2(points[i], Vector2.ZERO).expand(points[i + 1]).grow(0.25), y)
		_copes(Vector3(points[i].x, y - COPE_H + 0.02, points[i].y), Vector3(points[i + 1].x, y - COPE_H + 0.02, points[i + 1].y))


## 单独一道压顶石（池沿、矮墙顶），底面在 a、b 的高度
func cope_line(a: Vector3, b: Vector3) -> void:
	_copes(a, b)


## 沿 a 到 b 铺压顶石，可以带坡
func _copes(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var n := maxi(1, int(round(d.length() / COPE_LEN)))
	var x_axis := d.normalized()
	var z_axis := x_axis.cross(Vector3.UP).normalized()
	var y_axis := z_axis.cross(x_axis)
	var basis := Basis(x_axis * (d.length() / (float(n) * COPE_LEN)), y_axis, z_axis)
	for i in range(n):
		_put("WK_Cope_A" if i % 2 == 0 else "WK_Cope_B", Transform3D(basis, a + d * ((float(i) + 0.5) / float(n))))


## 石栏：a 到 b，两端都有望柱；a、b 高度不同时栏板跟着斜
func rail(a: Vector3, b: Vector3) -> void:
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	var n := maxi(1, int(ceil(flat / RAIL_PITCH - 0.01))) # 柱距只许缩、不许拉长，否则栏板够不到柱子
	var d := (b - a) / float(n)
	var side := Vector3(d.x, 0.0, d.z).normalized().cross(Vector3.UP)
	for i in range(n + 1):
		_put("WK_Post", Transform3D(Basis.IDENTITY, a + d * float(i)))
	# 栏板长 1.51，柱宽 0.23：按柱距缩放，斜坡上只切变、不旋转，柱子和撑子保持竖直
	for i in range(n):
		_put("WK_Panel", Transform3D(Basis(d / RAIL_PITCH, Vector3.UP, side), a + d * (float(i) + 0.5)))
	if body != null:
		var mid := (a + b) * 0.5
		_box_col(mid + Vector3(0.0, 0.6, 0.0), Vector3(flat + 0.24, absf(b.y - a.y) + 1.2, 0.26), rad_to_deg(atan2(-(b.z - a.z), b.x - a.x)))


## 朝南的挡土墙：x0 到 x1，墙面在 z，从 y0 到 y1，顶上一排压顶石
## 墙面比 z 往外探一点：土坡的立面常常正好也在 z 上，两个面叠在一处会闪（看板 #117）
const WALL_PROUD := 0.02


func wall(x0: float, x1: float, z: float, y0: float, y1: float, depth: float = 0.6) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "KitWall"
	var bm := BoxMesh.new()
	bm.size = Vector3(x1 - x0, y1 - y0 - 0.02, depth)
	mi.mesh = bm
	mi.material_override = wall_mat
	mi.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.01, z - depth * 0.5 + WALL_PROUD)
	parent.add_child(mi)
	_copes(Vector3(x0, y1 - 0.12, z - 0.17), Vector3(x1, y1 - 0.12, z - 0.17))
	if body != null:
		_box_col(mi.position - Vector3(0.0, 0.0, WALL_PROUD), Vector3(x1 - x0, y1 - y0, depth), 0.0)


## 崖壁和大石头是单个节点，方便登记遮挡淡出
func cliff(part: String, pos: Vector3, yaw_deg: float = 0.0, scl: Vector3 = Vector3.ONE) -> Node3D:
	var node := GlbLoader.instantiate_kit_part(GLB, part, parent, pos, Vector3(0.0, yaw_deg, 0.0), scl, "Kit_" + part)
	var mi := node as MeshInstance3D
	if mi != null:
		for s in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(s, _own(mi.get_active_material(s)))
	return node


## 楔形实体：石阶和垂带下面的填充
func _wedge(x0: float, x1: float, z_bottom: float, y_bottom: float, z_top: float, y_top: float, drop: float) -> void:
	var y_low := y_bottom - 0.3
	var a := Vector3(x0, y_low, z_bottom)
	var b := Vector3(x1, y_low, z_bottom)
	var a2 := Vector3(x0, y_bottom + drop, z_bottom)
	var b2 := Vector3(x1, y_bottom + drop, z_bottom)
	var c := Vector3(x0, y_top + drop, z_top)
	var e := Vector3(x1, y_top + drop, z_top)
	var c0 := Vector3(x0, y_low, z_top)
	var e0 := Vector3(x1, y_low, z_top)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad: Array in [[a2, c, e, b2], [a, a2, b2, b], [c0, c, a2, a], [b, b2, e, e0], [e0, e, c, c0]]:
		var nrm: Vector3 = ((quad[1] as Vector3) - (quad[0] as Vector3)).cross((quad[2] as Vector3) - (quad[0] as Vector3)).normalized()
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(-nrm)
			st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
			st.add_vertex(quad[idx])
	var mi := MeshInstance3D.new()
	mi.name = "KitWedge"
	mi.mesh = st.commit()
	mi.material_override = wall_mat
	parent.add_child(mi)


func _box_col(center: Vector3, size: Vector3, yaw_deg: float) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	cs.rotation_degrees.y = yaw_deg
	body.add_child(cs)


func commit() -> void:
	for part: String in batches:
		var mesh := part_mesh(part)
		if mesh == null:
			continue
		var xfs: Array = batches[part]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i in range(xfs.size()):
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Kit_" + part
		mmi.multimesh = mm
		parent.add_child(mmi)
	batches.clear()
