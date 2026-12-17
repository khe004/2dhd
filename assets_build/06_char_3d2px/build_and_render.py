#!/usr/bin/env python3
"""
Blender 5.3 Headless Pipeline — Route B: 3D Rigged Wuxia Swordsman -> 2D Pixel Spritesheet + True 3D Normal Map
Builds a sculpted ~2.8-head-tall 《逸剑风云决》/reference-style white-robed swordsman,
rigs it with a full Armature + Blender 5.3 Slotted Action 4-frame walk cycle,
and renders 4x4=16 orthographic frames (16 deg pitch) across 3 crisp pixel-exact passes:
  1) 4-step warm-lit / cool-shadowed non-plastic Cel Albedo (filter_width=0.01, samples=1, AO=16)
  2) Camera-Space OpenGL 3D Normal Map (+X right red, +Y up green, +Z toward camera blue, neutral 128,128,255)
  3) Region-ID tag pass (for hue-adaptive 1px pixel outlining in post-process)
Plus a 512x512 studio beauty turntable preview of the 3D sculpt.
"""

import math
import os
from pathlib import Path

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector
from bpy_extras import anim_utils

WORK_DIR = Path("/Users/kaihe/projects/2dhd/assets_build/06_char_3d2px")
TEX_DIR = WORK_DIR / "textures"
RAW_DIR = WORK_DIR / "raw_frames"
BLEND_PATH = WORK_DIR / "swordsman_3d.blend"


# ---------------------------------------------------------------------------
# Color utilities (sRGB <-> Scene-Linear)
# ---------------------------------------------------------------------------
def srgb_ch_to_lin(c: float) -> float:
    c = max(0.0, min(1.0, c))
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def rgb255_to_lin(rgb):
    return (
        srgb_ch_to_lin(rgb[0] / 255.0),
        srgb_ch_to_lin(rgb[1] / 255.0),
        srgb_ch_to_lin(rgb[2] / 255.0),
        1.0,
    )


# ---------------------------------------------------------------------------
# Region IDs (stored as exact Raw RGB colors in pass 3 for adaptive outlines)
# ---------------------------------------------------------------------------
REGION_COLORS = {
    "hair": (255, 0, 0),
    "skin": (0, 255, 0),
    "robe": (0, 0, 255),
    "cape": (0, 255, 255),
    "sash": (255, 128, 0),
    "metal": (255, 255, 0),
    "jade": (64, 220, 128),
    "scabbard": (128, 0, 255),
    "boot": (160, 80, 60),
    "ribbon": (220, 220, 255),
    "tassel": (255, 0, 128),
}


# ---------------------------------------------------------------------------
# 4-Step Discrete Cel Shading Palette (Warm Highlight -> Cool Cyan-Blue Shadow)
# Format: [DeepShadow, CoolShadow, Midtone, WarmHighlight] in sRGB 0..255
# ---------------------------------------------------------------------------
CEL_RAMPS = {
    "Mat_Hair": {
        "region": "hair",
        "stops": [
            (0.00, (24, 18, 22)),     # Deep ink shadow
            (0.24, (40, 30, 30)),     # Cool dark espresso
            (0.50, (62, 46, 40)),     # Warm rich brown-black mid
            (0.80, (98, 76, 64)),     # Warm sunlit hair sheen
        ],
    },
    "Mat_Skin": {
        "region": "skin",
        "stops": [
            (0.00, (164, 114, 96)),   # Deep warm-cool neck shadow
            (0.22, (206, 156, 130)),  # Cool-rose skin shadow
            (0.46, (240, 202, 170)),  # Warm natural skin mid
            (0.82, (254, 232, 206)),  # Warm sunlit cheek highlight
        ],
    },
    "Mat_RobeWhite": {
        "region": "robe",
        "stops": [
            (0.00, (112, 126, 152)),  # Deep cool slate-blue fold shadow
            (0.26, (164, 176, 198)),  # Cool cyan-blue cloth shadow
            (0.50, (226, 224, 214)),  # Warm ivory-white midtone
            (0.76, (252, 249, 238)),  # Warm sunlit cream highlight
        ],
    },
    "Mat_CapeSlate": {
        "region": "cape",
        "stops": [
            (0.00, (62, 78, 96)),     # Deep teal-indigo shadow
            (0.28, (96, 116, 132)),   # Cool misty slate shadow
            (0.52, (138, 156, 166)),  # Muted cyan-grey cloth mid (reference chest layer!)
            (0.80, (182, 196, 200)),  # Soft sunlit mist highlight
        ],
    },
    "Mat_InnerNavy": {
        "region": "scabbard",
        "stops": [
            (0.00, (28, 36, 52)),
            (0.28, (44, 56, 76)),
            (0.54, (66, 82, 108)),
            (0.82, (98, 116, 142)),
        ],
    },
    "Mat_SashBrown": {
        "region": "sash",
        "stops": [
            (0.00, (54, 34, 30)),     # Deep umber shadow
            (0.28, (86, 54, 42)),     # Rich chestnut shadow
            (0.52, (124, 78, 56)),    # Warm leather/sash brown mid
            (0.80, (166, 114, 82)),   # Sunlit leather edge
        ],
    },
    "Mat_PouchLeather": {
        "region": "sash",
        "stops": [
            (0.00, (48, 36, 32)),
            (0.28, (76, 56, 46)),
            (0.52, (110, 82, 64)),
            (0.80, (148, 114, 88)),
        ],
    },
    "Mat_BracerGrey": {
        "region": "cape",
        "stops": [
            (0.00, (52, 60, 76)),
            (0.28, (82, 92, 108)),
            (0.52, (116, 126, 140)),
            (0.80, (156, 166, 178)),
        ],
    },
    "Mat_TrouserDark": {
        "region": "boot",
        "stops": [
            (0.00, (34, 40, 54)),
            (0.28, (54, 62, 80)),
            (0.54, (78, 88, 106)),
            (0.82, (108, 118, 136)),
        ],
    },
    "Mat_BootDark": {
        "region": "boot",
        "stops": [
            (0.00, (28, 22, 26)),
            (0.28, (50, 38, 36)),
            (0.54, (78, 58, 50)),
            (0.82, (112, 86, 72)),
        ],
    },
    "Mat_GoldBronze": {
        "region": "metal",
        "stops": [
            (0.00, (108, 72, 28)),
            (0.26, (164, 116, 44)),
            (0.50, (218, 172, 74)),
            (0.76, (254, 226, 136)),
        ],
    },
    "Mat_Scabbard": {
        "region": "scabbard",
        "stops": [
            (0.00, (24, 28, 42)),
            (0.28, (42, 48, 66)),
            (0.54, (66, 74, 96)),
            (0.80, (102, 112, 136)),
        ],
    },
    "Mat_Jade": {
        "region": "jade",
        "stops": [
            (0.00, (36, 94, 80)),
            (0.28, (64, 142, 116)),
            (0.52, (106, 192, 158)),
            (0.78, (168, 232, 202)),
        ],
    },
    "Mat_Ribbon": {
        "region": "ribbon",
        "stops": [
            (0.00, (132, 148, 176)),
            (0.28, (176, 190, 212)),
            (0.52, (224, 230, 236)),
            (0.78, (250, 250, 246)),
        ],
    },
    "Mat_TasselRed": {
        "region": "tassel",
        "stops": [
            (0.00, (98, 26, 34)),
            (0.28, (148, 42, 46)),
            (0.52, (198, 66, 62)),
            (0.78, (238, 116, 98)),
        ],
    },
}


