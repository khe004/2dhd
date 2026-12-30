class_name BattleStage
extends Node3D

# 同源翠湖演武坪 (Cuīhú Martial Courtyard) — 15x11 bluestone arena at Y=0.72
# Shares the exact live WaterSystem (Y=0 planar reflection), AtmosphereSystem (4 seasons/weather/wind/dusk),
# CuihuWater, PondBed, and DistantInkMountains with Explore mode!
#
# 多棋盘（任务 #30）：本类既是默认的翠湖棋盘，也是其他棋盘的基类。网格换算、镜头、景深、震屏全部共用；
# 子类只覆盖 get_stage_id() / uses_shared_water() / get_shelter_box() / _build_scenery()。
# 遭遇表用 `stage` 字段选棋盘，由 BattleManager 切换。

const COLS: int = 15
const ROWS: int = 11
const CELL_SIZE: float = 1.10
const GRID_Y: float = 0.72
const GRID_CENTER_Z: float = 0.20
## 各棋盘的布景坐标都按 12x7 的盘面写；搭好以后 _fit_scenery_to_board() 统一推到现在的盘面外面。
## 以后改盘面大小只改 COLS / ROWS，再重调默认机位
const LAYOUT_COLS: int = 12
const LAYOUT_ROWS: int = 7
## 已经按现在盘面摆好的节点打上这个标记，外推时整棵跳过
const NO_FIT_META := "board_space"

# Camera rig parameters (closer 3/4 Wandering-Sword tactical angle with the full 15x11 board in frame & TurnOrderBar clearance)
const CAM_BASE_TARGET := Vector3(0.0, 0.72, 0.45)
const CAM_PAN_MIN := Vector2(-6.0, -4.8)
const CAM_PAN_MAX := Vector2(6.0, 4.8)
const CAM_PAN_SPEED := 7.2
## 玩家自己调的俯仰（看板 #131）：在缩放档位的角度上加减，合起来不出这个范围。
## 再低，前排的人会叠住后排；再高，竖着的小人会压扁
const CAM_PITCH_MIN := 23.0
const CAM_PITCH_MAX := 58.0

# Piecewise zoom anchors: zt=0.0 close-up, zt=0.50 default tactical framing, zt=1.0 full-arena overview
const CAM_DIST_CLOSE := 10.6
const CAM_DIST_DEFAULT := 21.25
const CAM_DIST_WIDE := 27.0
const CAM_PITCH_CLOSE := 29.0
const CAM_PITCH_DEFAULT := 32.5
const CAM_PITCH_WIDE := 42.0
const CAM_FOV_CLOSE := 25.0
const CAM_FOV_DEFAULT := 31.5
const CAM_FOV_WIDE := 32.0
const CAM_TARGET_OFF_CLOSE := Vector3(0.0, 0.0, -0.25)
const CAM_TARGET_OFF_WIDE := Vector3(0.0, 0.0, -0.05)
const CAM_SIDE_X_DEFAULT := 0.0
const CAM_SIDE_X_FOCUS := -0.20

# Tactical tilt-shift DoF anchors (sharp across the 15x11 combat board, soft bokeh on rear teahouse/bamboo)
const TAC_DOF_FAR_CLOSE := 3.2
const TAC_DOF_FAR_DEFAULT := 5.8
const TAC_DOF_FAR_WIDE := 11.5
const TAC_DOF_FAR_TR_CLOSE := 3.8
const TAC_DOF_FAR_TR_DEFAULT := 5.0
const TAC_DOF_FAR_TR_WIDE := 8.5
const TAC_DOF_NEAR_CLOSE := 3.0
const TAC_DOF_NEAR_DEFAULT := 5.4
const TAC_DOF_NEAR_WIDE := 7.5
const TAC_DOF_AMT_CLOSE := 0.18
const TAC_DOF_AMT_DEFAULT := 0.15
const TAC_DOF_AMT_WIDE := 0.08

const TEAHOUSE_POS := Vector3(2.80, 0.72, -6.85) # 12x7 布局坐标

var stage_active: bool = false
var battle_world_mats: Array[ShaderMaterial] = []
## 不积雪的台面（有人清扫 / 踩实的路面）。世界材质的雪在平地上是全有全无的，盖满后冬天看不清格子；
## 这些材质不放进 battle_world_mats，由 _sync_swept_mats() 跟着其他石材换季、变湿，只是不落雪
var swept_mats: Array[ShaderMaterial] = []
var lantern_pivots: Array[Node3D] = []
var lantern_lights: Array[OmniLight3D] = []
var interior_light: OmniLight3D = null
var dusk_front_fill_light: OmniLight3D = null
var boat_node: Node3D = null
var lotus_root: Node3D = null
var lotus_pads_group: Node3D = null
var lotus_flowers_group: Node3D = null
var lotus_buds_group: Node3D = null

# Dynamic tactical camera state
var cam_pan: Vector2 = Vector2.ZERO
var cam_tilt: float = 0.0 # 玩家把镜头抬高（正）或压低（负）了几度
var cam_zoom_t: float = 0.50 # 0.0 = tight close-up, 0.50 = default 15x11 tactical view showing teahouse eaves + Cuihu lake, 1.0 = wide overview
var _cam_cur_pos: Vector3 = Vector3(0.0, 12.14, 18.37)
var _cam_cur_target: Vector3 = CAM_BASE_TARGET
var _cam_cur_fov: float = CAM_FOV_DEFAULT
var _focus_override_active: bool = false
var _focus_target_world: Vector3 = CAM_BASE_TARGET
var _focus_zoom_delta: float = 0.0
var _focus_fov_delta: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.28
var _shake_amp: float = 0.0
var _shake_dir: Vector3 = Vector3.ZERO
var _cam_elapsed: float = 0.0

# v8.1 Cinematic Eye-Level Camera Rig (Wandering Sword style ~8°-11° low pitch + shallow DOF)
var _cinematic_target_active: bool = false
var _cinematic_blend: float = 0.0
var _cinematic_transition_dur: float = 0.35
var _cinematic_focus_world: Vector3 = Vector3(0.5, 1.12, 0.20)
var _cinematic_pitch_deg: float = 8.8
var _cinematic_dist: float = 9.6
var _cinematic_fov: float = 31.5
var _cinematic_side_x: float = 0.0
var _cinematic_dof_amount: float = 0.22
var _current_pitch_deg: float = CAM_PITCH_DEFAULT


