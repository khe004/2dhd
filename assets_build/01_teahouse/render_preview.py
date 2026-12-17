#!/usr/bin/env python3
"""Headless Blender 5.3 Cycles Metal multi-view studio preview renderer for 01_teahouse.

Loads the exported teahouse.glb (testing exact round-trip GLB appearance!), renders 4 studio views:
  1. 3/4 Main Camera View (exact elevation & angle from parts.json main_camera)
  2. Front Elevation View (verifying plaque, steps, open doors, interior tea table, symmetry)
  3. Close-up: Plaque '翠湖小筑', Eave Dougong/Rafters, Lantern & 3D Lattice Window
  4. Close-up: Flying Eave Corner (飞檐翘角), 3D Tube Tiles & 瓦当, Gable Round Window & Finials

Outputs intermediate PNGs in 01_teahouse/renders/ which compose_preview.py packs into <500KB JPG.
"""

import math
import os
import sys
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from config import EXPORT_GLB, WORK_DIR, to_blender

RENDER_DIR = os.path.join(WORK_DIR, "renders")


def configure_cycles_metal(scene, samples=40, res_x=800, res_y=560):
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
    scene.cycles.adaptive_threshold = 0.035
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = "OPENIMAGEDENOISE"
    scene.cycles.denoising_input_passes = "RGB_ALBEDO_NORMAL"
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.cycles.sample_clamp_indirect = 8.0

    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.media_type = "IMAGE"
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Punchy"
    scene.view_settings.exposure = 0.15


def setup_studio_lighting(scene):
    # Clean bright-neutral sky studio backdrop so dark slate roof & dark redwood silhouettes pop clearly!
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = None
    for n in nt.nodes:
        if n.type == "BACKGROUND":
            bg = n
    bg.inputs["Color"].default_value = (0.58, 0.64, 0.68, 1.0)
    bg.inputs["Strength"].default_value = 0.72

    # Warm sunlit studio ground plane right at island grass/deck level (Engine y=0.0 -> Blender z=0.0)
    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, 0.02))
    ground = bpy.context.active_object
    ground.name = "StudioGround"
    gmat = bpy.data.materials.new("StudioGroundMat")
    gmat.use_nodes = True
    bsdf = [n for n in gmat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
    bsdf.inputs["Base Color"].default_value = (0.46, 0.49, 0.44, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.90
    ground.data.materials.append(gmat)

    # Warm key sun matching reference sunlight (from front-upper-left raking across roof tiles!)
    sun_data = bpy.data.lights.new(name="KeySun", type="SUN")
    sun_data.energy = 4.2
    sun_data.color = (1.0, 0.93, 0.80)
    sun_data.angle = math.radians(2.2)
    sun_obj = bpy.data.objects.new(name="KeySun", object_data=sun_data)
    sun_obj.rotation_euler = (math.radians(52), math.radians(14), math.radians(-38))
    scene.collection.objects.link(sun_obj)

    # Soft cool fill sun from opposite front-right so eaves & dark timber show clear detail
    fill_data = bpy.data.lights.new(name="FillLight", type="AREA")
    fill_data.energy = 180.0
    fill_data.color = (0.82, 0.90, 1.0)
    fill_data.size = 7.0
    fill_obj = bpy.data.objects.new(name="FillLight", object_data=fill_data)
    fill_obj.location = to_blender(7.5, 4.2, 8.5)
    direction = Vector(to_blender(0.0, 2.2, 0.0)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(fill_obj)

    # Warm subtle interior tea-room glow (matching Godot InteriorWarmLight so interior reads warmly!)
    int_data = bpy.data.lights.new(name="InteriorWarm", type="POINT")
    int_data.energy = 65.0
    int_data.color = (1.0, 0.72, 0.36)
    int_data.shadow_soft_size = 0.35
    int_obj = bpy.data.objects.new(name="InteriorWarm", object_data=int_data)
    int_obj.location = to_blender(0.0, 2.05, 0.25)
    scene.collection.objects.link(int_obj)


def make_camera(scene, name, pos_eng, target_eng, lens_mm=45.0):
    cam_data = bpy.data.cameras.new(name)
    cam_data.lens = lens_mm
    cam_data.clip_start = 0.1
    cam_data.clip_end = 150.0
    cam_obj = bpy.data.objects.new(name, cam_data)
    cam_obj.location = to_blender(*pos_eng)
    direction = Vector(to_blender(*target_eng)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam_obj)
    return cam_obj


def enforce_closest_textures():
    """Ensure imported GLB image textures preview with Closest filtering like Godot/Three.js."""
    for mat in bpy.data.materials:
        if not mat.node_tree:
            continue
        for n in mat.node_tree.nodes:
            if n.type == "TEX_IMAGE":
                n.interpolation = "Closest"


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=EXPORT_GLB)
    enforce_closest_textures()

    scene = bpy.context.scene
    configure_cycles_metal(scene, samples=40, res_x=800, res_y=560)
    setup_studio_lighting(scene)
    os.makedirs(RENDER_DIR, exist_ok=True)

    # Exact camera direction from parts.json main_camera (-6.05, 7.64, 24.20) scaled closer to fill frame!
    # Unit direction from teahouse center (0, 2.3, 0): (-6.05, 5.34, 24.20) -> scale 0.50 -> (-3.05, 5.00, 12.10)
    # Wait: also check exact true 3/4 matching reference angle (slightly more from left-front like reference!)
    views = [
        ("v1_main_34.png", (-5.10, 5.65, 12.60), (0.00, 2.55, 0.05), 46.0),
        ("v2_front.png", (0.00, 2.85, 13.80), (0.00, 2.55, 0.20), 48.0),
        ("v3_closeup_plaque.png", (-2.05, 2.95, 6.45), (-0.75, 2.45, 1.72), 54.0),
        ("v4_closeup_eave_roof.png", (-5.25, 5.05, 5.20), (-1.90, 3.85, 0.55), 52.0),
    ]

    for fname, pos, tgt, lens in views:
        cam = make_camera(scene, "Cam_" + fname, pos, tgt, lens_mm=lens)
        scene.camera = cam
        scene.render.filepath = os.path.join(RENDER_DIR, fname)
        bpy.ops.render.render(write_still=True)
        print(f"[render_preview] Rendered {fname}")


if __name__ == "__main__":
    main()
