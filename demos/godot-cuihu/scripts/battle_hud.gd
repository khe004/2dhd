class_name BattleHUD
extends CanvasLayer

# 1:1 《逸剑风云决》 (Wandering Sword p=70) Classical Wuxia Tactical Battle HUD

signal skill_clicked(index: int)
signal skill_hovered(index: int)
signal rest_pressed()
signal restart_pressed()

var _restart_buttons: Array[Control] = [] # 剧情遭遇时藏起来（重开 / 再战）
var _btn_retreat: Control = null
signal retreat_pressed()
signal auto_toggled()
signal speed_toggled()
signal dummy_mode_toggled()
signal qi_style_cycled()
signal season_cycled()
signal weather_cycled()
signal dusk_toggled()
signal encounter_cycled()


# ------------------------------------------------------------------------------
# Custom Control 1: Signature Top-Right Antique Bronze-Gold Diamond Toggle Button
# ------------------------------------------------------------------------------
class DiamondToggleBtn extends Control:
	signal clicked()
	var label_text: String = "手动"
	var active_state: bool = false
	var _hovered: bool = false
	var _font: Font = null

	func _init(p_text: String, p_font: Font) -> void:
		label_text = p_text
		_font = p_font
		custom_minimum_size = Vector2(54, 54)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func(): _hovered = true; queue_redraw())
		mouse_exited.connect(func(): _hovered = false; queue_redraw())

	func set_state(p_text: String, p_active: bool) -> void:
		label_text = p_text
		active_state = p_active
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		var pts := PackedVector2Array([
			c + Vector2(0, -r),
			c + Vector2(r, 0),
			c + Vector2(0, r),
			c + Vector2(-r, 0),
		])
		var inner_r := r - 4.0
		var inner_pts := PackedVector2Array([
			c + Vector2(0, -inner_r),
			c + Vector2(inner_r, 0),
			c + Vector2(0, inner_r),
			c + Vector2(-inner_r, 0),
		])
		var bg := Color(0.28, 0.21, 0.09, 0.94) if active_state else Color(0.08, 0.10, 0.12, 0.88)
		if _hovered:
			bg = bg.lightened(0.14)
		var border_col := Color(0.98, 0.84, 0.44, 1.0) if (active_state or _hovered) else Color(0.78, 0.63, 0.34, 0.94)
		var inner_border := Color(0.62, 0.48, 0.24, 0.85)

		draw_colored_polygon(pts, bg)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), border_col, 2.2, true)
		draw_polyline(PackedVector2Array([inner_pts[0], inner_pts[1], inner_pts[2], inner_pts[3], inner_pts[0]]), inner_border, 1.1, true)
		# Tiny bronze corner studs
		for p in pts:
			draw_circle(p, 2.2, border_col)

		var f := _font if _font != null else ThemeDB.fallback_font
		var fsize := 13
		var tsize := f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var tpos := Vector2(c.x - tsize.x * 0.5, c.y + tsize.y * 0.30)
		var tcol := Color(1.0, 0.92, 0.58) if active_state else Color(0.94, 0.90, 0.80)
		draw_string(f, tpos + Vector2(1, 1), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0, 0, 0, 0.78))
		draw_string(f, tpos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


# ------------------------------------------------------------------------------
# Custom Control 2: Skewed Black-Bordered Xuan-Paper Skill Card (6-slot Bottom Bar)
# ------------------------------------------------------------------------------
class SkewedSkillCard extends Control:
	signal card_clicked(idx: int)
	signal card_hovered(idx: int)
	signal card_unhovered(idx: int)

	var skill_index: int = 0
	var key_text: String = "1"
	var short_name: String = ""
	var icon_tex: Texture2D = null
	var cooldown: int = 0
	var can_afford: bool = true
	var is_selected: bool = false
	var learned: bool = true # false = 空招式格，只留淡淡的墨框
	var _hovered: bool = false
	var _font: Font = null

	func _init(p_idx: int, p_key: String, p_short: String, p_icon: Texture2D, p_font: Font) -> void:
		skill_index = p_idx
		key_text = p_key
		short_name = p_short
		icon_tex = p_icon
		_font = p_font
		custom_minimum_size = Vector2(72, 96)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func():
			_hovered = true
			queue_redraw()
			card_hovered.emit(skill_index)
		)
		mouse_exited.connect(func():
			_hovered = false
			queue_redraw()
			card_unhovered.emit(skill_index)
		)

	func update_card(cd: int, afford: bool, sel: bool) -> void:
		cooldown = cd
		can_afford = afford
		is_selected = sel
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			card_clicked.emit(skill_index)
			accept_event()

	func _draw() -> void:
		var lift := 0.0 if not learned else -7.0 if is_selected else (-4.0 if _hovered else 0.0)
		var skew := 6.5 # Subtle classical rightward lean matching Wandering Sword cards
		var top_y := 8.0 + lift
		var bot_y := size.y - 3.0 + lift
		var left_x := 4.0
		var right_x := size.x - 4.0

		var poly := PackedVector2Array([
			Vector2(left_x + skew, top_y),
			Vector2(right_x + skew * 0.35, top_y),
			Vector2(right_x - skew * 0.65, bot_y),
			Vector2(left_x, bot_y),
		])
		var inner_poly := PackedVector2Array([
			poly[0] + Vector2(3.0, 3.0),
			poly[1] + Vector2(-3.0, 3.0),
			poly[2] + Vector2(-3.0, -3.0),
			poly[3] + Vector2(3.0, -3.0),
		])

		if not learned:
			draw_colored_polygon(poly, Color(0.07, 0.09, 0.10, 0.34))
			draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(0.72, 0.68, 0.58, 0.30), 1.2, true)
			return

		# Drop shadow
		var shad := PackedVector2Array([poly[0] + Vector2(2, 4), poly[1] + Vector2(2, 4), poly[2] + Vector2(2, 4), poly[3] + Vector2(2, 4)])
		draw_colored_polygon(shad, Color(0.0, 0.0, 0.0, 0.50))

		# Antique Xuan-paper / ink-parchment body
		var paper_col := Color(0.92, 0.87, 0.74, 0.96) if (is_selected or _hovered) else Color(0.84, 0.79, 0.67, 0.94)
		if cooldown > 0 or not can_afford:
			paper_col = Color(0.42, 0.40, 0.36, 0.90)
		draw_colored_polygon(poly, paper_col)

		# Dark ink upper icon backdrop
		var icon_bg := PackedVector2Array([
			inner_poly[0] + Vector2(1, 1),
			inner_poly[1] + Vector2(-1, 1),
			Vector2(inner_poly[2].x + 0.5, bot_y - 22.0),
			Vector2(inner_poly[3].x + 2.5, bot_y - 22.0),
		])
		draw_colored_polygon(icon_bg, Color(0.09, 0.11, 0.13, 0.92))

		# Draw 64x64 pixel-art martial skill icon centered in card
		if icon_tex != null:
			var icon_sz := 50.0
			var cx := (poly[0].x + poly[1].x + poly[2].x + poly[3].x) * 0.25 + 1.0
			var cy := top_y + 33.0
			var rect := Rect2(cx - icon_sz * 0.5, cy - icon_sz * 0.5, icon_sz, icon_sz)
			var mod := Color(0.45, 0.45, 0.48, 0.85) if (cooldown > 0 or not can_afford) else Color.WHITE
			draw_texture_rect(icon_tex, rect, false, mod)

		# Thick ink-black outer stroke + bronze/gold inner highlight
		var outer_col := Color(0.99, 0.82, 0.32, 1.0) if is_selected else Color(0.06, 0.07, 0.08, 0.98)
		var outer_w := 2.8 if is_selected else 2.2
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), outer_col, outer_w, true)
		var rim_col := Color(1.0, 0.90, 0.48, 0.95) if (is_selected or _hovered) else Color(0.48, 0.38, 0.20, 0.78)
		draw_polyline(PackedVector2Array([inner_poly[0], inner_poly[1], inner_poly[2], inner_poly[3], inner_poly[0]]), rim_col, 1.2, true)

		# Top-left keycap badge (1-6)
		var kb := Rect2(poly[0].x - 1.0, top_y - 1.0, 17.0, 17.0)
		draw_rect(kb, Color(0.07, 0.09, 0.10, 0.94), true)
		draw_rect(kb, Color(0.84, 0.68, 0.34, 0.92), false, 1.2)
		var f := _font if _font != null else ThemeDB.fallback_font
		draw_string(f, Vector2(kb.position.x + 5.0, kb.position.y + 13.0), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.98, 0.88, 0.54))

		# Bottom Xuan-paper ribbon title (crisp dark ink on warm ivory!)
		var tsize := f.get_string_size(short_name, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
		var tx := (poly[2].x + poly[3].x) * 0.5 - tsize.x * 0.5
		var ty := bot_y - 7.0
		var title_col := Color(0.10, 0.09, 0.08, 1.0) if (cooldown == 0 and can_afford) else Color(0.82, 0.80, 0.76, 0.85)
		draw_string(f, Vector2(tx, ty), short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, title_col)

		# Cooldown / insufficient Qi dark mask + large centered numeral
		if cooldown > 0:
			draw_colored_polygon(poly, Color(0.04, 0.05, 0.07, 0.62))
			var cd_str := str(cooldown)
			var csz := f.get_string_size(cd_str, HORIZONTAL_ALIGNMENT_CENTER, -1, 30)
			var cx := (poly[0].x + poly[1].x + poly[2].x + poly[3].x) * 0.25
			var cy := (top_y + bot_y) * 0.5 + 8.0
			draw_string(f, Vector2(cx - csz.x * 0.5 + 2, cy + 2), cd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0, 0, 0, 0.95))
			draw_string(f, Vector2(cx - csz.x * 0.5, cy), cd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1.0, 0.88, 0.44, 1.0))


