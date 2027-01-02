class_name BattleHUD
extends CanvasLayer

## 战斗界面（看板 #50，水墨风）。布局：左上回合数，顶部行动顺序，右上自动和倍速，
## 底部是侠客、六招武学栏、调息和撤离；选招时左侧竖幅写招式，右侧竖幅写敌人。
## 坐标按 1920×1080 效果图写

signal skill_clicked(index: int)
signal skill_hovered(index: int)
signal rest_pressed()
signal inspect_pressed()
signal restart_pressed()
signal retreat_pressed()
signal auto_toggled()
signal speed_toggled()
signal dummy_mode_toggled()
signal qi_style_cycled()
signal season_cycled()
signal weather_cycled()
signal dusk_toggled()
signal encounter_cycled()
signal art_front_requested(art_id: String)

const KEY_HINTS := [["WASD", "移动镜头"], ["滚轮", "上下转"], ["Q E", "远近"], ["空格", "复位"], ["Tab", "查看敌我"]]


# ------------------------------------------------------------------------------
# Right-Side Wild Splashed-Ink Brushstroke Skill Cast Banner
# (1:1 homage to 《逸剑风云决》 达摩武经 / 紫庭七元剑 vertical dry-brush ink splash)
# ------------------------------------------------------------------------------
class VerticalCalligraphyBanner extends Control:
	var skill_name: String = ""
	var accent_color: Color = Color(1.0, 0.84, 0.34)
	var _font: Font = null
	static var _shared_ink_tex: ImageTexture = null
	const MAX_INK_FILL := 0.86 # 字列最多占墨迹高度的比例（两头是飞白，压不住字）

	func _init(p_font: Font) -> void:
		_font = p_font
		custom_minimum_size = Vector2(204, 490)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		if _shared_ink_tex == null:
			_shared_ink_tex = _generate_splashed_ink_texture(204, 490)

	static func _hash2(x: float, y: float) -> float:
		var s := sin(x * 127.1 + y * 311.7) * 43758.5453123
		return s - floorf(s)

	static func _vnoise(x: float, y: float) -> float:
		var ix: float = floorf(x)
		var iy: float = floorf(y)
		var fx: float = x - ix
		var fy: float = y - iy
		var ux: float = fx * fx * (3.0 - 2.0 * fx)
		var uy: float = fy * fy * (3.0 - 2.0 * fy)
		var a := _hash2(ix, iy)
		var b := _hash2(ix + 1.0, iy)
		var c := _hash2(ix, iy + 1.0)
		var d := _hash2(ix + 1.0, iy + 1.0)
		return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)

	static func _generate_splashed_ink_texture(w: int, h: int) -> ImageTexture:
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.0, 0.0, 0.0, 0.0))

		# 1. Core vertical dry-brush spine with organic wobbling width, jagged flanks & 飞白 bristle gaps
		var wf := float(w)
		var hf := float(h)
		for y in range(h):
			var v := float(y) / hf
			# Taper top brush entry & wild flicking tail at bottom
			var vert_env := smoothstep(0.03, 0.14, v) * (1.0 - smoothstep(0.84, 0.97, v))
			if vert_env <= 0.005:
				continue
			var spine_x := 0.54 + 0.045 * sin(v * 7.8 + 0.5) + 0.028 * cos(v * 15.2)
			# Dynamic brush press swells along height (bold ragged calligraphy ink mass behind letters)
			var base_half_w := 0.285 + 0.058 * sin(v * 10.5 - 0.8) + 0.045 * (_vnoise(v * 8.5, 3.1) - 0.5)
			var tail_narrow := lerpf(1.0, 0.44, smoothstep(0.76, 0.96, v))
			var top_narrow := lerpf(0.50, 1.0, smoothstep(0.03, 0.14, v))
			var half_w := base_half_w * tail_narrow * top_narrow

			for x in range(w):
				var u := float(x) / wf
				var dx := absf(u - spine_x)
				var side_sign := 1.0 if u >= spine_x else -1.0
				var edge_n := (_vnoise(u * 18.0 + side_sign * 4.2, v * 26.0) - 0.5) * 0.15 \
					+ (_vnoise(u * 40.0, v * 54.0) - 0.5) * 0.075
				var eff_half := maxf(0.03, half_w + edge_n)
				if dx > eff_half + 0.05:
					continue

				var core_m := 1.0 - smoothstep(eff_half * 0.62, eff_half, dx)
				# Parallel vertical brush bristles & flying-white (飞白) dry streaks near top/bottom/outer flanks
				var bristle := _vnoise(u * 74.0, v * 5.2)
				var dry_zone := clampf((dx / maxf(eff_half, 0.05)) * 0.62 + (1.0 - vert_env) * 0.70, 0.0, 1.0)
				var feibai_cut := smoothstep(0.24 + dry_zone * 0.36, 0.56 + dry_zone * 0.28, bristle + (1.0 - dry_zone) * 0.48)
				var alpha := core_m * vert_env * lerpf(1.0, feibai_cut, 0.72)
				alpha = smoothstep(0.14, 0.50, alpha) * 0.96
				if alpha > 0.02:
					img.set_pixel(x, y, Color(0.015, 0.015, 0.02, alpha))

		# 2. Fine organic splashed ink mist droplets hugging the ragged brushstroke edge (matches Ref 1 & Ref 2!)
		var rng := RandomNumberGenerator.new()
		rng.seed = 81079
		for _i in range(95):
			var vy := rng.randf_range(0.05, 0.95)
			var side := -1.0 if rng.randf() < 0.62 else 1.0
			var dist_u := rng.randf_range(0.20, 0.39)
			var cx := (0.54 + side * dist_u) * wf
			var cy := vy * hf
			# Smaller crisp ink dots further out, slightly irregular organic drops close to edge
			var rad := rng.randf_range(0.9, 3.4) if dist_u > 0.30 else rng.randf_range(1.4, 4.8)
			var stretch := rng.randf_range(1.0, 1.65)
			var ang := rng.randf_range(-0.8, 0.8)
			var ca := cos(ang)
			var sa := sin(ang)
			var box := int(ceilf(rad * stretch)) + 2
			for py in range(maxi(0, int(cy) - box), mini(h, int(cy) + box + 1)):
				for px in range(maxi(0, int(cx) - box), mini(w, int(cx) + box + 1)):
					var rx := float(px) - cx
					var ry := float(py) - cy
					var lx := (rx * ca + ry * sa) / (rad * stretch)
					var ly := (-rx * sa + ry * ca) / rad
					var d := sqrt(lx * lx + ly * ly)
					if d < 1.0:
						var drop_a := smoothstep(1.0, 0.42, d) * 0.96
						var cur := img.get_pixel(px, py)
						if drop_a > cur.a:
							img.set_pixel(px, py, Color(0.015, 0.015, 0.02, drop_a))

		# 3. Crisp needle-thin dry-brush flick whiskers shooting out from brush body
		for _s in range(26):
			var start_y := rng.randf_range(0.06, 0.90) * hf
			var side := -1.0 if rng.randf() < 0.60 else 1.0
			var start_x := (0.54 + side * rng.randf_range(0.16, 0.25)) * wf
			var length_px := rng.randf_range(16.0, 44.0)
			var dir_x := side * rng.randf_range(0.55, 0.98)
			var dir_y := rng.randf_range(-0.65, 0.65)
			var dv := Vector2(dir_x, dir_y).normalized()
			var steps := int(length_px)
			for k in range(steps):
				var t := float(k) / maxf(1.0, float(steps))
				var px := int(roundf(start_x + dv.x * float(k)))
				var py := int(roundf(start_y + dv.y * float(k)))
				var thick := 1 if t < 0.45 else 0
				for oy in range(-thick, thick + 1):
					for ox in range(-thick, thick + 1):
						var xx := px + ox
						var yy := py + oy
						if xx >= 0 and xx < w and yy >= 0 and yy < h:
							var fa := (1.0 - t * 0.78) * 0.92
							var cur := img.get_pixel(xx, yy)
							if fa > cur.a:
								img.set_pixel(xx, yy, Color(0.015, 0.015, 0.02, fa))

		return ImageTexture.create_from_image(img)

	func show_text(p_name: String, p_accent: Color) -> void:
		skill_name = p_name
		accent_color = p_accent
		visible = true
		queue_redraw()

	## 竖排排版：空格不占位，间隔号只占小半格；字多了整体缩小，首尾都压在墨迹里。
	## 返回 chars（逐字）、ys（各字基线）、font_size
	static func layout_text(text: String, h: float) -> Dictionary:
		var chars := PackedStringArray()
		for ch in text:
			if ch.strip_edges() != "":
				chars.append(ch)
		var n := chars.size()
		var fsize := 66.0 if n <= 4 else 54.0
		var step := 88.0 if n <= 4 else 72.0
		var offs := PackedFloat32Array()
		var total := 0.0
		for i in range(n):
			if i > 0:
				total += step * (0.62 if chars[i] == "·" or chars[i - 1] == "·" else 1.0)
			offs.append(total)
		var k := minf(1.0, h * MAX_INK_FILL / (total + fsize))
		var ys := PackedFloat32Array()
		for o in offs:
			ys.append((h - total * k) * 0.5 + fsize * k * 0.30 + o * k)
		return {"chars": chars, "ys": ys, "font_size": maxi(1, int(fsize * k))}

	func _draw() -> void:
		if skill_name.strip_edges() == "":
			return
		var w := size.x
		var h := size.y

		# 1. Wild organic splashed-ink brush stroke backing (zero rigid rectangular frame!)
		if _shared_ink_tex != null:
			draw_texture_rect(_shared_ink_tex, Rect2(Vector2.ZERO, Vector2(w, h)), false, Color.WHITE)

		# 2. Monumental vertical expressive white calligraphy with thick pure-black brush outline!
		var f := _font if _font != null else ThemeDB.fallback_font
		var lay := layout_text(skill_name, h)
		var chars: PackedStringArray = lay["chars"]
		var ys: PackedFloat32Array = lay["ys"]
		var fsize: int = lay["font_size"]
		var jitter_x := [-4.0, 5.0, -3.0, 4.0, -2.0]

		for i in range(chars.size()):
			var ch := chars[i]
			var csz := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			var jx: float = jitter_x[i % jitter_x.size()]
			var pos := Vector2(w * 0.54 - csz.x * 0.5 + jx, ys[i])

			# Deep ink drop shadow + ultra-thick pure-black brush outline + stark white calligraphy
			draw_string_outline(f, pos + Vector2(3.5, 4.5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 19, Color(0.0, 0.0, 0.0, 0.90))
			draw_string_outline(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 16, Color(0.01, 0.01, 0.02, 1.0))
			draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.99, 0.99, 0.97, 1.0))


