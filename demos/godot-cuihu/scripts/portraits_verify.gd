class_name PortraitsVerify
extends RefCounted

## 看板 #46 自动化无头门禁与 1280×720 实机双背景/模拟对话框展板抓拍：
##   --verify-portraits
##   --capture-portraits=<png>,<dark_ink|xuan_paper|dialogue_mock|crops>
##
## 说明：
##   - 完全独立于现行对话框 / HUD 代码（绝不修改 dialogue_quest_manager.gd 或 hud.gd）。
##   - 校验主角与武当 4 主要人物共 5 套 768×1024 (3:4) 透明底国风工笔水墨半身立绘母版：
##     1) catalog JSON 完整字段与锚点裁切（safe_bust_crop / dialogue_crop / sheet_panel_crop / avatar_crop）
##     2) Godot 加载、精确尺寸 768×1024、单文件严控 < 2MB
##     3) .png.import 无损无 mipmap（compress/mode=0、mipmaps/generate=false、detect_3d/compress_to=0）
##     4) 透明背景洁净（全透明像素 RGB=0、四角透明、抗锯齿连续 Alpha 非粗糙二值）
##     5) 零品红溢边残留（与 process_portraits.py 一致）
##     6) 底部腰腹柔和渐隐收口（最底 2 行 alpha <= 8）
##     7) 头顶留白约 10% 与 5 人眼线统一对齐 y≈0.28（跨角色偏差 <= 0.03）

const CATALOG_PATH := "res://data/character_portraits_catalog.json"
const TEX_DIR := "res://assets/textures/portraits/"
const EXPECTED_IDS := [
	"hero_swordsman",
	"npc_wudang_qingxu",
	"npc_wudang_song",
	"npc_wudang_songhe",
	"npc_wudang_disciple",
]
const MASTER_W := 768
const MASTER_H := 1024
const MAX_FILE_BYTES := 2097152
const MIN_FILE_BYTES := 20480
const TARGET_HEAD_TOP := 0.10
const TARGET_EYE_Y := 0.28


static func _is_magenta_pixel(c: Color) -> bool:
	var r := c.r * 255.0
	var g := c.g * 255.0
	var b := c.b * 255.0
	if r > 200.0 and g < 65.0 and b > 200.0:
		return true
	var excess_m := minf(r, b) - g
	return excess_m > 70.0 and r > 135.0 and b > 135.0 and absf(r - b) < 110.0


static func _check_import_file(path: String) -> Array[String]:
	var errs: Array[String] = []
	if not FileAccess.file_exists(path):
		errs.append("missing:" + path)
		return errs
	var txt := FileAccess.get_file_as_string(path)
	if not txt.contains("compress/mode=0"):
		errs.append("compress_not_lossless")
	if not txt.contains("mipmaps/generate=false"):
		errs.append("mipmaps_enabled")
	if not txt.contains("detect_3d/compress_to=0"):
		errs.append("detect_3d_compress_enabled")
	if not txt.contains("compress/normal_map=0"):
		errs.append("bad_normal_map_flag")
	return errs