# ---------------------------------------------------------------------------
# Scene Reset & Material Factory
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def build_cel_material(name: str, stops, light_cam_dir=(-0.44, 0.72, 0.54)):
    """4-step discrete non-plastic cel shader driven by camera-locked key light + Cycles AO."""
    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    nt.nodes.clear()

    geo = nt.nodes.new("ShaderNodeNewGeometry")
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.only_local = False
    ao.inputs["Distance"].default_value = 0.22

    # Camera-space light direction transformed to World space so key light is always upper-left-front
    # Note: in Blender camera space, +X right, +Y up, -Z forward (toward scene), +Z toward camera!
    l_vec = Vector(light_cam_dir).normalized()
    v_light = nt.nodes.new("ShaderNodeCombineXYZ")
    v_light.inputs["X"].default_value = l_vec.x
    v_light.inputs["Y"].default_value = l_vec.y
    v_light.inputs["Z"].default_value = l_vec.z

    vt = nt.nodes.new("ShaderNodeVectorTransform")
    vt.vector_type = "VECTOR"
    vt.convert_from = "CAMERA"
    vt.convert_to = "WORLD"

    vnorm = nt.nodes.new("ShaderNodeVectorMath")
    vnorm.operation = "NORMALIZE"

    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"

    # Map dot [-1, 1] -> [0, 1] via 0.5 * dot + 0.5
    m_dot = nt.nodes.new("ShaderNodeMath")
    m_dot.operation = "MULTIPLY_ADD"
    m_dot.inputs[1].default_value = 0.5
    m_dot.inputs[2].default_value = 0.5

    # Weighted blend: 0.68 * ndotl + 0.32 * AO
    m_w1 = nt.nodes.new("ShaderNodeMath")
    m_w1.operation = "MULTIPLY"
    m_w1.inputs[1].default_value = 0.68

    m_w2 = nt.nodes.new("ShaderNodeMath")
    m_w2.operation = "MULTIPLY"
    m_w2.inputs[1].default_value = 0.32

    m_sum = nt.nodes.new("ShaderNodeMath")
    m_sum.operation = "ADD"
    m_sum.use_clamp = True

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    # Configure 4 discrete stops
    elems = ramp.color_ramp.elements
    while len(elems) > 2:
        elems.remove(elems[-1])
    elems[0].position = stops[0][0]
    elems[0].color = rgb255_to_lin(stops[0][1])
    elems[1].position = stops[1][0]
    elems[1].color = rgb255_to_lin(stops[1][1])
    for pos, col in stops[2:]:
        e = elems.new(pos)
        e.color = rgb255_to_lin(col)

    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 1.0
    out = nt.nodes.new("ShaderNodeOutputMaterial")

    nt.links.new(v_light.outputs["Vector"], vt.inputs["Vector"])
    nt.links.new(vt.outputs["Vector"], vnorm.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[0])
    nt.links.new(vnorm.outputs["Vector"], dot.inputs[1])
    nt.links.new(dot.outputs["Value"], m_dot.inputs[0])
    nt.links.new(m_dot.outputs["Value"], m_w1.inputs[0])
    nt.links.new(ao.outputs["AO"], m_w2.inputs[0])
    nt.links.new(m_w1.outputs["Value"], m_sum.inputs[0])
    nt.links.new(m_w2.outputs["Value"], m_sum.inputs[1])
    nt.links.new(m_sum.outputs["Value"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    return mat


def build_face_cel_material():
    """Textured cel-shaded face material protecting eyes/brows/mouth from muddy shading."""
    mat = bpy.data.materials.new(name="Mat_Face")
    nt = mat.node_tree
    nt.nodes.clear()

    # Load packed textures with Blender 5.3 colorspace order
    alb_img = bpy.data.images.load(str(TEX_DIR / "face_albedo.png"))
    alb_img.colorspace_settings.name = "sRGB"
    alb_img.pack()

    msk_img = bpy.data.images.load(str(TEX_DIR / "face_mask.png"))
    msk_img.colorspace_settings.name = "Non-Color"
    msk_img.pack()

    tex_alb = nt.nodes.new("ShaderNodeTexImage")
    tex_alb.image = alb_img
    tex_alb.interpolation = "Linear"
    tex_alb.extension = "EXTEND"

    tex_msk = nt.nodes.new("ShaderNodeTexImage")
    tex_msk.image = msk_img
    tex_msk.interpolation = "Closest"
    tex_msk.extension = "EXTEND"

    geo = nt.nodes.new("ShaderNodeNewGeometry")
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.only_local = False
    ao.inputs["Distance"].default_value = 0.16

    l_vec = Vector((-0.38, 0.68, 0.62)).normalized()
    v_light = nt.nodes.new("ShaderNodeCombineXYZ")
    v_light.inputs["X"].default_value = l_vec.x
    v_light.inputs["Y"].default_value = l_vec.y
    v_light.inputs["Z"].default_value = l_vec.z

    vt = nt.nodes.new("ShaderNodeVectorTransform")
    vt.vector_type = "VECTOR"
    vt.convert_from = "CAMERA"
    vt.convert_to = "WORLD"

    vnorm = nt.nodes.new("ShaderNodeVectorMath")
    vnorm.operation = "NORMALIZE"

    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"

    m_dot = nt.nodes.new("ShaderNodeMath")
    m_dot.operation = "MULTIPLY_ADD"
    m_dot.inputs[1].default_value = 0.5
    m_dot.inputs[2].default_value = 0.5

    m_w1 = nt.nodes.new("ShaderNodeMath")
    m_w1.operation = "MULTIPLY"
    m_w1.inputs[1].default_value = 0.70

    m_w2 = nt.nodes.new("ShaderNodeMath")
    m_w2.operation = "MULTIPLY"
    m_w2.inputs[1].default_value = 0.30

    m_sum = nt.nodes.new("ShaderNodeMath")
    m_sum.operation = "ADD"
    m_sum.use_clamp = True

    # Gentle 3-step skin shadow tint multiplier so cheeks stay warm & cute
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    elems = ramp.color_ramp.elements
    elems[0].position = 0.00
    elems[0].color = rgb255_to_lin((198, 166, 158))  # Soft cool-rose chin/temple shadow
    elems[1].position = 0.34
    elems[1].color = rgb255_to_lin((248, 244, 240))  # Clean face midtone
    e2 = elems.new(0.76)
    e2.color = rgb255_to_lin((255, 252, 244))        # Warm sunlit highlight

    # Multiply albedo * shade_tint
    mix_mul = nt.nodes.new("ShaderNodeMix")
    mix_mul.data_type = "RGBA"
    mix_mul.blend_type = "MULTIPLY"
    mix_mul.inputs["Factor"].default_value = 1.0

    # Protect eye/brow/mouth features using feat_mask -> raw crisp face texture
    mix_prot = nt.nodes.new("ShaderNodeMix")
    mix_prot.data_type = "RGBA"
    mix_prot.blend_type = "MIX"

    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 1.0
    out = nt.nodes.new("ShaderNodeOutputMaterial")

    nt.links.new(v_light.outputs["Vector"], vt.inputs["Vector"])
    nt.links.new(vt.outputs["Vector"], vnorm.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[0])
    nt.links.new(vnorm.outputs["Vector"], dot.inputs[1])
    nt.links.new(dot.outputs["Value"], m_dot.inputs[0])
    nt.links.new(m_dot.outputs["Value"], m_w1.inputs[0])
    nt.links.new(ao.outputs["AO"], m_w2.inputs[0])
    nt.links.new(m_w1.outputs["Value"], m_sum.inputs[0])
    nt.links.new(m_w2.outputs["Value"], m_sum.inputs[1])
    nt.links.new(m_sum.outputs["Value"], ramp.inputs["Fac"])

    nt.links.new(tex_alb.outputs["Color"], mix_mul.inputs["A"])
    nt.links.new(ramp.outputs["Color"], mix_mul.inputs["B"])

    nt.links.new(tex_msk.outputs["Color"], mix_prot.inputs["Factor"])
    nt.links.new(mix_mul.outputs["Result"], mix_prot.inputs["A"])
    nt.links.new(tex_alb.outputs["Color"], mix_prot.inputs["B"])

    nt.links.new(mix_prot.outputs["Result"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    return mat


def build_normal_override_material():
    """
    Camera-Space OpenGL Tangent Normal Map material (must be rendered with view_transform='Raw'):
      +X right -> Red (>128), +Y up -> Green (>128), +Z toward camera -> Blue (255 at center).
    Blender's VectorTransform(WORLD -> CAMERA) maps toward-camera to -Z, so Z is negated!
    """
    mat = bpy.data.materials.new("Mat_NormalOverride")
    nt = mat.node_tree
    nt.nodes.clear()

    geo = nt.nodes.new("ShaderNodeNewGeometry")
    vt = nt.nodes.new("ShaderNodeVectorTransform")
    vt.vector_type = "NORMAL"
    vt.convert_from = "WORLD"
    vt.convert_to = "CAMERA"

    vn = nt.nodes.new("ShaderNodeVectorMath")
    vn.operation = "NORMALIZE"

    vm = nt.nodes.new("ShaderNodeVectorMath")
    vm.operation = "MULTIPLY_ADD"
    vm.inputs[1].default_value = (0.5, 0.5, -0.5)
    vm.inputs[2].default_value = (0.5, 0.5, 0.5)

    em = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")

    nt.links.new(geo.outputs["Normal"], vt.inputs["Vector"])
    nt.links.new(vt.outputs["Vector"], vn.inputs[0])
    nt.links.new(vn.outputs["Vector"], vm.inputs[0])
    nt.links.new(vm.outputs["Vector"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def build_region_id_material(region_key: str):
    """Flat exact unshaded color for Region-ID pass (rendered with view_transform='Raw')."""
    mat = bpy.data.materials.new(f"Mat_RegID_{region_key}")
    nt = mat.node_tree
    nt.nodes.clear()
    r, g, b = REGION_COLORS[region_key]
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (r / 255.0, g / 255.0, b / 255.0, 1.0)
    em.inputs["Strength"].default_value = 1.0
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def create_all_materials():
    mats = {}
    for name, cfg in CEL_RAMPS.items():
        mats[name] = build_cel_material(name, cfg["stops"])
    mats["Mat_Face"] = build_face_cel_material()
    mats["Mat_NormalOverride"] = build_normal_override_material()
    reg_mats = {k: build_region_id_material(k) for k in REGION_COLORS}
    return mats, reg_mats


# ---------------------------------------------------------------------------
# Procedural Sculpting Geometry Helpers (Clean Quads + Subsurf + Smooth Normals)
# ---------------------------------------------------------------------------
def link_mesh_obj(name: str, bm: bmesh.types.BMesh, mat, subsurf=1, smooth=True, region_key="robe"):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()

    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))

    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    if mat is not None:
        obj.data.materials.append(mat)
    if subsurf > 0:
        mod = obj.modifiers.new("Subsurf", "SUBSURF")
        mod.levels = subsurf
        mod.render_levels = subsurf
    obj["region_key"] = region_key
    obj["cel_mat_name"] = mat.name if mat else ""
    return obj


def loft_rings_bmesh(rings, cap_bottom=True, cap_top=True, closed_u=True):
    """Create a clean quad loft mesh from a list of rings [(x,y,z), ...]."""
    bm = bmesh.new()
    bm_rings = []
    for ring in rings:
        bm_rings.append([bm.verts.new(Vector(p)) for p in ring])

    n_rings = len(bm_rings)
    n_seg = len(bm_rings[0])
    for r in range(n_rings - 1):
        r0 = bm_rings[r]
        r1 = bm_rings[r + 1]
        count = n_seg if closed_u else (n_seg - 1)
        for i in range(count):
            j = (i + 1) % n_seg
            try:
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            except ValueError:
                pass

    if cap_bottom and closed_u:
        center_b = sum((v.co for v in bm_rings[0]), Vector((0, 0, 0))) / n_seg
        vb = bm.verts.new(center_b)
        for i in range(n_seg):
            j = (i + 1) % n_seg
            try:
                bm.faces.new((bm_rings[0][j], bm_rings[0][i], vb))
            except ValueError:
                pass

    if cap_top and closed_u:
        center_t = sum((v.co for v in bm_rings[-1]), Vector((0, 0, 0))) / n_seg
        vt = bm.verts.new(center_t)
        for i in range(n_seg):
            j = (i + 1) % n_seg
            try:
                bm.faces.new((bm_rings[-1][i], bm_rings[-1][j], vt))
            except ValueError:
                pass

    return bm


def make_hair_strand(name, spine_pts, widths, thicknesses, mat, subsurf=1, twist_rad=0.0):
    """
    Create a sculpted 3D tapered hair lock with lenticular/diamond 6-vert cross-section
    along a 3D curve `spine_pts`. Produces authentic anime hair volume & crisp 3D normals.
    """
    bm = bmesh.new()
    n_pts = len(spine_pts)
    cross_profile = [
        (1.0, 0.0),
        (0.45, 0.78),
        (-0.45, 0.78),
        (-1.0, 0.0),
        (-0.45, -0.68),
        (0.45, -0.68),
    ]
    rings = []
    for idx, p in enumerate(spine_pts):
        p = Vector(p)
        if idx == 0:
            tangent = (Vector(spine_pts[1]) - p).normalized()
        elif idx == n_pts - 1:
            tangent = (p - Vector(spine_pts[idx - 1])).normalized()
        else:
            tangent = (Vector(spine_pts[idx + 1]) - Vector(spine_pts[idx - 1])).normalized()

        # Outward radial reference from head center (0, 0.02, 1.18)
        radial = (p - Vector((0.0, 0.02, 1.18)))
        if radial.length < 1e-4:
            radial = Vector((0.0, -1.0, 0.0))
        radial.normalize()

        side = tangent.cross(radial)
        if side.length < 1e-4:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        normal_out = side.cross(tangent).normalized()

        # Optional gentle twist along length
        t_frac = idx / max(1, n_pts - 1)
        ang = twist_rad * t_frac
        ca, sa = math.cos(ang), math.sin(ang)
        s_vec = side * ca + normal_out * sa
        n_vec = -side * sa + normal_out * ca

        w = widths[idx]
        th = thicknesses[idx]
        ring = []
        for cx, cy in cross_profile:
            pt = p + s_vec * (cx * w) + n_vec * (cy * th)
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    n_seg = len(cross_profile)
    for r in range(n_pts - 1):
        for i in range(n_seg):
            j = (i + 1) % n_seg
            bm.faces.new((rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i]))

    # Sharp tapered tip cap & root cap
    tip_v = bm.verts.new(Vector(spine_pts[-1]) + (Vector(spine_pts[-1]) - Vector(spine_pts[-2])).normalized() * 0.014)
    for i in range(n_seg):
        j = (i + 1) % n_seg
        bm.faces.new((rings[-1][i], rings[-1][j], tip_v))

    root_v = bm.verts.new(Vector(spine_pts[0]))
    for i in range(n_seg):
        j = (i + 1) % n_seg
        bm.faces.new((rings[0][j], rings[0][i], root_v))

    return link_mesh_obj(name, bm, mat, subsurf=subsurf, smooth=True, region_key="hair")


def make_ribbon_strip(name, spine_pts, widths, thickness, mat, subsurf=1, region_key="ribbon"):
    """Create a sculpted flowing cloth ribbon/strap along spine_pts with clean thickness."""
    bm = bmesh.new()
    n_pts = len(spine_pts)
    rings = []
    for idx, p in enumerate(spine_pts):
        p = Vector(p)
        if idx == 0:
            t = (Vector(spine_pts[1]) - p).normalized()
        elif idx == n_pts - 1:
            t = (p - Vector(spine_pts[idx - 1])).normalized()
        else:
            t = (Vector(spine_pts[idx + 1]) - Vector(spine_pts[idx - 1])).normalized()
        ref = Vector((0.0, 1.0, 0.0))
        if abs(t.dot(ref)) > 0.92:
            ref = Vector((0.0, 0.0, 1.0))
        side = t.cross(ref).normalized()
        nrm = side.cross(t).normalized()
        w = widths[idx] * 0.5
        h = thickness * 0.5
        pts = [
            p - side * w + nrm * h,
            p + side * w + nrm * h,
            p + side * w - nrm * h,
            p - side * w - nrm * h,
        ]
        rings.append([bm.verts.new(q) for q in pts])

    for r in range(n_pts - 1):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i]))
    bm.faces.new((rings[0][3], rings[0][2], rings[0][1], rings[0][0]))
    bm.faces.new((rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]))
    return link_mesh_obj(name, bm, mat, subsurf=subsurf, smooth=True, region_key=region_key)


