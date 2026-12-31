class_name EnemySkillShow
extends RefCounted

## 对手使武当武功时的演出（任务 #99）：和主角用同一套特效，拳掌走空手的图，剑法走持剑的图。
## 只管样子，伤害、范围、冷却仍在 encounter_tables.json 和 BattleManager 里。
## sheet 用哪张出招表；wind 蓄势多久；hit 出手多久后打到；tail 打完停多久；lunge 往前探多少

const SHOWS := {
	"wd_yunshou": {"fx": "cotton", "sheet": "palm", "wind": 0.26, "hit": 0.48, "tail": 0.46, "lunge": 0.30},
	"wd_sword_point": {"fx": "flower", "sheet": "combat", "wind": 0.18, "hit": 0.05, "tail": 0.36, "lunge": 0.36},
	"wd_white_snake": {"fx": "cloud", "sheet": "combat", "wind": 0.22, "hit": 0.14, "tail": 0.52, "lunge": 0.40},
	"wd_lock_point": {"fx": "dipper", "sheet": "combat", "wind": 0.34, "hit": 0.10, "tail": 0.50, "lunge": 0.32},
	"wd_liangyi_sweep": {"fx": "liangyi", "sheet": "sweep", "wind": 0.26, "hit": 0.14, "tail": 0.60, "lunge": 0.36},
	"wd_taiji_sweep": {"fx": "rings", "sheet": "sweep", "wind": 0.42, "hit": 0.12, "tail": 0.62, "lunge": 0.30},
	"wd_taiji_guard": {"fx": "disc", "sheet": "palm", "wind": 0.30, "hit": 0.0, "tail": 0.90, "lunge": 0.0},
	"wd_shen_liuyun": {"fx": "cloud", "sheet": "combat", "wind": 0.34, "hit": 0.14, "tail": 0.68, "lunge": 0.46},
	"wd_shen_liangyi": {"fx": "liangyi", "sheet": "sweep", "wind": 0.42, "hit": 0.14, "tail": 0.85, "lunge": 0.42, "cam": 1.45, "dim": 0.42},
	"wd_shen_taiji": {"fx": "taiji", "sheet": "sweep", "wind": 0.38, "hit": 0.0, "tail": 1.05, "lunge": 0.0, "cam": 2.12, "dim": 0.74},
	"arena_frost_palm": {"fx": "frost", "sheet": "combat", "wind": 0.26, "hit": 0.14, "tail": 0.55, "lunge": 0.30},
	"arena_frost_pin": {"fx": "frost", "sheet": "combat", "wind": 0.34, "hit": 0.12, "tail": 0.55, "lunge": 0.20},
	"arena_frost_sweep": {"fx": "frost", "sheet": "combat", "wind": 0.46, "hit": 0.14, "tail": 0.80, "lunge": 0.34, "cam": 1.45, "dim": 0.42},
	"hunt_sword_thrust": {"fx": "cloud", "sheet": "combat", "wind": 0.20, "hit": 0.14, "tail": 0.50, "lunge": 0.40},
	"hunt_lock_step": {"fx": "dipper", "sheet": "combat", "wind": 0.34, "hit": 0.10, "tail": 0.50, "lunge": 0.32},
	"hunt_liangyi_array": {"fx": "liangyi", "sheet": "sweep", "wind": 0.26, "hit": 0.14, "tail": 0.60, "lunge": 0.36},
}
## 每个动作取第几列：四列的出招表，和六帧的“扫”（没有这张表的人自动退回出招表）
const COMBAT_COLS := {"start": 0, "ready": 1, "swing": 1, "hit": 2, "back": 1, "spin": 2, "end": 3}
const SWEEP_COLS := {"start": 0, "ready": 1, "swing": 2, "hit": 3, "back": 4, "spin": 1, "end": 5}
const SWEEP_LUNGE := 0.22 # 扫的弓步本身往前送，身子不用再探那么多


static func _pose(unit: BattleUnit, beat: String) -> void:
	unit.set_frame(int((SWEEP_COLS if unit.active_sheet == "sweep" else COMBAT_COLS)[beat]))


## 往前探；横扫打中时再往镜头挪一点，剑才画在同一排的人前面
static func _lunge(unit: BattleUnit, fwd: Vector3, far: float) -> void:
	unit.set_lunge_offset(fwd * minf(far, SWEEP_LUNGE) + BattleManager.SWEEP_NEAR if unit.active_sheet == "sweep" else fwd * far)