# ------------------------------------------------------------------------------
# Custom Control 3: Procedural 5x5 Red-Cell Mini AOE Diagram inside Skill Tooltip
# ------------------------------------------------------------------------------
class MiniAOEDiagram extends Control:
	var aoe_cells: Array = []
	var origin_xy: Array = [2, 2]
	var is_qinggong: bool = false
	var is_self: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(98, 98)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_pattern(p_aoe: Array, p_origin: Array, p_qg: bool = false, p_self: bool = false) -> void:
		aoe_cells = p_aoe
		origin_xy = p_origin
		is_qinggong = p_qg
		is_self = p_self
		queue_redraw()

	func _draw() -> void:
		var cell_sz := 16.0
		var gap := 3.0
		var total := 5.0 * cell_sz + 4.0 * gap
		var ox := (size.x - total) * 0.5
		var oy := (size.y - total) * 0.5

		# Subtle outer plate
		draw_rect(Rect2(ox - 5, oy - 5, total + 10, total + 10), Color(0.06, 0.08, 0.10, 0.85), true)
		draw_rect(Rect2(ox - 5, oy - 5, total + 10, total + 10), Color(0.62, 0.50, 0.28, 0.65), false, 1.0)

		var aoe_set := {}
		for pt in aoe_cells:
			aoe_set[Vector2i(int(pt[0]), int(pt[1]))] = true
		var orig := Vector2i(int(origin_xy[0]), int(origin_xy[1]))

		for y in range(5):
			for x in range(5):
				var r := Rect2(ox + float(x) * (cell_sz + gap), oy + float(y) * (cell_sz + gap), cell_sz, cell_sz)
				var pos := Vector2i(x, y)
				var is_aoe := aoe_set.has(pos)
				var is_orig := (pos == orig)

				if is_aoe:
					var fill := Color(0.86, 0.18, 0.16, 0.94)
					var rim := Color(1.0, 0.58, 0.42, 1.0)
					if is_qinggong:
						fill = Color(0.18, 0.72, 0.84, 0.90)
						rim = Color(0.80, 0.98, 1.0, 1.0)
					elif is_self:
						fill = Color(0.90, 0.72, 0.22, 0.94)
						rim = Color(1.0, 0.96, 0.66, 1.0)
					draw_rect(r, fill, true)
					draw_rect(r, rim, false, 1.3)
				else:
					draw_rect(r, Color(0.16, 0.20, 0.23, 0.82), true)
					draw_rect(r, Color(0.32, 0.37, 0.40, 0.65), false, 1.0)

				if is_orig:
					# Caster marker diamond in white/gold
					var c := r.position + r.size * 0.5
					var d := 4.8
					var dpts := PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])
					draw_colored_polygon(dpts, Color(0.98, 0.96, 0.86, 0.98))


