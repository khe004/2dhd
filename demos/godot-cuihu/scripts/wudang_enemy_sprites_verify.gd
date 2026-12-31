class_name WudangEnemySpritesVerify
extends RefCounted

## 看板 #28/#29 自动化无头门禁：--verify-wudang-enemy-sprites
## 校验武当擂台 3 散修（铁臂散修/双刀散修/黑袍首领）+ 武当执法弟子 + 清虚道长（#59）的，另查舞剑弟子（#70，#79 重画）：
##   1) data/wudang_enemy_sprites.json 清单完整性
##   2) 每人 6 张正式贴图尺寸、二值化透明、零品红残像素、foot_y=92、0 裁边、低饱和 sat<=0.62
##   3) 专属 OpenGL 切线法线（区分主角法线、背景 (128,128,255)、alpha 100% 对齐）
##   4) 全部 .png.import 无损 Nearest 无 mipmap（法线设 compress/normal_map=1）
##   5) 身高层次（黑袍首领 > 双刀散修）与推荐 portrait_region 头部覆盖
##   6) BattleUnit / BattleHUD 对全部武当敌人 + 3 名旧版 heifeng 劫匪的向后兼容加载

const MANIFEST_PATH := "res://data/wudang_enemy_sprites.json"
const TEX_DIR := "res://assets/textures/"
const EXPECTED_KEYS := ["wudang_ironarm", "wudang_twinblade", "wudang_blackrobe", "wudang_enforcer", "wudang_qingxu", "wudang_shen"]
const LEGACY_KEYS := ["leibiao", "blade", "spear"]
const CELL_H := 96
const FOOT_Y := 92
const MAX_SAT := 0.62


static func _measure_cell_bbox(img: Image, row: int, col: int, cw: int) -> Rect2i:
	var min_x := cw
	var max_x := -1
	var min_y := CELL_H
	var max_y := -1
	for py in range(CELL_H):
		for px in range(cw):
			if img.get_pixel(col * cw + px, row * CELL_H + py).a >= 0.98:
				if px < min_x: min_x = px
				if px > max_x: max_x = px
				if py < min_y: min_y = py
				if py > max_y: max_y = py
	if max_x < min_x:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


static func _check_import(imp_name: String, expect_normal: bool) -> bool:
	var imp_path := TEX_DIR + imp_name
	if not FileAccess.file_exists(imp_path):
		return false
	var txt := FileAccess.get_file_as_string(imp_path)
	if not txt.contains("compress/mode=0") or not txt.contains("mipmaps/generate=false"):
		return false
	if expect_normal and not txt.contains("compress/normal_map=1"):
		return false
	return true


