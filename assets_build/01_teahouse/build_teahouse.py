#!/usr/bin/env python3
"""Master headless Blender 5.3 builder for 01_teahouse (teahouse.glb).

Usage:
  /opt/homebrew/bin/blender --background --factory-startup \
    --python /Users/kaihe/projects/2dhd/assets_build/01_teahouse/build_teahouse.py
"""

import os
import sys
import bpy
import bmesh

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from config import (
    BLEND_OUT,
    EXPORT_GLB,
    ENVELOPE_ENG,
    MATERIAL_SLOTS,
)
from materials import build_all_materials
from bmesh_utils import finalize_bmesh_to_object
from part_plinth_steps import build_plinth_and_steps
from part_structure_walls import build_structure_and_walls
from part_roof_eaves import build_roof_and_eaves
from part_plaque_lanterns import build_plaque_object, build_lantern_objects


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def check_contract_bounds():
    """Verify evaluated Blender world vertices match Engine Local envelope in parts.json."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_b = [1e9, 1e9, 1e9]
    max_b = [-1e9, -1e9, -1e9]
    total_tris = 0
    used_mats = set()

    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        ev = obj.evaluated_get(depsgraph)
        me = ev.to_mesh()
        mw = obj.matrix_world
        for v in me.vertices:
            co = mw @ v.co
            for i in range(3):
                if co[i] < min_b[i]:
                    min_b[i] = co[i]
                if co[i] > max_b[i]:
                    max_b[i] = co[i]
        total_tris += sum(max(0, len(p.vertices) - 2) for p in me.polygons)
        for m in obj.data.materials:
            if m:
                used_mats.add(m.name)
        ev.to_mesh_clear()

    # Convert Blender bounds -> Engine Local Y-up: ex=bx, ey=bz, ez=-by
    eng_x = (round(min_b[0], 4), round(max_b[0], 4))
    eng_y = (round(min_b[2], 4), round(max_b[2], 4))
    eng_z = (round(-max_b[1], 4), round(-min_b[1], 4))

    print(f"[build_teahouse] Total triangles: {total_tris} (budget <= 38000)")
    print(f"[build_teahouse] Engine local X: {eng_x} (envelope {ENVELOPE_ENG['x']})")
    print(f"[build_teahouse] Engine local Y: {eng_y} (envelope {ENVELOPE_ENG['y']})")
    print(f"[build_teahouse] Engine local Z: {eng_z} (envelope {ENVELOPE_ENG['z']})")
    print(f"[build_teahouse] Materials present ({len(used_mats)}): {sorted(used_mats)}")

    missing = [m for m in MATERIAL_SLOTS if m not in used_mats]
    if missing:
        raise RuntimeError(f"Missing required material slots: {missing}")

    tol = 0.02
    if eng_x[0] < ENVELOPE_ENG["x"][0] - tol or eng_x[1] > ENVELOPE_ENG["x"][1] + tol:
        print(f"[WARN] X exceeds envelope: {eng_x} vs {ENVELOPE_ENG['x']}")
    if eng_y[0] < ENVELOPE_ENG["y"][0] - tol or eng_y[1] > ENVELOPE_ENG["y"][1] + tol:
        print(f"[WARN] Y exceeds envelope: {eng_y} vs {ENVELOPE_ENG['y']}")
    if eng_z[0] < ENVELOPE_ENG["z"][0] - tol or eng_z[1] > ENVELOPE_ENG["z"][1] + tol:
        print(f"[WARN] Z exceeds envelope: {eng_z} vs {ENVELOPE_ENG['z']}")


def main():
    clear_scene()
    materials = build_all_materials()

    # Build main architectural sub-assemblies cleanly into low-DrawCall static mesh
    bm_arch = bmesh.new()
    build_plinth_and_steps(bm_arch)
    build_structure_and_walls(bm_arch)
    build_roof_and_eaves(bm_arch)
    finalize_bmesh_to_object(bm_arch, "Teahouse_Architecture", materials)

    # Build dedicated Plaque & 4 Named Lantern objects (Lantern_0..3)
    build_plaque_object(materials)
    build_lantern_objects(materials)

    bpy.context.view_layer.update()
    check_contract_bounds()

    # Save .blend for inspection/debugging
    os.makedirs(os.path.dirname(BLEND_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)

    # Export standard uncompressed GLB matching RULES.md exact flags
    os.makedirs(os.path.dirname(EXPORT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=EXPORT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_draco_mesh_compression_enable=False,
    )
    size_kb = os.path.getsize(EXPORT_GLB) / 1024.0
    print(f"[build_teahouse] Exported {EXPORT_GLB} ({size_kb:.1f} KB)")


if __name__ == "__main__":
    main()