# ------------------------------------------------------------------------------
# Custom Control 4: Antique Bronze-Rimmed Circle Utility Button (调息 / 重开 / 撤离)
# ------------------------------------------------------------------------------
class CircleUtilBtn extends Control:
	signal clicked()
	var title_text: String = "调息"
	var key_hint: String = "Z"
	var accent_col: Color = Color(0.84, 0.70, 0.38)
	var _hovered: bool = false
	var _font: Font = null

	func _init(p_title: String, p_key: String, p_accent: Color, p_font: Font) -> void:
		title_text = p_title
		key_hint = p_key
		accent_col = p_accent
		_font = p_font
		custom_minimum_size = Vector2(44, 44)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func(): _hovered = true; queue_redraw())
		mouse_exited.connect(func(): _hovered = false; queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		var bg := Color(0.14, 0.18, 0.19, 0.94) if _hovered else Color(0.07, 0.09, 0.11, 0.88)
		draw_circle(c + Vector2(0, 2), r, Color(0, 0, 0, 0.45))
		draw_circle(c, r, bg)
		draw_arc(c, r, 0.0, TAU, 32, accent_col if not _hovered else accent_col.lightened(0.22), 2.0, true)
		draw_arc(c, r - 3.2, 0.0, TAU, 28, Color(accent_col.r, accent_col.g, accent_col.b, 0.45), 1.0, true)

		var f := _font if _font != null else ThemeDB.fallback_font
		var ts := f.get_string_size(title_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
		draw_string(f, Vector2(c.x - ts.x * 0.5, c.y + 1.0), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.96, 0.92, 0.82))
		var ks := f.get_string_size(key_hint, HORIZONTAL_ALIGNMENT_CENTER, -1, 9)
		draw_string(f, Vector2(c.x - ks.x * 0.5, c.y + 13.0), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, accent_col)


# ------------------------------------------------------------------------------
# Custom Control 5: Right-Side Wild Splashed-Ink Brushstroke Skill Cast Banner
# (1:1 homage to 《逸剑风云决》 达摩武经 / 紫庭七元剑 vertical dry-brush ink splash)
# ------------------------------------------------------------------------------
class VerticalCalligraphyBanner extends Control:
	var skill_name: String = ""
	var accent_color: Color = Color(1.0, 0.84, 0.34)
	var _font: Font = null
	static var _shared_ink_tex: ImageTexture = null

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

	func _draw() -> void:
		if skill_name == "":
			return
		var w := size.x
		var h := size.y

		# 1. Wild organic splashed-ink brush stroke backing (zero rigid rectangular frame!)
		if _shared_ink_tex != null:
			draw_texture_rect(_shared_ink_tex, Rect2(Vector2.ZERO, Vector2(w, h)), false, Color.WHITE)

		# 2. Monumental vertical expressive white calligraphy with thick pure-black brush outline!
		var f := _font if _font != null else ThemeDB.fallback_font
		var n := skill_name.length()
		var fsize := 66 if n <= 4 else 54
		var step_y := 88.0 if n <= 4 else 72.0
		var total_h := float(n - 1) * step_y
		var start_y := (h - total_h) * 0.5 + float(fsize) * 0.30
		var jitter_x := [-4.0, 5.0, -3.0, 4.0, -2.0]

		for i in range(n):
			var ch := skill_name.substr(i, 1)
			var csz := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			var jx: float = jitter_x[i % jitter_x.size()]
			var cx := w * 0.54 - csz.x * 0.5 + jx
			var cy := start_y + float(i) * step_y
			var pos := Vector2(cx, cy)

			# Deep ink drop shadow + ultra-thick pure-black brush outline + stark white calligraphy
			draw_string_outline(f, pos + Vector2(3.5, 4.5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 19, Color(0.0, 0.0, 0.0, 0.90))
			draw_string_outline(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 16, Color(0.01, 0.01, 0.02, 1.0))
			draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.99, 0.99, 0.97, 1.0))


# ------------------------------------------------------------------------------
# Custom Control 5b: Tiered Stylized Outlined Combat Damage Popup (24px / 34px / 48-54px!)
# (Echoes 《逸剑风云决》 massive chunky gold-orange outlined multi-hit burst numbers!)
# ------------------------------------------------------------------------------
class StylizedDamagePopup extends Control:
	var text_str: String = ""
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


# ------------------------------------------------------------------------------
# Custom Control 6: Overhead Dual Thin Bars (HP + ATB) & Active White Diamond ◇
# ------------------------------------------------------------------------------
class UnitOverheadLayer extends Control:
	var entries: Array[Dictionary] = []
	var anim_t: float = 0.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		anim_t += delta
		if not entries.is_empty():
			queue_redraw()

	func _draw() -> void:
		for e in entries:
			var sp: Vector2 = e["pos"]
			var hp_r: float = clampf(float(e["hp_ratio"]), 0.0, 1.0)
			var atb_r: float = clampf(float(e["atb_ratio"]), 0.0, 1.0)
			var is_hero: bool = bool(e["is_player"])
			var is_act: bool = bool(e["is_active"])

			var bw := 58.0
			var bx := sp.x - bw * 0.5
			var by := sp.y - 18.0

			# Outer dark backing frame
			draw_rect(Rect2(bx - 1.5, by - 1.5, bw + 3.0, 12.5), Color(0.04, 0.05, 0.06, 0.84), true)
			# Top thin bar: HP (emerald for hero, crimson for dummy)
			draw_rect(Rect2(bx, by, bw, 5.5), Color(0.14, 0.16, 0.18, 0.95), true)
			var hp_col := Color(0.24, 0.84, 0.44) if is_hero else Color(0.88, 0.24, 0.20)
			draw_rect(Rect2(bx, by, bw * hp_r, 5.5), hp_col, true)
			# Bottom thin bar: ATB golden fill
			draw_rect(Rect2(bx, by + 6.5, bw, 3.2), Color(0.14, 0.14, 0.12, 0.95), true)
			draw_rect(Rect2(bx, by + 6.5, bw * atb_r, 3.2), Color(0.98, 0.80, 0.24), true)

			# Active turn white diamond pointer ◇ bobbing cleanly above head
			if is_act:
				var bob := sin(anim_t * 5.2) * 3.5
				var dc := Vector2(sp.x, by - 14.0 + bob)
				var dr := 7.2
				var dpts := PackedVector2Array([
					dc + Vector2(0, -dr),
					dc + Vector2(dr * 0.78, 0),
					dc + Vector2(0, dr),
					dc + Vector2(-dr * 0.78, 0),
				])
				draw_colored_polygon(dpts, Color(0.98, 0.99, 1.0, 0.92))
				draw_polyline(PackedVector2Array([dpts[0], dpts[1], dpts[2], dpts[3], dpts[0]]), Color(1.0, 0.88, 0.44, 0.98), 1.6, true)
				# Inner hollow cut to echo crisp ◇ glyph
				var ir := 3.2
				var ipts := PackedVector2Array([
					dc + Vector2(0, -ir),
					dc + Vector2(ir * 0.78, 0),
					dc + Vector2(0, ir),
					dc + Vector2(-ir * 0.78, 0),
				])
				draw_colored_polygon(ipts, Color(0.12, 0.20, 0.28, 0.88))


# ==============================================================================
# BattleHUD Main Controller
# ==============================================================================
var root: Control
var overhead_layer: UnitOverheadLayer
var float_text_layer: Control

# Fonts (Classical serif + brush calligraphy on macOS with graceful fallback)
var _serif_font: Font
var _calligraphy_font: Font

# Top-left battlefield info
var lbl_battle_title: Label
var lbl_battle_sub: Label

# Top-right buttons + signature bronze-gold diamonds
var btn_dummy_mode: Button
var btn_encounter: Button
var turn_order_bar: TurnOrderBar
var _stage_title: String = "翠湖演武坪"
var btn_qi_style: Button
var btn_season: Button
var btn_weather: Button
var btn_dusk: Button
var dia_auto: DiamondToggleBtn
var dia_speed: DiamondToggleBtn

# Bottom-left Hero Card
var hero_name_lbl: Label
var hero_buff_box: HBoxContainer
var hero_hp_bar: ProgressBar
var hero_hp_lbl: Label
var hero_qi_bar: ProgressBar
var hero_qi_lbl: Label
var hero_stats_lbl: Label

