#!/usr/bin/env python3
"""
Generate commercial HD-2D pixel-art 4x4 walk spritesheet for the white-robed swordsman
(Wandering Sword / 逸剑风云决 style) at 256x384 (64x96 per frame, feet anchored at y=92).
Strictly binary alpha (0 or 255) with hue-shifted pixel outlines and zero fringe.
"""

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT_PATH = Path("/Users/kaihe/projects/2dhd/assets_build/exports/textures/swordsman_sheet.png")
TEST_PREVIEW_PATH = Path("/Users/kaihe/projects/2dhd/assets_build/05_sprites_tex/swordsman_test_3x.png")

C = {
    "TRANSP": (0, 0, 0, 0),
    # Outlines (hue-shifted dark tones, never harsh pure black)
    "OL_HAIR": (32, 23, 22, 255),
    "OL_SKIN": (74, 44, 34, 255),
    "OL_ROBE": (52, 58, 74, 255),
    "OL_DARK": (28, 30, 40, 255),
    "OL_GOLD": (76, 48, 18, 255),
    # Hair
    "HAIR_D": (38, 28, 27, 255),
    "HAIR_M": (58, 44, 40, 255),
    "HAIR_L": (86, 66, 58, 255),
    "HAIR_H": (116, 92, 80, 255),
    # Skin
    "SKIN_H": (255, 232, 212, 255),
    "SKIN_M": (244, 203, 174, 255),
    "SKIN_S": (218, 168, 138, 255),
    "SKIN_D": (182, 128, 102, 255),
    "CHEEK":  (236, 166, 146, 255),
    "EYE_D":  (34, 24, 24, 255),
    "EYE_W":  (252, 248, 245, 255),
    # White Wuxia Robe (warm ivory sunlit -> cool slate-blue shadows)
    "ROBE_H": (252, 250, 242, 255),
    "ROBE_M": (234, 232, 224, 255),
    "ROBE_S": (194, 198, 210, 255),
    "ROBE_D": (146, 154, 170, 255),
    "ROBE_X": (106, 116, 134, 255),
    # Dark Inner Collar, Sash & Trousers
    "NAVY_H": (82, 98, 124, 255),
    "NAVY_M": (52, 64, 86, 255),
    "NAVY_D": (34, 42, 58, 255),
    "PANT_M": (76, 82, 96, 255),
    "PANT_D": (50, 56, 68, 255),
    "BOOT_H": (76, 70, 80, 255),
    "BOOT_M": (46, 44, 52, 255),
    "BOOT_D": (28, 26, 34, 255),
    # Gold / Jade / Sword
    "GOLD_H": (254, 226, 132, 255),
    "GOLD_M": (224, 178, 72, 255),
    "GOLD_D": (164, 116, 36, 255),
    "JADE_H": (128, 210, 176, 255),
    "JADE_M": (70, 156, 124, 255),
    "SCAB_H": (92, 100, 118, 255),
    "SCAB_M": (56, 62, 76, 255),
    "SCAB_D": (36, 40, 52, 255),
    "SILV_H": (226, 232, 240, 255),
    "SILV_M": (158, 168, 182, 255),
    # Headband / Topknot ribbon
    "RIB_H":  (244, 246, 250, 255),
    "RIB_S":  (174, 184, 202, 255),
}


