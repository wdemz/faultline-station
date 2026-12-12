"""Procedural texture bake for the cistern hall (numpy + PIL only).

Writes PNGs into out/textures/:
  marble_light  pale warm marble with soft veining (columns)
  marble_grey   cooler / duller marble (far columns)
  stone_dark    near-black damp stone (piers, plinths, vault)
  stone_band    carved band material (acanthus collar)
  window_light  blown-out warm daylight with pointed-arch tracery
  beam          soft vertical falloff used for light shafts / haze
  mist          radial soft blob
  petal         small white flower with alpha
  water         dark ripple normal-ish albedo for the pool surface
"""
from __future__ import annotations

import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "out", "textures")
RNG = np.random.default_rng(7)


def save(arr: np.ndarray, name: str) -> str:
    os.makedirs(OUT, exist_ok=True)
    if not name.lower().endswith(".png"):
        name += ".png"
    p = os.path.join(OUT, name)
    Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8)).save(p)
    return p


def noise(h: int, w: int, scale: float, octaves: int = 4) -> np.ndarray:
    """Cheap value-noise: sum of upsampled random grids."""
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        sh = max(1, int(min(h, w) / (scale * (2 ** o))))
        sw = max(1, int(max(1, sh * w / h)))
        g = RNG.random((sh, sw)).astype(np.float32)
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        out += amp * (np.asarray(im, np.float32) / 255.0)
        tot += amp
        amp *= 0.55
    return out / tot


def veins(h: int, w: int, n: int, dark: float, light: float, base: np.ndarray) -> np.ndarray:
    """Overlay soft wandering veins."""
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8)).convert("L")
    d = ImageDraw.Draw(img)
    for _ in range(n):
        x = RNG.uniform(0, w)
        y = RNG.uniform(-0.1 * h, 1.1 * h)
        ang = RNG.uniform(-0.5, 0.5) + math.pi / 2
        length = RNG.uniform(0.3, 1.0) * h
        pts = [(x, y)]
        step = length / 14
        for _i in range(14):
            ang += RNG.normal(0, 0.22)
            x += math.sin(ang) * step
            y += math.cos(ang) * step
            pts.append((x, y))
        v = RNG.uniform(dark, light)
        col = int(np.clip(v, 0, 1) * 255)
        d.line(pts, fill=col, width=int(RNG.integers(1, 4)))
    img = img.filter(ImageFilter.GaussianBlur(1.1))
    g = np.asarray(img, np.float32) / 255.0
    return np.clip(base * 0.55 + g * 0.65, 0, 1)


def marble(name: str, base_rgb, vein_dark: float, vein_light: float, n: int,
           stains: float = 0.12) -> None:
    h = w = 512
    n1 = noise(h, w, 90, 4)
    n2 = noise(h, w, 14, 3)
    lum = 0.82 + 0.20 * (n1 - 0.5) + 0.10 * (n2 - 0.5)
    g = np.clip(lum, 0.35, 1.15)
    rgb = np.stack([g * base_rgb[0], g * base_rgb[1], g * base_rgb[2]], axis=2)
    ch = veins(h, w, n, vein_dark, vein_light, g)
    rgb *= (ch / np.maximum(g, 1e-5))[..., None]
    # damp stains near the bottom (water line) + blotches
    yy = np.linspace(0, 1, h)[:, None]
    stain = noise(h, w, 40, 3) * stains * np.clip((yy - 0.35) / 0.65, 0, 1)
    rgb *= (1.0 - stain)[..., None]
    save(rgb, f"{name}.png")
    print("texture", name)


def stone_dark() -> None:
    h = w = 512
    n1 = noise(h, w, 70, 4)
    n2 = noise(h, w, 9, 3)
    lum = 0.30 + 0.22 * (n1 - 0.5) + 0.16 * (n2 - 0.5)
    rgb = np.stack([lum * 1.02, lum * 0.98, lum * 0.92], axis=2)
    # block joints
    img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    for row in range(6):
        y = row * h / 6
        d.line([(0, y), (w, y)], fill=(46, 44, 40), width=3)
        off = 0 if row % 2 == 0 else w / 4
        for k in range(4):
            x = off + k * w / 4
            d.line([(x, y), (x, y + h / 6)], fill=(40, 38, 34), width=2)
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    arr = np.asarray(img, np.float32) / 255.0
    save(arr, "stone_dark")
    print("texture stone_dark")


