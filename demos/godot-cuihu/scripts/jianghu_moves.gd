class_name JianghuMoves
extends RefCounted

## 江湖武学的出招演出和特效（看板 #148）。时长、大小按格子一档档往上：
## 通背拳约 0.7 秒贴着手，卸腕散手约 1.2 秒一人高，铁臂靠约 2.2 秒平视，开碑手 4 秒多、碑有三人高。
## 掉血、跳字、顿帧、慢放都用 BattleManager 现成的，画网格用 WudangSkillVFX 现成的。

const STELE_SHADER := preload("res://shaders/stone_stele.gdshader")
const STELE := Vector2(2.9, 4.6) # 石碑多大（米）
const STELE_HIT := Vector2(0.5, 0.40) # 掌印在碑上的位置，比人头高，不让对手挡住
const PALM_TEX := preload("res://assets/textures/fx_stele_palm.png") # 五指分开的掌印
const STELE_PALM := 1.75 # 掌印多宽（米）
const HEMP := Color(0.84, 0.72, 0.52) # 通背拳，麻布黄
const TEA := Color(0.62, 0.78, 0.70) # 卸腕散手，淡茶青
const CLAY := Color(0.78, 0.50, 0.24) # 铁臂靠，土赭
const GILT := Color(1.0, 0.72, 0.26) # 开碑手，石缝里的金光


static func play(bm: BattleManager, sid: String, dir: Vector2i, cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var idx := int(JianghuArts.SKILLS[sid]["index"])
	var fwd := Vector3(float(dir.x), 0.0, float(dir.y)).normalized()
	match sid:
		"tongbei_fist":
			await _tongbei(bm, idx, fwd, cells, summary, gen)
		"xiewan_hand":
			await _xiewan(bm, idx, fwd, cells, summary, gen)
		"tiebi_kao":
			await _tiebi(bm, idx, fwd, cells, summary, gen)
		"kaibei_hand":
			await _kaibei(bm, idx, fwd, cells, summary, gen)


# 通背拳（普攻）：不切镜。先把背弓起来，一条劲从后手甩到前手，前后两格先后挨到
static func _tongbei(bm: BattleManager, idx: int, fwd: Vector3, cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var hero := bm.hero
	hero.set_sheet("fist")
	hero.set_frame(0)
	hero.set_lunge_offset(fwd * -0.06)
	if not await bm._wait_scaled(0.09, gen): return
	hero.set_frame(1)
	hero.set_lunge_offset(fwd * -0.16)
	if not await bm._wait_scaled(0.11, gen): return
	hero.set_frame(2)
	hero.set_lunge_offset(fwd * 0.40)
	spawn_whip(bm.wudang_vfx, hero.position, fwd, 0.46)
	var dodged: Array[BattleUnit] = []
	var plan := bm._plan_hits(idx, cells, summary, dodged)
	for i in range(plan.size()):
		if i > 0 and not await bm._wait_scaled(0.07, gen): return
		var u: BattleUnit = plan[i]["unit"]
		spawn_smack(bm.wudang_vfx, u.position - fwd * 0.18, fwd, HEMP, 0.55, 0.34)
		bm._apply_last_part(plan[i], int(plan[i]["total"]), 0.15, 1, summary)
	bm._show_dodges(dodged)
	bm.hud.spawn_floating_text(hero.get_head_world_pos(), bm.camera, "+%d 真气" % bm.last_qi_gain, Color(0.40, 0.90, 1.00), false, false, 0)
	if not plan.is_empty():
		bm.stage.trigger_camera_shake(0.09, 0.16, fwd)
		if not await bm._do_hitstop(0.06, gen): return
	bm.grid.sync_unit_facing_markers(bm.all_units)
	if not await bm._wait_scaled(0.24, gen): return
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.10)
	if not await bm._wait_scaled(0.14, gen): return
	bm._stand_up()
	await bm._wait_scaled(0.05, gen)


# 市井卸腕散手（二式）：搭手、绕腕两圈、往旁边一带，对手跟着歪过去
static func _xiewan(bm: BattleManager, idx: int, fwd: Vector3, cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var hero := bm.hero
	hero.set_sheet("palm")
	hero.set_frame(1)
	if not await bm._wait_scaled(0.12, gen): return
	hero.set_sheet("claw")
	hero.set_frame(1)
	hero.set_lunge_offset(fwd * 0.26)
	var dodged: Array[BattleUnit] = []
	var plan := bm._plan_hits(idx, cells, summary, dodged, 0.30)
	var wrist := hero.position + fwd * 0.72
	spawn_wrist_coil(bm.wudang_vfx, wrist, fwd, 0.52)
	if not await bm._wait_scaled(0.10, gen): return
	for e in plan:
		bm._apply_part(e["unit"], int(e["d1"]), hero.position, 0.04, Vector2(-18, 0))
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.32)
	if not await bm._wait_scaled(0.34, gen): return
	# 一拧一带
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	if side.z < -0.1 or side.x < -0.1:
		side = -side # 往镜头这边带，看得清
	hero.set_sheet("palm")
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.16 + side * 0.10)
	spawn_wrist_snap(bm.wudang_vfx, wrist, fwd, side, 0.44)
	for e in plan:
		bm._apply_last_part(e, int(e["total"]) - int(e["d1"]), 0.0, 2, summary)
		var u: BattleUnit = e["unit"]
		if u.is_alive:
			u.set_lunge_offset(side * 0.30 - fwd * 0.10)
	bm._show_dodges(dodged)
	if not plan.is_empty():
		bm.stage.trigger_camera_shake(0.10, 0.18, side)
		if not await bm._do_hitstop(0.07, gen): return
	if not await bm._wait_scaled(0.30, gen): return
	for e in plan:
		(e["unit"] as BattleUnit).set_lunge_offset(Vector3.ZERO)
	if not await bm._wait_scaled(0.12, gen): return
	bm.grid.sync_unit_facing_markers(bm.all_units)
	bm._stand_up()
	await bm._wait_scaled(0.06, gen)


