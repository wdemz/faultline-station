"""Compose the walk-through backgrounds connecting the chapter rooms."""

from random import Random

import numpy as np

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageOps

from build_descent_art import ASSETS, FLOOR, METAL, MID, WARM, Art
from repaint_descent_ground import mute_stone_reflection, ramp


OUTPUT = ASSETS / "passages"
SOURCE = ASSETS / "source"
TOWN = {
    name: Image.open(SOURCE / f"town-{name}.png").convert("RGBA")
    for name in ("skyline", "house", "lamp", "crates", "sign", "grille")
}
WIDTH = 448
INSET = 48
EDGE_BLEND = 72


def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def facade(art, material, shade, x, y, width, height):
    brick_size = (44, 19) if material == "marble" else (30, 13)
    art.masonry(x, y, width, height, shade, *brick_size)
    art.grain((x, y, width, height), width * height // 145, [shade - 1, shade, shade + 1])


def arcade(art, x, top, width, foot, frame, shade, inner, material):
    # Paint metal or skylight inside the opening, then trim it to the shape of the vault.
    art.arch(x, top, width, foot, shade, frame)
    lining = Art(art.realm, x, (art.w, art.h))
    opening = art.arch_points(x + frame, top + frame, width - frame * 2, foot)
    inset = width - 2 * frame
    lining.gradient(x + frame, top, inset, foot - top + 1,
                    [inner, inner + 1, inner + 2, inner + 1, inner])
    if material == "window":
        light = 22 if art.realm == "heaven" else 7
        lining.gradient(x + frame, top, inset, foot - top + 1, [inner, inner + 2, light, inner + 3, inner])
        for bar in (width // 3, width // 2, width * 2 // 3):
            lining.box(x + bar, top, 3, foot - top, inner)
            lining.box(x + bar + 3, top, 1, foot - top, inner + 2)
        for bar_y in range(top + 39, foot - 12, 24):
            lining.box(x + frame, bar_y, inset, 2, inner)
    elif material == "grille":
        lining.material(TOWN["grille"], x + frame, top + frame,
                        inner, shade, (inset, foot - top - frame))
        for bar_x in range(x + frame + 6, x + width - frame - 2, 11):
            lining.box(bar_x, top + frame, 3, foot - top - frame, 1)
            lining.box(bar_x + 2, top + frame, 1, foot - top - frame, inner + 3)
        for bar_y in range(top + 55, foot - 12, 26):
            lining.box(x + frame, bar_y, inset, 2, inner + 2)
    else:
        facade(lining, "marble" if art.realm == "heaven" else "brick",
               inner + 1, x + frame, top, inset, foot - top + 1)
        center = x + width // 2
        # A well behind the first vault gives the opening depth in the side view.
        for offset, ceiling in ((inset // 5, 39), (inset // 3, 61)):
            lining.arch(x + frame + offset, top + ceiling, inset - 2 * offset,
                        foot - 10, inner + 2, 4)
        lining.glow(center, foot - 19, WARM[art.realm], width // 3, 0.22)
        lining.poly([(center - 11, foot - 12), (center + 11, foot - 12),
                     (x + width - frame, foot), (x + frame, foot)], inner + 2)
        lining.box(center - 15, foot - 8, 30, 1, inner)
    mask = Image.new("L", art.image.size)
    ImageDraw.Draw(mask).polygon(opening, fill=255)
    lining.image.putalpha(ImageChops.multiply(lining.image.getchannel("A"), mask))
    art.image.alpha_composite(lining.image)
    inner_edge = art.arch_points(x + frame - 2, top + frame - 4, inset + 4, foot)
    art.line(inner_edge, shade - 2, 2)
    outer_edge = art.arch_points(x + 3, top + 4, width - 6, foot - 2)
    art.line(outer_edge, shade + 1)
    art.line(outer_edge[6:15], shade + 2)
    for index in range(3, len(inner_edge) - 2, 3):
        art.line((outer_edge[index], inner_edge[index]), shade - 2)
    for y in range(top + width // 2, foot - 4, 17):
        art.line(((x + 3, y), (x + frame - 1, y + 2)), shade - 2)
        art.line(((x + width - frame + 1, y + 2), (x + width - 4, y)), shade - 2)


def pavement(art, top, shade, vanishing_x, joint=None):
    joint = shade - 2 if joint is None else joint
    depth = art.h - top
    art.gradient(0, top, art.w, depth, [shade - 1, shade, shade + 1, shade, shade - 1])
    for y in (top, top + 6, top + 15, top + 28, top + 47, top + 73, top + 107):
        art.box(0, y, art.w, 1, joint)
    for x in range(-art.w, art.w * 2, 68):
        back_x = vanishing_x + (x - vanishing_x) // 5
        art.line(((back_x, top), (x, art.h)), joint)
        art.line(((back_x + 1, top), (x + 2, art.h)), shade + 1)
    art.grain((0, top + 2, art.w, depth - 2), art.w, [shade, shade + 2], (2, 10))


def room_view(key):
    details = {"06": "theatre_floor.png", "08": "clinic_floor.png"}
    filename = ASSETS / "details" / details[key] if key in details else ASSETS / "parallax" / key / "far.png"
    with Image.open(filename) as back:
        return back.crop((192, 80, 832, 440)).convert("RGBA")


def repaint_rain_alley(street):
    """Lay out the alley paving in the same courses as the porch at the join."""
    back_edge = ((0, 288), (67, 277), (113, 255), (190, 245),
                 (280, 240), (380, 240), (487, 248), (540, 263),
                 (582, 269), (640, 269))
    courses = (242, 248, 255, 266, 280, 296, 316, 341, 372)
    rng = Random(532)
    flecks = Image.new("L", (240, 64))
    flecks.putdata([rng.randrange(256) for _ in range(flecks.width * flecks.height)])
    flecks = flecks.resize((640, 120), Image.Resampling.NEAREST)
    mottling = Image.new("L", (112, 23))
    mottling.putdata([rng.randrange(256) for _ in range(mottling.width * mottling.height)])
    mottling = mottling.resize((640, 120), Image.Resampling.BICUBIC)
    for x in range(640):
        left, right = next((a, b) for a, b in zip(back_edge, back_edge[1:])
                           if a[0] <= x < b[0])
        ground = round(left[1] + (right[1] - left[1]) * (x - left[0]) / (right[0] - left[0]))
        for y in range(ground, 360):
            if 615 <= x and 269 <= y <= 278:
                continue  # Keep the drain at the foot of the downpipe.
            r, g, b, alpha = street.getpixel((x + 192, y + 80))
            # Retain the existing mortar at the porch edge and remove warm reflected light.
            warm = max(0, r - b)
            original = (r - 0.73 * warm, g - 0.30 * warm, b)
            row = sum(y >= start for start in courses[1:])
            course = courses[row]
            pitch = 22 + (y - 240) * 0.40
            across = (x - 754) / pitch + (0.16 if row % 2 else 0.0)
            tile = int(across // 1)
            seam = (across - tile) * pitch
            grain_y = y - 240
            speckle = (flecks.getpixel((x, grain_y)) - 128) / 44
            mineral = (mottling.getpixel((x, grain_y)) - 128) / 15
            shade = (tile * 29 + row * 13) % 13 - 6
            depth = smoothstep((y - 240) / 104)
            light = 3 + 8 * (1 - depth) + 8 * smoothstep(1 - abs(x - 310) / 330)
            value = light + shade + speckle + mineral
            if y - course < (2 if row >= 5 else 1) or seam < 1.6:
                value -= 15
            elif y - course == (2 if row >= 5 else 1) or seam < 2.7:
                value += 7
            paving = (26 + value, 41 + value, 44 + value)
            blend = smoothstep((y - ground) / 12) * (1 - smoothstep((x - 548) / 89))
            pixel = mix_color(original, paving, blend)
            street.putpixel((x + 192, y + 80), tuple(max(0, round(c)) for c in pixel) + (alpha,))


def dry_theatre_porch(porch):
    """Leave the exposed cobbles damp and mute the pavers beneath the roof."""
    top = 258
    pixels = porch.crop((0, top, porch.width, porch.height))
    original = np.asarray(pixels.convert("RGB"), dtype=float)
    matte = mute_stone_reflection(pixels, glow_radius=19, knee=45, strength=0.66)
    # The 400 px edge and 72 px overlap are local to THEATRE_EXTERIOR_X.
    between = ramp((np.arange(pixels.width) - 400) / 72)[None, :]
    depth = ramp(np.arange(pixels.height) / 21)[:, None]
    feather = (between * depth)[:, :, None]
    paint = original * (1 - feather) + matte * feather
    restored = Image.fromarray(np.uint8(np.rint(np.clip(paint, 0, 255)))).convert("RGBA")
    restored.putalpha(pixels.getchannel("A"))
    porch.paste(restored, (0, top))


def theatre_approach():
    """Repair the rain gutter and paving in world pixels, then cut at the room edge."""
    street = Image.open(ASSETS / "parallax/05/far.png").convert("RGBA")
    porch = Image.open(OUTPUT / "05_06_theatre_exterior.png").convert("RGBA")
    # The original porch has a translucent 120 px bleed. Use its unpremultiplied
    # stone colours here so the street wall can end on a single timber return.
    porch.putalpha(255)
    joined = Image.new("RGBA", (1272, 360))
    joined.paste(street, (-192, -80))
    joined.paste(porch.crop((88, 0, 720, 360)), (640, 0))
    pen = ImageDraw.Draw(joined)
    # Carry the downpipe around the corner, with straps fixed to the jamb.
    for x, color in enumerate(("#070f12", "#14292a", "#285054", "#37717a",
                               "#193439", "#11282b", "#0b191c", "#060e11")):
        pen.line((632+x, 0, 632+x, 266), color)
    for y in (39, 116, 201, 252):
        pen.rectangle((629, y, 642, y+5), "#0a1013")
        pen.rectangle((630, y+1, 641, y+3), "#59452d")
        pen.line((631, y+1, 635, y+1), "#be8942")
        pen.point((640, y+2), "#b88349")

    # Use the same courses under the stalls and the arch. Break the boundary
    # along the puddles and carry the reflections of both windows across it.
    for y in range(266, 360):
        ripple = (y * 17 % 11) - 5
        for x in range(394, 760):
            wet = street.getpixel((min(x, 639) + 192, y + 80))
            # Continue the receding joints to the left without reversing their slope.
            u = x - 552
            if u < 0:
                u += 158 + (y - 266) // 3
            tile = porch.getpixel((u, y))
            join = smoothstep((x - 394 + ripple) / 164) * smoothstep((y - 266) / 18)
            if x >= 640:
                join = 1
            gleam = max(0, wet[0] - wet[2]) * smoothstep((x - 449) / 92) * (1 - smoothstep((x - 590) / 50))
            # Reflections break in the recessed mortar.
            gleam *= smoothstep((tile[1] - 14) / 30) * 0.86
            cold = 1 - smoothstep((x - 485) / 243)
            stone = (tile[0] * (1 - 0.28*cold) + gleam,
                     tile[1] + 6*cold + gleam*0.54, tile[2] + 14*cold + gleam*0.09)
            rgb = mix_color(wet, stone, join)
            pen.point((x, y), tuple(min(255, round(c)) for c in rgb))
    for x, y, size in [(474, 313, 7), (514, 292, 4), (582, 326, 10), (606, 300, 5)]:
        pen.arc((x-size, y-2, x+size, y+2), 14, 150, "#bd8847")
        pen.line((x-2, y, x+2, y), "#edb352")
    # Inset cast iron drain at the pipe foot, foreshortened towards the wall.
    pen.polygon([(619, 269), (653, 269), (657, 278), (615, 278)], "#080f10")
    pen.line([(615, 278), (657, 278), (653, 269)], "#52605a")
    for i in range(-4, 5):
        x = 636 + i*4
        pen.line((x, 270, x+i//2, 276), "#263333", 2)
        pen.point((x, 270), "#ae803e")
    pen.line((623, 273, 646, 273), "#364845")
    street.paste(joined.crop((0, 0, 640, 360)), (192, 80))
    porch.paste(joined.crop((552, 0, 1272, 360)))
    repaint_rain_alley(street)
    street.save(OUTPUT / "05_street_repaint.png", optimize=True)
    dry_theatre_porch(porch)
    porch.save(OUTPUT / "05_06_porch_repaint.png", optimize=True)


def finish(art, filename, views, grades):
    # Carry the painted passage into each room. The neighboring backplates
    # extend in the other direction, giving the architecture room to overlap.
    width = art.w + INSET * 2
    painting = Image.new("RGBA", (width, art.h))
    painting.paste(art.image, (INSET, 0))
    painting.paste(ImageOps.mirror(art.image.crop((0, 0, INSET, art.h))), (0, 0))
    painting.paste(ImageOps.mirror(art.image.crop((art.w - INSET, 0, art.w, art.h))), (art.w + INSET, 0))
    left, right = views
    edges = [
        strip.resize((1, art.h), Image.Resampling.BOX).filter(ImageFilter.GaussianBlur(6))
        for strip in (left.crop((510, 0, 640, art.h)), right.crop((0, 0, 130, art.h)))
    ]
    left_light, right_light = [list(edge.getdata()) for edge in edges]
    for x in range(width):
        across = smoothstep(x / (width - 1))
        grade = grades[0] * (1 - across) + grades[1] * across
        edge = 1 - smoothstep((min(x, width - 1 - x) - INSET) / 155)
        ambient = 0.13 + 0.55 * edge
        opacity = smoothstep(min(x, width - 1 - x) / (EDGE_BLEND + INSET - 1))
        for y, (left_color, right_color) in enumerate(zip(left_light, right_light)):
            r, g, b, a = painting.getpixel((x, y))
            sky = mix_color(left_color, right_color, across)
            color = mix_color((r + grade, g, b - grade), sky, ambient)
            painting.putpixel((x, y), tuple(max(0, min(255, round(channel))) for channel in color)
                              + (round(a * opacity),))
    painting.save(OUTPUT / f"{filename}.png", optimize=True)


def mix_color(left, right, weight):
    return tuple(a * (1 - weight) + b * weight for a, b in zip(left[:3], right[:3]))


def worn_stone(art, wall, columns):
    for x, y, scale in columns:
        joints = [(x, y), (x + 3 * scale, y + 5 * scale), (x + 2 * scale, y + 8 * scale),
                  (x + 6 * scale, y + 11 * scale), (x + 4 * scale, y + 16 * scale)]
        art.line([(px + 1, py) for px, py in joints], wall + 3)
        art.line(joints, wall - 3)
        art.line([joints[2], (x - 2 * scale, y + 9 * scale), (x - 4 * scale, y + 13 * scale)], wall - 2)
    for x in (97, 144, 315, 340):
        art.grain((x - 11, 225, 26, 24), 38, [wall - 2, wall - 1, wall, wall + 1], (1, 4))


def lantern_string(art, count, y, lanterns):
    knots = [(74 + i * 300 // (count - 1), y + i * (count - 1 - i)) for i in range(count)]
    art.line(knots, 12)
    for i, (x, top) in enumerate(knots[1:-1]):
        if lanterns and i % 2 == 0:
            art.lamp(x, top + 11, chain=11)
            continue
        shadow, cloth, trim = [(12, 16, 19), (2, 6, 8), (13, 17, 20)][i % 3]
        tip = x + 3 + (i % 3) * 2
        art.poly([(x - 5, top), (x + 6, top), (tip + 2, top + 16),
                  (tip - 3, top + 13), (tip - 6, top + 17)], shadow)
        art.poly([(x - 3, top + 2), (x + 5, top + 2), (tip, top + 13),
                  (tip - 5, top + 14)], cloth)
        art.line([(x - 3, top + 2), (tip - 5, top + 14)], trim)


def crooked_iron(art, variant):
    ends = [(144, 29, 191, 106), (293, 17, 273, 139), (338, 47, 310, 85)]
    for i, (x, y, end_x, end_y) in enumerate(ends):
        previous = (x, y)
        for step in range(1, 11):
            fraction = step / 10
            at = (round(x + (end_x - x) * fraction),
                  round(y + (end_y - y) * fraction ** 1.55))
            art.line([previous, at], 0, 2)
            art.ellipse((at[0] - 2, at[1] - 2, at[0] + 2, at[1] + 3), None, 5)
            previous = at
        art.ellipse((end_x - 6, end_y - 2, end_x + 6, end_y + 9), None, 8)
        if i != 1 or variant == "vault":
            continue
        art.poly([(end_x - 11, end_y + 7), (end_x + 10, end_y + 7),
                  (end_x + 5, end_y + 14), (end_x - 6, end_y + 14)], 1)
        art.box(end_x - 8, end_y + 7, 16, 1, 16)
        art.glow(end_x, end_y + 8, 18 if variant == "arena" else 22, 41, 0.28)


def passage(pair, realm, variant, grade_left, grade_right, seed):
    art = Art(realm, seed, (WIDTH, 360), MID[realm])
    middle = WIDTH // 2
    views = [room_view(key) for key in pair.split("_")]
    if realm == "heaven":
        wall = 6 if variant == "vestry" else 8
        facade(art, "marble", wall, 0, 0, WIDTH, FLOOR)
        pavement(art, 256, wall, middle)
        art.box(0, 249, WIDTH, 3, wall + 2)
        art.box(0, 253, WIDTH, 4, wall - 2)
        if variant == "vestry":
            arcade(art, 136, 15, 176, 246, 18, 9, 2, "hall")
            art.column(130, 28, 254, 16, dark=2)
            art.column(304, 28, 254, 16, dark=2)
        else:
            windows = [(148, 30, 48), (201, 14, 48), (254, 30, 48)] if variant == "cloister" else [
                (150, 42, 146)]
            for x, top, span in windows:
                arcade(art, x, top, span, 230, 9, 12, 5, "window")
            art.box(143, 230, 164, 4, 10)
            art.ray(226, 102, (middle + (61 if variant == "gallery" else -61), FLOOR),
                    WARM[realm], 36, 0.23)
        for x in (96, 327):
            art.column(x, 19, 261, 24, dark=2)
            art.lamp(x + 33, 149, chain=60, cool=variant == "vestry" and x > middle)
            art.ray(x + 33, 213, (x + 22, 334), WARM[realm], 31, 0.10)
        worn_stone(art, wall, [(103, 65, 2), (127, 197, 1), (310, 177, 2), (339, 122, 1)])
        art.box(0, 0, WIDTH, 9, wall - 3)
        art.box(0, 9, WIDTH, 3, wall + 3)
    elif variant == "street":
        art.gradient(0, 0, WIDTH, FLOOR, [2, 4, 5, 7, 4])
        art.material(TOWN["skyline"], 0, 4, 2, 8, (WIDTH, 248))
        art.material(TOWN["house"], 246, 22, 12, 19, (229, 227))
        pavement(art, 245, 5, middle - 36)
        facade(art, "brick", 13, 0, 22, 149, 245)
        arcade(art, 71, 79, 62, 196, 9, 13, 3, "window")
        art.box(65, 196, 74, 5, 12)
        art.material(TOWN["lamp"], 166, 121, 3, 20, (32, 151))
        art.material(TOWN["sign"], 290, 145, 12, 20)
        art.glow(184, 138, 20, 51, 0.34)
        art.glow(344, 209, 20, 64, 0.34)
        art.grain((42, 247, 350, 40), 110, [5, 6, 18], (4, 16))
        lantern_string(art, 9, 69, True)
    elif realm == "mortal":
        fracture = variant == "fracture"
        wall = 5 if fracture else 13
        facade(art, "brick", wall, 0, 0, WIDTH, FLOOR)
        pavement(art, 252, wall, middle, joint=2)
        if fracture:
            for x in (152, 201, 250):
                arcade(art, x, 62, 48, 250, 7, 8, 2, "grille")
            art.box(0, 88, WIDTH, 15, 2)
            art.box(0, 89, WIDTH, 2, 10)
            art.box(0, 92, WIDTH, 4, 7)
            for x in (47, 166, 272, 395):
                art.box(x, 85, 6, 21, 8)
                art.box(x, 86, 1, 17, 10)
        else:
            arcade(art, 154, 19, 140, 254, 16, 15, 12, "grille")
            art.material(TOWN["crates"], 199, 204, 12, 19, (76, 60))
            art.prop("beam", 146, 10, (16, 255), (2, 15))
            art.prop("beam", 285, 10, (16, 255), (2, 15))
            lantern_string(art, 7, 46, False)
        for x in (101, 347):
            if not fracture:
                art.prop("beam", x - 18, 11, (14, 242), (2, 15))
            art.lamp(x, 153, chain=61 if fracture else 87, cool=fracture and x > middle)
            art.glow(x, 191, 23 if fracture and x > middle else 20, 73, 0.22)
    else:
        wall = 5 if variant == "vault" else 4
        facade(art, "brick", wall, 0, 0, WIDTH, FLOOR)
        openings = {
            "arena": [(141, 20, 55), (195, 39, 58), (252, 20, 55)],
            "rampart": [(148, 17, 152)],
            "vault": [(145, 50, 69), (231, 50, 69)],
        }
        for x, y, span in openings[variant]:
            arcade(art, x, y, span, 248, 10, 7, 2, "grille" if variant != "vault" else "hall")
        pavement(art, 253, wall, middle)
        for x in (106, 342):
            art.column(x - 11, 13, 255, 22)
            art.lamp(x + 17, 146, chain=93, cool=variant == "vault" and x > middle)
            art.glow(x + 17, 213, 15 if x > middle else 18, 84, 0.28)
        for x, length in ((164, 104), (221, 166), (255, 83)):
            art.prop("chain", x, 0, (7, length), METAL[realm])
        art.glow(middle, 105, 17 if variant == "rampart" else 18, 128, 0.3)
        crooked_iron(art, variant)
    finish(art, pair, views, (grade_left, grade_right))


def loop_gallery():
    """Paint the cellar's storage passage as it opens into the gambling hall."""
    blend = EDGE_BLEND
    width, rise = 832 + 2 * blend, 360
    art = Art("abyss", 67, (width, rise), 3)
    with Image.open(ASSETS / "details" / "shaft_lower.png") as shaft:
        wall = shaft.convert("RGBA").crop((38, 190, 38 + width, 444))
    art.image.paste(wall)
    art.box(0, 246, width, 8, 3)
    art.box(0, 246, width, 2, 5)
    with Image.open(ASSETS / "ground" / "11.png") as stone:
        floor = stone.convert("RGB").crop((24, 30, 24 + width, 136))
    floor = ImageEnhance.Color(floor).enhance(0.55)
    floor = ImageEnhance.Brightness(floor).enhance(0.76)
    art.image.paste(floor, (0, 254))

    # Cut the stone surround from the cellar arcade. Keep the original chips
    # and mortar lines at the same scale as the adjoining rooms.
    with Image.open(OUTPUT / "11_12_cellar_repaint.png") as source:
        niche = source.crop((94, 10, 284, 259)).convert("RGBA")
    outline = Image.new("L", niche.size)
    ImageDraw.Draw(outline).polygon([
        (0, 248), (0, 119), (8, 89), (25, 60), (52, 31), (73, 13),
        (96, 0), (117, 12), (144, 35), (166, 63), (182, 95), (188, 122), (189, 248),
    ], fill=255)
    niche.putalpha(outline)
    art.image.alpha_composite(niche, (132 + blend, 3))
    far_niche = ImageOps.mirror(niche).resize((143, 218), Image.Resampling.NEAREST)
    art.image.alpha_composite(far_niche, (564 + blend, 34))
    arcade(art, 347 + blend, 13, 166, 251, 15, 7, 2, "grille")
    for x in (112 + blend, 323 + blend, 524 + blend, 713 + blend):
        art.column(x, 3, 256, 16, dark=1)
        art.box(x - 3, 246, 22, 6, 4)
        art.box(x - 3, 246, 22, 1, 6)
    art.box(0, 0, width, 8, 2)
    art.box(0, 8, width, 3, 5)
    art.box(0, 11, width, 3, 3)

    for x, size in ((189 + blend, (73, 68)), (603 + blend, (58, 54))):
        y = 254 - size[1]
        art.ellipse((x - 10, 248, x + size[0] + 9, 261), 2)
        crates = TOWN["crates"].resize(size, Image.Resampling.NEAREST)
        crates = ImageEnhance.Brightness(crates).enhance(0.74)
        art.image.alpha_composite(crates, (x, y))
    for x, y, cool in ((104 + blend, 144, True), (430 + blend, 151, False), (741 + blend, 141, False)):
        warm = 22 if cool else 19
        art.ray(x, y + 9, (x + 8, 291), warm, 45, 0.10)
        art.glow(x + 8, 290, warm, 79, 0.25)
        art.lamp(x, y, chain=y - 12, cool=cool)
    worn_stone(art, 5, [(144 + blend, 67, 2), (325 + blend, 167, 1),
                        (671 + blend, 44, 2), (729 + blend, 223, 1)])

    # The feather lies over the adjacent rooms and is opaque at their actual edges.
    alpha = Image.new("L", (width, 1))
    alpha.putdata([round(255 * smoothstep(min(x, width - 1 - x) / blend)) for x in range(width)])
    art.image.putalpha(alpha.resize(art.image.size, Image.Resampling.NEAREST))
    art.image.save(OUTPUT / "12_09_loop_gallery.png", optimize=True)


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    for index, spec in enumerate((
        ("01_02", "heaven", "cloister", -21, 19),
        ("02_03", "heaven", "vestry", 20, -26),
        ("03_04", "heaven", "gallery", -23, 8),
        ("05_06", "mortal", "street", -18, 22),
        ("06_07", "mortal", "service", 21, 15),
        ("07_08", "mortal", "fracture", 15, -22),
        ("09_10", "abyss", "arena", 9, 19),
        ("10_11", "abyss", "rampart", 18, 4),
        ("11_12", "abyss", "vault", 6, 14),
    )):
        passage(*spec, seed=index + 31)
    loop_gallery()
    theatre_approach()
