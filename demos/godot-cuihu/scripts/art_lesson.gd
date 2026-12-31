class_name ArtLesson
extends RefCounted

## 学武功的小演出（任务 #99）：师父先打一手，主角跟着打一手，再报「学会了」。
## 照着谱子自己悟的没有师父，只有主角打。能用 Esc 跳过，跳过也照样学会。
## 站位现算：挑前面更空的一边打，主角站在师父靠镜头的一侧。

const ROOM := 3.0 # 招式往前打，前面最好空出这么多米

static var _master_bodies: Array[RID] = [] # 师父自己会走开，不算挡路


## 开演了返回 true；没开成（门禁关了自动开演、正在忙）由调用方照旧弹提示
static func play(cs: CutscenePlayer, player: PlayerController, dq: DialogueQuestManager, npc_id: String, art: String, toast: String, on_done: Callable = Callable()) -> bool:
	if cs == null or not ArtShow.has_show(art):
		return false
	var drill := _clear_drill(cs)
	var has_master := false
	var at := player.position
	_master_bodies.clear()
	for e: Dictionary in dq.active_npc_entries:
		if npc_id != "" and str(e["npc_id"]) == npc_id:
			has_master = true
			var node := e["node"] as Node3D
			at = node.position
			for b: Node in node.find_children("*", "CollisionObject3D", true, false) + [node]:
				if b is CollisionObject3D:
					_master_bodies.append((b as CollisionObject3D).get_rid())
	var others := _people(cs, player, at)
	var side := 1.0 if _room(player, others, at, 1.0) >= _room(player, others, at, -1.0) else -1.0
	var look := "right" if side > 0.0 else "left"
	var actors := {"hero": {"player": true}}
	var marks := {"stage": [at.x, at.z], "view": [at.x + side * 0.4, at.z]}
	var steps: Array = [{"do": "camera", "target": "view", "dist": 10.0, "pitch": 13.0, "look_h": 0.85, "time": 0.7, "async": true}]
	if has_master:
		# 师父先在台上打，主角在后面看；打完两人换个位置，主角上来打
		var stage := at
		for step: Vector2 in [Vector2.ZERO, Vector2(1.3, 0.0), Vector2(1.6, 0.8), Vector2(2.4, 0.8), Vector2(2.4, 1.6)]: # 师父身后挤着人，就往空的那边走两步再打
			var p := at + Vector3(step.x * side, 0.0, step.y)
			if _open(player, others, p, at.y) and _watch_spot(player, others, p, side, 1.0) != Vector3.INF and _watch_spot(player, others, p, side, -1.0) != Vector3.INF:
				stage = p
				break
		var hero_at := _watch_spot(player, others, stage, side, 1.0)
		var master_at := _watch_spot(player, others, stage, side, -1.0)
		if hero_at == Vector3.INF:
			hero_at = player.position # 挤得没处站，就回他说话时站的地方
		if master_at == Vector3.INF:
			master_at = stage + Vector3(-1.0 * side, 0.0, -0.3)
		marks["stage"] = [stage.x, stage.z]
		marks["view"] = [stage.x + side * 0.4, stage.z]
		marks["hero_at"] = [hero_at.x, hero_at.z]
		marks["master_at"] = [master_at.x, master_at.z]
		actors["master"] = {"npc": npc_id, "arts": true, "pos": [at.x, at.z], "facing": look}
		steps.append_array([
			{"do": "move", "who": "master", "to": "stage", "speed": 2.4, "face": look, "async": true},
			{"do": "move", "who": "hero", "to": "hero_at", "speed": 2.6, "face": "stage"},
			{"do": "wait", "time": 0.25},
			{"do": "art", "who": "master", "art": art},
			{"do": "wait", "time": 0.30},
			{"do": "move", "who": "master", "to": "master_at", "speed": 2.4, "face": "stage", "async": true},
			{"do": "move", "who": "hero", "to": "stage", "speed": 2.6, "face": look},
		])
	else:
		steps.append_array([{"do": "wait", "time": 0.5}, {"do": "face", "who": "hero", "at": look}])
	steps.append_array([
		{"do": "wait", "time": 0.30},
		{"do": "art", "who": "hero", "art": art},
		{"do": "wait", "time": 0.40},
	])
	if has_master:
		steps.append_array([
			{"do": "move", "who": "hero", "to": "hero_at" if marks["stage"] == [at.x, at.z] else "stage", "speed": 2.8, "face": "master"},
			{"do": "move", "who": "master", "to": "home", "speed": 2.4, "face": "hero"},
			{"do": "wait", "time": 0.20},
		])
	steps.append({"do": "end", "toast": toast})
	var began := cs.play_once({"steps": steps}, {"region": "", "actors": actors, "marks": marks}, on_done)
	for f: Node3D in drill:
		if began:
			cs.hide_until_end(f) # 演完、跳过、被打断都会放回来
		else:
			f.visible = true
	return began