# ------------------------------------------------------------------------------
# Tiered Stylized Outlined Combat Damage Popup (24px / 34px / 48-54px!)
# (Echoes 《逸剑风云决》 massive chunky gold-orange outlined multi-hit burst numbers!)
# ------------------------------------------------------------------------------
class StylizedDamagePopup extends Control:
	var text_str: String = ""
	var is_part := false # 多段招前几段的伤害
	var font_size: int = 24
	var outline_size: int = 7
	var top_color: Color = Color(1.0, 0.94, 0.72)
	var bottom_color: Color = Color(0.98, 0.62, 0.14)
	var outline_color: Color = Color(0.08, 0.04, 0.02, 1.0)
	var _font: Font = null

	func _init(
		p_text: String,
		p_font: Font,
		p_size: int,
		p_outline: int,
		p_top: Color,
		p_bottom: Color,
		p_rot_deg: float = 0.0
	) -> void:
		text_str = p_text
		_font = p_font
		font_size = p_size
		outline_size = p_outline
		top_color = p_top
		bottom_color = p_bottom
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f := _font if _font != null else ThemeDB.fallback_font
		var sz := f.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		custom_minimum_size = Vector2(sz.x + float(outline_size) * 2.5 + 16.0, sz.y + float(outline_size) * 2.5 + 12.0)
		size = custom_minimum_size
		pivot_offset = size * 0.5
		rotation_degrees = p_rot_deg

	func _draw() -> void:
		var f := _font if _font != null else ThemeDB.fallback_font
		var sz := f.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pos := Vector2((size.x - sz.x) * 0.5, size.y * 0.5 + sz.y * 0.30)

		# Heavy deep drop shadow for punchy contrast over blinding lightning/bloom!
		draw_string_outline(f, pos + Vector2(3.0, 4.0), text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size + 3, Color(0.03, 0.01, 0.01, 0.92))
		# Thick crisp dark ink outline
		draw_string_outline(f, pos, text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, outline_color)
		# Lower molten orange-red bevel layer
		draw_string(f, pos + Vector2(0.0, 2.2), text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, bottom_color)
		# Main bright gold / orange face
		draw_string(f, pos, text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, top_color)
		# Subtle upper incandescent specular glint on big tiers
		if font_size >= 34:
			draw_string(f, pos + Vector2(0.0, -1.5), text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 0.99, 0.85, 0.36))


