class_name MapPage
extends InkPage

## 江湖全图（M，看板 #67）。底图由 bake_world_map.py 按大地图的地形画出来，走到哪儿和图上是一一对应的。
## 路没通的地方罩着云，名字写得淡；人在大地图上时，点一个去过的地方就顺着路自己跑过去。

const MAP := Rect2(264, 156, 1400, 855.6) # 底图在画布上的位置（1920×1080 的设计尺寸）
const PER_M := 1400.0 / 360.0
const OPEN := ["luoyang", "heifeng", "cuihu", "wudang", "xiangyang"]
const CLOUD := Color(0.93, 0.92, 0.87, 0.96)

var router: WorldRouter
var player: PlayerController
var note: Label
var place_btns: Dictionary = {}
var hero_at := Vector2.ZERO # 主角在图上的位置，设计尺寸
var _why := ""


func setup(p_router: WorldRouter, p_player: PlayerController) -> void:
	router = p_router
	player = p_player


func _page_title() -> String:
	return "江湖"


func on_open() -> void:
	super()
	_why = ""


func trip() -> WorldMapTrip:
	var wm := router.active_region_node as RegionWorldMap
	return wm.trip if wm != null else null


func been_to(p: Dictionary) -> bool:
	var r := str(p.get("region", ""))
	if r == "": # 没有小图的地方，走到跟前就算去过
		return router.main_root.game_state.has_flag(WorldMapTrip.SEEN + str(p["id"]))
	return router.visited_regions.keys().any(func(v: String) -> bool: return WorldMapLand.place_of_region(v).get("id", "") == p["id"])


static func scaled(r: Rect2) -> Rect2:
	return Rect2(r.position * InkUI.U, r.size * InkUI.U)


static func at(p: Vector2) -> Vector2:
	return MAP.position + p * PER_M


func _fill(root: Control) -> void:
	place_btns.clear()
	WorldMapLand.ready()
	var frame := ColorRect.new()
	frame.color = Color(0.17, 0.15, 0.12, 0.85)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	InkUI.place(frame, scaled(MAP.grow(6)))
	var map := InkUI.image(root, "ink/world_map", scaled(MAP))
	map.clip_contents = true
	map.stretch_mode = TextureRect.STRETCH_SCALE
	var places: Array = WorldMapLand.config["places"]
	for p: Dictionary in places: # 云先铺，名字写在云上
		if not p["id"] in OPEN:
			var c := (Vector2(p["pos"][0], p["pos"][1])) * PER_M
			for o: Vector2 in [Vector2.ZERO, Vector2(-86, 22), Vector2(82, 14), Vector2(10, -34)]:
				InkUI.glow(map, Rect2((c + o - Vector2(130, 74)) * InkUI.U, Vector2(260, 148) * InkUI.U), CLOUD)
	var here := WorldMapLand.place_of_region(router.current_region_id)
	for p: Dictionary in places:
		_place_mark(root, p, here.get("id", "") == p["id"])
	hero_at = Vector2(player.position.x, player.position.z) if trip() != null else Vector2(here["pos"][0], here["pos"][1]) if not here.is_empty() else Vector2(-1, -1)
	if hero_at.x >= 0.0:
		_hero_mark(root, at(hero_at))
	note = InkUI.label(root, _note_text(), InkUI.rect(256, 1022, 1440, 44), 28, Color("e9dfc6"), false, HORIZONTAL_ALIGNMENT_CENTER, 7)


func _place_mark(root: Control, p: Dictionary, is_here: bool) -> void:
	var id := str(p["id"])
	var c := at(Vector2(p["pos"][0], p["pos"][1]))
	var opened := id in OPEN
	var title := str(p["name"])
	var w := maxf(120.0, 36.0 * title.length() + 20.0)
	var b := InkUI.hit_area(root, Rect2((c - Vector2(w * 0.5, 66)) * InkUI.U, Vector2(w, 72) * InkUI.U), pick.bind(id))
	b.mouse_entered.connect(func() -> void: note.text = describe(id))
	b.mouse_exited.connect(func() -> void: note.text = _note_text())
	place_btns[id] = b
	if opened:
		var seal := InkUI.seal(b, title, 0, 0, 30.0, false, been_to(p))
		seal.position = Vector2((w - 30.0 * (title.length() + 0.8)) * 0.5, 2.0) * InkUI.U # 印章在地点上方，底下留给主角的标记
		b.mouse_entered.connect(func() -> void: b.modulate = Color(1.2, 1.2, 1.2))
		b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	else:
		InkUI.label(b, title, InkUI.rect(0, 14, w, 52), 30, Color(0.36, 0.35, 0.31, 0.85), true, HORIZONTAL_ALIGNMENT_CENTER, 0)
	if is_here and trip() == null:
		b.tooltip_text = "你在这里"


func _hero_mark(root: Control, c: Vector2) -> void:
	var pin := Polygon2D.new()
	var u: float = InkUI.U
	pin.polygon = PackedVector2Array([Vector2(0, 0), Vector2(-15, -26), Vector2(-9, -42), Vector2(9, -42), Vector2(15, -26)])
	pin.color = Color("c8372a")
	var rim := Polygon2D.new()
	rim.polygon = PackedVector2Array([Vector2(0, 7), Vector2(-20, -26), Vector2(-12, -48), Vector2(12, -48), Vector2(20, -26)])
	rim.color = Color("f7ead5")
	for poly: Polygon2D in [rim, pin]:
		poly.name = "HeroPin" if poly == pin else "HeroPinRim"
		poly.position = c * u
		poly.scale = Vector2.ONE * u
		root.add_child(poly)


func describe(id: String) -> String:
	var p := WorldMapLand.place(id)
	if not id in OPEN:
		return "%s · 云雾里看不清，路还没走通" % p["name"]
	var t := trip()
	var out := "%s · %s" % [p["name"], p.get("note", "")]
	if t == null:
		return out
	var d := t.days_to(id)
	if d < 0:
		return out
	return "%s · 走过去%s" % [p["name"], "当天就到" if d == 0 else "要%s天" % ("两" if d == 2 else CuihuHUD._cn_day(d))] + ("" if been_to(p) else "。头一回去，得自己认路")


func _note_text() -> String:
	if _why != "":
		return _why
	return "点一个去过的地方，就顺着路走过去" if trip() != null else "出了城、上了大路，才能在图上点着赶路"


## 点了一个地方
func pick(id: String) -> void:
	var p := WorldMapLand.place(id)
	var t := trip()
	_why = ""
	if not id in OPEN:
		_why = describe(id)
	elif t == null:
		_why = "%s · 先上大路，再点着图走" % p["name"]
	elif t.days_to(id) < 0:
		_why = "%s · %s" % [p["name"], p.get("note", "这条路还没通")]
	elif not been_to(p):
		_why = "%s · 还没去过，得自己走一回" % p["name"]
	else:
		t.go_to(id)
		close_requested.emit()
		return
	note.text = _why
