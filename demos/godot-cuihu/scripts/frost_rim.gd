class_name FrostRim
extends MeshInstance3D

## 擂台边上结的一圈霜（黑袍首领第二段）。贴地一张平面，像素颗粒和角色一样大，越靠边越密。

const NODE := "FrostRim"


static func apply(stage: Node3D, on: bool) -> void:
	var old := stage.get_node_or_null(NODE)
	if old != null:
		stage.remove_child(old)
		old.queue_free()
	if on:
		stage.add_child(FrostRim.new())


func _init() -> void:
	name = NODE
	var plane := PlaneMesh.new()
	plane.size = Vector2(BattleStage.COLS, BattleStage.ROWS) * BattleStage.CELL_SIZE + Vector2(0.5, 0.5)
	mesh = plane
	position = Vector3(0.0, BattleStage.GRID_Y + 0.008, BattleStage.GRID_CENTER_Z)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/frost_rim.gdshader")
	mat.set_shader_parameter("half_size", plane.size * 0.5)
	mat.set_shader_parameter("pixel", BattleUnit.PIXEL_SIZE)
	material_override = mat
