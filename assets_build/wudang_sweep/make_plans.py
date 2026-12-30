#!/usr/bin/env python3
"""武当五个人的“扫”：写姿势稿（plan）、裁参考人像，再叫 agent-sprite-forge 出提示词和参考图。
用法：python3 make_plans.py <painted_motion.py 的路径> <工作目录>。姿势照主角的扫（assets_build/hero_sweep）改写。"""
import json, shutil, subprocess, sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
TEX = HERE.parents[1] / "demos/godot-cuihu/assets/textures"
ROW = {"side": 2, "front": 0, "back": 3}
# file 出招表；col 用第几列当参考；box 每个朝向的 头、袖子、手（在裁好的人像里数格子）；flow 跟着甩的东西；free 另一只手
WHO = {
    "shen": {"file": "enemy_wudang_shen", "p": "she", "flow": "long hair and skirt", "sleeve": "white sleeve, navy bracer", "col": {"side": 1},
             "look": "a young swordswoman of a Taoist school with a big head and a small body, about two and a half heads tall: long loose black hair that falls down her back, a topknot with a pale jade hairpin and a dark blue ribbon, a white robe with a navy collar, navy sash and a wide white skirt that reaches below the knees, short white sleeves, navy bracers on the forearms, dark boots, a slender straight double-edged steel sword",
             "keep": "the hair stays long and loose; the skirt stays one white bell with folds, the legs under it are hardly seen",
             "side": [(37, 0, 64, 31), (29, 31, 41, 41), (19, 34, 28, 43)], "front": [(31, 1, 61, 31), (30, 33, 37, 46), (25, 49, 32, 55)], "back": [(5, 0, 30, 24), (27, 39, 33, 46), (30, 48, 36, 55)]},
    "disciple": {"file": "npc_wudang_disciple", "p": "he", "flow": "robe hem and the cloth of the cap", "sleeve": "grey-blue sleeve with a cream cuff, dark bracer",
                 "look": "a young disciple of a Taoist school with a big head and a small body, about two and a half heads tall: a tall square black cloth cap with a short cloth tail behind, a plain grey-blue knee-long robe with cream edges, a black belt, grey-blue trousers with cream bands at the ankles, black cloth shoes, dark bracers, a slender straight double-edged steel sword, no scabbard",
                 "keep": "the tall square black cap stays on his head and keeps its size",
                 "side": [(15, 0, 38, 29), (28, 33, 40, 46), (40, 43, 47, 50)], "front": [(36, 0, 59, 29), (30, 33, 40, 45), (23, 43, 31, 50)], "back": [(12, 0, 37, 28), (36, 32, 46, 45), (43, 43, 50, 49)]},
    "song": {"file": "npc_wudang_song", "p": "he", "flow": "robe hem", "sleeve": "deep blue sleeve, dark cuff",
             "look": "a stern young senior disciple of a Taoist school with a big head and a small body, about two and a half heads tall: brown hair combed back into a small topknot with a blue band, a deep blue knee-long robe with a white collar and white edges, a dark blue sash, deep blue trousers, brown boots, a slender straight double-edged steel sword, and its empty brown scabbard hanging at the belt behind him",
             "keep": "the empty brown scabbard stays at the belt",
             "side": [(16, 0, 45, 30), (32, 34, 47, 46), (46, 45, 54, 52)], "front": [(38, 0, 63, 29), (31, 32, 42, 46), (23, 43, 33, 50)], "back": [(12, 0, 38, 26), (37, 31, 48, 45), (46, 43, 54, 49)]},
    "qingxu": {"file": "enemy_wudang_qingxu", "p": "he", "flow": "white beard, wide sleeves and robe hem", "sleeve": "wide dark teal sleeve",
               "look": "an old Taoist master with a big head and a small body, about two and a half heads tall: white hair with a small black topknot cap, white eyebrows, a long white beard down to the chest, a long dark teal robe down to the ankles with wide sleeves and cream edges, a black belt, black shoes, a slender straight double-edged steel sword, and a white horsehair whisk that lies in the bend of the other arm and hangs down",
               "keep": "the white whisk stays in the bend of the other arm; the long robe reaches the ankles; the beard stays long and white",
               "side": [(9, 4, 33, 38), (6, 33, 16, 50), (10, 48, 18, 56)], "front": [(30, 4, 54, 38), (22, 33, 34, 51), (19, 47, 27, 54)], "back": [(11, 0, 36, 28), (32, 31, 42, 47), (38, 45, 45, 52)]},
    "enforcer": {"file": "enemy_wudang_enforcer", "p": "he", "flow": "hair and robe hem", "sleeve": "grey-blue sleeve, dark bracer",
                 "look": "a grim fighter of a Taoist school with a big head and a small body, about two and a half heads tall: reddish brown hair in a topknot with a brown band, thick dark eyebrows, a light grey-blue knee-long robe with a white collar, a dark belt, dark grey trousers, dark red-brown boots, dark bracers, a slender straight double-edged steel sword, and its empty red-brown scabbard carried on the back",
                 "keep": "the empty red-brown scabbard stays on his back, slanting",
                 "side": [(10, 0, 37, 29), (26, 33, 40, 44), (39, 42, 47, 49)], "front": [(33, 3, 58, 29), (27, 31, 37, 45), (20, 43, 28, 51)], "back": [(14, 0, 37, 26), (36, 30, 46, 43), (46, 43, 53, 50)]},
}
VIEW = {"side": "seen exactly from the side, facing RIGHT", "front": "seen from the front and a little from above, facing the VIEWER", "back": "seen from behind and a little from above, facing AWAY from the viewer"}
LIMBS = {"side": "two arms and two legs: the nearer arm ({sleeve}) holds the sword; the farther arm is mostly hidden behind the chest; the nearer leg is the rear one, on the left, the farther leg is the front one, on the right",
         "front": "two arms and two legs: the right arm, on the LEFT side of the picture ({sleeve}), holds the sword; the left arm, on the right side of the picture, is free",
         "back": "two arms and two legs: the right arm, on the RIGHT side of the picture ({sleeve}), holds the sword; the left arm, on the left side of the picture, is free"}
