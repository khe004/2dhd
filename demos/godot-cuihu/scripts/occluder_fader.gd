class_name OccluderFader
extends Node

## 挡镜头的建筑淡出 / 淡入（任务 #33）。通用：register() 登记建筑，每帧 set_blocked() 告诉它谁挡住了视线，再 advance()。
## - 挡住就淡出，完全透明后 visible = false；不再挡住要先稳定 HOLD_SEC 才淡入，视线从檐角缝隙扫过时不会来回闪
## - 建筑隐藏期间用只投影的替身保留影子，免得地面忽明忽暗。替身直接走 RenderingServer，不进场景树

const FADE_OUT_SEC := 0.22
const FADE_IN_SEC := 0.35
const HOLD_SEC := 0.90

var _entries: Dictionary = {} # id -> {"node", "geoms", "shadows", "fade"(1=完全显示), "hold", "blocked"}


## floor_fade 大于 0：淡到这么多就停，留一层影子，不会整个消失（人就从它底下走过的牌坊用）
func register(id: String, node: Node3D, floor_fade: float = 0.0) -> void:
	if _entries.has(id):
		_free_shadows(_entries[id])
	var geoms: Array[GeometryInstance3D] = []
	for g in node.find_children("*", "GeometryInstance3D", true, false):
		geoms.append(g as GeometryInstance3D)
	if node is GeometryInstance3D:
		geoms.append(node as GeometryInstance3D)
	_entries[id] = {"node": node, "geoms": geoms, "shadows": [] as Array[RID], "fade": 1.0, "hold": 0.0, "blocked": false, "floor": floor_fade}


## immediate：不走过渡，直接到位（截图、门禁、传送用）
func set_blocked(blocked: Dictionary, immediate: bool = false) -> void:
	for id: String in _entries:
		var e: Dictionary = _entries[id]
		var now := blocked.has(id)
		if e["blocked"] and not now:
			e["hold"] = HOLD_SEC
		e["blocked"] = now
		if immediate:
			e["hold"] = 0.0
			_apply(e, float(e["floor"]) if now else 1.0)


func advance(delta: float) -> void:
	for id: String in _entries:
		var e: Dictionary = _entries[id]
		var fade: float = e["fade"]
		if e["blocked"]:
			if fade > float(e["floor"]):
				_apply(e, maxf(float(e["floor"]), fade - delta / FADE_OUT_SEC))
		elif float(e["hold"]) > 0.0:
			e["hold"] = float(e["hold"]) - delta
		elif fade < 1.0:
			_apply(e, minf(1.0, fade + delta / FADE_IN_SEC))


func restore_all() -> void:
	set_blocked({}, true)


func get_fade(id: String) -> float:
	return float(_entries[id]["fade"]) if _entries.has(id) else 1.0


func has_shadow_stand_in(id: String) -> bool:
	return _entries.has(id) and not (_entries[id]["shadows"] as Array).is_empty()


## 所在区域整体隐藏 / 恢复时调用（进出战斗）：替身不在场景树里，要跟着藏
func sync_shadow_visibility() -> void:
	for id: String in _entries:
		_sync_shadow_visibility(_entries[id])


## 正在投影的替身数量（门禁用）
func shadows_visible_count() -> int:
	var n := 0
	for id: String in _entries:
		if bool(_entries[id].get("shadows_shown", true)):
			n += (_entries[id]["shadows"] as Array).size()
	return n


## 建筑的碰线数据（世界坐标的包围盒 + 三角面），给 ray_hits_entry() 用；没有网格就返回空
static func build_entry(id: String, node: Node3D) -> Dictionary:
	var meshes: Array = []
	var merged := AABB()
	var found: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		found.append(node)
	for n in found:
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var faces := mi.mesh.get_faces()
		if faces.is_empty():
			continue
		var xf := mi.global_transform
		var w_aabb := xf * mi.get_aabb()
		var w_faces := PackedVector3Array()
		w_faces.resize(faces.size())
		for i in range(faces.size()):
			w_faces[i] = xf * faces[i]
		merged = w_aabb if meshes.is_empty() else merged.merge(w_aabb)
		meshes.append({"aabb": w_aabb, "faces": w_faces})
	return {} if meshes.is_empty() else {"id": id, "node": node, "aabb": merged, "meshes": meshes}