# Bottom-center 6 Skewed Skill Cards + Hover Deep-Ink Tooltip
var skill_cards: Array[SkewedSkillCard] = []
var tooltip_panel: PanelContainer
var tip_name_lbl: Label
var tip_tag_lbl: Label
var tip_meta_lbl: Label
var tip_desc_lbl: Label
var tip_mini_aoe: MiniAOEDiagram
var _skills_ref: Array[Dictionary] = []

# Bottom-right Dynamic Mirrored Enemy Card
var enemy_card_root: Control
var enemy_name_lbl: Label
var enemy_facing_lbl: Label
var enemy_hp_bar: ProgressBar
var enemy_hp_lbl: Label
var enemy_atb_bar: ProgressBar
var enemy_atb_lbl: Label
var enemy_preview_box: HBoxContainer
var enemy_dmg_lbl: Label
var enemy_flank_badge: Label
var enemy_portrait: TextureRect

# Right-side Vertical Calligraphy Cast Banner & Result Banner
var cast_banner: VerticalCalligraphyBanner
var _cast_tween: Tween = null
var _float_tweens: Array[Tween] = []
var result_overlay: PanelContainer
var result_title_lbl: Label
var result_sub_lbl: Label


func setup(skills: Array[Dictionary]) -> void:
	_skills_ref = skills
	_init_fonts()
	_build_ui()


func _init_fonts() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Songti SC", "STSong", "PingFang SC", "Hiragino Sans GB"])
	sf.font_weight = 600
	_serif_font = sf

	var cf := SystemFont.new()
	cf.font_names = PackedStringArray(["Xingkai SC", "Kaiti SC", "Songti SC", "STSong", "PingFang SC"])
	cf.font_weight = 900
	cf.font_italic = true
	_calligraphy_font = cf


func set_battle_visible(vis: bool) -> void:
	if root != null:
		root.visible = vis


func _build_ui() -> void:
	root = Control.new()
	root.name = "BattleHUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 0. World-projected unit overhead HP/ATB bars & active ◇ pointer
	overhead_layer = UnitOverheadLayer.new()
	overhead_layer.name = "UnitOverheadLayer"
	root.add_child(overhead_layer)

	# 0b. Outlined floating combat text container
	float_text_layer = Control.new()
	float_text_layer.name = "FloatingTextLayer"
	float_text_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	float_text_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(float_text_layer)

	_build_top_left_info()
	_build_top_right_controls()
	_build_turn_order_bar()
	_build_bottom_left_hero_card()
	_build_bottom_center_skill_bar()
	_build_utility_circle_buttons()
	_build_bottom_right_enemy_card()
	_build_skill_tooltip()
	_build_cast_and_result_banners()


func _build_top_left_info() -> void:
	var panel := PanelContainer.new()
	panel.name = "BattleTopLeftInfo"
	panel.position = Vector2(16, 14)
	panel.custom_minimum_size.x = 356.0 # 定宽：各系统字体宽窄不同，两行字都只截断、不撑宽，和行动顺序条留 18 像素
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_ink_box(Color(0.06, 0.08, 0.09, 0.66), Color(0.74, 0.60, 0.34, 0.62), 6, 12, 6))
	root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	lbl_battle_title = Label.new()
	lbl_battle_title.text = "翠湖演武坪\n回合 1 · 清风剑客 行动中"
	lbl_battle_title.add_theme_font_override("font", _serif_font)
	lbl_battle_title.add_theme_font_size_override("font_size", 15)
	lbl_battle_title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.56))
	lbl_battle_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(lbl_battle_title)

	lbl_battle_sub = Label.new()
	lbl_battle_sub.text = "WASD 移镜 · 滚轮缩放 · 左键走位/出招 · 右键取消 · X 撤离"
	lbl_battle_sub.add_theme_font_size_override("font_size", 11)
	lbl_battle_sub.add_theme_color_override("font_color", Color(0.82, 0.88, 0.86, 0.88))
	lbl_battle_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(lbl_battle_sub)


func _build_top_right_controls() -> void:
	var tr := HBoxContainer.new()
	tr.name = "BattleTopRightBar"
	tr.anchor_left = 1.0
	tr.anchor_right = 1.0
	tr.offset_left = -640
	tr.offset_right = -16
	tr.offset_top = 12
	tr.offset_bottom = 76
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_theme_constant_override("separation", 10)
	root.add_child(tr)

	# Left half of top-right: compact 2-row mode + shared season/weather/dusk/qi pills
	var pill_stack := VBoxContainer.new()
	pill_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	pill_stack.add_theme_constant_override("separation", 4)
	pill_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(pill_stack)

	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_END
	row1.add_theme_constant_override("separation", 6)
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_stack.add_child(row1)

	btn_encounter = _make_pill_btn("N 遭遇:木桩")
	btn_encounter.name = "EncounterPill"
	btn_encounter.pressed.connect(func(): encounter_cycled.emit())
	row1.add_child(btn_encounter)

	btn_dummy_mode = _make_pill_btn("演武:站桩")
	btn_dummy_mode.pressed.connect(func(): dummy_mode_toggled.emit())
	row1.add_child(btn_dummy_mode)

	btn_qi_style = _make_pill_btn("V 碧海青莲")
	btn_qi_style.pressed.connect(func(): qi_style_cycled.emit())
	row1.add_child(btn_qi_style)

	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_END
	row2.add_theme_constant_override("separation", 6)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_stack.add_child(row2)

	btn_season = _make_pill_btn("C 夏·翠荷")
	btn_season.pressed.connect(func(): season_cycled.emit())
	row2.add_child(btn_season)

	btn_weather = _make_pill_btn("T 晴·微风")
	btn_weather.pressed.connect(func(): weather_cycled.emit())
	row2.add_child(btn_weather)

	btn_dusk = _make_pill_btn("L 昼间")
	btn_dusk.pressed.connect(func(): dusk_toggled.emit())
	row2.add_child(btn_dusk)

	# Rightmost signature pair: antique bronze-gold diamond buttons 手动 / x1(x2)
	var dia_box := HBoxContainer.new()
	dia_box.alignment = BoxContainer.ALIGNMENT_CENTER
	dia_box.add_theme_constant_override("separation", 6)
	dia_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(dia_box)

	dia_auto = DiamondToggleBtn.new("手动", _serif_font)
	dia_auto.name = "DiamondAutoBtn"
	dia_auto.clicked.connect(func(): auto_toggled.emit())
	dia_box.add_child(dia_auto)

	dia_speed = DiamondToggleBtn.new("x1", _serif_font)
	dia_speed.name = "DiamondSpeedBtn"
	dia_speed.clicked.connect(func(): speed_toggled.emit())
	dia_box.add_child(dia_speed)


