class_name ArchitectureBuilder
extends RefCounted


static func _merge_mats(dst: Dictionary, src: Dictionary) -> void:
	for key in ["lattice_mats", "lantern_mats", "plaque_mats"]:
		var arr_dst: Array = dst[key]
		for m in src[key]:
			if not arr_dst.has(m):
				arr_dst.append(m)


static func build(parent: Node3D) -> Dictionary:
	var result := {
		"boat": null,
		"lantern_pivots": [] as Array[Node3D],
		"lantern_lights": [] as Array[OmniLight3D],
		"interior_light": null,
		"lattice_mats": [] as Array[StandardMaterial3D],
		"lantern_mats": [] as Array[StandardMaterial3D],
		"plaque_mats": [] as Array[StandardMaterial3D],
	}

	var arch_root := Node3D.new()
	arch_root.name = "Architecture"
	parent.add_child(arch_root)

	# 1. Teahouse (翠湖小筑主建筑)
	var th_res := GlbLoader.instantiate_glb(
		"teahouse.glb",
		arch_root,
		Vector3(4.2, 0.71, -1.4),
		Vector3.ZERO,
		Vector3.ONE,
		"Teahouse"
	)
	_merge_mats(result, th_res)
	var th_node := th_res["node"] as Node3D
	if th_node != null:
		_attach_teahouse_lights(th_node, result)

	# 2. Stone Arch Bridge (石拱桥)
	var br_res := GlbLoader.instantiate_glb(
		"stone_arch_bridge.glb",
		arch_root,
		Vector3(-3.2, 0.0, 1.6),
		Vector3.ZERO,
		Vector3.ONE,
		"StoneArchBridge"
	)
	_merge_mats(result, br_res)

	# 3. Waterside Dock & Pier (亲水木平台与木栈桥 + PierLantern)
	var dock_res := GlbLoader.instantiate_glb(
		"waterside_dock_pier.glb",
		arch_root,
		Vector3(4.2, 0.0, 1.4),
		Vector3.ZERO,
		Vector3.ONE,
		"WatersideDockPier"
	)
	_merge_mats(result, dock_res)
	var dock_node := dock_res["node"] as Node3D
	if dock_node != null:
		_attach_pier_lantern_light(dock_node, result)

	# 4. Moored Wooden Boat (系泊木舟)
	var boat_res := GlbLoader.instantiate_glb(
		"wooden_boat.glb",
		arch_root,
		Vector3(3.45, 0.05, 4.15),
		Vector3(0, -24, 0),
		Vector3.ONE,
		"WoodenBoat"
	)
	_merge_mats(result, boat_res)
	result["boat"] = boat_res["node"]

	# 5. Props: Fences, Crates, Barrels
	_build_props(arch_root, result)

	return result


static func _attach_teahouse_lights(th_node: Node3D, result: Dictionary) -> void:
	# Hang warm OmniLight3D on each named Lantern_0..3 inside teahouse.glb
	# and wrap each eaves lantern in a top-hook pivot for physically accurate wind pendulum sway
	for idx in range(4):
		var lname := "Lantern_%d" % idx
		var lantern := th_node.find_child(lname, true, false) as Node3D
		var light := OmniLight3D.new()
		light.name = "LanternLight_%d" % idx
		light.light_color = Color(1.0, 0.48, 0.16)
		light.light_energy = 2.4
		light.omni_range = 6.2
		light.omni_attenuation = 1.35
		light.shadow_enabled = false
		if lantern != null:
			var top_y := 0.85
			if lantern is MeshInstance3D and (lantern as MeshInstance3D).mesh != null:
				var aabb := (lantern as MeshInstance3D).mesh.get_aabb()
				top_y = maxf(0.25, aabb.position.y + aabb.size.y)
			var l_parent := lantern.get_parent()
			if l_parent != null:
				var pivot := Node3D.new()
				pivot.name = "LanternPivot_%d" % idx
				pivot.position = lantern.position + Vector3(0.0, top_y, 0.0)
				pivot.rotation = lantern.rotation
				pivot.scale = lantern.scale
				l_parent.add_child(pivot)
				l_parent.remove_child(lantern)
				pivot.add_child(lantern)
				lantern.position = Vector3(0.0, -top_y, 0.0)
				lantern.rotation = Vector3.ZERO
				lantern.scale = Vector3.ONE
				result["lantern_pivots"].append(pivot)
			light.position = Vector3(0.0, -0.02, 0.0)
			lantern.add_child(light)
		else:
			push_warning("ArchitectureBuilder: %s not found in teahouse.glb" % lname)
			th_node.add_child(light)
		result["lantern_lights"].append(light)

	# Warm interior light inside the open double-door tea room
	var interior_light := OmniLight3D.new()
	interior_light.name = "InteriorWarmLight"
	interior_light.position = Vector3(0.0, 1.95, 0.05)
	interior_light.light_color = Color(1.0, 0.72, 0.34)
	interior_light.light_energy = 2.2
	interior_light.omni_range = 6.2
	interior_light.omni_attenuation = 1.2
	interior_light.shadow_enabled = false
	th_node.add_child(interior_light)
	result["interior_light"] = interior_light


