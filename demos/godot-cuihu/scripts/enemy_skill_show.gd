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
	"wd_liangyi_sweep": {"fx": "liangyi", "sheet": "combat", "wind": 0.26, "hit": 0.14, "tail": 0.60, "lunge": 0.36},
	"wd_taiji_sweep": {"fx": "rings", "sheet": "combat", "wind": 0.42, "hit": 0.12, "tail": 0.62, "lunge": 0.30},
	"wd_taiji_guard": {"fx": "disc", "sheet": "palm", "wind": 0.30, "hit": 0.0, "tail": 0.90, "lunge": 0.0},
	"hunt_sword_thrust": {"fx": "cloud", "sheet": "combat", "wind": 0.20, "hit": 0.14, "tail": 0.50, "lunge": 0.40},
	"hunt_lock_step": {"fx": "dipper", "sheet": "combat", "wind": 0.34, "hit": 0.10, "tail": 0.50, "lunge": 0.32},
	"hunt_liangyi_array": {"fx": "liangyi", "sheet": "combat", "wind": 0.26, "hit": 0.14, "tail": 0.60, "lunge": 0.36},
}


static func has_show(skill_id: String) -> bool:
	return SHOWS.has(skill_id)


## 从摆好架势演到打中那一刻；演到一半战斗没了就返回 false
static func play_until_hit(bm: BattleManager, unit: BattleUnit, skill_id: String, dir: Vector2i, gen: int) -> bool:
	var show: Dictionary = SHOWS[skill_id]
	var vfx := bm.wudang_vfx
	var fwd := Vector3(float(dir.x), 0.0, float(dir.y)).normalized()
	var ahead := unit.position + fwd * BattleStage.CELL_SIZE
	unit.set_sheet(str(show["sheet"]))
	unit.set_frame(1)
	unit.set_lunge_offset(fwd * -0.08 if float(show["lunge"]) > 0.0 else Vector3.ZERO)
	match str(show["fx"]):
		"dipper": # 踏罡步斗：脚下先亮出七星
			vfx.spawn_dipper(bm.enemy_target.position, true, 0.30, 1.05).scale = Vector3.ONE * 0.62
		"rings":
			vfx.spawn_sword_rings(unit.position, 0.50, true, 1.1)
		"disc":
			vfx.spawn_taiji_disc(unit.position, 0.36, 1.35)
	if not await _wait(bm, unit, float(show["wind"]), gen):
		return false
	unit.set_frame(2)
	unit.set_lunge_offset(fwd * float(show["lunge"]))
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
		"liangyi": # 一赤一蓝两剑，第二剑才算打中
			vfx.spawn_liangyi_slash(ahead, true, 1.10)
			if not await _wait(bm, unit, 0.26, gen):
				return false
			unit.set_frame(1)
			if not await _wait(bm, unit, 0.08, gen):
				return false
			unit.set_frame(2)
			vfx.spawn_liangyi_slash(ahead, false, 1.00)
	return await _wait(bm, unit, float(show["hit"]), gen)


## 打中之后：掌力炸开，收势站好
static func finish(bm: BattleManager, unit: BattleUnit, skill_id: String, dir: Vector2i, landed: bool, gen: int) -> bool:
	var show: Dictionary = SHOWS[skill_id]
	if landed and str(show["fx"]) == "cotton":
		bm.wudang_vfx.spawn_cotton_burst(bm.enemy_target.position, 0.70, 1.0)
	var tail := float(show["tail"])
	if not await _wait(bm, unit, tail * 0.55, gen):
		return false
	unit.set_frame(3)
	unit.set_lunge_offset(Vector3(float(dir.x), 0.0, float(dir.y)).normalized() * float(show["lunge"]) * 0.3)
	if not await _wait(bm, unit, tail * 0.45, gen):
		return false
	unit.set_lunge_offset(Vector3.ZERO)
	unit.set_sheet("walk")
	unit.set_frame(0)
	return true


static func _wait(bm: BattleManager, unit: Variant, sec: float, gen: int) -> bool:
	return await bm._wait_scaled(sec, gen) and bm._bandit_turn_valid(gen, unit)
