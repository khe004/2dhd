"""Render multi-angle Cycles Metal studio preview collage for 03_dock_boat GLBs."""

import math
import os
import sys

if "--compose-only" not in sys.argv:
    import bpy
    from mathutils import Euler, Vector

EXPORTS_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "exports")
HERE = os.path.dirname(os.path.abspath(__file__))
TMP_DIR = os.path.join(HERE, "_preview_tmp")
FINAL_JPG = os.path.join(EXPORTS_DIR, "..", "previews", "03_dock_boat_preview.jpg")
os.makedirs(TMP_DIR, exist_ok=True)
os.makedirs(os.path.dirname(FINAL_JPG), exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def configure_cycles_metal(scene, width=960, height=540, samples=48):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "GPU"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "METAL"
    prefs.get_devices()
    has_metal = False
    for dev in prefs.devices:
        dev.use = dev.type == "METAL"
        if dev.type == "METAL":
            has_metal = True
    if not has_metal:
        scene.cycles.device = "CPU"

    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_input_passes = "RGB_ALBEDO_NORMAL"
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.cycles.sample_clamp_indirect = 8.0

    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.media_type = "IMAGE"
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"


def setup_studio_world_and_lights():
    scene = bpy.context.scene
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.76, 0.78, 0.80, 1.0)
        bg.inputs["Strength"].default_value = 0.65

    # Warm golden sun (matching Cuihu Teahouse afternoon sun)
    sun_data = bpy.data.lights.new("SunKey", type="SUN")
    sun_data.energy = 3.2
    sun_data.color = (1.0, 0.94, 0.84)
    sun_data.angle = math.radians(3.5)
    sun = bpy.data.objects.new("SunKey", sun_data)
    bpy.context.collection.objects.link(sun)
    sun.rotation_euler = Euler((math.radians(48), math.radians(-22), math.radians(-35)), "XYZ")

    # Cool sky fill area light
    fill_data = bpy.data.lights.new("SkyFill", type="AREA")
    fill_data.energy = 180.0
    fill_data.color = (0.78, 0.88, 1.0)
    fill_data.size = 10.0
    fill = bpy.data.objects.new("SkyFill", fill_data)
    bpy.context.collection.objects.link(fill)
    fill.location = (-5.0, -5.0, 7.0)
    direction = Vector((1.0, -1.0, 0.5)) - fill.location
    fill.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def point_camera(cam_obj, pos, target, lens_mm=45.0):
    cam_obj.location = Vector(pos)
    direction = Vector(target) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam_obj.data.lens = lens_mm
    cam_obj.data.clip_start = 0.05
    cam_obj.data.clip_end = 100.0


def import_glb_as_group(filename, offset=(0, 0, 0), rot_z_deg=0.0):
    path = os.path.join(EXPORTS_DIR, filename)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    added = [o for o in bpy.data.objects if o not in before]
    # Enforce Closest texture interpolation on imported materials for crisp render
    for o in added:
        if o.type == "MESH":
            for slot in o.material_slots:
                if slot.material and slot.material.node_tree:
                    for n in slot.material.node_tree.nodes:
                        if n.type == "TEX_IMAGE":
                            n.interpolation = "Closest"
    root = bpy.data.objects.new(filename + "_Root", None)
    bpy.context.collection.objects.link(root)
    root.location = Vector(offset)
    root.rotation_euler = Euler((0.0, 0.0, math.radians(rot_z_deg)), "XYZ")
    for o in added:
        if o.parent is None:
            o.parent = root
    return root


def add_ground_plane(name, z, color, roughness=0.7, alpha=1.0, size=24.0):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, z))
    plane = bpy.context.active_object
    plane.name = name
    mat = bpy.data.materials.new(name + "_Mat")
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.surface_render_method = "BLENDED"
    plane.data.materials.append(mat)
    return plane


