class_name CitizenSpritesVerify
extends RefCounted

## 看板 #45 自动化无头门禁：--verify-citizen-sprites
## 校验全部 10 套洛阳路人与东市摊主正式 4向4帧真实迈步精灵：
##   1) 向后兼容：npc_sprite_catalog.json 完整保留已有 11 套具名 NPC（不破坏 --verify-npc-sprites）
##   2) citizens[] 清单包含全部 10 个规定 ID，含 anim_type="walk"、walk_cols=[0,1,2,3]、foot_y=92
##   3) 30 张贴图加载尺寸精确（sheet/normal 256x384，portrait 64x64）与 30 个 .png.import 无损 Nearest 无 mipmap
##   4) 全部 160 帧二值化透明、零品红残留（sheet + portrait）、foot_y=92 精准锚定、0 裁边、sat<=0.62、pal<=48
##   5) 专属 OpenGL 切线法线背景 (128,128,255,0)、alpha 对齐、Z>=0、单位长度 0.88..1.14
##   6) 10 套角色两两外形差异（杜绝复制人）
##   7) 真实迈步帧间腿部像素变化检测（带垂直/水平位移对齐，防静止帧与僵尸跳）
##   8) 第 0 列双脚着地检测（正/背面双脚稳踩 foot_y=92，侧面非劈叉站姿）
##   9) 第 1、3 列交替迈不同脚且第 2 列不重复抬脚（拦截“立正-左-右-右”瘸腿循环）
##
## 同时提供 1280x720 实机抓拍模式（--capture-citizens=<out.png>,<view>）：
##   - lineup: 10 名路人/摊主 + 少侠错落列队全景
##   - walk_strip_walkers: 6 名路人 4 帧真实迈步分解图（步1~步4，侧面）
##   - walk_strip_vendors: 4 位东市摊主 4 帧真实迈步分解图（步1~步4，正面+侧面）

const CATALOG_PATH := "res://data/npc_sprite_catalog.json"
const TEX_DIR := "res://assets/textures/"

const MIN_NAMED_NPC_COUNT := 11 # 有名有姓的人只增不减，准确人数由 --verify-npc-sprites 管
const EXPECTED_CITIZEN_IDS := [
	"npc_ly_elder_man",
	"npc_ly_elder_woman",
	"npc_ly_scholar_walker",
	"npc_ly_martial_wanderer",
	"npc_ly_townswoman",
	"npc_ly_traveling_merchant",
	"npc_ly_vendor_fruit",
	"npc_ly_vendor_snack",
	"npc_ly_vendor_curio",
	"npc_ly_vendor_silk",
]

const EXPECTED_SHEET_W := 256
const EXPECTED_SHEET_H := 384
const EXPECTED_CELL_W := 64
const EXPECTED_CELL_H := 96
const EXPECTED_FOOT_Y := 92
const EXPECTED_PORTRAIT_SIZE := 64
const MAX_ALLOWED_SAT := 0.62
const MAX_ALLOWED_COLORS := 48

# 迈步腿部帧间变化阈值（与 process_citizen_sprites.py 一致）
const MIN_CONSEC_LEG_DIFF_PX := 18
const MIN_CONSEC_SHIFT_INV_DIFF_PX := 14
const MIN_CYCLE_SHIFT_INV_DIFF_PX := 36
const MIN_SIDE_CYCLE_SHIFT_INV_DIFF_PX := 42
const MIN_ROW_MEAN_SHIFT_INV_DIFF_PX := 20.0
const MIN_DISTINCT_CITIZEN_DIFF_PX := 120

