#!/usr/bin/env python3
"""Generate 4x4 HD-2D pixel-art walk sprite sheet candidates using Gemini Nano Banana."""

import base64
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

OUT_DIR = Path("/Users/kaihe/projects/2dhd/assets_build/07_char_ai_sprite")
REF_CROP = OUT_DIR / "ref_swordsman_crop.png"


def call_gemini_image(
    model: str,
    prompt: str,
    ref_images: list[Path],
    out_path: Path,
    aspect_ratio: str = "2:3",
    image_size: str | None = None,
) -> bool:
    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        raise RuntimeError("GEMINI_API_KEY not set")

    parts: list[dict] = []
    for img_path in ref_images:
        mime = "image/png" if img_path.suffix.lower() == ".png" else "image/jpeg"
        b64 = base64.b64encode(img_path.read_bytes()).decode("ascii")
        parts.append({"inlineData": {"mimeType": mime, "data": b64}})
    parts.append({"text": prompt})

    image_config: dict = {"aspectRatio": aspect_ratio}
    if image_size:
        image_config["imageSize"] = image_size

    payload = {
        "contents": [{"parts": parts}],
        "generationConfig": {
            "responseModalities": ["IMAGE", "TEXT"],
            "imageConfig": image_config,
        },
    }

    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")
        print(f"[{model}] HTTP {e.code}: {body[:600]}", file=sys.stderr)
        return False

    saved = False
    for cand in data.get("candidates", []):
        for part in cand.get("content", {}).get("parts", []):
            if "text" in part:
                print(f"[{model}] text: {part['text'][:200]}")
            if "inlineData" in part:
                raw = base64.b64decode(part["inlineData"]["data"])
                out_path.write_bytes(raw)
                print(f"[{model}] saved -> {out_path} ({len(raw)} bytes)")
                saved = True
                break
        if saved:
            break
    if not saved:
        print(f"[{model}] No image returned: {json.dumps(data)[:600]}", file=sys.stderr)
    return saved


PROMPT_V1 = """Create a commercial-grade 2D pixel art 4x4 RPG character walking sprite sheet of the exact Chinese wuxia white-robed young swordsman shown in the reference image, in the HD-2D style of Wandering Sword (逸剑风云决) and Octopath Traveler.

CHARACTER DESIGN (must strictly match across ALL 16 sprites):
- Proportion: ~2.8 heads tall (chibi-heroic HD-2D RPG scale), crisp pixel-art clusters, dark hue-shifted 1px outer contour, clear pixel shading and fabric folds.
- Hair: Dark brown-black hair tied in a neat round topknot bun (丸子发髻) on top of the head, with short framing locks beside the cheeks.
- Face: Expressive dark pixel eyes, clean warm-peach skin, calm heroic expression.
- Outfit: Traditional Chinese cross-collar white/ivory wuxia robe (素白交领武侠袍) with subtle slate-teal inner collar trim, dark brown waist sash belt (深色束腰), cross-chest leather strap, a small dark brown travel pouch/satchel hanging at the hip, dark slate trousers, and dark brown boots.
- Weapon: One long Chinese jian sword in a dark scabbard slung diagonally across the back (hilt visible above the shoulder, scabbard tip angling down past the hip).

STRICT 4x4 SPRITE SHEET LAYOUT (2:3 vertical canvas, 4 columns x 4 rows = 16 evenly spaced sprites):
- BACKGROUND: 100% solid flat pure bright magenta (#FF00FF) everywhere behind the characters.
- ABSOLUTELY NO grid lines, NO borders, NO text labels, NO numbers, NO ground cast shadows, NO floor tiles, NO particles.
- Every single one of the 16 sprites must be strictly centered inside its invisible cell with generous #FF00FF empty margin on all 4 sides so adjacent sprites NEVER touch or overlap. All 16 sprites must share the exact same character height and foot baseline per row.
- Row 0 (top row, 4 frames): Front-facing walking DOWN toward camera — [Col 0: idle stand, Col 1: left-foot-forward stride, Col 2: neutral passing stand, Col 3: right-foot-forward stride].
- Row 1 (second row, 4 frames): Side-profile walking LEFT — [Col 0: idle stand, Col 1: left stride, Col 2: passing stand, Col 3: right stride].
- Row 2 (third row, 4 frames): Side-profile walking RIGHT — [Col 0: idle stand, Col 1: left stride, Col 2: passing stand, Col 3: right stride].
- Row 3 (bottom row, 4 frames): Back-facing walking UP away from camera — [Col 0: idle stand, Col 1: left stride, Col 2: passing stand, Col 3: right stride], clearly showing the diagonal sword scabbard across the white robe back and the topknot bun.

STYLE: Sharp, authentic hand-pixeled sprite art (NO blurry soft brushes, NO realistic 3D shading, NO anti-aliased edges against the #FF00FF background)."""


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "v1"
    if mode == "v1":
        call_gemini_image(
            "gemini-3-pro-image-preview",
            PROMPT_V1,
            [REF_CROP],
            OUT_DIR / "ai_raw_pro_v1.png",
            aspect_ratio="2:3",
        )
        call_gemini_image(
            "gemini-3.1-flash-image-preview",
            PROMPT_V1,
            [REF_CROP],
            OUT_DIR / "ai_raw_flash31_v1.png",
            aspect_ratio="2:3",
        )