static func _check_crop_rect(val: Variant, require_eye_inside: bool, eye_y: float) -> bool:
	if typeof(val) != TYPE_ARRAY:
		return false
	var arr: Array = val
	if arr.size() != 4:
		return false
	var x := float(arr[0])
	var y := float(arr[1])
	var w := float(arr[2])
	var h := float(arr[3])
	if x < -0.001 or y < -0.001 or w <= 0.05 or h <= 0.05:
		return false
	if x + w > 1.001 or y + h > 1.001:
		return false
	if require_eye_inside:
		var rel := (eye_y - y) / h
		if rel < 0.12 or rel > 0.65:
			return false
	return true


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[PORTRAITS_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[PORTRAITS_FAIL] " + msg)
			failures.append(msg)

	check.call(FileAccess.file_exists(CATALOG_PATH), "catalog_exists", CATALOG_PATH)
	if not FileAccess.file_exists(CATALOG_PATH):
		_finish(tree, failures, int(stats["passed"]))
		return

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	var schema_ok: bool = (
		typeof(parsed) == TYPE_DICTIONARY
		and int((parsed as Dictionary).get("schema_version", 0)) == 1
	)
	check.call(schema_ok, "catalog_schema_v1")
	if not schema_ok:
		_finish(tree, failures, int(stats["passed"]))
		return

	var cat: Dictionary = parsed
	var ms: Array = cat.get("master_size", [])
	check.call(
		ms.size() == 2 and int(ms[0]) == MASTER_W and int(ms[1]) == MASTER_H,
		"catalog_master_size_768x1024",
		str(ms)
	)

	var entries: Array = cat.get("portraits", [])
	check.call(entries.size() == EXPECTED_IDS.size(), "catalog_has_5_portraits", "count=%d" % entries.size())

	var by_id := {}
	for ev in entries:
		if typeof(ev) == TYPE_DICTIONARY:
			var d: Dictionary = ev
			by_id[str(d.get("id", ""))] = d

	var eye_ys: Array[float] = []
	for cid in EXPECTED_IDS:
		check.call(by_id.has(cid), "%s_in_catalog" % cid)
		if not by_id.has(cid):
			continue
		var e: Dictionary = by_id[cid]
		var fname := str(e.get("file", ""))
		var res_path := TEX_DIR + fname
		var abs_path := ProjectSettings.globalize_path(res_path)

		# 1. File size (< 2 MB) & .png.import
		var fsize := 0
		if FileAccess.file_exists(res_path):
			var f := FileAccess.open(res_path, FileAccess.READ)
			if f != null:
				fsize = f.get_length()
				f.close()
		check.call(
			fsize > MIN_FILE_BYTES and fsize < MAX_FILE_BYTES,
			"%s_file_size_under_2mb" % cid,
			"bytes=%d (%.1f KB)" % [fsize, float(fsize) / 1024.0]
		)

		var imp_errs := _check_import_file(res_path + ".import")
		check.call(imp_errs.is_empty(), "%s_lossless_no_mipmap_import" % cid, str(imp_errs))

		# 2. Godot texture load & exact dimensions
		var tex: Texture2D = load(res_path) as Texture2D
		check.call(
			tex != null and tex.get_width() == MASTER_W and tex.get_height() == MASTER_H,
			"%s_texture_768x1024" % cid,
			str(Vector2i(tex.get_width(), tex.get_height()) if tex else Vector2i.ZERO)
		)

		# 3. Raw pixel QA
		var img := Image.load_from_file(abs_path)
		if img == null or img.get_width() != MASTER_W or img.get_height() != MASTER_H:
			check.call(false, "%s_raw_image_readable" % cid, abs_path)
			continue

		var mag_px := 0
		var nz_tr_rgb := 0
		var semi_aa := 0
		var opaque_px := 0
		var bottom_max_a := 0
		var corner_max_a := 0

		for y in range(MASTER_H):
			for x in range(MASTER_W):
				var c := img.get_pixel(x, y)
				var a255 := roundi(c.a * 255.0)
				if a255 == 0:
					if roundi(c.r * 255.0) != 0 or roundi(c.g * 255.0) != 0 or roundi(c.b * 255.0) != 0:
						nz_tr_rgb += 1
				else:
					if a255 < 255:
						semi_aa += 1
					if a255 >= 128:
						opaque_px += 1
					if a255 >= 13 and _is_magenta_pixel(c):
						mag_px += 1
				if y >= MASTER_H - 2 and a255 > bottom_max_a:
					bottom_max_a = a255
				if y < 8 and (x < 8 or x >= MASTER_W - 8) and a255 > corner_max_a:
					corner_max_a = a255

		var opaque_ratio := float(opaque_px) / float(MASTER_W * MASTER_H)
		check.call(mag_px == 0, "%s_zero_magenta_fringe" % cid, "mag=%d" % mag_px)
		check.call(nz_tr_rgb == 0 and corner_max_a == 0, "%s_clean_transparent_bg" % cid, "nz_tr=%d corner_a=%d" % [nz_tr_rgb, corner_max_a])
		check.call(semi_aa >= 200 and bottom_max_a <= 8, "%s_soft_aa_and_bottom_fade" % cid, "aa=%d bot_a=%d" % [semi_aa, bottom_max_a])
		check.call(opaque_ratio >= 0.20 and opaque_ratio <= 0.80, "%s_opaque_coverage" % cid, "ratio=%.3f" % opaque_ratio)

		# 4. Framing anchors
		var head_top_y := float(e.get("head_top_y", -1.0))
		var eye_y := float(e.get("eye_y", -1.0))
		eye_ys.append(eye_y)
		check.call(head_top_y >= 0.05 and head_top_y <= 0.16, "%s_head_top_margin" % cid, "head_top=%.3f" % head_top_y)
		check.call(eye_y >= 0.24 and eye_y <= 0.32, "%s_eye_line_028" % cid, "eye_y=%.3f" % eye_y)

		var crops_ok := (
			_check_crop_rect(e.get("safe_bust_crop"), true, eye_y)
			and _check_crop_rect(e.get("dialogue_crop"), true, eye_y)
			and _check_crop_rect(e.get("sheet_panel_crop"), true, eye_y)
			and _check_crop_rect(e.get("avatar_crop"), true, eye_y)
		)
		check.call(crops_ok, "%s_crop_anchors_valid" % cid)

	# 5. Cross-character eye-line alignment
	if eye_ys.size() == EXPECTED_IDS.size():
		var ey_min := eye_ys[0]
		var ey_max := eye_ys[0]
		for v in eye_ys:
			ey_min = minf(ey_min, v)
			ey_max = maxf(ey_max, v)
		var spread := ey_max - ey_min
		check.call(spread <= 0.03, "cross_character_eye_alignment", "spread=%.4f min=%.3f max=%.3f" % [spread, ey_min, ey_max])

	_finish(tree, failures, int(stats["passed"]))


static func _finish(tree: SceneTree, failures: Array[String], passed: int) -> void:
	if failures.is_empty():
		print("[PORTRAITS_VERIFY_PASS] All %d portraits checks passed!" % passed)
		await tree.process_frame
		tree.quit(0)
	else:
		for f in failures:
			push_error("[PORTRAITS_VERIFY_FAIL] " + f)
		print("[PORTRAITS_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), passed])
		await tree.process_frame
		tree.quit(1)


## ---------------------------------------------------------------------------
## 1280×720 实机展板抓拍（纯独立叠加 CanvasLayer，不修改现行对话框/HUD 代码）
## ---------------------------------------------------------------------------
static func _make_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	return f


static func _make_style(bg: Color, border: Color, bw: int = 1, radius: int = 4) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.border_width_left = bw
	st.border_width_right = bw
	st.border_width_top = bw
	st.border_width_bottom = bw
	st.corner_radius_top_left = radius
	st.corner_radius_top_right = radius
	st.corner_radius_bottom_left = radius
	st.corner_radius_bottom_right = radius
	return st


static func _load_catalog_entries() -> Array:
	if not FileAccess.file_exists(CATALOG_PATH):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	return (parsed as Dictionary).get("portraits", [])


static func _add_label(parent: Control, text: String, pos: Vector2, size: Vector2, font: Font, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.size = size
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	return lbl


static func _make_cropped_texture(full_tex: Texture2D, norm_rect: Array) -> Texture2D:
	if full_tex == null or norm_rect.size() != 4:
		return full_tex
	var at := AtlasTexture.new()
	at.atlas = full_tex
	var fw := float(full_tex.get_width())
	var fh := float(full_tex.get_height())
	at.region = Rect2(
		float(norm_rect[0]) * fw,
		float(norm_rect[1]) * fh,
		float(norm_rect[2]) * fw,
		float(norm_rect[3]) * fh
	)
	return at


static func setup_capture(main_node: Node3D, view_mode: String) -> void:
	# Hide exploration HUD clutter solely for clean showcase screenshot
	if main_node.hud != null and main_node.hud.root_panel != null:
		main_node.hud.root_panel.visible = false
	if main_node.dialogue_quest_manager != null and main_node.dialogue_quest_manager.ui_layer != null:
		main_node.dialogue_quest_manager.ui_layer.visible = false
	elif main_node.dialogue_quest_manager != null and main_node.dialogue_quest_manager.toast_panel != null:
		main_node.dialogue_quest_manager.toast_panel.visible = false

	var layer := CanvasLayer.new()
	layer.name = "PortraitShowcaseLayer"
	layer.layer = 60
	main_node.add_child(layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var font := _make_font()
	var entries := _load_catalog_entries()

	if view_mode == "dark_ink" or view_mode == "xuan_paper":
		_build_lineup_board(root, font, entries, view_mode == "dark_ink")
	elif view_mode == "dialogue_mock":
		_build_dialogue_mock_board(main_node, root, font, entries)
	elif view_mode == "crops":
		_build_crops_board(root, font, entries)
	else:
		_build_lineup_board(root, font, entries, true)


static func _build_lineup_board(root: Control, font: Font, entries: Array, is_dark: bool) -> void:
	var bg_col := Color(0.075, 0.095, 0.110, 1.0) if is_dark else Color(0.937, 0.898, 0.812, 1.0)
	var card_bg := Color(0.105, 0.132, 0.150, 0.82) if is_dark else Color(0.965, 0.937, 0.875, 0.82)
	var border_col := Color(0.76, 0.62, 0.36, 0.55) if is_dark else Color(0.28, 0.24, 0.20, 0.45)
	var title_col := Color(0.95, 0.90, 0.78) if is_dark else Color(0.15, 0.13, 0.11)
	var sub_col := Color(0.72, 0.76, 0.76) if is_dark else Color(0.36, 0.33, 0.28)
	var eye_line_col := Color(0.30, 0.82, 0.86, 0.80) if is_dark else Color(0.12, 0.48, 0.55, 0.75)
	var head_line_col := Color(0.86, 0.68, 0.32, 0.70) if is_dark else Color(0.68, 0.42, 0.14, 0.70)

	var bg := ColorRect.new()
	bg.color = bg_col
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	# Outer ornamental frame
	var frame := Panel.new()
	frame.position = Vector2(18, 16)
	frame.size = Vector2(1244, 688)
	frame.add_theme_stylebox_override("panel", _make_style(Color(0, 0, 0, 0), border_col, 2, 6))
	root.add_child(frame)

	var mode_tag := "深水墨背景 (#13181C)" if is_dark else "宣纸底背景 (#EFE5CF)"
	_add_label(
		root,
		"任务 #46 · 人物半身立绘母版验收展板 — %s" % mode_tag,
		Vector2(40, 28), Vector2(900, 34), font, 22, title_col, HORIZONTAL_ALIGNMENT_LEFT
	)
	_add_label(
		root,
		"规格：768×1024 (3:4) | 头顶留白≈10% (金线) | 眼线统一 y≈0.28 (青线) | 无品红溢边 / 底部柔和渐隐",
		Vector2(40, 62), Vector2(1180, 22), font, 14, sub_col, HORIZONTAL_ALIGNMENT_LEFT
	)

	var card_w := 218.0
	var card_h := 291.0
	var gap := 12.0
	var total_w := card_w * 5.0 + gap * 4.0
	var start_x := 96.0
	var start_y := 136.0

	for i in range(min(entries.size(), 5)):
		var e: Dictionary = entries[i]
		var cx := start_x + float(i) * (card_w + gap)
		var card := Panel.new()
		card.position = Vector2(cx, start_y)
		card.size = Vector2(card_w, card_h)
		card.add_theme_stylebox_override("panel", _make_style(card_bg, border_col, 1, 4))
		root.add_child(card)

		var tex: Texture2D = load(TEX_DIR + str(e.get("file", ""))) as Texture2D
		var tr := TextureRect.new()
		tr.position = Vector2(cx, start_y)
		tr.size = Vector2(card_w, card_h)
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root.add_child(tr)

		# Plaque below portrait
		var pq := Panel.new()
		pq.position = Vector2(cx, start_y + card_h + 14)
		pq.size = Vector2(card_w, 108)
		pq.add_theme_stylebox_override("panel", _make_style(card_bg, border_col, 1, 4))
		root.add_child(pq)

		_add_label(root, str(e.get("name", "")), Vector2(cx, start_y + card_h + 24), Vector2(card_w, 28), font, 20, title_col)
		_add_label(root, "%s · %s" % [str(e.get("faction_label", "")), str(e.get("title", ""))], Vector2(cx, start_y + card_h + 54), Vector2(card_w, 20), font, 13, sub_col)
		var qa: Dictionary = e.get("qa", {})
		_add_label(
			root,
			"eye=%.3f | top=%.3f | %.0f KB" % [float(e.get("eye_y", 0.0)), float(e.get("head_top_y", 0.0)), float(qa.get("file_kb", 0.0))],
			Vector2(cx, start_y + card_h + 76), Vector2(card_w, 20), font, 12, sub_col
		)
		_add_label(
			root,
			"品红=%d | 底α=%d | AA=%d" % [int(qa.get("magenta_fringe_px", 0)), int(qa.get("bottom_2rows_max_alpha", 0)), int(qa.get("semi_transparent_aa_px", 0))],
			Vector2(cx, start_y + card_h + 96), Vector2(card_w, 20), font, 11, sub_col
		)

	# Full-width horizontal ruler guides across all 5 portraits
	var hy := start_y + card_h * TARGET_HEAD_TOP
	var ey := start_y + card_h * TARGET_EYE_Y
	for dx in range(int(start_x) - 10, int(start_x + total_w) + 10, 14):
		var seg_h := ColorRect.new()
		seg_h.color = head_line_col
		seg_h.position = Vector2(float(dx), hy)
		seg_h.size = Vector2(8, 1)
		root.add_child(seg_h)

		var seg_e := ColorRect.new()
		seg_e.color = eye_line_col
		seg_e.position = Vector2(float(dx), ey)
		seg_e.size = Vector2(8, 2)
		root.add_child(seg_e)

	_add_label(root, "top 0.10", Vector2(24, hy - 10), Vector2(64, 20), font, 12, head_line_col, HORIZONTAL_ALIGNMENT_RIGHT)
	_add_label(root, "eye 0.28", Vector2(24, ey - 10), Vector2(64, 20), font, 12, eye_line_col, HORIZONTAL_ALIGNMENT_RIGHT)

	# Footer mini 1:1 HUD avatar preview strip (verifies avatar_crop usability for #37)
	var strip_y := 580.0
	_add_label(root, "左上角 HUD 头像裁切预览（avatar_crop 1:1，供 #37 定稿）", Vector2(start_x, strip_y), Vector2(500, 22), font, 13, sub_col, HORIZONTAL_ALIGNMENT_LEFT)
	for i in range(min(entries.size(), 5)):
		var e: Dictionary = entries[i]
		var ax := start_x + float(i) * 92.0
		var av_bg := Panel.new()
		av_bg.position = Vector2(ax, strip_y + 26)
		av_bg.size = Vector2(72, 72)
		av_bg.add_theme_stylebox_override("panel", _make_style(card_bg, border_col, 2, 36))
		root.add_child(av_bg)
		var tex: Texture2D = load(TEX_DIR + str(e.get("file", ""))) as Texture2D
		var av_tr := TextureRect.new()
		av_tr.position = Vector2(ax + 4, strip_y + 30)
		av_tr.size = Vector2(64, 64)
		av_tr.texture = _make_cropped_texture(tex, e.get("avatar_crop", []))
		av_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av_tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root.add_child(av_tr)

	_add_label(
		root,
		"注：独立脚本 portraits_verify.gd 生成，未改现行对话框 / HUD 代码；待 #37 确认尺寸与构图。",
		Vector2(start_x + 400, strip_y + 52), Vector2(total_w - 412, 26), font, 12, sub_col, HORIZONTAL_ALIGNMENT_RIGHT
	)


static func _build_dialogue_mock_board(main_node: Node3D, root: Control, font: Font, entries: Array) -> void:
	# Position live 3D Cuihu camera to a scenic sunlit background
	main_node._on_preset_selected(0)
	main_node._apply_lighting_preset(false)
	main_node.cam_cur_pos = Vector3(2.8, 3.6, 9.8)
	main_node.cam_cur_target = Vector3(0.2, 1.4, -0.5)
	main_node.cam_cur_fov = 26.5
	main_node._apply_camera_immediate()

	# Top watermark ribbon
	var wm := Panel.new()
	wm.position = Vector2(24, 18)
	wm.size = Vector2(600, 42)
	wm.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.12, 0.86), Color(0.80, 0.66, 0.36, 0.80), 1, 4))
	root.add_child(wm)
	_add_label(
		root,
		"模拟水墨对话框立绘预览 · 仅作 #46 构图验收（未改现行对话框 / HUD）",
		Vector2(38, 24), Vector2(572, 30), font, 15, Color(0.95, 0.90, 0.78), HORIZONTAL_ALIGNMENT_LEFT
	)

	# Find Qingxu as featured speaker & Hero as right-side subtle counterpart
	var by_id := {}
	for ev in entries:
		if typeof(ev) == TYPE_DICTIONARY:
			by_id[(ev as Dictionary)["id"]] = ev

	var speaker: Dictionary = by_id.get("npc_wudang_qingxu", entries[0] if not entries.is_empty() else {})
	var hero: Dictionary = by_id.get("hero_swordsman", entries[0] if not entries.is_empty() else {})

	# Right-side protagonist bust preview (mirrored to face speaker, slightly dimmed while listening)
	if not hero.is_empty():
		var h_tex: Texture2D = load(TEX_DIR + str(hero.get("file", ""))) as Texture2D
		var h_tr := TextureRect.new()
		h_tr.position = Vector2(900, 128)
		h_tr.size = Vector2(330, 440)
		h_tr.texture = h_tex
		h_tr.flip_h = str(hero.get("facing", "")) == "three_quarter_right" # 站右边，脸要朝左
		h_tr.modulate = Color(0.86, 0.86, 0.88, 0.94)
		h_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h_tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root.add_child(h_tr)

	# Left-side active speaker bust rising gracefully above ink-wash dialogue panel
	if not speaker.is_empty():
		var s_tex: Texture2D = load(TEX_DIR + str(speaker.get("file", ""))) as Texture2D
		var s_tr := TextureRect.new()
		s_tr.position = Vector2(46, 108)
		s_tr.size = Vector2(360, 480)
		s_tr.texture = s_tex
		s_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s_tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root.add_child(s_tr)

	# Simulated bottom ink-wash dialogue box
	var dlg := Panel.new()
	dlg.position = Vector2(36, 486)
	dlg.size = Vector2(1208, 206)
	dlg.add_theme_stylebox_override("panel", _make_style(Color(0.075, 0.095, 0.110, 0.90), Color(0.78, 0.63, 0.36, 0.85), 2, 6))
	root.add_child(dlg)

	# Name plaque overlapping box top-left
	var np := Panel.new()
	np.position = Vector2(368, 464)
	np.size = Vector2(216, 42)
	np.add_theme_stylebox_override("panel", _make_style(Color(0.11, 0.15, 0.16, 0.96), Color(0.84, 0.68, 0.36, 0.92), 2, 4))
	root.add_child(np)
	_add_label(root, "%s · %s" % [str(speaker.get("name", "清虚道长")), str(speaker.get("title", "武当掌教"))], Vector2(374, 468), Vector2(204, 34), font, 17, Color(0.97, 0.92, 0.80))

	_add_label(
		root,
		"「修道如登山，一步一步来。你既入我武当山门，便须先守心持正。\n　此图用于校验 768×1024 半身立绘压框效果、边缘去品红净度与底部渐隐收口。」",
		Vector2(380, 520), Vector2(650, 88), font, 20, Color(0.94, 0.91, 0.84), HORIZONTAL_ALIGNMENT_LEFT
	)

	# Mock choice pills
	var choices := ["1. 弟子谨记掌教教诲", "2. 请教今日太极桩要诀", "3. 告退"]
	for i in range(choices.size()):
		var cy := 616.0 + float(i) * 0.0
		var cx := 380.0 + float(i) * 238.0
		var ch_p := Panel.new()
		ch_p.position = Vector2(cx, cy)
		ch_p.size = Vector2(226, 42)
		ch_p.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.18, 0.19, 0.92), Color(0.70, 0.57, 0.34, 0.72), 1, 4))
		root.add_child(ch_p)
		_add_label(root, choices[i], Vector2(cx + 8, cy + 4), Vector2(210, 34), font, 14, Color(0.93, 0.88, 0.76))

	# Small top-right comparison strip of all 5 dialogue_crop thumbnails
	var strip_bg := Panel.new()
	strip_bg.position = Vector2(666, 18)
	strip_bg.size = Vector2(590, 96)
	strip_bg.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.12, 0.82), Color(0.76, 0.62, 0.36, 0.65), 1, 4))
	root.add_child(strip_bg)
	_add_label(root, "5 人 dialogue_crop 框内裁切对比：", Vector2(678, 22), Vector2(300, 18), font, 12, Color(0.86, 0.80, 0.68), HORIZONTAL_ALIGNMENT_LEFT)
	for i in range(min(entries.size(), 5)):
		var e: Dictionary = entries[i]
		var tx := 678.0 + float(i) * 114.0
		var tex: Texture2D = load(TEX_DIR + str(e.get("file", ""))) as Texture2D
		var tr := TextureRect.new()
		tr.position = Vector2(tx, 42)
		tr.size = Vector2(62, 62)
		tr.texture = _make_cropped_texture(tex, e.get("dialogue_crop", []))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root.add_child(tr)
		var short_nm := str(e.get("name", ""))
		if short_nm == "武当外门弟子":
			short_nm = "外门弟子"
		_add_label(root, short_nm, Vector2(tx + 64, 58), Vector2(52, 30), font, 11, Color(0.90, 0.86, 0.78), HORIZONTAL_ALIGNMENT_LEFT)