# ---------------------------------------------------------------------------
# 1. Head, Ears & Neck Sculpt
# ---------------------------------------------------------------------------
def build_head_and_neck(mats):
    objs = []
    # Stylized HD-2D chibi-wuxia head: Z from 0.955 (chin) to 1.395 (crown), height = 0.44m
    # Slight squircle cheek profile so eyes read great in both front AND side profiles!
    z_levels = [
        # (z, rx, ry_front, ry_back, y_shift, nose_bump)
        (0.955, 0.068, 0.072, 0.058, -0.015, 0.000),  # Tapered soft chin
        (0.985, 0.132, 0.140, 0.120, -0.010, 0.000),  # Jawline
        (1.025, 0.178, 0.184, 0.168, -0.005, 0.002),  # Lower cheek / mouth
        (1.068, 0.204, 0.204, 0.196,  0.000, 0.018),  # Nose tip & plump cheeks!
        (1.115, 0.212, 0.206, 0.210,  0.004, 0.009),  # Eye line / cheek arch
        (1.168, 0.210, 0.202, 0.216,  0.006, 0.004),  # Upper eye / brow
        (1.225, 0.206, 0.198, 0.218,  0.008, 0.000),  # Forehead
        (1.285, 0.194, 0.184, 0.206,  0.010, 0.000),  # Upper forehead
        (1.340, 0.162, 0.152, 0.172,  0.010, 0.000),  # Crown curve
        (1.382, 0.104, 0.098, 0.112,  0.008, 0.000),  # Top skull
        (1.402, 0.042, 0.040, 0.046,  0.006, 0.000),  # Crown apex
    ]
    n_seg = 36
    rings = []
    for z, rx, ry_f, ry_b, ys, nb in z_levels:
        ring = []
        for i in range(n_seg):
            ang = 2.0 * math.pi * i / n_seg  # 0 at -Y (front center), +pi/2 at +X (left)
            sx = math.sin(ang)
            cy = -math.cos(ang)  # -1 at front (-Y), +1 at back (+Y)
            # Squircle fullness on cheeks (slightly softer than raw circle -> cute anime jaw)
            r_squircle = (abs(sx) ** 2.3 + abs(cy) ** 2.3) ** (-1.0 / 2.3) if (abs(sx) > 1e-4 or abs(cy) > 1e-4) else 1.0
            scale_sq = 1.0 + 0.055 * (r_squircle - 1.0)
            x = rx * sx * scale_sq
            ry = ry_f if cy < 0 else ry_b
            y = ys + ry * cy * scale_sq
            # Subtle sculpted nose bump at front center (ang near 0)
            if nb > 0 and cy < -0.7:
                nose_w = max(0.0, (-cy - 0.84) / 0.16) ** 2
                y -= nb * nose_w
            ring.append((x, y, z))
        rings.append(ring)

    bm = loft_rings_bmesh(rings, cap_bottom=True, cap_top=True)
    # Assign front-hemisphere cylindrical UV map matching face_texture.py!
    uv_layer = bm.loops.layers.uv.new("UVMap")
    z_min, z_max = 0.955, 1.395
    for f in bm.faces:
        for loop in f.loops:
            co = loop.vert.co
            az = math.atan2(co.x, -co.y)  # 0 at front (-Y), +/-pi/2 at sides
            u = 0.5 + az / math.pi        # [-pi/2, +pi/2] -> [0.0, 1.0]
            u = max(0.01, min(0.99, u))
            v = (co.z - z_min) / (z_max - z_min)
            v = max(0.01, min(0.99, v))
            loop[uv_layer].uv = (u, v)

    head_obj = link_mesh_obj("Char_Head", bm, mats["Mat_Face"], subsurf=2, smooth=True, region_key="skin")
    objs.append(head_obj)

    # Sculpted Ears (left & right)
    for sgn, side in ((-1, "R"), (1, "L")):
        ear_rings = []
        for k, (dy, rz, rx_e) in enumerate([(-0.022, 0.020, 0.018), (0.0, 0.036, 0.034), (0.018, 0.030, 0.026), (0.030, 0.014, 0.012)]):
            ring = []
            for i in range(12):
                a = 2.0 * math.pi * i / 12
                x = sgn * (0.194 + rx_e * (0.5 + 0.5 * math.cos(a)))
                y = 0.015 + dy + 0.014 * math.sin(a)
                z = 1.088 + rz * math.sin(a)
                ring.append((x, y, z))
            ear_rings.append(ring)
        bm_e = loft_rings_bmesh(ear_rings, cap_bottom=True, cap_top=True)
        objs.append(link_mesh_obj(f"Char_Ear_{side}", bm_e, mats["Mat_Skin"], subsurf=1, smooth=True, region_key="skin"))

    # Neck
    neck_rings = []
    for z, rx, ry in [(0.885, 0.078, 0.074), (0.935, 0.068, 0.066), (0.985, 0.072, 0.070)]:
        neck_rings.append([(rx * math.sin(2 * math.pi * i / 16), -ry * math.cos(2 * math.pi * i / 16), z) for i in range(16)])
    bm_n = loft_rings_bmesh(neck_rings, cap_bottom=True, cap_top=True)
    objs.append(link_mesh_obj("Char_Neck", bm_n, mats["Mat_Skin"], subsurf=1, smooth=True, region_key="skin"))

    return objs


# ---------------------------------------------------------------------------
# 2. Fluffy Multi-Lock Wuxia Hair + Topknot + Crown + Jade Pin + Dual Ribbons
# ---------------------------------------------------------------------------
def build_hair_and_crown(mats):
    hair_objs = []
    ribbon_l_objs = []
    ribbon_r_objs = []

    # Fluffy outer cranial hair cap (wraps top, sides, back cleanly; leaves face front open!)
    # Built as a sculpted loft where front vertices arch upward above forehead hairline
    cap_levels = [
        # (z_base, rx, ry_front, ry_back, front_arch_dz, back_dip_dz)
        (0.975, 0.214, 0.165, 0.238, 0.275, -0.055),  # Lower nape & side hair skirt
        (1.060, 0.236, 0.196, 0.256, 0.185, -0.025),  # Temple puff & occiput
        (1.155, 0.244, 0.222, 0.264, 0.110,  0.000),  # Wide fluffy silhouette
        (1.245, 0.238, 0.226, 0.254, 0.045,  0.005),  # Upper temple
        (1.325, 0.208, 0.200, 0.224, 0.010,  0.008),  # Crown fullness
        (1.385, 0.150, 0.145, 0.164, 0.000,  0.005),  # Top dome
        (1.425, 0.072, 0.070, 0.082, 0.000,  0.000),  # Apex under topknot
    ]
    n_seg = 36
    rings = []
    for z_b, rx, ry_f, ry_b, f_dz, b_dz in cap_levels:
        ring = []
        for i in range(n_seg):
            ang = 2.0 * math.pi * i / n_seg
            sx = math.sin(ang)
            cy = -math.cos(ang)  # -1 at front, +1 at back
            # Soft hair wave undulations around circumference for natural sculpted normal ridges
            wave = 1.0 + 0.028 * math.cos(8.0 * ang) + 0.018 * math.sin(5.0 * ang)
            front_w = max(0.0, -cy) ** 1.7
            back_w = max(0.0, cy) ** 1.4
            z = z_b + f_dz * front_w + b_dz * back_w
            # Tuck front face rim slightly closer to forehead while keeping sides/back fluffy
            x = rx * sx * wave * (1.0 - 0.06 * front_w)
            ry = ry_f if cy < 0 else ry_b
            y = 0.015 + ry * cy * wave
            ring.append((x, y, z))
        rings.append(ring)

    bm_cap = loft_rings_bmesh(rings, cap_bottom=True, cap_top=True)
    hair_objs.append(link_mesh_obj("Char_HairCap", bm_cap, mats["Mat_Hair"], subsurf=2, smooth=True, region_key="hair"))

    # Front Bangs (刘海) — parted slightly higher so both heroic sword-eyebrows shine cleanly!
    bang_specs = [
        # (x_root, x_mid, x_tip, y_offset, z_tip, w_root, w_mid)
        (-0.022, -0.042, -0.068, -0.016, 1.215, 0.044, 0.034),  # Center-right parted wisp
        ( 0.034,  0.056,  0.082, -0.016, 1.220, 0.046, 0.036),  # Center-left parted wisp
        (-0.092, -0.122, -0.146, -0.014, 1.198, 0.048, 0.038),  # Mid-right framing lock
        ( 0.098,  0.128,  0.150, -0.014, 1.200, 0.048, 0.038),  # Mid-left framing lock
        (-0.154, -0.190, -0.206, -0.008, 1.142, 0.046, 0.038),  # Outer-right temple lock
        ( 0.154,  0.190,  0.206, -0.008, 1.142, 0.046, 0.038),  # Outer-left temple lock
        ( 0.006,  0.002, -0.010, -0.020, 1.242, 0.030, 0.022),  # Delicate center forehead wisp
    ]
    for idx, (xr, xm, xt, yo, zt, wr, wm) in enumerate(bang_specs):
        pts = [
            (xr * 0.65, -0.145 + yo, 1.365),
            (xr,        -0.212 + yo, 1.315),
            (xm,        -0.222 + yo + abs(xm) * 0.20, (1.315 + zt) * 0.5 + 0.01),
            (xt,        -0.206 + yo + abs(xt) * 0.34, zt + 0.032),
            (xt * 1.03, -0.192 + yo + abs(xt) * 0.42, zt),
        ]
        ws = [wr * 0.75, wr, wm, wm * 0.55, 0.006]
        ths = [0.024, 0.030, 0.028, 0.018, 0.005]
        hair_objs.append(make_hair_strand(f"Char_Bang_{idx}", pts, ws, ths, mats["Mat_Hair"], subsurf=1))

    # Cheek-framing sideburns (鬓发) — tucked neatly beside ear/jaw so side profile eye & cheek stay crisp!
    for sgn, side in ((-1, "R"), (1, "L")):
        # Front cheek lock (moved slightly back along +Y to reveal handsome side profile!)
        pts1 = [
            (sgn * 0.196, -0.055, 1.245),
            (sgn * 0.228, -0.048, 1.158),
            (sgn * 0.218, -0.042, 1.060),
            (sgn * 0.190, -0.040, 0.985),
            (sgn * 0.168, -0.035, 0.940),
        ]
        hair_objs.append(make_hair_strand(f"Char_SideburnA_{side}", pts1, [0.040, 0.042, 0.034, 0.022, 0.007], [0.026, 0.028, 0.022, 0.015, 0.006], mats["Mat_Hair"]))
        # Behind-ear swept lock
        pts2 = [
            (sgn * 0.205,  0.042, 1.220),
            (sgn * 0.236,  0.068, 1.125),
            (sgn * 0.225,  0.075, 1.020),
            (sgn * 0.200,  0.068, 0.945),
            (sgn * 0.184,  0.060, 0.895),
        ]
        hair_objs.append(make_hair_strand(f"Char_SideburnB_{side}", pts2, [0.048, 0.054, 0.044, 0.030, 0.008], [0.030, 0.032, 0.026, 0.018, 0.006], mats["Mat_Hair"]))

    # Layered Back Hair Locks (后脑发束) — 7 sculpted flared locks down to upper back
    for idx, ang_deg in enumerate([-56, -38, -18, 0, 18, 38, 56]):
        rad = math.radians(ang_deg)
        sx = math.sin(rad)
        cy = math.cos(rad)
        z_end = 0.865 + 0.035 * abs(sx)
        pts = [
            (0.185 * sx, 0.03 + 0.215 * cy, 1.240),
            (0.220 * sx, 0.03 + 0.245 * cy, 1.120),
            (0.218 * sx, 0.03 + 0.238 * cy, 1.005),
            (0.212 * sx, 0.03 + 0.228 * cy, z_end + 0.055),
            (0.226 * sx, 0.03 + 0.246 * cy, z_end),  # Gentle stylish outward flare!
        ]
        hair_objs.append(make_hair_strand(f"Char_BackHair_{idx}", pts, [0.052, 0.056, 0.048, 0.034, 0.009], [0.030, 0.032, 0.026, 0.018, 0.006], mats["Mat_Hair"]))

    # High Topknot Bun (高束发髻) seated on crown
    bun_rings = []
    bun_center_y = 0.042
    bun_profile = [
        (1.385, 0.056, 0.056),
        (1.415, 0.078, 0.080),
        (1.455, 0.098, 0.102),
        (1.495, 0.096, 0.098),
        (1.530, 0.072, 0.074),
        (1.552, 0.032, 0.032),
    ]
    for k, (z, rx, ry) in enumerate(bun_profile):
        ring = []
        for i in range(24):
            a = 2.0 * math.pi * i / 24
            # Spiral hair strand ridges on the bun
            ridge = 1.0 + 0.055 * math.sin(6.0 * a + k * 0.55)
            ring.append((rx * math.sin(a) * ridge, bun_center_y - ry * math.cos(a) * ridge, z))
        bun_rings.append(ring)
    bm_bun = loft_rings_bmesh(bun_rings, cap_bottom=True, cap_top=True)
    hair_objs.append(link_mesh_obj("Char_Topknot", bm_bun, mats["Mat_Hair"], subsurf=2, smooth=True, region_key="hair"))

    # Gold-Bronze Hair Crown / Band (发冠) gripping the topknot base
    crown_rings = []
    for z, r in [(1.392, 0.076), (1.404, 0.088), (1.430, 0.092), (1.442, 0.084), (1.440, 0.070)]:
        ring = []
        for i in range(24):
            a = 2.0 * math.pi * i / 24
            # Slight raised front crown crest at a=0 (-Y front)
            front_boost = 0.026 * max(0.0, math.cos(a)) ** 4 if z > 1.415 else 0.0
            ring.append((r * math.sin(a), bun_center_y - r * math.cos(a), z + front_boost))
        crown_rings.append(ring)
    bm_cr = loft_rings_bmesh(crown_rings, cap_bottom=True, cap_top=True)
    hair_objs.append(link_mesh_obj("Char_HairCrown", bm_cr, mats["Mat_GoldBronze"], subsurf=1, smooth=True, region_key="metal"))

    # Celadon Jade Hairpin (玉簪) piercing cleanly across the topknot
    pin_rings = []
    for x, r in [(-0.148, 0.012), (-0.132, 0.022), (-0.114, 0.011), (0.0, 0.011), (0.114, 0.011), (0.132, 0.022), (0.148, 0.012)]:
        ring = []
        for i in range(12):
            a = 2.0 * math.pi * i / 12
            ring.append((x, bun_center_y + r * math.cos(a), 1.462 + r * math.sin(a)))
        pin_rings.append(ring)
    bm_pin = loft_rings_bmesh(pin_rings, cap_bottom=True, cap_top=True)
    hair_objs.append(link_mesh_obj("Char_JadeHairpin", bm_pin, mats["Mat_Jade"], subsurf=1, smooth=True, region_key="jade"))

    # Knot bow at back of crown
    bm_knot = bmesh.new()
    bmesh.ops.create_uvsphere(bm_knot, u_segments=12, v_segments=8, radius=0.032)
    bmesh.ops.translate(bm_knot, verts=bm_knot.verts, vec=(0.0, bun_center_y + 0.088, 1.416))
    hair_objs.append(link_mesh_obj("Char_RibbonKnot", bm_knot, mats["Mat_Ribbon"], subsurf=1, smooth=True, region_key="ribbon"))

    # Dual Flowing Hair Ribbons (背后双飘带) — arched cleanly OUTSIDE the back hair dome (zero clipping, zero pixel breaks!)
    pts_rl = [
        (0.020, 0.145, 1.418),
        (0.065, 0.268, 1.355),
        (0.108, 0.312, 1.225),
        (0.132, 0.326, 1.080),
        (0.152, 0.342, 0.940),
        (0.168, 0.358, 0.825),
    ]
    ribbon_l_objs.append(
        make_ribbon_strip("Char_HairRibbon_L", pts_rl, [0.046, 0.056, 0.064, 0.068, 0.072, 0.052], 0.026, mats["Mat_Ribbon"], subsurf=1, region_key="ribbon")
    )
    pts_rr = [
        (-0.020, 0.145, 1.418),
        (-0.070, 0.272, 1.350),
        (-0.104, 0.316, 1.215),
        (-0.126, 0.330, 1.070),
        (-0.146, 0.346, 0.925),
        (-0.164, 0.362, 0.805),
    ]
    ribbon_r_objs.append(
        make_ribbon_strip("Char_HairRibbon_R", pts_rr, [0.046, 0.056, 0.064, 0.068, 0.072, 0.052], 0.026, mats["Mat_Ribbon"], subsurf=1, region_key="ribbon")
    )

    return hair_objs, ribbon_l_objs, ribbon_r_objs