# 铁臂靠（三式）：镜头放平。沉一下身，跺脚，整个人撞上去，气墙推着人往后飞，撞上东西再震一下
static func _tiebi(bm: BattleManager, idx: int, fwd: Vector3, cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var hero := bm.hero
	var fx := bm.wudang_vfx
	var dodged: Array[BattleUnit] = []
	var plan := bm._plan_hits(idx, cells, summary, dodged)
	bm.last_skill_used_cinematic_cam = true
	bm.stage.enter_cinematic_camera(hero.position + fwd * 1.2, 10.5, 9.6, 32.0, 0.28 / bm.speed_mult, 0.0, 1.25, 0.18)
	if bm.atmosphere_system != null:
		bm.atmosphere_system.set_cinematic_dim(0.42, false, 3.4)
	hero.set_sheet("iron")
	hero.set_frame(0)
	hero.set_lunge_offset(fwd * -0.14)
	fx.spawn_iron_gather(hero.position, 0.40)
	if not await bm._wait_scaled(0.36, gen): return
	hero.set_sheet("fist")
	hero.set_frame(1)
	hero.set_lunge_offset(fwd * -0.24)
	spawn_stomp(fx, hero.position - fwd * 0.2, 0.50)
	bm.stage.trigger_camera_shake(0.10, 0.14, Vector3.DOWN)
	if not await bm._wait_scaled(0.16, gen): return

	# 靠：两步并一步，肩膀先到
	hero.set_sheet("taiji_b")
	hero.set_frame(2)
	for i in range(3):
		hero.set_lunge_offset(fwd * [0.10, 0.45, 0.78][i])
		hero.spawn_afterimage(bm.fx_root, hero.position + fwd * [-0.10, 0.20, 0.48][i])
		if not await bm._wait_scaled(0.03, gen): return
	spawn_body_wall(fx, hero.position + fwd * 1.0, fwd, 0.85)
	if bm.atmosphere_system != null:
		bm.atmosphere_system.trigger_qi_gust(1.50)
	bm.stage.trigger_camera_shake(0.30, 0.34, fwd)
	var from := {}
	for e in plan:
		from[e["unit"]] = (e["unit"] as BattleUnit).grid_cell
	var stunned := false
	for e in plan:
		bm._apply_last_part(e, int(e["total"]), 0.0, 3, summary)
		stunned = stunned or (e["unit"] as BattleUnit).stun_turns > 0
	bm._show_dodges(dodged)
	if not plan.is_empty():
		if not await bm._do_hitstop(0.10, gen): return
	if not await bm._wait_scaled(0.20, gen): return
	for e in plan: # 退不动的那一格上，撞出第二声
		var u: BattleUnit = e["unit"]
		if u.is_alive and BattleGrid.manhattan(from[u], u.grid_cell) < int(bm.skills[idx].get("knockback", 0)):
			spawn_smack(fx, BattleStage.grid_to_world(u.grid_cell) + fwd * 0.45, fwd, CLAY, 1.0, 0.5)
			bm.stage.trigger_camera_shake(0.18, 0.22, fwd)
	bm.grid.sync_unit_facing_markers(bm.all_units)
	if not await bm._wait_scaled(0.50, gen): return
	hero.set_sheet("fist")
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.30)
	bm.stage.exit_cinematic_camera(0.40 / bm.speed_mult)
	if bm.atmosphere_system != null:
		bm.atmosphere_system.set_cinematic_dim(0.0, false, 3.2)
	if not await bm._wait_scaled(0.26, gen): return
	bm._stand_up()
	await bm._wait_scaled(0.12, gen)


