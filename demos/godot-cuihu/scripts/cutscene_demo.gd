class_name CutsceneDemo
extends RefCounted

## 演出自动播放：--demo-cutscene=<截图目录>,<east|west>,<选第几项>[,lose]
## 从官道一头走进劫镖现场，自动翻对白、选一项，战斗直接判结果，再演完收尾，全程按段落截图。
## 录像：godot --path <工程> --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --demo-cutscene=...

const REGION := "T02_heifeng_road_proto"
const READ_SEC := 1.3 # 一句话显示完后停多久
const CHOICE_SEC := 2.0
const BATTLE_SEC := 2.0


static func run(main_node: Node, spec: String) -> void:
	var arg := spec.split(",")
	var dir := arg[0]
	var side := arg[1] if arg.size() > 1 else "east"
	var pick := int(arg[2]) - 1 if arg.size() > 2 else 0
	var lose := arg.size() > 3 and arg[3] == "lose"
	var tree := main_node.get_tree()
	var cs: CutscenePlayer = main_node.get("cutscene_player")
	var player: PlayerController = main_node.get("player")
	var router: WorldRouter = main_node.get("world_router")
	var bm: BattleManager = main_node.get("battle_manager")
	router.travel_to(REGION, "from_east" if side == "east" else "from_west", true)
	player.set_pose(Vector3(9.6 if side == "east" else -13.0, 0.65, 1.7), 1 if side == "east" else 2, 0)
	main_node.call("_snap_camera_to_preset", 0)
	RenderingServer.render_loop_enabled = OS.has_feature("movie") # 不录像时只在截图那几帧渲染，没有显卡的机器也能很快跑完
	for i in range(20):
		await tree.process_frame
	await _shot(main_node, dir, "00_before")

	cs.auto_trigger = true
	player.use_forced_input = true
	player.forced_input = Vector2(-1.0 if side == "east" else 1.0, 0.0)
	var idx := 1
	var held := 0.0
	var seen := ""
	var cards := 0
	var battles := 0
	var emotes := 0
	while true:
		await tree.process_frame
		var dt := main_node.get_process_delta_time()
		if cs.is_playing:
			player.use_forced_input = false
			var key := "%s:%d" % [cs.scene_id, cs.step_index]
			if cs.ui.card.visible and cards == 0 and cs.ui.card.modulate.a >= 0.99:
				cards = 1
				await _shot(main_node, dir, "%02d_title" % idx)
				idx += 1
			if emotes < 3 and cs.actors.values().any(func(a: CutsceneActor) -> bool: return a.is_emoting() and a._emote_t < 0.5):
				emotes += 1
				await _shot(main_node, dir, "%02d_emote" % idx)
				idx += 1
			if (cs._waiting == "say" and cs.ui.view.is_text_complete()) or cs._waiting == "choice":
				held += dt
				if held > 0.5 and seen != key:
					seen = key
					await _shot(main_node, dir, "%02d_%s" % [idx, "choice" if cs._waiting == "choice" else str(cs._last_say["who"])])
					idx += 1
				if cs._waiting == "choice" and held > CHOICE_SEC:
					cs.choose(mini(pick, cs._options.size() - 1))
					held = 0.0
				elif cs._waiting == "say" and held > READ_SEC:
					cs.advance()
					held = 0.0
			else:
				held = 0.0
		elif bool(main_node.get("in_battle_mode")):
			held += dt
			if held > BATTLE_SEC and battles == 0:
				battles = 1
				await _shot(main_node, dir, "%02d_battle" % idx)
				idx += 1
				if lose:
					bm.hero.apply_damage(99999, true, bm.dummies[0].position)
				else:
					for d in bm.dummies:
						d.apply_damage(99999, true, bm.hero.position)
				bm._check_battle_end()
				main_node.call_deferred("_on_battle_exit_requested")
		elif cs.scene_id != "" and not bool(main_node.call("is_battle_transition_locked")):
			held += dt
			if held > 2.0:
				break
	await _shot(main_node, dir, "%02d_after" % idx)
	tree.quit(0)


static func _shot(main_node: Node, dir: String, shot: String) -> void:
	if dir == "" or dir == "-":
		return
	RenderingServer.render_loop_enabled = true
	for i in range(3):
		await RenderingServer.frame_post_draw
	main_node.call("_save_screenshot", dir.path_join(shot + ".png"))
	RenderingServer.render_loop_enabled = OS.has_feature("movie")
