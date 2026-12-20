"""HD-2D GLB 资产数值质检（在 Blender 里无头运行）。

检查：三角面预算、材质数（≈DrawCall）、非流形边、退化面、世界空间最低点（接地）、
贴图采样是否 Closest、数据贴图色彩空间、每个材质的像素密度（米/像素，按面积加权中位数）。

用法：
  blender --background --factory-startup --python tools/hd2d/blender/glb_qa.py -- \
      --input assets_build/exports/prop_crate.glb --max-tris 3000 [--ground 0.0] [--out qa.json]
退出码：全部通过 0，有失败项 1。输出最后一行 [GLB_QA_PASS] 或 [GLB_QA_FAIL]。

像素密度说明：glTF 导入后的 UV 和场景尺寸都是真实值，所以这里测出来的就是进引擎后的密度。
项目基准 0.0175 m/px，允许 0.7x~1.45x（和 Godot 侧 pixel_density_audit.gd 同一口径）；
超出范围的贴图之后可以用 tools/hd2d/pixel/pixel_unify.py 修，或直接改 UV。
"""
import argparse
import json
import math
import os
import sys

import bmesh
import bpy

COLOR_SOCKETS = {"Base Color", "Emission Color", "Emission"}
# 贴图到 BSDF 之间可能隔着这些"透传"节点：glTF 的 ORM 打包贴图导入后是 贴图 → Separate Color → Roughness/Metallic
PASS_THROUGH = {"SEPARATE_COLOR", "SEPARATE_RGB", "SEPARATE_XYZ", "MATH", "VECT_MATH", "MAP_RANGE", "CLAMP",
                "INVERT", "MIX", "MIX_RGB", "REROUTE", "GAMMA", "VALTORGB", "COMBINE_COLOR", "COMBINE_XYZ"}


def feeds_data_socket(tex_node) -> bool:
    """顺着连线往下找，只要最终连到 法线/凹凸 节点或 BSDF 的非颜色输入，就是数据贴图（应为 Non-Color）。"""
    seen = set()
    stack = [l for out in tex_node.outputs for l in out.links]
    while stack:
        l = stack.pop()
        node = l.to_node
        if node.type in {"NORMAL_MAP", "BUMP", "DISPLACEMENT"}:
            return True
        if node.type == "BSDF_PRINCIPLED" and l.to_socket.name not in COLOR_SOCKETS:
            return True
        if node.type in PASS_THROUGH and node.name not in seen:
            seen.add(node.name)
            stack.extend(x for out in node.outputs for x in out.links)
    return False


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", required=True)
    ap.add_argument("--max-tris", type=int, default=10000)
    ap.add_argument("--max-materials", type=int, default=8)
    ap.add_argument("--ground", type=float, default=0.0, help="期望的最低点 Z（米），嵌地资产可给负值")
    ap.add_argument("--ground-tol", type=float, default=0.005)
    ap.add_argument("--no-ground-check", action="store_true", help="水下基座、悬挂物等不检查接地")
    ap.add_argument("--target-m-per-px", type=float, default=0.0175)
    ap.add_argument("--density-lo", type=float, default=0.7)
    ap.add_argument("--density-hi", type=float, default=1.45)
    ap.add_argument("--density-exempt", nargs="*", default=[], help="豁免密度检查的材质名（招牌文字等）")
    ap.add_argument("--out", default=None)
    return ap.parse_args(argv)


def mesh_objects():
    out = []
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        # glTF 导入器会塞一个 glTF_not_exported/Icosphere 当骨骼形状，别算进去
        if any(c.name.startswith("glTF_not_exported") for c in o.users_collection):
            continue
        out.append(o)
    return out


def albedo_tex_width(mat):
    if mat is None or mat.node_tree is None:
        return None
    for n in mat.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            for link in n.inputs["Base Color"].links:
                src = link.from_node
                if src.type == "TEX_IMAGE" and src.image is not None:
                    return src.image.size[0], src.image.size[1]
    return None