# 开碑手（绝式）：四周压暗，对手身后立起一块三人高的石碑。第一掌印上去，金光顺着石缝爬满；
# 第二掌推到底，碑炸开，慢放，切回俯视
static func _kaibei(bm: BattleManager, idx: int, fwd: Vector3, cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var hero := bm.hero
	var fx := bm.wudang_vfx
	var atmo := bm.atmosphere_system
	var dodged: Array[BattleUnit] = []
	var plan := bm._plan_hits(idx, cells, summary, dodged, 0.30)
	var spot := hero.position + fwd * BattleStage.CELL_SIZE

	# 起：沉肩，碎石往上浮
	hero.set_sheet("iron")
	hero.set_frame(0)
	fx.spawn_iron_gather(hero.position, 0.80)
	if atmo != null:
		atmo.set_cinematic_dim(0.45, false, 1.8)
	if not await bm._wait_scaled(0.42, gen): return

	# 立：镜头放平，碑从地里升起来
	bm.last_skill_used_cinematic_cam = true
	bm.stage.enter_cinematic_camera(hero.position.lerp(spot, 0.6), 8.5, 11.2, 34.5, 0.34 / bm.speed_mult, 0.0, 2.05, 0.18)
	if atmo != null:
		atmo.set_cinematic_dim(0.76, false, 3.4)
	var stele := spawn_stele(fx, spot, 0.55)
	bm.stage.trigger_camera_shake(0.12, 0.55)
	if not await bm._wait_scaled(0.40, gen): return
	hero.set_frame(1)
	hero.set_lunge_offset(fwd * -0.10)
	if not await bm._wait_scaled(0.52, gen): return

	# 印：头一掌落到碑上，掌印发亮
	hero.set_frame(2)
	hero.set_lunge_offset(fwd * 0.42)
	mark_stele(fx, stele, 0.80)
	spawn_smack(fx, spot - fwd * 0.2, fwd, GILT, 0.8, 0.5)
	for e in plan:
		bm._apply_part(e["unit"], int(e["d1"]), hero.position, 0.08, Vector2(-26, 0))
	bm.stage.trigger_camera_shake(0.20, 0.26, fwd)
	if atmo != null:
		atmo.trigger_qi_gust(1.30)
	if not await bm._wait_scaled(0.62, gen): return

	# 开：后手跟上，碑从掌印那里炸开
	hero.set_sheet("palm")
	hero.set_frame(1)
	hero.set_lunge_offset(fwd * 0.20)
	if not await bm._wait_scaled(0.20, gen): return
	hero.set_frame(2)
	hero.set_lunge_offset(fwd * 0.52)
	break_stele(fx, stele, fwd, 1.30)
	if atmo != null:
		atmo.trigger_qi_gust(2.30)
	bm.stage.trigger_camera_shake(0.48, 0.55, fwd)
	bm.hud.retire_part_numbers()
	for e in plan:
		bm._apply_last_part(e, int(e["total"]) - int(e["d1"]), 0.42, 3, summary)
	bm._show_dodges(dodged)
	if not plan.is_empty():
		if not await bm._do_hitstop(0.12, gen): return
	bm.grid.sync_unit_facing_markers(bm.all_units)
	if not await bm._slow_finish(not plan.is_empty(), gen): return
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.12)
	if not await bm._wait_scaled(0.34, gen): return
	bm._stand_up()
	await bm._wait_scaled(0.12, gen)