static func _build_crops_board(root: Control, font: Font, entries: Array) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.13, 0.14, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	_add_label(
		root,
		"任务 #46 · 裁切规格锚点叠图（绿=safe_bust_crop / 青=dialogue_crop / 金=sheet_panel_crop / 红=avatar_crop）",
		Vector2(30, 20), Vector2(1220, 32), font, 18, Color(0.95, 0.90, 0.78), HORIZONTAL_ALIGNMENT_LEFT
	)

	var cw := 234.0
	var ch := 312.0
	var gap := 12.0
	var sx := (1280.0 - (cw * 5.0 + gap * 4.0)) * 0.5
	var sy := 74.0

	var crop_defs := [
		["safe_bust_crop", Color(0.32, 0.88, 0.48, 0.90)],
		["sheet_panel_crop", Color(0.92, 0.74, 0.28, 0.90)],
		["dialogue_crop", Color(0.28, 0.84, 0.92, 0.95)],
		["avatar_crop", Color(0.94, 0.42, 0.36, 0.95)],
	]

	for i in range(min(entries.size(), 5)):
		var e: Dictionary = entries[i]
		var cx := sx + float(i) * (cw + gap)

		# Split dark-ink / xuan-paper backdrop behind portrait to prove clean AA edge on both tones
		var half_l := ColorRect.new()
		half_l.color = Color(0.08, 0.10, 0.11)
		half_l.position = Vector2(cx, sy)
		half_l.size = Vector2(cw * 0.5, ch)
		root.add_child(half_l)

		var half_r := ColorRect.new()
		half_r.color = Color(0.94, 0.90, 0.81)
		half_r.position = Vector2(cx + cw * 0.5, sy)
		half_r.size = Vector2(cw * 0.5, ch)
		root.add_child(half_r)

		var tex: Texture2D = load(TEX_DIR + str(e.get("file", ""))) as Texture2D
		var tr := TextureRect.new()
		tr.position = Vector2(cx, sy)
		tr.size = Vector2(cw, ch)
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root.add_child(tr)

		for cd in crop_defs:
			var arr: Array = e.get(str(cd[0]), [])
			if arr.size() == 4:
				var rect_box := Panel.new()
				rect_box.position = Vector2(cx + float(arr[0]) * cw, sy + float(arr[1]) * ch)
				rect_box.size = Vector2(float(arr[2]) * cw, float(arr[3]) * ch)
				rect_box.add_theme_stylebox_override("panel", _make_style(Color(0, 0, 0, 0), cd[1] as Color, 2, 0))
				root.add_child(rect_box)

		_add_label(root, str(e.get("name", "")), Vector2(cx, sy + ch + 10), Vector2(cw, 26), font, 17, Color(0.95, 0.90, 0.78))

		# Show zoomed head/edge swatch on split bg at bottom row to expose any magenta halo
		var sw_y := sy + ch + 52.0
		var sw_l := ColorRect.new()
		sw_l.color = Color(0.08, 0.10, 0.11)
		sw_l.position = Vector2(cx, sw_y)
		sw_l.size = Vector2(cw * 0.5, 210)
		root.add_child(sw_l)
		var sw_r := ColorRect.new()
		sw_r.color = Color(0.94, 0.90, 0.81)
		sw_r.position = Vector2(cx + cw * 0.5, sw_y)
		sw_r.size = Vector2(cw * 0.5, 210)
		root.add_child(sw_r)
		var zoom_tr := TextureRect.new()
		zoom_tr.position = Vector2(cx + 12, sw_y + 6)
		zoom_tr.size = Vector2(cw - 24, 198)
		zoom_tr.texture = _make_cropped_texture(tex, e.get("avatar_crop", []))
		zoom_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		zoom_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		zoom_tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root.add_child(zoom_tr)
		_add_label(root, "双底色头像边缘放大检视", Vector2(cx, sw_y + 216), Vector2(cw, 20), font, 12, Color(0.75, 0.78, 0.76))
