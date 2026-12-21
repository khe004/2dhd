#!/usr/bin/env python3
"""Render studio multi-angle composite preview of the 5 Wudang GLB assets (<500KB JPG)."""
import math
from pathlib import Path

import bpy
from mathutils import Vector

SCRIPT_DIR = Path(__file__).resolve().parent
BLEND_DIR = SCRIPT_DIR / "blends"
TMP_DIR = SCRIPT_DIR / "tmp_renders"
TMP_DIR.mkdir(parents=True, exist_ok=True)


def look_at(obj, target: Vector) -> None:
    direction = target - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def setup_studio() -> None:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 420
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"

    world = bpy.data.worlds.new("Studio")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.72, 0.76, 0.78, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    # Clean key + fill + rim lighting
    sun_d = bpy.data.lights.new("KeySun", "SUN")
    sun_d.energy = 3.2
    sun_d.color = (1.0, 0.96, 0.88)
    sun = bpy.data.objects.new("KeySun", sun_d)
    sun.rotation_euler = (math.radians(52), math.radians(18), math.radians(-32))
    scene.collection.objects.link(sun)

    fill_d = bpy.data.lights.new("Fill", "AREA")
    fill_d.energy = 120.0
    fill_d.size = 10.0
    fill_d.color = (0.82, 0.90, 0.98)
    fill = bpy.data.objects.new("Fill", fill_d)
    fill.location = (-8.0, -9.0, 7.0)
    look_at(fill, Vector((0, 0, 2)))
    scene.collection.objects.link(fill)


def render_shot(blend_name: str, cam_pos: tuple, target: tuple, out_name: str, lens: float = 42.0) -> Path:
    bpy.ops.wm.open_mainfile(filepath=str(BLEND_DIR / f"{blend_name}.blend"))
    setup_studio()
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = lens
    cam = bpy.data.objects.new("Cam", cam_d)
    cam.location = Vector(cam_pos)
    look_at(cam, Vector(target))
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    out = TMP_DIR / out_name
    bpy.context.scene.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)
    return out


def main() -> None:
    shots = [
        ("wd_yuxu_hall", (6.5, -13.5, 5.2), (0.0, 0.0, 2.8), "01_yuxu_3q.png", 36.0),
        ("wd_yuxu_hall", (0.0, -10.5, 3.0), (0.0, -2.0, 2.6), "02_yuxu_front.png", 44.0),
        ("wd_taiji_plaza", (6.8, -9.5, 9.8), (0.0, 0.0, 0.4), "03_taiji_plaza.png", 38.0),
        ("wd_alchemy_room", (-3.8, -9.2, 3.8), (0.0, -0.4, 1.5), "04_alchemy_room.png", 38.0),
        ("wd_cliff_pavilion", (6.2, -8.5, 3.8), (0.0, 0.0, 2.2), "05_cliff_pavilion.png", 36.0),
        ("wd_pine_steps", (5.8, -14.5, 4.8), (0.0, 1.2, 2.1), "06_pine_steps.png", 34.0),
    ]
    for bn, cp, tg, on, fl in shots:
        render_shot(bn, cp, tg, on, fl)
    print(f"[RENDERS_DONE] {len(shots)} shots in {TMP_DIR}")


if __name__ == "__main__":
    main()
