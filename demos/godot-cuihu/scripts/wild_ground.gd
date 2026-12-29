class_name WildGround
extends RefCounted

## 武当后山的地形（看板 #83）：路、空地、潭和溪水用折线和椭圆描述，一次算成一米一格的高度表和“离能走的地方多远”表，
## 地面网格、脚下高度、挡边、种树都查这两张表。布局见 assets_build/51_wudang_mountain/layout/layout_wild.py。

const X0 := -46
const X1 := 46
const Z0 := -52
const Z1 := 24
const WALK_HALF := 1.05

## 每点：x、z、露土的半宽、高度。相邻两点连成路
const TRAILS := [
	[[0.0, 14.2, 0.9, 2.0], [0.0, 9.0, 0.9, 2.0], [0.0, 3.0, 1.7, 2.0]],
	[[0.0, 3.0, 1.2, 2.0], [-7.0, 2.2, 0.8, 2.2], [-12.0, -1.5, 0.8, 2.6], [-17.5, -5.0, 1.2, 2.9], [-22.0, -6.5, 3.4, 2.9], [-26.0, -9.5, 1.0, 3.0], [-29.0, -14.0, 0.8, 3.9], [-27.5, -19.0, 0.8, 5.1], [-23.0, -22.0, 0.9, 5.6], [-18.5, -22.8, 1.3, 5.6], [-14.0, -23.0, 0.9, 5.5], [-9.5, -22.0, 0.8, 4.0], [-7.5, -18.5, 0.8, 2.0], [-4.5, -17.0, 1.0, 1.35], [1.5, -15.6, 2.4, 1.3], [8.0, -17.0, 0.9, 1.4], [12.4, -18.0, 0.8, 1.9]],
	[[0.0, 3.0, 1.0, 2.0], [1.8, -3.0, 0.8, 1.9], [-1.2, -8.0, 0.8, 1.5], [1.0, -13.0, 1.0, 1.3]],
	[[17.6, -18.0, 0.8, 1.9], [20.0, -17.6, 0.8, 2.3], [24.0, -12.0, 1.0, 3.5], [27.0, -7.8, 4.4, 3.6], [25.0, -4.0, 1.1, 3.5], [21.4, 0.6, 0.8, 2.5], [18.8, 3.0, 0.8, 1.95]],
	[[13.8, 3.0, 0.8, 1.9], [8.0, 4.0, 0.8, 1.95], [0.0, 3.0, 1.2, 2.0]],
	[[29.5, -4.0, 1.2, 3.5], [32.0, 3.0, 1.1, 2.9], [31.0, 8.4, 1.1, 2.5]],
]
## 只画土色、不能走的路：柴门外接后院，封住的路通药村
const FAR_TRAILS := [[Vector3(0.0, 14.2, 0.9), Vector3(-0.4, 24.0, 0.9)], [Vector3(31.0, 8.4, 1.1), Vector3(33.0, 17.0, 1.1), Vector3(32.0, 24.0, 1.1)]]
## 松岭的空地留得大：以后打山狼，几只狼要能同时围上来（Kai 2026-12-23）
## 空地：x、z、半宽、半深、高度、轮廓种子
const AREAS := [
	[-22.0, -6.5, 8.2, 5.4, 2.9, 1.0], [-18.6, -23.6, 7.2, 2.9, 5.6, 2.0], [1.5, -16.0, 8.4, 4.2, 1.3, 3.0], [27.6, -8.0, 9.4, 6.2, 3.6, 4.0], [0.0, 3.0, 3.2, 2.4, 2.0, 5.0],
]
## 桥：中心 x、z、顶面高度、长、走道半宽（桥面都沿 x 方向）
const BRIDGES := [[15.0, -18.0, 1.95, 5.6, 0.85], [16.3, 3.0, 2.0, 5.4, 0.85]]
const POOL := Vector4(1.5, -25.8, 8.4, 5.0)
const POOL_Y := 0.75
## 溪水：x、z、水面高度
const STREAM := [[8.0, -25.0, 0.75], [12.6, -22.4, 0.72], [15.0, -18.0, 0.68], [14.6, -10.0, 0.58], [17.0, -4.0, 0.50], [16.3, 3.0, 0.42], [18.6, 9.0, 0.34], [18.0, 26.0, 0.2]]
const STREAM_HALF := 1.15
const ABYSS := -9.0

