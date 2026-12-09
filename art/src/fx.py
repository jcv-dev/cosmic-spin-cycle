#!/usr/bin/env python3
"""Feedback effects: sparkle, hit bursts, miss puff, explosion, clean bubbles.

FX are drawn without a sel-out outline on purpose: they sit on top of items and world
art, so a dark ring would read as a hole.  Every effect is hand-placed geometry on a
16 or 32 px grid, with hard edges and a 1 px margin so nothing clips the cell.
"""

from __future__ import annotations

import math

import pxlib
from pxlib import Canvas, Sheet

FAMILY = "fx"
SOURCE = "art/src/fx.py"


# --------------------------------------------------------------------------------------
# fx_clean_sparkle 8x8, 4 frames
# --------------------------------------------------------------------------------------


def sparkle(frame: int) -> Canvas:
    c = Canvas(8, 8)
    cx = cy = 3
    if frame == 0:
        c.set(cx, cy, "metal_4")
        return c
    arms = (1, 2, 3, 2)[frame]
    core = "metal_4" if frame < 3 else "metal_3"
    c.set(cx, cy, core)
    for step in range(1, arms + 1):
        for dx, dy in ((step, 0), (-step, 0), (0, step), (0, -step)):
            x, y = cx + dx, cy + dy
            if 1 <= x <= 6 and 1 <= y <= 6:
                c.set(x, y, "metal_3" if step == arms else core)
    if frame >= 2:
        for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            c.set(cx + dx, cy + dy, "metal_3")
    if frame == 3:
        c.set(cx - 2, cy - 1, "clean_green")
        c.set(cx + 2, cy + 1, "clean_green")
    return c


# --------------------------------------------------------------------------------------
# bursts
# --------------------------------------------------------------------------------------


def burst(size: int, frame: int, frames: int, color: str, fade: str,
          rays: int = 8) -> Canvas:
    c = Canvas(size, size)
    cx = cy = (size - 1) / 2
    progress = frame / max(1, frames - 1)
    radius = 1.6 + progress * (size / 2 - 3.4)
    if frame == 0:
        c.disc(cx, cy, 1.6, "metal_4")
        return c
    for y in range(1, size - 1):
        for x in range(1, size - 1):
            dist = math.hypot(x - cx, y - cy)
            if abs(dist - radius) <= 1.0:
                c.set(x, y, color if dist < radius else fade)
    if progress < 0.8:
        for index in range(rays):
            angle = index * (2 * math.pi / rays) + 0.2
            for step in range(2, int(radius) + 1):
                x = int(round(cx + math.cos(angle) * step))
                y = int(round(cy + math.sin(angle) * step))
                if 0 <= x < size and 0 <= y < size and step > radius - 2:
                    c.set(x, y, color if step > radius - 1 else fade)
    if frame >= frames - 2:
        c.disc(cx, cy, max(0.8, 2.2 - progress * 2), "metal_4")
    return c


# --------------------------------------------------------------------------------------
# miss puff 12x12, 3 frames
# --------------------------------------------------------------------------------------


def miss_puff(frame: int) -> Canvas:
    c = Canvas(12, 12)
    puffs = ((4.5, 8.0, 2.2), (7.0, 6.0, 2.6), (8.5, 9.0, 2.0), (6.0, 9.5, 1.6))
    spread = 0.8 + frame * 1.0
    for index, (px, py, pr) in enumerate(puffs):
        cx = min(10.0, max(1.5, px + (index % 2) * spread - spread / 2))
        cy = min(8.6, max(1.8, py - frame * 0.9))
        c.disc(cx, cy, max(0.8, min(1.8, pr - frame * 0.25)), "metal_1")
        c.set(int(cx), int(cy), "metal_2")
    if frame == 0:
        c.disc(6.0, 7.0, 2.4, "metal_2")
    if frame == 2:
        c.set(3, 3, "metal_0")
        c.set(8, 4, "metal_0")
    return c


