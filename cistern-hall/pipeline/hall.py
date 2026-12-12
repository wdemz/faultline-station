"""Node 4/5 - procedural builder for the drowned colonnade (截图 -> 3D 场景).

Layout contract
---------------
Props carry a screen bbox in the 650x276 reference plus a `depth` (metres in
front of the back wall); `px2world` maps that bbox onto the stage under the
calibrated pinhole camera, so a render reproduces the reference composition by
construction. The architectural shell (walls, arcade, vault) is placed in world
coordinates and checked against the same projection.

Camera: eye height 1.55 m, pitch 0, vertical FOV 30 deg, back wall at 16 m.

    python scripts/hall.py            # full 3D    -> out/models/cistern_full3d.glb
    PLATE=1 python scripts/hall.py    # 2.5D plate -> out/models/cistern_2_5d.glb
"""
from __future__ import annotations

import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geom
from gltf_writer import GLTFBuilder, Material, Node, quat_from_euler_xyz

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "out")
TEX = os.path.join(OUT, "textures")
ANALYSIS = os.path.join(OUT, "analysis")
REF_PNG = os.path.join(ROOT, "reference.png")

REF_W, REF_H = 650, 276
HORIZON = REF_H / 2.0
CAM_DIST = 16.0
CAM_Y = 1.55
FOVY_DEG = 30.0
F_PX = (REF_H / 2.0) / math.tan(math.radians(FOVY_DEG / 2.0))
K0 = CAM_DIST / F_PX

PLATE_MODE = os.environ.get("PLATE", "0") == "1"
WATER_Y = 0.0
VAULT_Y = 5.30


def load_calibration() -> None:
    """Adopt the solved projection once calib.py has run (design values until then)."""
    global FOVY_DEG, CAM_Y, F_PX, K0
    p = os.path.join(ANALYSIS, "calibration.json")
    if not os.path.exists(p):
        return
    with open(p, encoding="utf-8") as f:
        cal = json.load(f)
    lay = cal.get("layout", {})
    CAM_Y = float(lay.get("camera_height_m", CAM_Y))
    FOVY_DEG = float(lay.get("fovy_deg", FOVY_DEG))
    F_PX = (REF_H / 2.0) / math.tan(math.radians(FOVY_DEG / 2.0))
    K0 = CAM_DIST / F_PX


# ---------------------------------------------------------------- projection
def mpp(z: float) -> float:
    return (CAM_DIST - z) / F_PX


def X(px: float, z: float = 0.0) -> float:
    return (px - REF_W / 2.0) * mpp(z)


def Y(py: float, z: float = 0.0) -> float:
    return CAM_Y - (py - HORIZON) * mpp(z)


def bbox_to_world(bbox, z: float):
    x0, y0, x1, y1 = bbox
    k = mpp(z)
    return ((x0 + x1) / 2 - REF_W / 2) * k, CAM_Y - (y1 - HORIZON) * k, (x1 - x0) * k, (y1 - y0) * k


def wall_frame(o, direction) -> np.ndarray:
    """4x4 matrix: local +x runs along `direction`, +y up, +z along the normal."""
    d = np.asarray(direction, float)
    d = d / np.linalg.norm(d)
    ux, uz = float(d[0]), float(d[1])
    M = np.eye(4)
    M[:3, 0] = [ux, 0.0, uz]
    M[:3, 1] = [0.0, 1.0, 0.0]
    M[:3, 2] = [-uz, 0.0, ux]
    M[:3, 3] = [float(o[0]), 0.0, float(o[1])]
    return M


# ---------------------------------------------------------------- scene bag
class Scene:
    def __init__(self, name: str = "cistern") -> None:
        self.b = GLTFBuilder(name)
        self.mats: dict[str, int] = {}
        self.stats: dict[str, int] = {}

    def mat(self, name: str, **kw) -> int:
        if name in self.mats:
            return self.mats[name]
        tex = kw.pop("texture", None)
        if tex:
            path = tex if os.path.isabs(tex) else os.path.join(TEX, f"{tex}.png")
            if not os.path.exists(path):
                raise FileNotFoundError(f"texture missing: {path} (run scripts/textures.py)")
            self.b.add_texture(path)
            kw["texture"] = path
        self.mats[name] = self.b.add_material(Material(name, **kw))
        return self.mats[name]

    def add(self, name: str, parts, position=(0, 0, 0), rotation=(0, 0, 0),
            scale=(1, 1, 1), extras: dict | None = None) -> None:
        merged = geom.merge(parts)
        mesh = self.b.add_mesh(name, merged)
        self.b.add_node(Node(name, translation=position,
                             rotation=quat_from_euler_xyz(*rotation),
                             scale=scale, mesh=mesh, extras=extras))
        self.stats[name] = sum(p.tri_count() for p in merged)


def mirror_y(part: geom.Part) -> geom.Part:
    M = geom.trs((0, 0, 0), (0, 0, 0), (1, -1, 1))
    p = part.transform(M)
    idx = p.indices.reshape(-1, 3)[:, ::-1].reshape(-1)
    # anything that was below the waterline would mirror *up* through the surface
    pos = p.positions.copy()
    pos[:, 1] = np.minimum(pos[:, 1], 0.0)
    return geom.Part(pos, -p.normals, p.uvs, idx, p.material)