static var _h := PackedFloat32Array()
static var _d := PackedFloat32Array()


static func _wave(p: Vector2) -> float:
	return 0.30 * sin(p.x * 0.43 + 0.7) * cos(p.y * 0.37) + 0.20 * sin(p.x * 0.91 + p.y * 0.53)


## 到椭圆空地边的距离，里面为负
static func area_distance(p: Vector2, a: Array) -> float:
	var v := p - Vector2(a[0], a[1])
	var t := atan2(v.y / float(a[3]), v.x / float(a[2]))
	var k := 1.0 + 0.10 * (sin(3.0 * t + float(a[5])) + 0.6 * sin(5.0 * t + float(a[5]) * 2.1))
	return v.length() - Vector2(float(a[2]) * cos(t), float(a[3]) * sin(t)).length() * k


## 到水边的距离和那里的水面高度
static func water_at(p: Vector2) -> Vector2:
	var best := Vector2(area_distance(p, [POOL.x, POOL.y, POOL.z, POOL.w, 0.0, 6.0]), POOL_Y)
	for i in range(1, STREAM.size()):
		var a := Vector2(STREAM[i - 1][0], STREAM[i - 1][1])
		var ab := Vector2(STREAM[i][0], STREAM[i][1]) - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t) - STREAM_HALF - 0.25 * sin(p.y * 0.8 + p.x * 0.5)
		if d < best.x:
			best = Vector2(d, lerpf(STREAM[i - 1][2], STREAM[i][2], t))
	return best


## 整座山的坡：北边抬成崖坡，东西两侧收口
static func _hills(p: Vector2) -> float:
	return maxf(0.0, -29.5 - p.y) * 0.50 + maxf(0.0, -33.0 - p.x) * 0.42 + maxf(0.0, p.x - 37.0) * 0.40 - maxf(0.0, p.y - 16.0) * 0.10


## 采参崖坡北边敞开：过了崖沿直落到云里，看得见远山（region_wudang_wild.gd 的 VISTA）
static func open_view(p: Vector2) -> float:
	var rim := smoothstep(-29.5, -27.5, p.x) * (1.0 - smoothstep(-12.5, -10.0, p.x)) * (1.0 - smoothstep(-28.8, -26.6, p.y))
	var behind := smoothstep(-38.0, -34.0, p.x) * (1.0 - smoothstep(-12.0, 0.0, p.x)) * (1.0 - smoothstep(-33.0, -30.5, p.y)) # 两边石壁背后也落下去
	return maxf(rim, behind)


static func _build() -> void:
	var segs: Array[PackedFloat32Array] = []
	for t: Array in TRAILS:
		for i in range(1, t.size()):
			segs.append(PackedFloat32Array([t[i - 1][0], t[i - 1][1], t[i - 1][3], t[i][0], t[i][1], t[i][3]]))
	var w := X1 - X0 + 1
	_h.resize(w * (Z1 - Z0 + 1))
	_d.resize(_h.size())
	for iz in range(Z1 - Z0 + 1):
		for ix in range(w):
			var p := Vector2(X0 + ix, Z0 + iz)
			var near := INF
			var sw := 0.0
			var sh := 0.0
			for s in segs:
				var a := Vector2(s[0], s[1])
				var ab := Vector2(s[3], s[4]) - a
				var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var d := p.distance_to(a + ab * t) - WALK_HALF
				near = minf(near, d)
				var k := pow(maxf(d, 0.0) + 0.1, -3.0)
				sw += k
				sh += k * lerpf(s[2], s[5], t)
			for a: Array in AREAS:
				var d := area_distance(p, a)
				near = minf(near, d)
				var k := pow(maxf(d, 0.0) + 0.1, -3.0)
				sw += k
				sh += k * float(a[4])
			var y := sh / sw + smoothstep(0.4, 6.0, near) * _wave(p) + _hills(p)
			y = lerpf(y, ABYSS, open_view(p) * smoothstep(0.3, 1.2, near))
			var wet := water_at(p)
			y = minf(y, lerpf(wet.y - 0.8, y, smoothstep(-0.7, 1.7, wet.x)))
			near = maxf(near, 0.8 - wet.x) # 水边留一步，走不下去
			for b: Array in BRIDGES:
				near = minf(near, maxf(absf(p.y - float(b[1])) - float(b[4]), absf(p.x - float(b[0])) - float(b[3]) * 0.5))
			_h[iz * w + ix] = y
			_d[iz * w + ix] = near