class PixelCell:
    """64x96 crisp pixel canvas with tag-aware selective outlining."""

    def __init__(self, w=64, h=96):
        self.w = w
        self.h = h
        self.rgba = np.zeros((h, w, 4), dtype=np.uint8)
        self.tag = np.full((h, w), "", dtype=object)

    def px(self, x, y, col_key, tag=None):
        xi, yi = int(round(x)), int(round(y))
        if 0 <= xi < self.w and 0 <= yi < self.h:
            self.rgba[yi, xi] = C[col_key]
            if tag is not None:
                self.tag[yi, xi] = tag

    def hline(self, x0, x1, y, col_key, tag=None):
        if x0 > x1:
            x0, x1 = x1, x0
        for x in range(int(round(x0)), int(round(x1)) + 1):
            self.px(x, y, col_key, tag)

    def rect(self, x0, y0, x1, y1, col_key, tag=None):
        for y in range(int(round(y0)), int(round(y1)) + 1):
            self.hline(x0, x1, y, col_key, tag)

    def ellipse_fill(self, cx, cy, rx, ry, col_key, tag=None):
        x0, x1 = int(np.floor(cx - rx)), int(np.ceil(cx + rx))
        y0, y1 = int(np.floor(cy - ry)), int(np.ceil(cy + ry))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if ((x - cx) / max(rx, 0.5)) ** 2 + ((y - cy) / max(ry, 0.5)) ** 2 <= 1.0:
                    self.px(x, y, col_key, tag)

    def line(self, x0, y0, x1, y1, col_key, tag=None, thickness=1):
        steps = max(abs(x1 - x0), abs(y1 - y0), 1) * 2
        for i in range(steps + 1):
            t = i / steps
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            if thickness <= 1:
                self.px(x, y, col_key, tag)
            else:
                self.ellipse_fill(x, y, thickness * 0.45, thickness * 0.45, col_key, tag)

    def apply_selective_outline(self):
        """Add 4-connected hue-shifted 1px dark outline around opaque pixels."""
        a = self.rgba[:, :, 3]
        out_rgba = self.rgba.copy()
        tag_map = {
            "hair": C["OL_HAIR"],
            "skin": C["OL_SKIN"],
            "robe": C["OL_ROBE"],
            "gold": C["OL_GOLD"],
            "dark": C["OL_DARK"],
            "sword": C["OL_DARK"],
            "rib": C["OL_ROBE"],
        }
        for y in range(1, self.h - 1):
            for x in range(1, self.w - 1):
                if a[y, x] != 0:
                    continue
                neigh_tags = []
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if a[ny, nx] > 0:
                        neigh_tags.append(self.tag[ny, nx])
                if not neigh_tags:
                    continue
                chosen = C["OL_ROBE"]
                for priority in ("dark", "sword", "hair", "gold", "skin", "robe", "rib"):
                    if priority in neigh_tags:
                        chosen = tag_map[priority]
                        break
                out_rgba[y, x] = chosen
        self.rgba = out_rgba


def draw_sword_front(c: PixelCell, bob_y: int):
    """Front view: hilt over viewer top-right (char left shoulder), tip peeking bottom-left."""
    hx0, hy0 = 40, 39 + bob_y
    hx1, hy1 = 48, 29 + bob_y
    tx0, ty0 = 22, 66 + bob_y
    tx1, ty1 = 15, 76 + bob_y

    c.line(tx0, ty0, tx1, ty1, "SCAB_M", "sword", thickness=2)
    c.px(tx1, ty1, "SILV_H", "sword")
    c.px(tx1 + 1, ty1 - 1, "SILV_M", "sword")

    c.line(hx0 - 2, hy0 - 2, hx0 + 2, hy0 + 2, "GOLD_M", "gold", thickness=2)
    c.px(hx0 - 2, hy0 - 2, "GOLD_H", "gold")
    c.line(hx0 + 1, hy0 - 1, hx1 - 1, hy1 + 1, "NAVY_D", "sword", thickness=2)
    c.px(hx0 + 3, hy0 - 3, "NAVY_H", "sword")
    c.px(hx0 + 5, hy0 - 5, "NAVY_H", "sword")
    c.ellipse_fill(hx1, hy1, 1.3, 1.3, "GOLD_M", "gold")
    c.px(hx1, hy1 - 1, "GOLD_H", "gold")