# ---------------------------------------------------------------------------
# 3. Layered Wuxia Torso, Crossed Collar, Capelet, Sash, Baldric, Pouch & Jade
# ---------------------------------------------------------------------------
def build_torso_and_gear(mats):
    torso_objs = []
    pouch_objs = []
    jade_objs = []

    # Main White Wuxia Robe Torso (Z = 0.56 to 0.935)
    torso_levels = [
        (0.555, 0.150, 0.128, 0.005),  # Lower waist tucked into sash
        (0.615, 0.142, 0.122, 0.006),  # Narrow waist
        (0.690, 0.158, 0.132, 0.004),  # Mid ribs
        (0.775, 0.184, 0.144, 0.000),  # Chest
        (0.855, 0.202, 0.146, 0.000),  # Broad shoulders
        (0.915, 0.174, 0.128, 0.002),  # Shoulder slope
        (0.945, 0.104, 0.092, 0.004),  # Collar base
    ]
    n_seg = 28
    rings = []
    for z, rx, ry, ys in torso_levels:
        ring = []
        for i in range(n_seg):
            a = 2.0 * math.pi * i / n_seg
            sx = math.sin(a)
            cy = -math.cos(a)
            # Subtle vertical cloth fold modulation
            fold = 1.0 + 0.025 * math.cos(6.0 * a)
            ring.append((rx * sx * fold, ys + ry * cy * fold, z))
        rings.append(ring)
    bm_t = loft_rings_bmesh(rings, cap_bottom=True, cap_top=True)
    torso_objs.append(link_mesh_obj("Char_TorsoRobe", bm_t, mats["Mat_RobeWhite"], subsurf=2, smooth=True, region_key="robe"))

    # Inner Dark Navy/Slate Collar Rim (内领) peeking sharply at front V-neck
    inner_pts = [
        (-0.088, -0.055, 0.948),
        (-0.064, -0.118, 0.908),
        (-0.028, -0.152, 0.855),
        ( 0.000, -0.162, 0.822),
        ( 0.028, -0.152, 0.855),
        ( 0.064, -0.118, 0.908),
        ( 0.088, -0.055, 0.948),
    ]
    torso_objs.append(make_ribbon_strip("Char_InnerCollar", inner_pts, [0.034] * len(inner_pts), 0.022, mats["Mat_InnerNavy"], subsurf=1, region_key="scabbard"))

    # 3D Crossed Wuxia V-Collar Lapels (立体右衽交领) — prominently visible over front chest!
    lapel_r = [
        (-0.112, -0.040, 0.944),
        (-0.092, -0.136, 0.890),
        (-0.042, -0.172, 0.818),
        ( 0.018, -0.172, 0.738),
        ( 0.068, -0.152, 0.648),
    ]
    torso_objs.append(make_ribbon_strip("Char_LapelUnder", lapel_r, [0.050, 0.058, 0.062, 0.056, 0.048], 0.026, mats["Mat_RobeWhite"], subsurf=1, region_key="robe"))

    # Over-lapel (left side crossing cleanly over right down to right waist!)
    lapel_l = [
        ( 0.112, -0.040, 0.946),
        ( 0.088, -0.144, 0.890),
        ( 0.034, -0.180, 0.815),
        (-0.028, -0.180, 0.732),
        (-0.084, -0.158, 0.640),
    ]
    torso_objs.append(make_ribbon_strip("Char_LapelOver", lapel_l, [0.054, 0.064, 0.066, 0.060, 0.050], 0.028, mats["Mat_RobeWhite"], subsurf=1, region_key="robe"))

    # Crisp Slate-Grey Collar Edge Trim Piping along the crossed lapel (gives classic wuxia V-neck readout!)
    trim_l = [
        ( 0.098, -0.062, 0.942),
        ( 0.066, -0.158, 0.884),
        ( 0.012, -0.192, 0.810),
        (-0.048, -0.190, 0.728),
        (-0.096, -0.166, 0.644),
    ]
    torso_objs.append(make_ribbon_strip("Char_LapelTrim", trim_l, [0.024] * len(trim_l), 0.018, mats["Mat_CapeSlate"], subsurf=1, region_key="cape"))

    # Sleek Open-Front Misty Cyan-Grey Wuxia Shoulder Mantle (青灰肩披 — open V-front so white crossed collar shines!)
    cape_levels = [
        # (z, rx, ry_f, ry_b)
        (0.750, 0.204, 0.148, 0.166),  # Back & shoulder hem
        (0.815, 0.222, 0.154, 0.172),  # Shoulder drape
        (0.880, 0.226, 0.150, 0.168),  # Upper shoulder cap
        (0.928, 0.176, 0.130, 0.142),  # Neck gather
        (0.948, 0.112, 0.098, 0.106),  # Collar base
    ]
    # Open arc spanning from +38 deg (front-left chest) around back (+180) to +322 deg (front-right chest)
    # -> leaves a crisp wide V-opening on the front chest (-38..+38 deg) exposing the white crossed lapels!
    n_u_cape = 24
    cape_rings = []
    for k, (z, rx, ry_f, ry_b) in enumerate(cape_levels):
        # Open wider at bottom (k=0: 48 deg), narrower near neck (k=4: 22 deg) -> graceful V-neck mantle!
        open_deg = 48.0 - 26.0 * (k / 4.0)
        a0 = math.radians(open_deg)
        a1 = math.radians(360.0 - open_deg)
        ring = []
        for i in range(n_u_cape):
            u = i / (n_u_cape - 1)
            ang = a0 + (a1 - a0) * u
            sx = math.sin(ang)
            cy = -math.cos(ang)
            pleat = 1.0 + 0.030 * math.cos(7.0 * ang)
            ry = ry_f if cy < 0 else ry_b
            # Back hangs slightly lower than shoulder front for heroic silhouette
            z_mod = z - 0.042 * max(0.0, cy) * (1.0 - k / 4.0)
            ring.append((rx * sx * pleat, ry * cy * pleat, z_mod))
        cape_rings.append(ring)
    bm_cape = loft_rings_bmesh(cape_rings, cap_bottom=False, cap_top=False, closed_u=False)
    cape_obj = link_mesh_obj("Char_SlateCapelet", bm_cape, mats["Mat_CapeSlate"], subsurf=1, smooth=True, region_key="cape")
    sol = cape_obj.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = 0.018
    sol.offset = 1.0
    torso_objs.append(cape_obj)

    # Wide Dark-Brown Waist Sash (深棕宽束腰带, Z = 0.555 to 0.675)
    sash_levels = [
        (0.550, 0.168, 0.144),
        (0.578, 0.174, 0.150),
        (0.612, 0.168, 0.146),  # Slight inward crease fold
        (0.646, 0.175, 0.151),
        (0.674, 0.164, 0.142),
    ]
    sash_rings = []
    for z, rx, ry in sash_levels:
        ring = []
        for i in range(28):
            a = 2.0 * math.pi * i / 28
            ring.append((rx * math.sin(a), 0.004 - ry * math.cos(a), z))
        sash_rings.append(ring)
    bm_sash = loft_rings_bmesh(sash_rings, cap_bottom=True, cap_top=True)
    torso_objs.append(link_mesh_obj("Char_WaistSash", bm_sash, mats["Mat_SashBrown"], subsurf=1, smooth=True, region_key="sash"))

    # Gold-Bronze Belt Buckle Clasp (金铜带扣) at front center of sash
    bm_bk = bmesh.new()
    bmesh.ops.create_cube(bm_bk, size=1.0)
    bmesh.ops.scale(bm_bk, verts=bm_bk.verts, vec=(0.068, 0.028, 0.062))
    bmesh.ops.bevel(bm_bk, geom=bm_bk.edges[:], offset=0.008, segments=2, affect="EDGES")
    bmesh.ops.translate(bm_bk, verts=bm_bk.verts, vec=(0.0, -0.154, 0.612))
    torso_objs.append(link_mesh_obj("Char_BeltClasp", bm_bk, mats["Mat_GoldBronze"], subsurf=1, smooth=True, region_key="metal"))

    # Diagonal Leather Sword Baldric (斜挎剑带) riding cleanly OVER the shoulder capelet & crossed lapel (zero clipping!)
    baldric_pts = [
        ( 0.145, -0.115, 0.952),  # Left shoulder crest (above capelet!)
        ( 0.088, -0.194, 0.878),  # Upper chest (outside capelet edge!)
        (-0.012, -0.204, 0.774),  # Mid chest
        (-0.114, -0.184, 0.678),  # Lower right chest
        (-0.188, -0.095, 0.608),  # Right waist side
        (-0.178,  0.105, 0.618),  # Right lower back
        (-0.055,  0.194, 0.728),  # Mid back (outside capelet!)
        ( 0.072,  0.194, 0.858),  # Upper left back
        ( 0.145,  0.105, 0.946),  # Left shoulder back crest
        ( 0.145, -0.115, 0.952),  # Loop closed smoothly over shoulder
    ]
    torso_objs.append(make_ribbon_strip("Char_SwordBaldric", baldric_pts, [0.038] * len(baldric_pts), 0.018, mats["Mat_SashBrown"], subsurf=1, region_key="sash"))

    # Small Leather Travel Pouch (腰间小皮行囊) slung prominently on right hip (-X, matching ref_char_zoom!)
    pouch_rings = [
        [( -0.236 + 0.048 * math.sin(a), -0.015 - 0.062 * math.cos(a), 0.440) for a in [2 * math.pi * i / 16 for i in range(16)]],
        [( -0.246 + 0.068 * math.sin(a), -0.015 - 0.084 * math.cos(a), 0.482) for a in [2 * math.pi * i / 16 for i in range(16)]],
        [( -0.244 + 0.066 * math.sin(a), -0.015 - 0.082 * math.cos(a), 0.542) for a in [2 * math.pi * i / 16 for i in range(16)]],
        [( -0.230 + 0.052 * math.sin(a), -0.015 - 0.068 * math.cos(a), 0.592) for a in [2 * math.pi * i / 16 for i in range(16)]],
    ]
    bm_p = loft_rings_bmesh(pouch_rings, cap_bottom=True, cap_top=True)
    pouch_objs.append(link_mesh_obj("Char_HipPouch", bm_p, mats["Mat_PouchLeather"], subsurf=2, smooth=True, region_key="sash"))

    # Leather pouch overlapping flap + brass button
    bm_fl = bmesh.new()
    bmesh.ops.create_cube(bm_fl, size=1.0)
    bmesh.ops.scale(bm_fl, verts=bm_fl.verts, vec=(0.046, 0.132, 0.092))
    bmesh.ops.bevel(bm_fl, geom=bm_fl.edges[:], offset=0.012, segments=2, affect="EDGES")
    bmesh.ops.translate(bm_fl, verts=bm_fl.verts, vec=(-0.292, -0.015, 0.540))
    pouch_objs.append(link_mesh_obj("Char_PouchFlap", bm_fl, mats["Mat_SashBrown"], subsurf=1, smooth=True, region_key="sash"))

    bm_bt = bmesh.new()
    bmesh.ops.create_uvsphere(bm_bt, u_segments=10, v_segments=8, radius=0.020)
    bmesh.ops.translate(bm_bt, verts=bm_bt.verts, vec=(-0.314, -0.015, 0.502))
    pouch_objs.append(link_mesh_obj("Char_PouchStud", bm_bt, mats["Mat_GoldBronze"], subsurf=1, smooth=True, region_key="metal"))

    # Celadon Jade Pendant (腰间碧玉佩) + crimson cord & tassel floating cleanly IN FRONT of skirt (zero clipping!)
    bm_jd = bmesh.new()
    bmesh.ops.create_cone(bm_jd, cap_ends=True, cap_tris=False, segments=8, radius1=0.040, radius2=0.040, depth=0.020)
    bmesh.ops.rotate(bm_jd, verts=bm_jd.verts, matrix=Euler((math.radians(90), 0, math.radians(-16))).to_matrix())
    bmesh.ops.translate(bm_jd, verts=bm_jd.verts, vec=(0.110, -0.198, 0.508))
    jade_objs.append(link_mesh_obj("Char_JadePendant", bm_jd, mats["Mat_Jade"], subsurf=1, smooth=True, region_key="jade"))

    bm_ts = bmesh.new()
    bmesh.ops.create_cone(bm_ts, cap_ends=True, cap_tris=False, segments=10, radius1=0.024, radius2=0.009, depth=0.082)
    bmesh.ops.translate(bm_ts, verts=bm_ts.verts, vec=(0.114, -0.208, 0.430))
    jade_objs.append(link_mesh_obj("Char_JadeTassel", bm_ts, mats["Mat_TasselRed"], subsurf=1, smooth=True, region_key="tassel"))

    return torso_objs, pouch_objs, jade_objs


