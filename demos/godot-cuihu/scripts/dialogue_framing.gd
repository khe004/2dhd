class_name DialogueFraming
extends RefCounted

## 室内对话取景：对话框占了屏幕下半，镜头顺着画面往下平移，让说话的两个人站到框的上方。
## 只平移、不转向也不拉远；人本来就在框上方时不动。main.gd 的跟随镜头每帧调用。

const MARGIN := 0.05 # 脚底离对话框上沿至少留这么多（占屏高）
const MAX_SHIFT := 5.0


## feet：要露出来的人脚底位置；panel_top：对话框上沿在屏幕上的比例（0 顶、1 底）
static func apply(pose: Dictionary, feet: Array[Vector3], panel_top: float) -> Dictionary:
	var pos: Vector3 = pose["pos"]
	var fwd := ((pose["target"] as Vector3) - pos).normalized()
	var up := fwd.cross(Vector3.UP).normalized().cross(fwd)
	var tan_half := tan(deg_to_rad(float(pose["fov"]) * 0.5))
	var want := 1.0 - 2.0 * (panel_top - MARGIN) # 脚底该到的高度，-1 底、1 顶
	var shift := 0.0
	for f: Vector3 in feet:
		var d := f - pos
		shift = maxf(shift, want * tan_half * d.dot(fwd) - d.dot(up))
	shift = minf(shift, MAX_SHIFT)
	if shift <= 0.0:
		return pose
	var out := pose.duplicate()
	out["pos"] = pos - up * shift
	out["target"] = (pose["target"] as Vector3) - up * shift
	return out


static func is_interior(router: WorldRouter) -> bool:
	return router != null and str(router.get_region_data(router.current_region_id).get("region_type", "")).begins_with("interior")


## 正在和谁说话、对话框多高，从对话系统里取；不在室内或没在和人说话就原样返回
static func for_dialogue(pose: Dictionary, dq: DialogueQuestManager, router: WorldRouter, player: Node3D) -> Dictionary:
	if dq == null or router == null or not dq.is_dialogue_open or dq.active_dialogue_npc_id == "" or dq.dialogue_panel == null:
		return pose
	if not is_interior(router):
		return pose
	var view_h := dq.dialogue_panel.get_viewport_rect().size.y
	if view_h <= 0.0:
		return pose
	for e: Dictionary in dq.active_npc_entries:
		if str(e["npc_id"]) == dq.active_dialogue_npc_id and is_instance_valid(e["node"]):
			var feet: Array[Vector3] = [player.position, (e["node"] as Node3D).global_position]
			return apply(pose, feet, dq.dialogue_panel.get_global_rect().position.y / view_h)
	return pose