static func _attach_pier_lantern_light(dock_node: Node3D, result: Dictionary) -> void:
	var pier_lantern := dock_node.find_child("PierLantern", true, false) as Node3D
	var pier_light := OmniLight3D.new()
	pier_light.name = "PierLanternLight"
	pier_light.light_color = Color(1.0, 0.62, 0.22)
	pier_light.light_energy = 2.5
	pier_light.omni_range = 5.5
	pier_light.omni_attenuation = 1.4
	pier_light.shadow_enabled = false
	if pier_lantern != null:
		pier_light.position = Vector3(0.0, 0.24, 0.0)
		pier_lantern.add_child(pier_light)
	else:
		push_warning("ArchitectureBuilder: PierLantern not found in waterside_dock_pier.glb")
		pier_light.position = Vector3(1.76, 0.96, 3.74)
		dock_node.add_child(pier_light)
	result["lantern_lights"].append(pier_light)


static func _build_props(arch_root: Node3D, result: Dictionary) -> void:
	var props := Node3D.new()
	props.name = "PropsAndFences"
	arch_root.add_child(props)

	# Left bank wooden fences along cobblestone path (grounded at y=0.65)
	var fence_configs := [
		[Vector3(-11.45, 0.65, 4.95), Vector3(0, -19, 0), "FenceBankFL_0"],
		[Vector3(-10.00, 0.65, 4.45), Vector3(0, -19, 0), "FenceBankFL_1"],
		[Vector3(-8.55, 0.65, 3.95), Vector3(0, -19, 0), "FenceBankFL_2"],
		[Vector3(-10.65, 0.65, 1.53), Vector3(0, -9, 0), "FenceBankBL_0"],
		[Vector3(-9.18, 0.65, 1.30), Vector3(0, -9, 0), "FenceBankBL_1"],
		[Vector3(-7.72, 0.65, 1.07), Vector3(0, -9, 0), "FenceBankBL_2"],
		# Island back-left fence behind swordsman
		[Vector3(0.30, 0.71, 0.12), Vector3(0, 4, 0), "FenceIsland_0"],
	]
	for cfg in fence_configs:
		var r := GlbLoader.instantiate_glb("prop_fence_seg.glb", props, cfg[0], cfg[1], Vector3.ONE, cfg[2])
		_merge_mats(result, r)

	# Crates (island back-left stack + right deck stack)
	var crate_configs := [
		[Vector3(0.58, 0.71, 0.42), Vector3(0, 14, 0), Vector3(0.96, 0.96, 0.96), "CrateIsland_0"],
		[Vector3(0.58, 1.19, 0.42), Vector3(0, -18, 0), Vector3(0.76, 0.76, 0.76), "CrateIsland_1"],
		[Vector3(6.88, 0.75, 1.48), Vector3(0, 8, 0), Vector3(1.04, 1.00, 1.04), "CrateDeckR_0"],
		[Vector3(6.36, 0.75, 1.68), Vector3(0, -14, 0), Vector3(0.84, 0.84, 0.84), "CrateDeckR_1"],
		[Vector3(6.86, 1.25, 1.50), Vector3(0, 22, 0), Vector3(0.76, 0.76, 0.76), "CrateDeckR_2"],
	]
	for cfg in crate_configs:
		var r := GlbLoader.instantiate_glb("prop_crate.glb", props, cfg[0], cfg[1], cfg[2], cfg[3])
		_merge_mats(result, r)

	# Barrels (left deck nudged toward front railing for clear entry->steps corridor & right deck)
	var barrel_configs := [
		[Vector3(2.25, 0.75, 2.06), Vector3(0, 20, 0), Vector3.ONE, "BarrelDeckL"],
		[Vector3(7.18, 0.75, 2.02), Vector3(0, 15, 0), Vector3(0.92, 0.94, 0.92), "BarrelDeckR"],
	]
	for cfg in barrel_configs:
		var r := GlbLoader.instantiate_glb("prop_barrel.glb", props, cfg[0], cfg[1], cfg[2], cfg[3])
		_merge_mats(result, r)
