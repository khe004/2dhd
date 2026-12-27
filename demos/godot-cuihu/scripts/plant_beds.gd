class_name PlantBeds
extends RefCounted

## 成簇的灌木、野花、蕨和高草（看板 #52）。植物来自共用植物库，按种类合批，几百株也只有十来次绘制。
## 用法：
##   var beds := PlantBeds.new(rng_seed, height_callable)       # height(世界 XZ) -> 地面高度，返回 NAN 表示这里不种
##   beds.fill(Rect2(...), 40, PlantBeds.SHADE)                  # 一块长条或方块里成簇地种
##   beds.along(points, half_width, 60, PlantBeds.MEADOW)        # 沿一条线两侧种（路边、墙根、台阶边）
##   beds.commit(parent, body)                                   # body 可为 null；灌木会加小碰撞
## 种类越靠前越常见。间距按植物大小算，不会叠成一团。

const SHADE := ["fol_fern_broad", "fol_fern_small", "fol_fern_small", "fol_bush_sprawl", "fol_tallgrass_clump", "fol_wildflower_white"]
const MEADOW := ["fol_tallgrass_clump", "fol_wildflower_gold", "fol_wildflower_gold", "fol_wildflower_white", "fol_fern_small", "fol_tallgrass_clump"]
const SHRUB := ["fol_bush_round", "fol_bush_sprawl", "fol_bush_berry", "fol_wildflower_gold", "fol_fern_broad", "fol_tallgrass_clump", "fol_wildflower_white"]
const RADIUS := {"fol_bush_round": 0.50, "fol_bush_sprawl": 0.55, "fol_bush_berry": 0.50, "fol_fern_broad": 0.46, "fol_fern_small": 0.28, "fol_tallgrass_clump": 0.30, "fol_wildflower_gold": 0.24, "fol_wildflower_white": 0.24}
const ROOTS_META := "plant_roots"

var height: Callable
var placed: Array[Dictionary] = [] # {"id", "p": Vector2, "r"}
var batches: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init(rng_seed: int, p_height: Callable) -> void:
	_rng.seed = rng_seed
	height = p_height


func try_plant(id: String, p: Vector2) -> bool:
	var r: float = RADIUS[id]
	for q in placed:
		if (q["p"] as Vector2).distance_squared_to(p) < pow((r + float(q["r"])) * 0.80, 2.0):
			return false
	# 坡上取四周最低的一点，下坡一侧的根也埋得住
	var y: float = height.call(p)
	for o: Vector2 in [Vector2(r, 0.0), Vector2(-r, 0.0), Vector2(0.0, r), Vector2(0.0, -r)]:
		var yo: float = height.call(p + o * 0.5)
		if is_nan(yo) or is_nan(y):
			return false
		y = minf(y, yo)
	var k := _rng.randf_range(0.85, 1.15)
	placed.append({"id": id, "p": p, "r": r})
	if not batches.has(id):
		batches[id] = [] as Array[Transform3D]
	(batches[id] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(k, k, k)), Vector3(p.x, y - 0.02, p.y)))
	return true


## 直接摆一株，不查间距：成片的树也用它合批
func put(id: String, at: Vector3, yaw: float, scl: float) -> void:
	if not batches.has(id):
		batches[id] = [] as Array[Transform3D]
	(batches[id] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(scl, scl, scl)), at))


## 一簇：先定中心，再围着中心种几株，簇和簇之间留空
func _clump(c: Vector2, kinds: Array, spread: Vector2) -> int:
	var n := 0
	var lead: String = kinds[_rng.randi_range(0, mini(2, kinds.size() - 1))]
	for i in range(_rng.randi_range(3, 7)):
		var id: String = lead if i == 0 else kinds[_rng.randi_range(0, kinds.size() - 1)]
		if try_plant(id, c + Vector2(_rng.randfn(0.0, spread.x), _rng.randfn(0.0, spread.y))):
			n += 1
	return n


func fill(rect: Rect2, count: int, kinds: Array) -> int:
	var n := 0
	for _i in range(count * 3):
		if n >= count:
			break
		n += _clump(Vector2(_rng.randf_range(rect.position.x, rect.end.x), _rng.randf_range(rect.position.y, rect.end.y)), kinds, Vector2(minf(0.8, rect.size.x * 0.4), minf(0.6, rect.size.y * 0.4)))
	return n


func along(points: Array, half_width: float, count: int, kinds: Array) -> int:
	var total := 0.0
	for i in range(1, points.size()):
		total += (points[i] as Vector2).distance_to(points[i - 1])
	var n := 0
	for _i in range(count * 3):
		if n >= count:
			break
		var at := _rng.randf() * total
		for i in range(1, points.size()):
			var a: Vector2 = points[i - 1]
			var b: Vector2 = points[i]
			var l := a.distance_to(b)
			if at <= l:
				var side := (b - a).orthogonal().normalized() * half_width * (1.0 if _rng.randf() < 0.5 else -1.0)
				n += _clump(a.lerp(b, at / l) + side, kinds, Vector2(0.55, 0.45))
				break
			at -= l
	return n


func commit(parent: Node3D, body: StaticBody3D = null) -> void:
	for id: String in batches:
		var holder := Node3D.new()
		var src := GlbLoader.instantiate_glb(id + ".glb", holder, Vector3.ZERO)["node"] as Node3D
		var xfs: Array = batches[id]
		var roots := PackedVector3Array()
		for xf: Transform3D in xfs:
			roots.append(xf.origin)
		for m in src.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var local := mi.transform
			var up := mi.get_parent()
			while up != holder and up is Node3D:
				local = (up as Node3D).transform * local
				up = up.get_parent()
			var mesh := mi.mesh.duplicate() as Mesh
			for s in range(mesh.get_surface_count()):
				mesh.surface_set_material(s, mi.get_active_material(s))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = xfs.size()
			for i in range(xfs.size()):
				mm.set_instance_transform(i, (xfs[i] as Transform3D) * local)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Bed_%s_%s" % [id, mi.name]
			mmi.multimesh = mm
			mmi.layers = mi.layers
			mmi.set_meta(ROOTS_META, roots)
			parent.add_child(mmi)
		holder.free()
		if body != null and id.begins_with("fol_bush"):
			for xf: Transform3D in xfs:
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.30
				cyl.height = 1.0
				cs.shape = cyl
				cs.position = xf.origin + Vector3(0.0, 0.5, 0.0)
				body.add_child(cs)