static func has_show(skill_id: String) -> bool:
	return SHOWS.has(skill_id)


## 从摆好架势演到打中那一刻；演到一半战斗没了就返回 false
static func play_until_hit(bm: BattleManager, unit: BattleUnit, skill_id: String, dir: Vector2i, gen: int) -> bool:
	var show: Dictionary = SHOWS[skill_id]
	var vfx := bm.wudang_vfx
	var fwd := Vector3(float(dir.x), 0.0, float(dir.y)).normalized()
	var ahead := unit.position + fwd * BattleStage.CELL_SIZE
	unit.set_sheet(str(show["sheet"]))
	_pose(unit, "ready")
	unit.set_lunge_offset(fwd * -0.08 if float(show["lunge"]) > 0.0 else Vector3.ZERO)
	if str(show["fx"]) == "taiji":
		return await _taiji(bm, unit, dir, show, gen)
	if show.has("cam"):
		_cut_in(bm, unit.position.lerp(bm.enemy_target.position, 0.5), 10.0, 10.4, 32.0, show)
	match str(show["fx"]):
		"dipper": # 踏罡步斗：脚下先亮出七星
			vfx.spawn_dipper(bm.enemy_target.position, true, 0.30, 1.05).scale = Vector3.ONE * 0.62
		"rings":
			vfx.spawn_sword_rings(unit.position, 0.50, true, 1.1)
		"frost": # 寒气先往掌心里收
			vfx.spawn_sword_rings(unit.position, float(show["wind"]) + 0.1, true, 0.8)
		"disc":
			vfx.spawn_taiji_disc(unit.position, 0.36, 1.35)
	var wind := float(show["wind"])
	if unit.active_sheet == "sweep": # 收剑、抡开、起手，加起来还是那么久
		_pose(unit, "start")
		if not await _wait(bm, unit, wind * 0.35, gen):
			return false
		_pose(unit, "ready")
		if not await _wait(bm, unit, wind * 0.65 - 0.04, gen):
			return false
		_pose(unit, "swing")
		wind = 0.04
	if not await _wait(bm, unit, wind, gen):
		return false
	_pose(unit, "hit")
	_lunge(unit, fwd, float(show["lunge"]))
	match str(show["fx"]):
		"cotton":
			vfx.spawn_cotton_palms(unit.position, fwd, 0.48)
		"flower", "dipper":
			vfx.spawn_taiyi_flower(unit.position, fwd, 0.50)
		"cloud":
			vfx.spawn_liuyun_cloud(unit.position, fwd, 0.85)
		"rings":
			vfx.spawn_sword_rings(unit.position, 0.75, false, 1.0)
			vfx.spawn_release_burst(unit.position, 0.90)
		"frost":
			vfx.spawn_liangyi_slash(ahead, false, 0.95)
		"liangyi": # 一赤一蓝两剑，第二剑才算打中
			vfx.spawn_liangyi_slash(ahead, true, 1.10)
			if not await _wait(bm, unit, 0.26, gen):
				return false
			_pose(unit, "back")
			if not await _wait(bm, unit, 0.08, gen):
				return false
			_pose(unit, "hit")
			vfx.spawn_liangyi_slash(ahead, false, 1.00)
	return await _wait(bm, unit, float(show["hit"]), gen)


## 切到平视、压暗全场，和主角的三式、绝式一个待遇
static func _cut_in(bm: BattleManager, focus: Vector3, pitch: float, dist: float, fov: float, show: Dictionary) -> void:
	bm.stage.enter_cinematic_camera(focus, pitch, dist, fov, 0.35 / bm.speed_mult, 0.0, float(show["cam"]), 0.18)
	if bm.atmosphere_system != null:
		bm.atmosphere_system.set_cinematic_dim(float(show["dim"]), false, 3.6)