def draw_sword_back(c: PixelCell, bob_y: int):
    """Back view (180-deg consistent with Front): hilt top-left, scabbard tip bottom-right."""
    hx0, hy0 = 24, 39 + bob_y
    hx1, hy1 = 16, 29 + bob_y
    tx1, ty1 = 48, 76 + bob_y

    c.line(hx0, hy0, tx1, ty1, "SCAB_M", "sword", thickness=3)
    c.line(hx0 + 1, hy0 - 1, tx1 + 1, ty1 - 1, "SCAB_H", "sword", thickness=1)
    c.line(hx0 - 1, hy0 + 1, tx1 - 1, ty1 + 1, "SCAB_D", "sword", thickness=1)
    c.line(tx1 - 2, ty1 - 2, tx1, ty1, "SILV_M", "sword", thickness=2)
    c.px(tx1, ty1, "SILV_H", "sword")
    c.line(29, 45 + bob_y, 27, 47 + bob_y, "GOLD_M", "gold", thickness=1)
    c.line(39, 60 + bob_y, 37, 62 + bob_y, "GOLD_M", "gold", thickness=1)

    c.line(hx0 + 2, hy0 - 2, hx0 - 2, hy0 + 2, "GOLD_M", "gold", thickness=2)
    c.px(hx0 + 2, hy0 - 2, "GOLD_H", "gold")
    c.line(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, "NAVY_D", "sword", thickness=2)
    c.px(hx0 - 3, hy0 - 3, "NAVY_H", "sword")
    c.px(hx0 - 5, hy0 - 5, "NAVY_H", "sword")
    c.ellipse_fill(hx1, hy1, 1.3, 1.3, "GOLD_M", "gold")
    c.px(hx1, hy1 - 1, "GOLD_H", "gold")


def draw_sword_side(c: PixelCell, facing: str, bob_y: int):
    """Side view: hilt cleanly angled behind shoulder, scabbard tip trailing cleanly behind hem."""
    dir_b = 1 if facing == "left" else -1
    cx = 32
    gx, gy = cx + dir_b * 7, 39 + bob_y
    px, py = cx + dir_b * 14, 29 + bob_y

    # Scabbard tail clearly protruding behind lower hem
    c.line(cx + dir_b * 6, 66 + bob_y, cx + dir_b * 14, 77 + bob_y, "SCAB_M", "sword", thickness=2)
    c.line(cx + dir_b * 7, 66 + bob_y, cx + dir_b * 13, 74 + bob_y, "SCAB_H", "sword", thickness=1)
    c.px(cx + dir_b * 14, 77 + bob_y, "SILV_H", "sword")
    c.px(cx + dir_b * 13, 76 + bob_y, "SILV_M", "sword")

    c.line(gx, gy, px, py, "NAVY_D", "sword", thickness=2)
    c.px(gx + dir_b * 2, gy - 2, "NAVY_H", "sword")
    c.px(gx + dir_b * 4, gy - 4, "NAVY_H", "sword")
    c.line(gx - dir_b * 2, gy - 2, gx + dir_b * 2, gy + 2, "GOLD_M", "gold", thickness=2)
    c.px(gx - dir_b * 2, gy - 2, "GOLD_H", "gold")
    c.ellipse_fill(px, py, 1.2, 1.2, "GOLD_M", "gold")
    c.px(px, py - 1, "GOLD_H", "gold")


def draw_head_front(c: PixelCell, bob_y: int, col: int):
    cx = 32
    by = bob_y

    c.rect(23, 27 + by, 23, 30 + by, "SKIN_S", "skin")
    c.rect(41, 27 + by, 41, 30 + by, "SKIN_S", "skin")

    c.ellipse_fill(cx, 27 + by, 8.2, 8.2, "SKIN_M", "skin")
    c.hline(27, 37, 34 + by, "SKIN_S", "skin")
    c.hline(29, 35, 35 + by, "SKIN_D", "skin")
    c.rect(28, 22 + by, 35, 25 + by, "SKIN_H", "skin")
    c.px(32, 28 + by, "SKIN_H", "skin")
    c.px(32, 29 + by, "SKIN_S", "skin")
    c.hline(26, 27, 30 + by, "CHEEK", "skin")
    c.hline(37, 38, 30 + by, "CHEEK", "skin")
    c.hline(31, 33, 32 + by, "SKIN_D", "skin")

    c.hline(26, 29, 25 + by, "HAIR_D", "skin")
    c.hline(35, 38, 25 + by, "HAIR_D", "skin")
    c.rect(27, 27 + by, 28, 29 + by, "EYE_D", "skin")
    c.px(27, 27 + by, "EYE_W", "skin")
    c.px(29, 28 + by, "EYE_W", "skin")
    c.rect(36, 27 + by, 37, 29 + by, "EYE_D", "skin")
    c.px(36, 27 + by, "EYE_W", "skin")
    c.px(35, 28 + by, "EYE_W", "skin")

    c.ellipse_fill(cx, 19 + by, 9.5, 4.8, "HAIR_M", "hair")
    c.ellipse_fill(cx - 1, 18 + by, 6.5, 2.5, "HAIR_L", "hair")
    c.hline(28, 34, 15 + by, "HAIR_H", "hair")
    c.hline(24, 30, 21 + by, "HAIR_D", "hair")
    c.hline(34, 40, 21 + by, "HAIR_D", "hair")
    c.hline(24, 27, 22 + by, "HAIR_D", "hair")
    c.hline(37, 40, 22 + by, "HAIR_D", "hair")
    c.rect(23, 22 + by, 24, 28 + by, "HAIR_D", "hair")
    c.px(24, 29 + by, "HAIR_D", "hair")
    c.px(24, 30 + by, "HAIR_M", "hair")
    c.rect(40, 22 + by, 41, 28 + by, "HAIR_D", "hair")
    c.px(40, 29 + by, "HAIR_D", "hair")
    c.px(40, 30 + by, "HAIR_M", "hair")

    c.hline(24, 40, 18 + by, "RIB_H", "hair")
    c.hline(25, 39, 19 + by, "RIB_S", "hair")

    c.ellipse_fill(cx, 12 + by, 4.0, 3.8, "HAIR_M", "hair")
    c.ellipse_fill(cx - 1, 11 + by, 2.0, 1.8, "HAIR_L", "hair")
    c.px(cx - 1, 10 + by, "HAIR_H", "hair")
    c.hline(29, 35, 14 + by, "GOLD_M", "gold")
    c.hline(30, 34, 14 + by, "GOLD_H", "gold")
    c.hline(28, 36, 15 + by, "GOLD_D", "gold")


