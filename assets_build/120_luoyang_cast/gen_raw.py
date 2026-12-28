#!/usr/bin/env python3
"""洛阳四个主要人物的原稿：表情立绘、站姿表、走路表，都由 agy 照 Kai 2026-12-28 定下的四张图画。
用法：python3 gen_raw.py [名字 ...]    已有的跳过；先画立绘和站姿，再画走路（走路参考站姿表）。"""
import concurrent.futures as cf, glob, json, os, shutil, subprocess, sys, tempfile
H = os.path.dirname(os.path.abspath(__file__)); RAW = H + "/raw/"
LAYOUT = H + "/../85_shen_qingyuan/raw/walk_raw.jpg"
LOOK = {"xu": "bust_npc_ly_xu_cake", "fan": "bust_npc_ly_fan", "gu": "bust_npc_ly_gu_tell", "pei": "bust_npc_ly_pei"}
WHO = {
    "xu": "young woman constable: round youthful face with a few freckles, blunt short fringe, high black ponytail with navy cord, dark teal narrow-sleeved uniform tunic to the knees over dark trousers, brown leather bracers and belt with a small paper notebook tucked in, one short spear with a red tassel strapped diagonally across her back",
    "fan": "woman pawnshop appraiser: loose low side bun held by one bronze hairpin, mole under the right eye, dark purple narrow-sleeved jacket with sleeves pushed up, black sash, long black skirt down to the shoes, a small lantern covered with blue-green gauze on a short stick in her right hand, unlit look without glow",
    "gu": "young scholar storyteller: soft square slate-blue scholar cap sitting a little crooked, thick lively eyebrows, long washed-out moon-white robe down to the shoes with a dark patch on one elbow and ink stains on the sleeve, dark blue sash, a closed folding fan in his right hand",
    "pei": "kind merchant in his early forties: tidy topknot with a bamboo pin, slightly grey temples, neat short beard, broad gentle face, bamboo-green straight robe with wide sleeves down to the shoes, brown sash, empty hands, no weapon",
}
SHEET = (" Clean square pixels of one size, dark outline, muted colours, flat pure magenta #FF00FF background, wide magenta gaps, no figure or prop touches or overlaps another, no shadows, no motion trails, no glow, no text, no grid lines."
         " 4 columns by 4 rows: row 1 faces the viewer, row 2 faces left in side view, row 3 faces right in side view, row 4 seen from the back. Every figure has the same body size, head size and foot line in its row.")
TALK = {
    "xu": "Column 3: holds the small notebook open and writes in it with a short brush. Column 4: arms folded, chin up, stern.",
    "fan": "Column 3: raises the lantern to face height to look closer. Column 4: free hand on her hip, lantern low.",
    "gu": "Column 3: points forward with the closed fan as if telling a story. Column 4: fan opened in front of his chest, plain paper fan.",
    "pei": "Column 3: offers a small pale teacup with both hands. Column 4: hands folded inside the sleeves with a slight bow of the head.",
}
EDIT = ("Redraw exactly the same person as in person.jpg: same face, hair, clothes, drawing style, line art, plain off-white background, same size and framing, three-quarter view, from the top of the head to mid-thigh with margin. Only change pose and expression: ")
BUST = {
    "bust_npc_ly_xu": ("xu", "no food in her hands. She holds a small thread-bound notebook in one hand and a short brush in the other, level serious eyes looking at the viewer, lips closed, as if taking a statement."),
    "bust_npc_ly_xu_soft": ("xu", "no food in her hands, arms relaxed, notebook held closed against her chest, eyes lowered slightly, a small unguarded gentle smile."),
    "bust_npc_ly_fan_stern": ("fan", "the lantern hangs low at her side, no smile, eyes narrowed and cold, chin lowered, ready for a fight."),
    "bust_npc_ly_fan_soft": ("fan", "she looks away to the side with a caught-out embarrassed half smile, one hand touching her bronze hairpin, lantern lowered."),
    "bust_npc_ly_gu": ("gu", "no table and no wooden block. He stands upright, mouth closed in a dry mocking half smile, one eyebrow raised, tapping the closed fan on his own shoulder."),
    "bust_npc_ly_gu_scared": ("gu", "no table and no wooden block. He clutches the closed fan with both hands to his chest, shoulders pulled up, wide nervous eyes, forced smile, a drop of sweat."),
    "bust_npc_ly_pei_rue": ("pei", "no teacup. He holds one small black go stone between two fingers and frowns with real, slightly comic regret at having lost a game."),
}
# 北街上当差、打铁的配角：没有立绘，只要站姿表，画法照许照雪那张
FOLK = {
    "constable": "male yamen constable in his thirties: small square black hat, dark teal narrow-sleeved uniform tunic to the knees like the reference but plainer, black sash, black trousers and boots, a short saber in a black sheath at the waist, one hand on the hilt. Column 3: points forward with an open hand. Column 4: arms folded.",
    "guard": "city gate soldier: simple iron helmet with a small red tuft, brown leather lamellar armour over a dull red tunic, a long spear held upright in the right hand, spear not taller than one head above him. Column 3: holds the spear slanted across to stop someone. Column 4: yawns with a hand over his mouth.",
    "smith": "stout blacksmith in his fifties: grey-streaked beard, headband, bare strong forearms, scorched brown leather apron over a rolled-up grey tunic, short iron hammer in the right hand. Column 3: hammer raised to shoulder height. Column 4: wipes his forehead with the free hand, hammer low.",
}
PRE = "Generate exactly one image with your built-in image generation tool. Do not run shell commands and do not copy files. Stay in this turn until the image is finished. First look at the reference images in %s . Image description: "


