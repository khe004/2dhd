class_name SolidPerson
extends RefCounted
## 地图上的人是实心的，主角走不过去。对话 NPC 和街上的路人共用。
## 刚出现就和主角叠在一起的（读档、演出收场），先不挡，等主角走开再挡，免得卡住。

const RADIUS := 0.24 # 和主角一样粗，贴住时两人相距 0.48
const CLEAR := 0.52
const OVERLAP := 0.40


static func add_to(person: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 0
	body.collision_mask = 0
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS
	cyl.height = 1.6
	var cs := CollisionShape3D.new()
	cs.shape = cyl
	cs.position.y = 0.8
	body.add_child(cs)
	person.add_child(body)
	person.visibility_changed.connect(func() -> void: # 演出一藏人就让路，不等下一帧
		if not person.is_visible_in_tree():
			body.collision_layer = 0)
	return body


static func sync(body: StaticBody3D, person: Node3D, player: PlayerController, layer: int = CollisionBuilder.LAYER_LOWER) -> void:
	var gap := Vector2(player.position.x - person.position.x, player.position.z - person.position.z).length()
	var solid := person.is_visible_in_tree() and gap > (OVERLAP if body.collision_layer != 0 else CLEAR)
	body.collision_layer = layer if solid else 0