def draw_head_back(c: PixelCell, bob_y: int, col: int):
    cx = 32
    by = bob_y
    c.ellipse_fill(cx, 25 + by, 9.4, 9.8, "HAIR_M", "hair")
    c.ellipse_fill(cx - 1, 20 + by, 6.2, 3.8, "HAIR_L", "hair")
    c.hline(28, 34, 16 + by, "HAIR_H", "hair")
    for sx in (26, 29, 32, 35, 38):
        c.line(sx, 24 + by, sx, 33 + by, "HAIR_D", "hair")
    c.hline(26, 38, 34 + by, "HAIR_D", "hair")

    c.ellipse_fill(cx, 12 + by, 4.0, 3.8, "HAIR_M", "hair")
    c.ellipse_fill(cx - 1, 11 + by, 2.0, 1.8, "HAIR_L", "hair")
    c.hline(29, 35, 14 + by, "GOLD_M", "gold")
    c.hline(30, 34, 14 + by, "GOLD_H", "gold")

    c.hline(24, 40, 18 + by, "RIB_H", "hair")
    c.hline(25, 39, 19 + by, "RIB_S", "hair")
    c.rect(31, 18 + by, 33, 20 + by, "RIB_H", "hair")
    sway = 2 if col == 1 else (-2 if col == 3 else 0)
    c.line(31, 20 + by, 28 + sway, 31 + by, "RIB_H", "rib", thickness=2)
    c.line(32, 20 + by, 29 + sway, 31 + by, "RIB_S", "rib", thickness=1)
    c.line(33, 20 + by, 36 + sway, 30 + by, "RIB_H", "rib", thickness=2)
    c.line(34, 20 + by, 37 + sway, 30 + by, "RIB_S", "rib", thickness=1)