static func _is_bad_magenta(col: Color) -> bool:
	if col.r > 0.82 and col.g < 0.24 and col.b > 0.82:
		return true
	if (0.5 * (col.r + col.b) - col.g) > 0.14 and (col.b - col.g) > 0.10:
		return true
	return false


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[WD_ENEMY_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[WD_ENEMY_FAIL] " + msg)
			failures.append(msg)

	# 1. Manifest JSON
	check.call(FileAccess.file_exists(MANIFEST_PATH), "manifest_exists", MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	var manifest_ok := parsed is Dictionary and int((parsed as Dictionary).get("schema_version", 0)) == 1
	check.call(manifest_ok, "manifest_schema_v1")
	if not manifest_ok:
		_finish(tree, failures, int(stats["passed"]))
		return

	var entries: Array = (parsed as Dictionary).get("enemies", [])
	check.call(entries.size() == EXPECTED_KEYS.size(), "manifest_has_all_enemies", "count=%d" % entries.size())

	var by_key := {}
	for ev in entries:
		if ev is Dictionary:
			by_key[str((ev as Dictionary).get("sprite", ""))] = ev

	var hero_walk_img: Image = TextureLoader.load_tex("swordsman_sheet.png").get_image()
	var hero_walk_nrm: Texture2D = TextureLoader.load_tex("swordsman_normal.png")
	var hero_combat_nrm: Texture2D = TextureLoader.load_tex("swordsman_combat_normal.png")
	var body_heights := {}
	var all_imports_ok := true
	var total_frames_checked := 0

	for key in EXPECTED_KEYS:
		check.call(by_key.has(key), "%s_in_manifest" % key)
		if not by_key.has(key):
			continue
		var e: Dictionary = by_key[key]

		var w_file := "enemy_%s_walk_sheet.png" % key
		var wn_file := "enemy_%s_walk_normal.png" % key
		var c_file := "enemy_%s_combat_sheet.png" % key
		var cn_file := "enemy_%s_combat_normal.png" % key
		var bp_file := "portrait_%s.png" % key
		var dp_file := "portrait_dlg_%s.png" % key

		# 2. Load textures
		var w_tex := TextureLoader.load_tex(w_file)
		var wn_tex := TextureLoader.load_tex(wn_file)
		var c_tex := TextureLoader.load_tex(c_file)
		var cn_tex := TextureLoader.load_tex(cn_file)
		var bp_tex := TextureLoader.load_tex(bp_file)
		var dp_tex := TextureLoader.load_tex(dp_file)

		var dim_ok := (
			w_tex != null and w_tex.get_size() == Vector2(256, 384)
			and wn_tex != null and wn_tex.get_size() == Vector2(256, 384)
			and c_tex != null and c_tex.get_size() == Vector2(512, 384)
			and cn_tex != null and cn_tex.get_size() == Vector2(512, 384)
			and bp_tex != null and bp_tex.get_size() == Vector2(256, 256)
			and dp_tex != null and dp_tex.get_size() == Vector2(64, 64)
		)
		check.call(dim_ok, "%s_textures_and_dimensions" % key)

		# 3. Imports
		var imp_ok := (
			_check_import(w_file + ".import", false)
			and _check_import(wn_file + ".import", true)
			and _check_import(c_file + ".import", false)
			and _check_import(cn_file + ".import", true)
			and _check_import(bp_file + ".import", false)
			and _check_import(dp_file + ".import", false)
		)
		if not imp_ok:
			all_imports_ok = false
		check.call(imp_ok, "%s_imports_lossless_no_mipmap" % key)

		if not dim_ok:
			continue

		# 4. Dedicated normals & pixel invariants across 32 frames (16 walk + 16 combat)
		var ded_norm_ok := wn_tex != hero_walk_nrm and cn_tex != hero_combat_nrm \
			and wn_tex.resource_path.ends_with(wn_file) and cn_tex.resource_path.ends_with(cn_file)
		check.call(ded_norm_ok, "%s_dedicated_normals" % key)

		var alpha_ok := true
		var mag_ok := true
		var clip_ok := true
		var foot_ok := true
		var sat_ok := true
		var norm_align_ok := true
		var max_sat := 0.0
		var bad_detail := ""

		for pair in [[w_tex, wn_tex, 64, "walk"], [c_tex, cn_tex, 128, "combat"]]:
			var img: Image = (pair[0] as Texture2D).get_image()
			var nimg: Image = (pair[1] as Texture2D).get_image()
			var cw: int = int(pair[2])
			var tag: String = str(pair[3])
			for r in range(4):
				for c in range(4):
					total_frames_checked += 1
					var max_y := -1
					var min_y := CELL_H
					var min_x := cw
					var max_x := -1
					for py in range(CELL_H):
						for px in range(cw):
							var gx := c * cw + px
							var gy := r * CELL_H + py
							var col := img.get_pixel(gx, gy)
							var ncol := nimg.get_pixel(gx, gy)
							if col.a > 0.02 and col.a < 0.98:
								alpha_ok = false
								bad_detail = "%s_r%dc%d_semi_alpha" % [tag, r, c]
							elif col.a >= 0.98:
								if ncol.a < 0.98 or ncol.b < 0.49:
									norm_align_ok = false
								if py > max_y: max_y = py
								if py < min_y: min_y = py
								if px < min_x: min_x = px
								if px > max_x: max_x = px
								if _is_bad_magenta(col):
									mag_ok = false
									bad_detail = "%s_r%dc%d_mag(%d,%d)" % [tag, r, c, px, py]
								var cmax := maxf(col.r, maxf(col.g, col.b))
								var cmin := minf(col.r, minf(col.g, col.b))
								var s := (cmax - cmin) / cmax if cmax > 0.001 else 0.0
								if s > max_sat: max_sat = s
								if s > MAX_SAT + 0.005:
									sat_ok = false
									bad_detail = "%s_sat=%.3f" % [tag, s]
							else:
								if ncol.a > 0.02 or absf(ncol.r - 128.0 / 255.0) > 0.02 or absf(ncol.g - 128.0 / 255.0) > 0.02 or ncol.b < 0.98:
									norm_align_ok = false
					if max_y != FOOT_Y:
						foot_ok = false
						bad_detail = "%s_r%dc%d_foot=%d" % [tag, r, c, max_y]
					if min_y < 1 or min_x < 0 or max_x >= cw:
						clip_ok = false
						bad_detail = "%s_r%dc%d_clip" % [tag, r, c]

		check.call(alpha_ok and mag_ok, "%s_binary_alpha_zero_magenta" % key, bad_detail)
		check.call(foot_ok and clip_ok, "%s_foot_y_92_and_zero_clip" % key, bad_detail)
		check.call(sat_ok, "%s_low_sat_le_062" % key, "max_sat=%.3f" % max_sat)
		check.call(norm_align_ok, "%s_normal_alpha_and_bg_aligned" % key)

		# Portraits: 0 magenta
		var bp_img := bp_tex.get_image()
		var dp_img := dp_tex.get_image()
		var p_mag_ok := true
		for py in range(256):
			for px in range(256):
				var bc := bp_img.get_pixel(px, py)
				if bc.a > 0.5 and _is_bad_magenta(bc):
					p_mag_ok = false
		for py in range(64):
			for px in range(64):
				var dc := dp_img.get_pixel(px, py)
				if dc.a > 0.5 and _is_bad_magenta(dc):
					p_mag_ok = false
		check.call(p_mag_ok, "%s_portraits_zero_magenta" % key)

		# Distinct silhouette vs hero walk r0c0
		var w_img := w_tex.get_image()
		var diff_alpha := 0
		for py in range(CELL_H):
			for px in range(64):
				if (hero_walk_img.get_pixel(px, py).a > 0.5) != (w_img.get_pixel(px, py).a > 0.5):
					diff_alpha += 1
		check.call(diff_alpha >= 80, "%s_distinct_silhouette_from_hero" % key, "diff=%d" % diff_alpha)

		# Recommended portrait_region covers head
		var r0 := _measure_cell_bbox(w_img, 0, 0, 64)
		body_heights[key] = r0.size.y
		var pr: Array = e.get("portrait_region", [])
		var pr_ok := false
		if pr.size() == 4:
			var rx := int(pr[0]); var ry := int(pr[1]); var rw := int(pr[2]); var rh := int(pr[3])
			pr_ok = rx >= 0 and ry >= 0 and rx + rw <= 64 and ry + rh <= 96 and ry <= r0.position.y and ry + rh >= r0.position.y + 28
		check.call(pr_ok, "%s_portrait_region_covers_head" % key, "top=%d h=%d pr=%s" % [r0.position.y, r0.size.y, str(pr)])

	check.call(total_frames_checked == 32 * EXPECTED_KEYS.size(), "checked_all_frames", "frames=%d" % total_frames_checked)
	check.call(all_imports_ok, "all_imports_compliant")

	# 5. Height hierarchy: blackrobe > twinblade, ironarm > twinblade
	var h_bl := int(body_heights.get("wudang_blackrobe", 0))
	var h_tw := int(body_heights.get("wudang_twinblade", 0))
	var h_ir := int(body_heights.get("wudang_ironarm", 0))
	var h_en := int(body_heights.get("wudang_enforcer", 0))
	check.call(h_bl > h_tw and h_ir > h_tw, "height_hierarchy_boss_above_twinblade", "iron=%d twin=%d black=%d enf=%d" % [h_ir, h_tw, h_bl, h_en])

	# 舞剑弟子（#70，#79 重画）：尺寸、法线、脚底和出格；身高和站岗弟子一致
	var drill := TextureLoader.load_tex("npc_wudang_sword_sheet.png")
	var drill_n := TextureLoader.load_tex("npc_wudang_sword_normal.png")
	check.call(drill != null and drill.get_size() == Vector2(2240, 192) and drill_n != null and drill_n.get_size() == Vector2(2240, 192), "drill_textures")
	check.call(_check_import("npc_wudang_sword_sheet.png.import", false) and _check_import("npc_wudang_sword_normal.png.import", true), "drill_imports")
	if drill != null:
		var dimg := drill.get_image()
		var guard_h := _measure_cell_bbox(TextureLoader.load_tex("npc_wudang_disciple_sheet.png").get_image(), 0, 0, 64).size.y
		var drill_bad: Array[String] = []
		var standing: Array[int] = [0, 12, 13] # 起势、收势、垂剑：站直的几格和站岗弟子一样高
		for r in range(2):
			for c in range(14):
				var b := _measure_cell_bbox(dimg, r, c, 160)
				if b.end.y - 1 != FOOT_Y or b.position.x < 1 or b.end.x > 159 or b.position.y < 1 or (c in standing and absi(b.size.y - guard_h) > 4):
					drill_bad.append("r%dc%d %s" % [r, c, b])
		var dn := drill_n.get_image()
		var px_bad := 0
		for y in range(dimg.get_height()):
			for x in range(dimg.get_width()):
				var c := dimg.get_pixel(x, y)
				var n := dn.get_pixel(x, y)
				var hi := maxf(c.r, maxf(c.g, c.b))
				var sat := (hi - minf(c.r, minf(c.g, c.b))) / maxf(hi, 0.001)
				var solid := c.a >= 0.98
				if (c.a > 0.02 and not solid) or solid != (n.a >= 0.98) or (solid and (n.b < 0.49 or sat > MAX_SAT + 0.005 or _is_bad_magenta(c))) or (solid and y % CELL_H == 0):
					px_bad += 1
		check.call(px_bad == 0, "drill_pixels_and_normals", "bad=%d" % px_bad)
		check.call(drill_bad.is_empty(), "drill_feet_height_and_margins", "guard_h=%d %s" % [guard_h, str(drill_bad)])
	# 一轮里十四格依次都走到，顺序不乱
	var seen: Array[int] = []
	var form_t := 0.0
	for d: float in MountainRegion.SWORD_FORM:
		form_t += d
	for i in range(int(form_t / 0.02)):
		var f := MountainRegion.sword_frame(float(i) * 0.02 + 0.001)
		if seen.is_empty() or seen[-1] != f:
			seen.append(f)
	check.call(seen == range(14) and MountainRegion.sword_frame(form_t + 0.01) == 0, "sword_form_plays_in_order", str(seen))

	# 6. BattleUnit & BattleHUD compatibility (4 new + 3 legacy heifeng + dummy fallback)
	var bm: BattleManager = main_node.get("battle_manager") as BattleManager
	check.call(bm != null and bm.hud != null, "battle_manager_and_hud_ready")
	if bm != null:
		await _check_skill_shows(check, main_node, bm)
	if bm != null and bm.hud != null:
		var holder := Node3D.new()
		main_node.add_child(holder)
		var new_unit_ok := true
		for key in EXPECTED_KEYS:
			var resolved := BattleUnit.resolve_enemy_sprite_paths(key)
			if str(resolved["walk_sheet"]) != "enemy_%s_walk_sheet.png" % key \
				or str(resolved["walk_normal"]) != "enemy_%s_walk_normal.png" % key \
				or str(resolved["combat_sheet"]) != "enemy_%s_combat_sheet.png" % key \
				or str(resolved["combat_normal"]) != "enemy_%s_combat_normal.png" % key:
				new_unit_ok = false
			var u := BattleUnit.new()
			holder.add_child(u)
			u.setup_bandit({
				"id": "test_" + key, "name": key, "sprite": key,
				"hp": 500, "atk": 90, "def": 30, "spd": 110, "cell": [8, 3],
			})
			if u._tex_walk == null or u._tex_combat == null or u._norm_walk == null or u._norm_combat == null \
				or not u._norm_walk.resource_path.ends_with("enemy_%s_walk_normal.png" % key):
				new_unit_ok = false
			if BattleHUD.resolve_enemy_portrait_file("bandit", key) != "portrait_%s.png" % key \
				or not (BattleHUD.get_order_portrait(u)["tex"] as Texture2D).resource_path.ends_with("portrait_%s.png" % key):
				new_unit_ok = false
		check.call(new_unit_ok, "battle_unit_and_hud_load_all_wudang_enemies")

		var legacy_ok := true
		for lkey in LEGACY_KEYS:
			var lres := BattleUnit.resolve_enemy_sprite_paths(lkey)
			if str(lres["walk_sheet"]) != "enemy_heifeng_%s_walk_sheet.png" % lkey \
				or str(lres["walk_normal"]) != "enemy_heifeng_%s_walk_normal.png" % lkey \
				or str(lres["combat_sheet"]) != "enemy_heifeng_%s_combat_sheet.png" % lkey \
				or str(lres["combat_normal"]) != "enemy_heifeng_%s_combat_normal.png" % lkey:
				legacy_ok = false
			var lu := BattleUnit.new()
			holder.add_child(lu)
			lu.setup_bandit({
				"id": "test_hf_" + lkey, "name": lkey, "sprite": lkey,
				"hp": 500, "atk": 90, "def": 30, "spd": 110, "cell": [8, 3],
			})
			if lu._tex_walk == null or lu._tex_combat == null or lu._norm_walk == null or lu._norm_combat == null \
				or not lu._norm_walk.resource_path.ends_with("enemy_heifeng_%s_walk_normal.png" % lkey):
				legacy_ok = false
			if BattleHUD.resolve_enemy_portrait_file("bandit", lkey) != "portrait_heifeng_%s.png" % lkey \
				or not (BattleHUD.get_order_portrait(lu)["tex"] as Texture2D).resource_path.ends_with("portrait_heifeng_%s.png" % lkey):
				legacy_ok = false
		var fallback_p := BattleHUD.resolve_enemy_portrait_file("bandit", "__nonexistent_variant__")
		var fallback_u := BattleUnit.resolve_enemy_sprite_paths("__nonexistent_variant__")
		legacy_ok = legacy_ok and fallback_p == "portrait_dummy.png" and str(fallback_u["walk_normal"]) == "swordsman_normal.png" and str(fallback_u["combat_normal"]) == "swordsman_combat_normal.png"
		check.call(legacy_ok, "battle_unit_and_hud_legacy_heifeng_and_fallback_compat")

		bm.hud.update_enemy_card(null)
		holder.queue_free()

	_finish(tree, failures, int(stats["passed"]))


static func _finish(tree: SceneTree, failures: Array[String], passed: int) -> void:
	if failures.is_empty():
		print("[WUDANG_ENEMY_VERIFY_PASS] All %d wudang-enemy-sprites checks passed!" % passed)
		tree.quit(0)
	else:
		print("[WUDANG_ENEMY_VERIFY_FAIL] %d failed, %d passed: %s" % [failures.size(), passed, "; ".join(failures)])
		tree.quit(1)


## 实机验收抓拍：独立捕获模式，绝不修改默认遭遇或游戏数据
static func setup_capture(main_node: Node3D, view: String) -> void:
	var bm: BattleManager = main_node.get("battle_manager") as BattleManager
	bm.set_encounter(BattleManager.ENCOUNTER_BANDITS)
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)

	# 隐藏既有劫匪占位，放置 4 名新武当敌人用于同台实机审图
	var specs := [
		{"key": "wudang_ironarm", "name": "铁臂散修", "sub": "江湖拳师", "cell": Vector2i(8, 4), "pr": [12, 10, 40, 40], "facing": Vector2i(-1, 0), "hp": 720},
		{"key": "wudang_twinblade", "name": "双刀散修", "sub": "短兵好手", "cell": Vector2i(9, 6), "pr": [12, 14, 40, 40], "facing": Vector2i(-1, 0), "hp": 540},
		{"key": "wudang_blackrobe", "name": "黑袍首领", "sub": "玄阴掌魁首", "cell": Vector2i(10, 4), "pr": [12, 6, 40, 40], "facing": Vector2i(-1, 0), "hp": 960},
		{"key": "wudang_enforcer", "name": "武当执法弟子", "sub": "戒律院", "cell": Vector2i(7, 7), "pr": [12, 12, 40, 40], "facing": Vector2i(-1, 0), "hp": 620},
	]
	if view == "shen":
		specs[0].merge({"key": "wudang_shen", "name": "沈青鸢", "sub": "武当二师姐"}, true)
	if FileAccess.file_exists(MANIFEST_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if parsed is Dictionary:
			for ev in (parsed as Dictionary).get("enemies", []):
				if ev is Dictionary:
					for s in specs:
						if str(s["key"]) == str((ev as Dictionary).get("sprite", "")):
							s["pr"] = (ev as Dictionary).get("portrait_region", s["pr"])

	for d in bm.dummies:
		d.visible = false
		d.is_alive = false

	var units: Array[BattleUnit] = []
	for i in range(specs.size()):
		var s: Dictionary = specs[i]
		var u := BattleUnit.new()
		u.name = "Capture_" + str(s["key"])
		bm.add_child(u)
		u.setup_bandit({
			"id": "cap_" + str(s["key"]),
			"name": str(s["name"]),
			"subtitle": str(s["sub"]),
			"sprite": str(s["key"]),
			"portrait_region": s["pr"],
			"hp": int(s["hp"]),
			"atk": 110,
			"def": 40,
			"spd": 120 - i * 4,
			"cell": [int((s["cell"] as Vector2i).x), int((s["cell"] as Vector2i).y)],
			"facing": [int((s["facing"] as Vector2i).x), int((s["facing"] as Vector2i).y)],
		})
		units.append(u)

	bm.hero.set_grid_cell(Vector2i(4, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	bm.hero.set_sheet("walk")
	bm.hero.set_frame(0)
	bm.grid.clear_all_tiles()

	# 顶部行动条展示 4 名新敌人 + 主角
	var order: Array[BattleUnit] = [bm.hero, units[2], units[0], units[3], units[1]]
	bm.hud.update_turn_order(order, bm.hero)
	bm.hud.update_unit_overlays([bm.hero, units[0], units[1], units[2], units[3]], bm.hero, main_node.get("camera") as Camera3D)

	var bstage: BattleStage = bm.stage
	var cam: Camera3D = main_node.get("camera") as Camera3D
	var ws: WaterSystem = main_node.get("water_system") as WaterSystem
	var dof_on: bool = bool(main_node.get("dof_enabled"))
	if view == "combat":
		# 出招近景：4 名新敌人同时切至 Combat 发力帧（Col 2），视角拉近审阅刀剑/重拳/玄阴掌与法线受光
		units[0].set_grid_cell(Vector2i(7, 4), true)
		units[1].set_grid_cell(Vector2i(8, 6), true)
		units[2].set_grid_cell(Vector2i(9, 4), true)
		units[3].set_grid_cell(Vector2i(6, 6), true)
		for u in units:
			u.set_facing_dir(Vector2i(-1, 0))
			u.set_sheet("combat")
			u.set_frame(2)
		bm.hud.update_enemy_card(units[2])
		bm.hud.set_encounter_info("武当敌方实机验收 · 出招近景", "验收: 招式近景", true)
		var focus := (units[0].position + units[1].position + units[2].position + units[3].position) * 0.25
		bstage.enter_cinematic_camera(focus, 11.2, 8.2, 28.0, 0.1, 0.0, 1.02, 0.12, true)
		bstage.apply_camera(cam, ws, 0.0, true, dof_on)
	elif view == "shen":
		# 沈青鸢出剑近景，另外三人站到画外
		for i in range(1, 4):
			units[i].set_grid_cell(Vector2i(12, i), true)
			units[i].visible = false
		units[0].set_grid_cell(Vector2i(6, 5), true)
		units[0].set_facing_dir(Vector2i(-1, 0))
		units[0].set_sheet("combat")
		units[0].set_frame(2)
		units = [units[0]] as Array[BattleUnit]
		bm.hud.update_turn_order([bm.hero, units[0]] as Array[BattleUnit], bm.hero)
		bm.hud.update_enemy_card(units[0])
		bm.hud.set_encounter_info("接师姐三招", "验收: 沈青鸢出剑", true)
		bstage.enter_cinematic_camera((bm.hero.position + units[0].position) * 0.5, 10.5, 9.2, 28.0, 0.1, 0.0, 0.98, 0.12, true)
		bstage.apply_camera(cam, ws, 0.0, true, dof_on)
	elif view == "hud":
		# HUD 头像展示：聚焦武当执法弟子，右侧铜金菱形头像框 + 底部信息 + 四人正面同台
		units[0].set_grid_cell(Vector2i(7, 4), true)
		units[1].set_grid_cell(Vector2i(8, 5), true)
		units[2].set_grid_cell(Vector2i(9, 4), true)
		units[3].set_grid_cell(Vector2i(6, 5), true)
		for u in units:
			u.set_facing_dir(Vector2i(0, 1))
			u.set_sheet("walk")
			u.set_frame(0)
		bm.hud.update_enemy_card(units[3])
		bm.hud.set_encounter_info("武当敌方实机验收 · 正面与头像", "验收: 执法弟子头像", true)
		var focus_h := (units[0].position + units[1].position + units[2].position + units[3].position) * 0.25
		bstage.enter_cinematic_camera(focus_h, 10.5, 9.2, 28.0, 0.1, 0.0, 0.98, 0.12, true)
		bstage.apply_camera(cam, ws, 0.0, true, dof_on)
	else:
		# 默认 lineup：战棋俯视标准列阵，整个战场清晰对比 4 名新敌人身高层次与配色区分
		bm.hud.update_enemy_card(units[0])
		bm.hud.set_encounter_info("武当敌方实机验收 · 全员列阵", "验收: 散修与执法", true)
		bstage.exit_cinematic_camera(0.1, true)
		bstage.set_focus_closeup(false)
		bstage.cam_zoom_t = 0.50
		bstage.apply_camera(cam, ws, 0.0, true, dof_on)
	bm.hud.update_battle_state(
		bm.hero, [0, 0, 0, 0, 0, 0], 0, 1, false, 1.0, false, "V 碧海青莲"
	)
	var shown: Array[BattleUnit] = [bm.hero]
	shown.append_array(units)
	bm.hud.update_unit_overlays(shown, bm.hero, cam)
	# Also swap bm.dummies so BattleManager._process projects the 4 capture units instead of hidden bandits
	bm.dummies = units
	bm.all_units = shown


## 对手使武当武功（任务 #99）：每一招都有演出，拳掌空手、剑法持剑，演完站好，伤害和瞬时结算一样
static func _check_skill_shows(check: Callable, main_node: Node3D, bm: BattleManager) -> void:
	var enemy_skills: Dictionary = EnemyAI.load_data()["enemy_skills"]
	var want: Array = enemy_skills.keys().filter(func(k: String) -> bool: return k.begins_with("wd_") or k.begins_with("hunt_"))
	var missing := want.filter(func(k: String) -> bool: return not EnemySkillShow.has_show(k))
	check.call(want.size() >= 10 and missing.is_empty(), "every_wudang_foe_skill_has_a_show", str(missing))
	for v: String in ["npc_wudang_song", "npc_wudang_disciple", "enemy_wudang_shen", "enemy_wudang_qingxu"]:
		var ok := true
		for t: String in ["combat", "palm"]:
			for n: String in ["sheet", "normal"]:
				var tex := load(TEX_DIR + "%s_%s_%s.png" % [v, t, n]) as Texture2D
				ok = ok and tex != null and tex.get_size() == Vector2(512, 384) and _check_import("%s_%s_%s.png.import" % [v, t, n], n == "normal")
		check.call(ok, v + "_has_combat_and_palm_sheets")
	for v: String in ["npc_wudang_song", "npc_wudang_disciple", "enemy_wudang_shen", "enemy_wudang_qingxu", "enemy_wudang_enforcer"]:
		var holes: Array = []
		for n: String in ["sheet", "normal"]:
			var file := "%s_sweep_%s.png" % [v, n]
			var tex := load(TEX_DIR + file) as Texture2D if ResourceLoader.exists(TEX_DIR + file) else null
			if tex == null or tex.get_size() != Vector2(960, 384) or not _check_import(file + ".import", n == "normal"):
				holes.append(file)
				continue
			var pic := tex.get_image()
			for i in range(24):
				if pic.get_region(Rect2i(i % 6 * 160, i / 6 * 96, 160, 96)).get_used_rect().size == Vector2i.ZERO:
					holes.append([n, i])
		check.call(holes.is_empty(), v + "_has_a_full_sweep_sheet", str(holes))
	for c: Array in [["wudang_trial_shen", "wd_yunshou", "palm"], ["wudang_trial_shen", "wd_shen_liuyun", "combat"], ["wudang_trial_shen", "wd_shen_liangyi", "sweep"], ["wudang_trial_shen", "wd_shen_taiji", "sweep"], ["wudang_spar_song", "wd_liangyi_sweep", "sweep"], ["wudang_grad_qingxu", "wd_taiji_guard", "palm"], ["wudang_grad_qingxu", "wd_taiji_sweep", "sweep"],
		["wudang_spar_array", "wd_liangyi_sweep", "sweep"], ["wudang_hunt_squad", "hunt_liangyi_array", "sweep"], ["wudang_spar_song", "wd_liangyi_sweep", "combat"]]: # 最后一个拿掉六帧的扫，要退回四列
		var dmg: Array[int] = []
		var after: Array = []
		var sheets := {}
		var cols: Array[int] = [] # 扫的六帧按什么顺序放的
		var fx := 0
		for instant: bool in [true, false]:
			main_node.call("request_encounter_battle", c[0], true)
			bm.set_simulation_frozen(true)
			bm.set_combat_rng_override(0.99)
			var foe := bm.dummies[0]
			foe.set_grid_cell(bm.hero.grid_cell + Vector2i(2, 0), true)
			foe.base_move = 1
			foe.channel_cd = 9 # 别先去运功
			if c[2] == "combat":
				foe._sword_moves.clear()
			foe.enemy_skill_ids.assign([c[1]])
			foe.enemy_cooldowns = {c[1]: 0}
			foe.qi = foe.max_qi
			foe.hp = int(foe.max_hp * 0.65)
			var hp := bm.hero.hp
			if instant:
				await bm._execute_bandit_turn(foe, true)
			else:
				var done := [false]
				var act := func() -> void:
					await bm._execute_bandit_turn(foe, false)
					done[0] = true
				act.call()
				var cut := false # 演的时候真的切过镜、压过暗
				var t0 := Time.get_ticks_msec()
				while not done[0] and Time.get_ticks_msec() - t0 < 12000:
					sheets[foe.active_sheet] = true
					if foe.active_sheet == "sweep" and (cols.is_empty() or cols[-1] != foe.anim_frame):
						cols.append(foe.anim_frame)
					fx = maxi(fx, bm.wudang_vfx.get_child_count())
					cut = cut or bm.stage.is_cinematic_active() and bm.atmosphere_system.get_cinematic_dim() > 0.05
					await main_node.get_tree().process_frame
				check.call(cut == EnemySkillShow.SHOWS[c[1]].has("cam"), "%s_cuts_in_only_when_told" % c[1])
				check.call(not bm.stage.is_cinematic_active() and bm.atmosphere_system.get_cinematic_dim() < 0.01, "%s_gives_the_camera_back" % c[1])
				check.call(done[0] and foe.active_sheet == "walk" and foe.anim_frame == 0 and foe._lunge_offset == Vector3.ZERO, "%s_ends_standing" % c[1])
			dmg.append(hp - bm.hero.hp)
			after.append([foe.hp, foe.guard_turns])
			check.call(str(bm.last_enemy_plan.get("skill_id", "")) == c[1], "%s_was_cast" % c[1])
			bm.set_combat_rng_override(-1.0)
			main_node.call("_exit_battle_immediate")
		check.call(sheets.has(c[2]) and fx > 0, "%s_uses_%s_and_vfx" % [c[1], c[2]], "%s fx=%d" % [sheets.keys(), fx])
		if c[2] == "sweep":
			var want_cols: Array = {"liangyi": [0, 1, 2, 3, 4, 3, 5], "rings": [0, 1, 2, 3, 5], "taiji": [0, 1, 2, 3, 5]}[EnemySkillShow.SHOWS[c[1]]["fx"]]
			check.call(str(cols) == str(want_cols) and not sheets.has("combat"), "%s_sweep_frames_in_order" % c[1], str(cols))
		check.call(dmg[0] == dmg[1], "%s_same_damage_as_instant" % c[1], str(dmg))
		check.call(after[0] == after[1], "%s_same_self_effect_as_instant" % c[1], str(after))
	# 第三招压暗切镜的当口退出战斗：镜头和天色都要还回来
	main_node.call("request_encounter_battle", "wudang_trial_shen", true)
	bm.set_simulation_frozen(true)
	bm.dummies[0].script_step = 2
	bm._execute_bandit_turn(bm.dummies[0], false)
	var t_dim := Time.get_ticks_msec()
	while not (bm.stage.is_cinematic_active() and bm.atmosphere_system.get_cinematic_dim() > 0.05) and Time.get_ticks_msec() - t_dim < 8000:
		await main_node.get_tree().process_frame
	var dimmed := bm.stage.is_cinematic_active() and bm.atmosphere_system.get_cinematic_dim() > 0.05
	main_node.call("_exit_battle_immediate")
	await main_node.get_tree().create_timer(0.3).timeout
	check.call(dimmed and not bm.stage.is_cinematic_active() and bm.atmosphere_system.get_cinematic_dim() < 0.01 and bm.wudang_vfx.get_child_count() == 0, "leaving_mid_taiji_restores_camera_and_light", str(dimmed))
	# 演到一半退出战斗：特效清掉，人不卡在半路，下一场照常打
	main_node.call("request_encounter_battle", "wudang_trial_shen", true)
	bm.set_simulation_frozen(true)
	var caster := bm.dummies[0]
	caster.set_grid_cell(bm.hero.grid_cell + Vector2i(2, 0), true)
	caster.enemy_skill_ids.assign(["wd_yunshou"])
	caster.enemy_cooldowns = {"wd_yunshou": 0}
	caster.qi = caster.max_qi
	bm._execute_bandit_turn(caster, false)
	var t1 := Time.get_ticks_msec()
	while bm.wudang_vfx.get_child_count() == 0 and Time.get_ticks_msec() - t1 < 6000:
		await main_node.get_tree().process_frame
	var began := bm.wudang_vfx.get_child_count() > 0
	main_node.call("_exit_battle_immediate")
	await main_node.get_tree().create_timer(0.3).timeout
	check.call(began and bm.wudang_vfx.get_child_count() == 0 and not bm.is_active, "leaving_mid_show_clears_vfx")
	main_node.call("request_encounter_battle", "wudang_trial_shen", true)
	check.call(bm.is_active and bm.dummies[0].active_sheet == "walk" and bm.dummies[0]._lunge_offset == Vector3.ZERO, "next_fight_starts_clean")
	# 师姐走位用 12 帧的跑，停下回到站姿；别人照旧四帧
	var shen := bm.dummies[0]
	shen.set_grid_cell(bm.hero.grid_cell + Vector2i(4, 0), true)
	var path: Array[Vector2i] = [shen.grid_cell + Vector2i(0, 1), shen.grid_cell + Vector2i(0, 2), shen.grid_cell + Vector2i(0, 3)]
	var walked := [false]
	var cols := {}
	var run_w := 0.0
	(func() -> void:
		await bm._animate_unit_path(shen, path, bm._cast_generation)
		walked[0] = true).call()
	var t2 := Time.get_ticks_msec()
	while not walked[0] and Time.get_ticks_msec() - t2 < 5000:
		if shen.active_sheet == "run":
			cols[shen.anim_frame] = true
			run_w = (shen.sprite_mesh.mesh as QuadMesh).size.x
		await main_node.get_tree().process_frame
	check.call(shen.has_gait() and cols.size() >= 9 and (cols.keys().max() as int) > 3 and is_equal_approx(run_w, 96.0 * PlayerController.PIXEL_SIZE), "shen_runs_with_twelve_frames", "%s w=%.3f" % [cols.keys(), run_w])
	check.call(walked[0] and shen.active_sheet == "walk" and shen.anim_frame == 0 and shen.grid_cell == path[2], "shen_stops_standing")
	main_node.call("_exit_battle_immediate")
	# 走到一半退出战斗，再开一场照样站好；没有 12 帧的人走完也回到站姿
	main_node.call("request_encounter_battle", "wudang_trial_shen", true)
	bm.set_simulation_frozen(true)
	shen = bm.dummies[0]
	var far: Array[Vector2i] = [shen.grid_cell + Vector2i(0, 1), shen.grid_cell + Vector2i(0, 2)]
	bm._animate_unit_path(shen, far, bm._cast_generation)
	await main_node.get_tree().process_frame
	main_node.call("_exit_battle_immediate")
	await main_node.get_tree().process_frame
	main_node.call("request_encounter_battle", "wudang_trial_shen", true)
	check.call(bm.dummies[0].active_sheet == "walk" and bm.dummies[0].anim_frame == 0, "shen_stands_after_quitting_mid_run")
	main_node.call("_exit_battle_immediate")
	main_node.call("request_encounter_battle", "wudang_stair_thugs", true)
	bm.set_simulation_frozen(true)
	var thug := bm.dummies[0]
	var near: Array[Vector2i] = [thug.grid_cell + Vector2i(0, 1)]
	await bm._animate_unit_path(thug, near, bm._cast_generation)
	check.call(not thug.has_gait() and thug.active_sheet == "walk" and thug.anim_frame == 0 and thug.grid_cell == near[0], "four_frame_foe_walks_as_before")
	main_node.call("_exit_battle_immediate")
	# 宋明远：也用 12 帧跑，图每格 64 宽，不能拉宽
	main_node.request_encounter_battle("wudang_spar_song", true)
	bm.set_simulation_frozen(true)
	var song := bm.dummies[0]
	song.set_sheet("run")
	song.set_frame(11)
	check.call(song.has_gait() and is_equal_approx((song.sprite_mesh.mesh as QuadMesh).size.x, 64.0 * PlayerController.PIXEL_SIZE) and song.sprite_mat.get_shader_parameter("grid_size") == Vector2(12.0, 4.0) and (song.sprite_mat.get_shader_parameter("frame_coords") as Vector2).x == 11.0, "song_runs_with_twelve_frames")
	main_node.call("_exit_battle_immediate")
	# 门派和村民这批人：走和跑都齐，清虚的拂尘长，每格宽 96
	var lack: Array[String] = []
	for who: String in ["npc_wudang_disciple", "wudang_qingxu", "npc_wudang_songhe", "npc_ye_congan", "npc_civ_03", "npc_zhou", "npc_zhao", "npc_luobo", "npc_envoy", "npc_ly_xu"]:
		var pair := BattleUnit.gait_sheets(who)
		var w := (96.0 if who.ends_with("qingxu") else 64.0) * 12.0
		for k: String in ["gait", "run"]:
			if not pair.has(k) or pair[k][0].get_size() != Vector2(w, 384.0) or pair[k][1].get_size() != Vector2(w, 384.0):
				lack.append(who + "_" + k)
			var file := "npc_%s_%s" % [who.trim_prefix("npc_"), k]
			if not _check_import(file + "_sheet.png.import", false) or not _check_import(file + "_normal.png.import", true):
				lack.append(file + ".import")
	check.call(lack.is_empty(), "sect_and_village_walk_and_run", str(lack))
	var master := CutsceneActor.new()
	main_node.add_child(master)
	master.setup_npc("npc_wudang_qingxu_sheet.png", "npc_wudang_qingxu_normal.png")
	var wide: Array[float] = [master._quad.size.x / PlayerController.PIXEL_SIZE]
	for run: bool in [false, true]:
		master.moving = true
		master.running = run
		master.apply()
		wide.append(master._quad.size.x / PlayerController.PIXEL_SIZE)
	master.moving = false
	master.apply()
	wide.append(master._quad.size.x / PlayerController.PIXEL_SIZE)
	check.call(roundi(wide[1]) == 96 and roundi(wide[2]) == 96 and is_equal_approx(wide[0], wide[3]), "qingxu_whisk_fits", str(wide))
	master.free()
	# 学剑法的演示，照 ArtShow 从头演到尾：主角用六帧的刺、扫、运剑；师父有“扫”的用扫，刺退回四列，没有扫的全退回四列
	var show_vfx := WudangSkillVFX.new()
	main_node.add_child(show_vfx)
	for who: String in ["hero", "npc_wudang_song", "npc_wudang_qingxu", "npc_wudang_song_no_sweep"]:
		var doer := CutsceneActor.new()
		main_node.add_child(doer)
		var hero_does := who == "hero"
		if hero_does:
			doer.setup_player(main_node.get("player") as PlayerController)
		else:
			var stem := who.trim_suffix("_no_sweep")
			doer.setup_npc(stem + "_sheet.png", stem + "_normal.png")
			doer.add_art_sheets(stem)
			if who.ends_with("_no_sweep"):
				doer._tex.erase("art_sweep")
		var bad: Array[String] = []
		# 武功、主角的表、主角每拍的列、四列出招表每拍的列、用自己的扫时每拍的列、几声剑
		for sword: Array in [["taiyi_sword", "thrust", [0, 2, 3, 5], [0, 1, 2, 3], [], 1], ["liuyun_sword", "thrust", [0, 1, 2, 3, 4, 5], [0, 1, 1, 2, 2, 3], [], 1],
			["liangyi_sword", "sweep", [0, 1, 2, 3, 4, 3, 5], [0, 1, 1, 2, 1, 2, 3], [0, 1, 2, 3, 4, 3, 5], 2],
			["taiji_sword", "form", [0, 1, 2, 1, 1, 3, 4, 5], [0, 1, 2, 1, 1, 2, 2, 3], [0, 1, 3, 1, 1, 3, 4, 5], 1],
			["zhenwu_sword", "form", [0, 1, 1, 1, 3, 3, 3, 4, 5], [0, 1, 1, 1, 2, 2, 2, 2, 3], [0, 1, 1, 1, 3, 3, 3, 4, 5], 1]]:
			var by_sweep := not hero_does and doer._tex.has("art_sweep") and not (sword[4] as Array).is_empty()
			var pose_cols: Array = sword[2] if hero_does else sword[4] if by_sweep else sword[3]
			var pose_sheet := str(sword[1]) if hero_does else "art_sweep" if by_sweep else "art_combat"
			var cell := 160 if hero_does or by_sweep else 128
			var sounds: Array[String] = []
			var show := ArtShow.new()
			show.vfx = show_vfx
			show.on_shake = func(_amp: float) -> void: pass
			show.on_sfx = func(id: String) -> void:
				if id != "":
					sounds.append(id)
			show.start(doer, sword[0])
			var beat_cols := []
			var looks := {}
			var over := false
			for i in range(1200):
				var before := show._next
				over = show.tick(0.005)
				if show._next == before:
					continue
				beat_cols.append(roundi((doer._mat.get_shader_parameter("frame_coords") as Vector2).x))
				var quad := (doer.player.sprite_mesh.mesh as QuadMesh) if hero_does else doer._quad
				looks["%s %d %d" % [doer.player.active_sheet if hero_does else doer._sheet, roundi((doer._mat.get_shader_parameter("grid_size") as Vector2).x), roundi(quad.size.x / PlayerController.PIXEL_SIZE)]] = true
				if over:
					break
			while not over:
				over = show.tick(0.05)
			show_vfx.clear_all()
			var stand := (doer.player.active_sheet if hero_does else doer._sheet) == "walk"
			if beat_cols != pose_cols or looks.keys() != ["%s %d %d" % [pose_sheet, 6 if cell == 160 else 4, cell]] or sounds.size() != int(sword[5]) or not stand:
				bad.append("%s %s %s %d声 %s" % [sword[0], beat_cols, looks.keys(), sounds.size(), stand])
		check.call(bad.is_empty(), "sword_lesson_%s" % who, str(bad))
		doer.free()
	show_vfx.free()
	# 老翁没有跑步图，剧情里让他跑就用走路图
	var elder := CutsceneActor.new()
	main_node.add_child(elder)
	elder.setup_npc("npc_ly_elder_man_sheet.png", "npc_ly_elder_man_normal.png")
	elder.moving = true
	elder.running = true
	elder.apply()
	check.call(elder._sheet == "gait" and is_equal_approx(elder._quad.size.x, 64.0 * PlayerController.PIXEL_SIZE), "elder_without_run_walks", elder._sheet)
	elder.free()
	# 走和跑的图：四向各 12 帧，跑和走画法不同，剧情里也用得上
	var g := BattleUnit.gait_sheets("wudang_shen")
	check.call(g["gait"][0].get_size() == Vector2(768, 384) and g["run"][0].get_size() == Vector2(1152, 384) and g["gait"][1].get_size() == Vector2(768, 384) and g["run"][1].get_size() == Vector2(1152, 384) and BattleUnit.gait_sheets("beast_wolf").is_empty(), "shen_gait_sheets")
	var actor := CutsceneActor.new()
	main_node.add_child(actor)
	actor.setup_npc("npc_wudang_shen_sheet.png", "npc_wudang_shen_normal.png")
	actor.add_moves("wudang_shen")
	var seen := {}
	for mode: bool in [false, true]:
		actor.moving = true
		actor.running = mode
		for i in range(12):
			actor._anim_t = (float(i) + 0.5) / (PlayerController.RUN_FPS if mode else PlayerController.WALK_FPS)
			actor.apply()
			seen["%s%d" % [actor._sheet, int((actor._mat.get_shader_parameter("frame_coords") as Vector2).x)]] = true
	check.call(seen.size() == 24 and is_equal_approx(actor._quad.size.x, 96.0 * PlayerController.PIXEL_SIZE), "shen_walks_and_runs_in_scenes", str(seen.size()))
	actor.moving = false
	actor.apply()
	check.call((actor._mat.get_shader_parameter("grid_size") as Vector2).x == 4.0 and is_equal_approx(actor._quad.size.x, 64.0 * PlayerController.PIXEL_SIZE), "shen_scene_stand_restores_sheet")
	actor.free()
