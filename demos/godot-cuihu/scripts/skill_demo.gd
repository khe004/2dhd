class_name SkillDemo
extends RefCounted

## 出招录像：--demo-skill=<招式 id>[,心法 id][,遭遇 id][,季节]
## 录对手的招写 foe:<敌人招式 id>,,<遭遇 id>，由第一个对手出招；按顺序出招的对手写 foe:all 连着录；
## 对手朝左出招，后面加 :right、:back、:front 换方向，例如 foe:wd_liangyi_sweep:back
## godot --path <工程> --resolution 1280x720 --fixed-fps 30 --write-movie out.avi -- --demo-skill=taiji_sword

static func run(main_node: Node, spec: String) -> void:
	var arg := spec.split(",")
	var sid := arg[0]
	var art := arg[1] if arg.size() > 1 and arg[1] != "" else "art_wudang_chunyang"
	var enc := arg[2] if arg.size() > 2 and arg[2] != "" else "wudang_spar_array"
	var tree := main_node.get_tree()
	var bm: BattleManager = main_node.get("battle_manager")
	var ms: MartialMeridianSystem = main_node.get("martial_meridian_system")
	ms.learn_internal_art(art)
	ms.set_primary_internal(art, false)
	bm.use_prototype_hero_stats = false
	bm.set_encounter(enc)
	main_node.call("_enter_battle_immediate", true)
	bm.set_simulation_frozen(true)
	bm.set_combat_rng_override(0.99) # 不闪避、不暴击
	if OS.has_environment("DEMO_NO_DOF"): # 云端用软件渲染，景深会把整张画面糊掉
		bm.dof_enabled = false
	if arg.size() > 3: # 第四项是季节，例如 winter；切季前还飘着的叶子藏起来
		var atmo: AtmosphereSystem = main_node.get("atmosphere_system")
		atmo.set_atmosphere_from_names(arg[3], "clear", false, true)
		for p in [atmo.spring_petals, atmo.spring_catkins, atmo.autumn_maple_leaves, atmo.snow_particles]:
			p.visible = p.emitting
	if sid == "triad":
		await _run_triad(bm)
		tree.quit(0)
		return
	if sid == "orb":
		await _run_orb(bm)
		tree.quit(0)
		return
	if sid == "crowd":
		await _run_crowd(bm)
		tree.quit(0)
		return
	if sid == "boon":
		await _run_boon(bm)
		tree.quit(0)
		return
	if sid == "thrust":
		await _run_thrust(bm)
		tree.quit(0)
		return
	if sid.get_slice("_", 0) in ["stabs", "swings"]:
		var stabs: Array[String] = ["basic_thrust", "taiyi_sword", "liuyun_sword", "dragon_pierce"]
		var swings: Array[String] = ["liangyi_sword", "cuihu_sweep", "taiji_sword", "zhenwu_sword", "sword_array_ult"]
		var ways: Dictionary = {"back": Vector2i.UP, "front": Vector2i.DOWN, "left": Vector2i.LEFT}
		await _run_arts(bm, ms, stabs if sid.begins_with("stabs") else swings, ways.get(sid.get_slice("_", 1), Vector2i.RIGHT))
		tree.quit(0)
		return
	if sid == "tilt":
		await _run_tilt(bm)
		tree.quit(0)
		return
	if sid == "status":
		await _run_status(bm)
		tree.quit(0)
		return
	if sid.begins_with("ally:"): # 帮手出一招：ally:escort_blade,,heifeng_bandits
		await _run_ally(bm, sid.trim_prefix("ally:"))
		tree.quit(0)
		return
	if sid.begins_with("foe:"):
		var ways: Dictionary = {"back": Vector2i.UP, "front": Vector2i.DOWN, "right": Vector2i.RIGHT}
		await _run_foe(bm, sid.get_slice(":", 1), ways.get(sid.get_slice(":", 2), Vector2i.LEFT))
		tree.quit(0)
		return
	var slot := 5
	if BattleManager.WUDANG_SKILLS.has(sid):
		var def: Dictionary = BattleManager.WUDANG_SKILLS[sid]
		slot = int(def["index"])
		bm.set_skill_slot(def)
		ms.learn_skill(sid)
	else:
		for i in range(bm.skills.size()):
			if str(bm.skills[i]["id"]) == sid:
				slot = i
		ms.learn_skill(sid)
	var mode := str(bm.skills[slot]["target_mode"])
	bm.hero.set_grid_cell(Vector2i(7, 5) if mode in ["SELF", "CARDINAL_DIR"] else Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	var cells: Array[Vector2i] = [Vector2i(8, 5), Vector2i(6, 6), Vector2i(8, 6), Vector2i(6, 4), Vector2i(8, 4), Vector2i(6, 5)]
	if sid == "iron_palm":
		cells = [Vector2i(8, 5), Vector2i(9, 6), Vector2i(9, 4), Vector2i(8, 4), Vector2i(5, 3), Vector2i(5, 7)]
	elif mode == "GROUND_CELL":
		cells = [Vector2i(8, 5), Vector2i(10, 6), Vector2i(9, 4)]
	elif mode == "EMPTY_CELL":
		cells = [Vector2i(8, 5), Vector2i(10, 7), Vector2i(4, 3)]
	for i in range(bm.dummies.size()):
		bm.dummies[i].set_grid_cell(cells[i % cells.size()], true)
		bm.dummies[i].face_toward_cell(bm.hero.grid_cell)
	if sid == "iron_palm": # 演一下引爆绵劲
		bm.dummies[0].mianjin = 3
		bm.dummies[0].mianjin_turns = 3
	bm.hero.qi = bm.hero.max_qi
	bm._begin_hero_turn()
	bm.skill_cooldowns.fill(0)
	for i in range(40):
		await tree.process_frame
	bm.select_skill(slot)
	for i in range(20):
		await tree.process_frame
	var offset := Vector2i(1, 0)
	match mode:
		"SELF":
			offset = Vector2i.ZERO
		"EMPTY_CELL":
			offset = Vector2i(int(bm.skills[slot]["range"]), 0)
		"GROUND_CELL":
			offset = Vector2i(3, 0)
	bm.execute_hero_skill(slot, bm.hero.grid_cell + offset)
	while bm.phase == BattleManager.Phase.ANIMATING:
		await tree.process_frame
	if sid == "qi_channel": # 运完功多留一会儿，看斗气
		await tree.create_timer(6.0).timeout
	for i in range(20):
		await tree.process_frame
	print("[SKILL_DEMO] %s 伤害合计 %d / 预估 %d，切镜 %s，%.2f 秒" % [sid, bm.last_skill_wave_damage_sum, bm.last_skill_expected_damage_sum, bm.last_skill_used_cinematic_cam, bm.last_skill_duration_sec])
	tree.quit(0)


static func _run_foe(bm: BattleManager, sid: String, d: Vector2i) -> void:
	var foe := bm.dummies[0]
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	foe.set_grid_cell(Vector2i(6, 5) - d * 2, true) # 隔一格、只让走一步，正好停在面前
	foe.set_facing_dir(d)
	bm.hero.set_facing_dir(-d)
	for i in range(1, bm.dummies.size()):
		bm.dummies[i].set_grid_cell(Vector2i(11, 3 + i * 2), true)
	foe.base_move = 1
	if sid == "all":
		if not foe.scripted:
			push_error("foe:all 只给按顺序出招的对手用，例如 wudang_trial_shen")
			return
		while not foe.script_done() and bm.hero.is_alive:
			await bm.get_tree().create_timer(0.8).timeout
			await bm._execute_bandit_turn(foe, false)
			print("[SKILL_DEMO] foe %s 主角剩 %d/%d" % [bm.last_enemy_plan.get("skill_id", ""), bm.hero.hp, bm.hero.max_hp])
		await bm.get_tree().create_timer(1.6).timeout
		return
	foe.channel_cd = 9 # 别先去运功
	bm.stage.zoom_camera(-0.5)
	bm.stage.set_focus_closeup(true, bm.hero.position - Vector3(d.x, 0.0, d.y) * 0.8, 0.0)
	foe.enemy_skill_ids.assign([sid])
	foe.enemy_cooldowns = {sid: 0}
	foe.qi = foe.max_qi
	if str(EnemyAI.get_skill(sid).get("shape", "")) == "SELF":
		foe.hp = int(foe.max_hp * 0.65)
	for i in range(30):
		await bm.get_tree().process_frame
	await bm._execute_bandit_turn(foe, false)
	print("[SKILL_DEMO] foe %s 实际出招 %s，伤害 %d" % [sid, bm.last_enemy_plan.get("skill_id", ""), bm.hero.max_hp - bm.hero.hp])
	for i in range(30):
		await bm.get_tree().process_frame


static func _run_ally(bm: BattleManager, sid: String) -> void:
	if bm.allies.is_empty():
		push_error("[SKILL_DEMO] 这场没有友方，换一个带友方的遭遇")
		return
	var al := bm.allies[0]
	bm.hero.set_grid_cell(Vector2i(6, 7), true)
	al.set_grid_cell(Vector2i(6, 5), true)
	al.set_facing_dir(Vector2i(1, 0))
	for i in range(bm.dummies.size()):
		bm.dummies[i].set_grid_cell(Vector2i(8 + i, 5 + i), true)
		bm.dummies[i].set_facing_dir(Vector2i(-1, 0))
	al.enemy_skill_ids.assign([sid])
	al.enemy_cooldowns = {sid: 0}
	await bm.get_tree().create_timer(2.0).timeout
	await bm._execute_bandit_turn(al, false)
	print("[SKILL_DEMO] ally %s 实际出招 %s" % [sid, bm.last_enemy_plan.get("skill_id", "")])
	await bm.get_tree().create_timer(1.0).timeout


const STATUS_NAMES := {
	"burn": "灼烧", "poison": "中毒", "frost": "寒霜", "bleed": "流血",
	"slack": "卸劲", "root": "封步", "coil": "缠身", "ward_broken": "破体",
	"pulse_lock": "扣脉", "mianjin": "绵劲", "inner_wound": "内伤", "armor_shred": "破甲",
}


## 斗气样板：主角和一个敌人先各来一种，再两种叠着。--demo-skill=orb,,heifeng_bandits
static func _run_orb(bm: BattleManager) -> void:
	var tree := bm.get_tree()
	var rest := _line_up(bm)
	await tree.create_timer(1.0).timeout
	var orbs: Array[QiOrbFx] = []
	for u: BattleUnit in [bm.hero, rest[0]]:
		orbs.append(_orb_of(u))
	var steps := [["闪动", ["chunyang"], 7.0], ["游走", ["taiji"], 8.0], ["叠着", ["chunyang", "taiji"], 7.0]]
	for step: Array in steps:
		for o in orbs:
			o.styles.assign(step[1])
		bm.hud.spawn_floating_text(bm.hero.get_head_world_pos(), bm.camera, step[0], Color.WHITE, true)
		await tree.create_timer(step[2]).timeout


## 归元、太极、无极的样板：各来一段，再三种叠着。--demo-skill=triad,,heifeng_bandits
static func _run_triad(bm: BattleManager) -> void:
	var tree := bm.get_tree()
	var rest := _line_up(bm)
	await tree.create_timer(0.8).timeout
	var orbs: Array[QiOrbFx] = [_orb_of(bm.hero), _orb_of(rest[0])]
	bm.grid.clear_all_tiles()
	rest[0].set_grid_cell(Vector2i(8, 5), true)
	for step: Array in [["归元", ["triad_guiyuan"]], ["太极", ["triad_taiji"]], ["无极", ["triad_wuji"]], ["三种叠着", ["triad_guiyuan", "triad_taiji", "triad_wuji"]]]:
		if OS.has_environment("DEMO_ONLY") and step[0] != OS.get_environment("DEMO_ONLY"):
			continue
		for o in orbs:
			o.styles.assign(step[1])
		bm.hud.spawn_floating_text(bm.hero.get_head_world_pos(), bm.camera, step[0], Color.WHITE, true)
		await tree.create_timer(4.0).timeout


## 这个人身上的斗气，改成由录像指定样子
static func _orb_of(u: BattleUnit) -> QiOrbFx:
	for c in u.get_children():
		if c is QiOrbFx:
			(c as QiOrbFx).forced = true
			return c
	return null


## 人多、每人一个球、颜色各不相同的样板；人不够就从别的遭遇借几个来站着。--demo-skill=crowd,,heifeng_bandits
static func _run_crowd(bm: BattleManager) -> void:
	var tree := bm.get_tree()
	var folk: Array[BattleUnit] = [bm.hero]
	folk.append_array(bm.allies)
	folk.append_array(bm.dummies)
	for enc: String in ["wudang_spar_array", "wudang_ring_shen", "wudang_spar_song"]:
		for cfg: Dictionary in EnemyAI.get_encounter(enc).get("units", []):
			if folk.size() < CROWD_CELLS.size():
				var b := BattleUnit.new()
				bm.units_root.add_child(b)
				b.setup_bandit(cfg)
				folk.append(b)
	var looks: Array[String] = ["chunyang", "jade", "azure", "rose", "violet", "ember", "taiji", "indigo", "silver"]
	for i in range(folk.size()):
		folk[i].set_grid_cell(CROWD_CELLS[i], true)
		folk[i].face_toward_cell(Vector2i(8, 5) if i > 0 else Vector2i(9, 5))
		_orb_of(folk[i]).styles.assign([looks[i]])
	print("[CROWD] %d" % folk.size())
	bm.stage.recenter_camera()
	await tree.create_timer(5.0).timeout
	bm.stage.zoom_camera(-1.0)
	await tree.create_timer(7.0).timeout
	for deg: float in [14.0, -28.0]: # 镜头抬高、压低，看球还圆不圆
		bm.stage.tilt_camera(deg)
		await tree.create_timer(2.5).timeout


const CROWD_CELLS: Array[Vector2i] = [Vector2i(6, 5), Vector2i(8, 5), Vector2i(7, 4), Vector2i(9, 6), Vector2i(5, 6), Vector2i(8, 3), Vector2i(10, 4), Vector2i(7, 6), Vector2i(9, 5)]


## 只看泛用的正面状态。--demo-skill=boon,,heifeng_bandits
static func _run_boon(bm: BattleManager) -> void:
	var tree := bm.get_tree()
	var rest := _line_up(bm)
	await tree.create_timer(1.0).timeout
	for id: String in BOON_NAMES:
		for u: BattleUnit in [bm.hero, rest[0]]:
			u.guard_turns = 2 if id == "guard" else 0
			u.qinggong_buff_turns = 2 if id == "qinggong" else 0
			if id == "heal":
				u.hp = u.max_hp / 2
				u.apply_heal(u.max_hp / 4)
		bm.hud.spawn_floating_text(bm.hero.get_head_world_pos(), bm.camera, BOON_NAMES[id], Color.WHITE, true)
		await tree.create_timer(3.6).timeout


const BOON_NAMES := {"guard": "架招", "heal": "回血", "qinggong": "轻身"}


## 主角和一个敌人面对面站好，别人挪远，镜头拉近
static func _line_up(bm: BattleManager) -> Array[BattleUnit]:
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	bm.hero.set_facing_dir(Vector2i(1, 0))
	var rest: Array[BattleUnit] = []
	rest.append_array(bm.dummies)
	rest.append_array(bm.allies)
	for i in range(rest.size()):
		rest[i].set_grid_cell(Vector2i(9, 5) if i == 0 else Vector2i(10 + i, 2), true)
		rest[i].face_toward_cell(bm.hero.grid_cell)
	bm.stage.recenter_camera()
	bm.stage.zoom_camera(-1.0)
	return rest


## 主角的几招剑法挨着放：--demo-skill=stabs,,heifeng_bandits 是用“刺”的四招，swings 是用“扫”和“运剑”的五招；
## 后面加 _back、_front、_left 换方向，不加朝右
static func _run_arts(bm: BattleManager, ms: MartialMeridianSystem, sids: Array[String], d: Vector2i) -> void:
	var tree := bm.get_tree()
	for u: BattleUnit in bm.all_units:
		if u != bm.hero:
			u.set_grid_cell(Vector2i(bm.all_units.find(u), 0), true)
	bm.hero.set_grid_cell(Vector2i(6, 5), true)
	for i in range(mini(2, bm.dummies.size())):
		var at := d * (i + 1)
		if d.x == 0 and sids[0] == "liangyi_sword": # 扫的范围宽，敌人站两边，别挡住主角
			at = d + Vector2i(1 - 2 * i, 0)
		bm.dummies[i].set_grid_cell(Vector2i(6, 5) + at, true)
		bm.dummies[i].set_facing_dir(-d)
	bm.stage.zoom_camera(-0.5)
	var basic: Array = bm.skills.duplicate()
	for sid: String in sids:
		var def: Dictionary = BattleManager.WUDANG_SKILLS.get(sid, {})
		for sk: Dictionary in basic:
			if str(sk["id"]) == sid:
				def = sk
		ms.learn_skill(sid)
		bm.set_skill_slot(def)
		var slot := int(def["index"])
		for foe: BattleUnit in bm.dummies:
			foe.hp = foe.max_hp
		bm.hero.qi = bm.hero.max_qi
		bm.skill_cooldowns.fill(0)
		bm.stage.set_focus_closeup(true, bm.hero.position + Vector3(d.x, 0.0, d.y) * 0.8, 0.0)
		bm._begin_hero_turn()
		bm.grid.clear_all_tiles()
		bm.hero.set_facing_dir(d)
		bm.hero.set_sheet("combat")
		bm.hero.set_frame(1)
		bm.hud.spawn_floating_text(bm.hero.get_head_world_pos() + Vector3(0.0, 0.5, 0.0), bm.camera, str(def["name"]), Color.WHITE, true)
		for i in range(14):
			await tree.process_frame
		var cast := bm.execute_hero_skill(slot, bm.hero.grid_cell + d)
		print("[ART] ", sid, " ", cast["executed"])
		while bm.phase == BattleManager.Phase.ANIMATING:
			await tree.process_frame


## 只看青锋直刺：镜头拉近，右、左、朝镜头、朝里各刺一次。--demo-skill=thrust,,heifeng_bandits
static func _run_thrust(bm: BattleManager) -> void:
	var tree := bm.get_tree()
	var foe := bm.dummies[0]
	for u: BattleUnit in bm.all_units:
		if u != bm.hero and u != foe:
			u.set_grid_cell(Vector2i(bm.all_units.find(u), 0), true)
	bm.stage.zoom_camera(-0.5)
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		bm.hero.set_grid_cell(Vector2i(7, 5), true)
		foe.set_grid_cell(Vector2i(7, 5) + d, true)
		foe.set_facing_dir(-d)
		bm.hero.set_facing_dir(d)
		foe.hp = foe.max_hp
		bm.stage.set_focus_closeup(true, bm.hero.position, 0.0)
		bm._begin_hero_turn()
		bm.grid.clear_all_tiles()
		bm.hero.set_sheet("combat")
		bm.hero.set_frame(1)
		for i in range(12):
			await tree.process_frame
		bm.execute_hero_skill(0, bm.hero.grid_cell + d)
		while bm.phase == BattleManager.Phase.ANIMATING:
			await tree.process_frame


## 镜头从最低转到最高再转回来，身上带着火和斗气。--demo-skill=tilt,,heifeng_bandits
static func _run_tilt(bm: BattleManager) -> void:
	var tree := bm.get_tree()
	var rest := _line_up(bm)
	bm.stage.zoom_camera(0.35)
	bm.hero.qi_buff_turns = 3
	rest[0].statuses = {"burn": 3}
	await tree.create_timer(1.0).timeout
	for leg: Array in [[1.0, 26.0], [-1.0, 36.0], [1.0, 10.0]]: # [往哪边转，转几度]
		var left: float = leg[1]
		while left > 0.0:
			await tree.process_frame
			var deg := minf(left, 11.0 * bm.get_process_delta_time())
			bm.stage.tilt_camera(deg * float(leg[0]))
			left -= deg
		await tree.create_timer(1.2).timeout


## 只看状态：主角和一个敌人身上挨个换，镜头拉近。--demo-skill=status,,heifeng_bandits
static func _run_status(bm: BattleManager) -> void:
	var tree := bm.get_tree()
	var rest := _line_up(bm)
	await tree.create_timer(1.0).timeout
	for id: String in ["burn", "poison", "frost", "bleed", "slack", "root", "coil", "ward_broken", "pulse_lock", "mianjin", "inner_wound", "armor_shred"]:
		for u: BattleUnit in [bm.hero, rest[0]]:
			u.statuses = {id: 3} if Statuses.INFO.has(id) else {}
			u.ward_broken = 1 if id == "ward_broken" else 0
			u.pulse_locks = 1 if id == "pulse_lock" else 0
			u.mianjin = 2 if id == "mianjin" else 0
			u.mianjin_turns = u.mianjin
			u.inner_wound = 20 if id == "inner_wound" else 0
			u.armor_shred_turns = 2 if id == "armor_shred" else 0
		bm.hud.spawn_floating_text(bm.hero.get_head_world_pos(), bm.camera, STATUS_NAMES[id], Color.WHITE, true)
		await tree.create_timer(3.2).timeout