# ---------------------------------------------------------------------------
# 4. Wide Sculpted Wuxia Sleeves, Grey Bracers & Stylized Hands
# ---------------------------------------------------------------------------
def build_arms(mats):
    arm_objs = {"L": [], "R": []}
    for sgn, side in ((1, "L"), (-1, "R")):
        # Natural slightly relaxed A-pose arm centerline:
        # Shoulder: (sgn*0.205, 0.00, 0.875)
        # Elbow:    (sgn*0.258, 0.015, 0.705)
        # Wrist:    (sgn*0.278, -0.020, 0.565)
        # Hand:     (sgn*0.282, -0.032, 0.495)
        sh = Vector((sgn * 0.195, 0.000, 0.875))
        el = Vector((sgn * 0.252, 0.015, 0.700))
        wr = Vector((sgn * 0.272, -0.015, 0.585))

        # Wide Sculpted White Sleeve (宽袖) with authentic hanging lower drape pouch!
        sleeve_stations = [
            # (t_arm, r_top, r_bot_drape, r_fb)
            (0.00, 0.072, 0.075, 0.076),
            (0.25, 0.074, 0.098, 0.088),
            (0.55, 0.076, 0.132, 0.105),  # Dramatic wuxia wide sleeve hang near elbow!
            (0.85, 0.074, 0.145, 0.110),  # Flared cuff belly
            (1.00, 0.068, 0.112, 0.092),  # Gathered into bracer
        ]
        rings = []
        for t, rt, rb, rfb in sleeve_stations:
            if t <= 0.5:
                c = sh.lerp(el, t * 2.0)
            else:
                c = el.lerp(wr, (t - 0.5) * 2.0)
            ring = []
            for i in range(20):
                a = 2.0 * math.pi * i / 20
                ca, sa = math.cos(a), math.sin(a)
                # Cloth fold ribs along sleeve
                fold = 1.0 + 0.055 * math.cos(5.0 * a)
                # Local cross section: lateral X & vertical Z + front-back Y
                # Hang downward in -Z (sa < 0) for authentic wide sleeve droop!
                dz = (rt * sa if sa >= 0 else rb * sa) * fold
                dx = sgn * (0.062 * ca * fold)
                dy = rfb * ca * 0.85 * fold if abs(ca) > 0.1 else rfb * ca
                # Wait: combine cleanly in plane perpendicular to arm!
                # Better: outer/inner in X (sgn*cos), front/back in Y (sin), vertical droop added to Z!
                px = c.x + (0.068 * ca) * fold
                py = c.y + (rfb * sa) * fold
                pz = c.z + (0.02 * ca - max(0.0, -ca * sgn) * (rb - rt))
                # Actually let's use clean sleeve cylinder around arm axis + gravity droop in -Z!
                # Arm axis points mostly down (-Z) and slightly out (+sgn*X)
                arm_dir = (el - sh).normalized() if t <= 0.5 else (wr - el).normalized()
                fwd = Vector((0.0, -1.0, 0.0))
                out_v = fwd.cross(arm_dir).normalized() * sgn
                if out_v.x * sgn < 0:
                    out_v = -out_v
                # Cross section: angle a=0 -> outward, a=pi/2 -> front(-Y), a=pi -> inward/bottom drape
                # Gravity drape sags in -Z and slightly backward (+Y)!
                rad_base = 0.068 + 0.036 * t
                pt = c + out_v * (rad_base * ca * fold) + fwd * (rfb * sa * fold)
                # Add wuxia wide-sleeve under-drape sagging downward along back-inner side
                drape_mask = max(0.0, -sa * 0.7 - ca * 0.35 + 0.35)
                pt.z -= (rb - rt) * 0.85 * (drape_mask ** 1.3)
                pt.y += (rb - rt) * 0.45 * (drape_mask ** 1.3)
                ring.append((pt.x, pt.y, pt.z))
            rings.append(ring)
        bm_sl = loft_rings_bmesh(rings, cap_bottom=True, cap_top=True)
        arm_objs[side].append(link_mesh_obj(f"Char_Sleeve_{side}", bm_sl, mats["Mat_RobeWhite"], subsurf=2, smooth=True, region_key="robe"))

        # Grey Wrapped Forearm Bracer (灰色护腕) emerging cleanly below wide sleeve
        br_top = Vector((sgn * 0.268, -0.008, 0.630))
        br_bot = Vector((sgn * 0.280, -0.025, 0.532))
        br_rings = []
        for k, (t, r) in enumerate([(0.0, 0.056), (0.2, 0.058), (0.45, 0.052), (0.7, 0.054), (0.9, 0.048), (1.0, 0.044)]):
            c = br_top.lerp(br_bot, t)
            # Subtle horizontal wrap ridges
            r_mod = r * (1.0 + 0.05 * math.sin(k * 2.4))
            ring = []
            for i in range(16):
                a = 2.0 * math.pi * i / 16
                ring.append((c.x + r_mod * math.cos(a), c.y + r_mod * math.sin(a), c.z))
            br_rings.append(ring)
        bm_br = loft_rings_bmesh(br_rings, cap_bottom=True, cap_top=True)
        arm_objs[side].append(link_mesh_obj(f"Char_Bracer_{side}", bm_br, mats["Mat_BracerGrey"], subsurf=1, smooth=True, region_key="cape"))

        # Stylized 3D Hand (palm + curled fingers + thumb)
        hc = Vector((sgn * 0.282, -0.030, 0.495))
        bm_h = bmesh.new()
        bmesh.ops.create_uvsphere(bm_h, u_segments=14, v_segments=10, radius=1.0)
        bmesh.ops.scale(bm_h, verts=bm_h.verts, vec=(0.044, 0.048, 0.056))
        bmesh.ops.translate(bm_h, verts=bm_h.verts, vec=hc)
        # Add subtle thumb protrusion on front-inner side
        ret = bmesh.ops.create_uvsphere(bm_h, u_segments=10, v_segments=8, radius=1.0)
        bmesh.ops.scale(bm_h, verts=ret["verts"], vec=(0.022, 0.024, 0.030))
        bmesh.ops.translate(bm_h, verts=ret["verts"], vec=hc + Vector((-sgn * 0.026, -0.028, 0.008)))
        arm_objs[side].append(link_mesh_obj(f"Char_Hand_{side}", bm_h, mats["Mat_Skin"], subsurf=1, smooth=True, region_key="skin"))

    return arm_objs


# ---------------------------------------------------------------------------
# 5. Sculpted Split 3D Lower Robe Skirt Panels with Real Vertical Pleats
# ---------------------------------------------------------------------------
def build_split_skirt(mats):
    """
    4 overlapping sculpted cloth panels (Front, Back, Left, Right) with real 3D
    vertical folds (sinusoidal pleats) so normals & lighting show crisp garment pleats
    and walking strides push panels naturally without clipping legs!
    """
    panels = {}

    def make_pleated_panel(name, ang_start_deg, ang_end_deg, z_bot, r_top_scale, r_bot_scale, n_pleats, mat, region_key="robe"):
        n_u = 18
        z_steps = [
            (0.585, 0.162 * r_top_scale, 0.138 * r_top_scale, 0.004),
            (0.505, 0.184 * r_top_scale, 0.156 * r_top_scale, 0.011),
            (0.415, 0.212 * r_bot_scale, 0.178 * r_bot_scale, 0.016),
            (0.320, 0.236 * r_bot_scale, 0.198 * r_bot_scale, 0.020),
            (z_bot, 0.254 * r_bot_scale, 0.212 * r_bot_scale, 0.022),
        ]
        rings = []
        a0 = math.radians(ang_start_deg)
        a1 = math.radians(ang_end_deg)
        for z, rx, ry, pleat_amp in z_steps:
            ring = []
            for i in range(n_u):
                u = i / (n_u - 1)
                ang = a0 + (a1 - a0) * u
                # Taper pleat amplitude softly at side edges of panel
                edge_fade = math.sin(math.pi * u) ** 0.45
                wave = pleat_amp * math.sin(n_pleats * math.pi * u) * edge_fade
                sx = math.sin(ang)
                cy = -math.cos(ang)
                x = (rx + wave) * sx
                y = 0.004 + (ry + wave) * cy
                ring.append((x, y, z))
            rings.append(ring)

        bm = loft_rings_bmesh(rings, cap_bottom=False, cap_top=False, closed_u=False)
        obj = link_mesh_obj(name, bm, mat, subsurf=1, smooth=True, region_key=region_key)
        sol = obj.modifiers.new("Solidify", "SOLIDIFY")
        sol.thickness = 0.018
        sol.offset = 0.5
        return obj

    # Front central robe panel (前摆, ang -44..+44 deg around -Y front; raised 2.5cm so both boots read cleanly!)
    panels["front"] = make_pleated_panel("Char_SkirtFront", -46, 46, 0.240, 1.02, 1.03, 5.0, mats["Mat_RobeWhite"])
    # Back split robe panel (后摆, ang 132..228 deg around +Y back)
    panels["back"] = make_pleated_panel("Char_SkirtBack", 132, 228, 0.232, 1.03, 1.05, 6.0, mats["Mat_RobeWhite"])
    # Left side split panel (+X, ang 42..136 deg)
    panels["left"] = make_pleated_panel("Char_SkirtLeft", 40, 138, 0.252, 0.99, 1.00, 4.0, mats["Mat_RobeWhite"])
    # Right side split panel (-X, ang -138..-40 deg)
    panels["right"] = make_pleated_panel("Char_SkirtRight", -138, -40, 0.252, 0.99, 1.00, 4.0, mats["Mat_RobeWhite"])

    # Clean bottom hem accent ribbon along Front & Back skirt hems
    def make_hem_trim(name, ang0_deg, ang1_deg, z0, z1, rx0, ry0, n_pleats):
        n_u = 18
        a0, a1 = math.radians(ang0_deg), math.radians(ang1_deg)
        rings = []
        for z, sc in [(z0, 1.01), (z1, 0.985)]:
            ring = []
            for i in range(n_u):
                u = i / (n_u - 1)
                ang = a0 + (a1 - a0) * u
                wave = 0.022 * math.sin(n_pleats * math.pi * u) * (math.sin(math.pi * u) ** 0.45)
                ring.append(((rx0 * sc + wave) * math.sin(ang), 0.004 - (ry0 * sc + wave) * math.cos(ang), z))
            rings.append(ring)
        bm = loft_rings_bmesh(rings, cap_bottom=False, cap_top=False, closed_u=False)
        obj = link_mesh_obj(name, bm, mats["Mat_CapeSlate"], subsurf=1, smooth=True, region_key="cape")
        sol = obj.modifiers.new("Solidify", "SOLIDIFY")
        sol.thickness = 0.022
        sol.offset = 0.5
        return obj

    panels["front_trim"] = make_hem_trim("Char_SkirtFrontTrim", -46, 46, 0.232, 0.268, 0.260, 0.216, 5.0)
    panels["back_trim"] = make_hem_trim("Char_SkirtBackTrim", 132, 228, 0.224, 0.260, 0.266, 0.222, 6.0)

    return panels


