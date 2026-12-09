"""Draw the seated crowd registered to the grand theatre painting."""

from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageEnhance


ASSETS = Path(__file__).resolve().parents[1] / "assets/descent"
DETAILS = ASSETS / "details"
NEAREST = Image.Resampling.NEAREST
OUTLINE = "#1d1419"

# Each group lists the seat-back top, sprite size, and seat centres in painting pixels.
STALLS = (
    (297, (23, 21), (27, 60, 92, 125, 162, 195, 227, 259,
                     381, 413, 446, 478, 515, 548, 580, 613)),
    (320, (25, 22), (0, 33, 67, 102, 142, 176, 210, 243,
                     396, 430, 464, 498, 538, 572, 606, 640)),
    (346, (27, 24), (1, 38, 74, 117, 153, 190, 226,
                     414, 449, 486, 523, 565, 603, 639)),
)
SIDE_SEATS = (
    (213, (17, 17), (619, 640)),
    (225, (19, 18), (594, 617, 640)),
    (243, (21, 19), (564, 590, 616, 640)),
)

# Shadow, midtone and stage-facing rim light.
COATS = (
    ("#292230", "#483649", "#775367"),  # Plum
    ("#202c2b", "#394239", "#75765a"),  # Olive
    ("#24242b", "#38404d", "#626d7b"),  # Slate
    ("#332121", "#60382f", "#8e5d42"),  # Russet
    ("#222a29", "#34494a", "#597670"),  # Teal
    ("#322925", "#564637", "#8b7557"),  # Umber
    ("#302129", "#57313e", "#844c54"),  # Burgundy
)
HAIR = (
    ("#25201d", "#3f3029", "#6e4c38"),
    ("#3c2420", "#663d2c", "#a06844"),
    ("#3e3024", "#79603f", "#ad8957"),
    ("#393330", "#67605a", "#9e8f7f"),
    ("#27232a", "#403540", "#67515b"),
)
SKIN = ("#a77055", "#c9926a", "#87543b", "#b98462", "#9d6853")


def spectator(rng, style):
    sprite = Image.new("RGBA", (25, 22))
    draw = ImageDraw.Draw(sprite)
    shadow, coat, coat_light = rng.choice(COATS)
    hair_shadow, hair, hair_light = rng.choice(HAIR)
    skin = rng.choice(SKIN)

    draw.polygon([(1, 21), (2, 19), (5, 17), (10, 15), (10, 12), (14, 12),
                  (15, 15), (20, 17), (23, 19), (24, 21)], fill=shadow, outline=OUTLINE)
    draw.polygon([(3, 21), (4, 19), (10, 16), (15, 16), (20, 18), (22, 21)], fill=coat)
    draw.line([(4, 19), (9, 17), (11, 18)], fill=coat_light)
    draw.line([(17, 18), (20, 19), (21, 21)], fill=shadow)
    draw.line([(11, 16), (13, 17), (16, 16)], fill=coat_light)
    draw.line([(10, 15), (12, 15)], fill=skin)

    if style == "hood":
        draw.polygon([(7, 16), (6, 12), (8, 6), (12, 2), (15, 4), (18, 9),
                      (19, 15), (16, 18), (11, 18)], fill=shadow, outline=OUTLINE)
        draw.polygon([(7, 12), (9, 7), (12, 4), (14, 5), (16, 10), (16, 15),
                      (12, 17), (8, 15)], fill=coat)
        draw.line([(8, 12), (10, 7), (12, 5)], fill=coat_light)
    else:
        draw.polygon([(7, 9), (8, 6), (11, 4), (15, 4), (18, 7), (18, 12),
                      (16, 14), (15, 16), (11, 16), (8, 14)], fill=hair_shadow, outline=OUTLINE)
        draw.line([(17, 9), (17, 12), (15, 14)], fill=skin)
        draw.polygon([(8, 9), (9, 7), (12, 5), (15, 5), (16, 7), (15, 11),
                      (13, 14), (11, 15), (9, 13)], fill=hair)
        draw.line([(9, 9), (10, 7), (13, 6)], fill=hair_light)
        draw.line([(10, 11), (11, 9), (13, 8)], fill=hair_light)
        if style == "long":
            draw.polygon([(9, 9), (8, 13), (8, 17), (10, 19), (13, 18), (14, 13),
                          (16, 8)], fill=hair_shadow)
            draw.line([(12, 7), (10, 10), (9, 15), (10, 17)], fill=hair)
            draw.line([(12, 8), (10, 12), (10, 15)], fill=hair_light)
        elif style == "bun":
            draw.polygon([(10, 5), (9, 3), (11, 1), (14, 1), (16, 3), (15, 5)],
                         fill=hair, outline=OUTLINE)
            draw.line([(11, 3), (13, 2)], fill=hair_light)
            draw.line([(11, 5), (14, 5)], fill=coat_light)
        elif style == "hat":
            draw.polygon([(6, 8), (7, 7), (9, 7), (9, 3), (11, 2), (16, 2),
                          (17, 3), (18, 7), (20, 8), (19, 10), (8, 10)],
                         fill=shadow, outline=OUTLINE)
            draw.line([(10, 4), (10, 3), (15, 3)], fill=coat)
            draw.line([(10, 7), (17, 7)], fill=coat_light)
            draw.line([(8, 8), (13, 9)], fill=coat)
        elif style == "cap":
            draw.polygon([(7, 8), (8, 5), (11, 3), (15, 3), (18, 5), (20, 7),
                          (19, 9), (9, 9)], fill=coat, outline=OUTLINE)
            draw.line([(9, 6), (11, 4), (14, 4)], fill=coat_light)
            draw.line([(9, 8), (18, 7)], fill=shadow)
    return sprite


def seat_rows(crowd, rng, rows):
    styles = ("short", "short", "hood", "long", "bun", "hat", "cap")
    for seat_top, size, centres in rows:
        for x in centres:
            person = spectator(rng, rng.choice(styles))
            if x > 320:
                person = person.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            width = size[0] + rng.randint(-2, 1)
            height = size[1] + rng.randint(-3, 1)
            person = person.resize((width, height), NEAREST)
            # The red seat-back starts at seat_top and hides the rest of the body.
            crowd.alpha_composite(person, (x - width // 2 + rng.randint(-2, 2), seat_top - height))


def fill_boxes(crowd, hall):
    portraits = ("left_plum", "left_moss", "right_hooded", "right_veiled")
    sprites = [
        Image.open(ASSETS / "anatomy_theatre" / f"{name}_spectator.png").convert("RGBA")
        for name in portraits
    ]
    boxes = Image.new("RGBA", hall.size)
    for floor_y, seats in (
        (111, ((38, 0), (48, 1), (59, 0))),
        (193, ((37, 1), (48, 0), (58, 1))),
        (114, ((535, 3), (547, 2), (559, 3))),
        (211, ((534, 2), (548, 3), (561, 2))),
    ):
        for index, (x, portrait) in enumerate(seats):
            width, height = (19, 16) if index == 1 else (17, 14)
            viewer = ImageEnhance.Brightness(sprites[portrait].resize((width, height), NEAREST)).enhance(0.74)
            boxes.alpha_composite(viewer, (x - width // 2, floor_y - height))

    # Only the unlit openings receive figures. The painted drapery and rails occlude them.
    for y in range(90, 211):
        for x in (*range(25, 70), *range(520, 575)):
            if boxes.getpixel((x, y))[3]:
                red, green, blue = hall.getpixel((x, y))
                if red > green or red > blue:
                    boxes.putpixel((x, y), (0, 0, 0, 0))
    crowd.alpha_composite(boxes)


def build():
    hall = Image.open(DETAILS / "theatre_hall.png").convert("RGB")
    crowd = Image.new("RGBA", hall.size)
    seat_rows(crowd, Random(63), SIDE_SEATS + STALLS)
    fill_boxes(crowd, hall)
    crowd.save(DETAILS / "theatre_spectators.png", optimize=True)


if __name__ == "__main__":
    build()
