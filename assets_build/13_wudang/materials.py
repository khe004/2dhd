"""Blender 5.3 PBR pixel-art material factory for Wudang assets.

Follows assets_build/RULES.md:
- Strict colorspace separation: sRGB (BaseColor/Emission) vs Non-Color (Normal/Roughness)
- Closest interpolation for crisp HD-2D pixels
- Pack all images into .blend / .glb so exports are self-contained
"""
from pathlib import Path
import bpy

TEX_DIR = Path(__file__).resolve().parent / "textures"
_MAT_CACHE: dict[str, bpy.types.Material] = {}


def reset_cache() -> None:
    _MAT_CACHE.clear()


def _load_image(filename: str, colorspace: str) -> bpy.types.Image:
    path = str(TEX_DIR / filename)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    try:
        img.pack()
    except Exception:
        pass
    return img


def _make_tex_node(nodes, img: bpy.types.Image, loc: tuple[float, float]):
    t = nodes.new("ShaderNodeTexImage")
    t.image = img
    t.interpolation = "Closest"
    t.location = loc
    return t


def get_pbr_mat(
    name: str,
    prefix: str,
    metallic: float = 0.0,
    roughness_fallback: float = 0.85,
    normal_strength: float = 1.0,
    tint: tuple[float, float, float, float] = (1.0, 1.0, 1.0, 1.0),
) -> bpy.types.Material:
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness_fallback
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    albedo_path = TEX_DIR / f"{prefix}_albedo.png"
    if albedo_path.exists():
        tex_a = _make_tex_node(nodes, _load_image(albedo_path.name, "sRGB"), (-380, 220))
        if tint != (1.0, 1.0, 1.0, 1.0):
            mix = nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = tint
            mix.location = (-120, 220)
            links.new(tex_a.outputs["Color"], mix.inputs["A"])
            links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = tint

    rough_path = TEX_DIR / f"{prefix}_roughness.png"
    if rough_path.exists():
        tex_r = _make_tex_node(nodes, _load_image(rough_path.name, "Non-Color"), (-380, -40))
        links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    norm_path = TEX_DIR / f"{prefix}_normal.png"
    if norm_path.exists():
        tex_n = _make_tex_node(nodes, _load_image(norm_path.name, "Non-Color"), (-380, -320))
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.location = (-120, -280)
        nmap.inputs["Strength"].default_value = normal_strength
        links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    _MAT_CACHE[name] = mat
    return mat


def get_emissive_mat(
    name: str,
    albedo_file: str,
    emission_file: str,
    strength: float = 2.6,
    roughness: float = 0.65,
) -> bpy.types.Material:
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Emission Strength"].default_value = strength
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_a = _make_tex_node(nodes, _load_image(albedo_file, "sRGB"), (-300, 180))
    links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
    tex_e = _make_tex_node(nodes, _load_image(emission_file, "sRGB"), (-300, -120))
    links.new(tex_e.outputs["Color"], bsdf.inputs["Emission Color"])

    _MAT_CACHE[name] = mat
    return mat


def get_plaque_mat(name: str, albedo_file: str) -> bpy.types.Material:
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Roughness"].default_value = 0.55
    bsdf.inputs["Metallic"].default_value = 0.15
    bsdf.inputs["Emission Strength"].default_value = 0.35
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_a = _make_tex_node(nodes, _load_image(albedo_file, "sRGB"), (-300, 120))
    links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(tex_a.outputs["Color"], bsdf.inputs["Emission Color"])

    _MAT_CACHE[name] = mat
    return mat


def get_alpha_leaves_mat(name: str, filename: str) -> bpy.types.Material:
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Roughness"].default_value = 0.88
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_a = _make_tex_node(nodes, _load_image(filename, "sRGB"), (-320, 120))
    links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(tex_a.outputs["Alpha"], bsdf.inputs["Alpha"])

    # glTF MASK export for crisp binary alpha scissor
    mat.blend_method = "CLIP" if hasattr(mat, "blend_method") else "OPAQUE"
    if hasattr(mat, "alpha_threshold"):
        mat.alpha_threshold = 0.45
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = False

    _MAT_CACHE[name] = mat
    return mat


def get_banner_mat(name: str, filename: str) -> bpy.types.Material:
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Roughness"].default_value = 0.92
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_a = _make_tex_node(nodes, _load_image(filename, "sRGB"), (-300, 120))
    links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = False

    _MAT_CACHE[name] = mat
    return mat
