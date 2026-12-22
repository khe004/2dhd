#!/usr/bin/env bash
# HD-2D 工具包自测：不依赖具体游戏工程，在临时目录里造数据验证每个工具能跑、结果对。
# 用法：tools/hd2d/selftest/run_selftest.sh        环境变量 GODOT / BLENDER 可指定可执行文件，找不到就跳过那一段
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOLS="$(cd "$HERE/.." && pwd)"
GODOT="${GODOT:-$(command -v godot || echo /opt/homebrew/bin/godot)}"
BLENDER="${BLENDER:-$(command -v blender || echo /opt/homebrew/bin/blender)}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FAILED=()
ok() { echo "✓ $1"; }
bad() { echo "✗ $1"; FAILED+=("$1"); }

echo "== python: pixel_unify =="
python3 - "$TMP" <<'PY' || bad pixel_unify_setup
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
t = Path(sys.argv[1]); (t / "proj/tex").mkdir(parents=True)
rng = np.random.default_rng(0)
Image.fromarray(rng.integers(0, 255, (256, 256, 3), dtype=np.uint8)).save(t / "proj/tex/fine_albedo.png")
Image.fromarray(rng.integers(0, 255, (256, 256, 3), dtype=np.uint8)).save(t / "proj/tex/fine_normal.png")
Image.fromarray(rng.integers(0, 255, (8, 8, 3), dtype=np.uint8)).save(t / "proj/tex/coarse_albedo.png")
json.dump({
  "fine": {"tex": "res://tex/fine_albedo.png", "m_per_px": 0.0175 / 4, "triplanar": False},
  "coarse": {"tex": "res://tex/coarse_albedo.png", "m_per_px": 0.0175 * 2, "triplanar": False},
}, open(t / "d.json", "w"))
PY
python3 "$TOOLS/pixel/pixel_unify.py" "$TMP/d.json" --root "$TMP/proj" --manifest "$TMP/m.json" >/dev/null || bad pixel_unify_run
python3 - "$TMP" <<'PY' && ok "pixel_unify: 256→64 缩小、8→16 放大、法线同步、量化 ≤28 色" || bad pixel_unify_result
import sys; from pathlib import Path; from PIL import Image
t = Path(sys.argv[1]) / "proj/tex"
a, n, c = (Image.open(t / f) for f in ("fine_albedo.png", "fine_normal.png", "coarse_albedo.png"))
assert a.size == (64, 64) and n.size == (64, 64) and c.size == (16, 16), (a.size, n.size, c.size)
assert len(set(a.convert("RGB").getdata())) <= 28
PY
out="$(python3 "$TOOLS/pixel/pixel_unify.py" "$TMP/d.json" --root "$TMP/proj" --manifest "$TMP/m.json")"
echo "== python: plaque_tool =="
python3 "$TOOLS/pixel/plaque_tool.py" "洛邑书院" --size 2.10x0.56 --out "$TMP/plaque.png" --out-emission "$TMP/plaque_e.png" >/dev/null \
  && python3 -c "import sys; from PIL import Image; a=Image.open(sys.argv[1]); assert a.size==(120,32) and len(a.getcolors())==4" "$TMP/plaque.png" \
  && ! python3 "$TOOLS/pixel/plaque_tool.py" "髎" --size 0.5x0.5 --out "$TMP/x.png" >/dev/null 2>&1 \
  && ok "plaque_tool: 尺寸和色数正确，缺字报错" || bad plaque_tool
echo "$out" | grep -q "processed 0 texture sets, skipped 2" && ok "pixel_unify: 重复运行跳过（幂等）" || bad pixel_unify_idempotent

echo "== python: sprite_tool =="
python3 - "$TMP" <<'PY' || bad sprite_setup
import sys; from pathlib import Path; import numpy as np; from PIL import Image
t = Path(sys.argv[1]); im = np.zeros((200, 400, 3), np.uint8); im[:] = (255, 0, 255)
for i in range(4):
    x = 30 + i * 95; im[40:170, x:x + 40] = (220, 210, 190); im[40:70, x + 5:x + 35] = (60, 40, 30)
