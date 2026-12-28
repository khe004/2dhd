class_name RoofMap
extends RefCounted

## 屋檐图（看板 #124）：从上往下看，每一格最高的屋顶有多高。比它低的地方淋不到雪、雨和落叶。
## 直接扫场景里的瓦顶、茅草顶和布棚，新盖的房子不用另外登记。着色器那边是 shaders/roof_map.gdshaderinc。

const CELL := 0.125
const FINE := 0.08 # 部件自己的格子要比 CELL 细，转了角度也不漏
const ROOF_NAMES := ["roof_tile", "thatch", "awning"]
const OPEN := -1000.0
const MARGIN := 0.45 # 离屋面这么近的算屋面自己，瓦垄照样积雪；和 gdshaderinc 里的一致

static var _points: Dictionary = {} # Mesh -> PackedVector3Array，部件上屋面的点，同一部件只算一次

var rect := Rect2()
var w := 0
var h := 0
var data := PackedFloat32Array()
var texture: ImageTexture = null


static func is_roof(m: Material) -> bool:
	return m != null and ROOF_NAMES.any(func(n: String) -> bool: return m.resource_name.to_lower().contains(n))


static func scan(roots: Array) -> RoofMap:
	var found: Array = [] # [MeshInstance3D, 点]
	for root: Node in roots:
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var pts := _roof_points(mi)
			if not pts.is_empty():
				found.append([mi, pts])
	var map := RoofMap.new()
	if found.is_empty():
		return map
	var world: Array[PackedVector3Array] = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for f: Array in found:
		var pts: PackedVector3Array = (f[0] as MeshInstance3D).global_transform * (f[1] as PackedVector3Array)
		world.append(pts)
		for p in pts:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	lo = (lo / CELL).floor() * CELL
	map.w = int((hi.x - lo.x) / CELL) + 1
	map.h = int((hi.y - lo.y) / CELL) + 1
	map.rect = Rect2(lo, Vector2(map.w, map.h) * CELL)
	map.data.resize(map.w * map.h)
	map.data.fill(OPEN)
	for pts in world:
		for p in pts:
			var i := int((p.z - lo.y) / CELL) * map.w + int((p.x - lo.x) / CELL)
			if p.y > map.data[i]:
				map.data[i] = p.y
	map.texture = ImageTexture.create_from_image(Image.create_from_data(map.w, map.h, false, Image.FORMAT_RF, map.data.to_byte_array()))
	return map


## 这一点头上有没有屋顶
func covers(p: Vector3) -> bool:
	if w == 0 or not rect.has_point(Vector2(p.x, p.z)):
		return false
	return p.y + MARGIN < data[int((p.z - rect.position.y) / CELL) * w + int((p.x - rect.position.x) / CELL)]


static func _roof_points(mi: MeshInstance3D) -> PackedVector3Array:
	if mi.mesh == null:
		return PackedVector3Array()
	if _points.has(mi.mesh):
		return _points[mi.mesh]
	var tops: Dictionary = {} # Vector2i -> 最高的 y
	for s in range(mi.mesh.get_surface_count()):
		if not is_roof(mi.get_active_material(s)):
			continue
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in range(0, idx.size() - 2, 3):
			_stamp(tops, v[idx[t]], v[idx[t + 1]], v[idx[t + 2]])
	var out := PackedVector3Array()
	for c: Vector2i in tops:
		out.append(Vector3((c.x + 0.5) * FINE, tops[c], (c.y + 0.5) * FINE))
	_points[mi.mesh] = out
	return out


static func _stamp(tops: Dictionary, a: Vector3, b: Vector3, c: Vector3) -> void:
	var x0 := floori(minf(a.x, minf(b.x, c.x)) / FINE)
	var x1 := floori(maxf(a.x, maxf(b.x, c.x)) / FINE)
	var z0 := floori(minf(a.z, minf(b.z, c.z)) / FINE)
	var z1 := floori(maxf(a.z, maxf(b.z, c.z)) / FINE)
	var top := maxf(a.y, maxf(b.y, c.y))
	var det := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	var small := (x1 - x0) <= 1 and (z1 - z0) <= 1
	if not small and absf(det) < 0.000001:
		return # 竖着的长条，从上面看没有面积
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			var y := top
			if not small:
				var px := (x + 0.5) * FINE - c.x
				var pz := (z + 0.5) * FINE - c.z
				var u := ((b.z - c.z) * px + (c.x - b.x) * pz) / det
				var k := ((c.z - a.z) * px + (a.x - c.x) * pz) / det
				if u < -0.02 or k < -0.02 or u + k > 1.02:
					continue
				y = u * a.y + k * b.y + (1.0 - u - k) * c.y
			var key := Vector2i(x, z)
			if y > float(tops.get(key, OPEN)):
				tops[key] = y
