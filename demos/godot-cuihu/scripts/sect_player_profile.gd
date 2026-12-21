class_name SectPlayerProfile
extends RefCounted

## SectManager 读写玩家状态用的最小接口（看板 #11）。
##
## 正式游戏里 SectManager 绑定 #10 的 Autoload /root/GameState（GameStateStore，字段和方法同名，鸭子类型对接）；
## 门禁要用干净的玩家时用这个类。约定的接口：
##   属性：morality: int、gender: String（"male" / "female"）、stance_id: String、silver: int
##   方法：add_morality(delta)、add_silver(delta)、spend_silver(cost) -> bool、
##         set_flag(key, value)、get_flag(key, default)
##   可选：grant_rewards(mp, silver, morality, source)（有就优先走它）、add_martial_points(delta)、
##         world_calendar + calendar_advanced 信号（有就让门派日期跟年历走）

var morality: int = 0
var gender: String = "male"
var stance_id: String = "zhongyong"
var silver: int = 0
var martial_points: int = 0
var global_flags: Dictionary = {}


func add_morality(delta: int) -> int:
	morality = clampi(morality + delta, -100, 100)
	return morality


func add_silver(delta: int) -> int:
	silver = maxi(0, silver + delta)
	return silver


func spend_silver(cost: int) -> bool:
	if cost < 0 or silver < cost:
		return false
	silver -= cost
	return true


func add_martial_points(delta: int) -> int:
	martial_points = maxi(0, martial_points + delta)
	return martial_points


func set_flag(key: String, value: Variant = true, _emit_sig: bool = true) -> void:
	global_flags[key] = value


func get_flag(key: String, default_val: Variant = false) -> Variant:
	return global_flags.get(key, default_val)