static func grid_to_world(cell: Vector2i) -> Vector3:
	var wx := (float(cell.x) - float(COLS - 1) * 0.5) * CELL_SIZE
	var wz := (float(cell.y) - float(ROWS - 1) * 0.5) * CELL_SIZE + GRID_CENTER_Z
	return Vector3(wx, GRID_Y, wz)


static func world_to_grid(world_pos: Vector3) -> Vector2i:
	var fx := world_pos.x / CELL_SIZE + float(COLS - 1) * 0.5
	var fz := (world_pos.z - GRID_CENTER_Z) / CELL_SIZE + float(ROWS - 1) * 0.5
	return Vector2i(int(round(fx)), int(round(fz)))


static func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS


func get_stage_id() -> String:
	return "cuihu"


## 是否需要翠湖共用的水面、池底、远山（山顶棋盘不需要）
func uses_shared_water() -> bool:
	return true


## 常驻底格是否只画细线（野外地面用，别把草和土盖住）
func uses_line_grid() -> bool:
	return false


## 不落雪、不淋雨的屋内范围
func get_shelter_box() -> AABB:
	return AABB(Vector3(0.45, -10.0, -8.85) + fit_offset(TEAHOUSE_POS), Vector3(4.70, 13.40, 3.60))


## 12x7 布局里的一点在现在盘面里该去的位置：盘内按比例铺开，盘外整体外推，高度不变
static func fit_point(p: Vector3) -> Vector3:
	return Vector3(_fit_axis(p.x, LAYOUT_COLS, COLS), p.y, _fit_axis(p.z - GRID_CENTER_Z, LAYOUT_ROWS, ROWS) + GRID_CENTER_Z)


static func fit_offset(p: Vector3) -> Vector3:
	return fit_point(p) - p


static func _fit_axis(v: float, from_cells: int, to_cells: int) -> float:
	var half_from := float(from_cells) * CELL_SIZE * 0.5
	var half_to := float(to_cells) * CELL_SIZE * 0.5
	if absf(v) <= half_from:
		return v * half_to / half_from
	return v + signf(v) * (half_to - half_from)


## 分组节点往里走；没有旋转的大块（台面、路基、栏板）两端跟着伸长，其余只挪位置、不缩放，像素密度不变
func _fit_scenery_to_board(group: Node3D) -> void:
	for c in group.get_children():
		var n := c as Node3D
		if n == null or n.has_meta(NO_FIT_META):
			continue
		if n.get_class() == "Node3D" and n.position == Vector3.ZERO and n.scene_file_path == "":
			_fit_scenery_to_board(n)
			continue
		var bm := (n as MeshInstance3D).mesh as BoxMesh if n is MeshInstance3D else null
		if bm != null and n.rotation == Vector3.ZERO:
			var half := Vector3(bm.size.x if bm.size.x > 1.0 else 0.0, 0.0, bm.size.z if bm.size.z > 1.0 else 0.0) * 0.5
			var lo := fit_point(n.position - half)
			var hi := fit_point(n.position + half)
			bm.size += (hi - lo) - half * 2.0
			n.position = (lo + hi) * 0.5
		else:
			n.position = fit_point(n.position)


func build() -> Dictionary:
	visible = false
	_build_scenery()
	_fit_scenery_to_board(self)

	# Subtle warm-moonlit front fill light active only in dusk/winter-dusk so wooden dummies show rich wood grain instead of dark silhouettes!
	dusk_front_fill_light = OmniLight3D.new()
	dusk_front_fill_light.name = "BattleDuskFrontFill"
	dusk_front_fill_light.position = Vector3(1.2, 3.8, 6.4)
	dusk_front_fill_light.light_color = Color(0.94, 0.86, 0.76)
	dusk_front_fill_light.light_energy = 0.0
	dusk_front_fill_light.omni_range = 18.5
	dusk_front_fill_light.omni_attenuation = 1.15
	dusk_front_fill_light.shadow_enabled = false
	add_child(dusk_front_fill_light)

	# Keep all lights muted while hidden in Explore mode
	set_stage_active(false)

	var shelter := get_shelter_box()
	return {
		"world_materials": battle_world_mats,
		"lantern_pivots": lantern_pivots,
		"lantern_lights": lantern_lights,
		"interior_light": interior_light,
		"boat_node": boat_node,
		"lotus_root": lotus_root,
		"lotus_pads_group": lotus_pads_group,
		"lotus_flowers_group": lotus_flowers_group,
		"lotus_buds_group": lotus_buds_group,
		"shelter_min": shelter.position,
		"shelter_max": shelter.end,
	}


func _build_scenery() -> void:
	# Dedicated world_season_pbr materials for BattleStage open-air courtyard & rear grass bank
	# Deep antique bluestone tint lets misty-blue / amber-gold / crimson tactical tiles pop cleanly!
	var mat_arena_stone := _make_world_season_mat("cobble", 3, TextureLoader.pixel_uv_scale_for("cobble"), Color(0.58, 0.64, 0.65), 0.90, 0.52)
	var mat_curb_stone := _make_world_season_mat("cliff", 3, TextureLoader.pixel_uv_scale_for("cliff"), Color(0.52, 0.57, 0.58), 0.90, 0.72)
	var mat_rear_grass := _make_world_season_mat("grass", 1, TextureLoader.pixel_uv_scale_for("grass"), Color(0.95, 0.98, 0.92), 0.92, 0.80)
	var mat_under_stone := _make_world_season_mat("cliff", 8, TextureLoader.pixel_uv_scale_for("cliff"), Color(0.32, 0.42, 0.36), 0.94, 0.80)
	battle_world_mats = [mat_curb_stone, mat_rear_grass, mat_under_stone]
	swept_mats = [mat_arena_stone] # 演武坪每天有人扫雪，冬天才看得清格子

	_build_courtyard_terrace(mat_arena_stone, mat_curb_stone, mat_rear_grass, mat_under_stone)
	_build_scenic_backdrop()
	_build_waterfront_details()


func set_stage_active(active: bool) -> void:
	stage_active = active
	visible = active
	for l in lantern_lights:
		if l != null:
			l.visible = active
	if interior_light != null:
		interior_light.visible = active
	if dusk_front_fill_light != null:
		dusk_front_fill_light.visible = active


