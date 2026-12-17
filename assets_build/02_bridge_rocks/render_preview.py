"""Render multi-angle studio collage preview of exported stone_arch_bridge.glb & shore_rock_kit.glb."""

import math
import os
import subprocess

import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
EXPORTS_DIR = "/Users/kaihe/projects/2dhd/assets_build/exports"
PREVIEWS_DIR = "/Users/kaihe/projects/2dhd/assets_build/previews"
TMP_DIR = os.path.join(SCRIPT_DIR, "tmp_renders")

BRIDGE_GLB = os.path.join(EXPORTS_DIR, "stone_arch_bridge.glb")
ROCKS_GLB = os.path.join(EXPORTS_DIR, "shore_rock_kit.glb")
FINAL_JPG = os.path.join(PREVIEWS_DIR, "02_bridge_rocks_preview.jpg")


def configure_cycles_metal(scene, samples=48, res_x=800, res_y=540):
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

    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.media_type = "IMAGE"
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Punchy"


def setup_studio(bg_val=0.46, floor_z=0.0):
    scene = bpy.context.scene
    # Neutral light-gray world
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    nt = world.node_tree
    nt.nodes.clear()
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (bg_val, bg_val * 1.01, bg_val * 1.02, 1.0)
    bg.inputs["Strength"].default_value = 1.05
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Soft studio 3-point lighting (warm sunlight key matching Cuihu upper-left + cool fill + rim)
    def add_area(name, loc, target, energy, size, color):
        ld = bpy.data.lights.new(name=name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(lo)
        lo.location = Vector(loc)
        direction = Vector(target) - Vector(loc)
        lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    add_area("KeyLight", (-6.0, -7.5, 7.5), (0.0, 0.0, 0.8), energy=1250.0, size=4.5, color=(1.0, 0.96, 0.90))
    add_area("FillLight", (6.5, -5.5, 4.0), (0.0, 0.0, 0.8), energy=520.0, size=5.5, color=(0.88, 0.93, 1.0))
    add_area("RimLight", (1.0, 7.5, 5.5), (0.0, 0.0, 0.8), energy=480.0, size=4.0, color=(0.95, 0.98, 1.0))

    # Neutral matte studio floor at floor_z
    bpy.ops.mesh.primitive_plane_add(size=24.0, location=(0.0, 0.0, floor_z))
    floor = bpy.context.active_object
    floor.name = "StudioFloor"
    fmat = bpy.data.materials.new("StudioFloorMat")
    bsdf = next(n for n in fmat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.36, 0.37, 0.38, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.92
    floor.data.materials.append(fmat)


def render_camera(name, loc, target, lens_mm, out_path):
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new(name)
    cam_data.lens = lens_mm
    cam_obj = bpy.data.objects.new(name, cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(loc)
    direction = Vector(target) - Vector(loc)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)


def clear_and_load_glb(glb_path, floor_z):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    # Restore Closest interpolation on imported images to match game engines
    for mat in bpy.data.materials:
        if mat.node_tree:
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE":
                    node.interpolation = "Closest"
    setup_studio(floor_z=floor_z)
    configure_cycles_metal(bpy.context.scene, samples=48, res_x=800, res_y=540)


def main():
    os.makedirs(PREVIEWS_DIR, exist_ok=True)
    os.makedirs(TMP_DIR, exist_ok=True)

    p1 = os.path.join(TMP_DIR, "panel1_bridge_front.png")
    p2 = os.path.join(TMP_DIR, "panel2_bridge_34.png")
    p3 = os.path.join(TMP_DIR, "panel3_bridge_detail.png")
    p4 = os.path.join(TMP_DIR, "panel4_rocks_kit.png")

    # Render Bridge views (floor at -0.35m so full abutments are visible!)
    clear_and_load_glb(BRIDGE_GLB, floor_z=-0.355)
    render_camera("CamFront", (0.0, -7.8, 1.45), (0.0, 0.0, 0.85), 42.0, p1)
    render_camera("Cam34", (-4.2, -6.8, 4.1), (0.0, 0.0, 0.95), 40.0, p2)
    render_camera("CamDetail", (-1.55, -3.15, 2.25), (0.15, -0.30, 1.28), 46.0, p3)

    # Render Shore Rock Kit views (floor at 0.0m, frame all 5 rocks cleanly)
    clear_and_load_glb(ROCKS_GLB, floor_z=-0.002)
    render_camera("CamRocks", (0.1, -8.8, 5.0), (0.1, 0.0, 0.45), 32.0, p4)

    # Stitch 2x2 collage in Blender/Python or external python PIL
    # Use sips/PIL via subprocess with system python3 (or blender's numpy/bpy.data.images!)
    imgs = [bpy.data.images.load(p) for p in (p1, p2, p3, p4)]
    w, h = imgs[0].size[0], imgs[0].size[1]
    import numpy as np

    canvas = np.zeros((h * 2, w * 2, 4), dtype=np.float32)
    # Note: Blender image pixels are bottom-up!
    # Top row in final image = row h..2h in bottom-up buffer -> p1 (top-left), p2 (top-right)
    arr1 = np.array(imgs[0].pixels[:], dtype=np.float32).reshape((h, w, 4))
    arr2 = np.array(imgs[1].pixels[:], dtype=np.float32).reshape((h, w, 4))
    arr3 = np.array(imgs[2].pixels[:], dtype=np.float32).reshape((h, w, 4))
    arr4 = np.array(imgs[3].pixels[:], dtype=np.float32).reshape((h, w, 4))

    canvas[h : 2 * h, 0:w, :] = arr1
    canvas[h : 2 * h, w : 2 * w, :] = arr2
    canvas[0:h, 0:w, :] = arr3
    canvas[0:h, w : 2 * w, :] = arr4

    # Add 4px dark divider crosshairs
    canvas[h - 2 : h + 2, :, :3] = 0.08
    canvas[:, w - 2 : w + 2, :3] = 0.08

    collage = bpy.data.images.new("Collage", width=w * 2, height=h * 2, alpha=False)
    collage.colorspace_settings.name = "sRGB"
    collage.pixels.foreach_set(canvas.ravel())
    collage.update()

    tmp_png = os.path.join(TMP_DIR, "collage_full.png")
    collage.filepath_raw = tmp_png
    collage.file_format = "PNG"
    collage.save()

    # Convert to < 500 KB JPG using macOS sips per RULES.md & gotchas
    for q in (88, 82, 76, 70):
        subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", str(q), tmp_png, "--out", FINAL_JPG], check=True)
        sz = os.path.getsize(FINAL_JPG)
        print(f"[Preview] Quality={q} -> {FINAL_JPG} ({sz / 1024.0:.1f} KB)")
        if sz < 480 * 1024:
            break

    # Cleanup bulky intermediate PNGs
    for p in (p1, p2, p3, p4, tmp_png):
        if os.path.exists(p):
            os.remove(p)


if __name__ == "__main__":
    main()
