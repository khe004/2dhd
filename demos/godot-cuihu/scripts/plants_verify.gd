class_name PlantsVerify
extends RefCounted

## 看板 #40 无头门禁：--verify-plants
## 每个地图和战斗棋盘里的竹子、树、灌木、草丛都要长在地上：每根竹竿、每段树根往下找地面，离地超过 MAX_GAP 就算浮空。
## 植物库（data/foliage_catalog.json）里的植物自动登记；库以外的植物模型在 PLANTS 里加一行：
## GLB 名 -> 哪几个网格是根部（空数组 = 全部）。

const PLANTS := {
	"bamboo_cluster.glb": ["Bamboo_Culms"],
	"willow_left.glb": ["Willow_Left_Trunk"],
	"willow_right.glb": ["Willow_Right_Trunk"],
	"shrub_kit.glb": [],
	"wd_pine_steps.glb": ["Pine_Bark"],
	"ly_west_old_tree.glb": [],
}
const REGIONS := [
	"T01_watertown_proto", "T02_heifeng_road_proto", "C01_luoyang_city", "C01_ly_south_gate", "W00_world_map", "C01_ly_wuguan_yard",
	"C01_ly_inn_hall", "C01_ly_shuyuan_hall", "S05_wudang_mountain", "S05_wudang_wild", "S05_wudang_alchemy", "S05_wudang_hall", "S05_wudang_dorm",
]
const CATALOG := "res://data/foliage_catalog.json"
const MAX_GAP := 0.05
## 埋得最浅的一段根也比这深，说明整株陷进地里了
const MAX_BURY := 0.5
## 离模型最低点这么高以内的分离部件算作根部，再高的是枝杈和叶片
const ROOT_BAND := 0.06

