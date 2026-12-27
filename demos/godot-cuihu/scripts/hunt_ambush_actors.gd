class_name HuntAmbushActors
extends Node3D

## 叛门追杀的拦路人（任务 #32）：伏击对话弹出时，追兵站在路上挡住去路；开打时随探索场景一起隐藏，
## 战后说完话或当场赎罪后离开。只是布景，没有碰撞也不能交互。人数和精灵直接取自遭遇表，不写死门派。

const AHEAD := 1.70 # 离玩家多远（米）
const DEPTH_STEP := 0.72 # 前后错开，免得两人叠在一起
const SIDE_STEP := 0.42


## 按遭遇表摆人：站在玩家面朝的一侧，面向玩家。返回摆了几个人
func block_road(encounter_id: String, player_pos: Vector3, player_row: int) -> int:
	clear()
	var units: Array = EnemyAI.get_encounter(encounter_id).get("units", [])
	var dir_x := 1.0 if player_row == 2 else -1.0 # 官道是东西向的：不朝右就按朝左算
	var row := BattleUnit.facing_dir_to_row(Vector2i(-int(dir_x), 0))
	for i in range(units.size()):
		var paths := BattleUnit.resolve_enemy_sprite_paths(str((units[i] as Dictionary).get("sprite", "")))
		var depth := (float(i) - float(units.size() - 1) * 0.5) * DEPTH_STEP - 0.15
		var actor := _make_actor(paths, row)
		actor.name = "HuntActor_%d" % i
		add_child(actor)
		actor.position = player_pos + Vector3(dir_x * (AHEAD + SIDE_STEP * float(i)), 0.0, depth)
	return units.size()


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


func _make_actor(paths: Dictionary, row: int) -> Node3D:
	var root := Node3D.new()
	root.add_child(make_sprite(paths, row, Vector2(PlayerController.CELL_W_STD, PlayerController.CELL_H)))
	return root


## 一张站着的敌人精灵，脚底在原点。cell 是精灵表一格多大（像素），脚底都离格底 3 像素
static func make_sprite(paths: Dictionary, row: int, cell: Vector2) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(str(paths["walk_sheet"])))
	mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(str(paths["walk_normal"])))
	mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
	mat.set_shader_parameter("frame_coords", Vector2(0.0, float(row)))
	mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	mat.set_shader_parameter("normal_depth", 1.05)
	mat.set_shader_parameter("roughness_val", 0.85)
	mat.set_shader_parameter("specular_val", 0.12)
	SpriteBreath.enable(mat)
	var mi := MeshInstance3D.new()
	mi.name = "Sprite"
	var quad := QuadMesh.new()
	quad.size = cell * PlayerController.PIXEL_SIZE
	mi.mesh = quad
	mi.material_override = mat
	mi.position = Vector3(0.0, (cell.y * 0.5 - (PlayerController.CELL_H * 0.5 - PlayerController.FEET_OFFSET_PX)) * PlayerController.PIXEL_SIZE, 0.0)
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return mi
