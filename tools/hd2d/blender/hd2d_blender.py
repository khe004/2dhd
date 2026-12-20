"""HD-2D Blender 5.3 建模辅助库（在 Blender 里 import 使用）。

来源：2dhd 项目 assets_build/01_teahouse/{config,materials,bmesh_utils}.py 和 RULES.md 里踩过的坑，
去掉了茶楼专用的尺寸和材质名。规范说明见 docs/hd2d-playbook/02-blender-modeling.md。

用法（在你的建模脚本开头）：
    import sys; sys.path.insert(0, "<repo>/tools/hd2d/blender")
    import hd2d_blender as hb
    bm = bmesh.new(); uv = hb.ensure_uv(bm)
    hb.add_box_eng(bm, -1, 1, 0, 0.5, -1, 1, mat_idx=0, uv=uv, tex_px=64)
    obj = hb.bmesh_to_object(bm, "prop_crate", [hb.pixel_pbr_material("crate_wood", tex_dir, "crate_wood")])
    hb.export_glb("/path/out/prop_crate.glb")
运行：blender --background --factory-startup --python build_crate.py

约定：
- 函数参数里的坐标都用"引擎坐标"（Y 向上、+Z 朝主相机），内部转成 Blender Z-up（正面朝 -Y）。
- 贴图像素密度统一 PIXEL_M = 0.0175 米/像素（与角色精灵一致）。UV 按这个密度生成，导入引擎后不需要再缩放。
"""
from __future__ import annotations

import math
import os

import bmesh
import bpy
from mathutils import Vector

PIXEL_M = 0.0175  # 1 个贴图像素 = 0.0175 米；改项目基准时只改这里
PX_PER_M = 1.0 / PIXEL_M  # ≈ 57.1 px/m

GLB_EXPORT_FLAGS = dict(
    export_format="GLB",
    export_yup=True,
    export_apply=True,
    export_materials="EXPORT",
    export_texcoords=True,
    export_normals=True,
    export_draco_mesh_compression_enable=False,  # Godot 原生读，不压缩
)


# ------------------------------------------------------------------ 坐标
def eng_to_blender(ex: float, ey: float, ez: float) -> tuple[float, float, float]:
    """引擎 (x, y上, z朝相机) → Blender (x, -z, y)。导出 export_yup=True 后会自动转回来。"""
    return (ex, -ez, ey)


def v_eng(ex: float, ey: float, ez: float) -> Vector:
    return Vector(eng_to_blender(ex, ey, ez))


# ------------------------------------------------------------------ 场景
def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ------------------------------------------------------------------ 贴图与材质
def new_image_from_srgb(name: str, rgba_srgb, colorspace: str = "sRGB"):
    """写程序化像素贴图。顺序很重要：先设 colorspace 再 foreach_set（反过来 5.3 会把像素清零）。

    rgba_srgb: numpy float 数组 (H, W, 4)，0..1，按 sRGB 值给；albedo 会转成线性存。
    数据贴图（法线/粗糙度）传 colorspace="Non-Color"，不做转换。
    """
    import numpy as np

    h, w = rgba_srgb.shape[:2]
    img = bpy.data.images.new(name, width=w, height=h, alpha=True)
    img.colorspace_settings.name = colorspace  # 1. 先设色彩空间
    px = np.array(rgba_srgb, dtype=np.float32).copy()
    if colorspace == "sRGB":
        c = px[..., :3]
        px[..., :3] = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    px = px[::-1]  # Blender 像素从左下角开始
    img.pixels.foreach_set(px.ravel())  # 2. 再写像素
    img.update()
    img.pack()  # 3. 打包进 .blend/.glb
    return img


def load_packed_image(path: str, colorspace: str):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    img.pack()
    return img


def _bsdf(mat):
    for n in mat.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":  # 别按名字找，本地化界面下名字会变
            return n
    raise RuntimeError(f"{mat.name}: no Principled BSDF")


def _tex_node(nt, img, loc):
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    node.interpolation = "Closest"  # 像素锐利；导出 glTF 时变成 NEAREST 采样器
    node.extension = "REPEAT"
    node.location = loc
    return node


