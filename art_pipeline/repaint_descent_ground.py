"""Paint the playable ground strips from room lighting and hand-set material profiles."""

import json
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageColor, ImageDraw, ImageFilter


ASSETS = Path(__file__).resolve().parents[1] / "assets/descent"
OUTPUT = ASSETS / "ground"
WALK_Y = 288
STRIP_TOP = 224
BOTTOM = 360

# Wider light pools keep the room's color without mirroring window frames or lamps.
DRY_FLOORS = {
    "01": (24, 0.39), "02": (27, 0.38), "07": (27, 0.34),
    "08": (23, 0.43), "09": (22, 0.42), "11": (24, 0.44),
    "12": (24, 0.42), "B2": (25, 0.42), "E1": (28, 0.38), "E2": (23, 0.43),
}

# Material, base color, vanishing point, rear edge of the new surface.
ROOMS = {
    "01": ("marble", "#658691", 0.50, 252),
    "02": ("marble", "#7a7468", 0.50, ((0, 308), (0.09, 282), (0.20, 249), (0.80, 249), (0.91, 282), (1, 308))),
    "03": ("marble", "#75867c", 0.50, 268),
    "04": ("tile", "#909697", 0.47, ((0, 253), (0.20, 252), (0.46, 240), (0.75, 238), (1, 244))),
    "05": ("cobbles", "#304c51", 0.49, 244),
    "06": ("wood", "#523321", 0.52, 276),
    "07": ("wood", "#604333", 0.60, 274),
    "08": ("tile", "#355550", 0.43, 273),
    "09": ("slate", "#54443e", 0.51, 247),
    "10": ("sand", "#986343", 0.50, 283),
    "11": ("slate", "#553646", 0.52, 245),
    "12": ("tile", "#644952", 0.50, ((0, 326), (0.12, 320), (0.23, 310), (0.34, 265),
                                       (0.66, 265), (0.77, 310), (0.88, 320), (1, 326))),
    "B1": ("bridge", "#c9bf9b", 0.50, 284),
    "B2": ("slate", "#383039", 0.50, 251),
    "E1": ("slate", "#4f7770", 0.50, 249),
    "E2": ("wood", "#4e3029", 0.49, 252),
    "01_02": ("marble", "#637682", 0.50, 258),
    "02_03": ("marble", "#66717b", 0.50, 258),
    "03_04": ("marble", "#6b7880", 0.50, 258),
    "05_06": ("cobbles", "#485450", 0.45, 252),
    "06_07": ("wood", "#583b2a", 0.50, 255),
    "07_08": ("tile", "#29454c", 0.50, 255),
    "09_10": ("slate", "#51343a", 0.50, 255),
    "10_11": ("slate", "#552e3d", 0.50, 255),
    "11_12": ("slate", "#483244", 0.50, 255),
}


def ramp(value):
    value = np.clip(value, 0, 1)
    return value * value * (3 - 2 * value)


def source_strip(key):
    if "_" in key:
        with Image.open(ASSETS / "passages" / f"{key}.png") as source:
            return source.convert("RGBA").crop((0, STRIP_TOP, source.width, BOTTOM)), 0, source.width
    detail = {"06": "theatre_floor.png", "08": "clinic_floor.png"}.get(key)
    filename = ASSETS / "details" / detail if detail else ASSETS / "parallax" / key / "far.png"
    with Image.open(filename) as source:
        width = 840 if key[0] in "BE" else 640
        offset = 80 - (30 if key == "B1" else 0)
        return source.convert("RGBA").crop((0, offset + STRIP_TOP, source.width, offset + BOTTOM)), 192, width