def draw_head_side(c: PixelCell, facing: str, bob_y: int, col: int):
    cx = 32
    by = bob_y
    d = -1 if facing == "left" else 1
    b = -d

    sway_y = -1 if col in (1, 3) else 0
    c.line(cx + b * 7, 19 + by, cx + b * 12, 26 + by + sway_y, "RIB_H", "rib", thickness=2)
    c.line(cx + b * 8, 20 + by, cx + b * 12, 27 + by + sway_y, "RIB_S", "rib", thickness=1)

    c.ellipse_fill(cx + d * 1.5, 27 + by, 7.0, 8.0, "SKIN_M", "skin")
    c.px(cx + d * 9, 28 + by, "SKIN_M", "skin")
    c.px(cx + d * 9, 29 + by, "SKIN_S", "skin")
    c.hline(cx + d * 2, cx + d * 7, 34 + by, "SKIN_S", "skin")
    c.hline(cx + d * 1, cx + d * 6, 35 + by, "SKIN_D", "skin")
    c.rect(cx + d * 3, 22 + by, cx + d * 7, 25 + by, "SKIN_H", "skin")
    c.px(cx + d * 5, 30 + by, "CHEEK", "skin")
    c.px(cx + d * 6, 30 + by, "CHEEK", "skin")

    ex = cx + d * 6
    c.hline(ex - 1, ex + 1, 25 + by, "HAIR_D", "skin")
    c.rect(ex, 27 + by, ex + d, 29 + by, "EYE_D", "skin")
    c.px(ex, 27 + by, "EYE_W", "skin")

    c.ellipse_fill(cx + b * 1.5, 23 + by, 8.2, 8.6, "HAIR_M", "hair")
    c.ellipse_fill(cx + b * 2.2, 29 + by, 4.8, 5.8, "HAIR_D", "hair")
    c.ellipse_fill(cx + b * 1, 18 + by, 6.2, 3.0, "HAIR_L", "hair")
    c.hline(cx - 3, cx + 3, 15 + by, "HAIR_H", "hair")
    c.rect(cx + b * 1, 22 + by, cx + d * 1, 31 + by, "HAIR_D", "hair")
    c.rect(cx + b * 1, 27 + by, cx, 30 + by, "SKIN_S", "skin")

    c.hline(cx - 7, cx + 7, 18 + by, "RIB_H", "hair")
    c.hline(cx - 7, cx + 7, 19 + by, "RIB_S", "hair")

    tx = cx + b * 1
    c.ellipse_fill(tx, 12 + by, 3.8, 3.6, "HAIR_M", "hair")
    c.ellipse_fill(tx - 1, 11 + by, 1.8, 1.6, "HAIR_L", "hair")
    c.hline(tx - 3, tx + 3, 14 + by, "GOLD_M", "gold")
    c.hline(tx - 2, tx + 2, 14 + by, "GOLD_H", "gold")


def draw_legs_front_back(c: PixelCell, is_back: bool, col: int, bob_y: int):
    l_bot = 91 if col != 3 else 89
    r_bot = 91 if col != 1 else 89
    l_x0, l_x1 = 25, 30
    r_x0, r_x1 = 34, 39

    c.rect(l_x0, 74 + bob_y, l_x1, l_bot - 5, "PANT_M", "dark")
    c.rect(l_x0, 74 + bob_y, l_x0 + 1, l_bot - 5, "PANT_D", "dark")
    c.rect(r_x0, 74 + bob_y, r_x1, r_bot - 5, "PANT_M", "dark")
    c.rect(r_x1 - 1, 74 + bob_y, r_x1, r_bot - 5, "PANT_D", "dark")

    for bx0, bx1, bot in ((l_x0 - 1, l_x1, l_bot), (r_x0, r_x1 + 1, r_bot)):
        c.rect(bx0, bot - 5, bx1, bot - 1, "BOOT_M", "dark")
        c.hline(bx0 + 1, bx1 - 1, bot, "BOOT_D", "dark")
        c.hline(bx0, bx1, bot - 5, "BOOT_H", "dark")
        if not is_back:
            c.hline(bx0 + 1, bx1 - 1, bot - 2, "BOOT_H", "dark")


def draw_legs_side(c: PixelCell, facing: str, col: int, bob_y: int):
    d = -1 if facing == "left" else 1
    cx = 32
    if col == 0 or col == 2:
        front_off = 2 * d
        back_off = -2 * d
        f_bot, b_bot = 91, 90 if col == 2 else 91
    elif col == 1:
        front_off = 6 * d
        back_off = -6 * d
        f_bot, b_bot = 91, 89
    else:
        front_off = -5 * d
        back_off = 6 * d
        f_bot, b_bot = 89, 91

    bx = cx + back_off
    c.line(cx, 74 + bob_y, bx, b_bot - 4, "PANT_D", "dark", thickness=5)
    c.rect(bx - 3, b_bot - 4, bx + 3, b_bot - 1, "BOOT_D", "dark")
    c.hline(bx - 2, bx + 2, b_bot, "BOOT_D", "dark")
    c.hline(bx - 2, bx + 3, b_bot - 4, "BOOT_M", "dark")

    fx = cx + front_off
    c.line(cx, 74 + bob_y, fx, f_bot - 4, "PANT_M", "dark", thickness=5)
    c.rect(fx - 3, f_bot - 4, fx + 3, f_bot - 1, "BOOT_M", "dark")
    c.hline(fx - 2, fx + 2, f_bot, "BOOT_D", "dark")
    c.hline(fx - 2, fx + 3, f_bot - 4, "BOOT_H", "dark")