# ---------------------------------------------------------------- materials
def make_materials(s: Scene) -> dict[str, int]:
    m: dict[str, int] = {}
    m["marble"] = s.mat("marble", texture="marble_light", roughness=0.52,
                        base_color=(0.98, 0.95, 0.88, 1.0))
    m["marble_far"] = s.mat("marble_far", texture="marble_grey", roughness=0.64,
                            base_color=(0.92, 0.88, 0.82, 1.0))
    m["stone"] = s.mat("stone", texture="stone_dark", roughness=0.92,
                       base_color=(0.78, 0.75, 0.70, 1.0))
    m["stone_deep"] = s.mat("stone_deep", texture="stone_dark", roughness=0.96,
                            base_color=(0.13, 0.125, 0.115, 1.0))
    m["silhouette"] = s.mat("silhouette", texture="stone_dark", unlit=True,
                            base_color=(0.075, 0.072, 0.068, 1.0))
    m["back_stone"] = s.mat("back_stone", texture="stone_dark", roughness=0.95,
                            base_color=(0.34, 0.30, 0.25, 1.0))
    m["bronze"] = s.mat("bronze", roughness=0.34, metallic=1.0,
                        base_color=(0.50, 0.34, 0.16, 1.0))
    m["bronze_dark"] = s.mat("bronze_dark", roughness=0.5, metallic=1.0,
                             base_color=(0.22, 0.15, 0.07, 1.0))
    m["iron"] = s.mat("iron", roughness=0.62, metallic=0.8,
                      base_color=(0.16, 0.15, 0.14, 1.0))
    m["water"] = s.mat("water", texture="water", roughness=0.12, metallic=0.82,
                       base_color=(0.26, 0.32, 0.34, 0.80), alpha_mode="BLEND")
    m["window"] = s.mat("window", texture="window_light", unlit=True,
                        base_color=(1.30, 1.18, 0.95, 1.0),
                        alpha_mode="MASK", alpha_cutoff=0.3,
                        double_sided=True)
    m["beam"] = s.mat("beam", texture="beam", unlit=True,
                      base_color=(0.95, 0.86, 0.70, 0.15),
                      alpha_mode="BLEND", double_sided=True)
    m["beam_soft"] = s.mat("beam_soft", texture="beam", unlit=True,
                           base_color=(0.80, 0.72, 0.58, 0.09),
                           alpha_mode="BLEND", double_sided=True)
    m["haze"] = s.mat("haze", texture="mist", unlit=True,
                      base_color=(1.05, 0.92, 0.70, 0.42),
                      alpha_mode="BLEND", double_sided=True)
    m["mist"] = s.mat("mist", texture="mist", unlit=True,
                      base_color=(0.62, 0.58, 0.50, 0.16),
                      alpha_mode="BLEND", double_sided=True)
    m["petal"] = s.mat("petal", texture="petal", roughness=0.9,
                       alpha_mode="MASK", alpha_cutoff=0.4, double_sided=True,
                       base_color=(1.30, 1.26, 1.15, 1.0))
    if os.environ.get("FX", "1") == "0":       # debug: kill all additive cards
        for nm in ("beam", "beam_soft", "haze", "mist"):
            s.mats.pop(nm, None)
        m["beam"] = s.mat("beam", unlit=True, base_color=(0, 0, 0, 0.0), alpha_mode="BLEND")
        m["beam_soft"] = m["beam"]
        m["haze"] = s.mat("haze", unlit=True, base_color=(0, 0, 0, 0.0), alpha_mode="BLEND")
        m["mist"] = s.mat("mist", unlit=True, base_color=(0, 0, 0, 0.0), alpha_mode="BLEND")
    m["plate"] = (s.mat("plate", texture=os.path.join(ANALYSIS, "plate.png"), unlit=True)
                  if PLATE_MODE else -1)
    m["refl_marble"] = s.mat("refl_marble", texture="marble_light", unlit=True,
                             base_color=(0.13, 0.135, 0.14, 1.0))
    m["refl_stone"] = s.mat("refl_stone", texture="stone_dark", unlit=True,
                            base_color=(0.05, 0.05, 0.055, 1.0))
    m["refl_bronze"] = s.mat("refl_bronze", unlit=True,
                             base_color=(0.07, 0.05, 0.025, 1.0))
    return m


# ---------------------------------------------------------------- primitives
def uv_scale(part: geom.Part, su: float, sv: float) -> geom.Part:
    return part.scale_uv(su, sv)