KEEP = ("one sword, always in the same hand, that of the arm with the violet sleeve, in all six drawings; the other hand never holds the sword; the blade is straight and slender and equally long in all drawings; "
        "only sleeve and hand are dyed, the belt keeps its own dark colour; {he} is about two and a half heads tall with short legs, never taller; no slash arc, no glow, no dust; {keep}; ")
FACE = {"side": "a serious face with the mouth closed", "front": "the face looks at the viewer in every drawing, serious, the mouth closed, both eyes seen, the blade never crosses it", "back": "the face is never seen, only the back of the head; the blade is never drawn over the head"}


def words(t: str, w: dict) -> str:
    for a, b in ((" ponytail and scarf end are", f" {w['flow']} are"), ("ponytail and ribbon", w["flow"]), ("the ponytail still hangs", f"{w['flow']} still hang"), ("the ponytail swings", f"{w['flow']} swing")): t = t.replace(a, b)
    assert "ponytail" not in t and "scarf" not in t, t
    if w["p"] == "she":
        for a, b in ((" he ", " she "), (" him", " her"), (" his ", " her ")): t = t.replace(a, b)
        if t.startswith("he "): t = "she " + t[3:]
    if w["file"].endswith("qingxu"): t = t.replace(", with an EMPTY hand,", ", which carries only the whisk,").replace("half open ", "").replace("the palm open", "the whisk hanging from it")
    return t


def main(tool: str, work: Path):
    for n, w in WHO.items():
        sheet = Image.open(TEX / f"{w['file']}_combat_sheet.png").convert("RGBA")
        for v, row in ROW.items():
            c = w.get("col", {}).get(v, 3)
            pic = sheet.crop((c * 128, row * 96, c * 128 + 128, row * 96 + 96)); pic = pic.crop(pic.getbbox()); pic.save(work / f"{n}_{v}.png")
            old = json.loads((HERE.parent / f"hero_sweep/plan_{v}.json").read_text())
            move = old["moves"]["sweep"]; move["what"] = words(move["what"], w); move["keys"] = [words(k, w) for k in move["keys"]]
            head, sleeve, hand = w[v]; arm = "the nearer arm" if v == "side" else "the sword arm"
            grip = old["marks"][f"hand of {arm}"]["hand"]
            plan = {"sprite": f"{n}_{v}.png", "who": w["look"], "view": VIEW[v], "limbs": LIMBS[v].format(sleeve=w["sleeve"]), "keep": KEEP.format(he=w["p"], keep=w["keep"]) + FACE[v],
                    "measure": head, "marks": {f"sleeve of {arm}": {"area": sleeve}, f"hand of {arm}": {"area": hand, "hand": grip}}, "moves": {"sweep": move}, "sheets": old["sheets"]}
            text = json.dumps(plan, ensure_ascii=False, indent=1)
            (work / f"plan_{n}_{v}.json").write_text(text); (HERE / f"plans/{n}_{v}.json").write_text(text)
            out = work / f"ask-{n}-{v}"; shutil.rmtree(out, ignore_errors=True)
            r = subprocess.run([sys.executable, tool, "ask", "--plan", work / f"plan_{n}_{v}.json", "--sheet", "k", "--output-dir", out], cwd=work, capture_output=True, text=True)
            print(n, v, r.stderr[-300:])
            for a, b in (("1-sprite.png", "ref1.png"), ("2-size.png", "ref2.png"), ("prompt.txt", "prompt.txt")): shutil.copy(out / a, HERE / f"raw/{n}_{v}_{b}")


if __name__ == "__main__": (HERE / "plans").mkdir(exist_ok=True); main(sys.argv[1], Path(sys.argv[2]))