def age_marble_tile(draw, bounds, top, bottom, rng):
    back_left, back_right, front_left, front_right = bounds

    def point(across, depth):
        back = back_left + (back_right - back_left) * across
        front = front_left + (front_right - front_left) * across
        return round(back + (front - back) * depth), round(top + (bottom - top) * depth)

    tone = rng.randrange(118, 136)
    draw.polygon([point(0.02, 0.06), point(0.98, 0.06), point(0.98, 0.94), point(0.02, 0.94)], fill=tone)
    for _ in range(rng.randrange(4, 9)):
        x, y = point(rng.uniform(0.12, 0.84), rng.uniform(0.16, 0.86))
        shade = tone + rng.choice((-20, -13, 10, 15))
        draw.line((x, y, x + rng.randrange(2, 8), y), fill=shade)

    if rng.random() < 0.44:
        entry = rng.choice((0.02, 0.98))
        inward = 1 if entry < 0.5 else -1
        depth = rng.uniform(0.18, 0.44)
        lip = point(entry, depth)
        elbow = point(entry + inward * 0.11, depth + 0.13)
        bend = point(entry + inward * 0.24, depth + 0.18)
        tip = point(entry + inward * 0.34, depth + 0.39)
        draw.line([(x, y + 1) for x, y in (elbow, bend, tip)], fill=tone + 16)
        draw.line((lip, elbow, bend, tip), fill=tone - 32)
        draw.line((bend, point(entry + inward * 0.34, depth + 0.11)), fill=tone - 19)

    if rng.random() < 0.34:
        edge = rng.uniform(0.15, 0.72)
        chipped = [point(edge, 0.96), point(edge + 0.05, 0.82),
                   point(edge + 0.12, 0.87), point(edge + 0.17, 0.96)]
        draw.polygon(chipped, fill=tone - 19)
        draw.line(chipped[:3], fill=tone + 14)