# ------------------------------------------------------------------ 特效

## 一条鞭子似的劲：从背后甩过肩头，直送到第二格
static func spawn_whip(fx: WudangSkillVFX, origin: Vector3, fwd: Vector3, sec: float) -> Node3D:
	var root := fx._fx_root("TongbeiWhip", origin)
	var tw := fx._tween(root)
	tw.set_parallel(true)
	var reach := BattleStage.CELL_SIZE * 2.0 + 0.15
	for k in range(2): # 主劲一条，下面贴着一条细的
		var pts := PackedVector3Array()
		for i in range(25):
			var t := i / 24.0
			var wave := sin(t * PI * 2.2) * 0.26 * (1.0 - t) # 近身处起伏大，越往前越直
			pts.append(fwd * lerpf(-0.55, reach - 0.35 * k, t) + Vector3.UP * (0.92 - 0.16 * k + wave) + Vector3(0.0, 0.0, 0.14))
		fx._add_stroke(root, tw, pts, 0.24 - 0.11 * k, HEMP.lerp(Color.WHITE, 0.20 * k), 0.15, 0.03 * k, sec, 3.0 + k * 4.0)
	var dust := WudangSkillVFX._drops(HEMP.darkened(0.15), 20, sec, BaseMaterial3D.BLEND_MODE_MIX)
	dust.position = Vector3.UP * 0.12
	dust.direction = -fwd + Vector3.UP * 0.4
	dust.spread = 35.0
	dust.initial_velocity_max = 3.2
	root.add_child(dust)
	fx._apply_speed()
	tw.chain().tween_callback(root.queue_free)
	return root


## 实实在在挨了一下：一圈短气浪，几点碎屑
static func spawn_smack(fx: WudangSkillVFX, pos: Vector3, fwd: Vector3, col: Color, size: float, sec: float) -> Node3D:
	var root := fx._fx_root("Smack", Vector3(pos.x, fx.ground_y, pos.z))
	var tw := fx._tween(root)
	tw.set_parallel(true)
	var ring := Node3D.new() # 圈竖着，朝出手的方向，往镜头偏一点才看得出是圈
	root.add_child(ring)
	ring.position.y = 0.88
	ring.basis = Basis(Quaternion(Vector3.UP, (fwd + Vector3(0.0, 0.25, 0.62)).normalized()))
	fx._add_wave(ring, tw, col, col.lerp(Color.WHITE, 0.6), 0.22 * size, 1.05 * size, 0.0, sec, 4.0)
	var chips := WudangSkillVFX._drops(col.lerp(Color.WHITE, 0.2), int(34 * size), sec, BaseMaterial3D.BLEND_MODE_MIX)
	chips.position.y = 0.88
	chips.emission_sphere_radius = 0.15
	chips.initial_velocity_max = 5.5 * size
	root.add_child(chips)
	fx._apply_speed()
	tw.chain().tween_callback(root.queue_free)
	return root


## 绕着手腕的两圈，越收越紧
static func spawn_wrist_coil(fx: WudangSkillVFX, pos: Vector3, fwd: Vector3, sec: float) -> Node3D:
	var root := fx._fx_root("WristCoil", pos + Vector3.UP * 0.90 + Vector3(0.0, 0.0, 0.30))
	var tw := fx._tween(root)
	tw.set_parallel(true)
	for k in range(2):
		var pts := PackedVector3Array()
		for i in range(49):
			var t := i / 48.0
			var a := t * TAU * 1.9 + PI * k
			var r := lerpf(0.72, 0.16, t)
			pts.append(Vector3(cos(a) * r, sin(a) * r * 0.80, sin(a) * r * 0.25) + fwd * lerpf(-0.10, 0.12, t))
		fx._add_stroke(root, tw, pts, 0.15, TEA.lerp(Color.WHITE, 0.30 * k), 0.35, 0.05 * k, sec, 2.0 + k * 5.0)
	tw.chain().tween_callback(root.queue_free)
	return root