func _build_bottom_left_hero_card() -> void:
	var card := Control.new()
	card.name = "HeroStatusCard"
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = 14
	card.offset_right = 348
	card.offset_top = -146
	card.offset_bottom = -12
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)

	# Dark ink-slate info bar extending behind right half of diamond portrait
	var plate := PanelContainer.new()
	plate.position = Vector2(74, 24)
	plate.size = Vector2(256, 102)
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	plate.add_theme_stylebox_override("panel", _make_ink_box(Color(0.06, 0.08, 0.10, 0.86), Color(0.76, 0.62, 0.34, 0.85), 5, 52, 8))
	card.add_child(plate)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	plate.add_child(vb)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 6)
	vb.add_child(top_r)

	hero_name_lbl = Label.new()
	hero_name_lbl.text = "清风剑客"
	hero_name_lbl.add_theme_font_override("font", _serif_font)
	hero_name_lbl.add_theme_font_size_override("font_size", 15)
	hero_name_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.62))
	top_r.add_child(hero_name_lbl)

	hero_buff_box = HBoxContainer.new()
	hero_buff_box.add_theme_constant_override("separation", 4)
	top_r.add_child(hero_buff_box)

	# Orange-crimson HP bar
	var hp_holder := Control.new()
	hp_holder.custom_minimum_size = Vector2(190, 18)
	vb.add_child(hp_holder)
	hero_hp_bar = _make_styled_bar(Color(0.86, 0.30, 0.18), Color(0.15, 0.10, 0.10))
	hero_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_holder.add_child(hero_hp_bar)
	hero_hp_lbl = Label.new()
	hero_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hero_hp_lbl.add_theme_font_size_override("font_size", 11)
	hero_hp_lbl.add_theme_color_override("font_color", Color.WHITE)
	hero_hp_lbl.add_theme_constant_override("outline_size", 3)
	hero_hp_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hp_holder.add_child(hero_hp_lbl)

	# Jade-cyan Qi bar
	var qi_holder := Control.new()
	qi_holder.custom_minimum_size = Vector2(190, 16)
	vb.add_child(qi_holder)
	hero_qi_bar = _make_styled_bar(Color(0.14, 0.68, 0.84), Color(0.08, 0.14, 0.18))
	hero_qi_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	qi_holder.add_child(hero_qi_bar)
	hero_qi_lbl = Label.new()
	hero_qi_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero_qi_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_qi_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hero_qi_lbl.add_theme_font_size_override("font_size", 10)
	hero_qi_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	hero_qi_lbl.add_theme_constant_override("outline_size", 3)
	hero_qi_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	qi_holder.add_child(hero_qi_lbl)

	hero_stats_lbl = Label.new()
	hero_stats_lbl.text = "攻 148   防 58   速 135   移 4"
	hero_stats_lbl.add_theme_font_size_override("font_size", 11)
	hero_stats_lbl.add_theme_color_override("font_color", Color(0.84, 0.82, 0.72))
	vb.add_child(hero_stats_lbl)

	# Large crisp diamond swordsman portrait on top of left edge!
	var port := TextureRect.new()
	port.name = "HeroDiamondPortrait"
	port.texture = TextureLoader.load_tex("portrait_swordsman.png")
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	port.position = Vector2(0, 4)
	port.size = Vector2(124, 124)
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(port)


func _build_bottom_center_skill_bar() -> void:
	var bar := HBoxContainer.new()
	bar.name = "SkillCardsBar"
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -280
	bar.offset_right = 186
	bar.offset_top = -110
	bar.offset_bottom = -10
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)

	skill_cards.clear()
	for sk in _skills_ref:
		var idx: int = int(sk["index"])
		var tex := TextureLoader.load_tex(str(sk["icon"]))
		var c := SkewedSkillCard.new(idx, str(sk["key"]), str(sk["short_name"]), tex, _serif_font)
		c.name = "SkillCard_%d" % (idx + 1)
		c.card_clicked.connect(func(i: int): skill_clicked.emit(i))
		c.card_hovered.connect(func(i: int): skill_hovered.emit(i))
		c.card_unhovered.connect(func(_i: int): skill_hovered.emit(-1))
		bar.add_child(c)
		skill_cards.append(c)


func _build_utility_circle_buttons() -> void:
	# 品字形 3 circular buttons right next to skill cards (调息 Z / 重开 R / 撤离 X)
	var holder := Control.new()
	holder.name = "UtilityTriangleButtons"
	holder.anchor_left = 0.5
	holder.anchor_right = 0.5
	holder.anchor_top = 1.0
	holder.anchor_bottom = 1.0
	holder.offset_left = 192
	holder.offset_right = 290
	holder.offset_top = -108
	holder.offset_bottom = -12
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)

	var btn_rest := CircleUtilBtn.new("调息", "Z", Color(0.42, 0.88, 0.72), _serif_font)
	btn_rest.name = "BtnRest"
	btn_rest.position = Vector2(26, 2)
	btn_rest.size = Vector2(44, 44)
	btn_rest.clicked.connect(func(): rest_pressed.emit())
	holder.add_child(btn_rest)

	var btn_restart := CircleUtilBtn.new("重开", "R", Color(0.92, 0.76, 0.38), _serif_font)
	btn_restart.name = "BtnRestart"
	btn_restart.position = Vector2(2, 48)
	btn_restart.size = Vector2(44, 44)
	btn_restart.clicked.connect(func(): restart_pressed.emit())
	holder.add_child(btn_restart)
	_restart_buttons.append(btn_restart)

	var btn_retreat := CircleUtilBtn.new("撤离", "X", Color(0.92, 0.44, 0.36), _serif_font)
	btn_retreat.name = "BtnRetreat"
	btn_retreat.position = Vector2(50, 48)
	_btn_retreat = btn_retreat
	btn_retreat.size = Vector2(44, 44)
	btn_retreat.clicked.connect(func(): retreat_pressed.emit())
	holder.add_child(btn_retreat)