def render_assembly_views():
    """Render Panel 1 (3/4 Hero assembly) & Panel 2 (Front waterline view)."""
    clear_scene()
    configure_cycles_metal(bpy.context.scene, width=960, height=540, samples=48)
    setup_studio_world_and_lights()

    # Place dock at its local origin (0,0,0) which corresponds to world (4.2, 0.0, 1.4)
    import_glb_as_group("waterside_dock_pier.glb", offset=(0.0, 0.0, 0.0))
    # Boat world (3.45, 0.05, 4.15) relative to dock world (4.2, 0.0, 1.4) -> Blender (-0.75, -2.75, 0.05), yaw -24 deg
    import_glb_as_group("wooden_boat.glb", offset=(-0.75, -2.75, 0.05), rot_z_deg=-24.0)
    # Props placed on deck for contextual preview
    import_glb_as_group("prop_crate.glb", offset=(2.68, -0.08, 0.75), rot_z_deg=8.0)
    import_glb_as_group("prop_crate.glb", offset=(2.20, -0.28, 0.75), rot_z_deg=-14.0)
    import_glb_as_group("prop_crate.glb", offset=(2.65, -0.10, 1.25), rot_z_deg=22.0)
    import_glb_as_group("prop_barrel.glb", offset=(-1.78, -0.45, 0.75), rot_z_deg=0.0)
    import_glb_as_group("prop_barrel.glb", offset=(2.95, -0.62, 0.75), rot_z_deg=35.0)
    # Fence behind left wing
    import_glb_as_group("prop_fence_seg.glb", offset=(-3.65, 1.25, 0.72), rot_z_deg=0.0)

    # Warm point light inside PierLantern at local (1.76, -3.74, 0.94)
    pl_data = bpy.data.lights.new("PierLanternPoint", type="POINT")
    pl_data.energy = 35.0
    pl_data.color = (1.0, 0.68, 0.28)
    pl_data.shadow_soft_size = 0.08
    pl = bpy.data.objects.new("PierLanternPoint", pl_data)
    bpy.context.collection.objects.link(pl)
    pl.location = (1.76, -3.74, 0.94)

    # Subtle translucent emerald water plane at Z=0 + studio pond bed at Z=-1.15
    add_ground_plane("PondBed", z=-1.15, color=(0.14, 0.24, 0.22), roughness=0.95)
    add_ground_plane("WaterPlane", z=0.0, color=(0.08, 0.34, 0.33), roughness=0.12, alpha=0.62)

    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    # Panel 1: 3/4 Elevated Cuihu Teahouse Main Camera Perspective
    point_camera(cam, pos=(-4.6, -9.2, 5.4), target=(0.55, -1.2, 0.55), lens_mm=42.0)
    bpy.context.scene.render.filepath = os.path.join(TMP_DIR, "panel1_hero_34.png")
    bpy.ops.render.render(write_still=True)

    # Panel 2: Front Eye-Level View showing pilings, mossy waterline, pier & boat profile
    point_camera(cam, pos=(0.4, -9.6, 1.45), target=(0.45, -1.6, 0.35), lens_mm=42.0)
    bpy.context.scene.render.filepath = os.path.join(TMP_DIR, "panel2_front.png")
    bpy.ops.render.render(write_still=True)


