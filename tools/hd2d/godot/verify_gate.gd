class_name VerifyGate
extends RefCounted
## 无头回归门禁小工具（通用版，2dhd 每套 --verify-xxx 都是这个模式）。
##
## 约定（scripts/run_checks.sh 靠它判断成败）：
##   每项打印 [NAME_OK] label detail 或 [NAME_FAIL] label detail
##   最后一行全部通过打印 [NAME_VERIFY_PASS] All N <what> passed!，否则退出码 1
##
## 用法（在 main.gd）：
##   func _ready():
##       if "--verify-camera" in OS.get_cmdline_user_args():
##           call_deferred("_run_verify_camera")
##   func _run_verify_camera() -> void:
##       var g := VerifyGate.new("CAMERA", "camera checks")
##       await get_tree().process_frame
##       g.check(rig.follow_pitch_deg < 21.0, "low_pitch", "%.1f" % rig.follow_pitch_deg)
##       g.finish(get_tree())

var name: String
var what: String
var passed := 0
var failed: Array[String] = []


func _init(p_name: String, p_what: String = "checks") -> void:
	name = p_name.to_upper()
	what = p_what


func check(ok: bool, label: String, detail: String = "") -> bool:
	if ok:
		passed += 1
		print("[%s_OK] %s %s" % [name, label, detail])
	else:
		failed.append(label)
		print("[%s_FAIL] %s %s" % [name, label, detail])
	return ok


## 近似相等，浮点检查用
func check_near(value: float, expected: float, tol: float, label: String) -> bool:
	return check(absf(value - expected) <= tol, label, "%.4f (want %.4f±%.4f)" % [value, expected, tol])


func finish(tree: SceneTree) -> void:
	var total := passed + failed.size()
	if failed.is_empty():
		print("[%s_VERIFY_PASS] All %d %s passed!" % [name, total, what])
		tree.quit(0)
	else:
		print("[%s_VERIFY_FAIL] %d/%d failed: %s" % [name, failed.size(), total, ", ".join(failed)])
		tree.quit(1)
