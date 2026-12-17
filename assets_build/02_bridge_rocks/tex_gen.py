"""Pixel-art PBR texture generator for 02_bridge_rocks (Blender 5.3 compliant).

Creates crisp Closest-filtered sRGB BaseColor, Non-Color Roughness, and Non-Color Normal
maps packed directly into Blender images for self-contained GLB export.
"""

import os
import bpy
import numpy as np


def srgb_to_linear(arr: np.ndarray) -> np.ndarray:
    """Convert sRGB [0..1] array to scene-linear floats for Blender img.pixels."""
    a = np.clip(arr, 0.0, 1.0).astype(np.float32)
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).astype(np.float32)


def _hash2d(x: np.ndarray, y: np.ndarray, seed: int = 0) -> np.ndarray:
    n = (x.astype(np.int64) * 374761393 + y.astype(np.int64) * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    n = n ^ (n >> 16)
    return (n & 0xFFFF).astype(np.float32) / 65535.0


def _height_to_normal(height: np.ndarray, strength: float = 2.2) -> np.ndarray:
    """Convert 2D tileable height field [0..1] to tangent-space RGB normal [0..1]."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(height, dtype=np.float32)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    rgb = np.stack([nx / norm * 0.5 + 0.5, ny / norm * 0.5 + 0.5, nz / norm * 0.5 + 0.5], axis=-1)
    return np.clip(rgb, 0.0, 1.0).astype(np.float32)


def make_packed_image(name: str, rgb_data: np.ndarray, colorspace: str, out_dir: str | None = None) -> bpy.types.Image:
    """Create a Blender Image with colorspace set BEFORE foreach_set, then pack it."""
    h, w, _ = rgb_data.shape
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])

    img = bpy.data.images.new(name=name, width=w, height=h, alpha=False, float_buffer=False)
    # CRITICAL Blender 5.3 rule: set colorspace BEFORE foreach_set!
    img.colorspace_settings.name = colorspace

    rgba = np.ones((h, w, 4), dtype=np.float32)
    if colorspace == "sRGB":
        rgba[:, :, :3] = srgb_to_linear(rgb_data)
    else:
        rgba[:, :, :3] = np.clip(rgb_data, 0.0, 1.0).astype(np.float32)

    img.pixels.foreach_set(rgba.ravel())
    img.update()

    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
        path = os.path.join(out_dir, f"{name}.png")
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()

    img.pack()
    return img


def generate_stone_textures(
    prefix: str,
    size: int = 64,
    base_rgb: tuple[float, float, float] = (0.68, 0.69, 0.65),
    dark_rgb: tuple[float, float, float] = (0.44, 0.46, 0.44),
    highlight_rgb: tuple[float, float, float] = (0.82, 0.83, 0.78),
    moss_tint: float = 0.10,
    rows: int = 4,
    cols: int = 2,
    seed: int = 11,
    rough_base: float = 0.84,
    out_dir: str | None = None,
) -> tuple[bpy.types.Image, bpy.types.Image, bpy.types.Image]:
    """Generate crisp tileable Chinese limestone/granite pixel-art PBR maps (fine chiseled grain, no giant cutting seams)."""
    yy, xx = np.mgrid[0:size, 0:size]

    # Fine 2x2 and 1x1 pixel chisel stone grain + horizontal bush-hammered dressing
    grain = _hash2d(xx, yy, seed=seed + 7)
    fine = _hash2d(xx // 2, yy // 2, seed=seed + 19)
    strata = _hash2d(xx // 4, yy // 2, seed=seed + 31)
    chisel_band = np.sin(yy * (2.0 * np.pi / 16.0) + strata * 1.4) * 0.5 + 0.5

    albedo = np.zeros((size, size, 3), dtype=np.float32)
    base_arr = np.array(base_rgb, dtype=np.float32)
    dark_arr = np.array(dark_rgb, dtype=np.float32)
    hi_arr = np.array(highlight_rgb, dtype=np.float32)
    moss_arr = np.array([0.40, 0.49, 0.27], dtype=np.float32)

    tone = 0.88 + 0.14 * (strata - 0.5) + 0.14 * (fine - 0.5) + 0.10 * (grain - 0.5) + 0.06 * (chisel_band - 0.5)
    albedo[:, :, :] = base_arr[None, None, :] * tone[:, :, None]

    # Crisp sunlit pixel highlights & mineral flecks
    hi_mask = (fine > 0.74) & (grain > 0.52)
    albedo[hi_mask] = albedo[hi_mask] * 0.72 + hi_arr * 0.28

    pit_mask = (fine < 0.20) & (grain < 0.42)
    albedo[pit_mask] = albedo[pit_mask] * 0.70 + dark_arr * 0.30

    # Subtle weathering / moss lichen speckles
    moss_mask = (strata > 0.72) & (fine > 0.58) & (grain > 0.48)
    if moss_tint > 0:
        albedo[moss_mask] = albedo[moss_mask] * (1.0 - moss_tint) + moss_arr * moss_tint

    albedo = np.clip(albedo, 0.0, 1.0)

    # Height for normal map (crisp stone dressing micro-relief)
    height = 0.55 + 0.20 * fine + 0.14 * grain + 0.10 * strata + 0.06 * chisel_band
    height[pit_mask] -= 0.16
    height[hi_mask] += 0.10
    normal_rgb = _height_to_normal(height, strength=1.8)

    rough = np.clip(rough_base + 0.10 * (grain - 0.5) - 0.06 * (fine - 0.5), 0.70, 0.94)
    rough[pit_mask] = 0.94
    rough_rgb = np.repeat(rough[:, :, None], 3, axis=2)

    img_albedo = make_packed_image(f"{prefix}_albedo", albedo, "sRGB", out_dir)
    img_rough = make_packed_image(f"{prefix}_roughness", rough_rgb, "Non-Color", out_dir)
    img_normal = make_packed_image(f"{prefix}_normal", normal_rgb, "Non-Color", out_dir)
    return img_albedo, img_rough, img_normal


def generate_carved_stone_textures(
    prefix: str,
    size: int = 64,
    base_rgb: tuple[float, float, float] = (0.56, 0.59, 0.58),
    out_dir: str | None = None,
) -> tuple[bpy.types.Image, bpy.types.Image, bpy.types.Image]:
    """Generate finer-grained carved limestone/granite for voussoirs, posts, and railings."""
    yy, xx = np.mgrid[0:size, 0:size]
    grain = _hash2d(xx, yy, seed=41)
    fine = _hash2d(xx // 2, yy // 2, seed=53)
    chisel = _hash2d(xx // 4, yy, seed=67)

    base_arr = np.array(base_rgb, dtype=np.float32)
    tone = 0.90 + 0.14 * (fine - 0.5) + 0.10 * (grain - 0.5) + 0.08 * (chisel - 0.5)
    albedo = np.clip(base_arr[None, None, :] * tone[:, :, None], 0.0, 1.0)

    # Subtle sunlit mineral flecks & weathered moss
    hi = (fine > 0.75) & (grain > 0.55)
    albedo[hi] = np.minimum(1.0, albedo[hi] * 1.12)
    fleck = (fine < 0.24) & (grain > 0.60)
    albedo[fleck] = albedo[fleck] * 0.82 + np.array([0.38, 0.46, 0.26], dtype=np.float32) * 0.18

    height = 0.55 + 0.20 * fine + 0.15 * grain + 0.08 * chisel
    normal_rgb = _height_to_normal(height, strength=1.6)

    rough = np.clip(0.78 + 0.10 * (grain - 0.5) - 0.04 * (fine - 0.5), 0.66, 0.93)
    rough_rgb = np.repeat(rough[:, :, None], 3, axis=2)

    img_albedo = make_packed_image(f"{prefix}_albedo", albedo, "sRGB", out_dir)
    img_rough = make_packed_image(f"{prefix}_roughness", rough_rgb, "Non-Color", out_dir)
    img_normal = make_packed_image(f"{prefix}_normal", normal_rgb, "Non-Color", out_dir)
    return img_albedo, img_rough, img_normal


def build_pbr_material(
    mat_name: str,
    img_albedo: bpy.types.Image,
    img_rough: bpy.types.Image,
    img_normal: bpy.types.Image,
    normal_strength: float = 0.65,
) -> bpy.types.Material:
    """Create a Blender 5.3 Principled BSDF material with Closest pixel-art filtering."""
    if mat_name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[mat_name])

    mat = bpy.data.materials.new(name=mat_name)
    # In Blender 5.3, new materials already have node_tree
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Specular IOR Level"].default_value = 0.35
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Base Color
    tex_col = nodes.new("ShaderNodeTexImage")
    tex_col.location = (-320, 220)
    tex_col.image = img_albedo
    tex_col.interpolation = "Closest"
    links.new(tex_col.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness
    tex_rgh = nodes.new("ShaderNodeTexImage")
    tex_rgh.location = (-320, -40)
    tex_rgh.image = img_rough
    tex_rgh.interpolation = "Closest"
    links.new(tex_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    # Normal Map
    tex_nrm = nodes.new("ShaderNodeTexImage")
    tex_nrm.location = (-480, -300)
    tex_nrm.image = img_normal
    tex_nrm.interpolation = "Closest"

    nrm_map = nodes.new("ShaderNodeNormalMap")
    nrm_map.location = (-160, -300)
    nrm_map.space = "TANGENT"
    nrm_map.inputs["Strength"].default_value = normal_strength
    links.new(tex_nrm.outputs["Color"], nrm_map.inputs["Color"])
    links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat
