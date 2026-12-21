"""洛阳地标预览：每个 GLB 渲正面 + 3/4 游戏视角，拼成一张 JPG（assets_build/previews/luoyang_preview.jpg）。
blender --background --factory-startup --python assets_build/12_luoyang/render_preview.py
"""
import math
import os

import bpy
from mathutils import Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
EXP = os.path.join(REPO, "assets_build", "exports")
TMP = os.path.join(REPO, "assets_build", "12_luoyang", "_preview_tmp")
os.makedirs(TMP, exist_ok=True)
NAMES = ["ly_paifang", "ly_wuguan", "ly_shuyuan", "ly_inn", "ly_notice_board"]


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 480, 360
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.64, 0.62, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 50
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
    for i, (yaw, pitch) in enumerate(((0, 6), (-28, 24))):
        look(cam, ctr, yaw, pitch, size * 1.55)
        out = os.path.join(TMP, f"{n}_{i}.png")
        bpy.context.scene.render.filepath = out
        bpy.ops.render.render(write_still=True)
        shots.append(out)

# 拼图（Blender 里用 bpy 图像操作太繁琐，交给系统 python 的 PIL 也行；这里直接用 bpy 读写像素）
import numpy as np  # noqa: E402
tiles = []
for s in shots:
    img = bpy.data.images.load(s)
    a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)[::-1]
    tiles.append(a)
rows = [np.concatenate(tiles[i:i + 2], axis=1) for i in range(0, len(tiles), 2)]
grid = np.concatenate(rows, axis=0)
out = bpy.data.images.new("grid", grid.shape[1], grid.shape[0])
out.pixels = grid[::-1].ravel()
out.filepath_raw = os.path.join(TMP, "grid.png")
out.file_format = "PNG"
out.save()
print("[preview] grid saved")
