"""Node 6 QA - score a render against the reference and build the 4-up panel.

    python scripts/compare.py <render.png> <tag>
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "out")
ANALYSIS = os.path.join(OUT, "analysis")
REF = os.path.join(ROOT, "reference.png")

SPEC = json.load(open(os.path.join(ANALYSIS, "scene_analysis.json"), encoding="utf-8"))
W, H = SPEC["meta"]["reference_size"]


def load_rgb(path: str) -> np.ndarray:
    im = Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def rgb_to_hsv(a: np.ndarray):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = a.max(axis=2)
    mn = a.min(axis=2)
    diff = mx - mn + 1e-6
    h = np.zeros_like(mx)
    m = (mx == r)
    h[m] = ((g - b)[m] / diff[m]) % 6
    m = (mx == g)
    h[m] = ((b - r)[m] / diff[m]) + 2
    m = (mx == b)
    h[m] = ((r - g)[m] / diff[m]) + 4
    h = h / 6.0
    s = diff / (mx + 1e-6)
    return h, s, mx


def grad_mag(gray: np.ndarray) -> np.ndarray:
    gx = np.zeros_like(gray)
    gy = np.zeros_like(gray)
    gx[:, 1:-1] = gray[:, 2:] - gray[:, :-2]
    gy[1:-1, :] = gray[2:, :] - gray[:-2, :]
    return np.hypot(gx, gy)


def scene_mask() -> np.ndarray:
    m = np.ones((H, W), np.float32)
    for (x0, y0, x1, y1) in SPEC.get("meta", {}).get("occlusion_boxes", []):
        m[max(0, y0):min(H, y1), max(0, x0):min(W, x1)] = 0.0
    return m


def score(ref: np.ndarray, ren: np.ndarray, mask: np.ndarray | None = None) -> dict:
    if mask is None:
        mask = np.ones(ref.shape[:2], np.float32)
    w = mask / (mask.sum() + 1e-6)
    h1, s1, v1 = rgb_to_hsv(ref)
    h2, s2, v2 = rgb_to_hsv(ren)
    dh = np.minimum(np.abs(h1 - h2), 1 - np.abs(h1 - h2)) * 2.0
    ds = np.abs(s1 - s2)
    dv = np.abs(v1 - v2)
    color_err = 0.45 * dh + 0.25 * ds + 0.30 * dv
    color_score = float(np.clip(1.0 - (color_err * w).sum() * 1.35, 0, 1))

    g1 = grad_mag(ref.mean(axis=2))
    g2 = grad_mag(ren.mean(axis=2))
    g1n = g1 / (g1.max() + 1e-6)
    g2n = g2 / (g2.max() + 1e-6)
    a = (g1n - g1n.mean()) * mask
    b = (g2n - g2n.mean()) * mask
    ncc = float((a * b).sum() / (np.sqrt((a * a).sum() * (b * b).sum()) + 1e-6))
    struct_score = float(np.clip((ncc + 1) / 2, 0, 1))

    l1 = ref.mean(axis=2)[mask > 0]
    l2 = ren.mean(axis=2)[mask > 0]
    hist1, _ = np.histogram(l1, bins=32, range=(0, 1), density=True)
    hist2, _ = np.histogram(l2, bins=32, range=(0, 1), density=True)
    inter = np.minimum(hist1, hist2).sum() / (hist1.sum() + 1e-9)
    luma_score = float(np.clip(inter, 0, 1))

    overall = 0.45 * color_score + 0.35 * struct_score + 0.20 * luma_score
    return {
        "color": round(color_score, 3),
        "structure": round(struct_score, 3),
        "luma_hist": round(luma_score, 3),
        "overall": round(float(overall), 3),
        "mean_luma_ref": round(float(l1.mean()), 3),
        "mean_luma_render": round(float(l2.mean()), 3),
        "mean_rgb_ref": [round(float(v), 3) for v in ref[mask > 0].mean(axis=0)],
        "mean_rgb_render": [round(float(v), 3) for v in ren[mask > 0].mean(axis=0)],
        "mask_coverage": round(float(mask.mean()), 3),
    }


def bbox_overlay(ren_img: Image.Image) -> Image.Image:
    big = ren_img.resize((W * 2, H * 2), Image.LANCZOS)
    d = ImageDraw.Draw(big, "RGBA")
    for a in SPEC["assets"]:
        x0, y0, x1, y1 = a["bbox_px"]
        col = (80, 220, 120, 200) if a["category"] in ("column", "structure") else (90, 170, 255, 170)
        d.rectangle([x0 * 2, y0 * 2, x1 * 2, y1 * 2], outline=col, width=1)
        d.text((x0 * 2 + 2, y0 * 2), a["id"][:13], fill=(255, 240, 120, 255))
    return big


def main(render_path: str | None = None, tag: str = "v1") -> dict:
    render_path = render_path or os.path.join(ROOT, "godot_scene", "render.png")
    os.makedirs(os.path.join(OUT, "renders"), exist_ok=True)
    ref_img = Image.open(REF).convert("RGB").resize((W, H), Image.LANCZOS)
    ren_img = Image.open(render_path).convert("RGB").resize((W, H), Image.LANCZOS)
    ref = np.asarray(ref_img).astype(np.float32) / 255.0
    ren = np.asarray(ren_img).astype(np.float32) / 255.0

    s = score(ref, ren, scene_mask())

    blend = Image.blend(ref_img, ren_img, 0.5)
    diff = np.abs(ref - ren).mean(axis=2)
    diff_img = Image.fromarray((np.clip(1 - diff * 2.2, 0, 1) * 255).astype(np.uint8)).convert("RGB")

    panel = Image.new("RGB", (W * 2, H * 3 + 18), (18, 18, 22))
    panel.paste(ref_img, (0, 0))
    panel.paste(ren_img, (W, 0))
    panel.paste(blend, (0, H + 6))
    panel.paste(diff_img, (W, H + 6))
    ov = bbox_overlay(ren_img).resize((W, H), Image.LANCZOS)
    panel.paste(ov, (0, 2 * H + 12))
    panel.paste(ren_img, (W, 2 * H + 12))
    panel.save(os.path.join(OUT, "renders", f"compare_{tag}.png"))

    with open(os.path.join(OUT, "renders", f"score_{tag}.json"), "w", encoding="utf-8") as f:
        json.dump(s, f, ensure_ascii=False, indent=2)
    print(json.dumps(s, ensure_ascii=False, indent=2))
    return s


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None,
         sys.argv[2] if len(sys.argv) > 2 else "v1")
