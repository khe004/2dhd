"""#61 洛阳街市原稿：调用 agy 出图，存到 raw_agy/。python3 gen_raw.py [名字…]，已有的跳过。"""
import concurrent.futures as cf, glob, json, os, shutil, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); OUT = H + "/raw_agy"
FLAT = " Perfectly flat front view, orthographic, no perspective, even lighting, no cast shadows, no text, no letters, no watermark. Hand-painted game texture, muted low-saturation colours, ancient China, Song dynasty."
TILE = " Fills the whole square edge to edge as a seamless tiling texture, top-down, even detail everywhere, no border, no vignette." + FLAT
KEY = " Isolated on a perfectly uniform pure magenta #FF00FF background, no shadow on the background, nothing cropped." + FLAT
P = {
    "road": "City street paving of an old Chinese capital: large rectangular limestone slabs of different sizes in staggered courses, warm light grey, worn smooth, thin tight joints filled with stone dust, a few hairline cracks. No grass, no moss, no soil." + TILE,
    "road_side": "Sidewalk paving: narrow long grey bricks laid in running bond in horizontal rows, cool grey with slight warm variation, tight joints. No grass, no moss, no soil." + TILE,
    "shop_door": "One pair of closed wooden shop doors of an ancient Chinese street shop, exactly filling the picture: two tall door leaves side by side, upper half fine square wooden lattice with warm cream paper behind, lower half dark brown carved wooden panels, thin frame around. The picture is completely filled by the doors, no wall visible." + FLAT,
    "shop_window": "One ancient Chinese wooden shop window exactly filling the picture: a dark brown frame, square and rhombus wooden lattice with warm cream paper behind it, one half covered by a rolled bamboo blind at the top. The picture is completely filled by the window, no wall visible." + FLAT,
    "awning": "Old undyed cotton canvas of a market awning, cream white, vertical soft folds and vertical seams, a few sewn patches, slightly dusty." + TILE,
    "crate": "One wooden cargo crate side seen exactly from the front, square, exactly filling the picture: rough planks, a frame of battens and one diagonal brace, wooden pegs, rope burn marks. No metal, no labels." + FLAT,
    "goods": "Four separate piles of market goods arranged in a 2 by 2 grid with wide empty gaps: top left a round bamboo basket heaped with persimmons and pears, top right a stack of folded silk and cotton cloth bolts in muted red blue and ochre, bottom left a stack of round bamboo steamers with white steamed buns on top, bottom right blue-white and celadon porcelain vases and bowls." + KEY,
    "sundries": "Four separate things arranged in a 2 by 2 grid with wide empty gaps: top left a squat dark brown glazed wine jar with a red cloth tied over its mouth, top right a tied sack of grain with an open sack beside it, bottom left a broom and a bamboo dustpan leaning together, bottom right a neat stack of split firewood." + KEY,
    "lantern": "One round red Chinese silk lantern, slightly flattened globe with vertical ribs, dull old gold caps at top and bottom, short yellow tassel." + KEY,
    "notice": "A wooden notice board surface covered with overlapping old yellowed paper sheets pasted at slightly different angles, edges torn and curled, only faint grey ink smudges, absolutely no readable writing. Exactly fills the picture." + FLAT,
}


def one(k):
    out = f"{OUT}/{k}.jpg"; err = ""
    if os.path.exists(out): return k, "have"
    for _ in range(3):
        pr = "Generate exactly one image with your built-in image generation tool. Do not run shell commands and do not copy files. Stay in this turn until the image is finished. Image description: " + P[k]
        r = subprocess.run(["agy", "-p", pr, "--model", "gemini-4-neon-high", "--new-project", "--print-timeout", "5m", "--output-format", "json"], capture_output=True, text=True, cwd=OUT)
        try: cid = json.loads(r.stdout)["conversation_id"]
        except (ValueError, KeyError): err = (r.stdout + r.stderr)[-300:]; continue
        im = [p for e in ("jpg", "png") for p in glob.glob(os.path.expanduser(f"~/.gemini/antigravity-cli/brain/{cid}/**/*.{e}"), recursive=True)]
        if im: shutil.copy(max(im, key=os.path.getmtime), out); return k, "ok"
        err = r.stdout[-300:]
    return k, "FAIL " + err


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with cf.ThreadPoolExecutor(3) as ex:
        for r in ex.map(one, sys.argv[1:] or P): print(*r, flush=True)
