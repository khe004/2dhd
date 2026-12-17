#!/usr/bin/env python3
"""Render clean Cycles Metal multi-view studio previews of all 5 exported 04_nature GLBs."""

import math
import os
import bpy
from mathutils import Vector

EXPORT_DIR = "/Users/kaihe/projects/2dhd/assets_build/exports"
TMP_RENDERS = "/Users/kaihe/projects/2dhd/assets_build/04_nature/renders_tmp"
os.makedirs(TMP_RENDERS, exist_ok=True)


def configure_cycles_metal(scene, width=640, height=480, samples=36):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "GPU"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "METAL"
    prefs.get_devices()
    has_metal = False
    for dev in prefs.devices:
        dev.use = (dev.type == "METAL")
        if dev.type == "METAL":
            has_metal = True
    if not has_metal:
        scene.cycles.device = "CPU"

    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.04
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_input_passes = "RGB_ALBEDO_NORMAL"
    scene.cycles.transparent_max_bounces = 12
    scene.cycles.max_bounces = 6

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
    bg.inputs["Color"].default_value = (0.76, 0.79, 0.80, 1.0)
    bg.inputs["Strength"].default_value = 0.65

    # Warm sunlit key (top-left-front, matching Cuihu Teahouse sun beam direction)
    key_data = bpy.data.lights.new("KeySun", type="SUN")
    key_data.energy = 3.2
    key_data.color = (1.0, 0.94, 0.82)
    key_data.angle = math.radians(3.5)
    key_obj = bpy.data.objects.new("KeySun", key_data)
    scene.collection.objects.link(key_obj)
    key_obj.rotation_euler = (math.radians(52), math.radians(14), math.radians(-38))

    # Cool sky fill from opposite side
    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 120.0
    fill_data.size = 10.0
    fill_data.color = (0.78, 0.88, 1.0)
    fill_obj = bpy.data.objects.new("FillLight", fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (8.0, -8.0, 6.0)
    direction = Vector((0, 0, 2.0)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Subtle neutral ground catcher plane at Z=0
    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0.0, 0.0, -0.002))
    gnd = bpy.context.active_object
    gnd.name = "StudioGround"
    gmat = bpy.data.materials.new("StudioGroundMat")
    bsdf = next(n for n in gmat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.64, 0.66, 0.64, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.95
    gnd.data.materials.append(gmat)


def fix_imported_samplers():
    """Ensure Closest interpolation & double-sided alpha cutout in Cycles after GLB re-import."""
    for mat in bpy.data.materials:
        if not mat.node_tree:
            continue
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE":
                node.interpolation = "Closest"


def compute_scene_bounds():
    depsgraph = bpy.context.evaluated_depsgraph_get()
    pts = []
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or obj.name == "StudioGround":
            continue
        cols = [c.name for c in obj.users_collection]
        if cols and all(c == "glTF_not_exported" for c in cols):
            continue
        ev = obj.evaluated_get(depsgraph)
        me = ev.to_mesh()
        for v in me.vertices:
            pts.append(obj.matrix_world @ v.co)
        ev.to_mesh_clear()
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    zs = [p.z for p in pts]
    bmin = Vector((min(xs), min(ys), min(zs)))
    bmax = Vector((max(xs), max(ys), max(zs)))
    return bmin, bmax


def render_camera_shot(cam_obj, loc: Vector, target: Vector, lens: float, out_name: str):
    cam_obj.location = loc
    cam_obj.data.lens = lens
    direction = target - loc
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = os.path.join(TMP_RENDERS, out_name)
    bpy.ops.render.render(write_still=True)


def render_asset_views(glb_name: str, shots):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(EXPORT_DIR, glb_name))
    fix_imported_samplers()
    setup_studio_world_and_lights()
    configure_cycles_metal(bpy.context.scene, width=640, height=480, samples=36)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    bmin, bmax = compute_scene_bounds()
    center = (bmin + bmax) * 0.5
    size = bmax - bmin
    radius = max(size.x, size.y, size.z)

    for suffix, dir_vec, dist_mult, target_off, lens in shots:
        target = center + Vector(target_off)
        d = Vector(dir_vec).normalized()
        loc = target + d * (radius * dist_mult)
        render_camera_shot(cam_obj, loc, target, lens, f"{glb_name[:-4]}_{suffix}.png")


if __name__ == "__main__":
    # Shots: (suffix, view_dir_from_target, dist_mult, target_offset, lens_mm)
    # Note: -Y in Blender is front face toward main camera!
    render_asset_views("willow_left.glb", [
        ("front", (0.0, -1.0, 0.14), 1.75, (0.0, 0.0, 0.1), 42.0),
        ("hd2d",  (-0.52, -0.85, 0.42), 1.85, (0.0, 0.0, 0.05), 42.0),
        ("detail", (0.42, -0.88, 0.12), 0.95, (-0.15, 0.0, -0.65), 45.0),
    ])
    render_asset_views("willow_right.glb", [
        ("front", (0.0, -1.0, 0.14), 1.75, (0.0, 0.0, 0.1), 42.0),
        ("hd2d",  (-0.48, -0.86, 0.42), 1.85, (0.0, 0.0, 0.05), 42.0),
    ])
    render_asset_views("bamboo_cluster.glb", [
        ("front", (0.0, -1.0, 0.12), 1.55, (0.0, 0.0, 0.2), 42.0),
        ("hd2d",  (0.45, -0.85, 0.40), 1.65, (0.0, 0.0, 0.2), 42.0),
        ("detail", (-0.35, -0.92, 0.15), 0.62, (0.0, 0.0, 1.5), 45.0),
    ])
    render_asset_views("cliff_kit.glb", [
        ("front", (0.0, -1.0, 0.18), 1.15, (0.0, 0.0, -0.2), 38.0),
        ("hd2d",  (-0.32, -0.88, 0.44), 1.18, (0.0, 0.0, -0.2), 38.0),
        ("detail", (0.28, -0.92, 0.30), 0.46, (9.0, 0.0, 0.3), 42.0),
    ])
    render_asset_views("shrub_kit.glb", [
        ("front", (0.0, -1.0, 0.14), 1.25, (0.0, 0.0, 0.0), 45.0),
        ("hd2d",  (-0.35, -0.85, 0.46), 1.30, (0.0, 0.0, 0.0), 45.0),
    ])
    print("Rendered all preview shots to:", TMP_RENDERS)