# --------------------------------------------------------------------------------------
# explosion 32x32, 6 frames
# --------------------------------------------------------------------------------------


def explosion(frame: int) -> Canvas:
    c = Canvas(32, 32)
    cx = cy = 15.5
    radius = (3.0, 7.0, 11.0, 13.0, 12.0, 9.0)[frame]
    if frame == 0:
        c.disc(cx, cy, 3.0, "yel_4")
        c.disc(cx, cy, 2.0, "metal_4")
        return c
    # fireball rings: yellow core, orange body, then smoke
    if frame <= 3:
        c.disc(cx, cy, radius, "hazard_orange")
        c.disc(cx, cy, radius * 0.72, "yel_2")
        c.disc(cx, cy, radius * 0.40, "yel_3")
        if frame <= 2:
            c.disc(cx, cy, radius * 0.18, "yel_4")
        # debris chunks on the rim
        for index in range(10):
            angle = index * (2 * math.pi / 10) + frame * 0.3
            dist = radius + (1.5 if index % 2 else 0.5)
            x = int(round(cx + math.cos(angle) * dist))
            y = int(round(cy + math.sin(angle) * dist))
            if 0 <= x < 32 and 0 <= y < 32:
                c.set(x, y, "yel_2" if index % 3 else "hazard_orange")
    else:
        # smoke cloud, cooler and darker
        c.disc(cx, cy, radius, "metal_1")
        c.disc(cx - 2, cy - 1, radius * 0.7, "metal_2")
        c.disc(cx + 2, cy + 2, radius * 0.5, "metal_0")
        for index in range(8):
            angle = index * (2 * math.pi / 8)
            x = int(round(cx + math.cos(angle) * (radius + 1)))
            y = int(round(cy + math.sin(angle) * (radius + 1)))
            if 0 <= x < 32 and 0 <= y < 32:
                c.set(x, y, "space_haze")
    return c


# --------------------------------------------------------------------------------------
# meteor 32x44, 4 frames — the telegraph body of the METEOR hazard (D064)
# --------------------------------------------------------------------------------------

MET_W, MET_H = 32, 44

# Low-poly boulder.  Nine outline vertices around a centre point; each facet is filled
# with one flat ramp tone, so the rock reads as faceted stone instead of a sphere.
_MET_A = (8, 24)
_MET_B = (14, 20)
_MET_C = (21, 21)
_MET_D = (26, 27)
_MET_E = (25, 34)
_MET_F = (20, 40)
_MET_G = (14, 41)
_MET_H = (7, 38)
_MET_I = (3, 31)
_MET_O = (15, 30)
_MET_OUTLINE = [_MET_A, _MET_B, _MET_C, _MET_D, _MET_E, _MET_F, _MET_G, _MET_H, _MET_I]
_MET_FACETS = (
    ([_MET_A, _MET_B, _MET_O], "red_2"),
    ([_MET_B, _MET_C, _MET_O], "red_2"),
    ([_MET_C, _MET_D, _MET_O], "red_2"),
    ([_MET_D, _MET_E, _MET_O], "red_1"),
    ([_MET_E, _MET_F, _MET_O], "red_1"),
    ([_MET_F, _MET_G, _MET_O], "red_1"),
    ([_MET_G, _MET_H, _MET_O], "red_2"),
    ([_MET_H, _MET_I, _MET_O], "red_2"),
    ([_MET_I, _MET_A, _MET_O], "red_2"),
)

# Molten fissures: short polylines that follow the facets.  `_MET_CRACKS` is a static list
# so a rebuild is byte-identical.
_MET_CRACKS = (
    ((9, 26), (10, 27), (10, 28), (11, 29), (12, 30), (13, 31), (14, 32), (15, 33)),
    ((17, 24), (17, 25), (18, 26)),
    ((19, 33), (18, 34), (18, 35)),
    ((8, 34), (9, 35), (10, 36)),
)

# Three flame tongues: (base x, base y, tip y, half width at the base, lean).
_MET_TONGUES = (
    (11.5, 22, 11, 1.4, -1.2),
    (15.5, 22, 3, 2.0, -0.6),
    (19.0, 22, 8, 1.3, 1.4),
)


