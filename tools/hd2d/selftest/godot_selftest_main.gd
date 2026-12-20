## HD-2D 工具包自测场景：run_selftest.sh 把它复制成临时 Godot 工程的 main.gd，
## 验证 tools/hd2d/godot/ 下的相机、倒影、密度审计、门禁模板和精灵着色器。
extends Node3D

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var g := VerifyGate.new("TOOLS", "toolkit checks")
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	var player := Node3D.new(); add_child(player); player.position = Vector3(1, 0.7, 2)
	var rig := HD2DCameraRig.new(); add_child(rig)
	rig.camera = cam; rig.follow_target = player
	rig.update(0.016)
	var look := player.position + Vector3(0, 1.1, 0)
	g.check_near(cam.position.distance_to(look), 14.0, 0.01, "follow_distance")
	var d := cam.position - look
	g.check_near(rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())), 11.0, 0.05, "follow_pitch")
	rig.enter_cinematic(Vector3(0, 0, 0), 0.0, true)
	for i in 120: rig.update(0.016)
	g.check(cam.position.y >= 2.24 and cam.position.y <= 2.66, "cine_cam_height", "%.2f" % cam.position.y)
	rig.exit_cinematic()
	for i in 120: rig.update(0.016)
	g.check(not rig.is_cinematic(), "cine_exit")
	rig.shake(0.2, 0.3, Vector3.RIGHT); rig.update(0.016)
	g.check(cam.attributes is CameraAttributesPractical, "dof_attrs")
	# pixel density: 1m quad with 57px texture -> ~0.0175
	var mi := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.12, 1.12); mi.mesh = q
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8); var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new(); m.albedo_texture = tex; m.resource_name = "test_mat"; mi.material_override = m
	add_child(mi)
	var rep := PixelDensityAudit.collect(self)
	var key: String = rep.keys()[0] if rep.size() > 0 else ""
	g.check(rep.size() == 1 and absf(float(rep[key]["m_per_px"]) - 0.0175) < 0.0005, "density_measure", str(rep))
	g.check(PixelDensityAudit.out_of_range(rep).is_empty(), "density_in_range")
	var refl := HD2DPlanarReflection.new(); add_child(refl)
	var sm := ShaderMaterial.new()
	refl.setup(sm, cam)
	refl.sync_camera(cam)
	g.check_near(refl.reflection_camera.global_position.y, -cam.global_position.y, 0.001, "mirror_y")
	g.check(refl.reflection_camera.global_transform.basis.determinant() > 0.99, "mirror_det_positive")
	var sh := load("res://hd2d/pixel_sprite_normal.gdshader") as Shader
	g.check(sh != null and sh.code.contains("hit_flash"), "sprite_shader_loads")
	g.finish(get_tree())