func sync_dusk_fill(is_dusk: bool, is_winter: bool) -> void:
	_sync_swept_mats()
	if dusk_front_fill_light == null:
		return
	if is_dusk:
		dusk_front_fill_light.light_color = Color(0.86, 0.88, 0.98) if is_winter else Color(0.98, 0.84, 0.66)
		dusk_front_fill_light.light_energy = 2.35 if is_winter else 1.85
	else:
		dusk_front_fill_light.light_energy = 0.0


func _sync_swept_mats() -> void:
	if swept_mats.is_empty() or battle_world_mats.is_empty():
		return
	var ref := battle_world_mats[0]
	for m in swept_mats:
		for key in ["season_weights", "wetness", "shelter_min", "shelter_max"]:
			m.set_shader_parameter(key, ref.get_shader_parameter(key))
		m.set_shader_parameter("snow_amount", 0.0)


func reset_camera() -> void:
	recenter_camera()
	_focus_override_active = false
	_focus_zoom_delta = 0.0
	_focus_fov_delta = 0.0
	_cinematic_target_active = false
	_cinematic_blend = 0.0
	_shake_timer = 0.0
	_shake_amp = 0.0
	_shake_dir = Vector3.ZERO
	var desired := _compute_tactical_camera()
	_cam_cur_pos = desired["pos"]
	_cam_cur_target = desired["target"]
	_cam_cur_fov = desired["fov"]
	_current_pitch_deg = _measure_pitch_deg(_cam_cur_pos, _cam_cur_target)


## 回到开战时的机位，镜头自己滑过去
func recenter_camera() -> void:
	cam_pan = Vector2.ZERO
	cam_zoom_t = 0.50
	cam_tilt = 0.0


## 镜头上下转 deg 度，正的是抬高往下看
func tilt_camera(deg: float) -> void:
	if is_cinematic_active():
		return
	var base := _zoom_lerp(CAM_PITCH_CLOSE, CAM_PITCH_DEFAULT, CAM_PITCH_WIDE, cam_zoom_t)
	cam_tilt = clampf(cam_tilt + deg, CAM_PITCH_MIN - base, CAM_PITCH_MAX - base)


## 镜头还在往目标机位滑
func is_camera_moving() -> bool:
	return not _cam_cur_pos.is_equal_approx(_compute_tactical_camera()["pos"])


func pan_camera(dir_xz: Vector2, delta: float) -> void:
	if _cinematic_target_active or _cinematic_blend > 0.05:
		return
	cam_pan.x = clampf(cam_pan.x + dir_xz.x * CAM_PAN_SPEED * delta, CAM_PAN_MIN.x, CAM_PAN_MAX.x)
	cam_pan.y = clampf(cam_pan.y + dir_xz.y * CAM_PAN_SPEED * delta, CAM_PAN_MIN.y, CAM_PAN_MAX.y)


func zoom_camera(step: float) -> void:
	if is_cinematic_active():
		return
	cam_zoom_t = clampf(cam_zoom_t + step, 0.0, 1.0)
	tilt_camera(0.0) # 换了档位，俯角重新夹一遍


func set_focus_closeup(active: bool, world_target: Vector3 = CAM_BASE_TARGET, zoom_delta: float = -0.26, fov_delta: float = -3.8) -> void:
	_focus_override_active = active
	_focus_target_world = Vector3(world_target.x, GRID_Y + 0.38, world_target.z)
	_focus_zoom_delta = zoom_delta if active else 0.0
	_focus_fov_delta = fov_delta if active else 0.0


func enter_cinematic_camera(
	world_focus: Vector3,
	pitch_deg: float = 8.8,
	dist: float = 9.5,
	fov: float = 31.5,
	drop_duration: float = 0.35,
	side_x: float = 0.0,
	target_y: float = 1.08,
	dof_amount: float = 0.22,
	immediate: bool = false
) -> void:
	_cinematic_target_active = true
	_cinematic_pitch_deg = clampf(pitch_deg, 7.5, 11.5)
	_cinematic_dist = clampf(dist, 7.8, 12.0)
	_cinematic_fov = clampf(fov, 26.0, 36.0)
	_cinematic_side_x = side_x
	_cinematic_dof_amount = clampf(dof_amount, 0.14, 0.30)
	_cinematic_focus_world = _clamp_cinematic_focus(world_focus, target_y)
	_cinematic_transition_dur = maxf(0.08, drop_duration)
	if immediate:
		_cinematic_blend = 1.0


## 切镜焦点离盘边至少留 2.4 m（左右）/ 1.8 m（前后），免得半个画面都是盘外
static func _clamp_cinematic_focus(p: Vector3, y: float) -> Vector3:
	var lim_x := float(COLS) * CELL_SIZE * 0.5 - 2.4
	var lim_z := float(ROWS) * CELL_SIZE * 0.5 - 1.8
	return Vector3(clampf(p.x, -lim_x, lim_x), y, clampf(p.z, GRID_CENTER_Z - lim_z, GRID_CENTER_Z + lim_z))


func update_cinematic_focus(world_focus: Vector3, pitch_deg: float = -1.0, dist: float = -1.0, fov: float = -1.0, target_y: float = -1.0) -> void:
	if not _cinematic_target_active:
		return
	var use_y := target_y if target_y > 0.0 else _cinematic_focus_world.y
	_cinematic_focus_world = _clamp_cinematic_focus(world_focus, use_y)
	if pitch_deg > 0.0:
		_cinematic_pitch_deg = clampf(pitch_deg, 7.5, 11.5)
	if dist > 0.0:
		_cinematic_dist = clampf(dist, 7.8, 12.0)
	if fov > 0.0:
		_cinematic_fov = clampf(fov, 26.0, 36.0)


func exit_cinematic_camera(lift_duration: float = 0.45, immediate: bool = false) -> void:
	_cinematic_target_active = false
	_cinematic_transition_dur = maxf(0.08, lift_duration)
	if immediate:
		_cinematic_blend = 0.0


func is_cinematic_active() -> bool:
	return _cinematic_target_active or _cinematic_blend > 0.02


func get_cinematic_blend() -> float:
	return _cinematic_blend