# PR #36 新增步态门禁阈值（与 process_citizen_sprites.py 完全一致）
const COL0_GROUND_BAND_Y := 91
const COL0_MIN_FOOT_GROUND_COLS := 3
const COL2_MAX_FOOT_DIFF_PX := 1
const COL13_MIN_ASYM_SCORE := 3.0
const SIDE_COL0_MAX_STANCE_W := 25
const SIDE_COL0_STRIDE_MARGIN_PX := 5


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[CITIZEN_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[CITIZEN_FAIL] " + msg)
			failures.append(msg)

	# 1. Load & validate catalog JSON (backward compatible with npcs[])
	check.call(FileAccess.file_exists(CATALOG_PATH), "catalog_json_exists", CATALOG_PATH)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	var cat_ok: bool = typeof(parsed) == TYPE_DICTIONARY and int((parsed as Dictionary).get("schema_version", 0)) == 1
	check.call(cat_ok, "catalog_json_schema_v1")
	if not cat_ok:
		_finish(tree, failures, int(stats["passed"]))
		return

	var cat := parsed as Dictionary
	var npcs: Array = cat.get("npcs", [])
	check.call(npcs.size() >= MIN_NAMED_NPC_COUNT, "named_npcs_preserved", "count=%d" % npcs.size())

	var citizens: Array = cat.get("citizens", [])
	check.call(citizens.size() == EXPECTED_CITIZEN_IDS.size(), "catalog_has_10_citizens", "count=%d" % citizens.size())

	var by_id := {}
	for ev in citizens:
		if ev is Dictionary:
			var d := ev as Dictionary
			var cid := str(d.get("id", ""))
			if cid != "":
				by_id[cid] = d

	var ids_complete := true
	var missing_ids: Array[String] = []
	for req_id in EXPECTED_CITIZEN_IDS:
		if not by_id.has(req_id):
			ids_complete = false
			missing_ids.append(req_id)
	check.call(ids_complete, "all_10_citizen_ids_present", str(missing_ids))

	var hero_walk_nrm := TextureLoader.load_tex("swordsman_normal.png")
	var front_c0_images := {}
	var total_frames := 0
	var all_imports_ok := true

	for cid in EXPECTED_CITIZEN_IDS:
		if not by_id.has(cid):
			continue
		var e: Dictionary = by_id[cid]
		var sheet_fn := str(e.get("sheet", ""))
		var norm_fn := str(e.get("normal", ""))
		var port_fn := str(e.get("portrait", ""))
		var walk_cols: Array = e.get("walk_cols", [])
		var wc_ok := walk_cols.size() == 4 and int(walk_cols[0]) == 0 and int(walk_cols[1]) == 1 and int(walk_cols[2]) == 2 and int(walk_cols[3]) == 3

		var meta_ok := (
			str(e.get("name", "")) != ""
			and str(e.get("category", "")) in ["walker", "vendor"]
			and str(e.get("anim_type", "")) == "walk"
			and wc_ok
			and int(e.get("foot_y", -1)) == EXPECTED_FOOT_Y
			and sheet_fn == "%s_sheet.png" % cid
			and norm_fn == "%s_normal.png" % cid
			and port_fn == "portrait_%s.png" % cid
		)
		check.call(meta_ok, "%s_catalog_walk_meta" % cid, "cat=%s anim=%s wc=%s" % [str(e.get("category", "")), str(e.get("anim_type", "")), str(walk_cols)])

		# 2. Load textures & verify exact sizes
		var s_tex := TextureLoader.load_tex(sheet_fn)
		var n_tex := TextureLoader.load_tex(norm_fn)
		var p_tex := TextureLoader.load_tex(port_fn)
		var dim_ok := (
			s_tex != null and s_tex.get_width() == EXPECTED_SHEET_W and s_tex.get_height() == EXPECTED_SHEET_H
			and n_tex != null and n_tex.get_width() == EXPECTED_SHEET_W and n_tex.get_height() == EXPECTED_SHEET_H
			and p_tex != null and p_tex.get_width() == EXPECTED_PORTRAIT_SIZE and p_tex.get_height() == EXPECTED_PORTRAIT_SIZE
			and n_tex != hero_walk_nrm
		)
		check.call(dim_ok, "%s_textures_load_and_sizes" % cid)

		# 3. Verify lossless Nearest no-mipmap .png.import
		var imp_errs := _check_import_file(TEX_DIR + sheet_fn + ".import", false)
		imp_errs.append_array(_check_import_file(TEX_DIR + norm_fn + ".import", true))
		imp_errs.append_array(_check_import_file(TEX_DIR + port_fn + ".import", false))
		if not imp_errs.is_empty():
			all_imports_ok = false
		check.call(imp_errs.is_empty(), "%s_lossless_no_mipmap_imports" % cid, str(imp_errs))

		if not dim_ok:
			continue

		var s_img := Image.load_from_file(ProjectSettings.globalize_path(TEX_DIR + sheet_fn))
		var n_img := Image.load_from_file(ProjectSettings.globalize_path(TEX_DIR + norm_fn))
		var p_img := Image.load_from_file(ProjectSettings.globalize_path(TEX_DIR + port_fn))
		if s_img == null or n_img == null or p_img == null:
			check.call(false, "%s_images_readable" % cid)
			continue

		front_c0_images[cid] = s_img.get_region(Rect2i(0, 0, EXPECTED_CELL_W, EXPECTED_CELL_H))

		# 4. Pixel invariants across entire 256x384 sheet + portrait
		var non_bin := 0
		var nz_tr := 0
		var mag_px := 0
		var max_sat := 0.0
		var norm_bad := 0
		var palette_set := {}

		for y in range(EXPECTED_SHEET_H):
			for x in range(EXPECTED_SHEET_W):
				var sc := s_img.get_pixel(x, y)
				var nc := n_img.get_pixel(x, y)
				var a255 := roundi(sc.a * 255.0)
				if a255 != 0 and a255 != 255:
					non_bin += 1
				if a255 == 0:
					if roundi(sc.r * 255.0) != 0 or roundi(sc.g * 255.0) != 0 or roundi(sc.b * 255.0) != 0:
						nz_tr += 1
					if roundi(nc.r * 255.0) != 128 or roundi(nc.g * 255.0) != 128 or roundi(nc.b * 255.0) != 255 or roundi(nc.a * 255.0) != 0:
						norm_bad += 1
				else:
					if _is_bad_magenta(sc):
						mag_px += 1
					var r255 := roundi(sc.r * 255.0)
					var g255 := roundi(sc.g * 255.0)
					var b255 := roundi(sc.b * 255.0)
					palette_set[(r255 << 16) | (g255 << 8) | b255] = true
					var cmax := maxf(sc.r, maxf(sc.g, sc.b))
					var cmin := minf(sc.r, minf(sc.g, sc.b))
					var sat := (cmax - cmin) / cmax if cmax > 0.001 else 0.0
					if sat > max_sat:
						max_sat = sat
					var nb := roundi(nc.b * 255.0)
					var na := roundi(nc.a * 255.0)
					if na != 255 or nb < 128:
						norm_bad += 1
					var vx := (float(roundi(nc.r * 255.0)) / 255.0) * 2.0 - 1.0
					var vy := (float(roundi(nc.g * 255.0)) / 255.0) * 2.0 - 1.0
					var vz := (float(nb) / 255.0) * 2.0 - 1.0
					var vlen := sqrt(vx * vx + vy * vy + vz * vz)
					if vlen < 0.88 or vlen > 1.14:
						norm_bad += 1

		var port_mag := 0
		for py in range(EXPECTED_PORTRAIT_SIZE):
			for px in range(EXPECTED_PORTRAIT_SIZE):
				var pc := p_img.get_pixel(px, py)
				if pc.a > 0.5 and _is_bad_magenta(pc):
					port_mag += 1

		check.call(
			non_bin == 0 and nz_tr == 0 and mag_px == 0 and port_mag == 0,
			"%s_binary_alpha_zero_magenta" % cid,
			"non_bin=%d nz_tr=%d mag=%d p_mag=%d" % [non_bin, nz_tr, mag_px, port_mag]
		)
		check.call(max_sat <= MAX_ALLOWED_SAT + 0.005, "%s_low_sat_le_062" % cid, "sat_max=%.3f" % max_sat)
		check.call(palette_set.size() <= MAX_ALLOWED_COLORS, "%s_palette_le_48" % cid, "colors=%d" % palette_set.size())
		check.call(norm_bad == 0, "%s_opengl_normal_aligned_unit" % cid, "bad=%d" % norm_bad)

		# 5. All 16 frames: exact foot_y == 92 & zero clipping
		var bad_feet := 0
		var bad_clip := 0
		for r in range(4):
			for c in range(4):
				total_frames += 1
				var x0 := c * EXPECTED_CELL_W
				var y0 := r * EXPECTED_CELL_H
				var y_min := EXPECTED_CELL_H
				var y_max := -1
				var x_min := EXPECTED_CELL_W
				var x_max := -1
				for ly in range(EXPECTED_CELL_H):
					for lx in range(EXPECTED_CELL_W):
						if s_img.get_pixel(x0 + lx, y0 + ly).a > 0.5:
							if ly < y_min: y_min = ly
							if ly > y_max: y_max = ly
							if lx < x_min: x_min = lx
							if lx > x_max: x_max = lx
				if y_max != EXPECTED_FOOT_Y:
					bad_feet += 1
				if y_min < 1 or x_min < 0 or x_max >= EXPECTED_CELL_W:
					bad_clip += 1
		check.call(bad_feet == 0 and bad_clip == 0, "%s_16_frames_foot_92_zero_clip" % cid, "bad_feet=%d bad_clip=%d" % [bad_feet, bad_clip])

		# 6. True walk-cycle leg-region inter-frame pixel change (shift-invariant anti-zombie-hop!)
		var walk_info := _check_walk_cycle(s_img)
		check.call(
			bool(walk_info["ok"]),
			"%s_real_walk_stride_not_hop" % cid,
			str(walk_info["detail"])
		)

		# 7. PR #36 gait gates: Col 0 double-foot grounded + Col 1/3 opposite feet + Col 2 not duplicate lift
		var gait_info := _check_gait_stance_and_alternation(s_img)
		check.call(
			bool(gait_info["col0_ok"]),
			"%s_col0_both_feet_grounded" % cid,
			str(gait_info["col0_detail"])
		)
		check.call(
			bool(gait_info["alt_ok"]),
			"%s_walk_alternating_feet" % cid,
			str(gait_info["alt_detail"])
		)

	check.call(total_frames == 160, "checked_all_160_frames", "frames=%d" % total_frames)
	check.call(all_imports_ok, "all_30_imports_compliant")

	# 7. Pairwise distinctness (no duplicate clones among the 10 citizens!)
	var clone_pairs: Array[String] = []
	var keys := front_c0_images.keys()
	for i in range(keys.size()):
		for j in range(i + 1, keys.size()):
			var img_a: Image = front_c0_images[keys[i]]
			var img_b: Image = front_c0_images[keys[j]]
			var diff_px := _image_diff_pixels(img_a, img_b, 0.14)
			if diff_px < MIN_DISTINCT_CITIZEN_DIFF_PX:
				clone_pairs.append("%s~%s(%d)" % [keys[i], keys[j], diff_px])
	check.call(clone_pairs.is_empty(), "all_10_citizens_distinct_no_clones", str(clone_pairs))

	_finish(tree, failures, int(stats["passed"]))


static func _is_bad_magenta(col: Color) -> bool:
	if col.r > 0.82 and col.g < 0.24 and col.b > 0.82:
		return true
	if (0.5 * (col.r + col.b) - col.g) > 0.14 and (col.b - col.g) > 0.10:
		return true
	return false


static func _image_diff_pixels(a: Image, b: Image, rgb_l1_thresh: float = 0.094) -> int:
	var w := mini(a.get_width(), b.get_width())
	var h := mini(a.get_height(), b.get_height())
	var diff := 0
	for y in range(h):
		for x in range(w):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var af := ca.a > 0.5
			var bf := cb.a > 0.5
			if af != bf:
				diff += 1
			elif af:
				var l1 := absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
				if l1 > rgb_l1_thresh:
					diff += 1
	return diff


static func _min_shift_inv_diff(a: Image, b: Image, max_dy: int = 4, max_dx: int = 2) -> int:
	var w := a.get_width()
	var h := a.get_height()
	var best := 1000000
	for dy in range(-max_dy, max_dy + 1):
		for dx in range(-max_dx, max_dx + 1):
			var diff := 0
			for y in range(h):
				var sy := y - dy
				var in_y := sy >= 0 and sy < h
				for x in range(w):
					var ca := a.get_pixel(x, y)
					var af := ca.a > 0.5
					var sx := x - dx
					if in_y and sx >= 0 and sx < w:
						var cb := b.get_pixel(sx, sy)
						var bf := cb.a > 0.5
						if af != bf:
							diff += 1
						elif af:
							var l1 := absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
							if l1 > 0.094:
								diff += 1
					elif af:
						diff += 1
					if diff >= best:
						break
				if diff >= best:
					break
			if diff < best:
				best = diff
	return best


static func _check_walk_cycle(sheet_img: Image) -> Dictionary:
	var row_names := ["front", "left", "right", "back"]
	var bad_rows: Array[String] = []
	var min_consec_inv := 999999
	var min_cycle_max := 999999

	for r in range(4):
		var top_y := EXPECTED_CELL_H
		var bot_y := -1
		var y0 := r * EXPECTED_CELL_H
		for c in range(4):
			var x0 := c * EXPECTED_CELL_W
			for ly in range(EXPECTED_CELL_H):
				for lx in range(EXPECTED_CELL_W):
					if sheet_img.get_pixel(x0 + lx, y0 + ly).a > 0.5:
						if ly < top_y: top_y = ly
						if ly > bot_y: bot_y = ly
		var body_h := bot_y - top_y + 1
		var leg_y0 := maxi(top_y + 1, bot_y - roundi(float(body_h) * 0.36))
		var leg_h := mini(EXPECTED_CELL_H, bot_y + 1) - leg_y0
		var legs: Array[Image] = []
		for c in range(4):
			legs.append(sheet_img.get_region(Rect2i(c * EXPECTED_CELL_W, y0 + leg_y0, EXPECTED_CELL_W, leg_h)))

		var consec_raw_min := 999999
		var consec_inv_min := 999999
		for c in range(4):
			var nc := (c + 1) % 4
			var rd := _image_diff_pixels(legs[c], legs[nc])
			var sd := _min_shift_inv_diff(legs[c], legs[nc])
			if rd < consec_raw_min: consec_raw_min = rd
			if sd < consec_inv_min: consec_inv_min = sd

		var pair_inv_max := 0
		var pair_inv_sum := 0
		var pair_cnt := 0
		for i in range(4):
			for j in range(i + 1, 4):
				var pd := _min_shift_inv_diff(legs[i], legs[j])
				if pd > pair_inv_max: pair_inv_max = pd
				pair_inv_sum += pd
				pair_cnt += 1
		var pair_mean := float(pair_inv_sum) / maxf(float(pair_cnt), 1.0)
		var is_side := r == 1 or r == 2
		var need_max := MIN_SIDE_CYCLE_SHIFT_INV_DIFF_PX if is_side else MIN_CYCLE_SHIFT_INV_DIFF_PX

		if consec_inv_min < min_consec_inv: min_consec_inv = consec_inv_min
		if pair_inv_max < min_cycle_max: min_cycle_max = pair_inv_max

		if consec_raw_min < MIN_CONSEC_LEG_DIFF_PX or consec_inv_min < MIN_CONSEC_SHIFT_INV_DIFF_PX or pair_inv_max < need_max or pair_mean < MIN_ROW_MEAN_SHIFT_INV_DIFF_PX:
			bad_rows.append("%s(raw=%d,inv=%d,max=%d,mean=%.1f)" % [row_names[r], consec_raw_min, consec_inv_min, pair_inv_max, pair_mean])

	return {
		"ok": bad_rows.is_empty(),
		"detail": "min_inv=%d min_max=%d bad=%s" % [min_consec_inv, min_cycle_max, str(bad_rows)],
	}


static func _detect_torso_cx(cell: Image) -> float:
	var xs: Array[int] = []
	for y in range(45, 72):
		for x in range(EXPECTED_CELL_W):
			if cell.get_pixel(x, y).a > 0.5:
				xs.append(x)
	if xs.is_empty():
		return 31.5
	xs.sort()
	var med := float(xs[xs.size() / 2])
	var core: Array[int] = []
	for x in xs:
		if absf(float(x) - med) <= 10.0:
			core.append(x)
	if core.is_empty():
		return med
	return float(core[core.size() / 2])


static func _is_detached_cane_run(cell: Image, run: Array[int], cx: float) -> bool:
	if run.size() > 4:
		return false
	var sum_x := 0.0
	for x in run:
		sum_x += float(x)
	var mean_x := sum_x / float(run.size())
	if absf(mean_x - cx) < 6.0:
		return false
	for x in run:
		var upper_cnt := 0
		for y in range(58, 78):
			if cell.get_pixel(x, y).a > 0.5:
				upper_cnt += 1
		if upper_cnt >= 6:
			return true
	return false


static func _measure_cell_feet(cell: Image) -> Dictionary:
	var cx := _detect_torso_cx(cell)
	var x_lo := maxi(0, int(cx - 13.0))
	var x_hi := mini(EXPECTED_CELL_W, int(cx + 14.0))
	var low_y_map := {}
	var cand_xs: Array[int] = []
	for x in range(x_lo, x_hi):
		var ly := -1
		for y in range(76, EXPECTED_CELL_H):
			if cell.get_pixel(x, y).a > 0.5:
				ly = y
		if ly >= 0:
			low_y_map[x] = ly
			cand_xs.append(x)

	var kept := {}
	var runs: Array = []
	for x in cand_xs:
		if runs.is_empty() or x != int((runs[-1] as Array)[-1]) + 1:
			runs.append([x])
		else:
			(runs[-1] as Array).append(x)
	for rv in runs:
		var r_arr: Array[int] = []
		for item in (rv as Array):
			r_arr.append(int(item))
		if not _is_detached_cane_run(cell, r_arr, cx):
			for x in r_arr:
				kept[x] = true

	var split_x := roundi(cx)
	var ly_max := -1
	var ry_max := -1
	var l_gcols := 0
	var r_gcols := 0
	var l_gpx := 0
	var r_gpx := 0
	for xv in kept.keys():
		var x := int(xv)
		var ymax := int(low_y_map[x])
		var gpx := 0
		for gy in range(COL0_GROUND_BAND_Y, EXPECTED_FOOT_Y + 1):
			if cell.get_pixel(x, gy).a > 0.5:
				gpx += 1
		if x < split_x:
			if ymax > ly_max: ly_max = ymax
			if ymax >= COL0_GROUND_BAND_Y: l_gcols += 1
			l_gpx += gpx
		else:
			if ymax > ry_max: ry_max = ymax
			if ymax >= COL0_GROUND_BAND_Y: r_gcols += 1
			r_gpx += gpx

	# Side-view bottom stance width (y in [88..92]), excluding detached cane runs
	var foot_xs: Array[int] = []
	for x in range(EXPECTED_CELL_W):
		for gy in range(88, EXPECTED_FOOT_Y + 1):
			if cell.get_pixel(x, gy).a > 0.5:
				foot_xs.append(x)
				break
	var s_runs: Array = []
	for x in foot_xs:
		if s_runs.is_empty() or x != int((s_runs[-1] as Array)[-1]) + 1:
			s_runs.append([x])
		else:
			(s_runs[-1] as Array).append(x)
	var f_min := 999
	var f_max := -1
	for rv in s_runs:
		var r_arr: Array[int] = []
		for item in (rv as Array):
			r_arr.append(int(item))
		if not _is_detached_cane_run(cell, r_arr, cx):
			for x in r_arr:
				if x < f_min: f_min = x
				if x > f_max: f_max = x
	var stance_w := (f_max - f_min + 1) if f_max >= f_min else 0
	var d_y := ly_max - ry_max
	var g_diff := l_gpx - r_gpx
	var asym := float(d_y * 2 + g_diff)
	return {
		"ly_max": ly_max,
		"ry_max": ry_max,
		"l_gcols": l_gcols,
		"r_gcols": r_gcols,
		"d_y": d_y,
		"g_diff": g_diff,
		"asym": asym,
		"stance_w": stance_w,
	}


static func _check_gait_stance_and_alternation(sheet_img: Image) -> Dictionary:
	var row_names := ["front", "left", "right", "back"]
	var col0_bad: Array[String] = []
	var alt_bad: Array[String] = []

	for r in range(4):
		var y0 := r * EXPECTED_CELL_H
		var ms: Array[Dictionary] = []
		for c in range(4):
			var cell := sheet_img.get_region(Rect2i(c * EXPECTED_CELL_W, y0, EXPECTED_CELL_W, EXPECTED_CELL_H))
			ms.append(_measure_cell_feet(cell))
		var m0 := ms[0]
		var m1 := ms[1]
		var m2 := ms[2]
		var m3 := ms[3]
		var rn: String = row_names[r]

		if r == 0 or r == 3:
			if not (
				int(m0["ly_max"]) == EXPECTED_FOOT_Y
				and int(m0["ry_max"]) == EXPECTED_FOOT_Y
				and int(m0["l_gcols"]) >= COL0_MIN_FOOT_GROUND_COLS
				and int(m0["r_gcols"]) >= COL0_MIN_FOOT_GROUND_COLS
			):
				col0_bad.append("%s_c0(L=%d/%dc,R=%d/%dc)" % [rn, int(m0["ly_max"]), int(m0["l_gcols"]), int(m0["ry_max"]), int(m0["r_gcols"])])

			var a1 := float(m1["asym"])
			var a3 := float(m3["asym"])
			if absf(a1) < COL13_MIN_ASYM_SCORE or absf(a3) < COL13_MIN_ASYM_SCORE or (a1 * a3) >= 0.0:
				alt_bad.append("%s_c1c3(c1=%.1f,c3=%.1f)" % [rn, a1, a3])

			if (
				int(m2["ly_max"]) < COL0_GROUND_BAND_Y
				or int(m2["ry_max"]) < COL0_GROUND_BAND_Y
				or absi(int(m2["d_y"])) > COL2_MAX_FOOT_DIFF_PX
				or int(m2["l_gcols"]) < COL0_MIN_FOOT_GROUND_COLS
				or int(m2["r_gcols"]) < COL0_MIN_FOOT_GROUND_COLS
			):
				alt_bad.append("%s_c2(L=%d/%dc,R=%d/%dc)" % [rn, int(m2["ly_max"]), int(m2["l_gcols"]), int(m2["ry_max"]), int(m2["r_gcols"])])
		else:
			var stride_min := mini(int(m1["stance_w"]), int(m3["stance_w"]))
			if (
				maxi(int(m0["ly_max"]), int(m0["ry_max"])) != EXPECTED_FOOT_Y
				or int(m0["stance_w"]) > SIDE_COL0_MAX_STANCE_W
				or int(m0["stance_w"]) > stride_min - SIDE_COL0_STRIDE_MARGIN_PX
			):
				col0_bad.append("%s_c0_side(w=%d,stride=%d)" % [rn, int(m0["stance_w"]), stride_min])

	return {
		"col0_ok": col0_bad.is_empty(),
		"alt_ok": alt_bad.is_empty(),
		"col0_detail": str(col0_bad),
		"alt_detail": str(alt_bad),
	}


static func _check_import_file(path: String, expect_normal_map: bool) -> Array[String]:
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
	var want_nm := "compress/normal_map=1" if expect_normal_map else "compress/normal_map=0"
	if not txt.contains(want_nm):
		errs.append("bad_normal_map_flag")
	return errs


static func _finish(tree: SceneTree, failures: Array[String], passed: int) -> void:
	if failures.is_empty():
		print("[CITIZEN_VERIFY_PASS] All %d citizen-sprites checks passed!" % passed)
		await tree.process_frame
		tree.quit(0)
	else:
		for f in failures:
			push_error("[CITIZEN_VERIFY_FAIL] " + f)
		print("[CITIZEN_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), passed])
		await tree.process_frame
		tree.quit(1)


## 1280x720 实机验收截图布置（--capture-citizens=<out.png>,<view>）
static func setup_capture(main_node: Node3D, capture_view: String = "lineup") -> void:
	main_node._on_preset_selected(0)
	main_node._apply_lighting_preset(false)
	main_node._set_explore_world_visible(false)
	if main_node.battle_manager != null and main_node.battle_manager.stage != null:
		main_node.battle_manager.stage.set_stage_active(true)
	if main_node.hud != null:
		main_node.hud.set_interact_prompt(false, "")
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	if dq != null and dq.toast_panel != null:
		dq.toast_panel.visible = false

	var root := Node3D.new()
	root.name = "CitizenShowcaseRoot"
	main_node.add_child(root)

	var label_layer := CanvasLayer.new()
	label_layer.name = "CitizenShowcaseLabels"
	label_layer.layer = 25
	main_node.add_child(label_layer)

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	var citizens: Array = (parsed as Dictionary).get("citizens", []) if typeof(parsed) == TYPE_DICTIONARY else []
	var shader := load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var label_specs: Array[Dictionary] = []

	var spawn_actor := func(sheet_fn: String, norm_fn: String, pos: Vector3, frame_xy: Vector2, label_txt: String, label_col: Color, ly: float) -> void:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(float(EXPECTED_CELL_W) * PlayerController.PIXEL_SIZE, float(EXPECTED_CELL_H) * PlayerController.PIXEL_SIZE)
		mi.mesh = q
		mi.position = pos + Vector3(0.0, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE, 0.0)
		mi.layers = WaterSystem.LAYER_ABOVE_WATER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(sheet_fn))
		mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(norm_fn))
		mat.set_shader_parameter("grid_size", Vector2(float(PlayerController.WALK_COLS) if sheet_fn == "swordsman_sheet.png" else 4.0, 4.0))
		mat.set_shader_parameter("frame_coords", frame_xy)
		mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
		mat.set_shader_parameter("normal_depth", 1.05)
		mat.set_shader_parameter("roughness_val", 0.85)
		mat.set_shader_parameter("specular_val", 0.12)
		mi.material_override = mat
		root.add_child(mi)
		if label_txt != "":
			label_specs.append({"text": label_txt, "color": label_col, "world_pos": pos + Vector3(0.0, ly, 0.0)})

	if capture_view == "lineup":
		# 6 walkers front row + 4 vendors + hero back row (11 total unobstructed)
		var back_xs := [-3.40, -1.70, 0.00, 1.70, 3.40]
		var front_xs := [-3.75, -2.25, -0.75, 0.75, 2.25, 3.75]
		var walkers: Array[Dictionary] = []
		var vendors: Array[Dictionary] = []
		for ev in citizens:
			if ev is Dictionary:
				var d := ev as Dictionary
				if str(d.get("category", "")) == "vendor":
					vendors.append(d)
				else:
					walkers.append(d)

		spawn_actor.call("swordsman_sheet.png", "swordsman_normal.png", Vector3(back_xs[0], BattleStage.GRID_Y, -0.85), Vector2(0.0, 0.0), "少侠", Color(0.70, 0.96, 1.0), 1.66)
		for i in range(mini(vendors.size(), 4)):
			var v := vendors[i]
			spawn_actor.call(str(v["sheet"]), str(v["normal"]), Vector3(back_xs[i + 1], BattleStage.GRID_Y, -0.85), Vector2(float(i % 4), 0.0), str(v["name"]), Color(0.98, 0.86, 0.62), 1.66)
		for i in range(mini(walkers.size(), 6)):
			var w := walkers[i]
			spawn_actor.call(str(w["sheet"]), str(w["normal"]), Vector3(front_xs[i], BattleStage.GRID_Y, 1.30), Vector2(float(i % 4), 0.0), str(w["name"]), Color(0.96, 0.93, 0.84), 1.54)

		main_node.cam_cur_pos = Vector3(0.0, 3.45, 13.40)
		main_node.cam_cur_target = Vector3(0.0, 1.28, 0.25)
		main_node.cam_cur_fov = 29.0
		main_node._apply_camera_immediate()
		_set_soft_dof(main_node.camera, 3.0, 30.0, 0.03)

	elif capture_view == "walk_strip_walkers" or capture_view == "walk_strip_vendors":
		# Clean unobstructed 4-frame side-view walk breakdown with elevated camera & generous Z spacing
		var want_cat := "vendor" if capture_view == "walk_strip_vendors" else "walker"
		var group: Array[Dictionary] = []
		for ev in citizens:
			if ev is Dictionary and str((ev as Dictionary).get("category", "")) == want_cat:
				group.append(ev as Dictionary)
		var count := mini(group.size(), 6)
		var cols_per_row := 4
		if count <= 4:
			# 4 vendors: 2x2 blocks, generous Z gap (-1.85 / +1.65) so every boot & stride gap is 100% visible
			for i in range(count):
				var block_r := i / 2
				var block_c := i % 2
				var bx := -2.55 + float(block_c) * 5.10
				var bz := -1.85 + float(block_r) * 3.50
				var d := group[i]
				var row_idx := 2.0 if block_c == 0 else 1.0
				for fc in range(cols_per_row):
					var pos := Vector3(bx + (float(fc) - 1.5) * 1.12, BattleStage.GRID_Y, bz)
					var lbl := "%s" % str(d["name"]) if fc == 0 else "步%d" % (fc + 1)
					spawn_actor.call(str(d["sheet"]), str(d["normal"]), pos, Vector2(float(fc), row_idx), lbl, Color(0.98, 0.90, 0.68), 1.62)
			main_node.cam_cur_pos = Vector3(0.0, 5.45, 13.40)
			main_node.cam_cur_target = Vector3(0.0, 1.00, -0.05)
			main_node.cam_cur_fov = 29.0
		else:
			# 6 walkers: 3x2 blocks, steep elevated view & wide X/Z separation so ALL 24 stride frames & legs read cleanly
			for i in range(count):
				var block_r := i / 2
				var block_c := i % 2
				var bx := -2.80 + float(block_c) * 5.60
				var bz := -2.45 + float(block_r) * 2.45
				var d := group[i]
				var row_idx := 2.0 if block_c == 0 else 1.0
				for fc in range(cols_per_row):
					var pos := Vector3(bx + (float(fc) - 1.5) * 1.15, BattleStage.GRID_Y, bz)
					var lbl := "%s" % str(d["name"]) if fc == 0 else ("步%d" % (fc + 1) if block_r == 0 else "")
					spawn_actor.call(str(d["sheet"]), str(d["normal"]), pos, Vector2(float(fc), row_idx), lbl, Color(0.96, 0.93, 0.82), 1.60)
			main_node.cam_cur_pos = Vector3(0.0, 7.60, 14.20)
			main_node.cam_cur_target = Vector3(0.0, 0.95, 0.15)
			main_node.cam_cur_fov = 31.0

		main_node._apply_camera_immediate()
		_set_soft_dof(main_node.camera, 3.0, 34.0, 0.015)

	for ls in label_specs:
		var sp: Vector2 = main_node.camera.unproject_position(ls["world_pos"] as Vector3)
		var lbl2d := Label.new()
		lbl2d.text = str(ls["text"])
		lbl2d.add_theme_font_override("font", sys_font)
		lbl2d.add_theme_font_size_override("font_size", 15)
		lbl2d.add_theme_color_override("font_color", ls["color"] as Color)
		lbl2d.add_theme_color_override("font_outline_color", Color(0.07, 0.06, 0.05, 0.96))
		lbl2d.add_theme_constant_override("outline_size", 5)
		lbl2d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl2d.size = Vector2(116.0, 24.0)
		lbl2d.position = Vector2(round(sp.x - 58.0), round(sp.y - 20.0))
		label_layer.add_child(lbl2d)


static func _set_soft_dof(cam: Camera3D, near_d: float, far_d: float, amount: float) -> void:
	var attrs := cam.attributes as CameraAttributesPractical
	if attrs != null:
		attrs.dof_blur_near_distance = near_d
		attrs.dof_blur_far_distance = far_d
		attrs.dof_blur_amount = amount
