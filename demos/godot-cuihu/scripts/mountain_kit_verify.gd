class_name MountainKitVerify
extends RefCounted

## 山地通用件（看板 #51）门禁和实拍：--verify-mountain-kit、--capture-mountain-kit=<png>,{stairs,cliff,court,herbs,vista,drill,qingxu,shen}
## 只在离地图很远的临时台子上搭，不动现有地图。

const PARTS := ["WK_Step_A", "WK_Step_B", "WK_Step_C", "WK_Step_D", "WK_Cope_A", "WK_Cope_B", "WK_Post", "WK_Panel", "WK_Slab_A", "WK_Slab_B", "WK_Slab_C", "WK_Bar_A", "WK_Bar_B", "WK_Cliff_A", "WK_Cliff_B", "WK_Cliff_C", "WK_Boulder_A", "WK_Boulder_B"]
const STAGE_Y := 220.0


static func build_stage(main_node: Node3D) -> Dictionary:
	var stage := Node3D.new()
	stage.name = "MountainKitStage"
	stage.position.y = STAGE_Y
	main_node.add_child(stage)
	var body := StaticBody3D.new()
	stage.add_child(body)
	var kit := MountainKit.new(stage, body)
	var steps := kit.stairs(-2.6, 2.6, 0.0, 0.0, -5.3, 1.8, true)
	kit.wall(-14.0, -3.06, -5.3, 0.0, 1.8)
	kit.wall(3.06, 14.0, -5.3, 0.0, 1.8)
	kit.rail(Vector3(-13.4, 1.8, -5.65), Vector3(-3.1, 1.8, -5.65))
	kit.rail(Vector3(3.1, 1.8, -5.65), Vector3(13.4, 1.8, -5.65))
	var rocks: Array[Node3D] = [
		kit.cliff("WK_Cliff_B", Vector3(-9.5, 1.8, -13.5), 10.0), kit.cliff("WK_Cliff_A", Vector3(-3.0, 1.8, -15.5), 140.0),
		kit.cliff("WK_Cliff_A", Vector3(9.5, 1.8, -13.0), -30.0), kit.cliff("WK_Cliff_C", Vector3(5.0, 1.8, -12.0), 60.0),
		kit.cliff("WK_Boulder_A", Vector3(-7.5, 0.0, 1.6), 20.0), kit.cliff("WK_Boulder_B", Vector3(-5.8, 0.0, 2.4), 80.0),
	]
	for i in range(rocks.size()):
		CragFlora.grow(rocks[i], 11 + i)
	kit.commit()
	(main_node.get("atmosphere_system") as AtmosphereSystem).register_region_materials(kit.world_materials(), [] as Array[ShaderMaterial])
	var paths := [[Vector3(0.6, 11.0, 1.2), Vector3(-0.4, 4.0, 1.5), Vector3(0.0, 0.0, 2.4)], [Vector3(0.0, -5.3, 2.4), Vector3(0.6, -9.5, 1.3), Vector3(2.0, -20.0, 0.9)]]
	var ground := CragFlora.mountain_ground(GroundBlend.make_material(paths, 3.0, 0.75, 1.3))
	var off_path := func(p: Vector2) -> bool: return GroundBlend.path_distance(p, paths) < 0.5
	CragFlora.meadow(stage, Rect2(-15.0, 0.3, 30.0, 11.0), 0.0, 3.2, 21, off_path)
	CragFlora.meadow(stage, Rect2(-15.0, -20.5, 30.0, 14.4), 1.8, 4.0, 22, off_path)
	CragFlora.meadow(stage, Rect2(-14.0, -5.0, 10.6, 0.9), 0.0, 9.0, 23, Callable(), 0.45) # 墙脚
	CragFlora.meadow(stage, Rect2(3.4, -5.0, 10.6, 0.9), 0.0, 9.0, 24, Callable(), 0.45)
	for g: Array in [[Vector3(0.0, -0.25, 3.5), Vector3(36.0, 0.5, 19.0)], [Vector3(0.0, 1.54, -13.45), Vector3(36.0, 0.5, 15.8)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = g[1]
		mi.mesh = bm
		mi.position = g[0]
		mi.material_override = ground
		stage.add_child(mi)
	for t: Array in [["fol_pine_gnarled.glb", Vector3(-9.6, 0.0, -2.2)], ["fol_fir_spire.glb", Vector3(11.5, 1.8, -9.0)], ["fol_pine_tall.glb", Vector3(-13.0, 1.8, -9.0)], ["fol_bush_sprawl.glb", Vector3(5.2, 0.0, -4.2)], ["fol_wildflower_white.glb", Vector3(4.4, 0.0, -2.6)], ["fol_fern_broad.glb", Vector3(-4.6, 0.0, -4.0)], ["fol_fir_slender.glb", Vector3(8.2, 0.0, -2.6)]]:
		GlbLoader.instantiate_glb(t[0], stage, t[1])
	return {"stage": stage, "body": body, "steps": steps, "kit": kit}


static func run(main_node: Node3D) -> void:
	var tree := main_node.get_tree()
	await tree.process_frame
	var fails: Array[String] = []
	var passed := [0]
	var check := func(ok: bool, label: String, detail: String) -> void:
		if ok:
			passed[0] += 1
			print("[MOUNTAIN_KIT_OK] %s %s" % [label, detail])
		else:
			fails.append(label)
			print("[MOUNTAIN_KIT_FAIL] %s %s" % [label, detail])
	for p: String in PARTS:
		var m := MountainKit.part_mesh(p)
		var bottom := m.get_aabb().position.y if m != null else 99.0
		var ok := m != null and m.surface_get_material(0) is ShaderMaterial
		check.call(ok and (bottom < -0.4 if p.contains("Cliff") or p.contains("Boulder") else absf(bottom + (0.12 if p.contains("Slab") or p.contains("Bar") else 0.0)) < 0.04), "part_" + p, "bottom=%.3f" % bottom)
	var ctx := build_stage(main_node)
	var stage: Node3D = ctx["stage"]
	await tree.physics_frame
	await tree.physics_frame
	check.call(int(ctx["steps"]) == 12, "step_count", str(ctx["steps"]))
	# 走路高度要落在踏面附近：每级踏面中点误差不超过半级
	var worst := 0.0
	var tread := 5.3 / 12.0
	for i in range(12):
		var z := -(float(i) + 0.5) * tread
		worst = maxf(worst, absf(MountainKit.stairs_height(z, 0.0, 0.0, -5.3, 1.8) - float(i + 1) * 0.15))
	check.call(worst < 0.03, "walk_height_on_treads", "worst=%.3f" % worst)
	check.call(absf(MountainKit.stairs_height(-5.3, 0.0, 0.0, -5.3, 1.8) - 1.8) < 0.001 and MountainKit.stairs_height(1.0, 0.0, 0.0, -5.3, 1.8) == 0.0, "walk_height_ends", "")
	# 石栏挡得住、台阶中间走得通
	var space := main_node.get_world_3d().direct_space_state
	var hit := func(a: Vector3, b: Vector3) -> bool:
		var off := Vector3(0.0, STAGE_Y, 0.0)
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(a + off, b + off)).is_empty()
	check.call(hit.call(Vector3(6.0, 2.3, -8.0), Vector3(6.0, 2.3, -3.0)), "rail_blocks", "")
	check.call(hit.call(Vector3(0.0, 1.6, -2.6), Vector3(4.5, 1.6, -2.6)), "stair_rail_blocks", "")
	check.call(hit.call(Vector3(6.0, 0.7, -2.0), Vector3(6.0, 0.7, -8.0)), "wall_blocks", "")
	check.call(not hit.call(Vector3(0.0, 0.8, 2.0), Vector3(0.0, 2.6, -8.0)), "stairs_open", "")
	check.call(hit.call(Vector3(2.0, 0.3, -1.0), Vector3(2.7, 0.3, -1.0)), "stair_cheek_blocks", "")
	# 石栏：任何长度的柱距都不超过栏板够得到的 1.74 米
	var kit: MountainKit = ctx["kit"]
	var widest := 0.0
	for len_m: float in [1.0, 2.55, 3.4, 9.4, 13.0]:
		kit.batches.clear()
		kit.rail(Vector3.ZERO, Vector3(len_m, 0.0, 0.0))
		widest = maxf(widest, len_m / float((kit.batches["WK_Panel"] as Array).size()))
	kit.batches.clear()
	check.call(widest <= MountainKit.RAIL_PITCH * 1.011, "rail_no_gap", "widest pitch %.2f" % widest)
	# 材质：全局只有一份、不进 GLB 全局表、不带翠湖的防雪范围
	var shared := kit.world_materials().size() # 翠湖也用这套石料，开局就登记了自己的几种颜色
	var again := MountainKit.new(stage)
	var own := true
	for m in kit.world_materials():
		own = own and not GlbLoader.get_world_materials().has(m) and (m.get_shader_parameter("shelter_min") as Vector3).x > 900.0
	check.call(own and again.wall_mat == kit.wall_mat and shared >= 4 and kit.world_materials().size() == shared, "materials_shared_and_region_owned", "%d materials" % kit.world_materials().size())
	# 山地草木：每块石头都长了草，根都在石头上，路上不长草
	var bare: Array[String] = []
	var stray := 0
	var total := 0
	for n in stage.find_children("CragFlora*", "MultiMeshInstance3D", true, false):
		var pts: PackedVector3Array = n.get_meta(CragFlora.ROOTS_META)
		var box := (n.get_parent() as MeshInstance3D).get_aabb().grow(0.12)
		total += pts.size()
		if pts.size() < (5 if String(n.get_parent().name).contains("Boulder") else 40):
			bare.append("%s %d" % [n.get_parent().name, pts.size()])
		for p in pts:
			# 垂草的原点在格底，往上一格才是挂点
			if not box.has_point(p) and not box.has_point(p + Vector3(0.0, CragFlora.CELL_M, 0.0)):
				stray += 1
	check.call(total > 0 and bare.is_empty() and stray == 0, "crag_flora_on_rocks", "%d tufts, bare=%s stray=%d" % [total, bare, stray])
	var on_path := func(p: Vector2) -> bool: return absf(p.x) < 1.0
	var field := CragFlora.meadow(stage, Rect2(-4.0, -4.0, 8.0, 8.0), 0.0, 4.0, 5, on_path)
	var roots: PackedVector3Array = field.get_meta(CragFlora.ROOTS_META)
	var trespass := 0
	for p in roots:
		trespass += 1 if absf(p.x) < 1.0 else 0
	check.call(roots.size() > 150 and trespass == 0, "meadow_keeps_path_clear", "%d tufts" % roots.size())
	check.call(kit.wall_mat.get_shader_parameter("albedo_tex") is Texture2D and kit.wall_mat.get_shader_parameter("normal_tex") is Texture2D, "wall_brick_texture_present", "")
	# 像素密度
	var density := PixelDensityAudit.collect(stage)
	var bad: Array[String] = []
	var seen := 0
	for k: String in density:
		if k.begins_with("wd_kit"):
			seen += 1
	for p: String in PARTS:
		var r := _texel_size(MountainKit.part_mesh(p))
		if r.x < 0.0150 or r.y > 0.0200:
			bad.append("%s %.4f..%.4f" % [p, r.x, r.y])
	check.call(bad.is_empty(), "texel_size_0.0175", "%s audit_seen=%d" % [str(bad), seen])
	stage.queue_free()
	if fails.is_empty():
		print("[MOUNTAIN_KIT_VERIFY_PASS] All %d checks passed!" % passed[0])
		tree.quit(0)
	else:
		print("[MOUNTAIN_KIT_VERIFY_FAIL] %s" % str(fails))
		tree.quit(1)


## 按面积加权取中位的贴图像素边长（米），倒角小面不影响结果；返回（各材质最小, 最大）
static func _texel_size(mesh: ArrayMesh) -> Vector2:
	var lo := 9.0
	var hi := 0.0
	for s in range(mesh.get_surface_count()):
		# 按材质里那张贴图的实际尺寸算；没贴图直接判不合格
		var mat := mesh.surface_get_material(s) as ShaderMaterial
		var tex_v: Variant = mat.get_shader_parameter("albedo_tex") if mat != null else null
		if not tex_v is Texture2D:
			return Vector2(0.0, 9.0)
		var texels := float((tex_v as Texture2D).get_width() * (tex_v as Texture2D).get_height())
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var sizes: Array[Vector2] = []
		var total := 0.0
		for t in range(0, idx.size(), 3):
			var area := (v[idx[t + 1]] - v[idx[t]]).cross(v[idx[t + 2]] - v[idx[t]]).length()
			var tex := absf((uv[idx[t + 1]] - uv[idx[t]]).cross(uv[idx[t + 2]] - uv[idx[t]])) * texels
			if tex > 1.0:
				sizes.append(Vector2(sqrt(area / tex), area))
				total += area
		sizes.sort()
		var mid := 0.0
		var acc := 0.0
		for e in sizes:
			acc += e.y
			if acc >= total * 0.5:
				mid = e.x
				break
		lo = minf(lo, mid)
		hi = maxf(hi, mid)
	return Vector2(lo, hi)


static func capture(main_node: Node3D, out_path: String, view: String) -> void:
	var tree := main_node.get_tree()
	var art := view in ["court", "herbs", "vista", "drill", "qingxu", "shen"]
	if art:
		var stage := Node3D.new()
		stage.position.y = STAGE_Y
		main_node.add_child(stage)
		var kit := MountainKit.new(stage)
		if view == "vista":
			WudangArtStage.build_lookout(stage, kit)
		else:
			WudangArtStage.build(stage, kit, not view in ["drill", "qingxu", "shen"])
			if view in ["drill", "qingxu", "shen"]:
				WudangArtStage.add_people(stage, view)
		kit.commit()
		(main_node.atmosphere_system as AtmosphereSystem).register_region_materials(kit.world_materials(), [] as Array[ShaderMaterial])
		WudangArtStage.backdrop(stage, -4.0, -46.0)
	else:
		build_stage(main_node)
	for c in main_node.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var atmo: AtmosphereSystem = main_node.atmosphere_system
	atmo.set_season(AtmosphereSystem.Season.SUMMER, true)
	atmo.set_weather(AtmosphereSystem.Weather.CLEAR, true)
	atmo.set_dusk(false, true)
	atmo.set_process(false)
	var env: Environment = main_node.world_env.environment
	env.fog_enabled = false
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.74, 0.79, 0.76)
	var cam: Camera3D = main_node.camera
	main_node.set_process(false)
	# 和默认跟随镜头同一套数：22.8 m、俯角 19°、FOV 26
	var look := Vector3(0.0, STAGE_Y + 1.1, 1.0) if view == "stairs" else Vector3(-4.0, STAGE_Y + 2.9, -7.4)
	var p := deg_to_rad(19.0)
	match view:
		"court":
			look = Vector3(0.0, STAGE_Y + 1.1, -2.6)
		"drill":
			look = Vector3(0.0, STAGE_Y + 1.1, -0.6)
		"qingxu", "shen":
			look = Vector3(0.0, STAGE_Y + 0.9, 2.6)
		"herbs":
			look = Vector3(4.4, STAGE_Y + 1.1, 1.2)
		"vista":
			look = Vector3(0.0, STAGE_Y + 2.2, -3.0)
			p = deg_to_rad(8.0)
	cam.fov = 15.0 if view in ["qingxu", "shen"] else 26.0
	cam.global_position = look + Vector3(0.0, sin(p), cos(p)) * 22.8
	cam.look_at(look, Vector3.UP)
	main_node.player.visible = not view in ["drill", "qingxu", "shen"]
	main_node.player.set_physics_process(false)
	main_node.player.set_process(false)
	main_node.player.set_pose((Vector3(look.x + (1.6 if art else 0.0), STAGE_Y, look.z + (3.0 if art else 0.0)) if art else look - Vector3(0.0, 1.1, 0.0)), 3, 0)
	if art:
		main_node.player.global_position.y = STAGE_Y # set_pose 会按翠湖的地面重算高度
	for _i in range(20):
		await tree.process_frame
	await RenderingServer.frame_post_draw
	main_node.get_viewport().get_texture().get_image().save_png(out_path)
	print("[MOUNTAIN_KIT_CAPTURE_OK] " + out_path)
	tree.quit(0)