def render_detail_views():
    """Render Panel 3 (Boat + PierLantern close-up) & Panel 4 (Props kit close-up)."""
    # Panel 3: Boat + PierLantern close-up (water at Z=0, pier top at Z=0.72 natural height)
    clear_scene()
    configure_cycles_metal(bpy.context.scene, width=960, height=540, samples=48)
    setup_studio_world_and_lights()
    add_ground_plane("StudioFloor", z=-1.15, color=(0.14, 0.24, 0.22), roughness=0.90)
    add_ground_plane("WaterLineRef", z=0.0, color=(0.09, 0.35, 0.34), roughness=0.14, alpha=0.58)

    import_glb_as_group("wooden_boat.glb", offset=(-0.95, -0.55, 0.05), rot_z_deg=-26.0)
    import_glb_as_group("waterside_dock_pier.glb", offset=(-0.65, 3.55, 0.0), rot_z_deg=0.0)

    pl_data = bpy.data.lights.new("PierLanternPoint", type="POINT")
    pl_data.energy = 32.0
    pl_data.color = (1.0, 0.68, 0.28)
    pl_data.shadow_soft_size = 0.08
    pl = bpy.data.objects.new("PierLanternPoint", pl_data)
    bpy.context.collection.objects.link(pl)
    pl.location = (1.76 - 0.65, -3.74 + 3.55, 0.94)

    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    # Focus tightly on full wooden boat interior + pier lantern on pier corner
    point_camera(cam, pos=(-2.75, -3.25, 2.25), target=(0.05, -0.35, 0.42), lens_mm=44.0)
    bpy.context.scene.render.filepath = os.path.join(TMP_DIR, "panel3_boat_detail.png")
    bpy.ops.render.render(write_still=True)

    # Panel 4: Props kit studio lineup (crate, barrel, fence_seg) grounded at Z=0
    clear_scene()
    configure_cycles_metal(bpy.context.scene, width=960, height=540, samples=48)
    setup_studio_world_and_lights()
    add_ground_plane("StudioFloor", z=0.0, color=(0.62, 0.64, 0.66), roughness=0.80)

    import_glb_as_group("prop_crate.glb", offset=(-0.82, -0.35, 0.0), rot_z_deg=24.0)
    import_glb_as_group("prop_barrel.glb", offset=(-0.15, -0.45, 0.0), rot_z_deg=15.0)
    import_glb_as_group("prop_fence_seg.glb", offset=(0.75, 0.10, 0.0), rot_z_deg=-18.0)

    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    point_camera(cam, pos=(0.15, -3.0, 1.35), target=(0.05, -0.15, 0.28), lens_mm=50.0)
    bpy.context.scene.render.filepath = os.path.join(TMP_DIR, "panel4_props.png")
    bpy.ops.render.render(write_still=True)


def compose_collage():
    from PIL import Image, ImageDraw
    panels = [
        ("panel1_hero_34.png", "3/4 Hero View (Deck + Pier + Boat)"),
        ("panel2_front.png", "Front Waterline & Pilings View"),
        ("panel3_boat_detail.png", "Boat Interior & PierLantern Close-Up"),
        ("panel4_props.png", "Reusable Props Kit (Crate / Barrel / Fence)"),
    ]
    pw, ph = 960, 540
    pad = 12
    canvas = Image.new("RGB", (pw * 2 + pad * 3, ph * 2 + pad * 3), (28, 30, 34))
    draw = ImageDraw.Draw(canvas)

    coords = [
        (pad, pad),
        (pad * 2 + pw, pad),
        (pad, pad * 2 + ph),
        (pad * 2 + pw, pad * 2 + ph),
    ]
    for (fname, label), (x, y) in zip(panels, coords):
        im = Image.open(os.path.join(TMP_DIR, fname)).convert("RGB")
        if im.size != (pw, ph):
            im = im.resize((pw, ph), Image.Resampling.LANCZOS)
        canvas.paste(im, (x, y))
        draw.rectangle([x + 8, y + 8, x + 390, y + 32], fill=(20, 22, 26))
        draw.text((x + 16, y + 14), label, fill=(240, 232, 210))

    # Save under 500 KB
    for q in (88, 82, 76):
        canvas.save(FINAL_JPG, format="JPEG", quality=q, optimize=True)
        sz = os.path.getsize(FINAL_JPG)
        if sz < 480 * 1024:
            break
    print(f"[COLLAGE] Wrote {FINAL_JPG} ({os.path.getsize(FINAL_JPG)/1024.0:.1f} KB)")


if __name__ == "__main__":
    if "--compose-only" in sys.argv:
        compose_collage()
    elif "--details-only" in sys.argv:
        render_detail_views()
    else:
        render_assembly_views()
        render_detail_views()
        compose_collage()
