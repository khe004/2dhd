"""连成一片的武当山（任务 #80）。以太极广场那张图的坐标为准，山门和后院平移过来，中间补半山平台。
跑：python3 layout_merged.py，再 python3 draw_plan.py <画面目录> <输出目录> layout_merged.json"""
import json, os
from layout_data import *

GATE_AT, BACK_AT = (0, -6.8, 42), (31, 1.8, -16.2)  # 山门、后院原点在新坐标里的位置（x, y, z）


def moved(items, at, drop):
    out = []
    for i, o in enumerate(items):
        if o["k"] in ("route", "portal", "cloud") or o.get("hero") or drop(i, o): continue
        o = dict(o)
        for k in ("x", "x0", "x1"):
            if k in o: o[k] += at[0]
        for k in ("z", "z0", "z1", "zb", "zt"):
            if k in o: o[k] += at[2]
        for k in ("y", "y0", "y1", "yb", "yt"):
            if k in o: o[k] += at[1]
        if "pts" in o: o["pts"] = [[p[0] + at[0], p[1] + at[2]] for p in o["pts"]]
        if o.get("label") in NAMES: o["label"] = NAMES[o["label"]]
        out.append(o)
    return out


NAMES = {"石阶一直往上，消失在雾里": "山门石阶，上 4.8 米", "门前石坪 13×10 米": "门前石坪", "武当山牌坊（宽 9 米、高 6.4 米）": "武当山牌坊",
         "玉虚宫大殿（面宽 18 米、重檐）": "玉虚宫大殿", "太极图，直径 8 米": "太极广场", "石板院子，宽 29 米": "后院", "厢房（弟子住处）": "弟子房", "丹房（面宽 9 米）": "丹房",
         "中间大石阶": "", "侧阶": "", "弟子房（只当街景）": "厢房（街景）"}
door = lambda x, z, t: {"k": "portal", "x": x, "z": z, "label": t, "to": "n"}
go = lambda *p: {"k": "route", "pts": [list(q) for q in p]}
MERGED = {
    "id": "merged", "title": "武当山连成一片", "bounds": [-21, 58, -38, 61], "size": [1560, 1930], "cols": 2,
    "sub": "从山下走到大殿、后院、悬崖静室，中间不切地图；只有进屋和下山才切",
    "items": [
        rect(-21, 58, -38, 61, -8, FOREST),
        *moved(MAIN["items"], (0, 0, 0), lambda i, o: i < 2 or (o["k"] == "tree" and o["x"] > 14) or (o["k"] == "box" and o["x0"] == 14.6)),
        *moved(GATE["items"], GATE_AT, lambda i, o: i in (1, 2)),
        *moved(BACK["items"], BACK_AT, lambda i, o: i == 0 or (o["k"] == "box" and o["x1"] == -15.8)),
        rect(14.6, 15.2, -21, -14.0, 1.8, WALL, "", 4.4), rect(14.6, 15.2, -11.6, -6.9, 1.8, WALL, "", 4.4),
        rect(32, 44, 26, 28, -8, FOREST, "山坡林子（远景，只看不走）"),
        # 新增：半山平台，解剑池和解剑石
        rect(-7, 7, 16.5, 26, -2, SLAB), rect(-11.6, -7, 18.6, 24.0, -2, WATER, "解剑池（新）"),
        {"k": "prop", "x": 5.4, "z": 19.0, "w": 0.9, "d": 0.5, "h": 1.9, "c": WHITE, "label": "解剑石（新）"},
        # 新增：后院下到广场的林间小路
        stairs(18.0, 20.2, -3.0, -7.2, 0, 1.8, ""), {"k": "path", "w": 2.0, "y": 0, "c": DIRT, "pts": [[19.1, -3.0], [19.1, 2.0], [16.8, 4.6], [13, 4.6]], "label": ""},
        *[tree(x, z, 0, t, r) for x, z, t, r in [(-17, 21, "fol_pine_tall", 2.8), (-14, 31, "fol_fir_spire", 1.8), (-9, 34, "fol_fir_slender", 1.6), (11, 22, "fol_maple_full", 2.8), (16, 28, "fol_pine_tall", 2.8), (9, 33, "fol_fir_spire", 1.8),
          (23, 10, "fol_pine_tall", 2.8), (30, 3, "fol_fir_spire", 1.8), (38, 0, "fol_pine_tall", 2.8), (27, 20, "fol_fir_spire", 1.8), (37, 12, "fol_fir_spire", 1.8), (33, 32, "fol_pine_tall", 2.8), (47, 6, "fol_fir_spire", 1.8), (46, 24, "fol_pine_tall", 2.8), (28, 46, "fol_fir_spire", 1.8), (40, 44, "fol_pine_tall", 2.8), (52, 36, "fol_fir_spire", 1.8), (25, 56, "fol_pine_tall", 2.8), (24, -2, "fol_maple_full", 2.4)]],
        {"k": "person", "x": 0.0, "z": 22.0, "name": "侠客", "hero": True},
        go((4.3, 60.0), (4.0, 58.5), (1.8, 55.5), (0, 52.6), (0, -11.6)), go((0, -8.4), (12, -8.4), (12, -12.8), (32, -12.8), (32, -26.6), (37.6, -26.6)), go((32, -15.4), (52.6, -15.4)),
        go((19.1, -12.8), (19.1, 2.0), (16.8, 4.6), (9.4, 4.6)),
        door(0, -13.0, "进大殿"), door(39, -30.0, "进丹房"), door(22, -19.4, "进弟子房"), door(4.2, 59.4, "下山"),
    ],
    "views": [["山门前", "gate"], ["过了牌坊往上走", "stairs_mid"], ["半山平台（新），抬头就是广场", "landing"], ["太极广场", "plaza"], ["玉虚宫前的高台", "terrace"], ["后院", "yard"]],
    "notes": [
        "右边是把现有三张图临时拼起来的实机画面，树和地面接缝还没修。",
        "新做的只有三处：半山平台、后院下到广场的林间小路、三张图之间的山坡。",
        "从山下到大殿约 75 米，走路半分钟，跑 16 秒，两段石阶中间有平台歇脚。",
        "半山平台放解剑池、解剑石：进山先解剑，以后可以做成门规和剧情的落点。",
        "后院多一条小路直接下到广场，做完差事不用原路绕回大殿前。",
        "过牌坊往上走时，匾额会挡住人。做法是人走到后面，横梁自动变淡。",
        "大殿、丹房、弟子房照旧进门切到室内。",
    ],
}

if __name__ == "__main__":
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "layout_merged.json")
    json.dump([MERGED], open(out, "w"), ensure_ascii=False, indent=0)
    print("wrote", out)
