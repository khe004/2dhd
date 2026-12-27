class_name VillageGround
extends RefCounted

## 翠湖新手村的地形（看板 #102）：高度、岸线、能走的范围都由 assets_build/102_cuihu_village/build_ground.py 算好，
## 存在 data/cuihu_village.json，这里只查表。茶楼、老栈桥、石拱桥的高度仍在 player_controller.gd。

const DATA := "res://data/cuihu_village.json"
## 渡口栈桥：左右 x、前后 z；桥面高度
const JETTY := [Rect2(24.7, 4.2, 2.6, 6.2), Rect2(24.7, 9.9, 4.8, 2.2)]
const JETTY_Y := 0.74
## 听水石：中心 x、z，半宽，半深，石面高度
const STONE := [-8.5, -6.1, 1.95, 1.25, 0.80]
## 瀑布上头的独木桥：中心 x、z，桥面高度，半长
const LOG := [-3.65, -16.4, 4.02, 2.8]

static var x0 := 0.0
static var z0 := 0.0
static var step := 0.5
static var nx := 0
static var nz := 0
static var paths: Array = []
static var plants: Dictionary = {}
static var data: Dictionary = {} # rocks、stones、solid 见 build_ground.py
static var _h := PackedFloat32Array()
static var _s := PackedFloat32Array()
static var _w := PackedFloat32Array()


static func ensure() -> void:
	if nx > 0:
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	x0 = float(d["x0"])
	z0 = float(d["z0"])
	step = float(d["step"])
	nz = int(d["nz"])
	_h = _table(d["h"])
	_s = _table(d["s"])
	_w = _table(d["w"])
	paths = (d["paths"] as Array).map(func(line: Array) -> Array: return line.map(func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2])))
	plants = d["plants"]
	data = d
	nx = int(d["nx"])


static func _table(text: String) -> PackedFloat32Array:
	var raw := Marshalls.base64_to_raw(text)
	var out := PackedFloat32Array()
	out.resize(raw.size() / 2)
	for i in range(out.size()):
		out[i] = float(raw.decode_s16(i * 2)) * 0.001
	return out


## 格点高度
static func lattice(ix: int, iz: int) -> float:
	return _h[clampi(iz, 0, nz - 1) * nx + clampi(ix, 0, nx - 1)]


static func _sample(t: PackedFloat32Array, p: Vector2) -> float:
	ensure()
	var gx := clampf((p.x - x0) / step, 0.0, float(nx) - 1.001)
	var gz := clampf((p.y - z0) / step, 0.0, float(nz) - 1.001)
	var i := int(gz) * nx + int(gx)
	var fx := gx - floorf(gx)
	var fz := gz - floorf(gz)
	if fx >= fz: # 和地面网格的三角面一致
		return t[i] + (t[i + 1] - t[i]) * fx + (t[i + nx + 1] - t[i + 1]) * fz
	return t[i] + (t[i + nx + 1] - t[i + nx]) * fx + (t[i + nx] - t[i]) * fz


static func height(p: Vector2) -> float:
	return _sample(_h, p)


## 到岸线的距离，岸上为正
static func shore(p: Vector2) -> float:
	return _sample(_s, p)


## 离能走的地方多远，能走的地方为负
static func off_walk(p: Vector2) -> float:
	return _sample(_w, p)


static func walk_height(p: Vector2) -> float:
	for r: Rect2 in JETTY:
		if r.has_point(p):
			return lerpf(height(p), JETTY_Y, smoothstep(0.0, 0.7, p.y - JETTY[0].position.y))
	if off_walk(p) > 0.05:
		return -999.0
	var stone := Vector2((p.x - float(STONE[0])) / float(STONE[2]), (p.y - float(STONE[1])) / float(STONE[3])).length()
	if stone < 1.0:
		return lerpf(height(p), float(STONE[4]), smoothstep(0.0, 0.2, 1.0 - stone)) # 一脚跨上去
	var over := float(LOG[3]) - absf(p.x - float(LOG[0]))
	if over > 0.0 and absf(p.y - float(LOG[1])) < 0.8:
		return lerpf(height(p), float(LOG[2]), smoothstep(0.0, 0.6, over))
	return height(p)


## 经过 a 到 b（两边各放宽 5 米）的路段，给地面材质用
static func paths_near(a: float, b: float) -> Array:
	ensure()
	var out := []
	for path: Array in paths:
		var run := []
		for i in range(1, path.size()):
			var p: Vector3 = path[i - 1]
			var q: Vector3 = path[i]
			if maxf(p.x, q.x) > a - 5.0 and minf(p.x, q.x) < b + 5.0:
				if run.is_empty():
					run.append(p)
				run.append(q)
			elif not run.is_empty():
				out.append(run)
				run = []
		if not run.is_empty():
			out.append(run)
	return out
