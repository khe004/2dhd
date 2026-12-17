"""Shared coordinate contract, dimensions, and unified Xieshan roof math for 01_teahouse.

All architectural coordinates in this module are authored in Engine Local Y-up space
matching parts.json (+X right, +Y up, +Z front toward main camera), and converted to
Blender Z-up via to_blender(ex, ey, ez) = (ex, -ez, ey).
Exporting with export_yup=True maps Blender (bx, by, bz) -> Engine (bx, bz, -by) = (ex, ey, ez).
"""

import math
import os

WORK_DIR = "/Users/kaihe/projects/2dhd/assets_build/01_teahouse"
TEX_DIR = os.path.join(WORK_DIR, "textures")
EXPORT_GLB = "/Users/kaihe/projects/2dhd/assets_build/exports/teahouse.glb"
BLEND_OUT = os.path.join(WORK_DIR, "teahouse.blend")
PREVIEW_OUT = "/Users/kaihe/projects/2dhd/assets_build/previews/01_teahouse_preview.jpg"

# Envelope in Engine Local Y-up (parts.json)
ENVELOPE_ENG = {
    "x": (-3.65, 3.65),
    "y": (-0.30, 5.55),
    "z": (-2.75, 3.15),
}

# Required 9 material slots (parts.json)
MATERIAL_SLOTS = [
    "mat_stone_block",
    "mat_stone_dark",
    "mat_redwood",
    "mat_wood_plank",
    "mat_plaster",
    "mat_roof_tile",
    "mat_lattice_emissive",
    "mat_lantern_emissive",
    "mat_plaque_cuihu",
]

MAT_IDX = {name: i for i, name in enumerate(MATERIAL_SLOTS)}

# Plinth & Steps (Engine Local Y-up)
PLINTH_HALF_X = 2.70
PLINTH_HALF_Z = 2.00
PLINTH_BOTTOM_Y = -0.25
PLINTH_TOP_Y = 0.67
PLINTH_CAP_H = 0.065
PLINTH_CAP_OVERHANG = 0.065

STEPS_HALF_X = 1.10
STEPS_Z_START = 2.00
STEPS_Z_END = 2.95
STEPS_TOP_Y = 0.67
STEPS_BOTTOM_Y = 0.04
STEPS_COUNT = 5

# Columns & Framing (Engine Local Y-up)
COL_XS = [-2.40, -0.85, 0.85, 2.40]
COL_ZS = [-1.70, 0.15, 1.75]
COL_BASE_Y = 0.67
COL_EAVE_BEAM_Y = 2.97

# Enclosure Walls (recessed behind outer veranda columns)
WALL_FRONT_Z = 1.22
WALL_BACK_Z = -1.62
WALL_SIDE_X = 2.16
DOOR_HALF_W = 0.70
INTERIOR_FLOOR_Y = 0.69

# Plaque (Engine Local Y-up)
PLAQUE_CENTER = (0.0, 2.76, 1.88)
PLAQUE_W = 1.58
PLAQUE_H = 0.50

# Lantern Anchors (Engine Local Y-up, exact parts.json contract)
LANTERN_ANCHORS = [
    ("Lantern_0", (-2.95, 2.68, 1.95)),
    ("Lantern_1", (-2.22, 2.54, 2.05)),
    ("Lantern_2", (2.18, 2.54, 2.05)),
    ("Lantern_3", (-2.95, 2.68, -1.25)),
]

# Unified Xieshan Roof Geometry Constants (Engine Local Y-up)
# Upper gable section spans |x| <= ROOF_RIDGE_HALF_X, |z| <= ROOF_GABLE_HALF_Z
# Lower hipped 4-slope skirt sweeps from gable line to outer eave perimeter
ROOF_RIDGE_HALF_X = 1.90
ROOF_RIDGE_Y = 5.18          # Ridge crest base height (finials rise to ~5.50 <= 5.55)
ROOF_GABLE_HALF_Z = 1.06     # Where vertical triangular gable ends & hipped skirt begins
ROOF_SPLIT_Y = 4.20          # Height along gable-to-hip transition line
ROOF_EAVE_HALF_X = 3.33      # Outer side eave before corner flare (keeps max |X| <= 3.62 <= 3.65)
ROOF_EAVE_HALF_Z = 2.44      # Outer front/back eave before corner flare (keeps min Z >= -2.72 >= -2.75)
ROOF_EAVE_Y = 3.24           # Center eave height (strictly >= 3.18, clears plaque from main cam!)
ROOF_CORNER_LIFT = 0.43      # Graceful upturned corner lift (飞檐翘角)
ROOF_CORNER_FLARE_X = 0.13   # Outward X sweep at the 4 flying corners
ROOF_CORNER_FLARE_Z = 0.11   # Outward Z sweep at the 4 flying corners

# Main camera in Engine Local space (derived from parts.json world main_camera - teahouse world pos)
# World cam (-1.85, 8.35, 22.8) - Teahouse (4.2, 0.71, -1.4) = (-6.05, 7.64, 24.20)
MAIN_CAM_LOCAL_ENG = (-6.05, 7.64, 24.20)
MAIN_CAM_TARGET_LOCAL_ENG = (-0.25, 2.05, 0.20)


