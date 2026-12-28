class_name NpcSpritesVerify
extends RefCounted

## 看板 #14 自动化无头门禁：--verify-npc-sprites
## 校验全部 11 套洛阳与武当正式 NPC 的 catalog 元数据、精灵表/法线/头像加载、
## 严格尺寸(256x384 / 64x64)、二值化透明与零品红残留、脚底锚定(foot_y=92±1)、
## 低饱和国风色域(sat<=0.62)、松鹤少年身高比例、OpenGL 法线背景与归一化合法性、
## 以及全部 33 个 .import 无损 Nearest 无 mipmap 配置。

const CATALOG_PATH := "res://data/npc_sprite_catalog.json"
const TEX_DIR := "res://assets/textures/"
const EXPECTED_NPC_COUNT := 18
const EXPECTED_SHEET_W := 256
const EXPECTED_SHEET_H := 384
const EXPECTED_CELL_W := 64
const EXPECTED_CELL_H := 96
const EXPECTED_FOOT_Y := 92
const EXPECTED_PORTRAIT_SIZE := 64
const MAX_ALLOWED_SAT := 0.62


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.physics_frame
	await tree.process_frame

	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[NPC_OK] %s %s" % [label, detail])
		else:
			var msg := "%s FAILED %s" % [label, detail]
			print("[NPC_FAIL] " + msg)
			failures.append(msg)

	# 1. Load & validate catalog JSON
	var cat_abs := ProjectSettings.globalize_path(CATALOG_PATH)
	check.call(FileAccess.file_exists(CATALOG_PATH), "catalog_json_exists", cat_abs)
	var cat_text := FileAccess.get_file_as_string(CATALOG_PATH)
	var parsed: Variant = JSON.parse_string(cat_text)
	var cat_ok: bool = typeof(parsed) == TYPE_DICTIONARY and int((parsed as Dictionary).get("schema_version", 0)) == 1
	check.call(cat_ok, "catalog_json_schema_v1")
	if not cat_ok:
		_finish(tree, failures, int(stats["passed"]))
		return

	var npcs: Array = (parsed as Dictionary).get("npcs", [])
	check.call(npcs.size() == EXPECTED_NPC_COUNT, "catalog_has_all_npcs", "count=%d" % npcs.size())

	var seen_ids := {}
	var expected_replaces := {"npc_zhou": true, "npc_envoy": true, "npc_zhao": true}
	var adult_front_h: int = 74
	var songhe_front_h: int = 0

	for entry_v in npcs:
		if typeof(entry_v) != TYPE_DICTIONARY:
			check.call(false, "npc_entry_is_dict")
			continue
		var e: Dictionary = entry_v
		var nid := str(e.get("id", ""))
		var sheet_file := str(e.get("sheet", ""))
		var norm_file := str(e.get("normal", ""))
		var port_file := str(e.get("portrait", ""))

		var unique_ok := nid != "" and not seen_ids.has(nid)
		seen_ids[nid] = true
		var req_fields_ok := (
			unique_ok
			and str(e.get("name", "")) != ""
			and str(e.get("faction", "")) != ""
			and int(e.get("foot_y", -1)) == EXPECTED_FOOT_Y
			and sheet_file != ""
			and norm_file != ""
			and port_file != ""
		)
		check.call(req_fields_ok, "%s_catalog_fields" % nid)

		# 2. Verify textures load in Godot
		var sheet_tex := TextureLoader.load_tex(sheet_file)
		var norm_tex := TextureLoader.load_tex(norm_file)
		var port_tex := TextureLoader.load_tex(port_file)
		check.call(
			sheet_tex != null and sheet_tex.get_width() == EXPECTED_SHEET_W and sheet_tex.get_height() == EXPECTED_SHEET_H
			and norm_tex != null and norm_tex.get_width() == EXPECTED_SHEET_W and norm_tex.get_height() == EXPECTED_SHEET_H
			and port_tex != null and port_tex.get_width() == EXPECTED_PORTRAIT_SIZE and port_tex.get_height() == EXPECTED_PORTRAIT_SIZE,
			"%s_textures_load_exact_sizes" % nid,
			"sheet=%s norm=%s port=%s" % [
				str(Vector2i(sheet_tex.get_width(), sheet_tex.get_height()) if sheet_tex else Vector2i.ZERO),
				str(Vector2i(norm_tex.get_width(), norm_tex.get_height()) if norm_tex else Vector2i.ZERO),
				str(Vector2i(port_tex.get_width(), port_tex.get_height()) if port_tex else Vector2i.ZERO),
			]
		)

		# 有走路图的人，走路图也要在、尺寸和导入都要对
		if e.has("walk_sheet"):
			var walk_bad: Array[String] = []
			for key: String in ["walk_sheet", "walk_normal"]:
				var wt := TextureLoader.load_tex(str(e.get(key, "")))
				if wt == null or wt.get_width() != EXPECTED_SHEET_W or wt.get_height() != EXPECTED_SHEET_H:
					walk_bad.append(key)
				walk_bad.append_array(_check_import_file(TEX_DIR + str(e.get(key, "")) + ".import", key == "walk_normal"))
			check.call(walk_bad.is_empty(), "%s_walk_sheets" % nid, str(walk_bad))

		# 3. Verify lossless .import settings (no mipmap, no VRAM compress, correct normal flag)
		var imp_errs := _check_import_file(TEX_DIR + sheet_file + ".import", false)
		imp_errs.append_array(_check_import_file(TEX_DIR + norm_file + ".import", true))
		imp_errs.append_array(_check_import_file(TEX_DIR + port_file + ".import", false))
		check.call(imp_errs.is_empty(), "%s_lossless_nearest_imports" % nid, str(imp_errs))

		# 4. Raw pixel integrity checks (binary alpha, zero magenta, foot_y=92±1, sat<=0.62, normal alignment)
		var sheet_img := Image.load_from_file(ProjectSettings.globalize_path(TEX_DIR + sheet_file))
		var norm_img := Image.load_from_file(ProjectSettings.globalize_path(TEX_DIR + norm_file))
		var port_img := Image.load_from_file(ProjectSettings.globalize_path(TEX_DIR + port_file))

		if sheet_img == null or norm_img == null or port_img == null:
			check.call(false, "%s_raw_images_readable" % nid)
			continue

		var non_binary := 0
		var nonzero_tr_rgb := 0
		var magenta_px := 0
		var max_sat := 0.0
		var norm_bg_bad := 0
		var norm_z_bad := 0
		var norm_len_bad := 0

		for y in range(EXPECTED_SHEET_H):
			for x in range(EXPECTED_SHEET_W):
				var sc := sheet_img.get_pixel(x, y)
				var nc := norm_img.get_pixel(x, y)
				var a255 := roundi(sc.a * 255.0)
				if a255 != 0 and a255 != 255:
					non_binary += 1
				if a255 == 0:
					if roundi(sc.r * 255.0) != 0 or roundi(sc.g * 255.0) != 0 or roundi(sc.b * 255.0) != 0:
						nonzero_tr_rgb += 1
					if roundi(nc.r * 255.0) != 128 or roundi(nc.g * 255.0) != 128 or roundi(nc.b * 255.0) != 255:
						norm_bg_bad += 1
				else:
					var r255 := roundi(sc.r * 255.0)
					var g255 := roundi(sc.g * 255.0)
					var b255 := roundi(sc.b * 255.0)
					if r255 > 210 and g255 < 60 and b255 > 210:
						magenta_px += 1
					var sat := sc.s
					if sat > max_sat:
						max_sat = sat
					var nr := roundi(nc.r * 255.0)
					var ng := roundi(nc.g * 255.0)
					var nb := roundi(nc.b * 255.0)
					if nb < 128:
						norm_z_bad += 1
					var vx := (float(nr) / 255.0) * 2.0 - 1.0
					var vy := (float(ng) / 255.0) * 2.0 - 1.0
					var vz := (float(nb) / 255.0) * 2.0 - 1.0
					var vlen := sqrt(vx * vx + vy * vy + vz * vz)
					if vlen < 0.88 or vlen > 1.14:
						norm_len_bad += 1

		check.call(
			non_binary == 0 and nonzero_tr_rgb == 0 and magenta_px == 0,
			"%s_binary_alpha_zero_magenta" % nid,
			"non_bin=%d nz_tr=%d mag=%d" % [non_binary, nonzero_tr_rgb, magenta_px]
		)
		check.call(max_sat <= MAX_ALLOWED_SAT, "%s_low_saturation_guofeng" % nid, "sat_max=%.3f" % max_sat)
		check.call(
			norm_bg_bad == 0 and norm_z_bad == 0 and norm_len_bad == 0,
			"%s_opengl_normal_aligned_unit" % nid,
			"bg_bad=%d z_bad=%d len_bad=%d" % [norm_bg_bad, norm_z_bad, norm_len_bad]
		)

		# 5. Per-cell foot_y = 92 ± 1 check across all 16 frames
		var bad_feet := 0
		var front_c0_h := 0
		for row in range(4):
			for col in range(4):
				var y_min := EXPECTED_CELL_H
				var y_max := -1
				var x0 := col * EXPECTED_CELL_W
				var y0 := row * EXPECTED_CELL_H
				for ly in range(EXPECTED_CELL_H):
					for lx in range(EXPECTED_CELL_W):
						if sheet_img.get_pixel(x0 + lx, y0 + ly).a > 0.5:
							if ly < y_min:
								y_min = ly
							if ly > y_max:
								y_max = ly
				if y_max < 0 or absi(y_max - EXPECTED_FOOT_Y) > 1:
					bad_feet += 1
				if row == 0 and col == 0:
					front_c0_h = y_max - y_min + 1
		check.call(bad_feet == 0, "%s_all_16_frames_foot_y_92" % nid, "bad=%d front_h=%d" % [bad_feet, front_c0_h])
		if nid == "npc_wudang_songhe":
			songhe_front_h = front_c0_h
		elif nid == "npc_envoy":
			adult_front_h = front_c0_h

	# 6. Special checks: #5 placeholders covered & Songhe youthful height ratio (88%-92%)
	var replaces_ok := true
	for req_id in expected_replaces.keys():
		if not seen_ids.has(req_id):
			replaces_ok = false
	check.call(replaces_ok, "covers_all_3_task5_placeholders")
	var ratio := float(songhe_front_h) / maxf(float(adult_front_h), 1.0)
	check.call(ratio >= 0.87 and ratio <= 0.93, "songhe_youthful_height_ratio", "songhe=%d adult=%d ratio=%.3f" % [songhe_front_h, adult_front_h, ratio])

	# 7. Verify DialogueQuestManager reads npc_sprite_catalog.json & prefers formal 64x64 portrait_*.png
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	check.call(dq != null and dq.npc_portrait_by_id.size() >= EXPECTED_NPC_COUNT, "dialogue_loaded_npc_catalog_portraits", "indexed_keys=%d" % (dq.npc_portrait_by_id.size() if dq else 0))
	if dq != null:
		# Check match by both dialogue_npc_id (npc_master_zhou) and catalog id (npc_zhou)
		for pair in [
			["npc_master_zhou", "portrait_npc_zhou.png"],
			["npc_sect_envoy", "portrait_npc_envoy.png"],
			["npc_escort_zhao", "portrait_npc_zhao.png"],
			["npc_luoyang_scholar", "portrait_npc_luoyang_scholar.png"],
			["npc_wudang_song", "portrait_npc_wudang_song.png"],
			["npc_wudang_shen", "portrait_npc_wudang_shen.png"],
			["npc_wudang_shen_casual", "portrait_npc_wudang_shen_casual.png"],
		]:
			var query_id: String = pair[0]
			var expected_pf: String = pair[1]
			var got_pf := dq.get_portrait_filename_for_npc(query_id)
			check.call(got_pf == expected_pf, "catalog_portrait_map_%s" % query_id, "got=%s want=%s" % [got_pf, expected_pf])

		# Open live dialogue with Zhou Tiequan (dialogue_npc_id -> portrait_npc_zhou.png)
		var opened := dq.open_dialogue_for_npc("npc_master_zhou")
		await tree.process_frame
		var ptex: Texture2D = dq.dlg_portrait_rect.texture if dq.dlg_portrait_rect != null else null
		var is_direct_portrait: bool = (
			opened
			and ptex != null
			and not (ptex is AtlasTexture)
			and ptex.get_width() == EXPECTED_PORTRAIT_SIZE
			and ptex.get_height() == EXPECTED_PORTRAIT_SIZE
			and dq.active_portrait_file == "portrait_npc_zhou.png"
			and ptex.resource_path.ends_with("portrait_npc_zhou.png")
		)
		check.call(
			is_direct_portrait,
			"dialogue_uses_formal_64x64_portrait_zhou",
			"file=%s res=%s size=%s atlas=%s" % [
				dq.active_portrait_file,
				ptex.resource_path if ptex else "null",
				str(Vector2i(ptex.get_width(), ptex.get_height()) if ptex else Vector2i.ZERO),
				str(ptex is AtlasTexture),
			]
		)
		check.call(
			dq.dlg_portrait_rect != null and dq.dlg_portrait_rect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
			"dialogue_portrait_filter_nearest"
		)
		dq.close_dialogue()

		# Verify graceful fallback to AtlasTexture sprite crop when speaker is absent from catalog
		var fallback_tex := dq.resolve_portrait_texture("npc_unknown_fallback", {"sprite_sheet": "npc_zhou_sheet.png"})
		check.call(
			fallback_tex != null and (fallback_tex is AtlasTexture) and dq.active_portrait_file == "",
			"dialogue_portrait_graceful_fallback_atlas"
		)

	_finish(tree, failures, int(stats["passed"]))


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
		print("[NPC_VERIFY_PASS] All %d npc-sprites checks passed!" % passed)
		await tree.process_frame
		tree.quit(0)
	else:
		for f in failures:
			push_error("[NPC_VERIFY_FAIL] " + f)
		print("[NPC_VERIFY_FAIL] %d failures, %d passed" % [failures.size(), passed])
		await tree.process_frame
		tree.quit(1)