def draw_torso_robe_front_back(c: PixelCell, is_back: bool, col: int, bob_y: int):
    cx = 32
    by = bob_y
    hem_sway = 1 if col == 1 else (-1 if col == 3 else 0)

    for y in range(58 + by, 79 + by):
        t = (y - (58 + by)) / 20.0
        half_w = 8 + t * 4.5
        shift = int(round(hem_sway * t * 1.5))
        x0 = int(round(cx - half_w)) + shift
        x1 = int(round(cx + half_w)) + shift
        c.hline(x0, x1, y, "ROBE_M", "robe")
        c.hline(x0, x0 + 2, y, "ROBE_H" if not is_back else "ROBE_S", "robe")
        c.hline(x1 - 2, x1, y, "ROBE_S", "robe")
        c.px(cx - 4 + shift, y, "ROBE_S", "robe")
        c.px(cx + 4 + shift, y, "ROBE_D", "robe")
        if not is_back and y >= 68 + by:
            c.hline(cx - 1 + shift, cx + 1 + shift, y, "ROBE_D", "robe")
            if y >= 73 + by:
                c.px(cx + shift, y, "PANT_D", "dark")
        if y >= 76 + by:
            c.hline(x0, x1, y, "ROBE_S" if y == 76 + by else "ROBE_D", "robe")

    for y in range(37 + by, 58 + by):
        if y < 41 + by:
            t_sh = (y - (37 + by)) / 4.0
            half_w = 4.5 + t_sh * 5.5
        else:
            t = (y - (41 + by)) / 17.0
            half_w = 10.0 - t * 2.2
        x0 = int(round(cx - half_w))
        x1 = int(round(cx + half_w))
        c.hline(x0, x1, y, "ROBE_M", "robe")
        c.hline(x0, x0 + 2, y, "ROBE_H", "robe")
        c.hline(x1 - 2, x1, y, "ROBE_S", "robe")

    c.rect(29, 34 + by, 35, 38 + by, "SKIN_S" if is_back else "SKIN_M", "skin")
    if not is_back:
        c.line(27, 38 + by, 35, 48 + by, "NAVY_M", "robe", thickness=2)
        c.line(37, 38 + by, 31, 46 + by, "NAVY_D", "robe", thickness=2)
        c.line(26, 39 + by, 35, 50 + by, "ROBE_H", "robe", thickness=2)
        c.line(36, 40 + by, 31, 48 + by, "ROBE_S", "robe", thickness=1)
        c.hline(30, 34, 39 + by, "SKIN_M", "skin")
        c.hline(31, 33, 40 + by, "SKIN_S", "skin")
    else:
        c.hline(28, 36, 38 + by, "NAVY_M", "robe")
        c.hline(28, 36, 39 + by, "ROBE_S", "robe")
        c.line(25, 39 + by, 40, 56 + by, "NAVY_D", "dark", thickness=1)

    c.rect(24, 55 + by, 40, 58 + by, "NAVY_M", "dark")
    c.hline(24, 40, 55 + by, "NAVY_H", "dark")
    c.hline(24, 40, 58 + by, "NAVY_D", "dark")
    if not is_back:
        c.rect(30, 55 + by, 34, 58 + by, "GOLD_M", "gold")
        c.hline(31, 33, 56 + by, "GOLD_H", "gold")
        c.rect(37, 59 + by, 38, 63 + by, "JADE_M", "gold")
        c.px(37, 60 + by, "JADE_H", "gold")
        c.rect(37, 64 + by, 38, 66 + by, "GOLD_M", "gold")

    l_arm_dy = -2 if col == 1 else (2 if col == 3 else 0)
    r_arm_dy = 2 if col == 1 else (-2 if col == 3 else 0)
    c.ellipse_fill(20, 46 + by + l_arm_dy, 3.4, 5.8, "ROBE_M", "robe")
    c.ellipse_fill(19, 44 + by + l_arm_dy, 2.0, 3.6, "ROBE_H", "robe")
    c.line(23, 42 + by + l_arm_dy, 23, 51 + by + l_arm_dy, "ROBE_D", "robe")
    c.hline(17, 22, 51 + by + l_arm_dy, "ROBE_D", "robe")
    c.hline(18, 22, 52 + by + l_arm_dy, "NAVY_M", "robe")
    c.rect(19, 53 + by + l_arm_dy, 21, 55 + by + l_arm_dy, "SKIN_M", "skin")

    c.ellipse_fill(44, 46 + by + r_arm_dy, 3.4, 5.8, "ROBE_S", "robe")
    c.ellipse_fill(43, 44 + by + r_arm_dy, 1.8, 3.4, "ROBE_M", "robe")
    c.line(41, 42 + by + r_arm_dy, 41, 51 + by + r_arm_dy, "ROBE_D", "robe")
    c.hline(42, 47, 51 + by + r_arm_dy, "ROBE_D", "robe")
    c.hline(42, 46, 52 + by + r_arm_dy, "NAVY_M", "robe")
    c.rect(43, 53 + by + r_arm_dy, 45, 55 + by + r_arm_dy, "SKIN_S", "skin")


