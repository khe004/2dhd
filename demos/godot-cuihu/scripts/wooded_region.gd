class_name WoodedRegion
extends MountainRegion

## 林子很密的地图（后山 #83、翠湖 #102）：挡住人的树和镜头正前方的高树一起淡掉。
## 单棵的树用 tree_prefixes 里的前缀命名；faint 里的节点淡出后留多少不透明。

var tree_prefixes: Array[String] = []
var faint: Dictionary = {}
var _edge_trees: Array[Dictionary] = [] # {"id", "node", "aabb"}，"entry" 用到才补


## 主角南边 dz 米处，画面中间要让开多宽（半宽）：越靠近镜头，同一棵树占的画面越大
static func view_half(dz: float, cam_dist: float = 21.5) -> float:
	return 1.6 + 0.24 * maxf(0.0, cam_dist - dz)


## 除了正好挡住人的，镜头前面正中的高树也淡掉，不然虚化的一大团占掉半个画面
func sync_camera_occlusion(cam_pos: Vector3, hero_pos: Vector3, immediate: bool = true) -> Array[String]:
	if _entries.is_empty() and _edge_trees.is_empty():
		_register_occluders()
	var blocked: Dictionary = {}
	# 镜头可能拉远、被夹偏或被玩家转开，前景按镜头到人的真实方向和距离算
	var back := Vector2(cam_pos.x - hero_pos.x, cam_pos.z - hero_pos.z)
	var reach := back.length()
	var axis := back / maxf(reach, 0.01)
	for t: Dictionary in _edge_trees:
		var node := t["node"] as Node3D
		var d := Vector2(node.global_position.x - hero_pos.x, node.global_position.z - hero_pos.z)
		var along := d.dot(axis)
		if along > 1.0 and along < reach and absf(d.cross(axis)) < view_half(along, reach):
			blocked[t["id"]] = true
			continue
		for h: float in [0.5, 0.85, 1.0, 1.2]:
			var aim := hero_pos + Vector3(0.0, h, 0.0)
			if not (t["aabb"] as AABB).intersects_segment(cam_pos, aim):
				continue
			if not t.has("entry"): # 三角面用到了才算，两百棵一起算太慢
				t["entry"] = OccluderFader.build_entry(t["id"], node)
			var v := aim - cam_pos
			if not (t["entry"] as Dictionary).is_empty() and OccluderFader.ray_hits_entry(cam_pos, v.normalized(), v.length(), t["entry"]):
				blocked[t["id"]] = true
				break
	for e: Dictionary in _entries:
		for h: float in [0.5, 0.85, 1.2]:
			var v := hero_pos + Vector3(0.0, h, 0.0) - cam_pos
			if OccluderFader.ray_hits_entry(cam_pos, v.normalized(), v.length(), e):
				blocked[e["id"]] = true
				break
	_fader.set_blocked(blocked, immediate)
	var out: Array[String] = []
	out.assign(blocked.keys())
	return out


func _register_occluders() -> void:
	for pattern: String in _occluder_patterns:
		for n: Node3D in find_children(pattern, "Node3D", true, false):
			if not owns(n):
				continue
			var id := String(n.name)
			if tree_prefixes.any(func(t: String) -> bool: return id.begins_with(t)):
				var box := AABB()
				for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
					if mi.mesh == null:
						continue
					var part := mi.global_transform * mi.get_aabb()
					box = part if box.size == Vector3.ZERO else box.merge(part)
				_edge_trees.append({"id": id, "node": n, "aabb": box})
				_fader.register(id, n)
				continue
			var e := OccluderFader.build_entry(id, n)
			if not e.is_empty():
				_fader.register(id, n, float(faint.get(id, 0.0)))
				_entries.append(e)