## 太极剑（绝式）：脚下铺开太极图 → 压暗，剑圈往里收、人转一圈 → 阴阳两半合拢 → 一剑震开
static func _taiji(bm: BattleManager, unit: BattleUnit, dir: Vector2i, show: Dictionary, gen: int) -> bool:
	var vfx := bm.wudang_vfx
	_pose(unit, "start")
	vfx.spawn_taiji_disc(unit.position, 0.60, 3.10)
	if not await _wait(bm, unit, float(show["wind"]), gen):
		return false
	_pose(unit, "ready")
	_cut_in(bm, unit.position.lerp(bm.enemy_target.position, 0.35), 8.5, 11.9, 34.5, show)
	if not await _wait(bm, unit, 0.30, gen):
		return false
	vfx.spawn_taiji_half(unit.position, true, 0.85)
	vfx.spawn_sword_rings(unit.position, 0.95, true, 1.35)
	_pose(unit, "spin")
	var turn: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)]
	for i in range(8):
		unit.set_facing_dir(turn[i % 4])
		if not await _wait(bm, unit, 0.11, gen):
			return false
	unit.set_facing_dir(dir)
	_pose(unit, "swing")
	if not await _wait(bm, unit, 0.40, gen):
		return false
	vfx.spawn_taiji_half(unit.position, false, 0.32)
	if not await _wait(bm, unit, 0.52, gen):
		return false
	_pose(unit, "hit")
	vfx.spawn_sword_rings(unit.position, 0.85, false, 1.5)
	vfx.release_taiji_halves(0.90)
	vfx.spawn_release_burst(unit.position, 1.10)
	if bm.atmosphere_system != null:
		bm.atmosphere_system.trigger_qi_gust(2.20)
	bm.stage.trigger_camera_shake(0.36, 0.45)
	return true


## 梯云纵：半空连踏三朵云，一步比一步高，越过头顶落到指定的格子
static func play_tiyun(bm: BattleManager, unit: BattleUnit, land: Vector2i, gen: int) -> bool:
	var from := unit.position
	var to := BattleStage.grid_to_world(land)
	var heights: Array[float] = [0.0, 0.65, 1.25, 1.85, 0.0]
	var spans: Array[float] = [0.18, 0.18, 0.18, 0.28]
	unit.face_toward_cell(land)
	unit.set_sheet("run" if unit.has_gait() else "walk")
	for i in range(4):
		unit.set_frame(0 if i % 2 == 0 else (6 if unit.has_gait() else 2))
		var t := 0.0
		while t < spans[i]:
			await bm.get_tree().process_frame
			if not bm._bandit_turn_valid(gen, unit):
				return false
			t += bm.get_process_delta_time() * bm.speed_mult
			var u := clampf(t / spans[i], 0.0, 1.0)
			var p := from.lerp(to, (i + u) / 4.0)
			p.y += lerpf(heights[i], heights[i + 1], u * u if i == 3 else u) + sin(u * PI) * (0.22 if i < 3 else 0.0)
			unit.position = p
		if i < 3:
			bm.wudang_vfx.spawn_step_cloud(unit.position + Vector3(0.0, 0.0, -0.05), 0.75, 0.85 + 0.15 * i)
	unit.set_grid_cell(land, true)
	unit.set_sheet("walk")
	unit.set_frame(0)
	bm.stage.trigger_camera_shake(0.07, 0.14, Vector3.DOWN)
	return await _wait(bm, unit, 0.12, gen)


## 打中之后：掌力炸开，收势站好
static func finish(bm: BattleManager, unit: BattleUnit, skill_id: String, dir: Vector2i, landed: bool, gen: int) -> bool:
	var show: Dictionary = SHOWS[skill_id]
	if landed and str(show["fx"]) == "cotton":
		bm.wudang_vfx.spawn_cotton_burst(bm.enemy_target.position, 0.70, 1.0)
	var tail := float(show["tail"])
	if landed and str(show["fx"]) == "taiji": # 绝式和主角一样：慢放完直接切回来
		if not await bm._slow_finish(true, gen) or not bm._bandit_turn_valid(gen, unit):
			return false
	elif not await _wait(bm, unit, tail * 0.55, gen):
		return false
	_pose(unit, "end")
	if show.has("cam") and bm.stage.is_cinematic_active():
		if bm.atmosphere_system != null:
			bm.atmosphere_system.set_cinematic_dim(0.0, false, 3.4)
		bm.stage.exit_cinematic_camera(minf(0.42, tail * 0.45) / bm.speed_mult) # 收势等多久就退多久，别拖到下一回合
	unit.set_lunge_offset(Vector3(float(dir.x), 0.0, float(dir.y)).normalized() * (minf(float(show["lunge"]), SWEEP_LUNGE) if unit.active_sheet == "sweep" else float(show["lunge"])) * 0.3)
	if not await _wait(bm, unit, tail * 0.45, gen):
		return false
	unit.set_lunge_offset(Vector3.ZERO)
	unit.set_sheet("walk")
	unit.set_frame(0)
	return true


static func _wait(bm: BattleManager, unit: Variant, sec: float, gen: int) -> bool:
	return await bm._wait_scaled(sec, gen) and bm._bandit_turn_valid(gen, unit)