# ==============================================================================
# 主体
# ==============================================================================
var root: Control
var overhead_layer: BattleOverheadLayer
var float_text_layer: Control

var _calligraphy_font: Font

# 左上角回合数、开战时闪一下的战斗名
var round_label: Label
var lbl_battle_title: Label
var objective_label: Label # 这一场怎么算赢，挨着回合数一直挂着
var _intro: Control
var _intro_tween: Tween = null

var turn_order_bar: TurnOrderBar
var auto_label: Label
var speed_label: Label

# 演示用的小按钮，正式界面收起，启动时加 --demo-controls 才有
var demo_controls: bool = false
var demo_root: HBoxContainer
var btn_dummy_mode: Button
var btn_encounter: Button
var btn_qi_style: Button
var btn_season: Button
var btn_weather: Button
var btn_dusk: Button

# 底部：侠客、武学栏、调息和撤离
var hero_name_label: Label
var hero_buff_label: Label
var hero_hp_bar: InkStatBar
var hero_qi_bar: InkStatBar
var hero_stamina_bar: InkStatBar # 会轻功才有
var skill_slots: Array[BattleSkillSlot] = []
var front_seal: WuxingSeal
var back_seals: Array[WuxingSeal] = [] # 后台三门，点两下换到前台
var _back_arts: Array = []
var _front_vein: String = ""
var _can_switch: bool = false
var _art_hover: int = -1
var _art_armed: bool = false # 已经点过一下

# 两侧竖幅
var skill_panel: BattleScrollPanel
var enemy_panel: BattleScrollPanel

var inspect_page: BattleInspectPage # 敌我详情，Tab 打开（看板 #131）
var key_hints: Control # 左上角的镜头操作提示

var cast_banner: VerticalCalligraphyBanner
var _cast_tween: Tween = null
var _float_tweens: Array[Tween] = []
var result_overlay: Control
var result_title_lbl: Label
var result_sub_lbl: Label

var _skills_ref: Array[Dictionary] = []
var _cost_of: Callable # 招式序号 -> 实际真气消耗（心法、经脉会减耗）
var _hero: BattleUnit = null
var _cooldowns: Array[int] = []
var _selected_idx: int = -1
var _hover_idx: int = -1
var _leave_btn: Button
var _restart_buttons: Array[Control] = [] # 剧情遭遇时藏起来（重开 / 再战）


func setup(skills: Array[Dictionary], cost_of: Callable) -> void:
	_skills_ref = skills
	_cost_of = cost_of
	_init_fonts()
	_build_ui()


## 出招大字的字体，用系统行楷（飘字用 InkUI 随包的毛笔字）
func _init_fonts() -> void:
	var cf := SystemFont.new()
	cf.font_names = PackedStringArray(["Xingkai SC", "Kaiti SC", "Songti SC", "STSong", "PingFang SC"])
	cf.font_weight = 900
	cf.font_italic = true
	_calligraphy_font = cf


func set_battle_visible(vis: bool) -> void:
	if root != null:
		root.visible = vis
	if not vis:
		inspect_page.close()
		_hover_back_seal(-1)


func set_demo_controls(on: bool) -> void:
	demo_controls = on
	demo_root.visible = on


func _build_ui() -> void:
	root = Control.new()
	root.name = "BattleHUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = InkUI.theme()
	add_child(root)

	overhead_layer = BattleOverheadLayer.new()
	overhead_layer.name = "UnitOverheadLayer"
	root.add_child(overhead_layer)

	float_text_layer = Control.new()
	float_text_layer.name = "FloatingTextLayer"
	float_text_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	float_text_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(float_text_layer)

	_build_bottom()
	_build_top()
	_build_demo_row()
	_build_banners()
	inspect_page = BattleInspectPage.new()
	inspect_page.name = "BattleInspectPage"
	inspect_page.visible = false
	add_child(inspect_page)


## 贴住屏幕一边或一角的空容器。x、y、w、h 按效果图坐标，相对锚点
func _corner(node_name: String, anchor: Vector2, x: float, y: float, w: float, h: float) -> Control:
	var c := Control.new()
	c.name = node_name
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = x * InkUI.U
	c.offset_right = (x + w) * InkUI.U
	c.offset_top = y * InkUI.U
	c.offset_bottom = (y + h) * InkUI.U
	root.add_child(c)
	return c


