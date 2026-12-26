class_name SpeechVerify
extends RefCounted

## 看板 #81 无头门禁：--verify-dialogue-ui
## 对话框没有挤字、溢出和互相压住；键盘、鼠标都能翻和选，连按不误选；说话时主界面收起来；取景用的上沿不变。

const HALL := "S05_wudang_hall"
const MASTER := "npc_wudang_qingxu"


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[DLG_OK] %s %s" % [label, detail])
		else:
			print("[DLG_FAIL] %s FAILED %s" % [label, detail])
			failures.append(label)

	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var hud: CuihuHUD = main_node.get("hud")
	var v := dq.speech
	tree.root.size = Vector2i(1280, 720)
	await _frames(tree)

	# ---------- 1. 开关：主界面收起再回来，和 H 键的隐藏互不影响
	dq.open_dialogue_for_npc("npc_master_zhou")
	await _frames(tree)
	check.call(v.visible and not hud.root_panel.visible and not hud.is_hud_hidden, "hud_hides_while_talking")
	check.call(v.get_global_rect().encloses(v.get_viewport_rect()), "click_anywhere_covers_screen", str(v.get_global_rect()))
	dq.close_dialogue()
	check.call(not v.visible and hud.root_panel.visible, "hud_returns_after_talk")
	hud.set_hud_visible(false)
	dq.open_dialogue_for_npc("npc_master_zhou")
	dq.close_dialogue()
	check.call(not hud.root_panel.visible, "hidden_hud_stays_hidden")
	hud.set_hud_visible(true)

	# ---------- 2. 按键：先出完字再翻；选项弹出后连按不误选；上下键能换
	var did := "dlg_ui_gate"
	dq.dialogues_by_id[did] = {"speaker_id": MASTER, "start_node": "a", "nodes": {
		"a": {"text": "字".repeat(45), "next": "b"},
		"b": {"text": "选哪个？", "choices": [{"label": "甲", "next": "c"}, {"label": "乙", "next": "d"}]},
		"c": {"text": "选了甲"}, "d": {"text": "选了乙"},
	}}
	dq.open_dialogue(MASTER, did)
	check.call(not v.is_text_complete(), "text_types_out")
	_press(main_node, KEY_E)
	check.call(v.is_text_complete() and dq.active_dialogue_node_id == "a", "first_press_completes_line")
	await _frames(tree)
	check.call(v.text_lbl.get_line_count() == 2 and _text_fits(v), "longest_line_fits_two_rows", str(v.text_lbl.get_line_count()))
	check.call(v.more_mark.visible and v.choice_rows.is_empty(), "arrow_shows_when_waiting")
	_press(main_node, KEY_E)
	check.call(dq.active_dialogue_node_id == "b" and v.choice_rows.is_empty(), "choices_wait_for_text")
	for i in range(6):
		_press(main_node, KEY_E)
	check.call(dq.active_dialogue_node_id == "b" and v.choice_rows.size() == 2, "mashing_e_does_not_pick")
	v.advance_clicked.emit()
	check.call(dq.active_dialogue_node_id == "b", "clicking_empty_space_does_not_pick")
	var row_at := v.choice_rows[1].get_global_rect().get_center()
	_press(main_node, KEY_DOWN)
	check.call(v.choice_index == 1 and (v.choice_rows[1].get_node("On") as Control).visible, "down_moves_selection")
	v.tick(1.0)
	_press(main_node, KEY_E)
	check.call(dq.active_dialogue_node_id == "d", "confirm_picks_highlighted")
	dq.close_dialogue()
	# 数字键、鼠标：选项还没摆出来时只把字出完，刚弹出时不收，停手后才选
	for by: String in ["key", "mouse"]:
		var pick := func() -> void:
			if by == "key":
				_press(main_node, KEY_2)
			else:
				_click(main_node, row_at)
		dq.open_dialogue(MASTER, did)
		dq.active_dialogue_node_id = "b"
		dq._render_current_dialogue_node()
		pick.call()
		var early := dq.active_dialogue_node_id == "b" and v.choice_rows.size() == 2
		pick.call()
		var mashed := dq.active_dialogue_node_id == "b"
		v.tick(1.0)
		pick.call()
		check.call(early and mashed and dq.active_dialogue_node_id == "d", by + "_waits_for_choices", "%s %s %s" % [early, mashed, dq.active_dialogue_node_id])
		dq.close_dialogue()
	v.show_speech("甲", "", null, "", "乙")
	v.complete_text()
	v.show_choices([])
	check.call(v.choice_rows.is_empty() and v.confirm_ready(), "no_choices_is_harmless")
	v.hide_speech()

	# ---------- 3. 半身立绘、像素头像、没有头像
	dq.open_dialogue(MASTER, did)
	check.call(v.bust_rect.visible and not v.portrait_frame.visible, "bust_replaces_pixel_portrait")
	dq.close_dialogue()
	dq.open_dialogue_for_npc("npc_master_zhou")
	var bust := SpeechView.bust_for(dq.active_portrait_file) != ""
	for suffix: String in ["", "_casual", "_laugh", "_stern", "_fierce"]:
		var shen_file := "portrait_npc_wudang_shen%s.png" % suffix
		var shen := SpeechView.bust_for(shen_file) if TextureLoader.load_tex(shen_file) != null else ""
		var tex := load(SpeechView.BUST_DIR % shen) as Texture2D if shen != "" else null
		check.call(shen == "npc_wudang_shen" + suffix and tex != null and tex.get_size() == Vector2(768, 1024), "shen_bust_ready" + suffix, shen)
	check.call(v.portrait_frame.visible != bust and v.bust_rect.visible == bust, "pixel_portrait_until_bust_exists")
	dq.close_dialogue()
	v.show_speech("丹房炼丹炉", "", null, "", "炉火正旺。")
	check.call(not v.blot.visible and not v.title_seal.visible and v.text_lbl.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER, "facility_text_is_centred")
	v.hide_speech()

	# 没登记头像的人从精灵表裁一块，菱形要按裁出来的那块算
	var crop := dq.resolve_portrait_texture("", {"sprite_sheet": str((dq.npcs_by_id["npc_heifeng_scout"] as Dictionary)["sprite_sheet"])})
	v.show_speech("黑衣探子", "", crop, "", "……")
	var uv: Vector4 = (v.portrait_rect.material as ShaderMaterial).get_shader_parameter("region")
	var at := crop as AtlasTexture
	check.call(at != null and v.portrait_frame.visible and (Vector2(uv.x, uv.y) * at.atlas.get_size()).is_equal_approx(at.region.position)
		and (Vector2(uv.z, uv.w) * at.atlas.get_size()).is_equal_approx(at.region.size), "cropped_portrait_fills_diamond", str(uv))
	v.show_speech("周铁拳", "", InkUI.tex("portraits/hero_face"), "", "……")
	uv = (v.portrait_rect.material as ShaderMaterial).get_shader_parameter("region")
	check.call(uv == Vector4(0, 0, 1, 1), "full_portrait_after_cropped_one", str(uv))
	v.hide_speech()

	# ---------- 4. 全部对白：正文不超框，选项不出屏、不压正文，名字和身份排得下
	var bad := PackedStringArray()
	var lines := 0
	var screen := v.get_viewport_rect()
	for id: String in dq.dialogues_by_id:
		var dlg: Dictionary = dq.dialogues_by_id[id]
		var spk: Dictionary = dq.npcs_by_id.get(str(dlg.get("speaker_id", "")), {})
		for nid: String in dlg["nodes"]:
			var node: Dictionary = dlg["nodes"][nid]
			lines += 1
			dq.active_dialogue_npc_id = ""
			var face := dq.resolve_portrait_texture(str(dlg.get("speaker_id", "")), spk)
			v.show_speech(str(spk.get("name", "无名")), str(spk.get("title", "")), face, dq.active_portrait_file, str(node["text"]))
			v.complete_text()
			v.show_choices(node.get("choices", []))
			if not _text_fits(v):
				bad.append("%s/%s 正文" % [id, nid])
			var names := v.name_lbl.get_global_rect()
			if v.title_seal.visible:
				names = names.merge(v.title_seal.get_global_rect())
			if not screen.encloses(names) or names.intersects(v.text_lbl.get_global_rect()):
				bad.append("%s/%s 名字" % [id, nid])
			for row in v.choice_rows:
				var r := row.get_global_rect()
				var lb := row.get_node("Text") as Label
				if not screen.encloses(r) or r.intersects(v.band.get_global_rect().grow_side(SIDE_TOP, -80.0)) or lb.get_minimum_size().x > lb.size.x + 1.0:
					bad.append("%s/%s 选项 %s" % [id, nid, lb.text])
	check.call(bad.is_empty() and lines > 40, "every_line_and_choice_fits", "%d 句 %s" % [lines, str(bad)])
	var many: Array = range(9).map(func(i: int) -> Dictionary: return {"label": "第 %d 项" % i})
	v.show_choices(many)
	check.call(v.choice_rows.size() == 9 and v.choice_rows[0].get_global_rect().position.y >= 95.0, "nine_choices_stay_on_screen", str(v.choice_rows[0].get_global_rect()))
	v.hide_speech()

	# ---------- 5. 窗口比例变了：墨带仍铺满，人和字仍贴着底边居中
	tree.root.size = Vector2i(1680, 720)
	await _frames(tree)
	v.show_speech("甲", "", null, "", "乙")
	screen = v.get_viewport_rect()
	var band := v.band.get_global_rect()
	check.call(is_equal_approx(band.size.x, screen.size.x) and is_equal_approx(band.end.y, screen.end.y) and absf(v.stage.get_global_rect().get_center().x - screen.get_center().x) < 1.0, "wide_window_keeps_layout", "%s %s" % [band, screen])
	v.hide_speech()
	dq.dialogues_by_id.erase(did)

	if failures.is_empty():
		print("[DLG_VERIFY_PASS] All %d dialogue UI checks passed!" % int(stats["passed"]))
	else:
		push_error("[DLG_VERIFY_FAIL] " + str(failures))
	tree.quit(0 if failures.is_empty() else 1)