## 广场上练剑的弟子正好挡在镜头前：演的时候先让开，演完回来
static func _clear_drill(cs: CutscenePlayer) -> Array[Node]:
	var out := cs.get_parent().find_children("WT_Drill_*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return (n as Node3D).visible)
	for n: Node in out:
		(n as Node3D).visible = false
	return out


## 附近站着的别的人，站位和出招都让开
static func _people(cs: CutscenePlayer, player: PlayerController, at: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for mi: MeshInstance3D in cs.get_parent().find_children("*", "MeshInstance3D", true, false):
		var mat := mi.material_override as ShaderMaterial
		if mat == null or mat.shader == null or not mat.shader.resource_path.ends_with("pixel_sprite_normal.gdshader") or mi == player.sprite_mesh or not mi.is_visible_in_tree():
			continue
		var d := Vector2(mi.global_position.x - at.x, mi.global_position.z - at.z).length()
		if d > 0.2 and d < 6.0:
			out.append(mi.global_position)
	return out


static func _open(player: PlayerController, others: Array[Vector3], p: Vector3, y: float) -> bool:
	var h := player._sample_current_walkable_height(Vector2(p.x, p.z), false)
	return h > -900.0 and absf(h - y) < 0.30 and not _blocked(player, Vector3(p.x, h, p.z)) and not others.any(func(o: Vector3) -> bool: return Vector2(o.x - p.x, o.z - p.z).length() < 0.75)


## 香炉、桌子、柱子占着的地方不能站：拿主角的身子去试
static func _blocked(player: PlayerController, feet: Vector3) -> bool:
	var hull := player.get_node("CollisionShape3D") as CollisionShape3D
	var cap := (hull.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	cap.height -= 0.10
	cap.radius -= 0.05
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, feet + hull.position)
	q.collision_mask = player.collision_mask
	q.exclude = _master_bodies + [player.get_rid()]
	return not player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


static func _room(player: PlayerController, others: Array[Vector3], at: Vector3, side: float) -> float:
	var d := 0.5
	while d <= ROOM and _open(player, others, at + Vector3(side * d, 0.0, 0.0), at.y):
		d += 0.5
	return d


## 看的人站在后侧：主角靠镜头，师父靠里；被别人挡住的地方不站，找不到就返回 INF
static func _watch_spot(player: PlayerController, others: Array[Vector3], at: Vector3, side: float, z: float) -> Vector3:
	for o: Vector3 in [Vector3(-1.4, 0.0, 0.7), Vector3(-1.2, 0.0, 0.35), Vector3(-0.8, 0.0, 1.0), Vector3(-0.9, 0.0, 0.5)]:
		var p := at + Vector3(o.x * side, 0.0, o.z * z)
		var hidden := others.any(func(q: Vector3) -> bool: return absf(q.x - p.x) < 1.0 and q.z > p.z and q.z < p.z + 2.6)
		if not hidden and _open(player, others, p, at.y):
			return p
	return Vector3.INF


## 录像：--demo-lesson=<npc 或空>,<武功>；--demo-lesson=scene,<演出 id> 录一段剧情演出，对白自动翻
static func demo(main_node: Node, spec: String) -> void:
	var arg := spec.split(",")
	var cs: CutscenePlayer = main_node.get("cutscene_player")
	var dq: DialogueQuestManager = main_node.get("dialogue_quest_manager")
	var player: PlayerController = main_node.get("player")
	if arg[0] == "scene":
		(main_node.get("world_router") as WorldRouter).travel_to(str(cs.casts[cs.scenes[arg[1]]["cast"]]["region"]), "default", true)
		await main_node.get_tree().create_timer(0.5).timeout
		cs.play(arg[1])
		var held := 0.0
		while cs.is_playing:
			await main_node.get_tree().process_frame
			held = held + main_node.get_process_delta_time() if cs._waiting == "say" and cs.ui.view.is_text_complete() else 0.0
			if held > 0.8:
				cs.advance()
				held = 0.0
		main_node.get_tree().quit(0)
		return
	var nd: Dictionary = dq.npcs_by_id[arg[0] if arg[0] != "" else "npc_wudang_song"]
	(main_node.get("world_router") as WorldRouter).travel_to(str(nd["region_id"]), "default", true)
	player.set_pose(Vector3(float(nd["pos"][0]) + 0.9, float(nd["pos"][1]), float(nd["pos"][2]) + 0.9), 3, 0)
	var sects: SectManager = main_node.get("sect_manager") # 入了门，师姐才在场上
	sects.pass_trial("wudang")
	sects.join_sect("wudang")
	(main_node.get("sect_story_director") as SectStoryDirector).sync_world()
	cs.auto_trigger = true
	await main_node.get_tree().create_timer(1.0).timeout
	var name_of := (main_node.get("martial_meridian_system") as MartialMeridianSystem).display_name_of(arg[1])
	if not play(cs, player, dq, arg[0], arg[1], "学会了「%s」" % name_of):
		push_error("演出没开成")
	while cs.is_playing:
		await main_node.get_tree().process_frame
	await main_node.get_tree().create_timer(1.2).timeout
	main_node.get_tree().quit(0)
