"""Procedural primitives: boxes, planes, extruded profiles, lathes, billboards.

Every builder returns a `Part` (positions/normals/uvs/indices + material slot)
in a local frame; `Part.transform()` bakes a 4x4 matrix.
"""
from __future__ import annotations

import math
from dataclasses import dataclass
from typing import Iterable, List, Sequence, Tuple

import numpy as np


def trs(t=(0, 0, 0), r=(0, 0, 0), s=(1, 1, 1)) -> np.ndarray:
    """Translation * Rotation(XYZ euler, radians) * Scale."""
    tx, ty, tz = t
    rx, ry, rz = r
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]], dtype=np.float64)
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], dtype=np.float64)
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]], dtype=np.float64)
    R = Rz @ Ry @ Rx
    S = np.diag([s[0], s[1], s[2]])
    M = np.eye(4)
    M[:3, :3] = R @ S
    M[:3, 3] = (tx, ty, tz)
    return M


@dataclass
class Part:
    positions: np.ndarray
    normals: np.ndarray
    uvs: np.ndarray
    indices: np.ndarray
    material: int

    def copy(self) -> "Part":
        return Part(self.positions.copy(), self.normals.copy(), self.uvs.copy(),
                    self.indices.copy(), self.material)

    def transform(self, M: np.ndarray) -> "Part":
        p = self.positions @ M[:3, :3].T + M[:3, 3]
        n = self.normals @ np.linalg.inv(M[:3, :3]).T
        ln = np.linalg.norm(n, axis=1, keepdims=True)
        n = n / np.where(ln == 0, 1, ln)
        return Part(p, n, self.uvs.copy(), self.indices.copy(), self.material)

    def with_material(self, material: int) -> "Part":
        return Part(self.positions.copy(), self.normals.copy(), self.uvs.copy(),
                    self.indices.copy(), material)

    def scale_uv(self, su: float, sv: float, ou: float = 0.0, ov: float = 0.0) -> "Part":
        uv = self.uvs.copy()
        uv[:, 0] = uv[:, 0] * su + ou
        uv[:, 1] = uv[:, 1] * sv + ov
        return Part(self.positions.copy(), self.normals.copy(), uv, self.indices.copy(), self.material)

    def flip_normals(self) -> "Part":
        idx = self.indices.reshape(-1, 3)[:, ::-1].reshape(-1)
        return Part(self.positions.copy(), -self.normals.copy(), self.uvs.copy(),
                    idx, self.material)

    def tri_count(self) -> int:
        return int(self.indices.size // 3)


# --------------------------------------------------------------------------
def _quad(p0, p1, p2, p3, n, uv, out_v, out_n, out_uv, out_i) -> None:
    base = len(out_v)
    for p, t in ((p0, uv[0]), (p1, uv[1]), (p2, uv[2]), (p3, uv[3])):
        out_v.append(p)
        out_n.append(n)
        out_uv.append(t)
    out_i.extend([base, base + 1, base + 2, base, base + 2, base + 3])


def box(w: float, h: float, d: float, material: int = 0,
        uv_w: float = 1.0, uv_h: float = 1.0,
        uv_d: float | None = None) -> Part:
    """Axis aligned box, bottom at y=0, centred on x/z."""
    if uv_d is None:
        uv_d = uv_h
    hx, hz = w / 2.0, d / 2.0
    v: List = []
    n: List = []
    uv: List = []
    idx: List[int] = []

    # +Z front
    _quad((-hx, 0, hz), (hx, 0, hz), (hx, h, hz), (-hx, h, hz), (0, 0, 1),
          [(0, 1), (uv_w, 1), (uv_w, 0), (0, 0)], v, n, uv, idx)
    # -Z back
    _quad((hx, 0, -hz), (-hx, 0, -hz), (-hx, h, -hz), (hx, h, -hz), (0, 0, -1),
          [(0, 1), (uv_w, 1), (uv_w, 0), (0, 0)], v, n, uv, idx)
    # +X right
    _quad((hx, 0, hz), (hx, 0, -hz), (hx, h, -hz), (hx, h, hz), (1, 0, 0),
          [(0, 1), (uv_d, 1), (uv_d, 0), (0, 0)], v, n, uv, idx)
    # -X left
    _quad((-hx, 0, -hz), (-hx, 0, hz), (-hx, h, hz), (-hx, h, -hz), (-1, 0, 0),
          [(0, 1), (uv_d, 1), (uv_d, 0), (0, 0)], v, n, uv, idx)
    # +Y top
    _quad((-hx, h, hz), (hx, h, hz), (hx, h, -hz), (-hx, h, -hz), (0, 1, 0),
          [(0, 1), (uv_w, 1), (uv_w, 0), (0, 0)], v, n, uv, idx)
    # -Y bottom
    _quad((-hx, 0, -hz), (hx, 0, -hz), (hx, 0, hz), (-hx, 0, hz), (0, -1, 0),
          [(0, 0), (uv_w, 0), (uv_w, 1), (0, 1)], v, n, uv, idx)

    return Part(np.array(v, np.float64), np.array(n, np.float64),
                np.array(uv, np.float64), np.array(idx, np.int64), material)


def plane(w: float, h: float, material: int = 0, facing: str = "+z",
          uv_w: float = 1.0, uv_h: float = 1.0) -> Part:
    """Quad centred at origin, bottom edge at y=-h/2 unless facing -z/+y."""
    hw, hh = w / 2.0, h / 2.0
    v: List = []
    n: List = []
    uv: List = []
    idx: List[int] = []
    if facing in ("+z", "-z"):
        p0, p1, p2, p3 = (-hw, -hh, 0), (hw, -hh, 0), (hw, hh, 0), (-hw, hh, 0)
        nrm = (0, 0, 1)
    elif facing in ("+y", "-y"):
        p0, p1, p2, p3 = (-hw, 0, hh), (hw, 0, hh), (hw, 0, -hh), (-hw, 0, -hh)
        nrm = (0, 1, 0)
    elif facing in ("+x", "-x"):
        p0, p1, p2, p3 = (0, -hh, hw), (0, -hh, -hw), (0, hh, -hw), (0, hh, hw)
        nrm = (1, 0, 0)
    else:
        raise ValueError(facing)

    _quad(p0, p1, p2, p3, nrm, [(0, 1), (uv_w, 1), (uv_w, 0), (0, 0)], v, n, uv, idx)
    part = Part(np.array(v, np.float64), np.array(n, np.float64),
                np.array(uv, np.float64), np.array(idx, np.int64), material)
    if facing.startswith("-"):
        part = part.flip_normals()
    return part


def extrude_profile(profile: Sequence[Tuple[float, float]], depth: float,
                    material: int = 0, uv_scale: float = 1.0,
                    bevel: float = 0.0) -> Part:
    """Extrude a closed 2D polygon (XY, CCW) along +/-Z by `depth`, centred."""
    pts = np.asarray(profile, dtype=np.float64)
    n = len(pts)
    hz = depth / 2.0
    v: List = []
    nn: List = []
    uv: List = []
    idx: List[int] = []

    # front cap (-Z, normal -Z) using fan
    centre = pts.mean(axis=0)
    front_off = len(v)
    v.append((centre[0], centre[1], -hz)); nn.append((0, 0, -1)); uv.append((centre[0] * uv_scale, centre[1] * uv_scale))
    for (x, y) in pts:
        v.append((x, y, -hz)); nn.append((0, 0, -1)); uv.append((x * uv_scale, y * uv_scale))
    for i in range(n):
        a = front_off + 1 + i
        b = front_off + 1 + (i + 1) % n
        idx.extend([front_off, a, b])

    # back cap (+Z)
    back_off = len(v)
    v.append((centre[0], centre[1], hz)); nn.append((0, 0, 1)); uv.append((centre[0] * uv_scale, centre[1] * uv_scale))
    for (x, y) in pts:
        v.append((x, y, hz)); nn.append((0, 0, 1)); uv.append((x * uv_scale, y * uv_scale))
    for i in range(n):
        a = back_off + 1 + i
        b = back_off + 1 + (i + 1) % n
        idx.extend([back_off, b, a])

    # side walls
    for i in range(n):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % n]
        ex, ey = x1 - x0, y1 - y0
        ln = math.hypot(ex, ey) or 1.0
        nx, ny = ey / ln, -ex / ln
        base = len(v)
        v.extend([(x0, y0, -hz), (x1, y1, -hz), (x1, y1, hz), (x0, y0, hz)])
        for _ in range(4):
            nn.append((nx, ny, 0))
        uv.extend([(0, 0), (ln * uv_scale, 0), (ln * uv_scale, depth * uv_scale), (0, depth * uv_scale)])
        idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])

    return Part(np.array(v, np.float64), np.array(nn, np.float64),
                np.array(uv, np.float64), np.array(idx, np.int64), material)


