"""Blender 5.3 Principled BSDF pixel-art PBR material builder for 01_teahouse.

Follows RULES.md & blender-5.3-api-gotchas.md strictly:
- Exact 9 required material names from parts.json
- sRGB for Base Color / Emission; Non-Color for Normal / Roughness
- TEX_IMAGE interpolation = 'Closest' for crisp HD-2D pixel art
- All images packed via img.pack() for self-contained GLB export
"""

import os
import bpy

from config import MATERIAL_SLOTS, TEX_DIR


def _load_packed_image(filename: str, colorspace: str) -> bpy.types.Image:
    path = os.path.join(TEX_DIR, filename)
    if not os.path.exists(path):
        raise FileNotFoundError(f"Missing generated texture: {path}. Run gen_textures.py first.")
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    img.pack()
    return img


def _get_principled_bsdf(mat: bpy.types.Material):
    nt = mat.node_tree
    for n in nt.nodes:
        if n.type == "BSDF_PRINCIPLED":
            return n
    raise RuntimeError(f"Material {mat.name} has no BSDF_PRINCIPLED node")


def _add_tex_node(nt, filename: str, colorspace: str, loc=(-420, 0)):
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = _load_packed_image(filename, colorspace)
    node.interpolation = "Closest"
    node.extension = "REPEAT"
    node.location = loc
    return node


def _build_pbr_mat(
    name: str,
    prefix: str,
    roughness_fallback: float = 0.78,
    normal_strength: float = 0.85,
    specular: float = 0.35,
    metallic: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = _get_principled_bsdf(mat)

    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular

    tex_alb = _add_tex_node(nt, f"{prefix}_albedo.png", "sRGB", (-460, 260))
    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])

    rough_path = os.path.join(TEX_DIR, f"{prefix}_roughness.png")
    if os.path.exists(rough_path):
        tex_r = _add_tex_node(nt, f"{prefix}_roughness.png", "Non-Color", (-460, -20))
        nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = roughness_fallback

    norm_path = os.path.join(TEX_DIR, f"{prefix}_normal.png")
    if os.path.exists(norm_path):
        tex_n = _add_tex_node(nt, f"{prefix}_normal.png", "Non-Color", (-680, -300))
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nmap.location = (-360, -300)
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def _build_emissive_mat(
    name: str,
    albedo_file: str,
    emission_file: str,
    emission_strength: float,
    roughness: float = 0.58,
    clamp_uv: bool = False,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = _get_principled_bsdf(mat)

    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25

    tex_alb = _add_tex_node(nt, albedo_file, "sRGB", (-460, 220))
    tex_emi = _add_tex_node(nt, emission_file, "sRGB", (-460, -80))
    if clamp_uv:
        tex_alb.extension = "EXTEND"
        tex_emi.extension = "EXTEND"

    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex_emi.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def build_all_materials():
    """Return ordered list of all 9 required Blender materials matching MATERIAL_SLOTS."""
    mats = {
        "mat_stone_block": _build_pbr_mat("mat_stone_block", "stone_block", normal_strength=0.90, specular=0.28),
        "mat_stone_dark": _build_pbr_mat("mat_stone_dark", "stone_dark", normal_strength=0.95, specular=0.30),
        "mat_redwood": _build_pbr_mat("mat_redwood", "redwood", normal_strength=0.65, specular=0.36),
        "mat_wood_plank": _build_pbr_mat("mat_wood_plank", "wood_plank", normal_strength=0.75, specular=0.30),
        "mat_plaster": _build_pbr_mat("mat_plaster", "plaster", normal_strength=0.55, specular=0.18),
        "mat_roof_tile": _build_pbr_mat("mat_roof_tile", "roof_tile", normal_strength=1.05, specular=0.48),
        "mat_lattice_emissive": _build_emissive_mat(
            "mat_lattice_emissive",
            "lattice_albedo.png",
            "lattice_emission.png",
            emission_strength=1.85,
            roughness=0.72,
            clamp_uv=True,
        ),
        "mat_lantern_emissive": _build_emissive_mat(
            "mat_lantern_emissive",
            "lantern_albedo.png",
            "lantern_emission.png",
            emission_strength=2.25,
            roughness=0.55,
            clamp_uv=False,
        ),
        "mat_plaque_cuihu": _build_emissive_mat(
            "mat_plaque_cuihu",
            "plaque_cuihu_albedo.png",
            "plaque_cuihu_emission.png",
            emission_strength=1.10,
            roughness=0.42,
            clamp_uv=True,
        ),
    }
    return [mats[name] for name in MATERIAL_SLOTS]
