class_name TurnOrderBar
extends Control

## 战斗顶部行动顺序条（任务 #3，#50 改水墨样式）：一条墨线串起菱形头像，从左到右是接下来的行动顺序，
## 第一格最大，是正在行动的单位。我方玉青描边，敌方朱红描边，正在行动的描金边；架招中的单位带「架」字印章。
## 尺寸按 1920×1080 效果图写，乘 InkUI.U 换成画布坐标。

const ACTIVE_W := 116.0
const SLOT_W := 98.0
const DIAMOND := 92.0
const MAX_SLOTS := 8
const BAR_W := (ACTIVE_W + SLOT_W * (MAX_SLOTS - 1)) * InkUI.U
const BAR_H := 122.0 * InkUI.U

const COL_HERO := Color("6fc3b4")
const COL_ENEMY := Color("d2543f")
const COL_ACTIVE := Color("ffd97a")

var entries: Array[Dictionary] = []

var _line: TextureRect


## 菱形裁切的头像。uv 按贴图比例写，crop 是往里收的比例（敌方头像文件自带一圈金边，收掉）
class Portrait extends Control:
	var tex: Texture2D
	var crop: float = 1.0

	func _draw() -> void:
		if tex == null:
			return
		var src := tex
		var region := Rect2(0, 0, 1, 1)
		if tex is AtlasTexture: # 直接裁精灵表的头部时，uv 要换算到整张表上
			var at := tex as AtlasTexture
			src = at.atlas
			region = Rect2(at.region.position / src.get_size(), at.region.size / src.get_size())
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for p: Vector2 in [Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5)]:
			pts.append(p * size)
			uvs.append(region.position + (Vector2(0.5, 0.5) + (p - Vector2(0.5, 0.5)) * crop) * region.size)
		draw_colored_polygon(pts, Color("33302b"))
		draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, src)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func get_slot_ids() -> Array[String]:
	var out: Array[String] = []
	for e in entries:
		out.append(str(e["id"]))
	return out


func set_entries(p_entries: Array[Dictionary]) -> void:
	if p_entries == entries:
		return
	entries = p_entries
	InkUI.clear(self)
	var n := mini(entries.size(), MAX_SLOTS)
	if n == 0:
		return
	var used := ACTIVE_W + SLOT_W * (n - 1)
	var x := (BAR_W / InkUI.U - used) * 0.5
	_draw_line(x, used)
	for i in range(n):
		var w := ACTIVE_W if i == 0 else SLOT_W
		_build_slot(entries[i], x, w, i == 0)
		x += w


func _draw_line(x: float, w: float) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.08, 0.92, 1.0])
	g.colors = PackedColorArray([Color(InkUI.INK, 0.0), InkUI.INK, InkUI.INK, Color(InkUI.INK, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 1
	_line = InkUI.image(self, "", InkUI.rect(x - 60, 50, w + 120, 5))
	_line.texture = gt


func _build_slot(e: Dictionary, x: float, w: float, first: bool) -> void:
	var d := ACTIVE_W if first else DIAMOND
	var y := 0.0 if first else 6.0
	var r := Rect2(x + (w - d) * 0.5, y, d, d)
	InkUI.image(self, "ink/diamond_tile", InkUI.rect(r.position.x, r.position.y, d, d))
	var p := Portrait.new()
	p.tex = e["tex"]
	p.crop = float(e.get("crop", 1.0))
	p.texture_filter = e.get("filter", CanvasItem.TEXTURE_FILTER_NEAREST)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	InkUI.place(p, InkUI.rect(r.position.x + d * 0.14, r.position.y + d * 0.14, d * 0.72, d * 0.72))
	var active := first and bool(e["is_active"])
	var side := COL_HERO if bool(e["is_player"]) else COL_ENEMY
	InkUI.image(self, "ink/diamond_frame", InkUI.rect(r.position.x, r.position.y, d, d), COL_ACTIVE if active else side)
	if bool(e.get("guard", false)):
		InkUI.seal(self, "架", x + w - 34, y + 6, 18)
	InkUI.label(self, str(e["name"]), InkUI.rect(x, 92 if first else 82, w, 28), 25 if first else 22,
		COL_ACTIVE if active else (InkUI.PAPER if bool(e["is_player"]) else Color("f1b6a4")), false, HORIZONTAL_ALIGNMENT_CENTER, 7)