def draw_torso_robe_side(c: PixelCell, facing: str, col: int, bob_y: int):
    cx = 32
    by = bob_y
    d = -1 if facing == "left" else 1
    hem_sway = 1 if col == 1 else (-1 if col == 3 else 0)

    for y in range(58 + by, 79 + by):
        t = (y - (58 + by)) / 20.0
        w_f = 5.2 + t * 3.8
        w_b = 6.2 + t * 4.2
        x_a = int(round(cx - w_f)) if d < 0 else int(round(cx - w_b))
        x_b = int(round(cx + w_b)) if d < 0 else int(round(cx + w_f))
        x_a += int(round(hem_sway * t))
        x_b += int(round(hem_sway * t))
        c.hline(x_a, x_b, y, "ROBE_M", "robe")
        if d < 0:
            c.hline(x_a, x_a + 2, y, "ROBE_H", "robe")
            c.hline(x_b - 3, x_b, y, "ROBE_S", "robe")
        else:
            c.hline(x_b - 2, x_b, y, "ROBE_H", "robe")
            c.hline(x_a, x_a + 3, y, "ROBE_S", "robe")
        c.px(cx, y, "ROBE_D", "robe")
        if y >= 76 + by:
            c.hline(x_a, x_b, y, "ROBE_D", "robe")

    for y in range(37 + by, 58 + by):
        if y < 41 + by:
            t_sh = (y - (37 + by)) / 4.0
            hw = 3.8 + t_sh * 3.8
        else:
            t = (y - (41 + by)) / 17.0
            hw = 7.6 - t * 1.6
        x0, x1 = int(round(cx - hw)), int(round(cx + hw))
        c.hline(x0, x1, y, "ROBE_M", "robe")
        c.hline(x0 if d < 0 else x1 - 2, x0 + 2 if d < 0 else x1, y, "ROBE_H", "robe")
        c.hline(x1 - 2 if d < 0 else x0, x1 if d < 0 else x0 + 2, y, "ROBE_S", "robe")

    c.rect(cx - 2, 34 + by, cx + 2, 38 + by, "SKIN_M", "skin")
    c.hline(cx - 4, cx + 4, 38 + by, "NAVY_M", "robe")
    c.line(cx + d * 4, 39 + by, cx + d * 1, 47 + by, "NAVY_D", "robe", thickness=1)

    c.rect(cx - 6, 55 + by, cx + 6, 58 + by, "NAVY_M", "dark")
    c.hline(cx - 6, cx + 6, 55 + by, "NAVY_H", "dark")
    c.hline(cx - 6, cx + 6, 58 + by, "NAVY_D", "dark")
    c.rect(cx + d * 3, 55 + by, cx + d * 5, 58 + by, "GOLD_M", "gold")
    c.rect(cx - d * 1, 59 + by, cx, 63 + by, "JADE_M", "gold")
    c.rect(cx - d * 1, 64 + by, cx, 66 + by, "GOLD_M", "gold")

    arm_dx = (3 * d) if col == 1 else ((-3 * d) if col == 3 else 0)
    arm_dy = -1 if col in (1, 3) else 0
    ax = cx + arm_dx
    c.ellipse_fill(ax, 46 + by + arm_dy, 3.3, 5.8, "ROBE_M", "robe")
    c.ellipse_fill(ax + d, 44 + by + arm_dy, 1.8, 3.6, "ROBE_H", "robe")
    c.line(ax - 3, 42 + by + arm_dy, ax - 3, 51 + by + arm_dy, "ROBE_D", "robe")
    c.line(ax + 3, 42 + by + arm_dy, ax + 3, 51 + by + arm_dy, "ROBE_D", "robe")
    c.hline(ax - 3, ax + 3, 51 + by + arm_dy, "ROBE_D", "robe")
    c.hline(ax - 2, ax + 2, 52 + by + arm_dy, "NAVY_M", "robe")
    c.rect(ax + d - 1, 53 + by + arm_dy, ax + d + 1, 55 + by + arm_dy, "SKIN_M", "skin")


