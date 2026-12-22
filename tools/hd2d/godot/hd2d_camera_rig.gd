class_name HD2DCameraRig
extends Node
## HD-2D 相机控制（通用版）：探索跟随 + 景深跟焦 + 技能"骤降平视"切镜 + 方向震屏。
## 数值来自 2dhd：探索相机（main.gd presets）和 v8.1 战斗相机（battle_stage.gd）。
## 说明见 docs/hd2d-playbook/04-camera-and-post.md。
##
## 用法：
##   var rig := HD2DCameraRig.new(); add_child(rig)
##   rig.camera = $Camera3D; rig.follow_target = $Player
##   _process 里：rig.update(delta)
##   放技能：rig.enter_cinematic(focus_world_pos)；收招：rig.exit_cinematic()
##   命中：rig.shake(0.10, 0.18, forward_dir)

@export var camera: Camera3D
@export var follow_target: Node3D

@export_group("Explore follow")
## 相机到注视点距离（米）。2dhd 室外默认 22.8（角色约占画面高 11.5%），小室内 13.2，近景 8.6
@export var follow_dist: float = 22.8
## 俯角（度）。近镜头 9~12°，拉远后 16~20°，地面才铺得开
@export var follow_pitch_deg: float = 19.0
## 水平偏转（度），0 = 正对，负值 = 相机偏左
@export var follow_yaw_deg: float = 0.0
## 注视点在角色脚底之上的高度（米）
@export var look_height: float = 1.1
## 长焦小 FOV 压缩透视，让场景像微缩模型
@export var follow_fov: float = 26.0
@export var follow_lerp: float = 4.0

@export_group("Depth of field")
@export var dof_enabled: bool = true
@export var dof_amount: float = 0.09
@export var dof_near_margin: float = 9.0
@export var dof_near_transition: float = 6.0
@export var dof_far_margin: float = 11.0
@export var dof_far_transition: float = 16.0

@export_group("Cinematic skill cut")
## 技能切镜：俯角压到 8.4~10°、相机高度锁在 2.25~2.65 m、景深更浅
@export var cine_pitch_deg: float = 9.4
@export var cine_dist: float = 9.5
@export var cine_fov: float = 31.5
@export var cine_target_y: float = 1.08
@export var cine_cam_y_range := Vector2(2.25, 2.65)
@export var cine_dof_amount: float = 0.22
@export var cine_drop_sec: float = 0.35
@export var cine_lift_sec: float = 0.45

var _pos := Vector3.ZERO
var _target := Vector3.ZERO
var _fov := 26.0
var _blend := 0.0
var _cine_active := false
var _cine_focus := Vector3.ZERO
var _cine_side_x := 0.0
var _transition := 0.35
var _shake_t := 0.0
var _shake_dur := 0.25
var _shake_amp := 0.0
var _shake_dir := Vector3.ZERO
var _elapsed := 0.0
var _snapped := false


func follow_pose() -> Dictionary:
	var foot := follow_target.global_position if follow_target != null else Vector3.ZERO
	var look := foot + Vector3(0.0, look_height, 0.0)
	var p := deg_to_rad(follow_pitch_deg)
	var y := deg_to_rad(follow_yaw_deg)
	var dir := Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p))
	return {"pos": look + dir * follow_dist, "target": look, "fov": follow_fov}


func cinematic_pose() -> Dictionary:
	var p := deg_to_rad(cine_pitch_deg)
	var raw_y := _cine_focus.y + sin(p) * cine_dist
	var pos := Vector3(_cine_focus.x + _cine_side_x, clampf(raw_y, cine_cam_y_range.x, cine_cam_y_range.y),
		_cine_focus.z + cos(p) * cine_dist)
	return {"pos": pos, "target": _cine_focus, "fov": cine_fov}


## 技能切镜：focus 通常取 施法者 与 目标 连线的中点偏目标（2dhd 用 lerp 0.56）
func enter_cinematic(focus: Vector3, side_x: float = 0.0, immediate: bool = false) -> void:
	_cine_active = true
	_cine_focus = Vector3(focus.x, cine_target_y, focus.z)
	_cine_side_x = side_x
	_transition = cine_drop_sec
	if immediate:
		_blend = 1.0


func exit_cinematic(immediate: bool = false) -> void:
	_cine_active = false
	_transition = cine_lift_sec
	if immediate:
		_blend = 0.0


func is_cinematic() -> bool:
	return _cine_active or _blend > 0.02


## 方向震屏：dir 给出手方向会有一下"顶"的感觉，再叠衰减振动
func shake(amp: float = 0.14, duration: float = 0.30, dir: Vector3 = Vector3.ZERO) -> void:
	_shake_amp = maxf(_shake_amp, amp)
	_shake_dur = maxf(duration, 0.08)
	_shake_t = _shake_dur
	_shake_dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO


func update(delta: float) -> void:
	if camera == null:
		return
	_elapsed += delta
	var goal := 1.0 if _cine_active else 0.0
	_blend = move_toward(_blend, goal, delta / maxf(_transition, 0.05))
	var e := _blend * _blend * (3.0 - 2.0 * _blend)  # smoothstep
	var a := follow_pose()
	var b := cinematic_pose()
	var want_pos: Vector3 = (a["pos"] as Vector3).lerp(b["pos"], e)
	var want_target: Vector3 = (a["target"] as Vector3).lerp(b["target"], e)
	var want_fov := lerpf(a["fov"], b["fov"], e)
	if not _snapped:
		_pos = want_pos
		_target = want_target
		_fov = want_fov
		_snapped = true
	var k := clampf(delta * (14.0 if _blend > 0.001 else follow_lerp), 0.0, 1.0)
	_pos = _pos.lerp(want_pos, k)
	_target = _target.lerp(want_target, k)
	_fov = lerpf(_fov, want_fov, k)

	var off := Vector3.ZERO
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
		var decay := _shake_t / _shake_dur
		var f := _elapsed * 78.0
		var punch := _shake_dir * sin(decay * PI) * _shake_amp * 0.75
		var vib := Vector3(sin(f) * 0.90, cos(f * 1.47) * 0.68, sin(f * 0.83) * 0.25) * _shake_amp * decay * decay
		off = punch + vib
	camera.position = _pos + off
	camera.fov = _fov
	camera.look_at(_target + off * 0.28, Vector3.UP)
	_apply_dof(e)


func _apply_dof(e: float) -> void:
	var attrs := camera.attributes as CameraAttributesPractical
	if attrs == null:
		attrs = CameraAttributesPractical.new()
		camera.attributes = attrs
	attrs.dof_blur_far_enabled = dof_enabled
	attrs.dof_blur_near_enabled = dof_enabled
	var focus := _pos.distance_to(_target)  # 焦点永远对准角色（注视点）
	attrs.dof_blur_far_distance = focus + lerpf(dof_far_margin, 2.65, e)
	attrs.dof_blur_far_transition = lerpf(dof_far_transition, 4.4, e)
	attrs.dof_blur_near_distance = maxf(0.5, focus - lerpf(dof_near_margin, 2.45, e))
	attrs.dof_blur_near_transition = lerpf(dof_near_transition, 2.5, e)
	attrs.dof_blur_amount = lerpf(dof_amount, cine_dof_amount, e)