def pixel_pbr_material(
    name: str,
    tex_dir: str,
    prefix: str,
    roughness: float = 0.78,
    normal_strength: float = 0.85,
    specular: float = 0.35,
    emission_strength: float = 0.0,
    alpha_clip: bool = False,
):
    """按 <prefix>_albedo/_normal/_roughness/_emission.png 建像素 PBR 材质。

    材质名 name 会原样进 glTF；引擎侧按材质名关键字自动分流（leaves→风动、water→水…），所以命名要守约定。
    """
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    b = _bsdf(mat)
    b.inputs["Metallic"].default_value = 0.0
    if "Specular IOR Level" in b.inputs:
        b.inputs["Specular IOR Level"].default_value = specular

    def f(suffix):
        p = os.path.join(tex_dir, f"{prefix}_{suffix}.png")
        return p if os.path.exists(p) else None

    alb = f("albedo")
    if alb is None:
        raise FileNotFoundError(f"missing {prefix}_albedo.png in {tex_dir}")
    t = _tex_node(nt, load_packed_image(alb, "sRGB"), (-460, 260))
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    if alpha_clip:
        nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        mat.surface_render_method = "DITHERED"
    if p := f("roughness"):
        t = _tex_node(nt, load_packed_image(p, "Non-Color"), (-460, -20))
        nt.links.new(t.outputs["Color"], b.inputs["Roughness"])
    else:
        b.inputs["Roughness"].default_value = roughness
    if p := f("normal"):
        t = _tex_node(nt, load_packed_image(p, "Non-Color"), (-680, -300))
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_strength
        nt.links.new(t.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    if (p := f("emission")) and emission_strength > 0:
        t = _tex_node(nt, load_packed_image(p, "sRGB"), (-460, -560))
        nt.links.new(t.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = emission_strength
    return mat


# ------------------------------------------------------------------ 几何
def ensure_uv(bm):
    return bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")


def box_uv(faces, uv_layer, tex_px: int) -> None:
    """按世界尺寸投影 UV，使 1 贴图像素 = PIXEL_M 米（tex_px 是贴图宽度像素）。

    例：64px 宽的贴图平铺周期 = 64 * 0.0175 = 1.12 m。所有资产都用这个函数出 UV，全场像素颗粒就天然一致。
    """
    s = 1.0 / (tex_px * PIXEL_M)
    for f in faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x, co.y
            elif ax >= ay:
                u, v = co.y, co.z
            else:
                u, v = co.x, co.z
            loop[uv_layer].uv = (u * s, v * s)


def add_box_eng(bm, x0, x1, y0, y1, z0, z1, mat_idx: int, uv, tex_px: int = 64):
    """引擎坐标下的轴对齐闭合盒子（y0 是底，y1 是顶）。"""
    x0, x1 = sorted((x0, x1))
    y0, y1 = sorted((y0, y1))
    z0, z1 = sorted((z0, z1))
    corners = [v_eng(x, y, z) for y in (y0, y1) for z in (z0, z1) for x in (x0, x1)]
    vs = [bm.verts.new(c) for c in corners]
    idx = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    faces = [bm.faces.new([vs[i] for i in q]) for q in idx]
    for f in faces:
        f.material_index = mat_idx
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    box_uv(faces, uv, tex_px)
    return faces


def add_lathe_eng(bm, profile, segments: int, cx: float, cz: float, mat_idx: int, uv, tex_px: int = 64):
    """绕引擎 Y 轴旋转的车削体（灯笼、酒坛、柱础）。profile = [(半径, y), ...] 自下而上。"""
    rings = []
    for r, y in profile:
        ring = []
        for i in range(segments):
            a = 2 * math.pi * i / segments
            ring.append(bm.verts.new(v_eng(cx + r * math.cos(a), y, cz + r * math.sin(a))))
        rings.append(ring)
    faces = []
    for k in range(len(rings) - 1):
        for i in range(segments):
            j = (i + 1) % segments
            faces.append(bm.faces.new([rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]]))
    if profile[0][0] > 1e-4:
        faces.append(bm.faces.new(list(reversed(rings[0]))))
    if profile[-1][0] > 1e-4:
        faces.append(bm.faces.new(rings[-1]))
    for f in faces:
        f.material_index = mat_idx
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    box_uv(faces, uv, tex_px)
    return faces


def bmesh_to_object(bm, name: str, materials: list, collection=None):
    """清理（合并重点、删退化面、统一法线朝外）后生成物体。"""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in materials:
        me.materials.append(m)
    obj = bpy.data.objects.new(name, me)
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj


def ground_z_min(objs=None) -> float:
    """世界空间最低点（别读 obj.location.z，apply 之后它是 0）。"""
    dg = bpy.context.evaluated_depsgraph_get()
    z = math.inf
    for o in objs or [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        z = min([z] + [(o.matrix_world @ v.co).z for v in me.vertices])
        ev.to_mesh_clear()
    return z


# ------------------------------------------------------------------ 导出
def export_glb(path: str, selected_only: bool = False) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=selected_only, **GLB_EXPORT_FLAGS)
    print(f"[hd2d] exported {path}")
