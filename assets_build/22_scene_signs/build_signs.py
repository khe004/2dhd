#!/usr/bin/env python3
"""按 signs.json 生成全部场景匾额贴图（任务 #42）。在仓库任意目录运行：

    python3 assets_build/22_scene_signs/build_signs.py            # 出图
    python3 assets_build/22_scene_signs/build_signs.py --check    # 只核对仓库里的贴图和清单一致

- 建筑匾额写进各资产目录的 textures/，并覆盖 Godot 已从 GLB 提取的同名贴图（assets/models/*_<名字>_albedo.png）。
  UV 是整张贴满，所以换贴图不用重导 GLB。
- `world` 组是场景里直接摆的路牌，写进 Godot 的 assets/textures/，由 scripts/scene_sign.gd 使用。
各地图的 gen_*textures.py 通过 write_sources() 取同一份清单，重跑它们不会把字体改回去。
"""
import io
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/hd2d/pixel"))
from plaque_tool import render_plaque  # noqa: E402

DEMO = ROOT / "demos/godot-cuihu/assets"
SIGNS = {k: v for k, v in json.loads((HERE / "signs.json").read_text()).items() if not k.startswith("_")}


def _render(s: dict) -> tuple:
    opt = {k: v for k, v in s.items() if k not in ("text", "size")}
    return render_plaque(s["text"], *s["size"], **opt)


def outputs(group: str) -> dict[Path, object]:
    out = {}
    for name, s in SIGNS[group].items():
        alb, em = _render(s)
        if group == "world":
            out[DEMO / f"textures/{name}_albedo.png"] = alb
            out[DEMO / f"textures/{name}_emission.png"] = em
            continue
        src = HERE.parent / group / "textures"
        out[src / f"{name}_albedo.png"] = alb
        if s.get("emission", 0.3) > 0:
            out[src / f"{name}_emission.png"] = em
        deployed = sorted((DEMO / "models").glob(f"*_{name}_albedo.png"))
        if not deployed:
            raise SystemExit(f"Godot 里找不到 {name} 的贴图，先导入 GLB")
        for p in deployed:
            out[p] = alb
            q = p.with_name(p.name.replace("_albedo", "_emission"))
            if q.exists():
                out[q] = em
    return out


def write_sources(group: str, out_dir: Path) -> None:
    """给 gen_*textures.py 用：把这一组匾额写到资产目录。"""
    for name, s in SIGNS[group].items():
        alb, em = _render(s)
        alb.save(out_dir / f"{name}_albedo.png", optimize=True)
        if s.get("emission", 0.3) > 0:
            em.save(out_dir / f"{name}_emission.png", optimize=True)


def main() -> None:
    check = "--check" in sys.argv[1:]
    bad, n = [], 0
    for group in SIGNS:
        for p, im in outputs(group).items():
            n += 1
            buf = io.BytesIO()
            im.save(buf, "PNG", optimize=True)
            if check:
                if not p.exists() or p.read_bytes() != buf.getvalue():
                    bad.append(str(p.relative_to(ROOT)))
            else:
                p.write_bytes(buf.getvalue())
    if bad:
        print("和清单不一致：\n  " + "\n  ".join(bad))
        raise SystemExit(1)
    print(f"{'核对' if check else '写出'} {n} 张")


if __name__ == "__main__":
    main()