## 菱形按钮，返回中间的字
func _diamond_button(parent: Control, x: float, d: float, text: String, caption: String, key: String, on_press: Callable) -> Label:
	var b := InkUI.hit_area(parent, InkUI.rect(x, 0, d, d + 34), on_press)
	InkUI.diamond(b, InkUI.rect(0, 0, d, d))
	var l := InkUI.label(b, text, InkUI.rect(0, 0, d, d * (0.94 if key != "" else 1.0)), 36, InkUI.CREAM, true, HORIZONTAL_ALIGNMENT_CENTER, 4)
	if key != "":
		InkUI.label(b, key, InkUI.rect(0, d * 0.66, d, 26), 21, Color.WHITE, false, HORIZONTAL_ALIGNMENT_CENTER, 6)
	InkUI.label(b, caption, InkUI.rect(-20, d - 2, d + 40, 28), 21, InkUI.DIM, false, HORIZONTAL_ALIGNMENT_CENTER, 6)
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.25, 1.25, 1.25))
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	return l


func _build_top() -> void:
	var tl := _corner("BattleTopLeftInfo", Vector2(0, 0), 0, 10, 320, 84)
	InkUI.image(tl, "ink/title_stroke", InkUI.rect(-40, -6, 340, 96))
	round_label = InkUI.label(tl, "", InkUI.rect(34, 6, 280, 70), 44, InkUI.CREAM, true, HORIZONTAL_ALIGNMENT_LEFT, 6)

	objective_label = InkUI.label(tl, "", InkUI.rect(306, 8, 226, 66), 23, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_LEFT, 7)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	objective_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	key_hints = _corner("CameraHints", Vector2(0, 0), 34, 96, 190, 190)
	InkUI.glow(key_hints, InkUI.rect(-150, -40, 400, 250), Color(0.03, 0.05, 0.04, 0.85)) # 垫一团墨，背后是亮竹子也看得清
	for i in range(KEY_HINTS.size()):
		InkUI.label(key_hints, KEY_HINTS[i][0], InkUI.rect(0, i * 32, 74, 30), 22, InkUI.GOLD, false, HORIZONTAL_ALIGNMENT_LEFT, 6)
		InkUI.label(key_hints, KEY_HINTS[i][1], InkUI.rect(76, i * 32, 114, 30), 22, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_LEFT, 6)

	turn_order_bar = TurnOrderBar.new()
	turn_order_bar.name = "TurnOrderBar"
	turn_order_bar.anchor_left = 0.5
	turn_order_bar.anchor_right = 0.5
	turn_order_bar.offset_left = -TurnOrderBar.BAR_W * 0.5
	turn_order_bar.offset_right = TurnOrderBar.BAR_W * 0.5
	turn_order_bar.offset_top = 3 # 贴着顶边，把下面让给棋盘北边几行
	turn_order_bar.offset_bottom = 3 + TurnOrderBar.BAR_H
	root.add_child(turn_order_bar)

	var tr := _corner("BattleTopRightBar", Vector2(1, 0), -266, 6, 250, 142)
	auto_label = _diamond_button(tr, 0, 108, "手动", "战斗", "", func() -> void: auto_toggled.emit())
	speed_label = _diamond_button(tr, 126, 108, "一倍", "速度", "", func() -> void: speed_toggled.emit())

	skill_panel = BattleScrollPanel.create(_corner("SkillScroll", Vector2(0, 0), 0, 0, 0, 0), "ink/panel_left", -5, 90)
	enemy_panel = BattleScrollPanel.create(_corner("EnemyScroll", Vector2(1, 0), 0, 0, 0, 0), "ink/panel_right", -BattleScrollPanel.W - 2.0, 142)