def job(name):
    if name[5:] in FOLK:
        return {"style.jpg": RAW + "talk_xu_raw.jpg"}, ("Pixel art character sheet. Use style.jpg ONLY for pixel size, body proportions, figure size, drawing style and the grid; draw a different person, not her. The person: " + FOLK[name[5:]] +
                " Column 1: standing still, both feet flat, relaxed. Column 2: same pose breathing, almost identical. Portrait picture." + SHEET)
    who = name[5:] if name.startswith("talk_") else name[5:] if name.startswith("walk_") else BUST[name][0]
    refs = {"person.jpg": RAW + LOOK[who] + ".jpg"}
    if name in BUST: return refs, EDIT + BUST[name][1] + " No text, no watermark. Historically Chinese clothing."
    if name.startswith("talk_"):
        refs["layout.jpg"] = LAYOUT
        return refs, ("Pixel art character sheet of the person in person.jpg. Use layout.jpg ONLY for pixel size, body proportions, figure size and the grid; do not copy its person, hair, clothes or sword. The person: " + WHO[who] +
                      ". Column 1: standing still, both feet flat, relaxed. Column 2: same pose breathing, almost identical. " + TALK[who] + " Portrait picture." + SHEET)
    refs = {"sheet.jpg": RAW + "talk_%s_raw.jpg" % who, "pose.jpg": LAYOUT}
    return refs, ("Pixel art walk cycle sheet of exactly the same person as in sheet.jpg (" + WHO[who] + "; same pixel size and body size). Use pose.jpg only for the grid and leg timing, do not copy its person: column 1 left foot steps forward, column 2 feet together passing, column 3 right foot steps forward, column 4 feet together passing."
                  " In side views the stride is clearly open in columns 1 and 3, with opposite legs in front. In front and back views one foot is lifted higher in column 1 and the other foot in column 3. Arms swing a little opposite to the legs. Portrait picture." + (" All sixteen figures carry the small blue-green lantern on its short stick, always complete and always in the same hand, never missing in any column." if who == "fan" else "") + SHEET)


def one(name):
    out = RAW + (name if name in BUST else name + "_raw") + ".jpg"
    if os.path.exists(out): return name, "have"
    refs, text = job(name); err = ""
    for _ in range(3):
        with tempfile.TemporaryDirectory() as d:
            for k, v in refs.items(): shutil.copy(v, d + "/" + k)
            r = subprocess.run(["agy", "-p", PRE % d + text, "--model", "gemini-4-neon-high", "--new-project", "--add-dir", d, "--print-timeout", "6m", "--output-format", "json"], capture_output=True, text=True, cwd=d)
        try: cid = json.loads(r.stdout)["conversation_id"]
        except Exception: err = (r.stdout + r.stderr)[-300:]; continue
        im = [p for e in ("jpg", "png", "jpeg") for p in glob.glob(os.path.expanduser("~/.gemini/antigravity-cli/brain/%s/**/*.%s" % (cid, e)), recursive=True) if os.path.basename(p) not in refs]
        if im: shutil.copy(max(im, key=os.path.getmtime), out); return name, "ok"
        err = r.stdout[-300:]
    return name, "FAIL " + err


if __name__ == "__main__":
    first = list(BUST) + ["talk_" + k for k in LOOK]; walk = ["walk_" + k for k in LOOK]
    for batch in ([sys.argv[1:]] if sys.argv[1:] else [first, walk, ["talk_" + k for k in FOLK]]):
        with cf.ThreadPoolExecutor(4) as ex:
            for r in ex.map(one, batch): print(*r, flush=True)