def _met_poly_mask(points, w: int, h: int) -> list[list[bool]]:
    """Even-odd scanline fill on pixel centres (no AA, no off-grid geometry)."""
    mask = [[False] * w for _ in range(h)]
    count = len(points)
    for y in range(h):
        crossings: list[float] = []
        for i in range(count):
            x0, y0 = points[i]
            x1, y1 = points[(i + 1) % count]
            if y0 == y1:
                continue
            if min(y0, y1) <= y + 0.5 < max(y0, y1):
                t = (y + 0.5 - y0) / (y1 - y0)
                crossings.append(x0 + t * (x1 - x0))
        crossings.sort()
        for i in range(0, len(crossings) - 1, 2):
            for x in range(int(math.ceil(crossings[i])), int(math.floor(crossings[i + 1])) + 1):
                if 0 <= x < w:
                    mask[y][x] = True
    return mask


def _met_rock(frame: int) -> Canvas:
    c = Canvas(MET_W, MET_H)
    body = _met_poly_mask(_MET_OUTLINE, MET_W, MET_H)
    for points, tone in _MET_FACETS:
        facet = _met_poly_mask(points, MET_W, MET_H)
        for y in range(MET_H):
            for x in range(MET_W):
                if facet[y][x] and body[y][x]:
                    c.set(x, y, tone)
    # 1 px lit rim on the top-left contour: the same language as every item sheet
    for y in range(MET_H):
        for x in range(MET_W):
            if not body[y][x]:
                continue
            up = y > 0 and body[y - 1][x]
            left = x > 0 and body[y][x - 1]
            if not up or not left:
                c.set(x, y, "red_3")
    # chip a notch out of the right flank: no rock is a perfect circle
    for x, y in ((24, 27), (25, 27), (24, 28)):
        body[y][x] = False
        c.clear_at(x, y)
    # crater with a lit far rim (the same read as item_rocky)
    for x, y in ((19, 25), (20, 25), (19, 26), (20, 26), (20, 27)):
        if body[y][x]:
            c.set(x, y, "red_1")
    for x, y in ((18, 25), (18, 26), (19, 24), (20, 24)):
        if body[y][x]:
            c.set(x, y, "red_3")
    # molten cracks; the hot pixel walks along the fissure each frame
    for crack in _MET_CRACKS:
        for x, y in crack:
            if body[y][x]:
                c.set(x, y, "hazard_orange")
        for index, (x, y) in enumerate(crack):
            if (index + frame) % 3 == 0 and body[y][x]:
                c.set(x, y, "yel_2")
    # the top edge, where the plume leaves the rock, glows white-hot
    for y in range(MET_H):
        for x in range(MET_W):
            if not body[y][x]:
                continue
            if y > 0 and not body[y - 1][x] and y < 26 and 9 <= x <= 22:
                c.set(x, y, "yel_3")
                if 12 <= x <= 19 and y + 1 < MET_H and body[y + 1][x]:
                    c.set(x, y + 1, "yel_2")
    # the leading (bottom / bottom-right) edge is melting
    for y in range(MET_H):
        for x in range(MET_W):
            if not body[y][x]:
                continue
            down = y < MET_H - 1 and body[y + 1][x]
            right = x < MET_W - 1 and body[y][x + 1]
            if (not down or not right) and y > 33:
                c.set(x, y, "hazard_orange")
    for x, y in ((14, 41), (15, 41), (16, 41), (13, 40), (17, 40)):
        if body[y][x]:
            c.set(x, y, "yel_2")
    pxlib.outline(c, color="red_0")
    return c


