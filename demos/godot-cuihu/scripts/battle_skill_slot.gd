class_name BattleSkillSlot
extends Control

## 武学栏的一格（看板 #50）：菱形墨底、招式图标、按键号、招式名、真气消耗。
## 每招一种颜色，用不了时整格转灰，底下写原因。尺寸按 1920×1080 效果图写。

signal clicked(idx: int)
signal hovered(idx: int)
signal unhovered(idx: int)

const W := 146.0
const H := 174.0
## 普攻翠绿、二式冰蓝、三式绛紫、绝式金黄、轻功月白、心法珊瑚红。换了招式就按格子位置取
const COLORS: Array[Color] = [
	Color("62dc6e"), Color("3fb8ff"), Color("a874ff"), Color("ffc52e"), Color("e9f3f5"), Color("ff705c"),
]

var skill_index: int = 0
var cooldown: int = 0
var can_afford: bool = true
var is_selected: bool = false
var hint_text: String = ""
var is_learned: bool = true
var blocked_text: String = "" # 不空就是用不了，底下写这几个字

var _qi_text: String = ""
var _pool: String = "真气" # 轻功耗精力
var _body: Control
var _frame: TextureRect
var _glyph_mat: ShaderMaterial
var _glyph: TextureRect
var _default_glyph: Texture2D
var _halo: TextureRect
var _wash: TextureRect
var _key: Panel
var _name: Label
var _hint: Label
var seal: WuxingSeal


static func color_of(idx: int) -> Color:
	return COLORS[posmod(idx, COLORS.size())]


static func create(parent: Node, sk: Dictionary, r: Rect2) -> BattleSkillSlot:
	var s := BattleSkillSlot.new()
	parent.add_child(s)
	InkUI.place(s, r)
	s._build(sk)
	return s


func _build(sk: Dictionary) -> void:
	skill_index = int(sk["index"])
	name = "SkillSlot_%d" % (skill_index + 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := color_of(skill_index)
	var btn := InkUI.hit_area(self, InkUI.rect(0, 0, W, H), func() -> void: clicked.emit(skill_index))
	btn.mouse_entered.connect(func() -> void:
		if not is_learned:
			return
		_body.modulate = Color(1.2, 1.2, 1.2)
		hovered.emit(skill_index))
	btn.mouse_exited.connect(func() -> void:
		_body.modulate = Color.WHITE
		unhovered.emit(skill_index))
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(_body)

	# 选中时菱形背后的一团同色光
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(col, 0.75), Color(col, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	_halo = InkUI.image(_body, "", InkUI.rect(-12, -18, 170, 170))
	_halo.texture = gt
	_halo.visible = false

	_frame = InkUI.diamond(_body, InkUI.rect(5, 0, 136, 136))
	var wash := InkUI.image(_body, "", InkUI.rect(13, 8, 120, 120)) # 图标后面垫一层淡淡的本色
	wash.texture = gt
	wash.modulate.a = 0.4
	_wash = wash
	_glyph = InkUI.image(_body, "skills/" + str(sk["id"]), InkUI.rect(30, 22, 86, 86))
	_default_glyph = _glyph.texture
	_glyph_mat = ShaderMaterial.new()
	_glyph_mat.shader = load("res://shaders/ui_skill_glyph.gdshader")
	_glyph_mat.set_shader_parameter("tint", col)
	_glyph.material = _glyph_mat

	var key := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = InkUI.INK
	sb.border_color = InkUI.FRAME
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	key.add_theme_stylebox_override("panel", sb)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(key)
	InkUI.place(key, InkUI.rect(18, 14, 32, 32))
	_key = key
	InkUI.label(key, str(sk["key"]), InkUI.rect(0, 0, 32, 32), 21, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)

	seal = WuxingSeal.create(_body, "", 112, 30, 34)
	_name = InkUI.label(_body, _label_of(sk), InkUI.rect(0, 112, W, 34), 29, InkUI.CREAM, true, HORIZONTAL_ALIGNMENT_CENTER, 8)
	_hint = InkUI.label(_body, "", InkUI.rect(0, 144, W, 28), 21, Color("9fd0dc"), false, HORIZONTAL_ALIGNMENT_CENTER, 6)


## 换招式：还没画图标的招式先用这一格默认的图标
func set_skill(sk: Dictionary) -> void:
	_name.text = _label_of(sk)
	var id := str(sk.get("glyph", sk["id"]))
	_glyph.texture = InkUI.tex("skills/" + id) if ResourceLoader.exists("res://assets/ui/skills/%s.png" % id) else _default_glyph


func update_slot(p_cooldown: int, cost: int, afford: bool, selected: bool, light: bool = false) -> void:
	cooldown = p_cooldown
	can_afford = afford
	is_selected = selected
	_pool = "精力" if light else "真气"
	_qi_text = ("%s %d" % [_pool, cost]) if cost > 0 else "不耗真气"
	_refresh()


## 这一招的五行，和五行真气够几成
func set_element(vein: String, fill: float) -> void:
	seal.vein = vein
	seal.fill = fill


func set_selected(on: bool) -> void:
	is_selected = on
	_refresh()


## 空格子只画淡框：图标、按键号、招式名、消耗都不显示
func set_learned(on: bool) -> void:
	if is_learned == on:
		return
	is_learned = on
	for c: CanvasItem in [_glyph, _key, _name, _hint, seal]:
		c.visible = on
	_body.modulate = Color.WHITE
	_refresh()


func is_usable() -> bool:
	return is_learned and blocked_text == "" and cooldown == 0 and can_afford


func _refresh() -> void:
	var ok := is_usable()
	var col := color_of(skill_index)
	hint_text = _qi_text if ok else blocked_text if blocked_text != "" else (("冷却 %d 回合" % cooldown) if cooldown > 0 else _pool + "不足")
	_hint.text = hint_text
	_hint.add_theme_color_override("font_color", (Color("a9d28e") if _pool == "精力" else Color("9fd0dc")) if ok else Color("f09a7c"))
	_name.add_theme_color_override("font_color", (col.lerp(Color.WHITE, 0.35) if is_selected else InkUI.CREAM) if ok else Color("a19d92"))
	_glyph_mat.set_shader_parameter("tint", col if ok else col.lerp(Color("6f6e69"), 0.6))
	_glyph_mat.set_shader_parameter("glow", 0.9 if ok else 0.0)
	_glyph.modulate = Color.WHITE if ok else Color(0.62, 0.62, 0.62)
	_frame.modulate = (col.lerp(Color.WHITE, 0.25) if is_selected else InkUI.FRAME) if ok else Color("6f6b60")
	_wash.visible = ok
	seal.modulate = Color.WHITE if ok else Color(0.6, 0.6, 0.6)
	_halo.visible = is_selected and ok
	_frame.modulate.a = 1.0 if is_learned else 0.35


## 格子下面最多放五个字，再长就写简称，不然压到旁边那格
static func _label_of(sk: Dictionary) -> String:
	var full := str(sk["name"])
	return full if full.length() <= 5 else str(sk.get("short_name", full))
