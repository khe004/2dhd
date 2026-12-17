"""Build shore_rock_kit.glb (ShoreRock_01..05) in Blender 5.3 following parts.json & RULES.md."""

import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import tex_gen

EXPORTS_DIR = "/Users/kaihe/projects/2dhd/assets_build/exports"
OUT_GLB = os.path.join(EXPORTS_DIR, "shore_rock_kit.glb")
OUT_BLEND = os.path.join(SCRIPT_DIR, "shore_rock_kit.blend")
TEX_DIR = os.path.join(SCRIPT_DIR, "textures")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_cleaved_lobe(
    size: tuple[float, float, float],
    seed: int,
    n_cuts: int = 18,
    shelf_cut: bool = True,
) -> bmesh.types.BMesh:
    """Carve an angular multi-faceted boulder lobe by iterative cleavage plane bisection."""
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts[:])

    # Apply cleavage cuts around varied azimuths and pitches
    for i in range(n_cuts):
        az = (2.0 * math.pi * i / n_cuts) + rng.uniform(-0.22, 0.22)
        # Mix steep side planes, tilted shoulder planes, and flattish top planes
        if i % 5 == 0:
            el = rng.uniform(0.85, 1.35)  # top-ish facet
        elif i % 3 == 0:
            el = rng.uniform(0.35, 0.80)  # upper bevel facet
        else:
            el = rng.uniform(-0.25, 0.40)  # side cleavage

        nx = math.cos(el) * math.cos(az)
        ny = math.cos(el) * math.sin(az)
        nz = math.sin(el)
        n = Vector((nx, ny, nz)).normalized()

        # Distance from center scaled by directional extent
        ext = Vector((size[0] * 0.5, size[1] * 0.5, size[2] * 0.5))
        r_eff = math.sqrt((n.x * ext.x) ** 2 + (n.y * ext.y) ** 2 + (n.z * ext.z) ** 2)
        dist = r_eff * rng.uniform(0.68, 0.90)
        p = n * dist

        ret = bmesh.ops.bisect_plane(
            bm,
            geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
            dist=0.0001,
            plane_co=p,
            plane_no=n,
            clear_outer=True,
            clear_inner=False,
        )
        # Fill cut boundary cleanly
        cut_edges = [g for g in ret["geom_cut"] if isinstance(g, bmesh.types.BMEdge)]
        if cut_edges:
            bmesh.ops.contextual_create(bm, geom=cut_edges)

    if shelf_cut:
        # Add a crisp slanted upper rock ledge cleavage
        n_top = Vector((rng.uniform(-0.32, 0.32), rng.uniform(-0.28, 0.28), 1.0)).normalized()
        ret = bmesh.ops.bisect_plane(
            bm,
            geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
            dist=0.0001,
            plane_co=Vector((0.0, 0.0, size[2] * rng.uniform(0.28, 0.40))),
            plane_no=n_top,
            clear_outer=True,
            clear_inner=False,
        )
        cut_edges = [g for g in ret["geom_cut"] if isinstance(g, bmesh.types.BMEdge)]
        if cut_edges:
            bmesh.ops.contextual_create(bm, geom=cut_edges)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def create_lobe_object(name: str, bm: bmesh.types.BMesh, col: bpy.types.Collection) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def build_rock_mesh(
    name: str,
    lobes_spec: list[dict],
    bevel_width: float,
    col: bpy.types.Collection,
) -> bpy.types.Object:
    """Build a multi-lobe natural angular boulder with flat Z=0 bottom and bottom-center local origin."""
    lobe_objs = []
    for idx, spec in enumerate(lobes_spec):
        bm = make_cleaved_lobe(
            size=spec["size"],
            seed=spec["seed"],
            n_cuts=spec.get("cuts", 18),
            shelf_cut=spec.get("shelf", True),
        )
        rot = Euler([math.radians(a) for a in spec.get("rot_deg", (0, 0, 0))], "XYZ").to_matrix()
        bmesh.ops.rotate(bm, verts=bm.verts[:], matrix=rot)
        bmesh.ops.translate(bm, verts=bm.verts[:], vec=Vector(spec.get("offset", (0, 0, 0))))
        obj = create_lobe_object(f"_tmp_{name}_{idx}", bm, col)
        lobe_objs.append(obj)

    base_obj = lobe_objs[0]
    for extra in lobe_objs[1:]:
        mod = base_obj.modifiers.new(name="BoolUnion", type="BOOLEAN")
        mod.operation = "UNION"
        mod.solver = "FLOAT"
        mod.object = extra
        bpy.context.view_layer.objects.active = base_obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(extra, do_unlink=True)

    # Clean up boolean slivers, bevel sharp ridges, flatten bottom at z_cut, center XY and ground Z_min=0
    bm = bmesh.new()
    bm.from_mesh(base_obj.data)

    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.012)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=0.008)

    # Find current min/max Z and slice bottom cleanly (remove bottom 18% so rock sits broadly)
    zs = [v.co.z for v in bm.verts]
    z_min_raw, z_max_raw = min(zs), max(zs)
    z_cut = z_min_raw + (z_max_raw - z_min_raw) * 0.22
    ret = bmesh.ops.bisect_plane(
        bm,
        geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
        dist=0.0001,
        plane_co=Vector((0.0, 0.0, z_cut)),
        plane_no=Vector((0.0, 0.0, -1.0)),
        clear_outer=True,
        clear_inner=False,
    )
    cut_edges = [g for g in ret["geom_cut"] if isinstance(g, bmesh.types.BMEdge)]
    if cut_edges:
        bmesh.ops.contextual_create(bm, geom=cut_edges)

    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.008)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=0.006)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

    # Subtle 1-segment bevel on sharp ridges (> 24 deg) so light catches stone edges crisply
    sharp_edges = []
    for e in bm.edges:
        if len(e.link_faces) == 2:
            ang = e.link_faces[0].normal.angle(e.link_faces[1].normal, 0.0)
            if ang > math.radians(24.0):
                sharp_edges.append(e)
    if sharp_edges:
        bmesh.ops.bevel(
            bm,
            geom=sharp_edges,
            offset=bevel_width,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )

    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.004)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=0.004)
    # Triangulate cleanly to avoid any ngons from bevel/boolean
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])

    # Shift local vertices so local origin is at bottom center:
    # XY centered at bbox center, Z_min = 0.000m
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    cx = 0.5 * (min(xs) + max(xs))
    cy = 0.5 * (min(ys) + max(ys))
    cz = min(zs)
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=Vector((-cx, -cy, -cz)))

    # Clamp exact Z=0 vertices to avoid -1e-7 float noise
    for v in bm.verts:
        if abs(v.co.z) < 1e-4:
            v.co.z = 0.0

    bm.to_mesh(base_obj.data)
    bm.free()

    base_obj.name = name
    base_obj.data.name = name
    base_obj.data.polygons.foreach_set("use_smooth", [False] * len(base_obj.data.polygons))
    return base_obj


