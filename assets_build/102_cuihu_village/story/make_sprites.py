#!/usr/bin/env python3
"""翠湖开场用的两张小人（看板 #102）：主角背药箱走路、老船家罗伯。
都从仓库里已有的精灵改：药箱是照像素画上去的，罗伯用洛阳戴斗笠的路人改灰发、白须、靛蓝衣服。
用法：python3 make_sprites.py [预览图]"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

TEX = Path(__file__).resolve().parents[3] / "demos/godot-cuihu/assets/textures"
CW, CH = 64, 96
OUTLINE = (38, 26, 24)
WOOD = [(150, 108, 70), (128, 88, 56), (104, 70, 46), (82, 54, 38)]
ROPE = (196, 172, 124)
LABEL = (206, 190, 150)


def crate(w: int, h: int, front: bool) -> np.ndarray:
    """一只扎了草绳的木药箱。front：看得见贴了纸签的那一面。"""
    a = np.zeros((h, w, 4), np.uint8)
    a[..., 3] = 255
    a[..., :3] = OUTLINE
    for y in range(1, h - 1):
        plank = (y - 1) // 4
        shade = WOOD[1] if plank % 2 else WOOD[0]
        a[y, 1:-1, :3] = WOOD[2] if (y - 1) % 4 == 3 else shade
    a[1, 1:-1, :3] = (176, 132, 90)
    a[1:-1, -2, :3] = WOOD[2]
    a[-2, 1:-1, :3] = WOOD[3]
    if front:
        for x in (4, w - 5):
            a[1:-1, x, :3] = ROPE
        cx, cy = w // 2, h // 2
        a[cy - 3:cy + 3, cx - 2:cx + 2, :3] = LABEL
        a[cy - 2:cy + 2, cx - 1:cx + 1, :3] = (150, 62, 48)
    else:
        a[1:-1, w // 2, :3] = ROPE
    return a


def box_normal(a: np.ndarray) -> np.ndarray:
    n = np.zeros_like(a)
    n[..., :3] = (128, 128, 255)
    n[0:2, :, :3] = (128, 200, 220)
    n[-2:, :, :3] = (128, 60, 220)
    n[:, 0:2, :3] = (60, 128, 220)
    n[:, -2:, :3] = (200, 128, 220)
    n[..., 3] = a[..., 3]
    return n


def put(cell: np.ndarray, nrm: np.ndarray, box: np.ndarray, x: int, y: int, behind: bool) -> None:
    bn = box_normal(box)
    for j in range(box.shape[0]):
        for i in range(box.shape[1]):
            px, py = x + i, y + j
            if 0 <= px < CW and 0 <= py < CH and not (behind and cell[py, px, 3] > 127):
                cell[py, px] = box[j, i]
                nrm[py, px] = bn[j, i]


def hero_carry() -> None:
    sheet = np.array(Image.open(TEX / "swordsman_sheet.png").convert("RGBA"))
    norm = np.array(Image.open(TEX / "swordsman_normal.png").convert("RGBA"))
    ref = [int(np.argmax(sheet[r * CH:(r + 1) * CH, :CW, 3].max(1) > 127)) for r in range(4)]
    for r in range(4):
        for c in range(sheet.shape[1] // CW):
            cell = sheet[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW]
            nrm = norm[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW]
            bob = int(np.argmax(cell[..., 3].max(1) > 127)) - ref[r]
            top = 45 + bob
            if r == 0:  # 正面：箱子从肩后露出两边，胸前两道背绳
                put(cell, nrm, crate(34, 22, False), 15, top - 3, True)
                for y in range(top + 1, top + 13):
                    for x in (26, 37):
                        if cell[y, x, 3] > 127:
                            cell[y, x, :3] = ROPE
                            cell[y, x - 1, :3] = (120, 92, 60)
            elif r == 3:
                put(cell, nrm, crate(26, 22, True), 19, top, False)
            else:
                left = r == 1
                put(cell, nrm, crate(15, 22, False), 38 if left else 11, top - 1, True)
                for k in range(9):  # 肩上绕过来的背绳
                    y, x = top + k, (34 - k // 3) if left else (29 + k // 3)
                    if cell[y, x, 3] > 127:
                        cell[y, x, :3] = ROPE
    Image.fromarray(sheet).save(TEX / "swordsman_carry_sheet.png")
    Image.fromarray(norm).save(TEX / "swordsman_carry_normal.png")


def luobo() -> None:
    a = np.array(Image.open(TEX / "npc_civ_07_sheet.png").convert("RGBA"))
    Image.open(TEX / "npc_civ_07_normal.png").save(TEX / "npc_luobo_normal.png")
    rgb = a[..., :3].astype(int)
    on = a[..., 3] > 127
    lum = rgb.sum(-1) / 3
    skin = on & (rgb[..., 0] > 190) & (rgb[..., 0] - rgb[..., 2] > 30)
    for r in range(4):
        for c in range(4):
            y0, x0 = r * CH, c * CW
            s = np.s_[y0:y0 + CH, x0:x0 + CW]
            cell, o, l, k = a[s], on[s], lum[s], skin[s]
            yy, xx = np.mgrid[0:CH, 0:CW]
            brim = 33
            face = k & (yy > brim) & (yy < 50)
            chin = int(np.where(face.any(1))[0].max()) if face.any() else 48
            hair = o & (yy > brim) & (yy <= chin) & ~k & (l > 24) & (l < 110)
            if r != 3:  # 眉眼留着
                fx = np.where(face.any(0))[0]
                hair &= ~((xx > fx.min() + 1) & (xx < fx.max() - 1) & (yy > brim + 2))
            g = np.clip(l[hair] * 0.9 + 96, 0, 212)
            cell[hair, 0], cell[hair, 1], cell[hair, 2] = g, g * 0.99, g * 0.95
            if r != 3:  # 白须
                fx = np.where(face[chin - 3:chin + 1].any(0))[0]
                m = {0: (fx.min() + 2, fx.max() - 2), 1: (fx.min(), fx.min() + 5), 2: (fx.max() - 5, fx.max())}[r]
                mid = (m[0] + m[1]) // 2
                for y in range(chin - 1, chin + 5):
                    d = max(0, y - chin)
                    for x in range(m[0] + d, m[1] - d + 1):
                        if o[y, x]:
                            v = 226 if (x + y) % 3 else 196
                            cell[y, x, :3] = (v, v - 2, v - 10)
                cell[chin - 1, mid, :3] = (150, 96, 80)
            body = o & (yy > chin + 1) & (yy < 82) & ~k & (l > 34) & (l < 120)
            body &= ~((cell[..., 0] > 190) & (cell[..., 2] > 180))
            v = l[body]
            cell[body, 0], cell[body, 1], cell[body, 2] = np.clip(v * 0.78, 0, 255), np.clip(v * 0.92, 0, 255), np.clip(v * 1.10, 0, 255)
    Image.fromarray(a).save(TEX / "npc_luobo_sheet.png")


if __name__ == "__main__":
    hero_carry()
    luobo()
    if len(sys.argv) > 1:
        out = Image.new("RGBA", (8 * 128, 4 * 192), (120, 130, 120, 255))
        h, l = (Image.open(TEX / f) for f in ("swordsman_carry_sheet.png", "npc_luobo_sheet.png"))
        for r in range(4):
            for i, c in enumerate((0, 1, 4, 8)):
                out.alpha_composite(h.crop((c * CW, r * CH, (c + 1) * CW, (r + 1) * CH)).resize((128, 192), 0), (i * 128, r * 192))
        out.alpha_composite(l.resize((512, 768), 0), (512, 0))
        out.save(sys.argv[1])