func _build_bottom_right_enemy_card() -> void:
	enemy_card_root = Control.new()
	enemy_card_root.name = "EnemyTargetCard"
	enemy_card_root.anchor_left = 1.0
	enemy_card_root.anchor_right = 1.0
	enemy_card_root.anchor_top = 1.0
	enemy_card_root.anchor_bottom = 1.0
	enemy_card_root.offset_left = -336
	enemy_card_root.offset_right = -14
	enemy_card_root.offset_top = -146
	enemy_card_root.offset_bottom = -12
	enemy_card_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_card_root.visible = false
	root.add_child(enemy_card_root)

	# Mirrored dark ink plate on left, bronze-gold diamond dummy portrait on right (generous 58px right margin!)
	var plate := PanelContainer.new()
	plate.position = Vector2(-4, 22)
	plate.size = Vector2(252, 106)
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := _make_ink_box(Color(0.08, 0.06, 0.07, 0.88), Color(0.84, 0.50, 0.32, 0.86), 5, 12, 8)
	sb.content_margin_right = 58
	plate.add_theme_stylebox_override("panel", sb)
	enemy_card_root.add_child(plate)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	plate.add_child(vb)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 6)
	vb.add_child(top_r)

	enemy_name_lbl = Label.new()
	enemy_name_lbl.text = "青木练功桩"
	enemy_name_lbl.add_theme_font_override("font", _serif_font)
	enemy_name_lbl.add_theme_font_size_override("font_size", 14)
	enemy_name_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.66))
	top_r.add_child(enemy_name_lbl)

	enemy_facing_lbl = Label.new()
	enemy_facing_lbl.text = "朝向:西←"
	enemy_facing_lbl.add_theme_font_size_override("font_size", 11)
	enemy_facing_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	top_r.add_child(enemy_facing_lbl)

	# Enemy HP bar
	var hp_h := Control.new()
	hp_h.custom_minimum_size = Vector2(180, 17)
	vb.add_child(hp_h)
	enemy_hp_bar = _make_styled_bar(Color(0.84, 0.22, 0.20), Color(0.16, 0.09, 0.09))
	enemy_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_h.add_child(enemy_hp_bar)
	enemy_hp_lbl = Label.new()
	enemy_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	enemy_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	enemy_hp_lbl.add_theme_font_size_override("font_size", 11)
	enemy_hp_lbl.add_theme_color_override("font_color", Color.WHITE)
	enemy_hp_lbl.add_theme_constant_override("outline_size", 3)
	enemy_hp_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.88))
	hp_h.add_child(enemy_hp_lbl)

	# Enemy ATB bar
	var atb_h := Control.new()
	atb_h.custom_minimum_size = Vector2(180, 13)
	vb.add_child(atb_h)
	enemy_atb_bar = _make_styled_bar(Color(0.94, 0.74, 0.20), Color(0.14, 0.12, 0.08))
	enemy_atb_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	atb_h.add_child(enemy_atb_bar)
	enemy_atb_lbl = Label.new()
	enemy_atb_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	enemy_atb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_atb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	enemy_atb_lbl.add_theme_font_size_override("font_size", 10)
	enemy_atb_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	enemy_atb_lbl.add_theme_constant_override("outline_size", 2)
	enemy_atb_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.88))
	atb_h.add_child(enemy_atb_lbl)

	# Live Damage & Flanking Preview row
	enemy_preview_box = HBoxContainer.new()
	enemy_preview_box.add_theme_constant_override("separation", 6)
	vb.add_child(enemy_preview_box)

	enemy_dmg_lbl = Label.new()
	enemy_dmg_lbl.text = "预估伤害: --"
	enemy_dmg_lbl.add_theme_font_size_override("font_size", 12)
	enemy_dmg_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.60))
	enemy_preview_box.add_child(enemy_dmg_lbl)

	enemy_flank_badge = Label.new()
	enemy_flank_badge.text = ""
	enemy_flank_badge.add_theme_font_size_override("font_size", 11)
	enemy_flank_badge.add_theme_constant_override("outline_size", 3)
	enemy_flank_badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	enemy_preview_box.add_child(enemy_flank_badge)

	# Right-aligned diamond wooden dummy portrait
	var port := TextureRect.new()
	port.name = "EnemyDiamondPortrait"
	port.texture = TextureLoader.load_tex("portrait_dummy.png")
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	port.position = Vector2(198, 4)
	port.size = Vector2(124, 124)
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_card_root.add_child(port)
	enemy_portrait = port


func _build_skill_tooltip() -> void:
	# Deep-ink martial skill tooltip card with embedded 5x5 red-cell Mini AOE Diagram!
	tooltip_panel = PanelContainer.new()
	tooltip_panel.name = "SkillHoverTooltip"
	tooltip_panel.anchor_left = 0.5
	tooltip_panel.anchor_right = 0.5
	tooltip_panel.anchor_top = 1.0
	tooltip_panel.anchor_bottom = 1.0
	tooltip_panel.offset_left = -225
	tooltip_panel.offset_right = 175
	tooltip_panel.offset_top = -254
	tooltip_panel.offset_bottom = -120
	tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_panel.add_theme_stylebox_override("panel", _make_ink_box(Color(0.06, 0.08, 0.10, 0.94), Color(0.84, 0.68, 0.36, 0.92), 6, 14, 10))
	tooltip_panel.visible = false
	root.add_child(tooltip_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	tooltip_panel.add_child(hb)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	var title_r := HBoxContainer.new()
	title_r.add_theme_constant_override("separation", 8)
	vb.add_child(title_r)

	tip_name_lbl = Label.new()
	tip_name_lbl.add_theme_font_override("font", _serif_font)
	tip_name_lbl.add_theme_font_size_override("font_size", 16)
	tip_name_lbl.add_theme_color_override("font_color", Color(0.99, 0.88, 0.52))
	title_r.add_child(tip_name_lbl)

	tip_tag_lbl = Label.new()
	tip_tag_lbl.add_theme_font_size_override("font_size", 11)
	tip_tag_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.86))
	title_r.add_child(tip_tag_lbl)

	tip_meta_lbl = Label.new()
	tip_meta_lbl.add_theme_font_size_override("font_size", 11)
	tip_meta_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72))
	vb.add_child(tip_meta_lbl)

	tip_desc_lbl = Label.new()
	tip_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_desc_lbl.add_theme_font_size_override("font_size", 12)
	tip_desc_lbl.add_theme_color_override("font_color", Color(0.92, 0.93, 0.89))
	vb.add_child(tip_desc_lbl)

	var aoe_col := VBoxContainer.new()
	aoe_col.alignment = BoxContainer.ALIGNMENT_CENTER
	aoe_col.add_theme_constant_override("separation", 2)
	hb.add_child(aoe_col)

	var aoe_cap := Label.new()
	aoe_cap.text = "招式范围"
	aoe_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aoe_cap.add_theme_font_size_override("font_size", 10)
	aoe_cap.add_theme_color_override("font_color", Color(0.84, 0.72, 0.46))
	aoe_col.add_child(aoe_cap)

	tip_mini_aoe = MiniAOEDiagram.new()
	tip_mini_aoe.name = "TooltipMiniAOEDiagram"
	aoe_col.add_child(tip_mini_aoe)