static var _plants_cache: Dictionary = {} # GLB 名 -> 根部网格名
static var _roots_cache: Dictionary = {} # Mesh -> PackedVector3Array（每段根的最低点，网格本地坐标）


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[PLANTS_OK] %s %s" % [label, detail])
		else:
			print("[PLANTS_FAIL] %s %s" % [label, detail])
			failures.append(label)

	# 先证明检查本身抓得住浮空：同一丛竹子，贴地通过，抬高 10 cm 必须报出来
	var probe := Node3D.new()
	main_node.add_child(probe)
	var slab := MeshInstance3D.new()
	slab.mesh = BoxMesh.new()
	(slab.mesh as BoxMesh).size = Vector3(4.0, 1.0, 4.0)
	slab.position.y = 499.5
	probe.add_child(slab)
	var bamboo := GlbLoader.instantiate_glb("bamboo_cluster.glb", probe, Vector3(0.0, 500.0, 0.0))["node"] as Node3D
	var ok_down: bool = (survey(probe)["floating"] as Array).is_empty()
	bamboo.position.y = 500.1
	var ok_up: bool = (survey(probe)["floating"] as Array).size() == 1
	check.call(ok_down and ok_up, "detects_a_lifted_bamboo")
	bamboo.position.y = 499.2
	var sunk: bool = (survey(probe)["floating"] as Array).size() == 1
	check.call(sunk, "detects_a_buried_bamboo")
	bamboo.queue_free()

	# 植物库每一件都要认得出来：平地通过，抬高 15 cm 报浮空；模型目录里的 fol_* 不许漏登记
	var missed: Array[String] = []
	for f in ResourceLoader.list_directory("res://assets/models/"):
		if f.begins_with("fol_") and f.ends_with(".glb") and not plants().has(f):
			missed.append(f + " 未登记")
	var lib := 0
	for glb: String in plants():
		if not glb.begins_with("fol_") and glb != "ly_west_old_tree.glb":
			continue
		lib += 1
		var holder := Node3D.new()
		probe.add_child(holder)
		slab.reparent(holder)
		var fol := GlbLoader.instantiate_glb(glb, holder, Vector3(0.0, 500.0, 0.0))["node"] as Node3D
		var down := survey(holder)
		fol.position.y = 500.15
		var up := survey(holder)
		if int(down["plants"]) != 1 or not (down["floating"] as Array).is_empty() or (up["floating"] as Array).size() != 1:
			missed.append(glb)
		slab.reparent(probe)
		holder.free()
	check.call(lib > 0 and missed.is_empty(), "foliage_library_registered", "%d plants, missed=%s" % [lib, missed])
	probe.queue_free()

	var router: WorldRouter = main_node.get("world_router")
	for region: String in REGIONS:
		if router.current_region_id != region:
			router.travel_to(region, "", true)
		await tree.process_frame
		await tree.process_frame
		check.call(router.current_region_id == region, region + "_loaded", router.current_region_id)
		var root: Node = router.active_region_node if region != "T01_watertown_proto" else main_node.get_node("Environment")
		_report(check, region, survey(root))

	var bm: BattleManager = main_node.get("battle_manager")
	for sid: String in BattleManager.STAGE_SCRIPTS:
		_report(check, "stage_" + sid, survey(bm._get_or_build_stage(sid)))

	# 官道的草丛有高有低，单独对一遍地面高度
	router.travel_to("T02_heifeng_road_proto", "", true)
	await tree.process_frame
	var road := router.active_region_node
	var tufts := 0
	var off := 0
	var solids := _solids(road)
	for n in road.find_children("*", "MultiMeshInstance3D", true, false):
		if not n.has_meta(GroundBlend.ROOTS_META):
			continue
		var pts: PackedVector3Array = n.get_meta(GroundBlend.ROOTS_META)
		for i in range(0, pts.size(), 7):
			tufts += 1
			if _gap(solids, pts[i]) > MAX_GAP: # 埋在石头里看不见，不算
				off += 1
				print("[PLANTS_INFO] tuft off %s gap %.2f" % [pts[i], _gap(solids, pts[i])])
	check.call(tufts > 100 and off == 0, "heifeng_tufts_on_ground", "%d sampled, %d off" % [tufts, off])

	_roots_cache.clear()
	if failures.is_empty():
		print("[PLANTS_VERIFY_PASS] All %d plant grounding checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		print("[PLANTS_VERIFY_FAIL] %d failed: %s" % [failures.size(), str(failures)])
		tree.quit(1)


## PLANTS 加上植物库目录：乔木、灌木看树干 <id>_bark，花草蕨类看整株
static func plants() -> Dictionary:
	if _plants_cache.is_empty():
		_plants_cache = PLANTS.duplicate()
		var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		if catalog is Dictionary:
			for a: Dictionary in catalog["assets"]:
				_plants_cache[a["glb"]] = [String(a["id"]) + "_bark"] if a["category"] in ["tree", "bush"] else []
	return _plants_cache


static func _report(check: Callable, label: String, r: Dictionary) -> void:
	check.call((r["floating"] as Array).is_empty(), label + "_plants_grounded", "%d plants %s" % [int(r["plants"]), str(r["floating"])])


## 返回 {"plants": 株数, "floating": ["名字 离地 0.12 m @(x, y, z)", ...]}
static func survey(root: Node) -> Dictionary:
	var solids := _solids(root)
	var plants := 0
	var floating: Array[String] = []
	for n in root.find_children("*", "Node3D", true, false):
		if String(n.name).begins_with("LYSGRoofTree_"): # 定鼎门城墙后面故意垫高、只露树冠的
			continue
		if not n.has_meta(GlbLoader.SOURCE_META) or not plants().has(n.get_meta(GlbLoader.SOURCE_META)):
			continue
		var only: Array = plants()[n.get_meta(GlbLoader.SOURCE_META)]
		var meshes: Array[MeshInstance3D] = []
		_meshes_of(n, meshes)
		var worst := -INF
		var at := Vector3.ZERO
		for mi in meshes:
			if not only.is_empty() and not only.has(String(mi.mesh.resource_name)) and not only.has(String(mi.name)):
				continue
			for p in _root_points(mi.mesh):
				var w := mi.global_transform * p
				var g := _gap(solids, w)
				if g > worst:
					worst = g
					at = w
		if worst == -INF:
			continue # 同一个 GLB 里的非植物部件（例如武当石阶）
		plants += 1
		if worst > MAX_GAP:
			floating.append("%s 离地 %.2f m @%s" % [n.name, worst, at.snapped(Vector3.ONE * 0.01)])
		elif worst < -MAX_BURY:
			floating.append("%s 埋深 %.2f m @%s" % [n.name, -worst, at.snapped(Vector3.ONE * 0.01)])
	return {"plants": plants, "floating": floating}


static func _meshes_of(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n as MeshInstance3D)
	for c in n.get_children():
		_meshes_of(c, out)


## 能托住植物的东西：除植物以外的全部网格，附带世界包围盒
static func _solids(root: Node) -> Array:
	var out: Array = []
	_collect_solids(root, out)
	return out


static func _collect_solids(n: Node, out: Array) -> void:
	if n.has_meta(GlbLoader.SOURCE_META) and plants().has(n.get_meta(GlbLoader.SOURCE_META)) and n.get_meta(GlbLoader.SOURCE_META) != "wd_pine_steps.glb":
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and not String(n.name).begins_with("Pine_") and not n.mesh is QuadMesh and not n.mesh is PlaneMesh and not String(n.name).contains("Water"):
		var mi := n as MeshInstance3D
		out.append([mi, mi.global_transform * mi.get_aabb()])
	for c in n.get_children():
		_collect_solids(c, out)


## 根部离正下方地面多远：正数悬空，负数埋在里面；下方 6 米内没有地面算 6
static func _gap(solids: Array, p: Vector3) -> float:
	var g := _gap_from(solids, p, 0.4)
	# 山坡上靠上坡一侧的根可能埋得比 0.4 米深：下面找不到地面时，再从高一点的地方往下找
	return g if g < 6.0 else _gap_from(solids, p, 1.6)


static func _gap_from(solids: Array, p: Vector3, above: float) -> float:
	var from := p + Vector3(0.0, above, 0.0)
	var to := p - Vector3(0.0, 6.0, 0.0)
	var best := -INF
	for s: Array in solids:
		var box: AABB = s[1]
		if box.end.y <= best or p.x < box.position.x or p.x > box.end.x or p.z < box.position.z or p.z > box.end.z:
			continue
		var mi: MeshInstance3D = s[0]
		var tm := mi.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		var inv := mi.global_transform.affine_inverse()
		var hit := tm.intersect_segment(inv * from, inv * to)
		if not hit.is_empty():
			best = maxf(best, (mi.global_transform * (hit["position"] as Vector3)).y)
	return 6.0 if best == -INF else p.y - best


## 网格按相连的面分块，取最低点落在根部高度内的每一块（一丛竹子 = 每根竹竿各一个点）
static func _root_points(mesh: Mesh) -> PackedVector3Array:
	if _roots_cache.has(mesh):
		return _roots_cache[mesh]
	var id := {}
	var parent := PackedInt32Array()
	var low := PackedVector3Array()
	var floor_y := INF
	for si in range(mesh.get_surface_count()):
		var arr := mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var vid := PackedInt32Array()
		for v in vs:
			var key := (v * 500.0).round()
			if not id.has(key):
				id[key] = parent.size()
				parent.append(parent.size())
				low.append(v)
			vid.append(id[key])
			floor_y = minf(floor_y, v.y)
		for t in range(0, ix.size(), 3):
			var r := _find(parent, vid[ix[t]])
			parent[_find(parent, vid[ix[t + 1]])] = r
			parent[_find(parent, vid[ix[t + 2]])] = r
	var by_part := {}
	for i in range(parent.size()):
		var r := _find(parent, i)
		if not by_part.has(r) or low[i].y < (by_part[r] as Vector3).y:
			by_part[r] = low[i]
	var out := PackedVector3Array()
	for p: Vector3 in by_part.values():
		if p.y <= floor_y + ROOT_BAND:
			out.append(p)
	_roots_cache[mesh] = out
	return out


static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		i = parent[i]
	return i
