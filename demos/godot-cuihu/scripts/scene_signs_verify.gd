class_name SceneSignsVerify
extends RefCounted

## 看板 #42 无头门禁：--verify-scene-signs
## 各地图的出口和地名都立着实体牌子，牌面不透明、像素密度达标；场景里不许再用 Label3D 写地名。

const EXPECTED := {
	"T01_watertown_proto": ["sign_heifeng_road", "sign_wudang"],
	"T02_heifeng_road_proto": ["sign_cuihu_station", "sign_luoyang", "sign_heifeng_flag"],
	"C01_luoyang_city": [],
	"C01_ly_wuguan_yard": ["sign_dummy"],
	"C01_ly_inn_hall": [],
	"C01_ly_shuyuan_hall": [],
	"S05_wudang_mountain": ["sign_cuihu_station", "sign_taiji", "sign_wendao", "sign_danfang", "sign_jingshi"],
}
## 人物头顶的名字和任务标记属于界面，不归这里管
const UI_LABELS := ["Nameplate", "QuestIndicator"]
## 牌面最短边至少这么多像素，毛笔字才认得出来
const MIN_FACE_PX := 24


static func run(main_node: Node) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var failures: Array[String] = []
	var stats := {"passed": 0}
	var check := func(cond: bool, label: String, detail: String = "") -> void:
		if cond:
			stats["passed"] = int(stats["passed"]) + 1
			print("[SCENE_SIGNS_OK] %s %s" % [label, detail])
		else:
			print("[SCENE_SIGNS_FAIL] %s %s" % [label, detail])
			failures.append(label)

	var router: WorldRouter = main_node.get("world_router")
	for region: String in EXPECTED:
		if router.current_region_id != region:
			router.travel_to(region, "", true)
		await tree.process_frame
		await tree.process_frame
		check.call(router.current_region_id == region, region + "_loaded", router.current_region_id)

		var found: Array[String] = []
		var bad: Array[String] = []
		for n in tree.get_nodes_in_group(SceneSign.GROUP):
			var sign_root := n as Node3D
			if not sign_root.is_visible_in_tree():
				continue
			var id := String(sign_root.name).trim_prefix("SceneSign_")
			found.append(id)
			var why := _face_problem(sign_root)
			if why != "":
				bad.append(id + ":" + why)
		var missing: Array[String] = []
		for id: String in EXPECTED[region]:
			if not found.has(id):
				missing.append(id)
		check.call(missing.is_empty(), region + "_signs_present", "found=%s missing=%s" % [found, missing])
		check.call(bad.is_empty(), region + "_faces_opaque_and_on_density", str(bad))

		var printed: Array[String] = []
		for n in main_node.find_children("*", "Label3D", true, false):
			var lbl := n as Label3D
			if lbl.is_visible_in_tree() and not UI_LABELS.has(String(lbl.name)) and lbl.text != "":
				printed.append(lbl.text)
		check.call(printed.is_empty(), region + "_no_printed_labels_in_scene", str(printed))

	if failures.is_empty():
		print("[SCENE_SIGNS_VERIFY_PASS] All %d scene sign checks passed!" % int(stats["passed"]))
		tree.quit(0)
	else:
		push_error("[SCENE_SIGNS_VERIFY_FAIL] %d failed: %s" % [failures.size(), ", ".join(failures)])
		tree.quit(1)


static func _face_problem(sign_root: Node3D) -> String:
	var face := sign_root.get_node_or_null("Face") as MeshInstance3D
	if face == null:
		return "no_face"
	var mat := face.material_override as StandardMaterial3D
	if mat == null or mat.albedo_texture == null:
		return "no_texture"
	if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return "transparent"
	if mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
		return "not_nearest"
	var px := Vector2(mat.albedo_texture.get_size())
	if minf(px.x, px.y) < MIN_FACE_PX:
		return "too_small"
	var m_per_px := (face.mesh as QuadMesh).size / px * face.global_transform.basis.get_scale().x
	if absf(m_per_px.x / TextureLoader.WORLD_PIXEL_SIZE - 1.0) > 0.02 or absf(m_per_px.y / TextureLoader.WORLD_PIXEL_SIZE - 1.0) > 0.02:
		return "density_%s" % m_per_px
	if face.global_transform.basis.z.normalized().z < 0.9:
		return "not_facing_camera"
	return ""
