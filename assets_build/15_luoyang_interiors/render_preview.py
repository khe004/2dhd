"""洛阳第一批内景（任务 #19）Blender 多视角预览图渲染脚本。

将 3 座内景主体 + 3 个内景核心家具道具渲染正面与 3/4 游戏俯视角，拼图并保存为
assets_build/previews/luoyang_interiors_preview.jpg（< 500 KB）供审图打磨。

运行：
  /opt/homebrew/bin/blender --background --factory-startup --python assets_build/15_luoyang_interiors/render_preview.py
"""
from __future__ import annotations

import math
import os

import bpy
from mathutils import Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
EXP = os.path.join(REPO, "assets_build", "exports")
TMP = os.path.join(REPO, "assets_build", "15_luoyang_interiors", "_preview_tmp")
OUT_JPG = os.path.join(REPO, "assets_build", "previews", "luoyang_interiors_preview.jpg")
os.makedirs(TMP, exist_ok=True)
os.makedirs(os.path.dirname(OUT_JPG), exist_ok=True)

SHOTS_SPEC = [
    ("ly_int_wuguan_yard", [(0, 18, 1.25), (-26, 26, 1.22)]),
    ("ly_int_inn_hall", [(0, 18, 1.18), (-24, 24, 1.18)]),
    ("ly_int_shuyuan_hall", [(0, 18, 1.18), (24, 24, 1.18)]),
    ("ly_int_weapon_rack", [(0, 12, 1.45), (-32, 22, 1.45)]),
    ("ly_int_inn_table_set", [(0, 16, 1.45), (-34, 26, 1.45)]),
    ("ly_int_scholar_desk", [(0, 16, 1.45), (-34, 26, 1.45)]),
]


def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 560
    sc.render.resolution_y = 360
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.48, 0.46, 0.44, 1.0)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.85

    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.data.color = (1.0, 0.92, 0.80)
    sun.rotation_euler = (math.radians(48), 0, math.radians(-30))
    sc.collection.objects.link(sun)

    fill = bpy.data.objects.new("fill", bpy.data.lights.new("fill", "POINT"))
    fill.data.energy = 260.0
    fill.data.color = (1.0, 0.80, 0.56)
    fill.location = (0.0, -1.2, 2.4)
    sc.collection.objects.link(fill)

    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 42
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def aim_cam(cam, target: Vector, yaw_deg: float, pitch_deg: float, dist: float):
    y, p = math.radians(yaw_deg), math.radians(pitch_deg)
    off = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p))) * dist
    cam.location = target + off
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()


def main():
    rendered = []
    for name, views in SHOTS_SPEC:
        cam = setup_scene()
        bpy.ops.import_scene.gltf(filepath=os.path.join(EXP, name + ".glb"))
        objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        ctr = (lo + hi) / 2.0
        size = (hi - lo).length
        for idx, (yaw, pitch, dmult) in enumerate(views):
            aim_cam(cam, ctr, yaw, pitch, size * dmult)
            out_png = os.path.join(TMP, f"{name}_{idx}.png")
            bpy.context.scene.render.filepath = out_png
            bpy.ops.render.render(write_still=True)
            rendered.append(out_png)

    import numpy as np  # noqa: E402
    tiles = []
    for p in rendered:
        img = bpy.data.images.load(p)
        arr = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)[::-1]
        tiles.append(arr)
    # 6 行 × 2 列拼图（总宽 1120 × 高 2160），再保存为高质量 JPG (< 500KB)
    rows = [np.concatenate(tiles[i:i + 2], axis=1) for i in range(0, len(tiles), 2)]
    grid = np.concatenate(rows, axis=0)
    out = bpy.data.images.new("grid", grid.shape[1], grid.shape[0])
    out.pixels = grid[::-1].ravel()
    out.filepath_raw = OUT_JPG
    out.file_format = "JPEG"
    bpy.context.scene.render.image_settings.file_format = "JPEG"
    bpy.context.scene.render.image_settings.quality = 86
    out.save_render(OUT_JPG) if False else out.save()
    print(f"[preview] saved {OUT_JPG} ({os.path.getsize(OUT_JPG) / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
