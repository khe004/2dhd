"""洛阳远景新资产预览拼图：正面 + 3/4 游戏视角 → assets_build/previews/luoyang_vista_preview.jpg (<500KB)。"""
import math
import os

import bpy
import numpy as np
from mathutils import Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
EXP = os.path.join(REPO, "assets_build", "exports")
TMP = os.path.join(REPO, "assets_build", "12_luoyang", "_vista_preview_tmp")
os.makedirs(TMP, exist_ok=True)
NAMES = ["ly_house_c", "ly_house_d", "ly_shop_a", "ly_shop_b", "ly_watchtower", "ly_city_gate_detail"]


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 480, 320
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.58, 0.62, 0.64, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.85
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.8
    sun.data.color = (1.0, 0.90, 0.72)
    sun.rotation_euler = (math.radians(52), 0, math.radians(-35))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 48
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def look(cam, target: Vector, yaw_deg: float, pitch_deg: float, dist: float):
    y, p = math.radians(yaw_deg), math.radians(pitch_deg)
    off = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p))) * dist
    cam.location = target + off
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()


shots = []
for n in NAMES:
    cam = setup()
    bpy.ops.import_scene.gltf(filepath=os.path.join(EXP, n + ".glb"))
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (lo + hi) / 2
    size = (hi - lo).length
    for i, (yaw, pitch) in enumerate(((0, 7), (-30, 22))):
        look(cam, ctr, yaw, pitch, size * 1.48)
        out = os.path.join(TMP, f"{n}_{i}.png")
        bpy.context.scene.render.filepath = out
        bpy.ops.render.render(write_still=True)
        shots.append(out)

tiles = []
for s in shots:
    img = bpy.data.images.load(s)
    a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)[::-1]
    tiles.append(a)
# 6 rows x 2 cols -> reshape into 3 rows x 4 cols for crisp compact sheet
pairs = [np.concatenate(tiles[i:i + 2], axis=1) for i in range(0, len(tiles), 2)]
rows = [np.concatenate(pairs[i:i + 2], axis=1) for i in range(0, len(pairs), 2)]
grid = np.concatenate(rows, axis=0)
out_img = bpy.data.images.new("grid", grid.shape[1], grid.shape[0])
out_img.pixels = grid[::-1].ravel()
out_path = os.path.join(TMP, "grid.png")
out_img.filepath_raw = out_path
out_img.file_format = "PNG"
out_img.save()
print("[vista_preview] grid saved:", out_path)