func _build_cast_and_result_banners() -> void:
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

	# Centered Classical Ink-Wash Victory / Defeat Overlay
	result_overlay = PanelContainer.new()
	result_overlay.name = "BattleResultBanner"
	result_overlay.anchor_left = 0.5
	result_overlay.anchor_right = 0.5
	result_overlay.anchor_top = 0.5
	result_overlay.anchor_bottom = 0.5
	result_overlay.offset_left = -195
	result_overlay.offset_right = 195
	result_overlay.offset_top = -95
	result_overlay.offset_bottom = 75
	result_overlay.add_theme_stylebox_override("panel", _make_ink_box(Color(0.05, 0.07, 0.08, 0.92), Color(0.92, 0.76, 0.38, 0.96), 8, 22, 16))
	result_overlay.visible = false
	root.add_child(result_overlay)

	var rv := VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 10)
	result_overlay.add_child(rv)

	result_title_lbl = Label.new()
	result_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_title_lbl.add_theme_font_override("font", _serif_font)
	result_title_lbl.add_theme_font_size_override("font_size", 28)
	result_title_lbl.add_theme_color_override("font_color", Color(0.99, 0.88, 0.48))
	rv.add_child(result_title_lbl)

	result_sub_lbl = Label.new()
	result_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_sub_lbl.add_theme_font_size_override("font_size", 14)
	result_sub_lbl.add_theme_color_override("font_color", Color(0.88, 0.91, 0.86))
	rv.add_child(result_sub_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	rv.add_child(btn_row)

	var b_again := _make_pill_btn("R 再战演武")
	b_again.pressed.connect(func(): restart_pressed.emit())
	btn_row.add_child(b_again)
	_restart_buttons.append(b_again)

	var b_back := _make_pill_btn("X 离开战场")
	b_back.pressed.connect(func(): retreat_pressed.emit())
	btn_row.add_child(b_back)


# ==============================================================================
# Live Data Binding Methods
# ==============================================================================
func update_battle_state(
	hero: BattleUnit,
	cooldowns: Array[int],
	selected_skill: int,
	round_num: int,
	status_text: String,
	auto_on: bool,
	spd_mult: float,
	counter_mode: bool,
	qi_style_label: String,
	qi_accent: Color
) -> void:
	if lbl_battle_title != null:
		lbl_battle_title.text = "%s\n回合 %d · %s" % [_stage_title, round_num, status_text]

	if dia_auto != null:
		dia_auto.set_state("自动" if auto_on else "手动", auto_on)
	if dia_speed != null:
		var fast := spd_mult >= 1.5
		dia_speed.set_state("x2" if fast else "x1", fast)
	if btn_dummy_mode != null:
		btn_dummy_mode.text = "演武:木人反击" if counter_mode else "演武:站桩切磋"
		btn_dummy_mode.add_theme_color_override("font_color", Color(1.0, 0.62, 0.42) if counter_mode else Color(0.95, 0.86, 0.56))
	if btn_qi_style != null:
		btn_qi_style.text = qi_style_label
		btn_qi_style.add_theme_color_override("font_color", qi_accent.lerp(Color.WHITE, 0.28))

	if hero != null:
		hero_hp_bar.max_value = hero.max_hp
		hero_hp_bar.value = hero.hp
		hero_hp_lbl.text = "气血  %d / %d" % [hero.hp, hero.max_hp]
		hero_qi_bar.max_value = maxf(1.0, float(hero.max_qi))
		hero_qi_bar.value = hero.qi
		hero_qi_lbl.text = "真气  %d / %d" % [hero.qi, hero.max_qi]
		hero_stats_lbl.text = "攻 %d   防 %d   速 %d   移 %d" % [hero.atk, hero.def_stat, hero.spd, hero.get_effective_move_range()]

		# Refresh Buff pills
		for child in hero_buff_box.get_children():
			child.queue_free()
		if hero.qi_buff_turns > 0:
			hero_buff_box.add_child(_make_buff_pill("真气+25%%(%d)" % hero.qi_buff_turns, qi_accent))
		if hero.qinggong_buff_turns > 0:
			hero_buff_box.add_child(_make_buff_pill("轻身+2(%d)" % hero.qinggong_buff_turns, Color(0.42, 0.94, 1.0)))

		for i in range(mini(skill_cards.size(), _skills_ref.size())):
			var cost: int = int(_skills_ref[i]["qi_cost"])
			var cd: int = cooldowns[i] if i < cooldowns.size() else 0
			skill_cards[i].update_card(cd, hero.qi >= cost, i == selected_skill)


func set_skill_learned(idx: int, learned: bool) -> void:
	if idx < skill_cards.size() and skill_cards[idx].learned != learned:
		skill_cards[idx].learned = learned
		skill_cards[idx].queue_redraw()


func set_selected_skill(idx: int) -> void:
	for i in range(skill_cards.size()):
		skill_cards[i].is_selected = (i == idx)
		skill_cards[i].queue_redraw()


func set_tooltip_skill(idx: int) -> void:
	if tooltip_panel == null:
		return
	if idx < 0 or idx >= _skills_ref.size():
		tooltip_panel.visible = false
		return
	var sk := _skills_ref[idx]
	tip_name_lbl.text = str(sk["name"])
	tip_tag_lbl.text = "【%s】" % str(sk["tag"])
	var cost_str := ("消耗 %d 真气" % int(sk["qi_cost"])) if int(sk["qi_cost"]) > 0 else ("回复 +%d 真气" % int(sk["qi_gain"]))
	var cd_str := ("调息 %d 回合" % int(sk["cd"])) if int(sk["cd"]) > 0 else "无冷却"
	var rng_str := ("射程 %d 格" % int(sk["range"])) if int(sk["range"]) > 0 else "自身"
	tip_meta_lbl.text = "%s  ·  %s  ·  %s" % [cost_str, cd_str, rng_str]
	tip_desc_lbl.text = str(sk["desc"])
	tip_mini_aoe.set_pattern(
		sk["mini_aoe"],
		sk["mini_origin"],
		str(sk["aoe_type"]) == "QINGGONG",
		str(sk["aoe_type"]) == "SELF"
	)
	tooltip_panel.visible = true


## 剧情遭遇（门派擂台、追杀）：藏起重开按钮、停用遭遇切换，只能打完或撤离
func set_story_locked(locked: bool) -> void:
	for b in _restart_buttons:
		if is_instance_valid(b):
			b.visible = not locked
	if btn_encounter != null:
		btn_encounter.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP # 不用 disabled，标签会淡得看不清
	if _btn_retreat != null:
		_btn_retreat.position.x = 26.0 if locked else 50.0 # 重开藏起后，撤离挪到调息正下方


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


func update_enemy_card(unit: BattleUnit, est: Dictionary = {}) -> void:
	if enemy_card_root == null:
		return
	if unit == null or not unit.is_alive:
		enemy_card_root.visible = false
		return
	enemy_card_root.visible = true
	enemy_name_lbl.text = unit.unit_name
	if enemy_portrait != null:
		var pfile := resolve_enemy_portrait_file(unit.unit_kind, unit.sprite_variant)
		enemy_portrait.texture = TextureLoader.load_tex(pfile)
	enemy_facing_lbl.text = "朝向:%s" % BattleUnit.facing_dir_to_cn(unit.facing_dir)
	enemy_hp_bar.max_value = unit.max_hp
	enemy_hp_bar.value = unit.hp
	enemy_hp_lbl.text = "气血  %d / %d" % [unit.hp, unit.max_hp]
	enemy_atb_bar.max_value = BattleUnit.ATB_MAX
	enemy_atb_bar.value = unit.atb
	enemy_atb_lbl.text = "集气  %d%%" % int(round((unit.atb / BattleUnit.ATB_MAX) * 100.0))

	if est.has("damage") and int(est["damage"]) > 0:
		enemy_dmg_lbl.text = "预估伤害: %d" % int(est["damage"])
		var rel: Dictionary = est.get("relation", {})
		var rtype := str(rel.get("type", "FRONT"))
		if rtype == "BACK":
			enemy_flank_badge.text = "【背击 +30%】"
			enemy_flank_badge.add_theme_color_override("font_color", Color(1.0, 0.34, 0.24))
		elif rtype == "SIDE":
			enemy_flank_badge.text = "【侧击 +15%】"
			enemy_flank_badge.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24))
		elif bool(est.get("guarded", false)):
			enemy_flank_badge.text = "正面 · 架招减伤 35%"
			enemy_flank_badge.add_theme_color_override("font_color", Color(0.62, 0.78, 0.96))
		else:
			enemy_flank_badge.text = "正面 100%"
			enemy_flank_badge.add_theme_color_override("font_color", Color(0.78, 0.84, 0.86))
	else:
		enemy_dmg_lbl.text = "防 %d  ·  速 %d" % [unit.def_stat, unit.spd]
		enemy_flank_badge.text = ("铁臂架招(%d)" % unit.guard_turns) if unit.guard_turns > 0 else unit.subtitle
		enemy_flank_badge.add_theme_color_override("font_color", Color(0.84, 0.78, 0.62))


