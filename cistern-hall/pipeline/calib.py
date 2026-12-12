"""Node 3 - camera calibration for the cistern hall.

Emit eight coloured markers at known world points, render them with the preview
project's calibration mode (linear tonemap, no lights), then solve the projection
the engine actually uses (focal length in px + camera height) and write it back.

    python scripts/calib.py emit
    godot --headless --path godot_scene --import
    godot --path godot_scene -- --calib
    python scripts/calib.py solve
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geom
import hall
from gltf_writer import GLTFBuilder, Material, Node

OUT = hall.OUT
PROJ = os.path.join(hall.ROOT, "godot_scene")

MARKERS = [
    # name, world pos, colour
    ("A_bl", (-6.00, 0.10, 0.05), (1.0, 0.0, 0.0)),
    ("B_br", (6.00, 0.10, 0.05), (0.0, 1.0, 0.0)),
    ("C_tl", (-6.00, 3.60, 0.05), (0.0, 0.0, 1.0)),
    ("D_tr", (6.00, 3.60, 0.05), (1.0, 1.0, 0.0)),
    ("E_tc", (0.00, 4.00, 0.05), (0.0, 1.0, 1.0)),
    ("F_bc", (0.00, 0.10, 0.05), (1.0, 0.0, 1.0)),
    ("G_mid", (2.00, 2.20, 6.00), (1.0, 0.5, 0.0)),
    ("H_mid", (-2.00, 1.20, 9.00), (0.5, 0.0, 1.0)),
]

PALETTE = {
    "A_bl": (255, 0, 0), "B_br": (0, 255, 0), "C_tl": (0, 0, 255),
    "D_tr": (255, 255, 0), "E_tc": (0, 255, 255), "F_bc": (255, 0, 255),
    "G_mid": (255, 188, 0), "H_mid": (188, 0, 255),
}
SIZE = 0.26


def emit() -> str:
    b = GLTFBuilder("calib")
    parts = []
    for name, pos, col in MARKERS:
        m = b.add_material(Material(name, base_color=(col[0], col[1], col[2], 1.0),
                                    unlit=True, emissive=(col[0], col[1], col[2]),
                                    emissive_strength=1.0))
        p = geom.box(SIZE, SIZE, SIZE, m).transform(
            geom.trs((pos[0], pos[1] - SIZE / 2, pos[2] - SIZE / 2)))
        parts.append(p)
    mesh = b.add_mesh("markers", parts)
    b.add_node(Node("markers", mesh=mesh))
    path = os.path.join(OUT, "models", "calib.glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    b.save_glb(path)
    shutil_copy = os.path.join(PROJ, "assets", "calib.glb")
    os.makedirs(os.path.dirname(shutil_copy), exist_ok=True)
    with open(path, "rb") as f:
        data = f.read()
    with open(shutil_copy, "wb") as f:
        f.write(data)
    print("wrote", path, "->", shutil_copy)
    return path


def detect(render_path: str) -> dict:
    img = np.asarray(Image.open(render_path).convert("RGB")).astype(np.int16)
    H, W, _ = img.shape
    names = list(PALETTE)
    cols = np.array([PALETTE[n] for n in names], dtype=np.int16)
    # distance to every palette colour, then keep only the winning colour per pixel
    dist = np.stack([np.abs(img - c).sum(axis=2) for c in cols], axis=0)
    best = dist.argmin(axis=0)
    bestd = dist.min(axis=0)
    found = {}
    for i, name in enumerate(names):
        mask = (best == i) & (bestd < 60)
        if int(mask.sum()) < 4:
            continue
        ys, xs = np.nonzero(mask)
        found[name] = (float(xs.mean()), float(ys.mean()), int(mask.sum()))
    return {"size": (W, H), "found": found}


def solve(render_path: str | None = None) -> dict:
    render_path = render_path or os.path.join(PROJ, "calib.png")
    det = detect(render_path)
    W, H = det["size"]
    found = det["found"]
    world = {name: pos for name, pos, _ in MARKERS}

    A, b = [], []
    for name, (_px, py, _n) in found.items():
        x, y, z = world[name]
        d = hall.CAM_DIST - z
        A.append([y / d, -1.0 / d])
        b.append(H / 2 - py)
    sol, *_ = np.linalg.lstsq(np.asarray(A), np.asarray(b), rcond=None)
    f_y, fh = float(sol[0]), float(sol[1])
    cam_h = fh / f_y if f_y else float("nan")

    Ax, bx = [], []
    for name, (px, _py, _n) in found.items():
        x, y, z = world[name]
        d = hall.CAM_DIST - z
        Ax.append([x / d])
        bx.append(px - W / 2)
    fx, *_ = np.linalg.lstsq(np.asarray(Ax), np.asarray(bx), rcond=None)
    f_x = float(fx[0])

    res = {}
    for name, (px, py, _n) in found.items():
        x, y, z = world[name]
        d = hall.CAM_DIST - z
        pred_py = H / 2 - f_y * (y - cam_h) / d
        pred_px = W / 2 + f_x * x / d
        res[name] = [round(px - pred_px, 1), round(py - pred_py, 1)]

    scale = hall.REF_H / H
    f_ref = f_y * scale
    k = hall.CAM_DIST / f_ref
    fov_deg = 2 * np.degrees(np.arctan((H / 2) / f_y))

    out = {
        "render_size": [W, H],
        "markers_found": {n: [round(v[0], 1), round(v[1], 1)] for n, v in found.items()},
        "missing": [n for n, _, _ in MARKERS if n not in found],
        "focal_px": {"x": round(f_x, 2), "y": round(f_y, 2)},
        "camera_height_m": round(cam_h, 4),
        "fov_vertical_deg": round(float(fov_deg), 3),
        "layout": {"k_m_per_px": round(float(k), 6), "camera_height_m": round(cam_h, 4),
                   "fovy_deg": round(float(fov_deg), 3)},
        "max_residual_px": round(max(abs(v[0]) + abs(v[1]) for v in res.values()), 2) if res else None,
        "residuals": res,
        "design": {"k_m_per_px": round(hall.K0, 6), "camera_height_m": hall.CAM_Y,
                   "fovy_deg": hall.FOVY_DEG},
    }
    os.makedirs(os.path.join(OUT, "analysis"), exist_ok=True)
    with open(os.path.join(OUT, "analysis", "calibration.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=2)
    print(json.dumps({kk: out[kk] for kk in
                      ("focal_px", "camera_height_m", "fov_vertical_deg", "layout",
                       "max_residual_px", "missing")}, ensure_ascii=False, indent=2))
    return out


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "emit"
    if cmd == "emit":
        emit()
    else:
        solve(sys.argv[2] if len(sys.argv) > 2 else None)