def weighted_median(samples):
    if not samples:
        return None
    samples.sort()
    total = sum(w for _, w in samples)
    acc = 0.0
    for v, w in samples:
        acc += w
        if acc >= total * 0.5:
            return v
    return samples[-1][0]


def main():
    a = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=a.input)
    objs = mesh_objects()
    dg = bpy.context.evaluated_depsgraph_get()

    tris = 0
    non_manifold = 0
    degenerate = 0
    z_min = math.inf
    density: dict[str, list] = {}
    mats_used = set()
    for o in objs:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.transform(o.matrix_world)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        tris += len(bm.faces)
        non_manifold += sum(1 for e in bm.edges if not e.is_manifold and not e.is_boundary)
        uv = bm.loops.layers.uv.active
        for v in bm.verts:
            z_min = min(z_min, v.co.z)
        for f in bm.faces:
            area = f.calc_area()
            if area < 1e-9:
                degenerate += 1
                continue
            mat = o.material_slots[f.material_index].material if f.material_index < len(o.material_slots) else None
            name = mat.name if mat else "<none>"
            mats_used.add(name)
            size = albedo_tex_width(mat)
            if uv is None or size is None:
                continue
            (u0, v0), (u1, v1), (u2, v2) = (lp[uv].uv for lp in f.loops)
            uv_px = abs((u1 - u0) * (v2 - v0) - (u2 - u0) * (v1 - v0)) * 0.5 * size[0] * size[1]
            if uv_px < 1e-4:
                continue  # 整面压成一个点的纯色块，不代表密度
            density.setdefault(name, []).append((math.sqrt(area / uv_px), area))
        bm.free()
        ev.to_mesh_clear()

    tex_issues = []
    data_textures = []
    for mat in bpy.data.materials:
        if mat.node_tree is None or mat.name not in mats_used:
            continue
        for n in mat.node_tree.nodes:
            if n.type != "TEX_IMAGE" or n.image is None:
                continue
            if n.interpolation != "Closest":
                tex_issues.append(f"{mat.name}/{n.image.name}: interpolation={n.interpolation}（应为 Closest）")
            if feeds_data_socket(n):
                data_textures.append(f"{mat.name}/{n.image.name}")
                if n.image.colorspace_settings.name not in {"Non-Color", "Linear Rec.709"}:
                    tex_issues.append(f"{mat.name}/{n.image.name}: 数据贴图色彩空间是 {n.image.colorspace_settings.name}（应为 Non-Color）")

    dens_out = {}
    dens_bad = []
    for name, s in density.items():
        m = weighted_median(s)
        r = m / a.target_m_per_px
        dens_out[name] = {"m_per_px": round(m, 5), "ratio": round(r, 2)}
        if name not in a.density_exempt and not (a.density_lo <= r <= a.density_hi):
            dens_bad.append(f"{name}: {m:.4f} m/px = {r:.2f}x 目标")

    checks = {
        "tris_budget": tris <= a.max_tris,
        "materials_budget": len(mats_used) <= a.max_materials,
        "no_non_manifold": non_manifold == 0,
        "no_degenerate": degenerate == 0,
        "grounded": a.no_ground_check or abs(z_min - a.ground) <= a.ground_tol,
        "textures_closest_and_colorspace": not tex_issues,
        "pixel_density": not dens_bad,
    }
    report = {
        "input": a.input, "objects": len(objs), "tris": tris, "materials": sorted(mats_used),
        "non_manifold_edges": non_manifold, "degenerate_faces": degenerate, "z_min": round(z_min, 4),
        "texture_issues": tex_issues, "data_textures": data_textures, "density": dens_out, "density_out_of_range": dens_bad, "checks": checks,
    }
    text = json.dumps(report, ensure_ascii=False, indent=2)
    print(text)
    if a.out:
        os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
        with open(a.out, "w") as fh:
            fh.write(text)
    failed = [k for k, ok in checks.items() if not ok]
    if failed:
        print(f"[GLB_QA_FAIL] {', '.join(failed)}")
        sys.exit(1)
    print(f"[GLB_QA_PASS] All {len(checks)} checks passed ({tris} tris, {len(mats_used)} materials)")


main()
