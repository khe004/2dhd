"""Build stone_arch_bridge.glb in Blender 5.3 following parts.json & RULES.md."""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import tex_gen

EXPORTS_DIR = "/Users/kaihe/projects/2dhd/assets_build/exports"
OUT_GLB = os.path.join(EXPORTS_DIR, "stone_arch_bridge.glb")
OUT_BLEND = os.path.join(SCRIPT_DIR, "stone_arch_bridge.blend")
TEX_DIR = os.path.join(SCRIPT_DIR, "textures")


def deck_z(x: float) -> float:
    """Exact walkable deck curve from parts.json: y_top(lx) = 0.67 + 0.94*(1 - (lx/2.60)^2)."""
    ax = abs(x)
    if ax <= 2.60:
        return 0.67 + 0.94 * (1.0 - (x / 2.60) ** 2)
    # Taper gently over final 0.05m end threshold into bank cobble
    t = min(1.0, (ax - 2.60) / 0.05)
    return 0.67 - 0.03 * t


def arch_z(x: float) -> float:
    """Exact semi-elliptical arch opening from parts.json for |lx| < 1.65."""
    ax = abs(x)
    if ax >= 1.65:
        return 0.02
    return 0.02 + math.sqrt(max(0.0, 1.65 * 1.65 - ax * ax)) * 0.80


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def new_mesh_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, col: bpy.types.Collection) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    # Flat-shaded faceted look on crisp chamfered stonework? Use smooth by angle or flat:
    # For HD-2D crisp stone blocks, sharp edges via angle-based split/flat look crisp without Gouraud mush.
    mesh.polygons.foreach_set("use_smooth", [False] * len(mesh.polygons))
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def apply_box_uv(bm: bmesh.types.BMesh, tex_scale: float = 0.5):
    """Assign world-space triplanar box UVs to all loops in bmesh (tex_scale = tiles per meter)."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * tex_scale, co.y * tex_scale
            elif ay >= ax:
                u, v = co.x * tex_scale, co.z * tex_scale
            else:
                u, v = co.y * tex_scale, co.z * tex_scale
            loop[uv_layer].uv = (u, v)


def add_chamfered_box(bm: bmesh.types.BMesh, center: Vector, size: Vector, bevel: float = 0.012, rot_y: float = 0.0):
    """Add a beveled rectangular stone block into bm."""
    tmp = bmesh.new()
    bmesh.ops.create_cube(tmp, size=1.0)
    bmesh.ops.scale(tmp, vec=size, verts=tmp.verts[:])
    if bevel > 0.0:
        bmesh.ops.bevel(
            tmp,
            geom=tmp.edges[:],
            offset=min(bevel, min(size.x, size.y, size.z) * 0.25),
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    if abs(rot_y) > 1e-6:
        bmesh.ops.rotate(tmp, verts=tmp.verts[:], matrix=Matrix.Rotation(rot_y, 3, "Y"))
    bmesh.ops.translate(tmp, verts=tmp.verts[:], vec=center)

    # Copy tmp into bm
    vmap = {}
    for v in tmp.verts:
        vmap[v.index] = bm.verts.new(v.co)
    for f in tmp.faces:
        try:
            bm.faces.new([vmap[v.index] for v in f.verts])
        except ValueError:
            pass
    tmp.free()


def build_core_and_cornice(bm_stone: bmesh.types.BMesh):
    """Build watertight bridge structural core, abutments down to z=-0.35m, arch soffit, and curved cornice."""
    # 1. Structural solid core (y in [-0.885, 0.885])
    n_x = 40
    xs = [-2.65 + 5.30 * i / n_x for i in range(n_x + 1)]

    def core_bot(x: float) -> float:
        if abs(x) < 1.65:
            return arch_z(x) + 0.012  # recessed slightly behind voussoirs
        return -0.35

    def core_top(x: float) -> float:
        return deck_z(x) - 0.018

    y_half = 0.885
    rings = []
    for x in xs:
        zb = core_bot(x)
        zt = core_top(x)
        v0 = bm_stone.verts.new((x, -y_half, zb))
        v1 = bm_stone.verts.new((x, y_half, zb))
        v2 = bm_stone.verts.new((x, y_half, zt))
        v3 = bm_stone.verts.new((x, -y_half, zt))
        rings.append((v0, v1, v2, v3))

    for i in range(len(rings) - 1):
        a0, a1, a2, a3 = rings[i]
        b0, b1, b2, b3 = rings[i + 1]
        # Bottom, Top, Front (-Y), Back (+Y)
        bm_stone.faces.new((a0, b0, b1, a1))
        bm_stone.faces.new((a3, a2, b2, b3))
        bm_stone.faces.new((a0, a3, b3, b0))
        bm_stone.faces.new((a1, b1, b2, a2))

    # End caps at x = -2.65 and +2.65
    a0, a1, a2, a3 = rings[0]
    bm_stone.faces.new((a0, a1, a2, a3))
    b0, b1, b2, b3 = rings[-1]
    bm_stone.faces.new((b0, b3, b2, b1))

    # 2. Stepped abutment footings descending to z = -0.35m for |x| in [1.65, 2.66]
    for side_sign in (-1.0, 1.0):
        # Lower submerged footing (-0.35 to 0.06)
        add_chamfered_box(
            bm_stone,
            center=Vector((side_sign * 2.155, 0.0, -0.145)),
            size=Vector((1.03, 1.92, 0.41)),
            bevel=0.015,
        )
        # Waterline collar course (0.04 to 0.24)
        add_chamfered_box(
            bm_stone,
            center=Vector((side_sign * 2.16, 0.0, 0.14)),
            size=Vector((1.01, 1.88, 0.20)),
            bevel=0.014,
        )

    # 3. Curved cornice / stringcourse along both sides just below walkway (|y| = 0.89..0.955)
    n_c = 28
    c_xs = [-2.65 + 5.30 * i / n_c for i in range(n_c + 1)]
    for side_y in (-1.0, 1.0):
        y_in = side_y * 0.87
        y_out = side_y * 0.955
        c_rings = []
        for x in c_xs:
            zt = deck_z(x) + 0.004
            zb = zt - 0.078
            if side_y < 0:
                p0 = bm_stone.verts.new((x, y_out, zb + 0.012))
                p1 = bm_stone.verts.new((x, y_in, zb))
                p2 = bm_stone.verts.new((x, y_in, zt))
                p3 = bm_stone.verts.new((x, y_out, zt - 0.010))
            else:
                p0 = bm_stone.verts.new((x, y_in, zb))
                p1 = bm_stone.verts.new((x, y_out, zb + 0.012))
                p2 = bm_stone.verts.new((x, y_out, zt - 0.010))
                p3 = bm_stone.verts.new((x, y_in, zt))
            c_rings.append((p0, p1, p2, p3))
        for i in range(len(c_rings) - 1):
            a0, a1, a2, a3 = c_rings[i]
            b0, b1, b2, b3 = c_rings[i + 1]
            bm_stone.faces.new((a0, b0, b1, a1))
            bm_stone.faces.new((a3, a2, b2, b3))
            bm_stone.faces.new((a0, a3, b3, b0))
            bm_stone.faces.new((a1, b1, b2, a2))
        a0, a1, a2, a3 = c_rings[0]
        bm_stone.faces.new((a0, a1, a2, a3))
        b0, b1, b2, b3 = c_rings[-1]
        bm_stone.faces.new((b0, b3, b2, b1))


def build_spandrel_ashlar(bm_stone: bmesh.types.BMesh):
    """Build staggered chamfered ashlar masonry stone blocks on front/back spandrel walls & abutments."""
    # Horizontal courses from abutment base z = -0.34 up to z = 1.48
    course_heights = [
        (-0.34, -0.14),
        (-0.14, 0.06),
        (0.06, 0.24),
        (0.24, 0.44),
        (0.44, 0.64),
        (0.64, 0.84),
        (0.84, 1.04),
        (1.04, 1.24),
        (1.24, 1.44),
    ]
    for c_idx, (z0, z1) in enumerate(course_heights):
        zm = 0.5 * (z0 + z1)
        ch = (z1 - z0) - 0.012
        block_w = 0.44
        offset = (c_idx % 2) * (block_w * 0.5)
        x_start = -2.64 + offset
        x = x_start
        while x < 2.60:
            x0 = max(-2.64, x)
            x1 = min(2.64, x + block_w - 0.012)
            x += block_w
            if x1 - x0 < 0.14:
                continue
            xm = 0.5 * (x0 + x1)

            # Submerged / lower abutment footing courses sit on wider footing wall (|x| >= 1.66)
            if z1 <= 0.25:
                if min(abs(x0), abs(x1)) < 1.66:
                    continue
                y_face = 0.935 if z1 <= 0.07 else 0.915
                add_chamfered_box(
                    bm_stone,
                    center=Vector((xm, -y_face, zm)),
                    size=Vector((x1 - x0, 0.065, ch)),
                    bevel=0.010,
                )
                add_chamfered_box(
                    bm_stone,
                    center=Vector((xm, y_face, zm)),
                    size=Vector((x1 - x0, 0.065, ch)),
                    bevel=0.010,
                )
                continue

            # Clip against deck cornice (deck_z - 0.072)
            top_lim = min(deck_z(x0), deck_z(xm), deck_z(x1)) - 0.072
            if z1 > top_lim:
                z_top_eff = min(z1, top_lim)
                if z_top_eff - z0 < 0.075:
                    continue
                zm_eff = 0.5 * (z0 + z_top_eff)
                ch_eff = (z_top_eff - z0) - 0.010
            else:
                zm_eff = zm
                ch_eff = ch

            # Tuck cleanly up to behind the voussoir ring (r >= 1.06 at center, >= 1.03 at inner corner)
            r_center = math.sqrt((xm / 1.65) ** 2 + (max(0.0, zm_eff - 0.02) / 1.32) ** 2)
            r_inner = min(
                math.sqrt((xx / 1.65) ** 2 + (max(0.0, zz - 0.02) / 1.32) ** 2)
                for xx in (x0, x1)
                for zz in (z0, zm_eff)
            )
            if r_center < 1.08 or r_inner < 1.02:
                continue

            for side_y in (-1.0, 1.0):
                add_chamfered_box(
                    bm_stone,
                    center=Vector((xm, side_y * 0.895, zm_eff)),
                    size=Vector((x1 - x0, 0.065, ch_eff)),
                    bevel=0.010,
                )


def build_voussoirs(bm_trim: bmesh.types.BMesh):
    """Build 21 independent wedge-shaped arch voussoir stones with proud keystone."""
    # Sample 400 points along semi-ellipse to compute uniform arc-length angles
    n_dense = 400
    pts = []
    cum_len = [0.0]
    for i in range(n_dense + 1):
        th = math.pi * i / n_dense
        px = -1.65 * math.cos(th)
        pz = 0.02 + 1.32 * math.sin(th)
        pts.append((th, px, pz))
        if i > 0:
            dx = px - pts[i - 1][1]
            dz = pz - pts[i - 1][2]
            cum_len.append(cum_len[-1] + math.hypot(dx, dz))
    total_len = cum_len[-1]

    def theta_at_frac(frac: float) -> float:
        target = frac * total_len
        for k in range(len(cum_len) - 1):
            if cum_len[k + 1] >= target:
                t = (target - cum_len[k]) / max(1e-8, cum_len[k + 1] - cum_len[k])
                return pts[k][0] * (1.0 - t) + pts[k + 1][0] * t
        return math.pi

    n_voussoirs = 21
    gap_frac = 0.004  # crisp stone joint gap between wedges

    for i in range(n_voussoirs):
        f0 = i / n_voussoirs + (gap_frac if i > 0 else 0.0)
        f1 = (i + 1) / n_voussoirs - (gap_frac if i < n_voussoirs - 1 else 0.0)
        th0 = theta_at_frac(f0)
        th1 = theta_at_frac(f1)
        is_keystone = (i == n_voussoirs // 2)

        def ellipse_pt_and_normal(th: float) -> tuple[Vector, Vector]:
            px = -1.65 * math.cos(th)
            pz = 0.02 + 1.32 * math.sin(th)
            # Outward normal of (x/1.65)^2 + ((z-0.02)/1.32)^2 = 1
            nx = px / (1.65 * 1.65)
            nz = (pz - 0.02) / (1.32 * 1.32)
            nlen = math.hypot(nx, nz) + 1e-8
            return Vector((px, 0.0, pz)), Vector((nx / nlen, 0.0, nz / nlen))

        p0_in, n0 = ellipse_pt_and_normal(th0)
        p1_in, n1 = ellipse_pt_and_normal(th1)

        # Radial stone thickness: slightly thicker near springers, proud keystone at crown
        th_mid = 0.5 * (th0 + th1)
        base_rad = 0.175 + 0.045 * (abs(math.cos(th_mid)) ** 1.4)
        if is_keystone:
            rad_thick = 0.222
            y_outer = 0.985
        else:
            rad_thick = base_rad
            y_outer = 0.955

        # Ensure outer crown never exceeds deck_z(x) - 0.035
        p0_out = p0_in + n0 * rad_thick
        p1_out = p1_in + n1 * rad_thick
        p0_out.z = min(p0_out.z, deck_z(p0_out.x) - 0.035)
        p1_out.z = min(p1_out.z, deck_z(p1_out.x) - 0.035)

        # Build extruded wedge block with chamfered front/back edges
        # Put 1-segment chamfer on the exposed front/back face rim
        tmp = bmesh.new()
        y_in = -y_outer
        y_out = y_outer
        # Create 8 corners
        v00 = tmp.verts.new((p0_in.x, y_in, p0_in.z))
        v10 = tmp.verts.new((p1_in.x, y_in, p1_in.z))
        v11 = tmp.verts.new((p1_out.x, y_in, p1_out.z))
        v01 = tmp.verts.new((p0_out.x, y_in, p0_out.z))

        w00 = tmp.verts.new((p0_in.x, y_out, p0_in.z))
        w10 = tmp.verts.new((p1_in.x, y_out, p1_in.z))
        w11 = tmp.verts.new((p1_out.x, y_out, p1_out.z))
        w01 = tmp.verts.new((p0_out.x, y_out, p0_out.z))

        tmp.faces.new((v00, v01, v11, v10))  # front (-Y)
        tmp.faces.new((w00, w10, w11, w01))  # back (+Y)
        tmp.faces.new((v00, v10, w10, w00))  # intrados
        tmp.faces.new((v01, w01, w11, v11))  # extrados
        tmp.faces.new((v00, w00, w01, v01))  # side 0
        tmp.faces.new((v10, v11, w11, w10))  # side 1

        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=0.010, segments=1, affect="EDGES", clamp_overlap=True)

        vmap = {}
        for v in tmp.verts:
            vmap[v.index] = bm_trim.verts.new(v.co)
        for f in tmp.faces:
            try:
                bm_trim.faces.new([vmap[v.index] for v in f.verts])
            except ValueError:
                pass
        tmp.free()


def build_stepped_deck_slabs(bm_stone: bmesh.types.BMesh):
    """Build stepped micro-raised stone deck slabs adhering strictly within +-0.015m of deck_z(x)."""
    # Crown center slab [-0.14, 0.14]
    # Left 10 slabs [-2.60, -0.14], Right 10 slabs [0.14, 2.60]
    slab_specs = []
    slab_specs.append((-0.14, 0.14, True))

    n_side = 10
    for s in range(n_side):
        # Right side (going uphill toward 0)
        x_up = 0.14 + (2.60 - 0.14) * s / n_side
        x_down = 0.14 + (2.60 - 0.14) * (s + 1) / n_side
        slab_specs.append((x_up + 0.006, x_down - 0.006, False))
        # Left side symmetric
        slab_specs.append((-x_down + 0.006, -x_up - 0.006, False))

    # End threshold slabs [-2.65, -2.60] and [2.60, 2.65]
    slab_specs.append((-2.65, -2.604, True))
    slab_specs.append((2.604, 2.65, True))

    y_half = 0.72  # slight tuck under parapet sills at |y| = 0.725
    thickness = 0.055

    for x0, x1, is_flat_crown in slab_specs:
        if is_flat_crown:
            if abs(x0) < 0.2:
                zt0 = zt1 = 1.610  # crown
            else:
                zt0 = deck_z(x0)
                zt1 = deck_z(x1)
        else:
            # Make uphill edge slightly lower (-0.009m) and downhill edge slightly proud (+0.009m)
            # to create a crisp stone step riser while staying <= 0.015m from exact deck_z(x)!
            if x1 <= 0:  # left side: x0 is downhill, x1 is uphill
                zt0 = deck_z(x0) + 0.009
                zt1 = deck_z(x1) - 0.009
            else:       # right side: x0 is uphill, x1 is downhill
                zt0 = deck_z(x0) - 0.009
                zt1 = deck_z(x1) + 0.009

        tmp = bmesh.new()
        v0 = tmp.verts.new((x0, -y_half, zt0 - thickness))
        v1 = tmp.verts.new((x1, -y_half, zt1 - thickness))
        v2 = tmp.verts.new((x1, y_half, zt1 - thickness))
        v3 = tmp.verts.new((x0, y_half, zt0 - thickness))

        t0 = tmp.verts.new((x0, -y_half, zt0))
        t1 = tmp.verts.new((x1, -y_half, zt1))
        t2 = tmp.verts.new((x1, y_half, zt1))
        t3 = tmp.verts.new((x0, y_half, zt0))

        tmp.faces.new((t0, t1, t2, t3))
        tmp.faces.new((v0, v3, v2, v1))
        tmp.faces.new((v0, v1, t1, t0))
        tmp.faces.new((v2, v3, t3, t2))
        tmp.faces.new((v0, t0, t3, v3))
        tmp.faces.new((v1, v2, t2, t1))

        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=0.008, segments=1, affect="EDGES", clamp_overlap=True)

        vmap = {}
        for v in tmp.verts:
            vmap[v.index] = bm_stone.verts.new(v.co)
        for f in tmp.faces:
            try:
                bm_stone.faces.new([vmap[v.index] for v in f.verts])
            except ValueError:
                pass
        tmp.free()


def build_parapets_and_posts(bm_stone: bmesh.types.BMesh, bm_trim: bmesh.types.BMesh):
    """Build 6 carved lotus-capped posts (望柱) & curved chamfered rail panels per side (inner clear 1.40m)."""
    n_posts = 6
    post_xs = [-2.42 + 4.84 * i / (n_posts - 1) for i in range(n_posts)]
    post_ys = [-0.80, 0.80]  # inner face at +-0.70m => 1.40m clear walkway!

    for py in post_ys:
        for px in post_xs:
            pz = deck_z(px)
            # 1. Base plinth (embedded -0.025m into cornice)
            add_chamfered_box(bm_stone, Vector((px, py, pz + 0.020)), Vector((0.20, 0.20, 0.090)), bevel=0.010)
            # 2. Main square shaft (chamfered corners)
            add_chamfered_box(bm_stone, Vector((px, py, pz + 0.265)), Vector((0.165, 0.165, 0.420)), bevel=0.014)
            # 3. Carved lotus collar molding (trim)
            add_chamfered_box(bm_trim, Vector((px, py, pz + 0.495)), Vector((0.205, 0.205, 0.048)), bevel=0.012)
            # 4. Carved octagonal/stepped lotus cloud cap (望柱柱头)
            add_chamfered_box(bm_trim, Vector((px, py, pz + 0.538)), Vector((0.175, 0.175, 0.042)), bevel=0.014)

            # Sculpted lotus bud dome on top
            tmp = bmesh.new()
            bmesh.ops.create_cone(
                tmp,
                cap_ends=True,
                cap_tris=False,
                segments=8,
                radius1=0.072,
                radius2=0.024,
                depth=0.068,
            )
            bmesh.ops.translate(tmp, verts=tmp.verts[:], vec=Vector((px, py, pz + 0.592)))
            vmap = {v.index: bm_trim.verts.new(v.co) for v in tmp.verts}
            for f in tmp.faces:
                try:
                    bm_trim.faces.new([vmap[v.index] for v in f.verts])
                except ValueError:
                    pass
            tmp.free()

        # Curved chamfered stone rail panels between posts
        for s in range(n_posts - 1):
            x_a = post_xs[s] + 0.078
            x_b = post_xs[s + 1] - 0.078
            n_sub = 6
            xs_sub = [x_a + (x_b - x_a) * k / n_sub for k in range(n_sub + 1)]

            def sweep_curved_beam(bm_target, y_center: float, half_w: float, z_off_bot: float, z_off_top: float, bevel_edge: float = 0.012):
                rings = []
                for x in xs_sub:
                    zb = deck_z(x) + z_off_bot
                    zt = deck_z(x) + z_off_top
                    if bevel_edge > 0:
                        # 6-point beveled profile (chamfered top corners)
                        v0 = bm_target.verts.new((x, y_center - half_w, zb))
                        v1 = bm_target.verts.new((x, y_center + half_w, zb))
                        v2 = bm_target.verts.new((x, y_center + half_w, zt - bevel_edge))
                        v3 = bm_target.verts.new((x, y_center + half_w - bevel_edge, zt))
                        v4 = bm_target.verts.new((x, y_center - half_w + bevel_edge, zt))
                        v5 = bm_target.verts.new((x, y_center - half_w, zt - bevel_edge))
                        rings.append((v0, v1, v2, v3, v4, v5))
                    else:
                        v0 = bm_target.verts.new((x, y_center - half_w, zb))
                        v1 = bm_target.verts.new((x, y_center + half_w, zb))
                        v2 = bm_target.verts.new((x, y_center + half_w, zt))
                        v3 = bm_target.verts.new((x, y_center - half_w, zt))
                        rings.append((v0, v1, v2, v3))

                m = len(rings[0])
                for k in range(len(rings) - 1):
                    r0 = rings[k]
                    r1 = rings[k + 1]
                    for j in range(m):
                        jn = (j + 1) % m
                        bm_target.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
                bm_target.faces.new(tuple(reversed(rings[0])))
                bm_target.faces.new(tuple(rings[-1]))

            # Bottom sill curb (stone)
            sweep_curved_beam(bm_stone, py, half_w=0.072, z_off_bot=-0.020, z_off_top=0.095, bevel_edge=0.012)
            # Recessed middle stone rail panel (trim)
            sweep_curved_beam(bm_trim, py, half_w=0.044, z_off_bot=0.090, z_off_top=0.335, bevel_edge=0.0)
            # Top chamfered stone handrail (stone)
            sweep_curved_beam(bm_stone, py, half_w=0.076, z_off_bot=0.330, z_off_top=0.425, bevel_edge=0.018)

            # Central carved relief frame medallion in middle of each rail panel
            x_mid = 0.5 * (x_a + x_b)
            z_mid = deck_z(x_mid) + 0.212
            slope = (deck_z(x_b) - deck_z(x_a)) / max(1e-5, x_b - x_a)
            pitch = -math.atan(slope)
            add_chamfered_box(
                bm_stone,
                center=Vector((x_mid, py, z_mid)),
                size=Vector((0.36, 0.112, 0.15)),
                bevel=0.010,
                rot_y=pitch,
            )


def verify_bridge_contracts(objs: list[bpy.types.Object]):
    """Verify deck accuracy <= 0.02m and abutments descend to z=-0.35m."""
    # Sample deck top surface on Bridge_Main
    max_err = 0.0
    z_min_all = 999.0
    for obj in objs:
        for v in obj.data.vertices:
            if v.co.z < z_min_all:
                z_min_all = v.co.z
    print(f"[Verify] Bridge Z_min = {z_min_all:.4f}m (target -0.350m)")
    assert abs(z_min_all - (-0.35)) < 0.005, f"Abutment Z_min mismatch: {z_min_all}"

    # Check top slab vertices inside walkway |y| <= 0.72 and |x| <= 2.60
    main_obj = objs[0]
    for f in main_obj.data.polygons:
        if f.normal.z > 0.75:
            cx = f.center.x
            cy = f.center.y
            cz = f.center.z
            if abs(cx) <= 2.60 and abs(cy) <= 0.71 and cz > 0.60:
                err = abs(cz - deck_z(cx))
                if err > max_err:
                    max_err = err
    print(f"[Verify] Max walkable deck curve error = {max_err:.4f}m (limit <= 0.020m)")
    assert max_err <= 0.020, f"Deck error {max_err} exceeds 0.02m!"


def main():
    os.makedirs(EXPORTS_DIR, exist_ok=True)
    os.makedirs(TEX_DIR, exist_ok=True)

    clear_scene()
    col = bpy.context.scene.collection

    # Generate crisp pixel-art PBR textures (Closest filtering, packed)
    alb_stone, rgh_stone, nrm_stone = tex_gen.generate_stone_textures(
        "bridge_stone_block",
        size=64,
        base_rgb=(0.73, 0.74, 0.70),
        dark_rgb=(0.48, 0.50, 0.48),
        highlight_rgb=(0.86, 0.87, 0.82),
        moss_tint=0.09,
        rows=4,
        cols=2,
        seed=17,
        out_dir=TEX_DIR,
    )
    mat_stone = tex_gen.build_pbr_material("mat_stone_block", alb_stone, rgh_stone, nrm_stone, normal_strength=0.60)

    alb_trim, rgh_trim, nrm_trim = tex_gen.generate_carved_stone_textures(
        "bridge_stone_dark",
        size=64,
        base_rgb=(0.60, 0.63, 0.62),
        out_dir=TEX_DIR,
    )
    mat_trim = tex_gen.build_pbr_material("mat_stone_dark", alb_trim, rgh_trim, nrm_trim, normal_strength=0.55)

    bm_stone = bmesh.new()
    bm_trim = bmesh.new()

    build_core_and_cornice(bm_stone)
    build_spandrel_ashlar(bm_stone)
    build_stepped_deck_slabs(bm_stone)
    build_voussoirs(bm_trim)
    build_parapets_and_posts(bm_stone, bm_trim)

    # Apply consistent 32-64 px/m UVs (0.5 tiles/m => 64px per 2m = 32 px/m exact!)
    apply_box_uv(bm_stone, tex_scale=0.5)
    apply_box_uv(bm_trim, tex_scale=0.5)

    obj_main = new_mesh_obj("Bridge_StoneBody", bm_stone, mat_stone, col)
    obj_trim = new_mesh_obj("Bridge_CarvedTrim", bm_trim, mat_trim, col)

    # Verify contracts
    verify_bridge_contracts([obj_main, obj_trim])

    # Save .blend for inspection
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    # Export standard uncompressed GLB per parts.json & RULES.md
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