def window_light() -> None:
    """Blown-out daylight behind a pointed arch with tracery mullions."""
    w, h = 256, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h
    # pointed (equilateral) arch, built in pixel space so it stays circular
    xl, xr = 34.0, 222.0
    spring = 300.0
    r = xr - xl
    cxl, cxr = xl, xr
    inside = np.zeros((h, w), bool)
    inside |= (yy > spring) & (xx > xl) & (xx < xr)
    dl = np.hypot(xx - cxl, yy - spring)
    dr = np.hypot(xx - cxr, yy - spring)
    inside |= (yy <= spring) & (dl < r) & (dr < r) & (xx > xl) & (xx < xr)
    glow = np.exp(-((u - 0.5) ** 2 * 2.2 + (v - 0.45) ** 2 * 1.2) * 1.2)
    base = 0.80 + 0.30 * glow
    rgb = np.stack([base * 1.06, base * 1.00, base * 0.86], axis=2)
    # tracery: vertical mullions + rose ring + pointed sub-arches
    mull = np.ones((h, w), np.float32)
    for uu in (0.30, 0.50, 0.70):
        mull *= 1.0 - 0.85 * np.exp(-((u - uu) ** 2) / (2 * 0.010 ** 2))
    mull *= 1.0 - 0.75 * np.exp(-((v - 0.33) ** 2) / (2 * 0.012 ** 2)) * (u > 0.2) * (u < 0.8)
    for uu in (0.40, 0.60):
        mull *= 1.0 - 0.55 * np.exp(-((u - uu) ** 2 + (v - 0.78) ** 2 * 0.25) / (2 * 0.008 ** 2))
    ring = np.exp(-(((u - 0.5) ** 2 + (v - 0.24) ** 2) - 0.035) ** 2 / (2 * 0.0035 ** 2))
    mull *= 1.0 - 0.7 * ring
    rgb *= mull[..., None]
    rgb *= inside[..., None]
    alpha = inside.astype(np.float32)
    out = np.concatenate([np.clip(rgb, 0, 1.4), alpha[..., None]], axis=2)
    save(out, "window_light")
    print("texture window_light")


def beam() -> None:
    w, h = 128, 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    v = yy / (h - 1)
    u = (xx - w / 2) / (w / 2)
    fall = np.clip(1.0 - np.abs(u) ** 1.6, 0, 1) ** 1.4
    along = (1.0 - v) ** 0.7 * (0.55 + 0.45 * np.exp(-((v - 0.15) ** 2) / 0.08))
    n = noise(h, w, 30, 3)
    a = np.clip(fall * along * (0.75 + 0.5 * n), 0, 1)
    rgb = np.stack([a * 1.00, a * 0.97, a * 0.90], axis=2)
    save(np.concatenate([rgb, a[..., None]], axis=2), "beam")
    print("texture beam")


def mist() -> None:
    w = h = 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx - w / 2) / (w / 2)
    v = (yy - h / 2) / (h / 2)
    r = np.hypot(u, v * 1.15)
    a = np.clip(1.0 - r, 0, 1) ** 2.2 * (0.7 + 0.6 * noise(h, w, 40, 3))
    a = np.clip(a, 0, 1)
    rgb = np.stack([a, a * 0.96, a * 0.88], axis=2)
    save(np.concatenate([rgb, a[..., None]], axis=2), "mist")
    print("texture mist")


def petal() -> None:
    s = 64
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        cx, cy = s / 2 + 12 * math.cos(a), s / 2 + 12 * math.sin(a)
        d.ellipse([cx - 9, cy - 6, cx + 9, cy + 6], fill=(255, 252, 246, 255))
    d.ellipse([s / 2 - 5, s / 2 - 5, s / 2 + 5, s / 2 + 5], fill=(255, 240, 210, 255))
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    arr = np.asarray(img, np.float32) / 255.0
    save(arr, "petal")
    print("texture petal")


def water() -> None:
    h = w = 256
    n = noise(h, w, 26, 4)
    n2 = noise(h, w, 5, 3)
    base = 0.10 + 0.06 * n + 0.04 * n2
    rgb = np.stack([base * 0.85, base * 1.0, base * 1.02], axis=2)
    save(rgb, "water")
    print("texture water")


if __name__ == "__main__":
    marble("marble_light", (0.86, 0.82, 0.74), 0.55, 0.92, 26, stains=0.16)
    marble("marble_grey", (0.62, 0.58, 0.52), 0.42, 0.75, 20, stains=0.22)
    stone_dark()
    window_light()
    beam()
    mist()
    petal()
    water()
