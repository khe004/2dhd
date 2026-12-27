class_name CutsceneProps
extends Node3D

## 演出里临时摆上来的小东西（任务 #108）：手上拿的、地上放的、两人之间的绳子、一盏会走的灯、雪地上的脚印。
## 都是这段戏自己的，收场就全清掉；写法见 docs/CUTSCENES.md。

const PRINT_STEP := 0.34 # 走多远留一个脚印
const PRINT_MAX := 160
const ROPE_PARTS := 9
const ROPE_THICK := 2.0 * PlayerController.PIXEL_SIZE
const ROPE_COLOR := Color(0.62, 0.50, 0.33)
const PRINT_COLOR := Color(0.52, 0.54, 0.60)
const PRINT_RIM := Color(0.93, 0.95, 0.97) # 踩开的雪沿：黑石、白石上都看得清

var _items: Dictionary = {} # 名字 -> Sprite3D
var _ropes: Array[Dictionary] = [] # {a, b, sag, parts}
var _walkers: Array[Dictionary] = [] # {who, last, left}
var _lamp: OmniLight3D
var _print_mats: Array[StandardMaterial3D] = [] # 坑、雪沿


## 摆一样东西；同一个 id 再摆一次就是挪地方
func put(id: String, art: String, holder: Node3D, pos: Vector3, flat: bool) -> Sprite3D:
	var s := _items.get(id) as Sprite3D
	if s == null or not is_instance_valid(s):
		s = Sprite3D.new()
		s.name = "Item_" + id
		s.pixel_size = PlayerController.PIXEL_SIZE
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.shaded = true
		s.layers = WaterSystem.LAYER_ABOVE_WATER
		_items[id] = s
	var home: Node3D = holder if holder != null else self
	if s.get_parent() != home:
		if s.get_parent() != null:
			s.get_parent().remove_child(s)
		home.add_child(s)
	if art != "":
		s.texture = TextureLoader.load_tex("cut_%s.png" % art)
	s.axis = Vector3.AXIS_Y if flat else Vector3.AXIS_Z
	s.position = pos
	return s


func item(id: String) -> Sprite3D:
	return _items.get(id) as Sprite3D


func drop(id: String) -> void:
	var s := item(id)
	_items.erase(id)
	if s != null and is_instance_valid(s):
		s.get_parent().remove_child(s)
		s.free()


## 两个人腰上系的绳子；sag 是中间垂下多少米
func tie(a: CutsceneActor, b: CutsceneActor, sag: float) -> void:
	untie()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ROPE_COLOR
	mat.roughness = 1.0
	var parts: Array[MeshInstance3D] = []
	for i in range(ROPE_PARTS):
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.0, ROPE_THICK, ROPE_THICK)
		m.mesh = box
		m.material_override = mat
		add_child(m)
		parts.append(m)
	_ropes.append({"a": a, "b": b, "sag": sag, "parts": parts})
	_stretch()


func untie() -> void:
	for r in _ropes:
		for m: MeshInstance3D in r["parts"]:
			remove_child(m)
			m.free()
	_ropes.clear()


func set_sag(sag: float) -> void:
	for r in _ropes:
		r["sag"] = sag


func _stretch() -> void:
	for r in _ropes:
		var a := (r["a"] as CutsceneActor).get_pos() + Vector3(0.0, 0.55, 0.06)
		var b := (r["b"] as CutsceneActor).get_pos() + Vector3(0.0, 0.55, 0.06)
		var prev := a
		for i in range(ROPE_PARTS):
			var u := float(i + 1) / float(ROPE_PARTS)
			var p := a.lerp(b, u) - Vector3(0.0, 4.0 * u * (1.0 - u) * float(r["sag"]), 0.0)
			var m := (r["parts"] as Array)[i] as MeshInstance3D
			var d := p - prev
			m.visible = d.length() > 0.001
			if m.visible:
				var x := d.normalized()
				var z := x.cross(Vector3.UP).normalized() if absf(x.y) < 0.99 else Vector3.BACK
				m.transform = Transform3D(Basis(x * (d.length() + 0.01), z.cross(x), z), (prev + p) * 0.5)
			prev = p


## 一盏灯：别人提着走过，光扫过来
func lamp() -> OmniLight3D:
	if _lamp == null:
		_lamp = OmniLight3D.new()
		_lamp.name = "StageLamp"
		_lamp.light_color = Color(1.0, 0.72, 0.38)
		_lamp.omni_range = 5.5
		_lamp.light_energy = 0.0
		add_child(_lamp)
	return _lamp


## 从现在起这个人走过的地方留脚印
func track(a: CutsceneActor) -> void:
	_walkers.append({"who": a, "last": a.get_pos(), "left": false})


func print_count() -> int:
	return get_children().filter(func(n: Node) -> bool: return n.has_meta("print")).size()


func _step_prints() -> void:
	for w in _walkers:
		var a := w["who"] as CutsceneActor
		var here := a.get_pos()
		var d := here - (w["last"] as Vector3)
		d.y = 0.0
		if d.length() < PRINT_STEP or print_count() >= PRINT_MAX:
			continue
		w["left"] = not bool(w["left"])
		w["last"] = here
		if _print_mats.is_empty():
			for c: Color in [PRINT_COLOR, PRINT_RIM]:
				var mat := StandardMaterial3D.new()
				mat.albedo_color = c
				mat.roughness = 1.0
				_print_mats.append(mat)
		var m := _slab(Vector3(8.0, 0.6, 4.0), _print_mats[0])
		m.add_child(_slab(Vector3(11.0, 0.4, 7.0), _print_mats[1]))
		m.set_meta("print", true)
		var dir := d.normalized()
		var side := dir.cross(Vector3.UP) * (0.07 if bool(w["left"]) else -0.07)
		m.transform = Transform3D(Basis(Vector3.UP, atan2(-dir.z, dir.x)), here + side + Vector3(0.0, 0.012, 0.0))
		add_child(m)


static func _slab(px: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = px * PlayerController.PIXEL_SIZE
	m.mesh = q
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func advance() -> void:
	_stretch()
	_step_prints()


func clear() -> void:
	for id: String in _items.keys():
		drop(id)
	_ropes.clear()
	_walkers.clear()
	_lamp = null
	for n in get_children():
		remove_child(n)
		n.free()