# ---------------------------------------------------------------------------
# 6. Trousers, Wrapped Calves & Sculpted Martial Boots (Z_min = 0.000m!)
# ---------------------------------------------------------------------------
def build_legs_and_boots(mats):
    leg_objs = {"L": [], "R": []}
    for sgn, side in ((1, "L"), (-1, "R")):
        cx = sgn * 0.088
        # Dark Martial Trousers + Calf Wraps (Z = 0.165 to 0.555)
        leg_levels = [
            (0.555, 0.078, 0.080),  # Hip/pelvis root
            (0.450, 0.074, 0.078),  # Upper thigh
            (0.345, 0.068, 0.072),  # Knee
            (0.255, 0.060, 0.064),  # Upper calf
            (0.175, 0.052, 0.056),  # Ankle tucked into boot
        ]
        rings = []
        for z, rx, ry in leg_levels:
            ring = []
            for i in range(16):
                a = 2.0 * math.pi * i / 16
                ring.append((cx + rx * math.cos(a), ry * math.sin(a), z))
            rings.append(ring)
        bm_l = loft_rings_bmesh(rings, cap_bottom=True, cap_top=True)
        leg_objs[side].append(link_mesh_obj(f"Char_Leg_{side}", bm_l, mats["Mat_TrouserDark"], subsurf=1, smooth=True, region_key="boot"))

        # Sculpted Martial Boot (深色武靴): Z strictly grounded at 0.000m!
        # Boot shaft (Z = 0.085 to 0.215) + sculpted toe foot extending toward -Y!
        boot_levels = [
            # (z, rx, ry_front, ry_back, y_shift)
            (0.000, 0.058, 0.132, 0.062, -0.015),  # Flat grounded sole (Z=0.000!)
            (0.022, 0.062, 0.138, 0.066, -0.016),  # Sole rim
            (0.055, 0.060, 0.132, 0.064, -0.014),  # Toe cap curve
            (0.088, 0.056, 0.098, 0.060, -0.006),  # Instep arch
            (0.135, 0.058, 0.064, 0.062,  0.000),  # Ankle
            (0.185, 0.064, 0.068, 0.066,  0.000),  # Boot upper cuff
            (0.205, 0.060, 0.064, 0.062,  0.000),  # Cuff top bevel
        ]
        b_rings = []
        for z, rx, ryf, ryb, ys in boot_levels:
            ring = []
            for i in range(20):
                a = 2.0 * math.pi * i / 20
                sx = math.sin(a)
                cy = -math.cos(a)  # -1 = toe front (-Y), +1 = heel (+Y)
                ry = ryf if cy < 0 else ryb
                # Slight outward stance toe-turn (6 deg)
                lx = rx * sx
                ly = ys + ry * cy
                ang_toe = math.radians(sgn * 5.0)
                wx = cx + lx * math.cos(ang_toe) - ly * math.sin(ang_toe)
                wy = lx * math.sin(ang_toe) + ly * math.cos(ang_toe)
                ring.append((wx, wy, z))
            b_rings.append(ring)
        bm_b = loft_rings_bmesh(b_rings, cap_bottom=True, cap_top=True)
        leg_objs[side].append(link_mesh_obj(f"Char_Boot_{side}", bm_b, mats["Mat_BootDark"], subsurf=1, smooth=True, region_key="boot"))

    return leg_objs


# ---------------------------------------------------------------------------
# 7. Ornate Back Diagonal Longsword (深色剑鞘 + 金铜护手 + 红金剑穗)
# ---------------------------------------------------------------------------
def build_back_sword(mats):
    """
    Build the iconic wuxia longsword strapped diagonally across the back:
      - Hilt + gold-bronze crossguard peeking above character's LEFT shoulder (+X, Z~1.05..1.20)
      - Dark octagonal lacquer scabbard crossing down past RIGHT hip (-X, Z~0.28)
    """
    sword_objs = []
    tassel_objs = []

    # Local sword coordinates: +Z along blade/hilt axis (tip at z=-0.62, guard at z=+0.39, pommel at z=+0.62)
    # Rotating +Z by +41 deg around Y sends (0,0,1) -> (+sin(41), 0, +cos(41)) = (+0.656, 0, +0.755)
    # -> Hilt & ornate gold-bronze crossguard peek boldly above character's LEFT shoulder (+X, viewer-RIGHT in Row 0)!
    # -> Dark scabbard tip peeks past character's RIGHT hip (-X, viewer-LEFT in Row 0)!
    pivot = Vector((0.020, 0.212, 0.735))
    tilt_rad = math.radians(41.0)
    rot_m = Euler((math.radians(4.0), tilt_rad, 0.0), "XYZ").to_matrix()

    def xform_bm(bm):
        bmesh.ops.rotate(bm, verts=bm.verts, matrix=rot_m)
        bmesh.ops.translate(bm, verts=bm.verts, vec=pivot)

    # 1) Dark Ink-Blue Octagonal Scabbard (z = -0.60 to +0.38)
    scab_levels = [
        (-0.60, 0.020, 0.012),
        (-0.54, 0.032, 0.016),
        (-0.10, 0.038, 0.018),
        ( 0.38, 0.042, 0.020),
    ]
    rings = []
    for z, rx, ry in scab_levels:
        ring = []
        for i in range(8):
            a = 2.0 * math.pi * (i + 0.5) / 8
            ring.append((rx * math.cos(a), ry * math.sin(a), z))
        rings.append(ring)
    bm_sc = loft_rings_bmesh(rings, cap_bottom=True, cap_top=True)
    xform_bm(bm_sc)
    sword_objs.append(link_mesh_obj("Char_SwordScabbard", bm_sc, mats["Mat_Scabbard"], subsurf=0, smooth=False, region_key="scabbard"))

    # 2) Gold-Bronze Scabbard Fittings: Chape (tip), two Rings, Throat Collar
    for idx, (z0, z1, rx0, rx1, ry) in enumerate([
        (-0.625, -0.520, 0.018, 0.036, 0.020),  # Chape
        (-0.190, -0.145, 0.044, 0.044, 0.024),  # Lower band
        ( 0.110,  0.155, 0.045, 0.045, 0.024),  # Upper band
        ( 0.335,  0.390, 0.048, 0.050, 0.026),  # Throat collar
    ]):
        f_rings = []
        for z, rx in [(z0, rx0), (z1, rx1)]:
            f_rings.append([(rx * math.cos(2 * math.pi * (i + 0.5) / 8), ry * math.sin(2 * math.pi * (i + 0.5) / 8), z) for i in range(8)])
        bm_f = loft_rings_bmesh(f_rings, cap_bottom=True, cap_top=True)
        xform_bm(bm_f)
        sword_objs.append(link_mesh_obj(f"Char_SwordFit_{idx}", bm_f, mats["Mat_GoldBronze"], subsurf=0, smooth=True, region_key="metal"))

    # 3) Ornate Winged Wuxia Gold-Bronze Crossguard (金铜护手 at z = +0.405)
    guard_stations = [
        (-0.132, 0.022, 0.396, 0.440),  # Left wing flared tip
        (-0.080, 0.028, 0.386, 0.430),
        (-0.034, 0.032, 0.380, 0.434),
        ( 0.000, 0.036, 0.376, 0.444),  # Center diamond crest
        ( 0.034, 0.032, 0.380, 0.434),
        ( 0.080, 0.028, 0.386, 0.430),
        ( 0.132, 0.022, 0.396, 0.440),  # Right wing flared tip
    ]
    g_rings = []
    for x, hy, zb, zt in guard_stations:
        zm = 0.5 * (zb + zt)
        g_rings.append([
            (x, -hy, zm),
            (x, 0.0, zt),
            (x,  hy, zm),
            (x, 0.0, zb),
        ])
    bm_g = loft_rings_bmesh(g_rings, cap_bottom=True, cap_top=True)
    xform_bm(bm_g)
    sword_objs.append(link_mesh_obj("Char_SwordGuard", bm_g, mats["Mat_GoldBronze"], subsurf=1, smooth=True, region_key="metal"))

    # 4) Wrapped Dark Hilt (z = +0.43 to +0.62)
    h_rings = []
    for k in range(7):
        z = 0.432 + k * 0.031
        r_mod = 1.0 + 0.08 * (k % 2)
        h_rings.append([(0.026 * r_mod * math.cos(2 * math.pi * i / 12), 0.020 * r_mod * math.sin(2 * math.pi * i / 12), z) for i in range(12)])
    bm_h = loft_rings_bmesh(h_rings, cap_bottom=True, cap_top=True)
    xform_bm(bm_h)
    sword_objs.append(link_mesh_obj("Char_SwordHilt", bm_h, mats["Mat_InnerNavy"], subsurf=1, smooth=True, region_key="scabbard"))

    # 5) Gold-Bronze Pommel (剑首 at z = +0.64)
    bm_pm = bmesh.new()
    bmesh.ops.create_uvsphere(bm_pm, u_segments=12, v_segments=8, radius=1.0)
    bmesh.ops.scale(bm_pm, verts=bm_pm.verts, vec=(0.036, 0.028, 0.036))
    bmesh.ops.translate(bm_pm, verts=bm_pm.verts, vec=(0.0, 0.0, 0.642))
    xform_bm(bm_pm)
    sword_objs.append(link_mesh_obj("Char_SwordPommel", bm_pm, mats["Mat_GoldBronze"], subsurf=1, smooth=True, region_key="metal"))

    # 6) Swinging Crimson-Gold Sword Tassel (红金剑穗) hanging vertically from pommel!
    pommel_world = pivot + rot_m @ Vector((0.0, 0.0, 0.652))
    ts_rings = [
        [(pommel_world.x + 0.012 * math.cos(a), pommel_world.y + 0.012 * math.sin(a), pommel_world.z) for a in [2 * math.pi * i / 10 for i in range(10)]],
        [(pommel_world.x + 0.022 * math.cos(a), pommel_world.y + 0.022 * math.sin(a), pommel_world.z - 0.038) for a in [2 * math.pi * i / 10 for i in range(10)]],
        [(pommel_world.x + 0.030 * math.cos(a), pommel_world.y + 0.030 * math.sin(a), pommel_world.z - 0.100) for a in [2 * math.pi * i / 10 for i in range(10)]],
        [(pommel_world.x + 0.018 * math.cos(a), pommel_world.y + 0.018 * math.sin(a), pommel_world.z - 0.140) for a in [2 * math.pi * i / 10 for i in range(10)]],
    ]
    bm_ts = loft_rings_bmesh(ts_rings, cap_bottom=True, cap_top=True)
    tassel_objs.append(link_mesh_obj("Char_SwordTassel", bm_ts, mats["Mat_TasselRed"], subsurf=1, smooth=True, region_key="tassel"))

    return sword_objs, tassel_objs, pommel_world


