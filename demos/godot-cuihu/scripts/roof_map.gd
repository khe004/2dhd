class_name RoofMap
extends RefCounted

## 屋檐图（看板 #124）：从上往下看，每一格最高的屋顶有多高。比它低的地方淋不到雪、雨和落叶。
## 直接扫场景里的瓦顶、茅草顶和布棚，新盖的房子不用另外登记。着色器那边是 shaders/roof_map.gdshaderinc。

const CELL := 0.125
const FINE := 0.08 # 部件自己的格子要比 CELL 细，转了角度也不漏
const ROOF_NAMES := ["roof_tile", "thatch", "awning"]
## 翠湖几处布棚、马棚、凉棚的顶和船篷用的是普通木板、布料，桥面、麻袋、渔网也是：离地够高的那些面才算屋顶
const ROOF_ABOVE := {"cv_board_wood": 1.5, "cv_cloth": 1.5, "cv_mat_wood": 0.6, "wg_thatch": 1.7}
const OPEN := -1000.0
const MARGIN := 0.45 # 离屋面这么近的算屋面自己，瓦垄照样积雪；和 gdshaderinc 里的一致

static var _points: Dictionary = {} # "网格路径|哪几个面是屋顶" -> PackedVector3Array，同一部件只算一次；临时拼的网格不记，免得一直占着内存

var rect := Rect2()
var w := 0
var h := 0
var data := PackedFloat32Array()
var texture: ImageTexture = null


static func is_roof(m: Material) -> bool:
	return m != null and (ROOF_ABOVE.has(m.resource_name.to_lower()) or ROOF_NAMES.any(func(n: String) -> bool: return m.resource_name.to_lower().contains(n)))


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
			var i := map._cell(p)
			if p.y > map.data[i]:
				map.data[i] = p.y
	map.texture = ImageTexture.create_from_image(Image.create_from_data(map.w, map.h, false, Image.FORMAT_RF, map.data.to_byte_array()))
	return map


## 这一点头上有没有屋顶
func covers(p: Vector3) -> bool:
	if w == 0 or not rect.has_point(Vector2(p.x, p.z)):
		return false
	return p.y + MARGIN < data[_cell(p)]


func _cell(p: Vector3) -> int:
	return clampi(int((p.z - rect.position.y) / CELL), 0, h - 1) * w + clampi(int((p.x - rect.position.x) / CELL), 0, w - 1)


static func _roof_points(mi: MeshInstance3D) -> PackedVector3Array:
	if mi.mesh == null:
		return PackedVector3Array()
	var roofs: Array = range(mi.mesh.get_surface_count()).filter(func(s: int) -> bool: return is_roof(mi.get_active_material(s)))
	if roofs.is_empty():
		return PackedVector3Array()
	var key := "%s|%s" % [mi.mesh.resource_path, roofs]
	if _points.has(key):
		return _points[key]
	var tops: Dictionary = {} # Vector2i -> 最高的 y
	for s: int in roofs:
		var above := float(ROOF_ABOVE.get(mi.get_active_material(s).resource_name.to_lower(), OPEN))
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in range(0, idx.size() - 2, 3):
			if minf(v[idx[t]].y, minf(v[idx[t + 1]].y, v[idx[t + 2]].y)) >= above:
				_stamp(tops, v[idx[t]], v[idx[t + 1]], v[idx[t + 2]])
	var out := PackedVector3Array()
	for c: Vector2i in tops:
		out.append(Vector3((c.x + 0.5) * FINE, tops[c], (c.y + 0.5) * FINE))
	if mi.mesh.resource_path != "":
		_points[key] = out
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
