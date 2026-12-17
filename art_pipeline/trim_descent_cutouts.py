"""Crop unused transparent margins from the parallax textures loaded by the game."""

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

from build_descent_parallax import BLEED


ASSETS = Path(__file__).resolve().parents[1] / "assets/descent"
ROOMS = [f"{index:02}" for index in range(1, 13)] + ["B1", "B2", "E1", "E2", "E3", "S3", "S4"]
REPLACEMENTS = {("02", "middle"), ("07", "near"), ("08", "middle"),
                ("08", "near"), ("S4", "near")}


def split_workshop_gears(cutout, output):
    """Separate the rotating spoke assemblies from their fixed toothed housings."""
    bench = cutout.copy()
    for index, (x, y, radius) in enumerate(((40, 27, 16), (72, 34, 10)), 1):
        bounds = (x - radius, y - radius, x + radius, y + radius)
        wheel = cutout.crop(bounds)
        mask = Image.new("L", wheel.size)
        ImageDraw.Draw(mask).ellipse((0, 0, wheel.width - 1, wheel.height - 1), fill=255)
        wheel.putalpha(ImageChops.multiply(wheel.getchannel("A"), mask))
        wheel.save(output / f"07_gear_{index}.png", optimize=True)

        fixed = bench.crop(bounds)
        fixed.putalpha(ImageChops.subtract(fixed.getchannel("A"), mask))
        bench.paste(fixed, bounds)
    bench.save(output / "07_bench.png", optimize=True)


def build():
    output = ASSETS / "cutouts"
    output.mkdir(exist_ok=True)
    offsets = {}
    source_pixels = 0
    runtime_pixels = 0
    for room in ROOMS:
        offsets[room] = {}
        layers = ["near"] if room in {"01", "S3"} else ["middle", "near"]
        for layer in layers:
            name = f"{room}_{layer}.png"
            source = ASSETS / "parallax" / room / f"{layer}.png"
            if (room, layer) in REPLACEMENTS:
                source = ASSETS / "details" / f"{layer}_{room}.png"
            image = Image.open(source).convert("RGBA")
            bounds = image.getchannel("A").getbbox()
            if bounds is None:
                raise ValueError(f"Empty layer {source}")
            cutout = image.crop(bounds)
            cutout.save(output / name, optimize=True)
            if (room, layer) == ("07", "middle"):
                split_workshop_gears(cutout, output)
            source_pixels += image.width * image.height
            runtime_pixels += cutout.width * cutout.height
            offsets[room][layer] = [bounds[0] - BLEED[0], bounds[1] - BLEED[1]]
    with (output / "offsets.json").open("w", encoding="utf-8") as manifest:
        json.dump(offsets, manifest, indent=2)
        manifest.write("\n")
    print(f"{source_pixels:,} -> {runtime_pixels:,} overlay pixels "
          f"({1 - runtime_pixels / source_pixels:.1%} fewer)")


if __name__ == "__main__":
    build()