# ---------------------------------------------------------------------------
# 8. Complete Armature Rigging + Clean Analytical Skin Weights
# ---------------------------------------------------------------------------
def build_armature(pommel_world):
    arm_data = bpy.data.armatures.new("SwordsmanArmature")
    arm_obj = bpy.data.objects.new("SwordsmanRig", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent=None, connected=False):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent is not None:
            b.parent = eb[parent]
            b.use_connect = connected
        return b

    add_bone("Root", (0, 0, 0.0), (0, 0, 0.15))
    add_bone("Hips", (0, 0, 0.56), (0, 0, 0.68), "Root")
    add_bone("Spine", (0, 0, 0.68), (0, 0, 0.82), "Hips", True)
    add_bone("Chest", (0, 0, 0.82), (0, 0, 0.94), "Spine", True)
    add_bone("Neck", (0, 0, 0.94), (0, 0, 1.00), "Chest", True)
    add_bone("Head", (0, 0, 1.00), (0, 0, 1.42), "Neck", True)

    # Flowing hair ribbon chains (aligned cleanly with outer arched ribbon geometry)
    add_bone("HairRibbonL1", (0.04, 0.24, 1.38), (0.12, 0.32, 1.12), "Head")
    add_bone("HairRibbonL2", (0.12, 0.32, 1.12), (0.17, 0.36, 0.82), "HairRibbonL1", True)
    add_bone("HairRibbonR1", (-0.04, 0.24, 1.38), (-0.12, 0.32, 1.12), "Head")
    add_bone("HairRibbonR2", (-0.12, 0.32, 1.12), (-0.16, 0.36, 0.80), "HairRibbonR1", True)

    # Sword & Tassel
    add_bone("SwordBone", (0.020, 0.212, 0.735), (0.34, 0.22, 1.12), "Chest")
    add_bone("SwordTassel", tuple(pommel_world), (pommel_world.x, pommel_world.y, pommel_world.z - 0.14), "SwordBone")

    # Skirt & Hip Accessories (JadeBone parented to SkirtFront so it NEVER clips!)
    add_bone("SkirtFront", (0, -0.14, 0.56), (0, -0.20, 0.24), "Hips")
    add_bone("SkirtBack", (0, 0.14, 0.56), (0, 0.21, 0.23), "Hips")
    add_bone("SkirtL", (0.15, 0.0, 0.56), (0.23, 0.0, 0.25), "Hips")
    add_bone("SkirtR", (-0.15, 0.0, 0.56), (-0.23, 0.0, 0.25), "Hips")
    add_bone("PouchBone", (-0.23, -0.015, 0.59), (-0.25, -0.015, 0.44), "Hips")
    add_bone("JadeBone", (0.11, -0.20, 0.56), (0.11, -0.21, 0.41), "SkirtFront")

    # Arms & Legs (symmetric L/R)
    for sgn, side in ((1, "L"), (-1, "R")):
        add_bone(f"UpperArm.{side}", (sgn * 0.195, 0.000, 0.875), (sgn * 0.252, 0.015, 0.700), "Chest")
        add_bone(f"Forearm.{side}", (sgn * 0.252, 0.015, 0.700), (sgn * 0.278, -0.022, 0.532), f"UpperArm.{side}", True)
        add_bone(f"Hand.{side}", (sgn * 0.278, -0.022, 0.532), (sgn * 0.282, -0.032, 0.460), f"Forearm.{side}", True)

        add_bone(f"Thigh.{side}", (sgn * 0.088, 0.0, 0.545), (sgn * 0.088, 0.0, 0.340), "Hips")
        add_bone(f"Shin.{side}", (sgn * 0.088, 0.0, 0.340), (sgn * 0.088, 0.0, 0.130), f"Thigh.{side}", True)
        add_bone(f"Foot.{side}", (sgn * 0.088, 0.0, 0.130), (sgn * 0.088, -0.125, 0.035), f"Shin.{side}", True)

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def smoothstep(edge0, edge1, x):
    t = max(0.0, min(1.0, (x - edge0) / max(1e-6, edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def bind_rigid(obj, arm_obj, bone_name):
    vg = obj.vertex_groups.new(name=bone_name)
    vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj
    obj.parent = arm_obj


def bind_z_blend(obj, arm_obj, bone_low, bone_high, z0, z1):
    vg_lo = obj.vertex_groups.new(name=bone_low)
    vg_hi = obj.vertex_groups.new(name=bone_high)
    for v in obj.data.vertices:
        w_hi = smoothstep(z0, z1, v.co.z)
        w_lo = 1.0 - w_hi
        if w_lo > 1e-4:
            vg_lo.add([v.index], w_lo, "REPLACE")
        if w_hi > 1e-4:
            vg_hi.add([v.index], w_hi, "REPLACE")
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj
    obj.parent = arm_obj


def bind_torso_multi(obj, arm_obj):
    vg_hips = obj.vertex_groups.new(name="Hips")
    vg_sp = obj.vertex_groups.new(name="Spine")
    vg_ch = obj.vertex_groups.new(name="Chest")
    for v in obj.data.vertices:
        z = v.co.z
        if z < 0.68:
            w_sp = smoothstep(0.58, 0.68, z)
            vg_hips.add([v.index], 1.0 - w_sp, "REPLACE")
            if w_sp > 1e-4:
                vg_sp.add([v.index], w_sp, "REPLACE")
        else:
            w_ch = smoothstep(0.74, 0.85, z)
            vg_sp.add([v.index], 1.0 - w_ch, "REPLACE")
            if w_ch > 1e-4:
                vg_ch.add([v.index], w_ch, "REPLACE")
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj
    obj.parent = arm_obj


def skin_all_parts(arm_obj, head_objs, hair_objs, rib_l, rib_r, torso_objs, pouch_objs, jade_objs, arm_objs, skirt_panels, leg_objs, sword_objs, tassel_objs):
    for o in head_objs:
        if "Neck" in o.name:
            bind_z_blend(o, arm_obj, "Chest", "Head", 0.90, 0.97)
        else:
            bind_rigid(o, arm_obj, "Head")

    for o in hair_objs:
        bind_rigid(o, arm_obj, "Head")

    for o in rib_l:
        # Smooth blend from Head (top) -> HairRibbonL1 (mid) -> HairRibbonL2 (bottom)
        vg0 = o.vertex_groups.new(name="Head")
        vg1 = o.vertex_groups.new(name="HairRibbonL1")
        vg2 = o.vertex_groups.new(name="HairRibbonL2")
        for v in o.data.vertices:
            z = v.co.z
            if z > 1.25:
                w1 = smoothstep(1.40, 1.25, z)
                vg0.add([v.index], 1.0 - w1, "REPLACE")
                vg1.add([v.index], w1, "REPLACE")
            else:
                w2 = smoothstep(1.22, 0.98, z)
                vg1.add([v.index], 1.0 - w2, "REPLACE")
                vg2.add([v.index], w2, "REPLACE")
        mod = o.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj
        o.parent = arm_obj

    for o in rib_r:
        vg0 = o.vertex_groups.new(name="Head")
        vg1 = o.vertex_groups.new(name="HairRibbonR1")
        vg2 = o.vertex_groups.new(name="HairRibbonR2")
        for v in o.data.vertices:
            z = v.co.z
            if z > 1.25:
                w1 = smoothstep(1.40, 1.25, z)
                vg0.add([v.index], 1.0 - w1, "REPLACE")
                vg1.add([v.index], w1, "REPLACE")
            else:
                w2 = smoothstep(1.22, 0.98, z)
                vg1.add([v.index], 1.0 - w2, "REPLACE")
                vg2.add([v.index], w2, "REPLACE")
        mod = o.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj
        o.parent = arm_obj

    for o in torso_objs:
        if "WaistSash" in o.name or "BeltClasp" in o.name:
            bind_rigid(o, arm_obj, "Hips")
        elif "Capelet" in o.name or "InnerCollar" in o.name:
            bind_rigid(o, arm_obj, "Chest")
        else:
            bind_torso_multi(o, arm_obj)

    for o in pouch_objs:
        bind_rigid(o, arm_obj, "PouchBone")
    for o in jade_objs:
        bind_rigid(o, arm_obj, "JadeBone")

    for side in ("L", "R"):
        for o in arm_objs[side]:
            if "Sleeve" in o.name:
                bind_z_blend(o, arm_obj, f"Forearm.{side}", f"UpperArm.{side}", 0.62, 0.77)
            elif "Bracer" in o.name:
                bind_rigid(o, arm_obj, f"Forearm.{side}")
            else:
                bind_rigid(o, arm_obj, f"Hand.{side}")

    # Skirt panels smoothly blend from Hips at waist (z=0.58) to dedicated skirt flap bone (z=0.44)
    skirt_map = {
        "front": "SkirtFront",
        "front_trim": "SkirtFront",
        "back": "SkirtBack",
        "back_trim": "SkirtBack",
        "left": "SkirtL",
        "right": "SkirtR",
    }
    for key, o in skirt_panels.items():
        bind_z_blend(o, arm_obj, skirt_map[key], "Hips", 0.44, 0.58)

    for side in ("L", "R"):
        for o in leg_objs[side]:
            if "Leg" in o.name:
                bind_z_blend(o, arm_obj, f"Shin.{side}", f"Thigh.{side}", 0.28, 0.40)
            else:
                # Boot: ankle cuff blends gently to Shin, foot rigid to Foot
                bind_z_blend(o, arm_obj, f"Foot.{side}", f"Shin.{side}", 0.13, 0.20)

    for o in sword_objs:
        bind_rigid(o, arm_obj, "SwordBone")
    for o in tassel_objs:
        bind_rigid(o, arm_obj, "SwordTassel")


# ---------------------------------------------------------------------------
# 9. Blender 5.3 Slotted Action: 4-Frame Walk Cycle (Col 0..3 -> Frames 1..4)
# ---------------------------------------------------------------------------
def build_walk_cycle_action(arm_obj):
    """
    Create Blender 5.3 Slotted Action `WalkCycle` with 4 keyframes:
      Frame 1 (Col 0): Calm balanced Idle stance
      Frame 2 (Col 1): Left foot forward stride + natural arm counter-swing + fluttering skirt & ribbons
      Frame 3 (Col 2): Passing mid-stride (peak lift + passing right knee + trailing ribbons)
      Frame 4 (Col 3): Right foot forward stride (symmetric mirror of Col 1)
    Note on local pose bone Euler axes for downward-pointing limbs:
      Let's inspect/compute rotations cleanly using world-axis Euler converted to bone-local!
    """
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()

    act = bpy.data.actions.new(name="WalkCycle")
    slot = act.slots.new(id_type="OBJECT", name=arm_obj.name)
    arm_obj.animation_data.action = act
    arm_obj.animation_data.action_slot = slot
    anim_utils.action_ensure_channelbag_for_slot(act, slot)

    # Set all pose bones to XYZ Euler
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"

    # Helper: convert world-space Euler (pitch_X, roll_Y, yaw_Z) into bone's local pose space!
    # In our character coordinate system (facing -Y, +X left, +Z up):
    #   +pitch_X rotates (-Y) DOWN and (+Z) FORWARD (-Y)? Let's verify right-hand rule around +X:
    #     Thumb along +X -> fingers curl from +Y toward +Z, and from -Z toward +Y!
    #     Wait: for a leg pointing DOWN (-Z), rotating around +X by +theta moves (0,0,-1) to (0, +sin(theta), -cos(theta)) = BACKWARD (+Y)!
    #     Rotating around +X by -theta moves (0,0,-1) to (0, -sin(theta), -cos(theta)) = FORWARD (-Y)!!
    #   Let's verify for torso pointing UP (+Z):
    #     Rotating around +X by +theta moves (0,0,+1) to (0, -sin(theta), +cos(theta)) = LEAN FORWARD (-Y)!!
    def set_world_rot(pb, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0, loc_world=None):
        R_world = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), "XYZ").to_matrix()
        B_rest = pb.bone.matrix_local.to_3x3()
        R_local = B_rest.inverted() @ R_world @ B_rest
        pb.rotation_euler = R_local.to_euler("XYZ")
        if loc_world is not None:
            pb.location = B_rest.inverted() @ Vector(loc_world)
        else:
            pb.location = (0.0, 0.0, 0.0)

    def clear_pose():
        for pb in arm_obj.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_euler = (0.0, 0.0, 0.0)

    def key_all(frame: int):
        for pb in arm_obj.pose.bones:
            pb.keyframe_insert(data_path="location", frame=frame)
            pb.keyframe_insert(data_path="rotation_euler", frame=frame)

    pbs = arm_obj.pose.bones

    # ---- Frame 1 (Col 0): Calm Wuxia Idle ----
    clear_pose()
    set_world_rot(pbs["UpperArm.L"], rx_deg=2.0, ry_deg=5.0)
    set_world_rot(pbs["Forearm.L"], rx_deg=-10.0)
    set_world_rot(pbs["UpperArm.R"], rx_deg=2.0, ry_deg=-5.0)
    set_world_rot(pbs["Forearm.R"], rx_deg=-10.0)
    set_world_rot(pbs["HairRibbonL1"], rx_deg=5.0, ry_deg=3.0)
    set_world_rot(pbs["HairRibbonL2"], rx_deg=8.0)
    set_world_rot(pbs["HairRibbonR1"], rx_deg=6.0, ry_deg=-4.0)
    set_world_rot(pbs["HairRibbonR2"], rx_deg=10.0)
    key_all(1)

    # ---- Frame 2 (Col 1): Left Foot Forward Stride ----
    clear_pose()
    set_world_rot(pbs["Hips"], rx_deg=3.0, rz_deg=7.0, loc_world=(0.0, 0.0, -0.022))
    set_world_rot(pbs["Spine"], rx_deg=3.0, rz_deg=-6.0)
    set_world_rot(pbs["Chest"], rx_deg=2.0, rz_deg=-6.0)
    set_world_rot(pbs["Head"], rx_deg=-4.0, rz_deg=5.0)  # Keep head level & looking straight ahead!

    # Left leg strides forward (-rx moves downward leg toward -Y front!)
    set_world_rot(pbs["Thigh.L"], rx_deg=-30.0)
    set_world_rot(pbs["Shin.L"], rx_deg=10.0)
    set_world_rot(pbs["Foot.L"], rx_deg=-6.0)
    # Right leg pushes back cleanly while keeping BOTH boots readable in front/back views!
    set_world_rot(pbs["Thigh.R"], rx_deg=24.0)
    set_world_rot(pbs["Shin.R"], rx_deg=18.0)
    set_world_rot(pbs["Foot.R"], rx_deg=10.0)

    # Arms counter-swing: Right arm forward (-rx), Left arm back (+rx)
    set_world_rot(pbs["UpperArm.R"], rx_deg=-28.0, ry_deg=-6.0)
    set_world_rot(pbs["Forearm.R"], rx_deg=-24.0)
    set_world_rot(pbs["UpperArm.L"], rx_deg=26.0, ry_deg=7.0)
    set_world_rot(pbs["Forearm.L"], rx_deg=-10.0)

    # Skirt, ribbons & accessories dynamic follow-through!
    set_world_rot(pbs["SkirtFront"], rx_deg=-14.0)
    set_world_rot(pbs["SkirtBack"], rx_deg=12.0)
    set_world_rot(pbs["SkirtL"], ry_deg=6.0, rx_deg=-5.0)
    set_world_rot(pbs["SkirtR"], ry_deg=-6.0, rx_deg=6.0)
    set_world_rot(pbs["HairRibbonL1"], rx_deg=12.0, ry_deg=6.0)
    set_world_rot(pbs["HairRibbonL2"], rx_deg=16.0, ry_deg=5.0)
    set_world_rot(pbs["HairRibbonR1"], rx_deg=15.0, ry_deg=-5.0)
    set_world_rot(pbs["HairRibbonR2"], rx_deg=20.0, ry_deg=-6.0)
    set_world_rot(pbs["SwordBone"], ry_deg=3.0)
    set_world_rot(pbs["SwordTassel"], rx_deg=16.0, ry_deg=12.0)
    set_world_rot(pbs["PouchBone"], rx_deg=10.0, ry_deg=-6.0)
    set_world_rot(pbs["JadeBone"], rx_deg=-6.0, ry_deg=6.0)
    key_all(2)

    # ---- Frame 3 (Col 2): Passing Frame (Subtle Bounce + Crossing Stride) ----
    clear_pose()
    set_world_rot(pbs["Hips"], rx_deg=2.0, rz_deg=0.0, loc_world=(0.0, 0.0, 0.020))
    set_world_rot(pbs["Spine"], rx_deg=2.0)
    set_world_rot(pbs["Head"], rx_deg=-3.0)
    # Supporting left leg nearly straight, passing right knee moderately bent (both boots visible!)
    set_world_rot(pbs["Thigh.L"], rx_deg=4.0)
    set_world_rot(pbs["Shin.L"], rx_deg=4.0)
    set_world_rot(pbs["Thigh.R"], rx_deg=-10.0)
    set_world_rot(pbs["Shin.R"], rx_deg=18.0)
    set_world_rot(pbs["Foot.R"], rx_deg=-4.0)
    # Arms passing calmly near sides
    set_world_rot(pbs["UpperArm.L"], rx_deg=-5.0, ry_deg=5.0)
    set_world_rot(pbs["Forearm.L"], rx_deg=-14.0)
    set_world_rot(pbs["UpperArm.R"], rx_deg=6.0, ry_deg=-5.0)
    set_world_rot(pbs["Forearm.R"], rx_deg=-12.0)
    set_world_rot(pbs["SkirtFront"], rx_deg=-5.0)
    set_world_rot(pbs["SkirtBack"], rx_deg=7.0)
    set_world_rot(pbs["HairRibbonL1"], rx_deg=8.0, ry_deg=-4.0)
    set_world_rot(pbs["HairRibbonL2"], rx_deg=12.0)
    set_world_rot(pbs["HairRibbonR1"], rx_deg=10.0, ry_deg=4.0)
    set_world_rot(pbs["HairRibbonR2"], rx_deg=14.0)
    set_world_rot(pbs["SwordTassel"], rx_deg=10.0)
    key_all(3)

    # ---- Frame 4 (Col 3): Right Foot Forward Stride (Symmetric Mirror of Col 1) ----
    clear_pose()
    set_world_rot(pbs["Hips"], rx_deg=3.0, rz_deg=-7.0, loc_world=(0.0, 0.0, -0.022))
    set_world_rot(pbs["Spine"], rx_deg=3.0, rz_deg=6.0)
    set_world_rot(pbs["Chest"], rx_deg=2.0, rz_deg=6.0)
    set_world_rot(pbs["Head"], rx_deg=-4.0, rz_deg=-5.0)

    # Right leg strides forward, Left leg pushes back cleanly
    set_world_rot(pbs["Thigh.R"], rx_deg=-30.0)
    set_world_rot(pbs["Shin.R"], rx_deg=10.0)
    set_world_rot(pbs["Foot.R"], rx_deg=-6.0)
    set_world_rot(pbs["Thigh.L"], rx_deg=24.0)
    set_world_rot(pbs["Shin.L"], rx_deg=18.0)
    set_world_rot(pbs["Foot.L"], rx_deg=10.0)

    # Arms counter-swing: Left arm forward, Right arm back
    set_world_rot(pbs["UpperArm.L"], rx_deg=-28.0, ry_deg=6.0)
    set_world_rot(pbs["Forearm.L"], rx_deg=-24.0)
    set_world_rot(pbs["UpperArm.R"], rx_deg=26.0, ry_deg=-7.0)
    set_world_rot(pbs["Forearm.R"], rx_deg=-10.0)

    # Skirt, ribbons & accessories mirrored follow-through
    set_world_rot(pbs["SkirtFront"], rx_deg=-14.0)
    set_world_rot(pbs["SkirtBack"], rx_deg=12.0)
    set_world_rot(pbs["SkirtL"], ry_deg=6.0, rx_deg=6.0)
    set_world_rot(pbs["SkirtR"], ry_deg=-6.0, rx_deg=-5.0)
    set_world_rot(pbs["HairRibbonL1"], rx_deg=15.0, ry_deg=5.0)
    set_world_rot(pbs["HairRibbonL2"], rx_deg=20.0, ry_deg=6.0)
    set_world_rot(pbs["HairRibbonR1"], rx_deg=12.0, ry_deg=-6.0)
    set_world_rot(pbs["HairRibbonR2"], rx_deg=16.0, ry_deg=-5.0)
    set_world_rot(pbs["SwordBone"], ry_deg=-3.0)
    set_world_rot(pbs["SwordTassel"], rx_deg=16.0, ry_deg=-12.0)
    set_world_rot(pbs["PouchBone"], rx_deg=-10.0, ry_deg=-6.0)
    set_world_rot(pbs["JadeBone"], rx_deg=6.0, ry_deg=-6.0)
    key_all(4)

    return act, slot


# ---------------------------------------------------------------------------
# 10. Orthographic Camera + 3-Pass Pixel Rendering + 3D Beauty Preview
# ---------------------------------------------------------------------------
def setup_camera_and_render(scene):
    cam_data = bpy.data.cameras.new("OrthoSpriteCam")
    cam_data.type = "ORTHO"
    # Character height ~1.55m; projected with cos(16 deg) ≈ 1.49m
    # For 64x96 aspect (width:height = 2:3), Blender ortho_scale controls the LONG axis (height = 96px)!
    # We want character (1.51m vertical proj) to occupy ~71px out of 96px (leaves +2px for 1px outline = 73px, right inside 70-76px!).
    # ortho_scale = 1.51 * (96 / 71) ≈ 2.04m!
    cam_data.ortho_scale = 2.04
    cam_data.clip_start = 0.1
    cam_data.clip_end = 50.0
    cam_obj = bpy.data.objects.new("OrthoSpriteCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"  # At 64x96 samples=1, CPU renders 1 frame in 0.15s with zero GPU init overhead!
    scene.cycles.samples = 1
    scene.cycles.use_adaptive_sampling = False
    scene.cycles.use_denoising = False
    scene.cycles.pixel_filter_type = "BOX"
    scene.cycles.filter_width = 0.01  # Zero anti-aliasing blur!
    scene.cycles.max_bounces = 1
    scene.cycles.diffuse_bounces = 0
    scene.cycles.glossy_bounces = 0
    scene.cycles.transparent_max_bounces = 4
    scene.render.film_transparent = True
    scene.render.resolution_x = 64
    scene.render.resolution_y = 96
    scene.render.resolution_percentage = 100
    scene.render.image_settings.media_type = "IMAGE"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    return cam_obj


def aim_ortho_camera(cam_obj, azimuth_deg: float, pitch_deg: float = 16.0, target_z: float = 0.78, dist: float = 6.0):
    """
    Place ortho camera around (0, 0, target_z) at given azimuth & pitch:
      azimuth=0   -> (0, -R, +Z): Row 0 Down (character front faces viewer)
      azimuth=90  -> (+R, 0, +Z): Row 1 Left (character faces screen LEFT)
      azimuth=270 -> (-R, 0, +Z): Row 2 Right (character faces screen RIGHT)
      azimuth=180 -> (0, +R, +Z): Row 3 Up (character back faces viewer)
    """
    az = math.radians(azimuth_deg)
    pt = math.radians(pitch_deg)
    horiz = dist * math.cos(pt)
    dz = dist * math.sin(pt)
    cam_pos = Vector((horiz * math.sin(az), -horiz * math.cos(az), target_z + dz))
    target = Vector((0.0, 0.0, target_z))
    direction = target - cam_pos
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def compute_world_z_min(mesh_objs):
    deps = bpy.context.evaluated_depsgraph_get()
    zmin = 1e9
    zmax = -1e9
    for obj in mesh_objs:
        ev = obj.evaluated_get(deps)
        me = ev.to_mesh()
        mw = obj.matrix_world
        for v in me.vertices:
            wz = (mw @ v.co).z
            if wz < zmin:
                zmin = wz
            if wz > zmax:
                zmax = wz
        ev.to_mesh_clear()
    return zmin, zmax


def render_all_passes(scene, cam_obj, arm_obj, act, slot, mesh_objs, mats, reg_mats):
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    directions = [
        (0, "down", 0.0),
        (1, "left", 82.0),   # Subtle 8 deg hero-profile turn (classic HD-2D side view showing eye+nose cleanly!)
        (2, "right", 278.0),
        (3, "up", 180.0),
    ]

    # Measure grounding on frame 1
    arm_obj.animation_data.action = act
    arm_obj.animation_data.action_slot = slot
    scene.frame_set(1)
    bpy.context.view_layer.update()
    zmin, zmax = compute_world_z_min(mesh_objs)
    print(f"[QA] Idle Frame 1 world Z range: z_min={zmin:.4f}m, z_max={zmax:.4f}m (height={zmax - zmin:.4f}m)")

    # Pass 1: 4-Step Non-Plastic Cel Albedo (view_transform = 'Standard')
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_layers[0].material_override = None
    for obj in mesh_objs:
        obj.data.materials[0] = mats[obj["cel_mat_name"]]

    for row, dname, az in directions:
        aim_ortho_camera(cam_obj, az, pitch_deg=16.0, target_z=0.77)
        for col in range(4):
            scene.frame_set(col + 1)
            bpy.context.view_layer.update()
            scene.render.filepath = str(RAW_DIR / f"albedo_r{row}_c{col}.png")
            bpy.ops.render.render(write_still=True)

    # Pass 2: Exact Camera-Space OpenGL 3D Normal Map (view_transform = 'Raw')
    scene.view_settings.view_transform = "Raw"
    scene.view_layers[0].material_override = mats["Mat_NormalOverride"]
    for row, dname, az in directions:
        aim_ortho_camera(cam_obj, az, pitch_deg=16.0, target_z=0.77)
        for col in range(4):
            scene.frame_set(col + 1)
            bpy.context.view_layer.update()
            scene.render.filepath = str(RAW_DIR / f"normal_r{row}_c{col}.png")
            bpy.ops.render.render(write_still=True)

    # Pass 3: Exact Region-ID pass for hue-adaptive pixel outlining (view_transform = 'Raw')
    scene.view_layers[0].material_override = None
    for obj in mesh_objs:
        obj.data.materials[0] = reg_mats[obj["region_key"]]
    for row, dname, az in directions:
        aim_ortho_camera(cam_obj, az, pitch_deg=16.0, target_z=0.77)
        for col in range(4):
            scene.frame_set(col + 1)
            bpy.context.view_layer.update()
            scene.render.filepath = str(RAW_DIR / f"regid_r{row}_c{col}.png")
            bpy.ops.render.render(write_still=True)

    # Restore cel materials & render high-res 3D sculpt beauty turntables (front 3/4 + back 3/4)
    for obj in mesh_objs:
        obj.data.materials[0] = mats[obj["cel_mat_name"]]
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = 384
    scene.render.resolution_y = 512
    scene.cycles.samples = 16
    scene.cycles.filter_width = 1.2
    scene.frame_set(2)  # Dynamic walking stride pose!
    bpy.context.view_layer.update()
    cam_obj.data.ortho_scale = 1.92

    aim_ortho_camera(cam_obj, 28.0, pitch_deg=14.0, target_z=0.77)
    scene.render.filepath = str(RAW_DIR / "beauty_3d_front34.png")
    bpy.ops.render.render(write_still=True)

    aim_ortho_camera(cam_obj, 152.0, pitch_deg=14.0, target_z=0.77)
    scene.render.filepath = str(RAW_DIR / "beauty_3d_back34.png")
    bpy.ops.render.render(write_still=True)


def main():
    clear_scene()
    mats, reg_mats = create_all_materials()

    head_objs = build_head_and_neck(mats)
    hair_objs, rib_l, rib_r = build_hair_and_crown(mats)
    torso_objs, pouch_objs, jade_objs = build_torso_and_gear(mats)
    arm_objs = build_arms(mats)
    skirt_panels = build_split_skirt(mats)
    leg_objs = build_legs_and_boots(mats)
    sword_objs, tassel_objs, pommel_world = build_back_sword(mats)

    arm_obj = build_armature(pommel_world)
    skin_all_parts(
        arm_obj, head_objs, hair_objs, rib_l, rib_r,
        torso_objs, pouch_objs, jade_objs, arm_objs,
        skirt_panels, leg_objs, sword_objs, tassel_objs
    )
    act, slot = build_walk_cycle_action(arm_obj)

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    total_verts = sum(len(o.data.vertices) for o in mesh_objs)
    total_polys = sum(len(o.data.polygons) for o in mesh_objs)
    print(f"[BUILD] Created {len(mesh_objs)} sculpted mesh objects, {len(arm_obj.data.bones)} bones, base verts={total_verts}, polys={total_polys}")

    cam_obj = setup_camera_and_render(bpy.context.scene)

    # Save reproducible .blend before rendering
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))
    print(f"[BUILD] Saved {BLEND_PATH}")

    render_all_passes(bpy.context.scene, cam_obj, arm_obj, act, slot, mesh_objs, mats, reg_mats)
    print("[DONE] Rendered all 16 frames x 3 passes + 3D beauty previews.")


if __name__ == "__main__":
    main()