def column(R: float, H: float, mat_shaft: int, mat_cap: int, mat_plinth: int,
           mat_band: int, seg: int = 24, ornate: bool = True) -> list:
    """Slender classical column: stepped plinth, torus base, shaft, collar, capital."""
    p = []
    p.append(geom.place(geom.box(R * 2.45, 0.24, R * 2.45, mat_plinth,
                                 uv_w=R * 2.45 / 1.4, uv_h=0.2, uv_d=R * 2.45 / 1.4),
                        (0, -0.60, 0)))
    p.append(geom.place(geom.box(R * 2.05, 0.18, R * 2.05, mat_plinth,
                                 uv_w=R * 2.05 / 1.4, uv_h=0.15, uv_d=R * 2.05 / 1.4),
                        (0, -0.36, 0)))
    p.append(geom.place(geom.box(R * 1.78, 0.12, R * 1.78, mat_cap,
                                 uv_w=R * 1.78 / 1.4, uv_h=0.1, uv_d=R * 1.78 / 1.4),
                        (0, -0.18, 0)))
    base = geom.lathe([(R * 1.34, 0.0), (R * 1.38, 0.03), (R * 1.20, 0.07),
                       (R * 0.95, 0.10), (R * 0.82, 0.13), (R * 0.78, 0.17)],
                      seg, mat_cap)
    p.append(geom.place(uv_scale(base, 1.0, 0.3), (0, -0.03, 0)))
    shaft_h = H * 0.80
    sh = geom.cylinder(R * 0.78, shaft_h, seg, mat_shaft, caps=False, r_top=R * 0.73)
    p.append(geom.place(uv_scale(sh, 2 * math.pi * R / 1.5, shaft_h / 1.5), (0, 0.15, 0)))
    cy = 0.15 + shaft_h * 0.30
    collar = geom.lathe([(R * 0.75, 0.0), (R * 0.86, 0.03), (R * 0.82, 0.07),
                         (R * 0.88, 0.12), (R * 0.80, 0.17), (R * 0.77, 0.21)],
                        seg, mat_band)
    p.append(geom.place(uv_scale(collar, 2 * math.pi * R / 1.0, 0.3), (0, cy, 0)))
    if ornate:
        for k in range(7):
            a = 2 * math.pi * k / 7 + 0.4
            bx, bz = math.cos(a) * R * 0.65, math.sin(a) * R * 0.65
            p.append(geom.place(geom.box(R * 0.10, 0.15, R * 0.10, mat_band),
                                (bx, cy - 0.02, bz), rot=(0, -a, 0)))
        # coral-like carved knobs climbing the lower shaft
        for k in range(5):
            t = k / 4.0
            a = 2.4 + t * 3.4
            p.append(geom.place(geom.box(R * 0.09, 0.26, R * 0.09, mat_band),
                                (math.cos(a) * R * 0.62, 0.30 + t * 0.95, math.sin(a) * R * 0.62),
                                rot=(0.3 * math.sin(a), -a, 0.2 * math.cos(a))))
    cap_y = 0.15 + shaft_h
    ech = geom.lathe([(R * 0.75, 0.0), (R * 0.82, 0.05), (R * 0.95, 0.12),
                      (R * 1.10, 0.22), (R * 1.18, 0.30)], seg, mat_cap)
    p.append(geom.place(uv_scale(ech, 2 * math.pi * R / 1.1, 0.3), (0, cap_y, 0)))
    for k in range(8):
        a = 2 * math.pi * k / 8
        bx, bz = math.cos(a) * R * 0.98, math.sin(a) * R * 0.98
        p.append(geom.place(geom.box(R * 0.20, 0.24, R * 0.14, mat_cap,
                                     uv_w=0.2, uv_h=0.18, uv_d=0.18),
                            (bx, cap_y + 0.01, bz), rot=(0.12, -a, 0)))
    p.append(geom.place(geom.box(R * 2.36, 0.10, R * 2.36, mat_band,
                                 uv_w=R * 2.0 / 1.2, uv_h=0.08, uv_d=R * 2.0 / 1.2),
                        (0, cap_y + 0.30, 0)))
    return p


def arch_ribbon(p0, p1, rise: float, width: float, mat: int, seg: int = 20,
                depth: float = 0.22) -> list:
    p0 = np.asarray(p0, float)
    p1 = np.asarray(p1, float)
    span = p1 - p0
    span[1] = 0.0
    L = float(np.linalg.norm(span))
    if L < 1e-6:
        return []
    u = span / L
    up = np.array([0.0, 1.0, 0.0])
    nrm = np.cross(u, up)
    nrm /= np.linalg.norm(nrm) + 1e-9
    bot, top = [], []
    for i in range(seg + 1):
        t = i / seg
        base = p0 + span * t
        h = rise * math.sin(math.pi * t) ** 0.80
        bot.append(base + up * h)
        top.append(base + up * (h + width))
    parts = []
    for i in range(seg):
        for off in (0.0, -depth):
            a, bb, c, d = bot[i], bot[i + 1], top[i + 1], top[i]
            if off:
                a, bb, c, d = a - nrm * depth, bb - nrm * depth, c - nrm * depth, d - nrm * depth
            parts.append(geom.quad(tuple(a), tuple(bb), tuple(c), tuple(d), mat,
                                   uv=[(i / seg * L / 1.2, 1), ((i + 1) / seg * L / 1.2, 1),
                                       ((i + 1) / seg * L / 1.2, 0), (i / seg * L / 1.2, 0)]))
    return parts