## 人是立着的一张图，镜头抬高就会被压扁。比平常高出多少，就把人往上补多少，画面上高矮不变；比平常低不用补。
## 站在 at 的人补多少：远处的人看过去角度平些，补得少
func figure_stretch(at: Vector3) -> float:
	var raised := deg_to_rad(maxf(0.0, _current_pitch_deg - CAM_PITCH_DEFAULT))
	var to_cam := _cam_cur_pos - at
	var look := atan2(to_cam.y, Vector2(to_cam.x, to_cam.z).length())
	return maxf(1.0, cos(look - raised) / maxf(cos(look), 0.2))


## 布景里也有立着的人（武当观礼的众人），由各个场地自己补
func stretch_figures() -> void:
	pass


func get_current_pitch_deg() -> float:
	return _current_pitch_deg


func get_camera_y() -> float:
	return _cam_cur_pos.y


func get_camera_distance() -> float:
	return _cam_cur_pos.distance_to(_cam_cur_target)


func get_current_fov() -> float:
	return _cam_cur_fov


func get_tactical_camera_pose_at(zt_override: float) -> Dictionary:
	return _compute_tactical_camera_at(zt_override, false)


func trigger_camera_shake(amp: float = 0.14, duration: float = 0.30, dir_hint: Vector3 = Vector3.ZERO) -> void:
	_shake_amp = maxf(_shake_amp, amp)
	_shake_duration = maxf(duration, 0.08)
	_shake_timer = _shake_duration
	if dir_hint.length_squared() > 0.0001:
		_shake_dir = dir_hint.normalized()
	else:
		_shake_dir = Vector3.ZERO


func apply_camera(cam: Camera3D, water_system: WaterSystem, delta: float, immediate: bool = false, dof_enabled: bool = true) -> void:
	if cam == null:
		return
	_cam_elapsed += delta

	# Advance explicit cinematic eye-level blend with exact controllable timing (0.35s drop / 0.45s lift)
	var target_blend := 1.0 if _cinematic_target_active else 0.0
	if immediate:
		_cinematic_blend = target_blend
	elif absf(_cinematic_blend - target_blend) > 0.0001:
		var step := delta / maxf(_cinematic_transition_dur, 0.05)
		_cinematic_blend = move_toward(_cinematic_blend, target_blend, step)

	var eased := _ease_cinematic(_cinematic_blend)
	var tac := _compute_tactical_camera()
	var cin := _compute_cinematic_camera()

	var desired_pos: Vector3 = (tac["pos"] as Vector3).lerp(cin["pos"] as Vector3, eased)
	var desired_target: Vector3 = (tac["target"] as Vector3).lerp(cin["target"] as Vector3, eased)
	var desired_fov: float = lerpf(float(tac["fov"]), float(cin["fov"]), eased)

	var follow_t := 1.0 if immediate else clampf(delta * (14.0 if _cinematic_blend > 0.001 else 6.8), 0.0, 1.0)
	_cam_cur_pos = _cam_cur_pos.lerp(desired_pos, follow_t)
	_cam_cur_target = _cam_cur_target.lerp(desired_target, follow_t)
	_cam_cur_fov = lerpf(_cam_cur_fov, desired_fov, follow_t)
	_current_pitch_deg = _measure_pitch_deg(_cam_cur_pos, _cam_cur_target)

	var shake_off := Vector3.ZERO
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay := _shake_timer / maxf(_shake_duration, 0.001)
		var freq := _cam_elapsed * 78.0
		var punch := _shake_dir * (sin(decay * PI) * _shake_amp * 0.75) if _shake_dir.length_squared() > 0.001 else Vector3.ZERO
		var vib := Vector3(sin(freq) * 0.90, cos(freq * 1.47) * 0.68, sin(freq * 0.83) * 0.25) * (_shake_amp * decay * decay)
		shake_off = punch + vib
		if _shake_timer <= 0.001:
			_shake_amp = 0.0
			_shake_dir = Vector3.ZERO

	cam.position = _cam_cur_pos + shake_off
	cam.fov = _cam_cur_fov
	cam.look_at(_cam_cur_target + shake_off * 0.28, Vector3.UP)

	var attrs := cam.attributes as CameraAttributesPractical
	if attrs != null:
		var dist := _cam_cur_pos.distance_to(_cam_cur_target)
		attrs.dof_blur_far_enabled = dof_enabled
		attrs.dof_blur_near_enabled = dof_enabled
		var zt := clampf(cam_zoom_t + _focus_zoom_delta, 0.0, 1.0)
		var tac_far := dist + (_zoom_lerp(TAC_DOF_FAR_CLOSE, TAC_DOF_FAR_DEFAULT, TAC_DOF_FAR_WIDE, zt) if not _focus_override_active else 3.8)
		var tac_far_tr := _zoom_lerp(TAC_DOF_FAR_TR_CLOSE, TAC_DOF_FAR_TR_DEFAULT, TAC_DOF_FAR_TR_WIDE, zt) if not _focus_override_active else 4.6
		var tac_near := maxf(3.0, dist - (_zoom_lerp(TAC_DOF_NEAR_CLOSE, TAC_DOF_NEAR_DEFAULT, TAC_DOF_NEAR_WIDE, zt) if not _focus_override_active else 3.4))
		var tac_near_tr := 2.8 if _focus_override_active else 3.0
		var tac_amt := _zoom_lerp(TAC_DOF_AMT_CLOSE, TAC_DOF_AMT_DEFAULT, TAC_DOF_AMT_WIDE, zt)
		if _focus_override_active:
			tac_amt = maxf(tac_amt, 0.17)

		# Strong HD-2D optical shallow DOF during eye-level skill cut-ins (foreground stone & distant teahouse softly bokeh!)
		var cin_far := dist + 2.65
		var cin_far_tr := 4.4
		var cin_near := maxf(2.0, dist - 2.45)
		var cin_near_tr := 2.5
		var cin_amt := _cinematic_dof_amount

		attrs.dof_blur_far_distance = lerpf(tac_far, cin_far, eased)
		attrs.dof_blur_far_transition = lerpf(tac_far_tr, cin_far_tr, eased)
		attrs.dof_blur_near_distance = lerpf(tac_near, cin_near, eased)
		attrs.dof_blur_near_transition = lerpf(tac_near_tr, cin_near_tr, eased)
		attrs.dof_blur_amount = lerpf(tac_amt, cin_amt, eased)

	if water_system != null:
		water_system.sync_camera(cam)