def cylinder(r: float, h: float, seg: int = 16, material: int = 0,
             caps: bool = True, r_top: float | None = None) -> Part:
    if r_top is None:
        r_top = r
    v: List = []
    nn: List = []
    uv: List = []
    idx: List[int] = []
    for i in range(seg + 1):
        a = 2 * math.pi * i / seg
        ca, sa = math.cos(a), math.sin(a)
        # side (two verts)
        v.append((r * ca, 0, r * sa)); nn.append((ca, 0, sa)); uv.append((i / seg, 1))
        v.append((r_top * ca, h, r_top * sa)); nn.append((ca, 0, sa)); uv.append((i / seg, 0))
    for i in range(seg):
        b = i * 2
        idx.extend([b, b + 1, b + 3, b, b + 3, b + 2])
    if caps:
        # bottom fan
        c = len(v)
        v.append((0, 0, 0)); nn.append((0, -1, 0)); uv.append((0.5, 0.5))
        for i in range(seg + 1):
            a = 2 * math.pi * i / seg
            v.append((r * math.cos(a), 0, r * math.sin(a))); nn.append((0, -1, 0))
            uv.append((0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))
        for i in range(seg):
            idx.extend([c, c + 1 + i + 1, c + 1 + i])
        # top fan
        c2 = len(v)
        v.append((0, h, 0)); nn.append((0, 1, 0)); uv.append((0.5, 0.5))
        for i in range(seg + 1):
            a = 2 * math.pi * i / seg
            v.append((r_top * math.cos(a), h, r_top * math.sin(a))); nn.append((0, 1, 0))
            uv.append((0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))
        for i in range(seg):
            idx.extend([c2, c2 + 1 + i, c2 + 1 + i + 1])
    return Part(np.array(v, np.float64), np.array(nn, np.float64),
                np.array(uv, np.float64), np.array(idx, np.int64), material)


