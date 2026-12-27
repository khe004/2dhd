class_name SwiftStep
extends Node

## 疾行（看板 #112）：在地图上按住空格跑动，用轻功赶路，比跑步快六成，耗精力。
## 停下一秒后精力自己回来。耗空了就退回跑步，松开空格才能再起步。学会轻功才有。

const SPEED_MULT := 1.6
const DRAIN := 12.0 # 每秒
const REGEN := 10.0
const REGEN_DELAY := 1.0
const GHOST_EVERY := 0.07
const GHOST_LIFE := 0.32

var player: PlayerController
var game_state: GameStateStore
var martial: MartialMeridianSystem
var active: bool = false
var forced: bool = false # 门禁用

var _spent: bool = false # 耗空过，等松手
var _rest: float = 0.0
var _part: float = 0.0 # 不到一点的零头
var _ghost_t: float = 0.0


func setup(p_player: PlayerController, gs: GameStateStore, ms: MartialMeridianSystem) -> void:
	player = p_player
	game_state = gs
	martial = ms
	player.swift_step = self


## 说话、过夜时人动不了，松了手也要记得
func _physics_process(_delta: float) -> void:
	if player != null and player.controls_locked and not _held():
		_spent = false


func _held() -> bool:
	return forced if player.use_forced_input else Input.is_key_pressed(KEY_SPACE)


## 每个物理帧由 PlayerController 问一次：这一帧是不是在疾行
func tick(moving: bool, delta: float) -> bool:
	var held := _held()
	if not held:
		_spent = false
	active = held and moving and not _spent and not player.carrying and game_state.stamina > 0 and martial.equipped_in_slot(MartialMeridianSystem.QINGGONG_SLOT) != ""
	if active:
		_rest = 0.0
		_change(-DRAIN * delta)
		_spent = game_state.stamina <= 0
		_ghost_t += delta
		if _ghost_t >= GHOST_EVERY:
			_ghost_t = 0.0
			_leave_ghost()
	else:
		_ghost_t = 0.0
		_rest += delta
		if _rest >= REGEN_DELAY and game_state.stamina < game_state.max_stamina:
			_change(REGEN * delta)
	return active


func _change(amount: float) -> void:
	_part += amount
	var whole := int(_part)
	if whole != 0:
		_part -= whole
		game_state.drift_stamina(whole)


## 身后留一道淡影
func _leave_ghost() -> void:
	var src := player.sprite_mesh
	if src == null:
		return
	var ghost := MeshInstance3D.new()
	ghost.mesh = src.mesh.duplicate()
	ghost.layers = src.layers
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = player.sprite_mat.get_shader_parameter("albedo_tex")
	var grid: Vector2 = player.sprite_mat.get_shader_parameter("grid_size")
	var cell: Vector2 = player.sprite_mat.get_shader_parameter("frame_coords")
	mat.uv1_scale = Vector3(1.0 / grid.x, 1.0 / grid.y, 1.0)
	mat.uv1_offset = Vector3(cell.x / grid.x, cell.y / grid.y, 0.0)
	mat.albedo_color = Color(0.72, 0.88, 0.84, 0.95)
	ghost.material_override = mat
	player.get_parent().add_child(ghost)
	ghost.global_transform = src.global_transform
	ghost.global_position.z -= 0.02
	var tw := ghost.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, GHOST_LIFE)
	tw.tween_callback(ghost.queue_free)