def beam_quad(a, b, w0: float, w1: float, mat: int) -> geom.Part:
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    d = b - a
    side = np.cross(d, np.array([0.0, 1.0, 0.0]))
    ln = np.linalg.norm(side)
    side = side / ln if ln > 1e-6 else np.array([1.0, 0.0, 0.0])
    return geom.quad(tuple(a - side * w0 / 2), tuple(a + side * w0 / 2),
                     tuple(b + side * w1 / 2), tuple(b - side * w1 / 2), mat,
                     uv=[(0, 0), (1, 0), (1, 1), (0, 1)])


# ---------------------------------------------------------------- shell
def build_back(s: Scene, m, spec) -> None:
    """Far wall: dark piers either side, warm apse glow in the middle."""
    y_top = WATER_Y + 5.6
    # dark wall slab (behind everything)
    wall = geom.quad((-16, WATER_Y - 0.8, 0.10), (16, WATER_Y - 0.8, 0.10),
                     (16, y_top, 0.10), (-16, y_top, 0.10), m["back_stone"],
                     uv=[(0, 1), (14, 1), (14, 0), (0, 0)])
    s.add("back_wall", [wall], extras={"role": "background"})

    # warm apse glow: three big soft cards, brightest at the centre-right
    for i, (cx_px, w, h, y, a) in enumerate([(388, 14.0, 6.0, 0.0, 0.55),
                                             (398, 8.5, 5.0, 0.1, 0.95),
                                             (344, 5.5, 3.8, 0.0, 0.5),
                                             (452, 6.0, 4.2, 0.0, 0.45)]):
        cx = X(cx_px, 0.2)
        q = geom.quad((cx - w / 2, y, 0.22), (cx + w / 2, y, 0.22),
                      (cx + w / 2, y + h, 0.22), (cx - w / 2, y + h, 0.22),
                      m["haze"], uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
        s.add(f"apse_glow_{i}", [q], extras={"role": "backdrop"})

    # two arched lit bays (windows into the far chapel)
    for i, (cx_px, w, h) in enumerate([(392, 2.3, 3.5), (452, 1.9, 3.0)]):
        cx = X(cx_px, 0.18)
        q = geom.quad((cx - w / 2, WATER_Y + 0.25, 0.18), (cx + w / 2, WATER_Y + 0.25, 0.18),
                      (cx + w / 2, WATER_Y + 0.25 + h, 0.18),
                      (cx - w / 2, WATER_Y + 0.25 + h, 0.18),
                      m["window"], uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
        s.add(f"back_bay_{i}", [q], extras={"role": "window"})
        ring = geom.place(geom.box(w * 1.16, 0.10, 0.34, m["stone"], uv_w=0.5, uv_h=0.1),
                          (cx, WATER_Y + 0.25 + h, 0.14))
        s.add(f"back_bay_frame_{i}", [ring], extras={"role": "architecture"})

    # distant haze band hugging the water at the far end
    band = geom.quad((-9, WATER_Y + 0.02, 1.4), (9, WATER_Y + 0.02, 1.4),
                     (9, WATER_Y + 1.9, 1.4), (-9, WATER_Y + 1.9, 1.4),
                     m["haze"], uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
    s.add("water_haze", [band], extras={"role": "fx"})

    # background arcade: a row of arches seen against the haze
    arches = []
    zz = 0.55
    span = 2.55
    for i in range(-4, 5):
        a = (i * span, WATER_Y + 2.35, zz)
        b = ((i + 1) * span, WATER_Y + 2.35, zz)
        arches += arch_ribbon(a, b, 1.05, 0.22, m["marble_far"], seg=14, depth=0.20)
    s.add("back_arcade", arches, extras={"role": "arcade"})


def build_side_wall(s: Scene, m, spec) -> None:
    """Aisle wall on the left, rising away from the camera at ~25 deg.

    Carries two tall lancets (the key light) and the votive niche with a statue.
    """
    O = (-5.90, 12.60)
    D = (0.44, -0.90)
    M = wall_frame(O, D)
    L = 7.6
    y_top = WATER_Y + 5.45

    def onwall(part):
        return part.transform(M)

    # wall slab
    wall = geom.quad((0, WATER_Y - 0.9, -0.16), (L, WATER_Y - 0.9, -0.16),
                     (L, y_top, -0.16), (0, y_top, -0.16), m["stone_deep"],
                     uv=[(0, 1), (L / 1.2, 1), (L / 1.2, 0), (0, 0)])
    s.add("left_wall", [onwall(wall)], extras={"role": "background"})

    # corner pilaster that ends the bay
    pil = geom.box(0.55, y_top - WATER_Y, 0.45, m["stone"],
                   uv_w=0.5, uv_h=4.0, uv_d=0.4)
    s.add("left_wall_pilaster", [onwall(geom.place(pil, (L - 0.1, WATER_Y - 0.2, 0.05)))],
          extras={"role": "structure"})

    # two lancets + stone frames
    for i, (u, w, sill, top) in enumerate([(5.30, 0.95, 1.25, 4.30),
                                           (3.05, 0.85, 1.35, 4.05)]):
        q = geom.quad((u - w / 2, sill, 0.03), (u + w / 2, sill, 0.03),
                      (u + w / 2, top, 0.03), (u - w / 2, top, 0.03),
                      m["window"], uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
        s.add(f"window_left_{i}", [onwall(q)], extras={"role": "window", "u": u})
        fr = []
        for side in (-1, 1):
            fr.append(geom.place(geom.box(w * 0.16, top - sill + 0.24, 0.20, m["stone"],
                                          uv_w=0.12, uv_h=2.0, uv_d=0.2),
                                 (u + side * (w / 2 + w * 0.08), sill - 0.12, 0.06)))
        fr.append(geom.place(geom.box(w * 1.34, 0.16, 0.24, m["stone"],
                                      uv_w=0.4, uv_h=0.15, uv_d=0.2),
                             (u, sill - 0.14, 0.06)))
        s.add(f"window_frame_{i}", [onwall(p) for p in fr], extras={"role": "architecture"})

    # votive niche + statue, lower and nearer than the windows
    nu, nsill, nh = 2.05, 1.05, 1.55
    back = geom.box(0.90, nh, 0.36, m["stone_deep"], uv_w=0.6, uv_h=1.4, uv_d=0.3)
    s.add("statue_niche", [onwall(geom.place(back, (nu, nsill, -0.02)))],
          extras={"role": "decor"})
    hood = geom.place(geom.box(1.10, 0.10, 0.46, m["stone"], uv_w=0.6, uv_h=0.1),
                      (nu, nsill + nh, 0.02))
    body = geom.lathe([(0.13, 0.0), (0.15, 0.22), (0.12, 0.68), (0.10, 0.86), (0.0, 0.90)],
                      14, m["marble"])
    body = geom.place(body, (nu, nsill + 0.04, 0.10))
    head = geom.lathe([(0.0, 0.0), (0.062, 0.01), (0.068, 0.07), (0.04, 0.12), (0.0, 0.13)],
                      12, m["marble"])
    head = geom.place(head, (nu, nsill + 0.86, 0.10))
    s.add("statue", [onwall(hood), onwall(body), onwall(head)], extras={"role": "decor"})


def build_vault(s: Scene, m, spec) -> None:
    y = VAULT_Y
    q = geom.quad((-15, y, 3.2), (15, y, 3.2), (15, y, -0.4), (-15, y, -0.4),
                  m["stone_deep"], uv=[(0, 0), (12, 0), (12, 3), (0, 3)])
    s.add("vault_crown", [q], extras={"role": "ceiling"})
    ribs = []
    for zz in (0.2, 1.6, 3.0):
        for xc in (-4.5, 0.5, 5.5):
            ribs.append(geom.place(geom.box(0.30, 0.22, 0.34, m["stone_deep"]), (xc, y - 0.2, zz)))
    s.add("vault_ribs", ribs, extras={"role": "ceiling"})


def build_arcade(s: Scene, m, spec) -> None:
    cols = [x for x in spec["assets"] if x["category"] == "column"]
    cols.sort(key=lambda x: -x["depth"])
    for i in range(len(cols) - 1):
        a, b = cols[i], cols[i + 1]
        ca, _ya, _wa, _ha = bbox_to_world(a["bbox_px"], a["depth"])
        cb, _yb2, _wb, _hb = bbox_to_world(b["bbox_px"], b["depth"])
        ha_h = float(a.get("height_m") or 3.4)
        hb_h = float(b.get("height_m") or 3.4)
        pa = (ca, WATER_Y + ha_h * 0.99, a["depth"])
        pb = (cb, WATER_Y + hb_h * 0.99, b["depth"])
        dist = math.hypot(pb[0] - pa[0], pb[2] - pa[2])
        if dist < 0.4:
            continue
        rib = arch_ribbon(pa, pb, 0.46 * dist, 0.26, m["marble_far"], seg=16)
        s.add(f"arch_{i:02d}", rib, extras={"role": "arcade"})


# ---------------------------------------------------------------- props
def build_water(s: Scene, m, spec) -> None:
    q = geom.quad((-16, WATER_Y, 15.8), (16, WATER_Y, 15.8),
                  (16, WATER_Y, -1.2), (-16, WATER_Y, -1.2), m["water"],
                  uv=[(0, 0), (12, 0), (12, 8), (0, 8)])
    s.add("water_pool", [q], extras={"role": "surface"})


def build_pier(s: Scene, m, spec, aid: str) -> None:
    a = next(x for x in spec["assets"] if x["id"] == aid)
    cx, yb, bw, bh = bbox_to_world(a["bbox_px"], a["depth"])
    z = a["depth"]
    w = max(bw, 0.62)
    y_bot = yb - 0.5
    h = max(bh, 2.6) + 0.5
    parts = [
        geom.place(geom.box(w * 1.35, 0.40, w * 1.35, m["silhouette"],
                            uv_w=0.9, uv_h=0.35, uv_d=0.9), (0, y_bot, 0)),
        geom.place(geom.box(w, h - 0.40, w * 0.92, m["silhouette"],
                            uv_w=w / 1.3, uv_h=h / 1.3, uv_d=w / 1.3), (0, y_bot + 0.40, 0)),
        geom.place(geom.box(w * 1.10, 0.16, w * 1.02, m["silhouette"],
                            uv_w=0.5, uv_h=0.14), (0, y_bot + h - 1.10, 0)),
    ]
    s.add(aid, parts, position=(cx, 0, z), extras={"role": "pier", "depth": z})
    s.add(aid + "_refl", [mirror_y(p.with_material(m["refl_stone"])) for p in parts],
          position=(cx, 0, z), extras={"role": "reflection"})


def build_column(s: Scene, m, spec, aid: str) -> None:
    a = next(x for x in spec["assets"] if x["id"] == aid)
    cx, yb, bw, bh = bbox_to_world(a["bbox_px"], a["depth"])
    z = a["depth"]
    R = float(a.get("radius_m") or bw / 2.0)
    H = float(a.get("height_m") or bh)
    mat_s = m["marble"] if a.get("tone", "light") == "light" else m["marble_far"]
    parts = column(R, H, mat_s, m["marble"], m["stone_deep"], m["marble_far"],
                   ornate=bool(a.get("ornate", True)))
    s.add(aid, parts, position=(cx, 0, z),
          extras={"role": "column", "depth": z, "height": round(H, 3), "radius": round(R, 3)})
    s.add(aid + "_refl",
          [mirror_y(p).with_material(m["refl_marble"]) for p in parts],
          position=(cx, 0, z), extras={"role": "reflection"})


def build_bell(s: Scene, m, spec) -> None:
    a = next(x for x in spec["assets"] if x["id"] == "bell")
    cx, yb, bw, bh = bbox_to_world(a["bbox_px"], a["depth"])
    z = a["depth"]
    R = bw * 0.50
    H = bh
    prof = [(R * 0.18, H * 1.00), (R * 0.22, H * 0.96), (R * 0.28, H * 0.86),
            (R * 0.33, H * 0.72), (R * 0.38, H * 0.55), (R * 0.46, H * 0.36),
            (R * 0.64, H * 0.18), (R * 0.82, H * 0.06), (R * 0.88, H * 0.00)]
    body = geom.lathe(prof, 24, m["bronze"])
    parts = [uv_scale(body, 1.8, 1.6)]
    rim = geom.lathe([(R * 0.88, 0.0), (R * 0.92, 0.02), (R * 0.90, 0.05),
                      (R * 0.82, 0.05), (R * 0.78, 0.02)], 24, m["bronze_dark"])
    parts.append(rim)
    parts.append(geom.place(geom.cylinder(R * 0.28, 0.05, 16, m["bronze_dark"]),
                            (0, H * 0.99, 0)))
    parts.append(geom.place(geom.lathe([(0.0, 0.0), (R * 0.10, 0.0), (R * 0.08, H * 0.10),
                                        (0.0, H * 0.12)], 10, m["bronze_dark"]),
                            (0, H * 0.04, 0)))
    # hang off a tilted axis: the reference bell swings out from the chain
    tilt = math.radians(-7.0)
    parts = [geom.place(p, (cx, yb + H, z), rot=(0, 0, tilt), anchor=(0, H, 0)) for p in parts]
    s.add("bell", parts, extras={"role": "prop", "depth": z})
    s.add("bell_refl", [mirror_y(p.with_material(m["refl_bronze"])) for p in parts],
          extras={"role": "reflection"})


def build_chain(s: Scene, m, spec) -> None:
    a = next(x for x in spec["assets"] if x["id"] == "bell_chain")
    cx, yb, bw, bh = bbox_to_world(a["bbox_px"], a["depth"])
    z = a["depth"]
    n = 13
    parts = []
    for i in range(n):
        t = i / (n - 1)
        y = yb + bh * (1.0 - t) - 0.02
        x = cx + 0.30 * (1.0 - t) ** 1.4
        if i % 2 == 0:
            p = geom.place(geom.cylinder(0.018, 0.075, 8, m["iron"]), (x, y, z),
                           rot=(0, 0, math.pi / 2))
        else:
            p = geom.place(geom.cylinder(0.016, 0.065, 8, m["iron"]), (x, y, z),
                           rot=(0, math.pi / 2, 0))
        parts.append(p)
    s.add("bell_chain", parts, extras={"role": "prop"})


def build_altar(s: Scene, m, spec) -> None:
    a = next(x for x in spec["assets"] if x["id"] == "altar_plinth")
    cx, yb, bw, bh = bbox_to_world(a["bbox_px"], a["depth"])
    z = a["depth"]
    parts = [
        geom.place(geom.box(bw * 1.15, 0.13, bw * 0.85, m["stone_deep"],
                            uv_w=bw / 1.1, uv_h=0.12, uv_d=bw / 1.1), (cx, yb - 0.09, z)),
        geom.place(geom.box(bw, bh * 0.80, bw * 0.74, m["stone"],
                            uv_w=bw / 1.0, uv_h=bh * 0.8, uv_d=bw / 1.0),
                   (cx, yb + 0.04, z)),
        geom.place(geom.box(bw * 1.08, 0.08, bw * 0.82, m["stone_deep"],
                            uv_w=0.7, uv_h=0.08, uv_d=0.7), (cx, yb + 0.04 + bh * 0.80, z)),
    ]
    s.add("altar_plinth", parts, extras={"role": "prop", "depth": z})
    s.add("altar_plinth_refl", [mirror_y(p.with_material(m["refl_stone"])) for p in parts],
          extras={"role": "reflection"})


def build_light_shafts(s: Scene, m, spec) -> None:
    shafts = [
        ((-3.62, 4.20, 6.35), (-0.20, 0.02, 10.3), 0.55, 3.2, "beam"),
        ((-3.75, 4.00, 6.60), (0.95, 0.02, 11.6), 0.40, 2.6, "beam_soft"),
        ((-4.55, 3.95, 9.30), (-0.60, 0.02, 13.4), 0.40, 2.8, "beam_soft"),
        ((-3.45, 3.60, 6.20), (0.10, 0.02, 8.4), 0.34, 2.2, "beam_soft"),
        ((3.90, 4.10, 2.10), (4.60, 0.02, 5.60), 0.45, 1.8, "beam_soft"),
    ]
    parts = []
    for a, b, w0, w1, mat in shafts:
        parts.append(beam_quad(a, b, w0, w1, m[mat]))
    s.add("light_shafts", parts, extras={"role": "fx"})


def build_mist(s: Scene, m, spec) -> None:
    a = next(x for x in spec["assets"] if x["id"] == "mist_low")
    cx, yb, bw, bh = bbox_to_world(a["bbox_px"], a["depth"])
    z = a["depth"]
    parts = []
    for dz, dx, sc, hh in ((0.0, 0.0, 1.0, 0.9), (2.2, -1.0, 1.4, 1.2), (4.6, 0.8, 2.0, 1.5)):
        w = bw * sc
        q = geom.quad((cx - w / 2 + dx, WATER_Y + 0.04, z + dz),
                      (cx + w / 2 + dx, WATER_Y + 0.04, z + dz),
                      (cx + w / 2 + dx, WATER_Y + hh * 1.6, z + dz),
                      (cx - w / 2 + dx, WATER_Y + hh * 1.6, z + dz),
                      m["mist"], uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
        parts.append(q)
    s.add("mist_low", parts, extras={"role": "fx"})


def build_petals(s: Scene, m, spec) -> None:
    a = next(x for x in spec["assets"] if x["id"] == "petals")
    x0, y0, x1, y1 = a["bbox_px"]
    rng = np.random.default_rng(11)
    parts = []
    for _ in range(52):
        px = rng.uniform(x0, x1)
        py = rng.uniform(y0, y1)
        z = float(np.clip(0.5 + (py - y0) / max(1.0, (y1 - y0)) * 9.0, 0.4, 13.0))
        wx = X(px, z)
        sz = rng.uniform(0.045, 0.115)
        q = geom.billboard(sz, sz * 0.9, m["petal"], anchor="centre")
        parts.append(geom.place(q, (wx, WATER_Y + 0.016, z),
                                rot=(-math.pi / 2 + rng.uniform(-0.1, 0.1), 0,
                                     rng.uniform(0, math.pi * 2))))
    s.add("petals", parts, extras={"role": "decor"})


def build_plate(s: Scene, m, spec) -> None:
    yb = CAM_Y - HORIZON * K0
    yt = CAM_Y + (REF_H - HORIZON) * K0
    x0, x1 = -REF_W / 2 * K0, REF_W / 2 * K0
    q = geom.quad((x0, yb, 0.0), (x1, yb, 0.0), (x1, yt, 0.0), (x0, yt, 0.0),
                  m["plate"], uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
    s.add("backdrop_plate", [q], extras={"role": "backdrop"})


# ---------------------------------------------------------------- lights
def hexc(h: str):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


def write_lights(spec: dict) -> dict:
    L = spec["lighting"]
    atm = L["atmosphere"]
    lights = {
        "camera": {"position": [0.0, CAM_Y, CAM_DIST],
                   "look_at": [0.0, CAM_Y, 0.0],
                   "fov": round(FOVY_DEG, 4), "near": 0.05, "far": 90.0},
        "environment": {"ambient_color": [0.52, 0.48, 0.42],
                        "ambient_energy": float(atm.get("ambient", 0.9)),
                        "ambient_darken": 0.0,
                        "background": [0.02, 0.02, 0.022],
                        "exposure": float(atm.get("exposure", 1.0)),
                        "ssao": True, "glow": True, "contrast": 1.04,
                        "glow_intensity": float(atm.get("glow_intensity", 0.6)),
                        "fog": atm.get("fog", {"enabled": True}),
                        "saturation": float(atm.get("saturation", 0.88))},
        "key": {"type": "directional",
                "direction_vector": L["key"]["direction_vector"],
                "color": hexc(L["key"]["color"]),
                "energy": float(L["key"]["intensity"]),
                "shadow": bool(L["key"].get("shadows", True))},
        "spots": [],
        "points": [],
    }
    for i, sp in enumerate(L.get("spots", [])):
        lights["spots"].append({
            "id": sp.get("id", f"spot{i}"),
            "position": [round(X(sp["position_px"][0], sp["depth"]), 3),
                         round(Y(sp["position_px"][1], sp["depth"]), 3), sp["depth"]],
            "target": [round(v, 3) for v in sp["target"]],
            "color": hexc(sp["color"]),
            "energy": float(sp["energy"]), "angle": float(sp["angle"]),
            "range": float(sp.get("range", 14.0)),
            "shadow": bool(sp.get("shadows", False))})
    for pl in L.get("point_lamps", []):
        aid = pl["id"]
        asset = next(a for a in spec["assets"] if a["id"] == aid)
        px, py = pl["position_px"]
        lights["points"].append({
            "id": aid,
            "position": [round(X(px, asset["depth"]), 3),
                         round(Y(py, asset["depth"]), 3), asset["depth"]],
            "color": hexc(pl["color"]), "energy": float(pl["intensity"]),
            "range": float(pl["range_m"]), "shadow": bool(pl["shadows"])})
    with open(os.path.join(ANALYSIS, "lights.json"), "w", encoding="utf-8") as f:
        json.dump(lights, f, ensure_ascii=False, indent=2)
    if PLATE_MODE:
        # the plate is an unlit photograph of the reference: keep it 1:1, so the
        # preview uses linear tonemap at exposure 1 and no fog wash
        lights["environment"]["tonemap"] = "linear"
        lights["environment"]["exposure"] = float(atm.get("exposure_plate", 1.0))
        lights["environment"]["fog"] = {"enabled": False}
        lights["environment"]["vignette"] = 0.0
        with open(os.path.join(ANALYSIS, "lights.json"), "w", encoding="utf-8") as f:
            json.dump(lights, f, ensure_ascii=False, indent=2)
    return lights


# ---------------------------------------------------------------- main
def build(spec_path: str | None = None) -> dict:
    spec_path = spec_path or os.path.join(ANALYSIS, "scene_analysis.json")
    with open(spec_path, encoding="utf-8") as f:
        spec = json.load(f)
    load_calibration()

    s = Scene()
    m = make_materials(s)

    if PLATE_MODE:
        # 2.5D set: the reference itself is the shell; only props that read as
        # separate objects are modelled (their painted twins stay in the plate).
        build_plate(s, m, spec)
        build_light_shafts(s, m, spec)
        build_mist(s, m, spec)
        build_petals(s, m, spec)
    else:
        build_back(s, m, spec)
        if os.environ.get("SW", "1") != "0":
            build_side_wall(s, m, spec)
        build_vault(s, m, spec)
        for c in [a for a in spec["assets"] if a["category"] == "column"]:
            build_column(s, m, spec, c["id"])
        build_water(s, m, spec)
        build_pier(s, m, spec, "fg_pier_left")
        build_pier(s, m, spec, "fg_pier_right")
        build_bell(s, m, spec)
        build_chain(s, m, spec)
        build_altar(s, m, spec)
        build_light_shafts(s, m, spec)
        build_mist(s, m, spec)
        build_petals(s, m, spec)

    os.makedirs(os.path.join(OUT, "models"), exist_ok=True)
    name = "cistern_2_5d.glb" if PLATE_MODE else "cistern_full3d.glb"
    glb = s.b.save_glb(os.path.join(OUT, "models", name))

    stats = s.b.stats()
    per_asset = dict(sorted(s.stats.items(), key=lambda kv: -kv[1]))
    report = {
        "glb": glb,
        "totals": stats,
        "per_asset_tris": per_asset,
        "camera": {"dist": CAM_DIST, "height": round(CAM_Y, 4), "fovy_deg": FOVY_DEG,
                   "horizon_py": HORIZON, "mpp_wall": round(K0, 6),
                   "focal_px": round(F_PX, 2)},
        "budget": {"scene_limit": 300000, "asset_limit": 20000,
                   "scene_ok": stats["triangles"] <= 300000,
                   "assets_ok": all(v <= 20000 for v in per_asset.values())},
        "asset_count": len(per_asset),
        "variant": "2_5d" if PLATE_MODE else "full3d",
    }
    tag = "build_report_2_5d.json" if PLATE_MODE else "build_report_full3d.json"
    for fn in (tag, "build_report.json"):
        with open(os.path.join(ANALYSIS, fn), "w", encoding="utf-8") as f:
            json.dump(report, f, ensure_ascii=False, indent=2)

    write_lights(spec)

    print(json.dumps(stats, ensure_ascii=False))
    print("camera", report["camera"])
    for k, v in per_asset.items():
        print(f"  {k:26s} {v:5d}")
    return report


if __name__ == "__main__":
    build()