func _build_turn_order_bar() -> void:
	turn_order_bar = TurnOrderBar.new()
	turn_order_bar.name = "TurnOrderBar"
	turn_order_bar.font = _serif_font
	turn_order_bar.anchor_left = 0.5
	turn_order_bar.anchor_right = 0.5
	turn_order_bar.offset_left = -TurnOrderBar.BAR_W * 0.5
	turn_order_bar.offset_right = TurnOrderBar.BAR_W * 0.5
	turn_order_bar.offset_top = 10 # 贴着顶边，把下面让给棋盘北边几行
	turn_order_bar.offset_bottom = 10 + TurnOrderBar.BAR_H
	turn_order_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(turn_order_bar)


## 顶部行动顺序条：按 BattleManager.compute_turn_order() 的预测顺序画头像
func update_turn_order(order: Array[BattleUnit], active: BattleUnit) -> void:
	if turn_order_bar == null:
		return
	var entries: Array[Dictionary] = []
	for u in order:
		entries.append({
			"id": u.unit_id,
			"name": u.get_short_name(),
			"tex": u.get_portrait_texture(),
			"is_player": u.is_player,
			"is_active": u == active,
			"guard": u.guard_turns > 0,
		})
	turn_order_bar.entries = entries
	turn_order_bar.queue_redraw()


func set_encounter_info(stage_title: String, encounter_label: String, is_bandits: bool) -> void:
	_stage_title = stage_title
	if btn_encounter != null:
		btn_encounter.text = encounter_label
		btn_encounter.add_theme_color_override("font_color", Color(1.0, 0.58, 0.42) if is_bandits else Color(0.95, 0.86, 0.56))
	if btn_dummy_mode != null:
		btn_dummy_mode.visible = not is_bandits


func sync_atmosphere_labels(season_txt: String, weather_txt: String, is_dusk: bool) -> void:
	if btn_season != null:
		btn_season.text = season_txt
	if btn_weather != null:
		btn_weather.text = weather_txt
	if btn_dusk != null:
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
		var sp := cam.unproject_position(wp)
		arr.append({
			"pos": sp,
			"hp_ratio": float(u.hp) / maxf(1.0, float(u.max_hp)),
			"atb_ratio": u.atb / BattleUnit.ATB_MAX,
			"is_player": u.is_player,
			"is_active": u == active,
		})
	overhead_layer.entries = arr
	overhead_layer.queue_redraw()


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
	rot_deg: float = 0.0
) -> void:
	if float_text_layer == null or cam == null or cam.is_position_behind(world_pos):
		return
	var sp := cam.unproject_position(world_pos) + screen_offset
	var eff_tier := tier if tier >= 0 else (2 if big else 0)

	var fsize := 18
	var outline_sz := 6
	var use_font := _serif_font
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
			use_font = _calligraphy_font
			top_col = col.lerp(Color(1.0, 0.96, 0.72), 0.25)
			bot_col = col.lerp(Color(0.95, 0.38, 0.08), 0.45)
			pop_scale = 1.42
			rise_px = 64.0
			dur = 1.12
		3:
			# 绝式主伤害爆发 52px 超大金橙描边弹字!
			fsize = 52
			outline_sz = 15
			use_font = _calligraphy_font
			top_col = Color(1.00, 0.86, 0.24)
			bot_col = Color(0.98, 0.42, 0.06)
			pop_scale = 1.68
			rise_px = 76.0
			dur = 1.38
		4:
			# 绝式 2/3 段错峰红橙追击连爆 46px 大字!
			fsize = 46
			outline_sz = 13
			use_font = _calligraphy_font
			top_col = Color(1.00, 0.68, 0.18)
			bot_col = Color(0.96, 0.22, 0.08)
			pop_scale = 1.56
			rise_px = 68.0
			dur = 1.24

	var popup := StylizedDamagePopup.new(text, use_font, fsize, outline_sz, top_col, bot_col, rot_deg)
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


func clear_floating_texts() -> void:
	for tw in _float_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_float_tweens.clear()
	if float_text_layer == null:
		return
	for c in float_text_layer.get_children():
		c.queue_free()


func show_result_banner(victory: bool, subtitle_text: String) -> void:
	if result_overlay == null:
		return
	result_title_lbl.text = "演武大捷" if victory else "演武落败"
	result_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44) if victory else Color(0.95, 0.44, 0.38))
	result_sub_lbl.text = subtitle_text
	result_overlay.visible = true


func hide_result_banner() -> void:
	if result_overlay != null:
		result_overlay.visible = false


# ==============================================================================
# Style Helpers
# ==============================================================================
func _make_ink_box(bg: Color, border: Color, rad: int = 5, pad_x: int = 10, pad_y: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _make_pill_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", Color(0.90, 0.91, 0.86))
	b.add_theme_stylebox_override("normal", _make_ink_box(Color(0.07, 0.10, 0.11, 0.78), Color(0.70, 0.56, 0.34, 0.72), 4, 8, 3))
	b.add_theme_stylebox_override("hover", _make_ink_box(Color(0.14, 0.19, 0.20, 0.92), Color(0.96, 0.80, 0.44, 0.95), 4, 8, 3))
	b.add_theme_stylebox_override("pressed", _make_ink_box(Color(0.20, 0.25, 0.24, 0.95), Color(1.0, 0.86, 0.50, 1.0), 4, 8, 3))
	return b


func _make_styled_bar(fill_col: Color, bg_col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s_bg := StyleBoxFlat.new()
	s_bg.bg_color = bg_col
	s_bg.border_color = Color(0.42, 0.35, 0.22, 0.75)
	s_bg.set_border_width_all(1)
	s_bg.set_corner_radius_all(3)
	var s_fill := StyleBoxFlat.new()
	s_fill.bg_color = fill_col
	s_fill.set_corner_radius_all(2)
	pb.add_theme_stylebox_override("background", s_bg)
	pb.add_theme_stylebox_override("fill", s_fill)
	return pb


func _make_buff_pill(text: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := _make_ink_box(Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.90), Color(col.r, col.g, col.b, 0.92), 4, 5, 1)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.35))
	p.add_child(l)
	return p