def _met_plume(c: Canvas, frame: int) -> None:
    phase = frame * (math.pi / 2)
    for index, (base_x, base_y, tip_y, half, lean) in enumerate(_MET_TONGUES):
        length = base_y - tip_y
        for y in range(tip_y, base_y + 1):
            t = (y - tip_y) / float(length)  # 0 at the tip, 1 at the rock
            width = 0.5 + half * t**1.2
            cx = (
                base_x
                + lean * (1.0 - t)
                + math.sin(y * 0.7 + phase + index * 2.3) * (1.0 - t)
            )
            if t < 0.25 and int(y + frame) % 2 == 0:
                width *= 0.5
            for x in range(int(cx - width) - 1, int(cx + width) + 2):
                if (x - cx) ** 2 <= (width + 0.15) ** 2:
                    c.set(x, y, "hazard_orange")
            if t > 0.5:
                hot = width * 0.5
                for x in range(int(cx - hot) - 1, int(cx + hot) + 2):
                    if (x - cx) ** 2 <= (hot + 0.15) ** 2:
                        c.set(x, y, "yel_2")
    # sparks: a line of debris trailing behind the head, respawned per frame
    sparks = (
        (11, 12 + frame % 2),
        (21, 14 + (frame + 1) % 2),
        (6, 27 - frame % 2),
        (25, 23 + frame % 2),
        (17, 1 + (frame + 1) % 2),
        (20, 7 + frame % 2),
        (8, 7 + (frame + 2) % 2),
        (23, 3 + frame % 2),
    )
    for x, y in sparks:
        c.set(x, y, "yel_2" if (x + frame) % 2 else "hazard_orange")


def meteor(frame: int) -> Canvas:
    """One frame of the falling meteor: faceted molten boulder + flame plume."""
    c = _met_rock(frame)
    _met_plume(c, frame)
    return c


# --------------------------------------------------------------------------------------
# bubbles 8x8, 3 frames
# --------------------------------------------------------------------------------------


def bubbles(frame: int) -> Canvas:
    c = Canvas(8, 8)
    spots = ((2, 5, 1.2), (5, 3, 0.9), (4, 6, 0.8))
    for index, (bx, by, br) in enumerate(spots):
        bob = 1 if (index + frame) % 2 else 0
        x, y = bx, by - bob
        c.disc(x, y, br, "metal_3")
        c.set(x, y, "metal_4")
        if br > 1:
            c.set(x + 1, y - 1, "funk_cyan")
    return c


# --------------------------------------------------------------------------------------
# build
# --------------------------------------------------------------------------------------


def build(registry: pxlib.Registry) -> None:
    registry.add(
        Sheet("fx_clean_sparkle", (8, 8), (4, 4), SOURCE,
              note="clean sparkle on delivered items").add(
            "play", [sparkle(i) for i in range(4)], 8, loop=False)
    )

    registry.add(
        Sheet("fx_burst_perfect", (16, 16), (8, 8), SOURCE, note="PERFECT burst").add(
            "play", [burst(16, i, 4, "funk_magenta", "funk_plum") for i in range(4)],
            14, loop=False)
    )

    registry.add(
        Sheet("fx_burst_good", (12, 12), (6, 6), SOURCE, note="GOOD burst").add(
            "play", [burst(12, i, 3, "funk_cyan", "funk_teal", rays=6) for i in range(3)],
            14, loop=False)
    )

    registry.add(
        Sheet("fx_miss_puff", (12, 12), (6, 6), SOURCE, note="MISS puff").add(
            "play", [miss_puff(i) for i in range(3)], 10, loop=False)
    )

    registry.add(
        Sheet("fx_explosion", (32, 32), (16, 16), SOURCE,
              note="washer singularity explosion").add(
            "play", [explosion(i) for i in range(6)], 12, loop=False)
    )

    registry.add(
        Sheet("fx_bubbles", (8, 8), (4, 4), SOURCE, note="bubbles on clean items").add(
            "play", [bubbles(i) for i in range(3)], 8)
    )

    registry.add(
        Sheet("fx_meteor", (MET_W, MET_H), (15, 30), SOURCE,
              note="meteor hazard: faceted molten boulder + plume").add(
            "fall", [meteor(i) for i in range(4)], 12)
    )