def render_cell(row: int, col: int) -> np.ndarray:
    c = PixelCell(64, 96)
    bob_y = 1 if col in (1, 3) else 0

    if row == 0:
        draw_sword_front(c, bob_y=bob_y)
        draw_legs_front_back(c, is_back=False, col=col, bob_y=bob_y)
        draw_torso_robe_front_back(c, is_back=False, col=col, bob_y=bob_y)
        draw_head_front(c, bob_y=bob_y, col=col)
    elif row == 3:
        draw_legs_front_back(c, is_back=True, col=col, bob_y=bob_y)
        draw_torso_robe_front_back(c, is_back=True, col=col, bob_y=bob_y)
        draw_head_back(c, bob_y=bob_y, col=col)
        draw_sword_back(c, bob_y=bob_y)
    elif row == 1:
        draw_sword_side(c, facing="left", bob_y=bob_y)
        draw_legs_side(c, facing="left", col=col, bob_y=bob_y)
        draw_torso_robe_side(c, facing="left", col=col, bob_y=bob_y)
        draw_head_side(c, facing="left", bob_y=bob_y, col=col)
    elif row == 2:
        draw_sword_side(c, facing="right", bob_y=bob_y)
        draw_legs_side(c, facing="right", col=col, bob_y=bob_y)
        draw_torso_robe_side(c, facing="right", col=col, bob_y=bob_y)
        draw_head_side(c, facing="right", bob_y=bob_y, col=col)

    c.apply_selective_outline()

    alpha = c.rgba[:, :, 3]
    c.rgba[alpha < 128] = (0, 0, 0, 0)
    c.rgba[alpha >= 128, 3] = 255
    return c.rgba


def build():
    sheet = np.zeros((384, 256, 4), dtype=np.uint8)
    for r in range(4):
        for col in range(4):
            cell = render_cell(r, col)
            ys, _ = np.where(cell[:, :, 3] > 0)
            assert ys.max() == 92, f"r{r}c{col} bottom y={ys.max()} != 92"
            sheet[r * 96:(r + 1) * 96, col * 64:(col + 1) * 64] = cell

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    im = Image.fromarray(sheet, "RGBA")
    im.save(OUT_PATH, "PNG")

    cw, ch = 256 * 3, 384 * 3
    bg = Image.new("RGBA", (cw, ch), (200, 200, 200, 255))
    draw = ImageDraw.Draw(bg)
    sq = 12
    for yy in range(0, ch, sq):
        for xx in range(0, cw, sq):
            if ((xx // sq) + (yy // sq)) % 2 == 1:
                draw.rectangle([xx, yy, xx + sq - 1, yy + sq - 1], fill=(165, 170, 178, 255))
    up = im.resize((cw, ch), Image.Resampling.NEAREST)
    bg.alpha_composite(up)
    for r in range(4):
        gy = (r * 96 + 92) * 3
        draw.line([(0, gy), (cw, gy)], fill=(255, 60, 60, 160), width=1)
    TEST_PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    bg.convert("RGB").save(TEST_PREVIEW_PATH, "PNG")
    print(f"Saved {OUT_PATH} ({im.size}) and {TEST_PREVIEW_PATH}")


if __name__ == "__main__":
    build()