def bake_pixel_moss_rock_atlas(objs: list[bpy.types.Object], size: int = 256) -> tuple[bpy.types.Image, bpy.types.Image, bpy.types.Image]:
    """Rasterize a 3D-aware pixel-art blue-grey stone + mossy-top PBR atlas across all 5 rocks' UVs."""
    # Ensure all objects are selected for shared Smart UV packing
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(52.0), island_margin=0.028, correct_aspect=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Raster buffers in UV space (row 0 = bottom v=0, row size-1 = top v=1)
    covered = np.zeros((size, size), dtype=bool)
    pos_buf = np.zeros((size, size, 3), dtype=np.float32)
    nrm_buf = np.zeros((size, size, 3), dtype=np.float32)
    hfrac_buf = np.zeros((size, size), dtype=np.float32)
    rock_id_buf = np.zeros((size, size), dtype=np.int32)

    for r_idx, obj in enumerate(objs):
        me = obj.data
        uv_layer = me.uv_layers.active.data
        zs = [v.co.z for v in me.vertices]
        z_max = max(0.2, max(zs))

        for poly in me.polygons:
            if len(poly.vertices) < 3:
                continue
            # All faces are triangulated
            li0, li1, li2 = poly.loop_indices[0], poly.loop_indices[1], poly.loop_indices[2]
            uv0 = uv_layer[li0].uv
            uv1 = uv_layer[li1].uv
            uv2 = uv_layer[li2].uv

            p0 = me.vertices[poly.vertices[0]].co
            p1 = me.vertices[poly.vertices[1]].co
            p2 = me.vertices[poly.vertices[2]].co
            fn = poly.normal

            # Pixel bounding box
            u_min = max(0, int(math.floor(min(uv0.x, uv1.x, uv2.x) * size)) - 1)
            u_max = min(size - 1, int(math.ceil(max(uv0.x, uv1.x, uv2.x) * size)) + 1)
            v_min = max(0, int(math.floor(min(uv0.y, uv1.y, uv2.y) * size)) - 1)
            v_max = min(size - 1, int(math.ceil(max(uv0.y, uv1.y, uv2.y) * size)) + 1)

            denom = (uv1.y - uv2.y) * (uv0.x - uv2.x) + (uv2.x - uv1.x) * (uv0.y - uv2.y)
            if abs(denom) < 1e-10:
                continue

            for py in range(v_min, v_max + 1):
                vc = (py + 0.5) / size
                for px in range(u_min, u_max + 1):
                    uc = (px + 0.5) / size
                    w0 = ((uv1.y - uv2.y) * (uc - uv2.x) + (uv2.x - uv1.x) * (vc - uv2.y)) / denom
                    w1 = ((uv2.y - uv0.y) * (uc - uv2.x) + (uv0.x - uv2.x) * (vc - uv2.y)) / denom
                    w2 = 1.0 - w0 - w1
                    if w0 >= -0.02 and w1 >= -0.02 and w2 >= -0.02:
                        pos = p0 * w0 + p1 * w1 + p2 * w2
                        covered[py, px] = True
                        pos_buf[py, px] = (pos.x, pos.y, pos.z)
                        nrm_buf[py, px] = (fn.x, fn.y, fn.z)
                        hfrac_buf[py, px] = max(0.0, min(1.0, pos.z / z_max))
                        rock_id_buf[py, px] = r_idx

    # Dilate island borders by 3 pixels so UV sampling at edges never hits blank background
    for _ in range(3):
        uncov = ~covered
        if not np.any(uncov):
            break
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            shifted_cov = np.roll(covered, shift=(dy, dx), axis=(0, 1))
            fill = uncov & shifted_cov
            if np.any(fill):
                pos_buf[fill] = np.roll(pos_buf, shift=(dy, dx), axis=(0, 1))[fill]
                nrm_buf[fill] = np.roll(nrm_buf, shift=(dy, dx), axis=(0, 1))[fill]
                hfrac_buf[fill] = np.roll(hfrac_buf, shift=(dy, dx), axis=(0, 1))[fill]
                rock_id_buf[fill] = np.roll(rock_id_buf, shift=(dy, dx), axis=(0, 1))[fill]
                covered[fill] = True
                uncov = ~covered

    # Deterministic 3D voxel-quantized pixel noise for crisp pixel-art stone & moss
    # Quantize 3D coords to ~3.2cm pixel grid (~31 px/m)
    qx = np.floor(pos_buf[:, :, 0] * 32.0).astype(np.int64)
    qy = np.floor(pos_buf[:, :, 1] * 32.0).astype(np.int64)
    qz = np.floor(pos_buf[:, :, 2] * 32.0).astype(np.int64)
    yy, xx = np.mgrid[0:size, 0:size]

    h_fine = tex_gen._hash2d(qx + qz * 17, qy + rock_id_buf * 31, seed=101)
    h_coarse = tex_gen._hash2d((qx // 2) + (qz // 2) * 13, (qy // 2) + rock_id_buf * 19, seed=211)
    h_uv = tex_gen._hash2d(xx, yy, seed=307)

    # Rock base cool blue-grey palette (matching reference sunlit lakeside stones)
    stone_mid = np.array([0.56, 0.60, 0.61], dtype=np.float32)
    stone_dark = np.array([0.36, 0.40, 0.42], dtype=np.float32)
    stone_light = np.array([0.74, 0.77, 0.76], dtype=np.float32)

    # Strata bands + granular stone tone
    strata = np.sin(pos_buf[:, :, 2] * 16.0 + h_coarse * 2.2) * 0.5 + 0.5
    tone = 0.78 + 0.28 * strata + 0.18 * (h_coarse - 0.5) + 0.12 * (h_fine - 0.5)
    albedo = np.clip(stone_mid[None, None, :] * tone[:, :, None], 0.0, 1.0)

    # Crisp highlights on protruding upper edges / facets
    nz = nrm_buf[:, :, 2]
    facet_hi = (nz > 0.22) & (h_fine > 0.60)
    albedo[facet_hi] = albedo[facet_hi] * 0.68 + stone_light * 0.32

    # Subtle damp waterline base (z < 0.12m) & strata cracks (balanced, never obsidian-black)
    damp_mask = pos_buf[:, :, 2] < (0.10 + 0.04 * h_coarse)
    albedo[damp_mask] *= 0.78
    crack_mask = (strata < 0.15) & (h_fine < 0.42)
    albedo[crack_mask] = stone_dark * (0.88 + 0.16 * h_uv[crack_mask, None])

    # Top-facing moss cap with pixel-dithered transition!
    moss_score = nz * 0.75 + hfrac_buf * 0.35 + (h_coarse - 0.5) * 0.32 + (h_fine - 0.5) * 0.18
    is_moss = (moss_score > 0.60) & (pos_buf[:, :, 2] > 0.16) & (nz > 0.28)
    moss_deep = np.array([0.33, 0.44, 0.21], dtype=np.float32)
    moss_bright = np.array([0.52, 0.63, 0.29], dtype=np.float32)
    moss_mix = np.clip(0.35 + 0.55 * h_coarse + 0.25 * (h_fine - 0.5), 0.0, 1.0)
    moss_col = moss_deep[None, None, :] * (1.0 - moss_mix[:, :, None]) + moss_bright[None, None, :] * moss_mix[:, :, None]
    albedo[is_moss] = moss_col[is_moss]

    # Pixel-art roughness: moss matte (0.93), dry stone (0.82), damp base glossier (0.55)
    rough = np.clip(0.83 + 0.09 * (h_fine - 0.5) - 0.06 * (strata - 0.5), 0.70, 0.94)
    rough[damp_mask] = 0.56 + 0.08 * h_fine[damp_mask]
    rough[is_moss] = 0.93 + 0.03 * h_fine[is_moss]
    rough_rgb = np.repeat(rough[:, :, None], 3, axis=2)

    # Pixel micro-bump normal map (computed safely inside covered regions)
    height = 0.5 + 0.22 * strata + 0.18 * h_coarse + 0.12 * h_fine
    height[crack_mask] -= 0.18
    height[is_moss] += 0.08 * h_fine[is_moss]
    normal_rgb = tex_gen._height_to_normal(height, strength=1.8)

    img_albedo = tex_gen.make_packed_image("shore_rock_albedo", albedo, "sRGB", TEX_DIR)
    img_rough = tex_gen.make_packed_image("shore_rock_roughness", rough_rgb, "Non-Color", TEX_DIR)
    img_normal = tex_gen.make_packed_image("shore_rock_normal", normal_rgb, "Non-Color", TEX_DIR)
    return img_albedo, img_rough, img_normal


def main():
    os.makedirs(EXPORTS_DIR, exist_ok=True)
    os.makedirs(TEX_DIR, exist_ok=True)
    clear_scene()
    col = bpy.context.scene.collection

    # 5 distinct natural multi-faceted riverside boulders (~0.9m to 1.6m diameter)
    rock_specs = [
        {
            "name": "ShoreRock_01",  # Broad stepped riverside ledge rock (~1.45m)
            "pos": (-3.6, 0.0, 0.0),
            "bevel": 0.020,
            "lobes": [
                {"size": (1.42, 1.12, 0.78), "seed": 101, "cuts": 18, "offset": (0.0, 0.0, 0.0), "rot_deg": (4, -6, 12)},
                {"size": (0.95, 0.78, 0.55), "seed": 102, "cuts": 15, "offset": (0.28, -0.18, -0.08), "rot_deg": (-5, 8, -24)},
            ],
        },
        {
            "name": "ShoreRock_02",  # Tall craggy accent boulder (~1.15m wide, ~0.92m tall)
            "pos": (-1.8, 0.0, 0.0),
            "bevel": 0.022,
            "lobes": [
                {"size": (1.08, 0.92, 1.16), "seed": 203, "cuts": 20, "offset": (0.0, 0.0, 0.0), "rot_deg": (8, 12, -18)},
                {"size": (0.76, 0.72, 0.68), "seed": 204, "cuts": 16, "offset": (-0.24, 0.14, -0.22), "rot_deg": (-10, -6, 35)},
            ],
        },
        {
            "name": "ShoreRock_03",  # Twin-peaked / split-tier boulder (~1.55m)
            "pos": (0.0, 0.0, 0.0),
            "bevel": 0.020,
            "lobes": [
                {"size": (1.18, 1.04, 0.96), "seed": 305, "cuts": 18, "offset": (-0.22, 0.04, 0.0), "rot_deg": (-6, 9, 15)},
                {"size": (0.96, 0.88, 0.74), "seed": 306, "cuts": 16, "offset": (0.34, -0.10, -0.10), "rot_deg": (7, -11, -30)},
            ],
        },
        {
            "name": "ShoreRock_04",  # Compact angular chiseled shoreline stone (~0.95m)
            "pos": (1.8, 0.0, 0.0),
            "bevel": 0.018,
            "lobes": [
                {"size": (0.96, 0.88, 0.74), "seed": 407, "cuts": 18, "offset": (0.0, 0.0, 0.0), "rot_deg": (6, -9, 42)},
            ],
        },
        {
            "name": "ShoreRock_05",  # Wide elongated bank-retaining boulder (~1.58m)
            "pos": (3.6, 0.0, 0.0),
            "bevel": 0.020,
            "lobes": [
                {"size": (1.54, 1.02, 0.86), "seed": 509, "cuts": 20, "offset": (0.0, 0.0, 0.0), "rot_deg": (-4, 5, -14)},
                {"size": (0.92, 0.82, 0.64), "seed": 510, "cuts": 15, "offset": (-0.34, 0.16, -0.10), "rot_deg": (9, 4, 28)},
            ],
        },
    ]

    rock_objs = []
    for spec in rock_specs:
        obj = build_rock_mesh(spec["name"], spec["lobes"], spec["bevel"], col)
        rock_objs.append(obj)

    # Bake UV-mapped pixel-art stone + moss-top PBR maps
    img_alb, img_rgh, img_nrm = bake_pixel_moss_rock_atlas(rock_objs, size=256)
    mat_rock = tex_gen.build_pbr_material("mat_shore_rock", img_alb, img_rgh, img_nrm, normal_strength=0.60)

    # Assign material and separate kit pieces cleanly along X while keeping each rock's local origin at bottom center!
    for spec, obj in zip(rock_specs, rock_objs):
        obj.data.materials.append(mat_rock)
        obj.location = Vector(spec["pos"])
        # Verify local grounding and dimensions
        xs = [v.co.x for v in obj.data.vertices]
        ys = [v.co.y for v in obj.data.vertices]
        zs = [v.co.z for v in obj.data.vertices]
        tris = len(obj.data.polygons)
        print(
            f"[Rock] {obj.name}: tris={tris}, "
            f"dims=({max(xs)-min(xs):.2f}x{max(ys)-min(ys):.2f}x{max(zs)-min(zs):.2f})m, "
            f"local_z_min={min(zs):.4f}m, center=({0.5*(min(xs)+max(xs)):.3f},{0.5*(min(ys)+max(ys)):.3f})"
        )

    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_draco_mesh_compression_enable=False,
    )
    print(f"[Export] Wrote {OUT_GLB}")


if __name__ == "__main__":
    main()