## orig 沿 dir 走 max_t 米之内有没有碰到这栋建筑
static func ray_hits_entry(orig: Vector3, dir: Vector3, max_t: float, entry: Dictionary) -> bool:
	var seg_end := orig + dir * max_t
	var e_aabb: AABB = entry["aabb"]
	if not e_aabb.has_point(orig) and not e_aabb.intersects_segment(orig, seg_end):
		return false
	for m: Dictionary in entry["meshes"]:
		var m_aabb: AABB = m["aabb"]
		if not m_aabb.has_point(orig) and not m_aabb.intersects_segment(orig, seg_end):
			continue
		var faces: PackedVector3Array = m["faces"]
		var i := 0
		var n := faces.size()
		while i + 2 < n:
			var hit = Geometry3D.ray_intersects_triangle(orig, dir, faces[i], faces[i + 1], faces[i + 2])
			if hit != null:
				var t := (hit as Vector3).distance_to(orig)
				if t > 0.001 and t < max_t - 0.001:
					return true
			i += 3
	return false


func _apply(e: Dictionary, fade: float) -> void:
	e["fade"] = fade
	var node: Node3D = e["node"] if is_instance_valid(e["node"]) else null
	if node == null:
		_free_shadows(e)
		return
	var shown := fade > 0.0
	for g: GeometryInstance3D in e["geoms"]:
		if is_instance_valid(g):
			g.transparency = 1.0 - smoothstep(0.0, 1.0, fade) if shown else 0.0
	if not shown and (e["shadows"] as Array).is_empty():
		_make_shadows(e)
	elif shown:
		_free_shadows(e)
	node.visible = shown


func _make_shadows(e: Dictionary) -> void:
	for g: GeometryInstance3D in e["geoms"]:
		var mi := g as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_inside_tree() or not _shown_within(mi, e["node"]) \
				or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var rid := RenderingServer.instance_create2(mi.mesh.get_rid(), mi.get_world_3d().scenario)
		RenderingServer.instance_set_transform(rid, mi.global_transform)
		RenderingServer.instance_set_layer_mask(rid, mi.layers)
		RenderingServer.instance_geometry_set_cast_shadows_setting(rid, RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		for s in range(mi.mesh.get_surface_count()):
			var m := mi.get_active_material(s)
			if m != null:
				RenderingServer.instance_set_surface_override_material(rid, s, m.get_rid())
		(e["shadows"] as Array).append(rid)
	_sync_shadow_visibility(e)


## 只看建筑内部有没有被单独藏起来，不管外面的区域当前是否可见，免得漏建替身
static func _shown_within(n: Node3D, root: Node3D) -> bool:
	var cur: Node = n
	while cur is Node3D:
		if not (cur as Node3D).visible:
			return false
		if cur == root:
			return true
		cur = cur.get_parent()
	return true


func _sync_shadow_visibility(e: Dictionary) -> void:
	var parent := (e["node"] as Node3D).get_parent() as Node3D if is_instance_valid(e["node"]) else null
	var vis := parent != null and parent.is_visible_in_tree()
	e["shadows_shown"] = vis
	for rid: RID in e["shadows"]:
		RenderingServer.instance_set_visible(rid, vis)


func _free_shadows(e: Dictionary) -> void:
	for rid: RID in e["shadows"]:
		RenderingServer.free_rid(rid)
	(e["shadows"] as Array).clear()


func _exit_tree() -> void:
	for id: String in _entries:
		_free_shadows(_entries[id])