func _build_bottom() -> void:
	# 底部一片墨色渐变，只垫字，不挡点击
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.24, 1.0])
	g.colors = PackedColorArray([Color(0.047, 0.055, 0.055, 0.15), Color(0.047, 0.055, 0.055, 0.8), Color(0.047, 0.055, 0.055, 0.95)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 4
	gt.height = 128
	gt.fill_to = Vector2(0, 1)
	var band := TextureRect.new()
	band.name = "BottomBand"
	band.texture = gt
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.anchor_right = 1.0
	band.anchor_top = 1.0
	band.anchor_bottom = 1.0
	band.offset_top = -175.0 * InkUI.U
	root.add_child(band)

	var hero := _corner("HeroStatusCard", Vector2(0, 1), 14, -174, 500, 172)
	InkUI.image(hero, "ink/diamond_tile", InkUI.rect(0, 0, 172, 172))
	var face := TurnOrderBar.Portrait.new()
	face.tex = InkUI.tex("portraits/hero_face")
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(face)
	InkUI.place(face, InkUI.rect(24, 24, 124, 124))
	InkUI.image(hero, "ink/diamond_frame", InkUI.rect(0, 0, 172, 172), InkUI.GOLD)
	_build_art_seals(hero)
	InkUI.seal(InkUI.hit_area(hero, InkUI.rect(-8, -14, 74, 48), func() -> void: inspect_pressed.emit(), "看敌我双方的详情（Tab）"), "查看", 2, 4, 24)
	hero_name_label = InkUI.label(hero, "", InkUI.rect(182, 6, 170, 46), 36, InkUI.CREAM, true, HORIZONTAL_ALIGNMENT_LEFT, 6)
	hero_buff_label = InkUI.label(hero, "", InkUI.rect(334, -4, 166, 60), 20, InkUI.BRIGHT_GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT, 6)
	hero_buff_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hero_hp_bar = InkStatBar.create(hero, "气血", "hp", InkUI.rect(182, 56, 318, 44))
	hero_qi_bar = InkStatBar.create(hero, "真气", "qi", InkUI.rect(182, 94, 318, 44))
	hero_stamina_bar = InkStatBar.create(hero, "精力", "stamina", InkUI.rect(182, 132, 318, 44))

	var bar_w := BattleSkillSlot.W * _skills_ref.size()
	var bar := _corner("SkillCardsBar", Vector2(0.5, 1), -bar_w * 0.5, -176, bar_w, BattleSkillSlot.H)
	for i in range(_skills_ref.size()):
		var s := BattleSkillSlot.create(bar, _skills_ref[i], InkUI.rect(i * BattleSkillSlot.W, 0, BattleSkillSlot.W, BattleSkillSlot.H))
		s.clicked.connect(func(idx: int) -> void: skill_clicked.emit(idx))
		s.hovered.connect(func(idx: int) -> void: skill_hovered.emit(idx))
		s.unhovered.connect(func(_idx: int) -> void: skill_hovered.emit(-1))
		skill_slots.append(s)

	var act := _corner("BattleActions", Vector2(1, 1), -300, -170, 262, 160)
	_diamond_button(act, 0, 122, "调息", "结束回合", "Z", func() -> void: rest_pressed.emit())
	_diamond_button(act, 136, 122, "撤离", "离开战斗", "X", func() -> void: retreat_pressed.emit())


## 头像菱形下沿的一串五行印：正中大的是前台内功，两边小的是后台的
func _build_art_seals(hero: Control) -> void:
	front_seal = WuxingSeal.create(hero, "", 86, 150, 44)
	for i in range(MartialMeridianSystem.MAX_SUB_INTERNALS):
		var at: Vector2 = [Vector2(44, 130), Vector2(128, 130), Vector2(16, 102)][i]
		var b := InkUI.hit_area(hero, InkUI.rect(at.x - 18, at.y - 18, 36, 36), _press_back_seal.bind(i))
		b.mouse_entered.connect(_hover_back_seal.bind(i))
		b.mouse_exited.connect(_hover_back_seal.bind(-1))
		back_seals.append(WuxingSeal.create(b, "", 18, 18, 32))


func _hover_back_seal(i: int) -> void:
	_art_hover = i if i < _back_arts.size() else -1
	_art_armed = false
	for k in range(back_seals.size()):
		back_seals[k].modulate = Color(1.2, 1.2, 1.2) if k == _art_hover and _can_switch else Color.WHITE
	_refresh_skill_panel()


## 换一次要赔上整个回合，所以要点两下
func _press_back_seal(i: int) -> void:
	if i >= _back_arts.size() or not _can_switch:
		return
	if not _art_armed or _art_hover != i:
		_hover_back_seal(i)
		_art_armed = true
		_refresh_skill_panel()
		return
	_hover_back_seal(-1)
	art_front_requested.emit((_back_arts[i] as InternalArtData).art_id)


func update_arts(front: InternalArtData, back: Array, can_switch: bool) -> void:
	_back_arts = back
	_can_switch = can_switch
	if _art_hover >= back.size() or not can_switch: # 换不了就不留“再点一下”
		_hover_back_seal(-1)
	_front_vein = front.vein_id if front != null else ""
	front_seal.vein = _front_vein
	for i in range(back_seals.size()):
		back_seals[i].vein = (back[i] as InternalArtData).vein_id if i < back.size() else ""
		back_seals[i].modulate.a = 1.0
		(back_seals[i].get_parent() as Control).visible = i < back.size()


func _build_demo_row() -> void:
	demo_root = HBoxContainer.new()
	demo_root.name = "DemoRow"
	demo_root.position = Vector2(200, 92)
	demo_root.add_theme_constant_override("separation", 6)
	demo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_root.visible = false
	root.add_child(demo_root)
	btn_encounter = _make_pill_btn("N 遭遇:木桩", encounter_cycled)
	btn_dummy_mode = _make_pill_btn("演武:站桩", dummy_mode_toggled)
	btn_qi_style = _make_pill_btn("V 碧海青莲", qi_style_cycled)
	btn_season = _make_pill_btn("C 夏·翠荷", season_cycled)
	btn_weather = _make_pill_btn("T 晴·微风", weather_cycled)
	btn_dusk = _make_pill_btn("L 昼间", dusk_toggled)
	_restart_buttons.append(_make_pill_btn("R 重开", restart_pressed))


func _make_pill_btn(text: String, sig: Signal) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(func() -> void: sig.emit())
	demo_root.add_child(b)
	return b


func _build_banners() -> void:
	cast_banner = VerticalCalligraphyBanner.new(_calligraphy_font)
	cast_banner.name = "VerticalCastBanner"
	cast_banner.anchor_left = 1.0
	cast_banner.anchor_right = 1.0
	cast_banner.anchor_top = 0.5
	cast_banner.anchor_bottom = 0.5
	cast_banner.offset_left = -208
	cast_banner.offset_right = -4
	cast_banner.offset_top = -252
	cast_banner.offset_bottom = 238
	root.add_child(cast_banner)

	_intro = _corner("BattleIntro", Vector2(0.5, 0.4), -550, -115, 1100, 230)
	_intro.modulate.a = 0.0
	InkUI.image(_intro, "ink/title_stroke", InkUI.rect(0, 0, 1100, 230))
	lbl_battle_title = InkUI.label(_intro, "", InkUI.rect(0, 0, 1060, 224), 76, InkUI.CREAM, true, HORIZONTAL_ALIGNMENT_CENTER, 8)

	result_overlay = _corner("BattleResultBanner", Vector2(0.5, 0.45), -550, -200, 1100, 400)
	result_overlay.visible = false
	InkUI.image(result_overlay, "ink/title_stroke", InkUI.rect(0, 0, 1100, 290))
	result_title_lbl = InkUI.label(result_overlay, "", InkUI.rect(0, 6, 1060, 150), 120, InkUI.BRIGHT_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, 10)
	result_sub_lbl = InkUI.label(result_overlay, "", InkUI.rect(0, 160, 1060, 50), 34, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_restart_buttons.append(InkUI.brush_button(result_overlay, "再战", InkUI.rect(270, 300, 240, 84), 40, func() -> void: restart_pressed.emit()))
	_leave_btn = InkUI.brush_button(result_overlay, "离开", InkUI.rect(550, 300, 240, 84), 40, func() -> void: retreat_pressed.emit())


# ==============================================================================
# 数据刷新
# ==============================================================================
func update_battle_state(
	hero: BattleUnit,
	cooldowns: Array[int],
	selected_skill: int,
	round_num: int,
	auto_on: bool,
	spd_mult: float,
	counter_mode: bool,
	qi_style_label: String
) -> void:
	_hero = hero
	_cooldowns = cooldowns
	_selected_idx = selected_skill
	round_label.text = "第%s回合" % CuihuHUD._cn_day(round_num) if round_num < 100 else "第 %d 回合" % round_num
	_set_toggle(auto_label, "自动" if auto_on else "手动", auto_on)
	_set_toggle(speed_label, "二倍" if spd_mult >= 1.5 else "一倍", spd_mult >= 1.5)
	btn_dummy_mode.text = "演武:木人反击" if counter_mode else "演武:站桩切磋"
	btn_qi_style.text = qi_style_label

	hero_name_label.text = hero.unit_name
	hero_hp_bar.set_values(hero.hp, hero.max_hp)
	hero_qi_bar.set_values(hero.qi, hero.max_qi, hero.inner_wound)
	hero_stamina_bar.set_values(hero.stamina, hero.max_stamina)
	hero_stamina_bar.visible = skill_slots.size() > 4 and skill_slots[4].is_learned
	var buffs := PackedStringArray()
	if hero.sword_qi > 0:
		buffs.append("剑气 %d" % hero.sword_qi)
	if hero.fist_force > 0:
		buffs.append("拳劲 %d" % hero.fist_force)
	if hero.guiyuan > 0:
		buffs.append("归元 %d" % hero.guiyuan)
	if hero.taiji > 0:
		buffs.append("太极 %d" % hero.taiji)
	if hero.wuji > 0:
		buffs.append("无极 %d" % hero.wuji)
	if hero.qi_buff_turns > 0:
		buffs.append("运功 %d" % mini(hero.qi_buff_turns, InnerArts.BUFF_TURNS))
	if hero.next_hit_bonus > 0.0:
		buffs.append("下招 +%d%%" % roundi(hero.next_hit_bonus * 100.0))
	if hero.qinggong_buff_turns > 0:
		buffs.append("轻身 %d" % hero.qinggong_buff_turns)
	if hero.armor_shred_turns > 0:
		buffs.append("破甲 %d" % hero.armor_shred_turns)
	for id: String in Statuses.ORDER:
		if Statuses.layers(hero, id) > 0:
			buffs.append("%s %d" % [Statuses.INFO[id]["name"], Statuses.layers(hero, id)])
	# 一行放两个，多了换行往上长，不往左压住名字
	var lines := PackedStringArray()
	for i in range(0, buffs.size(), 2):
		lines.append(" ".join(buffs.slice(i, i + 2)))
	hero_buff_label.text = "\n".join(lines)

	for i in range(skill_slots.size()):
		var cost := int(_cost_of.call(i))
		var light := _skills_ref[i].has("stamina_cost")
		skill_slots[i].update_slot(cooldowns[i], cost, (hero.stamina if light else hero.qi) >= cost, i == selected_skill, light)
		var sid := str(_skills_ref[i]["id"])
		var vein := _front_vein if i == 5 else (Wuxing.skill_vein(hero, sid) if float(_skills_ref[i]["mult"]) > 0.0 else "")
		skill_slots[i].set_element(vein if hero.neili > 0 else "", Wuxing.fulfil(hero, sid))
	_refresh_skill_panel()


func _set_toggle(l: Label, text: String, on: bool) -> void:
	l.text = text
	l.add_theme_color_override("font_color", Color("ffe08a") if on else InkUI.CREAM)


func set_selected_skill(idx: int) -> void:
	_selected_idx = idx
	if idx >= 0: # 选了招就看招，不再看心法
		_hover_back_seal(-1)
	for i in range(skill_slots.size()):
		skill_slots[i].set_selected(i == idx)
	if idx < 0: # 没有选招就没有预计伤害，所有出口都经过这里
		set_hit_preview({})
	_refresh_skill_panel()


## 鼠标停在某一招上时先看那一招，移开后回到已选中的招式
## 没学过的招式只留一个淡淡的空框
func set_skill_learned(idx: int, learned: bool) -> void:
	skill_slots[idx].set_learned(learned)


func set_tooltip_skill(idx: int) -> void:
	_hover_idx = idx if idx < _skills_ref.size() else -1
	_refresh_skill_panel()


func _refresh_skill_panel() -> void:
	_show_skill_panel()
	key_hints.visible = not skill_panel.visible # 同一块地方，看招式时让开


func _show_skill_panel() -> void:
	var idx := _hover_idx if _hover_idx >= 0 else _selected_idx
	var cost := int(_cost_of.call(_selected_idx)) if _selected_idx >= 0 else 0
	var light := _selected_idx >= 0 and _skills_ref[_selected_idx].has("stamina_cost")
	hero_qi_bar.set_cost(0 if light else cost)
	hero_stamina_bar.set_cost(cost if light else 0)
	if _art_hover >= 0 and _hero != null:
		skill_panel.show_art(_back_arts[_art_hover], _can_switch, _art_armed)
		return
	if idx < 0 or _hero == null:
		skill_panel.visible = false
		return
	var sk := _skills_ref[idx]
	var mult := float(sk["mult"])
	if mult > 0.0:
		mult = BattleManager.power_mult(_hero, sk) # 和头顶的预估一样，把要引爆的剑气算进去
	skill_panel.show_skill(sk, int(_cost_of.call(idx)), mult, _cooldowns[idx], _hero.qi, skill_slots[idx].blocked_text != "", Ward.skill_power(_hero, str(sk["id"])), _hero)


## 剧情遭遇（门派擂台、追杀）：藏起重开按钮、停用遭遇切换，只能打完或撤离
func set_story_locked(locked: bool) -> void:
	for b in _restart_buttons:
		b.visible = not locked
	btn_encounter.disabled = locked
	_leave_btn.position.x = (410.0 if locked else 550.0) * InkUI.U


static func resolve_enemy_portrait_file(unit_kind: String, variant: String) -> String:
	if unit_kind != "bandit":
		return "portrait_dummy.png"
	var direct := "portrait_%s.png" % variant
	if ResourceLoader.exists("res://assets/textures/" + direct):
		return direct
	var legacy := "portrait_heifeng_%s.png" % variant
	if ResourceLoader.exists("res://assets/textures/" + legacy):
		return legacy
	return "portrait_dummy.png"


func update_enemy_card(unit: BattleUnit) -> void:
	if unit == null or not unit.is_alive:
		enemy_panel.visible = false
	else:
		enemy_panel.show_enemy(unit)


## 选招时会被打到的敌人：unit_id -> estimate_damage() 的结果，画在各自头顶；空表就是收起
func set_hit_preview(hits: Dictionary) -> void:
	overhead_layer.hits = hits


## 顶部行动顺序条：按 BattleManager.compute_turn_order() 的预测顺序画头像
func update_turn_order(order: Array[BattleUnit], active: BattleUnit) -> void:
	var entries: Array[Dictionary] = []
	for u in order:
		var e := {
			"id": u.unit_id,
			"name": u.get_short_name(),
			"is_player": u.is_friend(),
			"is_active": u == active,
			"guard": u.guard_turns > 0,
		}
		e.merge(get_order_portrait(u))
		entries.append(e)
	turn_order_bar.set_entries(entries)


## 主角用界面头像；有专属菱形头像的敌人用头像文件；其余（木桩等）直接裁精灵表的头部
static func get_order_portrait(u: BattleUnit) -> Dictionary:
	if u.is_player:
		return {"tex": InkUI.tex("portraits/hero_face"), "filter": CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS}
	var file := resolve_enemy_portrait_file(u.unit_kind, u.sprite_variant)
	if file != "portrait_dummy.png":
		return {"tex": TextureLoader.load_tex(file), "filter": CanvasItem.TEXTURE_FILTER_LINEAR, "crop": 0.86}
	return {"tex": u.get_portrait_texture()}


func set_encounter_info(stage_title: String, encounter_label: String, is_bandits: bool) -> void:
	lbl_battle_title.text = stage_title
	btn_encounter.text = encounter_label
	btn_dummy_mode.visible = not is_bandits


## 特殊胜负条件（撑几回合、点到为止），没有就空着
func set_objective(text: String) -> void:
	objective_label.text = "" if text == "" else "目标：" + text


## 开战时战斗名闪一下再退掉
func play_intro() -> void:
	stop_intro()
	_intro_tween = create_tween()
	_intro_tween.tween_interval(0.35) # 等墨幕拉开
	_intro_tween.tween_property(_intro, "modulate:a", 1.0, 0.3)
	_intro_tween.tween_interval(1.2)
	_intro_tween.tween_property(_intro, "modulate:a", 0.0, 0.5)


func stop_intro() -> void:
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
	_intro.modulate.a = 0.0


func sync_atmosphere_labels(season_txt: String, weather_txt: String, is_dusk: bool) -> void:
	btn_season.text = season_txt
	btn_weather.text = weather_txt
	btn_dusk.text = "L 暮色" if is_dusk else "L 昼间"


func update_unit_overlays(units: Array[BattleUnit], active: BattleUnit, cam: Camera3D) -> void:
	if overhead_layer == null or cam == null:
		return
	var arr: Array[Dictionary] = []
	for u in units:
		if u == null or not u.is_alive:
			continue
		var wp := u.get_head_world_pos()
		if cam.is_position_behind(wp):
			continue
		arr.append({
			"id": u.unit_id,
			"pos": cam.unproject_position(wp),
			"hp": u.hp,
			"max_hp": u.max_hp,
			"atb_ratio": u.atb / BattleUnit.ATB_MAX,
			"is_player": u.is_friend(),
			"is_active": u == active,
			"ward": u.ward_shown,
			"max_ward": u.max_ward,
			"ward_broken": u.ward_broken if u.ward_event == "" else 0,
			"vein": u.vein,
			"channel": mini(u.qi_buff_turns, InnerArts.BUFF_TURNS) if not u.is_player else 0,
			"marks": _marks_of(u),
		})
	overhead_layer.entries = arr
	overhead_layer.queue_redraw()


## 头顶护体条的反应：打破时碎开，没破时闪一下
func play_ward_hit(unit_id: String, event: String) -> void:
	overhead_layer.ward_fx[unit_id] = {"event": event, "t": overhead_layer.anim_t}


func show_cast_banner(skill_name: String, accent: Color, stay_frozen: bool = false, hold_sec: float = 1.15) -> void:
	if cast_banner == null:
		return
	if _cast_tween != null and _cast_tween.is_valid():
		_cast_tween.kill()
	cast_banner.modulate = Color(1, 1, 1, 1)
	cast_banner.scale = Vector2.ONE
	cast_banner.offset_top = -256
	cast_banner.offset_bottom = 234
	cast_banner.show_text(skill_name, accent)
	if stay_frozen:
		return
	cast_banner.modulate.a = 0.0
	cast_banner.offset_top = -302
	cast_banner.offset_bottom = 188
	_cast_tween = create_tween()
	_cast_tween.tween_property(cast_banner, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_cast_tween.parallel().tween_property(cast_banner, "offset_top", -256.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cast_tween.parallel().tween_property(cast_banner, "offset_bottom", 234.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cast_tween.tween_interval(maxf(0.45, hold_sec))
	_cast_tween.tween_property(cast_banner, "modulate:a", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_cast_tween.tween_callback(func(): cast_banner.visible = false)


func hide_cast_banner() -> void:
	if _cast_tween != null and _cast_tween.is_valid():
		_cast_tween.kill()
	if cast_banner != null:
		cast_banner.visible = false


func spawn_floating_text(
	world_pos: Vector3,
	cam: Camera3D,
	text: String,
	col: Color,
	big: bool = false,
	frozen: bool = false,
	tier: int = -1,
	screen_offset: Vector2 = Vector2.ZERO,
	rot_deg: float = 0.0,
	part: bool = false
) -> void:
	if float_text_layer == null or cam == null or cam.is_position_behind(world_pos):
		return
	var sp := cam.unproject_position(world_pos) + screen_offset
	var eff_tier := tier if tier >= 0 else (2 if big else 0)

	var fsize := 18
	var outline_sz := 6
	var use_font := InkUI.title_font() # 和界面标题同一种毛笔字，哪台机器上都一样
	var top_col := col
	var bot_col := col.darkened(0.28)
	var pop_scale := 1.15
	var rise_px := 48.0
	var dur := 0.96

	match eff_tier:
		0:
			fsize = 19
			outline_sz = 6
			pop_scale = 1.10
		1:
			# 普攻 24px
			fsize = 24
			outline_sz = 7
			top_col = col
			bot_col = col.lerp(Color(0.92, 0.56, 0.14), 0.45)
			pop_scale = 1.24
			rise_px = 54.0
		2:
			# 二/三式 / 心法大回血 34px
			fsize = 34
			outline_sz = 10
			top_col = col.lerp(Color(1.0, 0.96, 0.72), 0.25)
			bot_col = col.lerp(Color(0.95, 0.38, 0.08), 0.45)
			pop_scale = 1.42
			rise_px = 64.0
			dur = 1.12
		3:
			# 绝式主伤害爆发 52px 超大金橙描边弹字!
			fsize = 52
			outline_sz = 15
			top_col = Color(1.00, 0.86, 0.24)
			bot_col = Color(0.98, 0.42, 0.06)
			pop_scale = 1.68
			rise_px = 76.0
			dur = 1.38
		4:
			# 绝式 2/3 段错峰红橙追击连爆 46px 大字!
			fsize = 46
			outline_sz = 13
			top_col = Color(1.00, 0.68, 0.18)
			bot_col = Color(0.96, 0.22, 0.08)
			pop_scale = 1.56
			rise_px = 68.0
			dur = 1.24

	var popup := StylizedDamagePopup.new(text, use_font, fsize, outline_sz, top_col, bot_col, rot_deg)
	popup.is_part = part
	popup.position = sp - popup.size * 0.5 + Vector2(0.0, -28.0)
	float_text_layer.add_child(popup)

	if frozen:
		return
	popup.scale = Vector2(pop_scale, pop_scale)
	var tw := popup.create_tween()
	_float_tweens.append(tw)
	tw.tween_property(popup, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(popup, "position:y", popup.position.y - rise_px, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(popup, "modulate:a", 0.0, 0.42).set_delay(dur - 0.42)
	tw.tween_callback(popup.queue_free)


## 多段招最后一击之前叫一声：前几段的伤害数字赶紧淡掉，免得和最后的大数叠在一起。破体、内伤这些字不动
func retire_part_numbers() -> void:
	if float_text_layer == null:
		return
	for c: Node in float_text_layer.get_children():
		if not (c is StylizedDamagePopup and c.is_part):
			continue
		var tw := c.create_tween()
		_float_tweens.append(tw)
		tw.tween_property(c, "self_modulate:a", 0.0, 0.10)
		tw.tween_callback(c.queue_free)


func clear_floating_texts() -> void:
	if overhead_layer != null:
		overhead_layer.ward_fx.clear() # 重开时别把上一局的碎片带过来
	for tw in _float_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_float_tweens.clear()
	if float_text_layer == null:
		return
	for c in float_text_layer.get_children():
		c.queue_free()


func show_result_banner(victory: bool, subtitle_text: String, title: String = "") -> void:
	result_title_lbl.text = title if title != "" else ("大捷" if victory else "落败")
	result_title_lbl.add_theme_color_override("font_color", InkUI.BRIGHT_GOLD if victory else Color("e0705a"))
	result_sub_lbl.text = subtitle_text
	result_overlay.visible = true


func hide_result_banner() -> void:
	result_overlay.visible = false


## 头顶血条下面那排小印：[字, 五行, 层数]。主角的写在左下角，头顶不重复
static func _marks_of(u: BattleUnit) -> Array:
	var out := []
	if u.is_player:
		return out
	for id: String in Statuses.ORDER:
		if Statuses.layers(u, id) > 0:
			out.append([Statuses.INFO[id]["char"], Statuses.INFO[id]["vein"], Statuses.layers(u, id)])
	if u.mianjin > 0:
		out.append(["绵", "guiyuan", u.mianjin])
	if u.pulse_locks > 0:
		out.append(["扣", "chunyang", u.pulse_locks])
	if u.raging:
		out.append(["狂", "chunyang", 1])
	if u.guiyuan > 0:
		out.append(["归", "guiyuan", u.guiyuan])
	if u.taiji > 0:
		out.append(["太", "guiyuan", u.taiji])
	if u.wuji > 0:
		out.append(["无", "guiyuan", u.wuji])
	return out