## 实机验收截图场景布置（供 --capture-npc-* 使用，零污染常规游戏流程）
static func setup_showcase_capture(main_node: Node3D, capture_mode: String) -> void:
	var player: PlayerController = main_node.player
	var dq: DialogueQuestManager = main_node.dialogue_quest_manager
	var router: WorldRouter = main_node.world_router

	if capture_mode == "npc_showcase_t01":
		# T01 Cuihu sunlit close-up showing BOTH replaced formal NPCs (周铁拳 & 清风使) + hero
		main_node._on_preset_selected(0)
		main_node._apply_lighting_preset(false)
		player.set_pose(Vector3(1.55, 0.75, 1.08), 0, 0)
		if dq != null and dq.toast_panel != null:
			dq.toast_panel.visible = false
		main_node.cam_cur_pos = Vector3(3.35, 3.85, 7.65)
		main_node.cam_cur_target = Vector3(3.05, 1.40, -0.35)
		main_node.cam_cur_fov = 26.0
		main_node._apply_camera_immediate()
		_set_soft_dof(main_node.camera, 3.0, 22.0, 0.05)

	elif capture_mode == "npc_showcase_t02":
		# T02 Heifeng Road sunlit close-up showing replaced formal 赵镖头 beside overturned wagon + hero
		dq.accept_quest("q_bounty_heifeng_road", false)
		router.travel_to("T02_heifeng_road_proto", "from_east", true)
		if dq != null and dq.toast_panel != null:
			dq.toast_panel.visible = false
		player.set_pose(Vector3(-1.72, 0.65, 0.68), 1, 0)
		main_node.cam_cur_pos = Vector3(-1.95, 2.25, 6.45)
		main_node.cam_cur_target = Vector3(-2.32, 1.25, 0.45)
		main_node.cam_cur_fov = 25.0
		main_node._apply_camera_immediate()
		_set_soft_dof(main_node.camera, 2.2, 18.0, 0.05)

	elif capture_mode == "npc_lineup":
		# All 9 formal NPCs + white-robed Swordsman hero standing unobstructed on Cuihu Martial Courtyard (Y=0.72)
		main_node._on_preset_selected(0)
		main_node._apply_lighting_preset(false)
		main_node._set_explore_world_visible(false)
		if main_node.battle_manager != null and main_node.battle_manager.stage != null:
			main_node.battle_manager.stage.set_stage_active(true)
		if main_node.hud != null:
			main_node.hud.set_interact_prompt(false, "")
		if dq != null and dq.toast_panel != null:
			dq.toast_panel.visible = false

		var root := Node3D.new()
		root.name = "NpcShowcaseLineup"
		main_node.add_child(root)

		var label_layer := CanvasLayer.new()
		label_layer.name = "NpcShowcaseLabels"
		label_layer.layer = 25
		main_node.add_child(label_layer)

		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
		var npcs: Array = (parsed as Dictionary).get("npcs", []) if typeof(parsed) == TYPE_DICTIONARY else []

		var shader := load("res://shaders/pixel_sprite_normal.gdshader") as Shader
		var sys_font := SystemFont.new()
		sys_font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
		var label_specs: Array[Dictionary] = []

		# Helper to spawn a grounded 0.0175 m/px sprite with OpenGL normal map & crisp 2D projected nameplate
		var spawn_actor := func(sheet_fn: String, norm_fn: String, pos: Vector3, frame_xy: Vector2, label_txt: String, is_back: bool) -> void:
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
			var ly := 1.56 if label_txt != "松鹤" else 1.44
			if is_back:
				ly += 0.10
			label_specs.append({"text": label_txt, "world_pos": pos + Vector3(0.0, ly, 0.0)})

		# Staggered checkerboard formation centered on perspective sightlines: ALL 10 characters & nameplates 100% unobstructed!
		# Front row (z=1.35): Hero (-3.00), Songhe (-1.50), Disciple (0.00), Scholar (+1.50), Innkeeper (+3.00)
		# Back row (z=-0.75, projected dead-center between front gaps): Zhou (-4.42), Envoy (-2.67), Song (-0.89), Zhao (+0.89), Qingxu (+2.67)
		var slot_by_id := {
			"npc_zhou": Vector3(-4.42, BattleStage.GRID_Y, -0.75),
			"npc_envoy": Vector3(-2.67, BattleStage.GRID_Y, -0.75),
			"npc_wudang_song": Vector3(-0.89, BattleStage.GRID_Y, -0.75),
			"npc_zhao": Vector3(0.89, BattleStage.GRID_Y, -0.75),
			"npc_wudang_qingxu": Vector3(2.67, BattleStage.GRID_Y, -0.75),
			"npc_wudang_songhe": Vector3(-1.50, BattleStage.GRID_Y, 1.35),
			"npc_wudang_disciple": Vector3(0.00, BattleStage.GRID_Y, 1.35),
			"npc_luoyang_scholar": Vector3(1.50, BattleStage.GRID_Y, 1.35),
			"npc_luoyang_innkeeper": Vector3(3.00, BattleStage.GRID_Y, 1.35),
		}
		var back_ids := {
			"npc_zhou": true,
			"npc_envoy": true,
			"npc_wudang_song": true,
			"npc_zhao": true,
			"npc_wudang_qingxu": true,
		}
		spawn_actor.call("swordsman_sheet.png", "swordsman_normal.png", Vector3(-3.00, BattleStage.GRID_Y, 1.35), Vector2(0.0, 0.0), "少侠", false)
		for i in range(npcs.size()):
			var e: Dictionary = npcs[i]
			var nid := str(e.get("id", ""))
			if not slot_by_id.has(nid):
				continue
			var short_name := str(e.get("name", ""))
			if short_name == "武当外门弟子":
				short_name = "外门弟子"
			elif short_name == "洛阳书院学正":
				short_name = "书院学正"
			elif short_name == "洛阳客栈掌柜":
				short_name = "客栈掌柜"
			var is_back := back_ids.has(nid)
			spawn_actor.call(str(e["sheet"]), str(e["normal"]), slot_by_id[nid], Vector2(0.0 if i % 2 == 0 else 3.0, 0.0), short_name, is_back)

		main_node.cam_cur_pos = Vector3(-0.35, 3.35, 12.60)
		main_node.cam_cur_target = Vector3(-0.35, 1.32, 0.25)
		main_node.cam_cur_fov = 29.0
		main_node._apply_camera_immediate()
		_set_soft_dof(main_node.camera, 3.0, 28.0, 0.03)

		# Project crisp 2D screen-space nameplates (immune to DoF / sun-shafts / Label3D MSDF clipping)
		for ls in label_specs:
			var sp: Vector2 = main_node.camera.unproject_position(ls["world_pos"] as Vector3)
			var lbl2d := Label.new()
			var txt := str(ls["text"])
			lbl2d.text = txt
			lbl2d.add_theme_font_override("font", sys_font)
			lbl2d.add_theme_font_size_override("font_size", 16)
			lbl2d.add_theme_color_override("font_color", Color(0.97, 0.93, 0.82) if txt != "少侠" else Color(0.70, 0.96, 1.0))
			lbl2d.add_theme_color_override("font_outline_color", Color(0.07, 0.06, 0.05, 0.96))
			lbl2d.add_theme_constant_override("outline_size", 5)
			lbl2d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl2d.size = Vector2(104.0, 24.0)
			lbl2d.position = Vector2(round(sp.x - 52.0), round(sp.y - 20.0))
			label_layer.add_child(lbl2d)

	elif capture_mode == "npc_dialogue_portrait":
		# Live dialogue box showcase verifying formal 64x64 portrait_npc_zhou.png (Nearest, crisp, centered)
		main_node._on_preset_selected(0)
		main_node._apply_lighting_preset(false)
		player.set_pose(Vector3(1.55, 0.75, 1.08), 0, 0)
		if dq != null:
			if dq.toast_panel != null:
				dq.toast_panel.visible = false
			dq.open_dialogue_for_npc("npc_master_zhou")
		main_node.cam_cur_pos = Vector3(3.35, 3.45, 7.20)
		main_node.cam_cur_target = Vector3(2.90, 1.25, -0.15)
		main_node.cam_cur_fov = 26.0
		main_node._apply_camera_immediate()
		_set_soft_dof(main_node.camera, 3.0, 22.0, 0.04)


static func _set_soft_dof(cam: Camera3D, near_d: float, far_d: float, amount: float) -> void:
	var attrs := cam.attributes as CameraAttributesPractical
	if attrs != null:
		attrs.dof_blur_near_distance = near_d
		attrs.dof_blur_far_distance = far_d
		attrs.dof_blur_amount = amount