## 一拧：劲往旁边泄出去，散成几缕
static func spawn_wrist_snap(fx: WudangSkillVFX, pos: Vector3, fwd: Vector3, side: Vector3, sec: float) -> Node3D:
	var root := fx._fx_root("WristSnap", pos + Vector3.UP * 0.90 + Vector3(0.0, 0.0, 0.30))
	var tw := fx._tween(root)
	tw.set_parallel(true)
	for k in range(3):
		var pts := PackedVector3Array()
		for i in range(17):
			var t := i / 16.0
			pts.append(side * (1.25 - 0.18 * k) * t + fwd * (0.55 + 0.20 * k) * t * (1.0 - t) * 2.0 + Vector3.UP * (0.10 * (1 - k) - 0.55 * t * t))
		fx._add_stroke(root, tw, pts, 0.17 - 0.03 * k, TEA.lerp(Color.WHITE, 0.18 * k), 0.55, 0.03 * k, sec, 6.0 + k * 3.0)
	var puff := WudangSkillVFX._drops(TEA.lerp(Color.WHITE, 0.35), 26, sec, BaseMaterial3D.BLEND_MODE_MIX)
	puff.position = Vector3.ZERO
	puff.emission_sphere_radius = 0.12
	puff.direction = side
	puff.spread = 38.0
	puff.initial_velocity_max = 4.0
	root.add_child(puff)
	fx._apply_speed()
	tw.chain().tween_callback(root.queue_free)
	return root


## 跺脚：脚下一圈土
static func spawn_stomp(fx: WudangSkillVFX, pos: Vector3, sec: float) -> Node3D:
	var root := fx._fx_root("Stomp", Vector3(pos.x, fx.ground_y, pos.z))
	var tw := fx._tween(root)
	tw.set_parallel(true)
	fx._add_wave(root, tw, CLAY.darkened(0.25), CLAY.lerp(Color.WHITE, 0.35), 0.26, 1.35, 0.14, sec, 7.0)
	var dust := WudangSkillVFX._drops(CLAY.darkened(0.2), 40, sec, BaseMaterial3D.BLEND_MODE_MIX)
	dust.position.y = 0.10
	dust.direction = Vector3.UP
	dust.spread = 70.0
	dust.initial_velocity_max = 4.0
	root.add_child(dust)
	fx._apply_speed()
	tw.chain().tween_callback(root.queue_free)
	return root