func _compute_tactical_camera() -> Dictionary:
	var zt := clampf(cam_zoom_t + _focus_zoom_delta, 0.0, 1.0)
	return _compute_tactical_camera_at(zt, _focus_override_active, cam_tilt)


func _compute_tactical_camera_at(zt_in: float, use_focus: bool, tilt: float = 0.0) -> Dictionary:
	var zt := clampf(zt_in, 0.0, 1.0)
	var dist := _zoom_lerp(CAM_DIST_CLOSE, CAM_DIST_DEFAULT, CAM_DIST_WIDE, zt)
	var pitch_deg := _zoom_lerp(CAM_PITCH_CLOSE, CAM_PITCH_DEFAULT, CAM_PITCH_WIDE, zt)
	var pitch_rad := deg_to_rad(clampf(pitch_deg + tilt, CAM_PITCH_MIN, CAM_PITCH_MAX))

	var target_off := _zoom_lerp_vec3(CAM_TARGET_OFF_CLOSE, Vector3.ZERO, CAM_TARGET_OFF_WIDE, zt)
	var base_t := CAM_BASE_TARGET + target_off + Vector3(cam_pan.x, 0.0, cam_pan.y)
	var look_t := _focus_target_world if use_focus else base_t
	var side_x := CAM_SIDE_X_FOCUS if use_focus else CAM_SIDE_X_DEFAULT
	var pos := look_t + Vector3(side_x, sin(pitch_rad) * dist, cos(pitch_rad) * dist)
	var fov := clampf(_zoom_lerp(CAM_FOV_CLOSE, CAM_FOV_DEFAULT, CAM_FOV_WIDE, zt) + (_focus_fov_delta if use_focus else 0.0), 20.0, 36.0)
	return {"pos": pos, "target": look_t, "fov": fov}


static func _zoom_lerp(close_v: float, default_v: float, wide_v: float, zt: float) -> float:
	if zt <= 0.5:
		return lerpf(close_v, default_v, zt * 2.0)
	return lerpf(default_v, wide_v, (zt - 0.5) * 2.0)


static func _zoom_lerp_vec3(close_v: Vector3, default_v: Vector3, wide_v: Vector3, zt: float) -> Vector3:
	if zt <= 0.5:
		return close_v.lerp(default_v, zt * 2.0)
	return default_v.lerp(wide_v, (zt - 0.5) * 2.0)


func _compute_cinematic_camera() -> Dictionary:
	var pitch_rad := deg_to_rad(_cinematic_pitch_deg)
	var look_t := _cinematic_focus_world
	# Clamp final camera Y comfortably inside [2.25, 2.65]m for authentic Wandering-Sword eye-level framing
	var raw_y := look_t.y + sin(pitch_rad) * _cinematic_dist
	var clamped_y := clampf(raw_y, 2.25, 2.65)
	var horiz_d := cos(pitch_rad) * _cinematic_dist
	var pos := Vector3(look_t.x + _cinematic_side_x, clamped_y, look_t.z + horiz_d)
	return {"pos": pos, "target": look_t, "fov": _cinematic_fov}


static func _ease_cinematic(u: float) -> float:
	var x := clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func _measure_pitch_deg(pos: Vector3, target: Vector3) -> float:
	var diff := pos - target
	var horiz := Vector2(diff.x, diff.z).length()
	return rad_to_deg(atan2(diff.y, maxf(horiz, 0.001)))