Image.fromarray(im).save(t / "raw.png")
PY
S="$TOOLS/sprite/sprite_tool.py"
python3 "$S" key "$TMP/raw.png" -o "$TMP/k.png" >/dev/null \
 && python3 "$S" split "$TMP/k.png" -o "$TMP/fr" >/dev/null \
 && python3 "$S" pack "$TMP"/fr/r0_c{0,1,2,3}.png -o "$TMP/sheet.png" --cell 64x96 --cols 4 --scale 0.5 >/dev/null \
 && python3 "$S" palette "$TMP/sheet.png" --ref "$TMP/sheet.png" -o "$TMP/sheet2.png" >/dev/null \
 && python3 "$S" normal "$TMP/sheet2.png" --cell 64x96 -o "$TMP/n.png" >/dev/null \
 && python3 "$S" scale2x "$TMP/sheet2.png" -o "$TMP/s2.png" >/dev/null \
 && python3 - "$TMP" <<'PY' && ok "sprite_tool: 抠图→切 4 帧→脚底锁 92→法线背景 128,128,255" || bad sprite_tool
import sys; from pathlib import Path; import numpy as np; from PIL import Image
t = Path(sys.argv[1]); s = np.asarray(Image.open(t / "sheet.png")); n = np.asarray(Image.open(t / "n.png"))
assert len(list((t / "fr").glob("*.png"))) == 4
assert set(np.unique(s[..., 3])) <= {0, 255}
for c in range(4):
    a = s[:, c * 64:(c + 1) * 64, 3] > 0
    assert np.where(a.any(1))[0][-1] == 92, "foot line"
assert tuple(n[0, 0]) == (128, 128, 255)
assert Image.open(t / "s2.png").size == (512, 192)
PY

echo "== blender: hd2d_blender + glb_qa =="
if [ -x "$BLENDER" ]; then
  mkdir -p "$TMP/bl/tex"
  python3 -c "
from PIL import Image; import numpy as np
Image.fromarray(np.full((64,64,4),(120,80,50,255),np.uint8),'RGBA').save('$TMP/bl/tex/demo_wood_albedo.png')"
  cat > "$TMP/bl/build.py" <<PY
import sys, bmesh
sys.path.insert(0, "$TOOLS/blender")
import hd2d_blender as hb
hb.reset_scene()
bm = bmesh.new(); uv = hb.ensure_uv(bm)
hb.add_box_eng(bm, -0.4, 0.4, 0, 0.6, -0.3, 0.3, 0, uv, tex_px=64)
hb.bmesh_to_object(bm, "demo", [hb.pixel_pbr_material("demo_wood", "$TMP/bl/tex", "demo_wood")])
hb.export_glb("$TMP/bl/demo.glb")
PY
  "$BLENDER" --background --factory-startup --python "$TMP/bl/build.py" >/dev/null 2>&1
  "$BLENDER" --background --factory-startup --python "$TOOLS/blender/glb_qa.py" -- --input "$TMP/bl/demo.glb" --max-tris 50 2>&1 \
    | grep -q "GLB_QA_PASS" && ok "blender: 建盒子→导出 GLB→质检 7 项通过（密度 1.0x）" || bad blender_glb_qa
else
  echo "- 跳过（找不到 Blender：$BLENDER）"
fi

echo "== godot: camera rig / reflection / density audit / verify gate =="
if [ -x "$GODOT" ]; then
  P="$TMP/gd"; mkdir -p "$P/hd2d"
  cp "$TOOLS"/godot/*.gd "$TOOLS"/godot/*.gdshader "$P/hd2d/"
  cp "$HERE/godot_selftest_main.gd" "$P/main.gd"
  printf 'config_version=5\n[application]\nconfig/name="hd2d_selftest"\nrun/main_scene="res://main.tscn"\nconfig/features=PackedStringArray("4.7", "Forward Plus")\n' > "$P/project.godot"
  printf '[gd_scene format=3]\n\n[ext_resource type="Script" path="res://main.gd" id="1"]\n\n[node name="Main" type="Node3D"]\nscript = ExtResource("1")\n' > "$P/main.tscn"
  "$GODOT" --headless --path "$P" --import >/dev/null 2>&1
  log="$("$GODOT" --headless --path "$P" 2>&1)"
  if echo "$log" | grep -q "TOOLS_VERIFY_PASS" && ! echo "$log" | grep -qE "SCRIPT ERROR|Parse Error|SHADER ERROR"; then
    ok "godot: $(echo "$log" | grep TOOLS_VERIFY_PASS)"
  else
    echo "$log" | grep -E "TOOLS_|ERROR" | head -20; bad godot_tools
  fi
else
  echo "- 跳过（找不到 Godot：$GODOT）"
fi

echo
if [ ${#FAILED[@]} -eq 0 ]; then echo "工具包自测全部通过"; exit 0; else echo "未通过：${FAILED[*]}"; exit 1; fi