## 肩膀推出去的气墙：几道弧一层套一层往前压，一人半高，后面拖着土
static func spawn_body_wall(fx: WudangSkillVFX, pos: Vector3, fwd: Vector3, sec: float) -> Node3D:
	var root := fx._fx_root("BodyWall", Vector3(pos.x, fx.ground_y, pos.z))
	var tw := fx._tween(root)
	tw.set_parallel(true)
	var wide := Vector3(-fwd.z, 0.0, fwd.x)
	for k in range(4):
		var pts := PackedVector3Array()
		for i in range(33):
			var a := lerpf(-1.25, 1.25, i / 32.0) # 一张弓，肚子朝前
			pts.append(fwd * (cos(a) * 0.95 - 0.55) + (Vector3.UP * 0.92 + wide * 0.38) * sin(a) * 1.18 + Vector3.UP * 1.08)
		var arc := Node3D.new()
		root.add_child(arc)
		arc.position = fwd * (0.05 - 0.16 * k)
		arc.scale = Vector3.ONE * (0.60 + 0.06 * k)
		var d := 0.045 * k
		fx._add_stroke(arc, tw, pts, 0.36 - 0.06 * k, [CLAY, CLAY.darkened(0.35), CLAY.lerp(Color.WHITE, 0.45), WudangSkillVFX.INK][k], 0.40, d, sec, 1.0 + 4.0 * k)
		tw.tween_property(arc, "position", fwd * (1.75 - 0.30 * k), sec * 0.75).set_delay(d).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(arc, "scale", Vector3.ONE * (1.05 - 0.05 * k), sec * 0.5).set_delay(d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for spec: Array in [[CLAY.darkened(0.30), 90, 2.2], [CLAY.lerp(Color.WHITE, 0.25), 50, 1.4]]:
		var dust := WudangSkillVFX._drops(spec[0], int(spec[1]), sec * 0.9, BaseMaterial3D.BLEND_MODE_MIX)
		dust.position = Vector3.UP * 0.45
		dust.direction = fwd + Vector3.UP * 0.35
		dust.spread = 32.0
		dust.initial_velocity_min = 3.0
		dust.initial_velocity_max = 10.0
		dust.scale_amount_max = float(spec[2])
		root.add_child(dust)
	fx._apply_speed()
	var light := OmniLight3D.new()
	light.light_color = CLAY.lerp(Color.WHITE, 0.3)
	light.light_energy = 3.0
	light.omni_range = 5.0
	light.position = Vector3(0.0, 1.0, 0.8)
	root.add_child(light)
	tw.tween_property(light, "light_energy", 0.0, sec * 0.5)
	tw.chain().tween_callback(root.queue_free)
	return root


## 石碑从地里升起来，立在对手身后。碑是一块块拼的，后面才好炸开
static func spawn_stele(fx: WudangSkillVFX, spot: Vector3, rise: float) -> Node3D:
	var root := fx._fx_root("Stele", Vector3(spot.x, fx.ground_y, spot.z - 0.75))
	var mat := ShaderMaterial.new()
	mat.shader = STELE_SHADER
	mat.render_priority = 1
	for kv: Array in [["size_m", STELE], ["hit_at", STELE_HIT], ["glow", GILT], ["palm_tex", PALM_TEX], ["palm_m", Vector2(1.0, 1.0 / PALM_TEX.get_size().aspect()) * STELE_PALM], ["heat", 1.0], ["palm", 0.0], ["crack", 0.0], ["dissolve", 0.0]]:
		mat.set_shader_parameter(kv[0], kv[1])
	root.set_meta("mat", mat)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var cols := 5
	var rows := 7
	var corner := func(cx: int, cy: int) -> Vector2: # 0..1，边上的不动，里面的错开
		return Vector2(cx, cy) / Vector2(cols, rows)
	var pts: Array[Vector2] = []
	for cy in range(rows + 1):
		for cx in range(cols + 1):
			var p: Vector2 = corner.call(cx, cy)
			if cx > 0 and cx < cols:
				p.x += rng.randf_range(-0.34, 0.34) / cols
			if cy > 0 and cy < rows:
				p.y += rng.randf_range(-0.34, 0.34) / rows
			pts.append(p)
	for cy in range(rows):
		for cx in range(cols):
			var i := cy * (cols + 1) + cx
			_add_piece(fx, body, mat, [pts[i], pts[i + 1], pts[i + cols + 2], pts[i + cols + 1]])
	body.position.y = -STELE.y
	var tw := fx._tween(root)
	tw.set_parallel(true)
	tw.tween_property(body, "position:y", 0.0, rise).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	for spec: Array in [[WudangSkillVFX.EARTH.darkened(0.4), 70, 2.2], [WudangSkillVFX.INK, 50, 1.8]]:
		var dust := WudangSkillVFX._drops(spec[0], int(spec[1]), 0.7, BaseMaterial3D.BLEND_MODE_MIX)
		dust.position = Vector3(0.0, 0.1, 0.2)
		dust.explosiveness = 0.3
		dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		dust.emission_box_extents = Vector3(STELE.x * 0.5, 0.05, 0.2)
		dust.direction = Vector3.UP
		dust.spread = 45.0
		dust.initial_velocity_max = 5.0
		dust.scale_amount_max = float(spec[2])
		root.add_child(dust)
	fx._apply_speed()
	return root


## 碑上的一块。uv2 记这一点离这块的边多远，着色器拿它画裂缝
static func _add_piece(fx: WudangSkillVFX, body: Node3D, mat: ShaderMaterial, quad: Array) -> void:
	var mid := Vector2.ZERO
	for p: Vector2 in quad:
		mid += p * 0.25
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4): # 四个三角，尖都在中间：边上是零，中间是到这条边的距离
		var a: Vector2 = quad[i]
		var b: Vector2 = quad[(i + 1) % 4]
		var away := absf(((b - a) * STELE).normalized().cross((mid - a) * STELE))
		for v: Array in [[mid, away], [b, 0.0], [a, 0.0]]:
			var uv: Vector2 = v[0]
			st.set_uv(uv)
			st.set_uv2(Vector2(v[1], v[1]))
			st.add_vertex(Vector3((uv.x - mid.x) * STELE.x, (mid.y - uv.y) * STELE.y, 0.0))
	var piece := fx._add_mesh(body, st.commit(), mat, "Piece%d" % body.get_child_count())
	piece.position = Vector3((mid.x - 0.5) * STELE.x, (1.0 - mid.y) * STELE.y, 0.0)