def masonry(draw, width, center, kind, rng, wear=None):
    # Project staggered courses from the rear of the room toward the camera.
    joints = (0, 8, 18, 30, 45, 64, 87, 115, 149)
    span = {"marble": 78, "tile": 52, "cobbles": 32, "slate": 61, "obsidian": 110}[kind]
    contrast = {"marble": 19, "tile": 24, "cobbles": 34, "slate": 25, "obsidian": 18}[kind]
    wear_rng = Random(516)
    for course, (y, end) in enumerate(zip(joints, joints[1:])):
        span_back = span * (0.43 + y * 0.0064)
        span_front = span * (0.43 + end * 0.0064)
        for index in range(-int(width / span_back) - 2, int(width / span_back) + 2):
            step = index + (course % 2) * 0.52
            a, b = (round(center + n * span_back) for n in (step, step + 1))
            c, d = (round(center + n * span_front) for n in (step, step + 1))
            if max(b, d) < 0 or min(a, c) > width:
                continue
            shade = rng.randrange(-11, 12)
            r = 2 if kind in ("cobbles", "slate") else 1
            draw.polygon([(a + r, y + 1), (b - r, y + 1), (d - r, end - 1),
                          (c + r, end - 1)], fill=128 + shade)
            draw.line([(a + r + 1, y + 2), (b - r - 1, y + 2)], fill=128 + shade + contrast // 3)
            draw.line([(a + r, y + 2), (c + r, end - 1)], fill=128 + shade + contrast // 4)
            draw.line([(c + r, end - 1), (d - r, end - 1)], fill=128 + shade - contrast // 2)
            if kind in ("marble", "slate") and rng.random() < 0.43:
                x = rng.randrange(a + r, max(a + r + 1, b - 4))
                draw.line([(x, y + 3), (x + 5, y + 6), (x + 9, min(end - 2, y + 9))],
                          fill=128 + shade + (6 if kind == "marble" else -10))
            if wear is not None and y >= WALK_Y - STRIP_TOP:
                age_marble_tile(wear, (a, b, c, d), y, end, wear_rng)


def timber(draw, width, height, center, rng):
    for x in range(-width, width * 2, 36):
        a = round(center + (x - center) * 0.44)
        b = round(center + (x + 36 - center) * 0.44)
        if max(b, x + 36) < 0 or min(a, x) > width:
            continue
        shade = rng.randrange(111, 142)
        draw.polygon([(a, 0), (b, 0), (x + 36, height), (x, height)], fill=shade)
        draw.line([(a, 0), (x, height)], fill=shade - 31)
        draw.line([(a + 1, 0), (x + 1, height)], fill=shade + 14)
        joint = rng.randrange(38, height - 10)
        jx = round(a + (x - a) * joint / height)
        draw.line([(jx, joint), (jx + (b - a) + round(20 * joint / height), joint)], fill=shade - 22)
        draw.point((jx + 4, joint + 3), fill=shade - 26)
        for _ in range(29):
            y = rng.randrange(height)
            end = y + rng.randrange(3, 21)
            across = rng.randrange(3, max(4, b - a - 2))
            start_x = a + (x - a) * y / height + across
            end_x = a + (x - a) * end / height + across
            draw.line([(round(start_x), y), (round(end_x), end)], fill=shade + rng.randrange(-12, 15))


def bridge(draw, width, rng):
    foot = WALK_Y - STRIP_TOP
    for start, end, value in ((foot - 5, foot + 3, 153), (foot + 4, foot + 7, 129),
                              (foot + 8, foot + 11, 87), (foot + 12, foot + 16, 118),
                              (foot + 17, foot + 28, 104), (foot + 29, foot + 36, 92)):
        draw.rectangle((0, start, width, end), fill=value)
    for x in range(0, width, 39):
        shift = rng.randrange(-6, 7)
        draw.polygon([(x, foot - 5), (x + 34, foot - 5), (x + 37, foot + 5),
                      (x + 2, foot + 5)], fill=150 + shift)
        draw.line([(x + 2, foot + 1), (x + 33, foot + 1)], fill=170 + shift)
        draw.line([(x + 5, foot + 18), (x + 7, foot + 28)], fill=83 + shift)


def heaven_hall_steps(floor, source, left, width, treads):
    """Bring the hall's raised colonnade down to the foreground landing."""
    rng = Random(620)
    first, last = treads[0], treads[-1]
    start = first["lip_y"] - STRIP_TOP
    end = last["lip_y"] + last["rise"] + 7 - STRIP_TOP
    stone = Image.fromarray(np.uint8(floor)).filter(ImageFilter.GaussianBlur(8))
    light = np.asarray(stone, dtype=float)[start:end, left:left + width]
    course = Image.new("L", (width, end - start))
    pen = ImageDraw.Draw(course)
    mask = Image.new("L", course.size)
    edges = ImageDraw.Draw(mask)

    # Each lower tread projects a little farther toward both ends of the hall.
    back_y, back_left, back_right = 0, first["left"], first["right"]
    for tread, shift in zip(treads, (19, -12), strict=True):
        nose = tread["lip_y"] - first["lip_y"]
        height, near_left, near_right = tread["rise"], tread["left"], tread["right"]
        tread = [(back_left, back_y), (back_right, back_y), (near_right, nose), (near_left, nose)]
        pen.polygon(tread, fill=136)
        edges.polygon(tread, fill=255)
        # Keep the chiseled joints and chipped nosing of the existing stone fascia.
        sample_x = left + shift
        face = source.crop((sample_x + near_left, 313 - STRIP_TOP,
                            sample_x + near_right + 1, 344 - STRIP_TOP)).convert("L")
        face = face.resize((near_right - near_left + 1, height), Image.Resampling.NEAREST)
        face = face.point(lambda value: round(97 + (value - 145) * 0.60))
        course.paste(face, (near_left, nose))
        edges.rectangle((near_left, nose, near_right, nose + height - 1), fill=255)
        pen.line((near_right, nose + 1, near_right, nose + height - 1), fill=87)
        for _ in range(26 if nose > back_y else 0):
            x = rng.randrange(back_left + 3, back_right - 6)
            y = rng.randrange(back_y, nose + 1)
            shade = course.getpixel((x, y)) + rng.choice((-14, -8, 9))
            pen.line((x, y, x + rng.randrange(2, 6), y), fill=shade)
        back_y, back_left, back_right = nose + height, near_left, near_right

    # Let the window colors carry across the new stone and into its contact shadow.
    original = floor[start:end, left:left + width]
    silhouette = np.asarray(mask, dtype=float) / 255
    shadow = Image.new("L", mask.size)
    shadow.paste(mask, (1, 3))
    shade = np.asarray(shadow.filter(ImageFilter.GaussianBlur(2)), dtype=float) / 255
    surface = light * (0.74, 0.66, 0.64) + np.array((32, 48, 55))
    surface += np.clip(original - light, -15, 15) * 0.34
    surface += (np.asarray(course, dtype=float)[:, :, None] - 128) * (0.98, 1.02, 1.0)
    original *= 1 - shade[:, :, None] * 0.32
    original[:] = original * (1 - silhouette[:, :, None]) + surface * silhouette[:, :, None]


def raised_heaven_hall(floor, source, left, width):
    """Lift the colonnade and its plinths together, leaving the side passage and lower landing in place."""
    layout_path = ASSETS.parents[1] / "config/heaven_hall_stairs.json"
    layout = json.loads(layout_path.read_text(encoding="utf-8"))
    treads = layout["treads"][::-1]
    crest = treads[0]["lip_y"]
    top = 132
    with Image.open(ASSETS / "parallax/01/far.png") as backdrop:
        painting = backdrop.convert("RGBA").crop((0, 80 + top, backdrop.width, 80 + BOTTOM))
    canvas = np.array(painting.convert("RGB"), dtype=float)
    tile_start = STRIP_TOP - top
    canvas[tile_start:] = floor
    xx, yy = np.meshgrid(np.arange(painting.width), np.arange(painting.height))
    height = yy + top
    lift = ramp((height - top) / (crest - top)) * (1 - ramp((height - crest) / (WALK_Y - crest)))
    lift *= ramp((left + width - xx) / 38)
    canvas = canvas[yy + np.rint(lift * layout["painting_lift"]).astype(int), xx]
    heaven_hall_steps(canvas[tile_start:], source, left, width, treads)
    result = Image.fromarray(np.uint8(np.rint(canvas))).convert("RGBA")
    result.putalpha(painting.getchannel("A"))
    return result


def surface(key, config, seed):
    material, base, vanishing, edge = config
    original, left, room_width = source_strip(key)
    width, height = original.size
    xx, yy = np.meshgrid(np.arange(width), np.arange(height) + STRIP_TOP)
    rng = Random(seed)
    noise = np.random.default_rng(seed)
    pattern = Image.new("L", original.size, 94 if material == "cobbles" else 107)
    pen = ImageDraw.Draw(pattern)
    wear = Image.new("L", original.size, 128) if key == "01" else None
    if material == "wood":
        timber(pen, width, height, left + room_width * vanishing, rng)
    elif material == "sand":
        drift = (np.sin(xx * 0.045 + yy * 0.24 + np.sin(xx * 0.021)) *
                 np.sin(xx * 0.015 - yy * 0.17))
        pattern = Image.fromarray(np.uint8(126 + np.round(drift * 9)))
        pen = ImageDraw.Draw(pattern)
    elif material == "bridge":
        bridge(pen, width, rng)
    else:
        wear_pen = ImageDraw.Draw(wear) if wear is not None else None
        masonry(pen, width, left + room_width * vanishing, material, rng, wear_pen)
    for _ in range(width * height // (33 if material == "sand" else 104)):
        x, y = rng.randrange(width), rng.randrange(height)
        shade = pattern.getpixel((x, y)) + rng.choice((-14, -7, 5, 12))
        pen.line((x, y, x + rng.randrange(1, 5 if material == "sand" else 3), y), fill=shade)

    source_rgb = original.convert("RGB")
    default_weight = 0.37 if material == "bridge" else 0.66
    light_radius, weight = DRY_FLOORS.get(key, (28 if key == "04" else 10, default_weight))
    bounced_light = np.asarray(source_rgb.filter(ImageFilter.GaussianBlur(light_radius)), dtype=float)
    rgb = np.array(ImageColor.getrgb(base), dtype=float)
    pigment = rgb * (1 - weight) + bounced_light * weight
    weather = np.sin(xx * 0.045 + np.sin(yy * 0.071)) * np.sin(yy * 0.12 - xx * 0.028)
    vignette = -ramp((yy - WALK_Y - 18) / 62) * (19 if material != "bridge" else 3)
    shade = np.asarray(pattern, dtype=float) - 128 + weather * 5 + vignette
    shade += noise.integers(-3, 4, size=xx.shape)
    if wear is not None:
        # Fade the dusty marble into the existing pale stone at the cloister join.
        worn = ramp((yy - 282) / 14) * ramp((xx - left) / 22) * ramp((left + room_width - xx) / 64)
        mottling = Image.fromarray(noise.integers(0, 256, (17, 68), dtype=np.uint8))
        mottling = np.asarray(mottling.resize(original.size, Image.Resampling.BILINEAR), dtype=float)
        dust = ramp((mottling - 86) / 103) * worn
        pigment = pigment * (1 - dust[:, :, None] * 0.23) + dust[:, :, None] * (14, 15, 13)
        shade += (np.asarray(wear, dtype=float) - 128) * worn * 0.88
    paint = np.clip(pigment + shade[:, :, None], 0, 255)
    if isinstance(edge, tuple):
        knots, depth = zip(*edge)
        edge = np.interp((xx - left) / room_width, knots, depth)
    opacity = ramp((yy - edge) / (5 if material == "bridge" else 13))
    if material == "bridge":
        # Keep the illustrated arch beneath the new deck and dressed fascia.
        opacity *= 1 - ramp((yy - WALK_Y - 24) / 11)
    elif key == "10":
        # Let irregular banks of sand reach the gates while the shadows remain under the stonework.
        opacity = ramp((yy - edge + 3.5 * np.sin(xx * 0.126) + 2 * np.sin(xx * 0.25)) / 16)
    if key == "04":
        # The scene restores the cut-out stonework over this independent tile layer.
        output = Image.fromarray(np.uint8(np.rint(paint))).convert("RGBA")
        output.putalpha(Image.fromarray(np.uint8(np.rint(opacity * 255))))
    else:
        composite = np.asarray(source_rgb) * (1 - opacity[:, :, None]) + paint * opacity[:, :, None]
        if key == "01":
            output = raised_heaven_hall(composite, source_rgb, left, room_width)
        else:
            output = Image.fromarray(np.uint8(np.rint(composite))).convert("RGBA")
            output.putalpha(original.getchannel("A"))
    output.save(OUTPUT / f"{key}.png", optimize=True)


def mute_stone_reflection(source, glow_radius, knee, strength):
    """Keep recessed mortar dark while spreading and dimming the reflected light."""
    rgb = np.asarray(source.convert("RGB"), dtype=float)
    luma = np.array((0.21, 0.72, 0.07))
    light = rgb @ luma
    nearby = np.asarray(source.convert("RGB").filter(ImageFilter.GaussianBlur(3)), dtype=float)
    wide_light = np.asarray(source.convert("RGB").filter(
        ImageFilter.GaussianBlur(glow_radius)), dtype=float)
    mortar = ramp((nearby @ luma - light) / 16)
    bloom = ramp((light - knee + 10) / 40)
    diffuse = strength * bloom * (1 - mortar)
    stone = rgb * (1 - diffuse[:, :, None]) + wide_light * diffuse[:, :, None]
    exposure = stone @ luma
    compression = 1 - strength * np.maximum(exposure - knee, 0) / np.maximum(exposure, 1)
    return stone * compression[:, :, None]


def save_painted_strip(name, paint):
    Image.fromarray(np.uint8(np.rint(np.clip(paint, 0, 255)))).save(
        OUTPUT / name, optimize=True)


def cloister_floor():
    """Carry the church's existing pavement through the last bay of the cloister."""
    strip_top = 248
    with Image.open(ASSETS / "passages/01_02_cloister.png") as cloister:
        pixels = cloister.crop((0, strip_top, cloister.width, BOTTOM))
    source = np.asarray(pixels.convert("RGB"), dtype=float)
    paint = mute_stone_reflection(pixels, glow_radius=17, knee=73, strength=0.67)
    depth = np.arange(strip_top, BOTTOM)
    stone = ramp((depth - 256) / 21)[:, None, None]
    grain = np.random.default_rng(436).integers(-4, 5, size=source.shape[:2])
    # Mark transverse joints along the painting's existing courses.
    joints = Image.new("L", pixels.size, 128)
    draw = ImageDraw.Draw(joints)
    courses = (271, 287, 312, 342, BOTTOM)
    for row, (back, front) in enumerate(zip(courses, courses[1:])):
        width = 68 + row * 14
        for column in range(-4, 4):
            across = column + (0.5 if row % 2 else 0)
            x = round(pixels.width / 2 + across * width)
            toe = round(x + across * 8)
            seam = [(x, back - strip_top), (toe, front - strip_top - 1)]
            draw.line(seam, fill=115)
            draw.line([(px + 1, py) for px, py in seam], fill=134)
    grain += np.asarray(joints, dtype=int) - 128
    paint = source * (1 - stone) + (paint + grain[:, :, None]) * stone

    # These are the church's own offscreen columns before its nominal x=0.
    overlap = 120
    church_x = 192
    with Image.open(OUTPUT / "02.png") as church_floor:
        extension = np.asarray(church_floor.convert("RGB").crop(
            (church_x - overlap, strip_top - STRIP_TOP, church_x, BOTTOM - STRIP_TOP)),
            dtype=float)
    feather = ramp(np.arange(overlap) / (overlap - 1))[None, :] * ramp(
        (depth - 296) / 22)[:, None]
    paint[:, -overlap:] = (paint[:, -overlap:] * (1 - feather[:, :, None])
                           + extension * feather[:, :, None])
    save_painted_strip("01_02_cloister.png", paint)


def moon_gallery_floor():
    """Retain the original blue flagstones and subdue the reflected windows."""
    with Image.open(ASSETS / "parallax/04/moon_gallery.png") as gallery:
        horizon = round(gallery.height * 0.77)
        pixels = gallery.crop((0, horizon, gallery.width, gallery.height))
    source = np.asarray(pixels.convert("RGB"), dtype=float)
    paint = mute_stone_reflection(pixels, glow_radius=29, knee=31, strength=0.72)
    stone = ramp(np.arange(pixels.height) / 21)[:, None, None]
    save_painted_strip("04_moon_gallery.png", source * (1 - stone) + paint * stone)


def infirmary_floor_extension():
    """Carry the side gallery's painted stone courses into the infirmary."""
    with Image.open(ASSETS / "passages/03_04_side_gallery_repaint.png") as gallery:
        gallery_strip = gallery.convert("RGB").crop((0, STRIP_TOP, gallery.width, BOTTOM))
    with Image.open(OUTPUT / "04.png") as floor:
        # The gallery overlaps the first 128 pixels of the room.
        room = floor.convert("RGBA").crop((192 + 128, 0, 192 + 640, floor.height))

    gallery_rgb = np.asarray(gallery_strip, dtype=float)
    extension_light = np.asarray(room.convert("RGB").filter(ImageFilter.GaussianBlur(14)), dtype=float)
    extension_light *= (0.84, 0.89, 0.93)
    xx, yy = np.meshgrid(np.arange(room.width), np.arange(room.height))

    # Sample away from the gallery's window beams. Repeat along x so the hand-painted
    # horizontal joints stay on the same rows as the original floor.
    stone = gallery_strip.crop((83, 0, 383, gallery_strip.height)).convert("L")
    detail = np.asarray(stone, dtype=float) - np.asarray(stone.filter(ImageFilter.GaussianBlur(10)), dtype=float)
    overlap = 38
    repeat = stone.width - overlap
    sample_x = (xx - (yy - 72) * 0.47 + 82).astype(int) % repeat
    sample_blend = 1 - ramp(sample_x / overlap)
    surface_detail = detail[yy, sample_x] * (1 - sample_blend)
    surface_detail += detail[yy, np.minimum(sample_x + repeat, stone.width - 1)] * sample_blend

    edge_light = np.asarray(gallery_strip.filter(ImageFilter.GaussianBlur(10)), dtype=float)[:, -1:]
    light_blend = ramp(xx / 160)[:, :, None]
    lighting = edge_light * (1 - light_blend) + extension_light * light_blend
    paint = lighting + surface_detail[:, :, None]
    edge_blend = ramp(xx / 26)[:, :, None]
    gallery_edge = gallery_rgb[yy, gallery_strip.width - 1 - np.minimum(xx, 26)]
    paint = gallery_edge * (1 - edge_blend) + paint * edge_blend

    extension = Image.fromarray(np.uint8(np.rint(np.clip(paint, 0, 255)))).convert("RGBA")
    # Preserve the room's rear floor edge and keep the original wall visible above it.
    edge_alpha = ramp((yy + STRIP_TOP - 254) / 8)
    alpha = edge_alpha * (1 - edge_blend[:, :, 0])
    alpha += (np.asarray(room.getchannel("A"), dtype=float) / 255) * edge_blend[:, :, 0]
    extension.putalpha(Image.fromarray(np.uint8(np.rint(alpha * 255))))

    strip = Image.new("RGBA", (gallery_strip.width + room.width, room.height))
    strip.paste(gallery_strip, (0, 0))
    strip.paste(extension, (gallery_strip.width, 0))
    strip.save(OUTPUT / "03_04_infirmary.png", optimize=True)


def deck_tiles(key, width, top_depth, face_depth, color, seed):
    rng = Random(seed)
    base = ImageColor.getrgb(color)
    image = Image.new("RGB", (width, top_depth + face_depth))
    pen = ImageDraw.Draw(image)
    for y in range(image.height):
        if y < top_depth:
            course = 6 + (y * 18 // top_depth)
        else:
            depth = y - top_depth
            course = 43 if depth < 2 else (-27 if depth < 6 else -10 - depth // 2)
        for x in range(width):
            light = round(9 * np.sin(x / 78) + 6 * np.cos(x / 33))
            flow = round(np.sin(x / 7.5 + y / 5.0) * np.sin(x / 21 + y / 12) * 4)
            tone = course + light + flow + rng.randrange(-5, 6)
            warm = round(14 * np.exp(-((x - width * 0.21) / (width * 0.30)) ** 2))
            pen.point((x, y), tuple(max(0, min(255, c + tone + tint))
                                    for c, tint in zip(base, (warm, warm // 2, -warm // 3))))
    x = 11
    while x < width - 5:
        y = top_depth
        shade = tuple(max(0, c - 42) for c in base)
        pen.line([(x + 3, 0), (x, y - 1), (x - 1, y + 5)], fill=shade)
        for row in range(y + 10, image.height - 1, 12):
            start = x + (row // 12 % 2) * 12
            pen.line((start, row, start - 1, min(row + 11, image.height - 1)), fill=shade)
        x += rng.randrange(25, 42)
    for y in range(top_depth + 10, image.height - 1, 12):
        pen.line((0, y, width, y), fill=tuple(max(0, c - 28 - (y - top_depth) // 2) for c in base))
    for _ in range(width * face_depth // 35):
        x, y = rng.randrange(width - 5), rng.randrange(image.height - 1)
        tone = rng.randrange(-11, 13)
        color = tuple(max(0, min(255, c + tone)) for c in image.getpixel((x, y)))
        pen.line((x, y, x + rng.randrange(1, 6), y + rng.randrange(0, 2)), fill=color)
    image.save(OUTPUT / f"{key}.png", optimize=True)


def balcony_well():
    # Extend a distant wall under the balcony, replacing the painted floor at the foot
    # of the original doorway. The deck and its piers are rendered in front of this strip.
    top = 596
    with Image.open(ASSETS / "details/shaft_upper.png") as shaft:
        wall = shaft.convert("RGB").crop((192, 450, 832, 450 + 720 - top))
    x, y = np.meshgrid(np.arange(640), np.arange(wall.height))
    gray = np.asarray(wall.convert("L"), dtype=float)
    edge_light = (np.exp(-((x - 103) / 135) ** 2) * 16 +
                  np.exp(-((x - 556) / 110) ** 2) * 12) * (1 - y / 162)
    pigment = np.array((11, 22, 33)) + gray[:, :, None] * np.array((0.27, 0.42, 0.54))
    pigment += edge_light[:, :, None] * np.array((0.85, 1, 1.1))
    image = Image.fromarray(np.round(pigment).astype(np.uint8)).convert("RGBA")
    image.putalpha(Image.fromarray(np.uint8(255 * ramp((y + 1) / 12))))
    image.save(OUTPUT / "S4_well.png", optimize=True)


def sword_ledge():
    rng = Random(831)
    width, height, foot = 464, 90, 18
    image = Image.new("RGBA", (width, height))
    pen = ImageDraw.Draw(image)
    ceiling = [(0, foot), (11, 13), (18, 8), (43, 3), (106, 4), (119, 1),
               (204, 1), (237, 3), (261, 0), (391, 2), (411, 6), (443, 8),
               (450, 14), (width - 1, foot)]
    outline = ceiling + [(width - 4, 25), (width - 13, 31), (width - 16, 43),
                         (width - 28, 51), (width - 51, 61), (width - 56, 76),
                         (width - 101, 81), (width - 128, height - 1),
                         (101, height - 1), (83, 80), (56, 75), (46, 63), (22, 52), (20, 42), (5, 35)]
    pen.polygon(outline, fill="#472532")
    x = 0
    while x < width:
        next_x = min(width, x + rng.randrange(12, 34))
        y = rng.randrange(26, 49)
        tilt = round((width * 0.5 - x) * rng.uniform(0.05, 0.19))
        heel = x + tilt + rng.randrange(-7, 10)
        crack = [(x, foot), (x + tilt // 2 - 4, 23), (x + tilt, y + 6),
                 (heel, height - 17), (heel + 12, height)]
        color = rng.randrange(-11, 12) + round(11 * np.exp(-((x - 270) / 140) ** 2))
        shade = tuple(c + color for c in (137, 57, 49))
        facet = tuple(c + color for c in (104, 42, 43))
        shadow = tuple(c + color // 2 for c in (69, 32, 40))
        pen.polygon(crack[:3] + [(next_x + tilt - 3, y), (next_x, foot - 1)], fill=shade)
        pen.polygon(crack[2:] + [(next_x + tilt + 3, height), (next_x + tilt + 2, y + 4)], fill=shadow)
        pen.polygon([crack[1], (next_x - 5, foot), (next_x + tilt - 7, y - 2), crack[2]], fill=facet)
        pen.line(crack, fill="#362031", width=2)
        pen.line([(x + tilt + 2, y + 6), (next_x + tilt - 3, y + 1)], fill="#a64d46")
        pen.line([(x + tilt // 2 - 2, 24), (x + tilt + 2, y + 4)], fill="#bb6150")
        x = next_x
    pen.polygon(ceiling, fill="#b95d48")
    for y in (4, 10, 17):
        x = rng.randrange(-8, 4)
        while x < width - 5:
            end = x + rng.randrange(12, 31)
            value = rng.randrange(-13, 15) + (8 if 160 < x < 340 else 0)
            tone = tuple(c + value for c in (195, 92, 68))
            pen.polygon([(x + 2, y - 3), (end - 1, y - 3), (end + 2, y + 2), (x, y + 2)], fill=tone)
            pen.line([(x, y + 2), (x + 2, y - 3)], fill="#65313a")
            pen.line([(x + 1, y + 3), (end, y + 3)], fill="#864435")
            pen.line([(x + 4, y - 2), (end - 3, y - 2)], fill="#dc8b64")
            x = end
    for _ in range(2280):
        x, y = rng.randrange(width - 4), rng.randrange(height - 1)
        color = image.getpixel((x, y))
        if color[3] == 0:
            continue
        value = rng.randrange(-15, 18)
        shade = tuple(max(0, min(255, channel + value)) for channel in color[:3])
        pen.line((x, y, x + rng.randrange(0, 4), y + rng.randrange(0, 2)), fill=shade)
    # Keep the first blade of rock legible against the black edge of the cavern.
    pen.line(ceiling, fill="#d07b56")
    mask = Image.new("L", image.size)
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    image.putalpha(mask)
    image.save(OUTPUT / "E3.png", optimize=True)


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    for index, (key, profile) in enumerate(ROOMS.items()):
        surface(key, profile, 1721 + index)
    cloister_floor()
    moon_gallery_floor()
    infirmary_floor_extension()
    deck_tiles("S3", 160, 6, 48, "#685952", 702)
    deck_tiles("S4", 480, 14, 32, "#778792", 803)
    balcony_well()
    sword_ledge()
