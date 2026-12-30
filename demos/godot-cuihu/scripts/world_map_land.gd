class_name WorldMapLand
extends RefCounted

## 江湖大地图的地形和道路（看板 #67）。布局写在 data/world_map.json，由 assets_build/67_world_map/bake_world_map.py
## 烘成 data/world_map_land.bin（每米一个格点）和 data/world_map_roads.json（平滑过的路）。这里只负责读和查，不算地形。

const CONFIG_PATH := "res://data/world_map.json"
const LAND_PATH := "res://data/world_map_land.bin"
const ROADS_PATH := "res://data/world_map_roads.json"
const STRIDE := 7
const BLOCKED := -999.0
const STEP_OUT := 0.45 # 离能走的地方差这么多米还算能站，免得贴着格子边走一顿一顿

static var config: Dictionary = {}
static var roads: Dictionary = {} # id -> PackedVector2Array，一米一个点
static var _bytes := PackedByteArray()
static var _w := 0
static var _net: AStar2D = null # 开放的路连成的网，头一次问路时搭
static var _h := 0


static func ready() -> bool:
	if not _bytes.is_empty():
		return true
	config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	_w = int(config["size"][0]) + 1
	_h = int(config["size"][1]) + 1
	_bytes = FileAccess.get_file_as_bytes(LAND_PATH).decompress(_w * _h * STRIDE, FileAccess.COMPRESSION_DEFLATE)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROADS_PATH))
	for id: String in raw:
		var line := PackedVector2Array()
		for p: Array in raw[id]:
			line.append(Vector2(p[0], p[1]))
		roads[id] = line
	if _bytes.size() != _w * _h * STRIDE:
		push_error("WorldMapLand: 地形数据大小不对，重跑 bake_world_map.py")
		return false
	return true


static func built() -> Rect2:
	var b: Array = config["built"]
	return Rect2(b[0], b[1], float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))


static func _cell(ix: int, iz: int) -> int:
	return (clampi(iz, 0, _h - 1) * _w + clampi(ix, 0, _w - 1)) * STRIDE


static func node_height(ix: int, iz: int) -> float:
	return float(_bytes.decode_s16(_cell(ix, iz))) / 500.0


## 和地面网格的三角面一致，脚和树根都贴得住
static func height(p: Vector2) -> float:
	var ix := floori(p.x)
	var iz := floori(p.y)
	var fx := p.x - float(ix)
	var fz := p.y - float(iz)
	var a := node_height(ix, iz)
	var c := node_height(ix + 1, iz + 1)
	if fx >= fz:
		var b := node_height(ix + 1, iz)
		return a + (b - a) * fx + (c - b) * fz
	var d := node_height(ix, iz + 1)
	return a + (c - d) * fx + (d - a) * fz


static func _field(p: Vector2, at: int) -> float:
	var ix := floori(p.x)
	var iz := floori(p.y)
	var fx := p.x - float(ix)
	var fz := p.y - float(iz)
	return lerpf(
		lerpf(float(_bytes[_cell(ix, iz) + at]), float(_bytes[_cell(ix + 1, iz) + at]), fx),
		lerpf(float(_bytes[_cell(ix, iz + 1) + at]), float(_bytes[_cell(ix + 1, iz + 1) + at]), fx), fz)


## 离最近一条路的中线多少米（25 米封顶）
static func off_road(p: Vector2) -> float:
	return _field(p, 2) * 0.1


## 离水边多少米，水里为负
static func off_water(p: Vector2) -> float:
	return _field(p, 3) * 0.1 - 5.0


static func rock(p: Vector2) -> float:
	return _field(p, 4) / 255.0


## 离能走的地方多少米，0 是能走
static func off_walk(p: Vector2) -> float:
	return _field(p, 5) * 0.1


static func forest(p: Vector2) -> float:
	return _field(p, 6) / 255.0


static func can_walk(p: Vector2) -> bool:
	return off_walk(p) < STEP_OUT


static func walk_height(p: Vector2, _is_upper_layer: bool = false) -> float:
	return height(p) if ready() and can_walk(p) else BLOCKED


static func on_ground(p: Vector2) -> Vector3:
	return Vector3(p.x, height(p), p.y)


static func place(id: String) -> Dictionary:
	for p: Dictionary in config["places"]:
		if p["id"] == id:
			return p
	return {}


## 这张小图在大地图上算哪一处；不在图上的返回空
static func place_of_region(region_id: String) -> Dictionary:
	for p: Dictionary in config["places"]:
		var r := str(p.get("region", ""))
		if r != "" and (r == region_id or region_id.get_slice("_", 0) == r.get_slice("_", 0)): # C01_ 都是洛阳，S05_ 都是武当
			return p
	return {}


## 沿路离 p 最近的一个点：{"road", "i", "d"}
static func nearest_on_road(p: Vector2, ids: Array) -> Dictionary:
	var best := {"road": "", "i": 0, "d": INF}
	for id: String in ids:
		var line: PackedVector2Array = roads[id]
		for i in range(line.size()):
			var d := line[i].distance_to(p)
			if d < float(best["d"]):
				best = {"road": id, "i": i, "d": d}
	return best


static func open_roads() -> Array:
	return (config["roads"] as Array).filter(func(r: Dictionary) -> bool: return bool(r["open"])).map(func(r: Dictionary) -> String: return str(r["id"]))


## 顺着开放的路从 a 走到 b 的一串点；路和路在交叉口相接。走不通返回空
static func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	if _net == null:
		_net = _weave()
	var start := _net.get_closest_point(a)
	var goal := _net.get_closest_point(b)
	return _net.get_point_path(start, goal) if start >= 0 and goal >= 0 else PackedVector2Array()


static func _weave() -> AStar2D:
	var net := AStar2D.new()
	var n := 0
	var first := {} # 每条路头一个点的编号
	for id: String in open_roads():
		var line: PackedVector2Array = roads[id]
		first[id] = n
		for i in range(line.size()):
			net.add_point(n, line[i])
			if i > 0:
				net.connect_points(n - 1, n)
			n += 1
	for id: String in open_roads(): # 岔路口：每条路的两头接到别的路上最近的一点
		var line: PackedVector2Array = roads[id]
		for tip: Vector2 in [line[0], line[-1]]:
			var others := open_roads().filter(func(o: String) -> bool: return o != id)
			var near := nearest_on_road(tip, others)
			if float(near["d"]) < 2.0:
				net.connect_points(net.get_closest_point(tip), int(first[near["road"]]) + int(near["i"]))
	return net