func _make_world_season_mat(prefix: String, role: int, uv_scale: Vector3, tint: Color, rgh: float, nrm_scale: float = 0.82) -> ShaderMaterial:
	var shader := load("res://shaders/world_season_pbr.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.resource_name = "battle_" + prefix
	sm.set_shader_parameter("surface_role", role)
	sm.set_shader_parameter("albedo_color", tint)
	sm.set_shader_parameter("use_triplanar", 1.0)
	sm.set_shader_parameter("uv1_scale", uv_scale)
	sm.set_shader_parameter("roughness_val", rgh)
	sm.set_shader_parameter("metallic_val", 0.0)
	var shelter := get_shelter_box()
	sm.set_shader_parameter("shelter_min", shelter.position)
	sm.set_shader_parameter("shelter_max", shelter.end)

	var alb := TextureLoader.load_tex(prefix + "_albedo.png")
	if alb != null:
		sm.set_shader_parameter("albedo_tex", alb)
		sm.set_shader_parameter("has_albedo_tex", 1.0)
	else:
		sm.set_shader_parameter("has_albedo_tex", 0.0)

	var nrm := TextureLoader.load_tex(prefix + "_normal.png")
	if nrm != null:
		sm.set_shader_parameter("normal_tex", nrm)
		sm.set_shader_parameter("has_normal_tex", 1.0)
		sm.set_shader_parameter("normal_scale", nrm_scale)
	else:
		sm.set_shader_parameter("has_normal_tex", 0.0)

	var rtex := TextureLoader.load_tex(prefix + "_roughness.png")
	if rtex != null:
		sm.set_shader_parameter("roughness_tex", rtex)
		sm.set_shader_parameter("has_roughness_tex", 1.0)
		sm.set_shader_parameter("roughness_channel_mask", Vector4(1.0, 0.0, 0.0, 0.0))
	else:
		sm.set_shader_parameter("has_roughness_tex", 0.0)

	return sm


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, layer_mask: int, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "Box", cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = layer_mask
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_courtyard_terrace(mat_stone: ShaderMaterial, mat_curb: ShaderMaterial, mat_grass: ShaderMaterial, mat_under: ShaderMaterial) -> void:
	var terrace := Node3D.new()
	terrace.name = "BattleCourtyardTerrace"
	add_child(terrace)

	# 以下坐标是 12x7 布局坐标，见 _fit_scenery_to_board()
	# 1. Main Bluestone Arena Platform (top at Y=0.72, covers X in [-7.1, +7.1], Z in [-4.05, +4.45])
	# Above-water stone slab (Y in [0.16, 0.72]) -> Layer 1 (reflects in Cuihu Lake!)
	_add_box(terrace, Vector3(0.0, 0.44, 0.20), Vector3(14.20, 0.56, 8.50), mat_stone, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "ArenaBluestoneDeck")
	# Damp mossy waterline stone collar (Y in [0.02, 0.16]) -> Layer 1
	_add_box(terrace, Vector3(0.0, 0.09, 0.20), Vector3(14.32, 0.14, 8.62), mat_under, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "ArenaWaterlineCollar")
	# Submerged foundation plinth (Y in [-1.35, 0.02]) -> Layer 2 (main camera only -> zero reflection occlusion!)
	_add_box(terrace, Vector3(0.0, -0.665, 0.20), Vector3(14.60, 1.37, 8.90), mat_under, WaterSystem.LAYER_MAIN_ONLY, Vector3.ZERO, "ArenaUnderwaterBase", false)

	# 2. Carved low stone perimeter curb framing the martial arena (keeps south-east lakeside view airy)
	_add_box(terrace, Vector3(0.0, 0.745, -3.92), Vector3(14.20, 0.08, 0.24), mat_curb, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "CurbNorth")
	_add_box(terrace, Vector3(-6.98, 0.745, 0.20), Vector3(0.24, 0.08, 8.50), mat_curb, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "CurbWest")
	_add_box(terrace, Vector3(6.98, 0.745, -1.20), Vector3(0.24, 0.08, 5.70), mat_curb, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "CurbEast")
	_add_box(terrace, Vector3(-2.40, 0.745, 4.32), Vector3(9.40, 0.08, 0.24), mat_curb, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "CurbSouthLeft")
	# Waterside descending stone steps at south-right corner leading down toward Cuihu water!
	_add_box(terrace, Vector3(4.80, 0.56, 4.58), Vector3(3.60, 0.22, 0.55), mat_curb, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "LakeStep_0")
	_add_box(terrace, Vector3(4.80, 0.34, 5.02), Vector3(3.60, 0.22, 0.55), mat_curb, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "LakeStep_1")
	_add_box(terrace, Vector3(4.80, 0.14, 5.44), Vector3(3.60, 0.20, 0.55), mat_under, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "LakeStep_2")

	# 3. Rear Scenic Grassy Bank supporting Teahouse, Willows & Bamboo Grove (Z in [-12.6, -4.05])
	_add_box(terrace, Vector3(0.0, 0.44, -8.30), Vector3(26.0, 0.56, 8.50), mat_grass, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "RearScenicBank")
	_add_box(terrace, Vector3(0.0, 0.09, -8.30), Vector3(26.1, 0.14, 8.60), mat_under, WaterSystem.LAYER_ABOVE_WATER, Vector3.ZERO, "RearBankTrim")
	_add_box(terrace, Vector3(0.0, -0.665, -8.30), Vector3(26.4, 1.37, 8.90), mat_under, WaterSystem.LAYER_MAIN_ONLY, Vector3.ZERO, "RearBankUnderwater", false)


func _build_scenic_backdrop() -> void:
	var backdrop := Node3D.new()
	backdrop.name = "BattleScenicBackdrop"
	add_child(backdrop)

	# 1. Iconic Cuīhú Teahouse overlooking the martial courtyard from the north-right
	var th_res := GlbLoader.instantiate_glb(
		"teahouse.glb",
		backdrop,
		TEAHOUSE_POS,
		Vector3(0.0, -6.0, 0.0),
		Vector3.ONE,
		"BattleTeahouse"
	)
	var th_node := th_res["node"] as Node3D
	if th_node != null:
		WaterSystem.set_subtree_visual_layer(th_node, WaterSystem.LAYER_ABOVE_WATER)
		_attach_battle_teahouse_lights(th_node)

	# 2. Warm courtyard floor lanterns flanking north & south-side edges (gives rich warm dusk lighting across all 3 dummies!)
	var lantern_spots := [
		[Vector3(-4.25, 0.72, -4.18), "BattleNorthLanternL"],
		[Vector3(5.35, 0.72, -4.20), "BattleNorthLanternR"],
		[Vector3(-6.45, 0.72, 4.18), "BattleSouthLanternL"],
		[Vector3(6.35, 0.72, 3.85), "BattleSouthLanternR"],
	]
	for cfg in lantern_spots:
		var ln := GlbLoader.instantiate_kit_part(
			"waterside_dock_pier.glb",
			"PierLantern",
			backdrop,
			cfg[0],
			Vector3.ZERO,
			Vector3.ONE,
			cfg[1]
		)
		if ln != null:
			WaterSystem.set_subtree_visual_layer(ln, WaterSystem.LAYER_ABOVE_WATER)
			var lgt := OmniLight3D.new()
			lgt.name = str(cfg[1]) + "Light"
			lgt.light_color = Color(1.0, 0.64, 0.28)
			lgt.light_energy = 2.2
			lgt.omni_range = 7.4
			lgt.omni_attenuation = 1.25
			lgt.position = Vector3(0.0, 0.45, 0.0)
			ln.add_child(lgt)
			lantern_lights.append(lgt)

	# 3. Wind-swaying Weeping Willows framing west and east courtyard flanks (Layer 1!)
	var w_left := GlbLoader.instantiate_glb("willow_left.glb", backdrop, Vector3(-8.20, 0.68, -5.35), Vector3(0, 12, 0), Vector3.ONE, "BattleWillowL")["node"] as Node3D
	if w_left != null:
		WaterSystem.set_subtree_visual_layer(w_left, WaterSystem.LAYER_ABOVE_WATER)
	var w_right := GlbLoader.instantiate_glb("willow_right.glb", backdrop, Vector3(8.55, 0.68, -5.30), Vector3(0, -14, 0), Vector3.ONE, "BattleWillowR")["node"] as Node3D
	if w_right != null:
		WaterSystem.set_subtree_visual_layer(w_right, WaterSystem.LAYER_ABOVE_WATER)

	# 4. Dense Wind-swaying Bamboo Groves lining the north valley (Layer 1!)
	var bamboo_cfgs := [
		[Vector3(-10.8, 0.70, -5.2), Vector3(0, 18, 0), Vector3(1.06, 1.08, 1.06)],
		[Vector3(-9.2, 0.70, -6.6), Vector3(0, 92, 0), Vector3(1.00, 1.05, 1.00)],
		[Vector3(-7.0, 0.70, -6.2), Vector3(0, -35, 0), Vector3(0.96, 1.00, 0.96)],
		[Vector3(-5.0, 0.70, -6.8), Vector3(0, 145, 0), Vector3(1.04, 1.08, 1.04)],
		[Vector3(-3.0, 0.70, -7.8), Vector3(0, 44, 0), Vector3(1.02, 1.04, 1.02)],
		[Vector3(-1.2, 0.70, -8.4), Vector3(0, -82, 0), Vector3(0.98, 1.02, 0.98)],
		[Vector3(6.8, 0.70, -6.8), Vector3(0, 26, 0), Vector3(1.02, 1.06, 1.02)],
		[Vector3(8.6, 0.70, -6.2), Vector3(0, 128, 0), Vector3(1.05, 1.08, 1.05)],
		[Vector3(10.5, 0.70, -5.2), Vector3(0, -55, 0), Vector3(1.08, 1.10, 1.08)],
		[Vector3(-6.2, 0.70, -9.4), Vector3(0, 62, 0), Vector3(1.10, 1.12, 1.10)],
		[Vector3(0.8, 0.70, -10.8), Vector3(0, -24, 0), Vector3(1.10, 1.14, 1.10)],
		[Vector3(7.6, 0.70, -9.6), Vector3(0, 175, 0), Vector3(1.08, 1.12, 1.08)],
	]
	for idx in range(bamboo_cfgs.size()):
		var c: Array = bamboo_cfgs[idx]
		var b := GlbLoader.instantiate_glb("bamboo_cluster.glb", backdrop, c[0], c[1], c[2], "BattleBamboo_%02d" % idx)["node"] as Node3D
		if b != null:
			WaterSystem.set_subtree_visual_layer(b, WaterSystem.LAYER_ABOVE_WATER)

	# 5. Courtyard perimeter fences, props & shrubs strictly OUTSIDE the grid
	var fence_cfgs := [
		[Vector3(-6.0, 0.72, -4.32), Vector3(0, 0, 0), "BattleFence_0"],
		[Vector3(-4.5, 0.72, -4.32), Vector3(0, 0, 0), "BattleFence_1"],
		[Vector3(-1.8, 0.72, -4.32), Vector3(0, 0, 0), "BattleFence_2"],
		[Vector3(5.6, 0.72, -4.32), Vector3(0, 0, 0), "BattleFence_3"],
	]
	for fc in fence_cfgs:
		var fn := GlbLoader.instantiate_glb("prop_fence_seg.glb", backdrop, fc[0], fc[1], Vector3.ONE, fc[2])["node"] as Node3D
		if fn != null:
			WaterSystem.set_subtree_visual_layer(fn, WaterSystem.LAYER_ABOVE_WATER)

	var props_cfgs := [
		["prop_crate.glb", Vector3(-6.25, 0.72, -4.85), Vector3(0, 16, 0), Vector3(1.0, 1.0, 1.0), "BattleCrate_0"],
		["prop_crate.glb", Vector3(-6.25, 1.22, -4.85), Vector3(0, -18, 0), Vector3(0.76, 0.76, 0.76), "BattleCrate_1"],
		["prop_barrel.glb", Vector3(-5.55, 0.72, -4.78), Vector3(0, 22, 0), Vector3.ONE, "BattleBarrel_0"],
		["prop_barrel.glb", Vector3(6.25, 0.72, -4.72), Vector3(0, -12, 0), Vector3(0.95, 0.95, 0.95), "BattleBarrel_1"],
	]
	for pc in props_cfgs:
		var pn := GlbLoader.instantiate_glb(pc[0], backdrop, pc[1], pc[2], pc[3], pc[4])["node"] as Node3D
		if pn != null:
			WaterSystem.set_subtree_visual_layer(pn, WaterSystem.LAYER_ABOVE_WATER)

	# Shrubs softening terrace edges
	var shrub_names := ["Shrub_01", "Shrub_02", "Shrub_03"]
	var shrub_cfgs := [
		[Vector3(-7.6, 0.70, -4.8), Vector3(0, 20, 0), Vector3(1.15, 1.10, 1.15)],
		[Vector3(-3.2, 0.70, -4.9), Vector3(0, -35, 0), Vector3(1.05, 1.00, 1.05)],
		[Vector3(7.5, 0.70, -4.6), Vector3(0, 85, 0), Vector3(1.18, 1.12, 1.18)],
		[Vector3(9.4, 0.70, -4.75), Vector3(0, 140, 0), Vector3(1.22, 1.15, 1.22)],
	]
	for idx in range(shrub_cfgs.size()):
		var sc: Array = shrub_cfgs[idx]
		var sh := GlbLoader.instantiate_kit_part("shrub_kit.glb", shrub_names[idx % 3], backdrop, sc[0], sc[1], sc[2], "BattleShrub_%d" % idx)
		if sh != null:
			WaterSystem.set_subtree_visual_layer(sh, WaterSystem.LAYER_ABOVE_WATER)


func _build_waterfront_details() -> void:
	var wf := Node3D.new()
	wf.name = "BattleWaterfrontDetails"
	add_child(wf)

	# 1. Shoreline boulders hugging the bluestone courtyard's lake perimeter (Layer 1 -> reflects in lake!)
	var rock_names := ["ShoreRock_01", "ShoreRock_02", "ShoreRock_03", "ShoreRock_04", "ShoreRock_05"]
	var rocks := [
		[Vector3(-7.45, -0.06, 2.80), Vector3(0, 25, 0), Vector3(1.12, 0.92, 1.08)],
		[Vector3(-7.35, -0.08, 4.35), Vector3(0, 95, 0), Vector3(1.08, 0.86, 1.05)],
		[Vector3(-4.80, -0.08, 4.78), Vector3(0, -40, 0), Vector3(1.05, 0.80, 0.98)],
		[Vector3(-1.40, -0.10, 4.82), Vector3(0, 120, 0), Vector3(0.96, 0.76, 0.92)],
		[Vector3(1.85, -0.10, 4.80), Vector3(0, 15, 0), Vector3(0.98, 0.78, 0.94)],
		[Vector3(7.42, -0.06, 2.25), Vector3(0, -65, 0), Vector3(1.10, 0.88, 1.04)],
		[Vector3(7.60, -0.08, -0.80), Vector3(0, 45, 0), Vector3(1.15, 0.92, 1.08)],
	]
	for idx in range(rocks.size()):
		var rc: Array = rocks[idx]
		var rn := GlbLoader.instantiate_kit_part("shore_rock_kit.glb", rock_names[idx % 5], wf, rc[0], rc[1], rc[2], "BattleShoreRock_%02d" % idx)
		if rn != null:
			WaterSystem.set_subtree_visual_layer(rn, WaterSystem.LAYER_ABOVE_WATER)

	# 2. Moored Wooden Boat floating gracefully in the front-right Cuihu lake corner
	var boat_res := GlbLoader.instantiate_glb("wooden_boat.glb", wf, Vector3(8.55, 0.05, 4.85), Vector3(0, -34, 0), Vector3.ONE, "BattleWoodenBoat")
	boat_node = boat_res["node"] as Node3D
	if boat_node != null:
		WaterSystem.set_subtree_visual_layer(boat_node, WaterSystem.LAYER_ABOVE_WATER)

	# 3. Seasonal Lotus Pond patches visible along the lakeside foreground edges
	lotus_root = Node3D.new()
	lotus_root.name = "BattleLotusPond"
	wf.add_child(lotus_root)

	lotus_pads_group = Node3D.new()
	lotus_pads_group.name = "BattleLotusPads"
	lotus_root.add_child(lotus_pads_group)

	lotus_flowers_group = Node3D.new()
	lotus_flowers_group.name = "BattleLotusFlowers"
	lotus_root.add_child(lotus_flowers_group)

	lotus_buds_group = Node3D.new()
	lotus_buds_group.name = "BattleLotusBuds"
	lotus_root.add_child(lotus_buds_group)

	var mat_pad := TextureLoader.make_foliage_mat("lotus_pad.png", 0.025, 1.1, 0.2, Color(0.96, 1.0, 0.90), 0)
	var mat_fl := TextureLoader.make_foliage_mat("lotus_flower.png", 0.032, 1.2, 0.9, Color(1.0, 0.98, 0.98), 1)
	var mat_bud := TextureLoader.make_foliage_mat("lotus_bud.png", 0.035, 1.3, 1.6, Color(1.0, 0.98, 0.98), 1)

	var pad_pts := [
		Vector3(-6.2, 0.03, 5.5), Vector3(-5.1, 0.03, 6.2), Vector3(-7.4, 0.03, 5.8),
		Vector3(-3.4, 0.03, 5.7), Vector3(-8.2, 0.03, 3.6),
		Vector3(6.6, 0.03, 6.1), Vector3(7.5, 0.03, 6.6), Vector3(8.4, 0.03, 3.2),
		Vector3(9.2, 0.03, 2.2), Vector3(5.8, 0.03, 6.8),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 8826
	for p in pad_pts:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var sz := rng.randf_range(0.72, 1.06)
		qm.size = Vector2(sz, sz)
		mi.mesh = qm
		mi.material_override = mat_pad
		mi.position = p
		mi.rotation_degrees = Vector3(-90, rng.randf_range(0, 360), 0)
		mi.layers = WaterSystem.LAYER_ABOVE_WATER
		lotus_pads_group.add_child(mi)

	for fp in [Vector3(-5.8, 0.22, 5.8), Vector3(-7.8, 0.22, 4.1), Vector3(7.1, 0.22, 6.3), Vector3(8.8, 0.22, 2.8)]:
		for ang in [-24.0, 46.0]:
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.54, 0.54)
			mi.mesh = qm
			mi.material_override = mat_fl
			mi.position = fp
			mi.rotation_degrees = Vector3(0, ang, 0)
			mi.layers = WaterSystem.LAYER_ABOVE_WATER
			lotus_flowers_group.add_child(mi)

	for bp in [Vector3(-4.4, 0.20, 6.0), Vector3(6.2, 0.20, 6.5)]:
		for ang in [-18.0, 52.0]:
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.36, 0.48)
			mi.mesh = qm
			mi.material_override = mat_bud
			mi.position = bp
			mi.rotation_degrees = Vector3(0, ang, 0)
			mi.layers = WaterSystem.LAYER_ABOVE_WATER
			lotus_buds_group.add_child(mi)