def to_blender(ex: float, ey: float, ez: float):
    """Convert Engine Local Y-up (ex, ey, ez) -> Blender Z-up (bx, by, bz)."""
    return (ex, -ez, ey)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def roof_upper_y(vu: float) -> float:
    """Height on upper gable slope, vu in [0 (ridge), 1 (gable split)]. Concave curve."""
    # Gentle concave curve with steeper top near ridge
    sag = 1.0 - math.pow(1.0 - vu, 1.32)
    return lerp(ROOF_RIDGE_Y, ROOF_SPLIT_Y, sag)


def roof_lower_base_y(vl: float) -> float:
    """Base height on lower hipped skirt (before corner lift), vl in [0 (split), 1 (eave)]."""
    # Continues concave flattening gracefully toward eave
    sag = 1.0 - math.pow(1.0 - vl, 1.48)
    return lerp(ROOF_SPLIT_Y, ROOF_EAVE_Y, sag)


def roof_corner_lift(abs_u: float, vl: float) -> float:
    """Smooth flying-eave corner lift (飞檐翘角) shared identically by front/back and side slopes."""
    return math.pow(max(0.0, abs_u), 2.55) * math.pow(max(0.0, vl), 1.95) * ROOF_CORNER_LIFT


def roof_corner_flare(abs_u: float, vl: float):
    """Outward diagonal tip sweep at the 4 flying corners, shared identically on seams."""
    f = math.pow(max(0.0, abs_u), 2.8) * math.pow(max(0.0, vl), 2.1)
    return f * ROOF_CORNER_FLARE_X, f * ROOF_CORNER_FLARE_Z


def roof_eval_upper_fb(u: float, vu: float, sign_z: float):
    """Upper front (+1) or back (-1) gable slope in Engine Local Y-up.
    u in [-1, 1] along X; vu in [0 (ridge), 1 (split line)].
    """
    ex = u * ROOF_RIDGE_HALF_X
    ez = sign_z * (vu * ROOF_GABLE_HALF_Z)
    ey = roof_upper_y(vu)
    return (ex, ey, ez)


def roof_eval_lower_fb(u: float, vl: float, sign_z: float):
    """Lower front (+1) or back (-1) hipped skirt in Engine Local Y-up.
    u in [-1, 1] along X; vl in [0 (split line), 1 (outer eave)].
    At |u|=1, mathematically identical to roof_eval_lower_side(|u|=1, vl, sign_x=sign(u)).
    """
    half_x = lerp(ROOF_RIDGE_HALF_X, ROOF_EAVE_HALF_X, vl)
    fx, fz = roof_corner_flare(abs(u), vl)
    sign_x = 1.0 if u >= 0.0 else -1.0
    ex = u * half_x + sign_x * fx
    ez = sign_z * (lerp(ROOF_GABLE_HALF_Z, ROOF_EAVE_HALF_Z, vl) + fz)
    ey = roof_lower_base_y(vl) + roof_corner_lift(abs(u), vl)
    return (ex, ey, ez)


def roof_eval_lower_side(u: float, vl: float, sign_x: float):
    """Lower right (+1) or left (-1) side hipped skirt in Engine Local Y-up.
    u in [-1, 1] along Z; vl in [0 (gable wall line), 1 (outer side eave)].
    At |u|=1, mathematically identical to roof_eval_lower_fb(|u|=1, vl, sign_z=sign(u)).
    """
    half_z = lerp(ROOF_GABLE_HALF_Z, ROOF_EAVE_HALF_Z, vl)
    fx, fz = roof_corner_flare(abs(u), vl)
    sign_z = 1.0 if u >= 0.0 else -1.0
    ex = sign_x * (lerp(ROOF_RIDGE_HALF_X, ROOF_EAVE_HALF_X, vl) + fx)
    ez = u * half_z + sign_z * fz
    ey = roof_lower_base_y(vl) + roof_corner_lift(abs(u), vl)
    return (ex, ey, ez)


def roof_eval_hip_seam(vl: float, sign_x: float, sign_z: float):
    """Exact 3D curve of the 4 corner hip ridges (戗脊) for vl in [0, 1]."""
    return roof_eval_lower_fb(sign_x, vl, sign_z)


def roof_height_at_xz(ex: float, ez: float) -> float:
    """Approximate roof surface height ey at any (ex, ez) beneath the roof (used for lantern cords)."""
    ax = abs(ex)
    az = abs(ez)
    # Check if in upper gable zone
    if ax <= ROOF_RIDGE_HALF_X and az <= ROOF_GABLE_HALF_Z:
        vu = az / max(1e-5, ROOF_GABLE_HALF_Z)
        return roof_upper_y(vu)
    # Check whether point falls in front/back lower skirt or side lower skirt
    # Seam line from (R_x, G_z) to (E_x, E_z)
    vl_z = (az - ROOF_GABLE_HALF_Z) / max(1e-5, ROOF_EAVE_HALF_Z - ROOF_GABLE_HALF_Z)
    vl_x = (ax - ROOF_RIDGE_HALF_X) / max(1e-5, ROOF_EAVE_HALF_X - ROOF_RIDGE_HALF_X)
    vl = max(0.0, min(1.0, max(vl_z, vl_x)))
    if vl_z >= vl_x:
        half_x = lerp(ROOF_RIDGE_HALF_X, ROOF_EAVE_HALF_X, vl)
        u = min(1.0, ax / max(1e-5, half_x))
    else:
        half_z = lerp(ROOF_GABLE_HALF_Z, ROOF_EAVE_HALF_Z, vl)
        u = min(1.0, az / max(1e-5, half_z))
    return roof_lower_base_y(vl) + roof_corner_lift(u, vl)