static func _text_fits(v: SpeechView) -> bool:
	return v.text_lbl.get_line_count() * (v.text_lbl.get_line_height() + 7) <= v.text_lbl.size.y


static func _frames(tree: SceneTree) -> void:
	for i in range(3):
		await tree.process_frame


static func _click(main_node: Node, at: Vector2) -> void:
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		main_node.get_viewport().push_input(ev, true)


static func _press(main_node: Node, key: Key) -> void:
	SaveVerify._press(main_node, key)


## 实机截图：--capture-dialogue=<png>,<master|choices|pixel|facility|scout|envoy|zhao|leibiao|shen|shen_casual|shen_laugh|shen_stern|shen_fierce|hero|hero_laugh|hero_stern|hero_shock|hero_hurt>
static func capture(main_node: Node, out_path: String, view: String) -> void:
	var tree := main_node.get_tree()
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var router: WorldRouter = main_node.get("world_router")
	var player: PlayerController = main_node.get("player")
	match view:
		"master":
			router.travel_to(HALL, "from_yard", true)
			await _frames(tree)
			var p: Array = (dq.npcs_by_id[MASTER] as Dictionary)["pos"]
			player.set_pose(Vector3(float(p[0]) - 0.3, 0.0, float(p[2]) + 1.0), 3, 0)
			dq.open_dialogue_for_npc(MASTER)
		"choices", "facility":
			router.travel_to("S05_wudang_mountain", "", true)
			await _frames(tree)
			if view == "choices":
				for e in dq.active_npc_entries:
					if str(e["npc_id"]).contains("disciple"):
						var n := e["node"] as Node3D
						player.set_pose(n.position + Vector3(-1.1, 0.0, 0.6), 2, 0)
						dq.open_dialogue_for_npc(str(e["npc_id"]))
						break
				for i in range(6):
					if not dq.active_dialogue_choices.is_empty():
						break
					dq.advance_dialogue()
			else:
				dq.dialogues_by_id["dlg_cap"] = {"speaker_id": "玉虚宫大殿", "start_node": "a", "nodes": {"a": {"text": "此乃武当门内重地，外人不得擅动。"}}}
				dq.open_dialogue("", "dlg_cap")
		"scout":
			dq.speech.show_speech("黑衣人", "黑风寨", TextureLoader.load_tex("portrait_heifeng_blade.png"), "portrait_heifeng_blade.png", "立绘摆位截图用的一句话。")
		"envoy":
			dq.open_dialogue_for_npc("npc_sect_envoy")
		"zhao", "leibiao":
			var file := "portrait_npc_zhao.png" if view == "zhao" else "portrait_heifeng_leibiao.png"
			dq.speech.show_speech("赵镖头" if view == "zhao" else "雷彪", "威远镖局" if view == "zhao" else "黑风寨二当家", TextureLoader.load_tex(file), file, "立绘摆位截图用的一句话。")
		"shen", "shen_casual", "shen_laugh", "shen_stern", "shen_fierce":
			var casual := view == "shen_casual"
			dq.speech.show_speech("小贩" if casual else "沈青鸢", "山道摆摊" if casual else "武当二师姐", TextureLoader.load_tex("portrait_npc_wudang_%s.png" % view), "portrait_npc_wudang_%s.png" % view, "立绘摆位截图用的一句话。")
		"hero", "hero_laugh", "hero_stern", "hero_shock", "hero_hurt":
			dq.speech.show_speech(GameStateStore.HERO_NAME, "", InkUI.tex("portraits/hero_face"), view.replace("hero", "hero_face") + ".png", "立绘摆位截图用的一句话。")
		_:
			for e in dq.active_npc_entries:
				if str(e["npc_id"]) == "npc_master_zhou":
					player.set_pose((e["node"] as Node3D).position + Vector3(-1.1, 0.0, 0.5), 2, 0)
			dq.open_dialogue_for_npc("npc_master_zhou")
	main_node.call("_snap_camera_to_preset", 0)
	dq.speech.tick(9.0)
	for i in range(20):
		await tree.process_frame
	main_node.call("_save_screenshot", out_path)
	tree.quit(0)