func _attach_battle_teahouse_lights(th_node: Node3D) -> void:
	for idx in range(4):
		var lname := "Lantern_%d" % idx
		var lantern := th_node.find_child(lname, true, false) as Node3D
		var light := OmniLight3D.new()
		light.name = "BattleLanternLight_%d" % idx
		light.light_color = Color(1.0, 0.48, 0.16)
		light.light_energy = 2.4
		light.omni_range = 6.4
		light.omni_attenuation = 1.35
		light.shadow_enabled = false
		if lantern != null:
			var top_y := 0.85
			if lantern is MeshInstance3D and (lantern as MeshInstance3D).mesh != null:
				var aabb := (lantern as MeshInstance3D).mesh.get_aabb()
				top_y = maxf(0.25, aabb.position.y + aabb.size.y)
			var l_parent := lantern.get_parent()
			if l_parent != null:
				var pivot := Node3D.new()
				pivot.name = "BattleLanternPivot_%d" % idx
				pivot.position = lantern.position + Vector3(0.0, top_y, 0.0)
				pivot.rotation = lantern.rotation
				pivot.scale = lantern.scale
				l_parent.add_child(pivot)
				l_parent.remove_child(lantern)
				pivot.add_child(lantern)
				lantern.position = Vector3(0.0, -top_y, 0.0)
				lantern.rotation = Vector3.ZERO
				lantern.scale = Vector3.ONE
				lantern_pivots.append(pivot)
			light.position = Vector3(0.0, -0.02, 0.0)
			lantern.add_child(light)
		else:
			th_node.add_child(light)
		lantern_lights.append(light)

	interior_light = OmniLight3D.new()
	interior_light.name = "BattleInteriorWarmLight"
	interior_light.position = Vector3(0.0, 1.95, 0.05)
	interior_light.light_color = Color(1.0, 0.72, 0.34)
	interior_light.light_energy = 2.2
	interior_light.omni_range = 6.5
	interior_light.omni_attenuation = 1.2
	th_node.add_child(interior_light)