def lathe(profile: Sequence[Tuple[float, float]], seg: int = 20,
          material: int = 0) -> Part:
    """Revolve an (radius, height) profile around +Y."""
    v: List = []
    nn: List = []
    uv: List = []
    idx: List[int] = []
    rings = len(profile)
    for j, (r, y) in enumerate(profile):
        for i in range(seg + 1):
            a = 2 * math.pi * i / seg
            v.append((r * math.cos(a), y, r * math.sin(a)))
            nn.append((math.cos(a), 0, math.sin(a)))
            uv.append((i / seg, j / max(1, rings - 1)))
    for j in range(rings - 1):
        for i in range(seg):
            a = j * (seg + 1) + i
            b = a + seg + 1
            idx.extend([a, b, b + 1, a, b + 1, a + 1])
    return Part(np.array(v, np.float64), np.array(nn, np.float64),
                np.array(uv, np.float64), np.array(idx, np.int64), material)


def billboard(w: float, h: float, material: int, anchor: str = "bottom") -> Part:
    """Vertical alpha card (XY plane), normal +Z, anchored bottom/centre/top."""
    if anchor == "bottom":
        y0, y1 = 0.0, h
    elif anchor == "centre":
        y0, y1 = -h / 2, h / 2
    else:
        y0, y1 = -h, 0.0
    hw = w / 2
    v = [(-hw, y0, 0), (hw, y0, 0), (hw, y1, 0), (-hw, y1, 0)]
    nn = [(0, 0, 1)] * 4
    uv = [(0, 1), (1, 1), (1, 0), (0, 0)]
    return Part(np.array(v, np.float64), np.array(nn, np.float64),
                np.array(uv, np.float64), np.array([0, 1, 2, 0, 2, 3], np.int64), material)