## 掌印亮起来，金光顺着石缝往外爬
static func mark_stele(fx: WudangSkillVFX, root: Node3D, sec: float) -> void:
	var mat: ShaderMaterial = root.get_meta("mat")
	var tw := fx._tween(root)
	tw.set_parallel(true)
	tw.tween_property(mat, "shader_parameter/palm", 1.0, 0.06)
	tw.tween_property(mat, "shader_parameter/crack", 1.05, sec * 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.light_color = GILT
	light.light_energy = 0.0
	light.omni_range = 6.0
	light.position = Vector3(0.0, (1.0 - STELE_HIT.y) * STELE.y, 1.0)
	root.add_child(light)
	tw.tween_property(light, "light_energy", 3.2, sec * 0.5)


## 碑炸开：石块顺着掌力往外飞，边飞边转边落，慢慢碎没
static func break_stele(fx: WudangSkillVFX, root: Node3D, fwd: Vector3, sec: float) -> void:
	var mat: ShaderMaterial = root.get_meta("mat")
	var tw := fx._tween(root)
	tw.set_parallel(true)
	var hit := Vector3((STELE_HIT.x - 0.5) * STELE.x, (1.0 - STELE_HIT.y) * STELE.y, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for piece: Node3D in root.get_node("Body").get_children():
		var p0 := piece.position
		var out := (p0 - hit).normalized() * rng.randf_range(1.2, 2.6) + fwd * rng.randf_range(1.0, 4.2) + Vector3(0.0, 0.5, rng.randf_range(-1.2, 0.5))
		var spin := rng.randf_range(-3.5, 3.5)
		tw.tween_method(func(t: float) -> void:
			piece.position = p0 + out * t + Vector3.DOWN * 5.0 * t * t
			piece.rotation.z = spin * t, 0.0, 1.0, sec)
	tw.tween_property(mat, "shader_parameter/heat", 0.0, sec * 0.35)
	tw.tween_property(mat, "shader_parameter/dissolve", 1.0, sec * 0.5).set_delay(sec * 0.5)
	var light := root.get_node_or_null("Glow") as OmniLight3D
	if light != null:
		light.light_energy = 6.0
		tw.tween_property(light, "light_energy", 0.0, sec * 0.7)
	for i in range(2):
		fx._add_wave(root, tw, [GILT, WudangSkillVFX.EARTH.darkened(0.35)][i], [GILT.lerp(Color.WHITE, 0.6), WudangSkillVFX.EARTH][i], 0.20 - 0.06 * i, 3.2 - 1.1 * i, 0.14 + 0.10 * i, sec * 0.45, 5.0 + 6.0 * i)
	for spec: Array in [[Color(0.34, 0.34, 0.35), 130, 2.8, BaseMaterial3D.BLEND_MODE_MIX], [WudangSkillVFX.INK, 70, 2.2, BaseMaterial3D.BLEND_MODE_MIX], [GILT, 110, 1.0, BaseMaterial3D.BLEND_MODE_ADD]]:
		var rock := WudangSkillVFX._drops(spec[0], int(spec[1]), sec * 0.8, spec[3])
		rock.position = Vector3(0.0, hit.y + 0.6, 0.2)
		rock.emission_sphere_radius = 1.0
		rock.direction = fwd + Vector3.UP * 0.6
		rock.spread = 75.0
		rock.initial_velocity_max = 11.0
		rock.scale_amount_max = float(spec[2])
		rock.gravity = Vector3(0, -10.0, 0)
		root.add_child(rock)
	fx._apply_speed()
	tw.chain().tween_callback(root.queue_free)