static func _at(t: PackedFloat32Array, x: int, z: int) -> float:
	return t[(clampi(z, Z0, Z1) - Z0) * (X1 - X0 + 1) + clampi(x, X0, X1) - X0]


## 格点高度，给 ground_patch 铺网格用
static func lattice(p: Vector2) -> float:
	if _h.is_empty():
		_build()
	return _at(_h, roundi(p.x), roundi(p.y))


## 地面网格在 p 处的真实高度（和 MountainRegion.ground_patch 的三角面一致）
static func height(p: Vector2) -> float:
	if _h.is_empty():
		_build()
	var x := floori(p.x)
	var z := floori(p.y)
	var fx := p.x - x
	var fz := p.y - z
	var a := _at(_h, x, z)
	var c := _at(_h, x + 1, z + 1)
	if fx >= fz:
		var b := _at(_h, x + 1, z)
		return a + (b - a) * fx + (c - b) * fz
	var d := _at(_h, x, z + 1)
	return a + (c - d) * fx + (d - a) * fz


## 离能走的地方多远，能走的地方为负
static func off_walk(p: Vector2) -> float:
	if _h.is_empty():
		_build()
	var x := floori(p.x)
	var z := floori(p.y)
	return lerpf(lerpf(_at(_d, x, z), _at(_d, x + 1, z), p.x - x), lerpf(_at(_d, x, z + 1), _at(_d, x + 1, z + 1), p.x - x), p.y - z)


static func walk_height(p: Vector2) -> float:
	for b: Array in BRIDGES:
		if absf(p.x - float(b[0])) <= float(b[3]) * 0.5 and absf(p.y - float(b[1])) <= 1.0:
			# 桥头两端和地面接平
			var e := float(b[3]) * 0.5 - absf(p.x - float(b[0]))
			return lerpf(height(p), float(b[2]), smoothstep(0.0, 0.5, e))
	return height(p) if off_walk(p) <= 0.05 else -999.0


## 沿能走的边界一圈的线段 [a, b, 朝外的方向]，给碰撞用
static func outline() -> Array:
	if _h.is_empty():
		_build()
	var out := []
	for z in range(Z0, Z1):
		for x in range(X0, X1):
			var c := [Vector2(x, z), Vector2(x + 1, z), Vector2(x + 1, z + 1), Vector2(x, z + 1)]
			var v := [_at(_d, x, z), _at(_d, x + 1, z), _at(_d, x + 1, z + 1), _at(_d, x, z + 1)]
			var cut: Array[Vector2] = []
			for i in range(4):
				var j := (i + 1) % 4
				if (v[i] <= 0.0) != (v[j] <= 0.0):
					cut.append((c[i] as Vector2).lerp(c[j], float(v[i]) / (float(v[i]) - float(v[j]))))
			var g := Vector2(v[1] + v[2] - v[0] - v[3], v[2] + v[3] - v[0] - v[1]).normalized()
			for i in range(0, cut.size() - 1, 2):
				if cut[i].distance_to(cut[i + 1]) > 0.02:
					out.append([cut[i], cut[i + 1], g])
	return out


## 折线给地面材质用：x、z、露土半宽
static func dirt_paths() -> Array:
	var out := []
	for t: Array in TRAILS:
		out.append(t.map(func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2])))
	return out + FAR_TRAILS