def place(part: Part, pos, rot=(0.0, 0.0, 0.0), anchor=(0.0, 0.0, 0.0)) -> Part:
    """Place `part` so its local `anchor` point lands on `pos`, rotated by XYZ euler."""
    M = trs(pos, rot) @ trs((-anchor[0], -anchor[1], -anchor[2]))
    return part.transform(M)


def quad(p0, p1, p2, p3, material: int, uv=None, flip_normal: bool = False) -> Part:
    """Quad from 4 points; normal from winding (p0->p1->p2)."""
    a = np.asarray(p0, float)
    b = np.asarray(p1, float)
    c = np.asarray(p2, float)
    d = np.asarray(p3, float)
    n = np.cross(b - a, c - a)
    ln = np.linalg.norm(n)
    n = n / ln if ln else np.array([0.0, 1.0, 0.0])
    if flip_normal:
        n = -n
    verts = [a, b, c, d]
    idx = [0, 1, 2, 0, 2, 3]
    if flip_normal:
        idx = [0, 2, 1, 0, 3, 2]
    uv = uv or [(0, 0), (1, 0), (1, 1), (0, 1)]
    return Part(np.asarray(verts, np.float64), np.asarray([n] * 4, np.float64),
                np.asarray(uv, np.float64), np.asarray(idx, np.int64), material)


def grid_quad(p0, p1, p2, p3, material: int, nu: int = 8, nv: int = 6) -> Part:
    """Bilinear quad split into nu x nv cells (for projective UV baking)."""
    p0, p1, p2, p3 = (np.asarray(p, float) for p in (p0, p1, p2, p3))
    verts, uvs, idx = [], [], []
    for j in range(nv + 1):
        v = j / nv
        left = p0 + (p3 - p0) * v
        right = p1 + (p2 - p1) * v
        for i in range(nu + 1):
            u = i / nu
            verts.append(left + (right - left) * u)
            uvs.append((u, v))
    n = np.cross(p1 - p0, p3 - p0)
    ln = np.linalg.norm(n)
    n = n / ln if ln else np.array([0.0, 0.0, 1.0])
    for j in range(nv):
        for i in range(nu):
            a = j * (nu + 1) + i
            b = a + 1
            c = a + nu + 2
            d = a + nu + 1
            idx.extend([a, b, c, a, c, d])
    return Part(np.asarray(verts, np.float64), np.asarray([n] * len(verts), np.float64),
                np.asarray(uvs, np.float64), np.asarray(idx, np.int64), material)


def merge(parts: Iterable[Part]) -> List[Part]:
    """Group parts by material into merged Parts (fewer primitives)."""
    groups: dict[int, List[Part]] = {}
    for p in parts:
        groups.setdefault(p.material, []).append(p)
    out: List[Part] = []
    for mat, ps in groups.items():
        off = 0
        vs, ns, uvs, is_ = [], [], [], []
        for p in ps:
            vs.append(p.positions); ns.append(p.normals); uvs.append(p.uvs)
            is_.append(p.indices + off)
            off += p.positions.shape[0]
        out.append(Part(np.vstack(vs), np.vstack(ns), np.vstack(uvs),
                        np.concatenate(is_), mat))
    return out
