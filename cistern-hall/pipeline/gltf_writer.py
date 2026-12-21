"""
Minimal glTF 2.0 / GLB writer (no external deps beyond numpy).

Design goals:
  * deterministic, flat API for procedural geometry
  * per-primitive materials, embedded PNG textures (GLB single file)
  * alpha MASK support (foliage / flower billboards)
  * emissive strength extension (lamp bulbs)

Conventions:
  * right handed, +Y up, -Z forward (glTF standard)
  * UV origin top-left (glTF standard, v grows downward)
"""
from __future__ import annotations

import json
import struct
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple

import numpy as np


@dataclass
class Material:
    name: str
    base_color: Tuple[float, float, float, float] = (1.0, 1.0, 1.0, 1.0)
    metallic: float = 0.0
    roughness: float = 0.9
    texture: Optional[str] = None          # path to PNG, embedded into the GLB
    normal_texture: Optional[str] = None
    alpha_mode: str = "OPAQUE"             # OPAQUE | MASK | BLEND
    alpha_cutoff: float = 0.5
    double_sided: bool = False
    emissive: Tuple[float, float, float] = (0.0, 0.0, 0.0)
    emissive_strength: float = 1.0
    emissive_texture: Optional[str] = None
    uv_scale: Tuple[float, float] = (1.0, 1.0)
    unlit: bool = False


@dataclass
class Primitive:
    positions: np.ndarray                   # (N,3) float32
    normals: np.ndarray                     # (N,3) float32
    uvs: np.ndarray                         # (N,2) float32
    indices: np.ndarray                     # (M,) uint32
    material: int

    def triangle_count(self) -> int:
        return int(self.indices.size // 3)


@dataclass
class Node:
    name: str
    translation: Tuple[float, float, float] = (0.0, 0.0, 0.0)
    rotation: Tuple[float, float, float, float] = (0.0, 0.0, 0.0, 1.0)
    scale: Tuple[float, float, float] = (1.0, 1.0, 1.0)
    mesh: Optional[int] = None
    children: List[int] = field(default_factory=list)
    extras: Optional[dict] = None


class GLTFBuilder:
    def __init__(self, name: str = "scene"):
        self.name = name
        self.materials: List[Material] = []
        self.meshes: List[Dict] = []        # {"name":..., "primitives":[prim_index,...]}
        self.primitives: List[Primitive] = []
        self.nodes: List[Node] = []
        self.textures: Dict[str, int] = {}  # path -> texture index
        self._images: List[Tuple[str, bytes]] = []

    # ---------------- materials ----------------
    def add_material(self, mat: Material) -> int:
        self.materials.append(mat)
        return len(self.materials) - 1

    # ---------------- geometry ----------------
    def add_mesh(self, name: str, prims: List[Primitive]) -> int:
        first = len(self.primitives)
        self.primitives.extend(prims)
        self.meshes.append({"name": name, "first": first, "count": len(prims)})
        return len(self.meshes) - 1

    def add_node(self, node: Node) -> int:
        self.nodes.append(node)
        return len(self.nodes) - 1

    def stats(self) -> Dict[str, int]:
        def tris(p) -> int:
            if hasattr(p, "triangle_count"):
                return int(p.triangle_count())
            return int(p.tri_count())
        return {
            "meshes": len(self.meshes),
            "primitives": len(self.primitives),
            "nodes": len(self.nodes),
            "triangles": sum(tris(p) for p in self.primitives),
            "vertices": sum(int(p.positions.shape[0]) for p in self.primitives),
            "materials": len(self.materials),
        }

    # ---------------- serialization ----------------
    def _pack(self) -> Tuple[dict, bytes]:
        buf = bytearray()
        buffer_views: List[dict] = []
        accessors: List[dict] = []

        def align4() -> None:
            while len(buf) % 4:
                buf.append(0)

        def add_view(data: bytes, target: Optional[int] = None) -> int:
            align4()
            off = len(buf)
            buf.extend(data)
            view = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
            if target is not None:
                view["target"] = target
            buffer_views.append(view)
            return len(buffer_views) - 1

        def add_accessor(arr: np.ndarray, comp_type: int, type_str: str,
                         target: Optional[int], minmax: bool = True,
                         normalized: bool = False) -> int:
            data = np.ascontiguousarray(arr).tobytes()
            view = add_view(data, target)
            acc = {
                "bufferView": view,
                "componentType": comp_type,
                "count": int(arr.shape[0]),
                "type": type_str,
            }
            if normalized:
                acc["normalized"] = True
            if minmax and arr.size:
                if arr.ndim == 1:
                    acc["min"] = [float(arr.min())]
                    acc["max"] = [float(arr.max())]
                else:
                    acc["min"] = [float(x) for x in arr.min(axis=0)]
                    acc["max"] = [float(x) for x in arr.max(axis=0)]
            accessors.append(acc)
            return len(accessors) - 1

        # images (embedded)
        images = []
        for path, data in self._images:
            view = add_view(data)
            images.append({"bufferView": view, "mimeType": "image/png", "name": path})

        sampler = {"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}
        samplers = [sampler]

        textures: List[dict] = []
        texture_index: Dict[str, int] = {}
        for path, _ in self._images:
            texture_index[path] = len(textures)
            textures.append({"sampler": 0, "source": len(textures)})

        media = []
        for mat in self.materials:
            m: Dict = {"name": mat.name, "pbrMetallicRoughness": {
                "baseColorFactor": list(mat.base_color),
                "metallicFactor": float(mat.metallic),
                "roughnessFactor": float(mat.roughness),
            }}
            if mat.texture and mat.texture in texture_index:
                m["pbrMetallicRoughness"]["baseColorTexture"] = {"index": texture_index[mat.texture]}
            if mat.alpha_mode != "OPAQUE":
                m["alphaMode"] = mat.alpha_mode
                if mat.alpha_mode == "MASK":
                    m["alphaCutoff"] = float(mat.alpha_cutoff)
            if mat.double_sided:
                m["doubleSided"] = True
            if max(mat.emissive) > 0.0:
                m["emissiveFactor"] = [float(min(1.0, c)) for c in mat.emissive]
                if mat.emissive_texture and mat.emissive_texture in texture_index:
                    m["emissiveTexture"] = {"index": texture_index[mat.emissive_texture]}
            if mat.unlit:
                m["extensions"] = dict(m.get("extensions", {}), KHR_materials_unlit={})
            if mat.emissive_strength != 1.0 and max(mat.emissive) > 0:
                ext = dict(m.get("extensions", {}))
                ext["KHR_materials_emissive_strength"] = {"emissiveStrength": float(mat.emissive_strength)}
                m["extensions"] = ext
            media.append(m)

        gltf_meshes = []
        for mesh in self.meshes:
            prims = []
            for p in self.primitives[mesh["first"]:mesh["first"] + mesh["count"]]:
                pos = np.asarray(p.positions, dtype=np.float32)
                nor = np.asarray(p.normals, dtype=np.float32)
                uv = np.asarray(p.uvs, dtype=np.float32)
                idx = np.asarray(p.indices, dtype=np.int64).ravel()
                attrs = {
                    "POSITION": add_accessor(pos, 5126, "VEC3", 34962),
                    "NORMAL": add_accessor(nor, 5126, "VEC3", 34962, minmax=False),
                    "TEXCOORD_0": add_accessor(uv, 5126, "VEC2", 34962, minmax=False),
                }
                prim = {"attributes": attrs, "material": int(p.material), "mode": 4}
                if idx.size:
                    prim["indices"] = add_accessor(idx.astype(np.uint32), 5125, "SCALAR", 34963)
                prims.append(prim)
            gltf_meshes.append({"name": mesh["name"], "primitives": prims})

        nodes_json = []
        for n in self.nodes:
            nj: Dict = {"name": n.name}
            if n.mesh is not None:
                nj["mesh"] = int(n.mesh)
            if any(v != 0.0 for v in n.translation):
                nj["translation"] = [float(v) for v in n.translation]
            if tuple(n.rotation) != (0.0, 0.0, 0.0, 1.0):
                nj["rotation"] = [float(v) for v in n.rotation]
            if tuple(n.scale) != (1.0, 1.0, 1.0):
                nj["scale"] = [float(v) for v in n.scale]
            if n.children:
                nj["children"] = [int(c) for c in n.children]
            if n.extras:
                nj["extras"] = n.extras
            nodes_json.append(nj)

        roots = [i for i in range(len(self.nodes)) if i not in
                 {c for n in self.nodes for c in n.children}]

        doc: Dict = {
            "asset": {"version": "2.0", "generator": "dsh-procedural-glTF"},
            "scene": 0,
            "scenes": [{"name": self.name, "nodes": roots}],
            "nodes": nodes_json,
            "meshes": gltf_meshes,
            "materials": media,
            "accessors": accessors,
            "bufferViews": buffer_views,
            "buffers": [{"byteLength": len(buf)}],
        }
        if textures:
            doc["textures"] = textures
            doc["images"] = images
            doc["samplers"] = samplers
        exts = set()
        if any("extensions" in m for m in media):
            exts = {k for m in media for k in m.get("extensions", {})}
        if exts:
            doc["extensionsUsed"] = sorted(exts)
        return doc, bytes(buf)

    def save_glb(self, path: str) -> str:
        doc, bin_chunk = self._pack()
        js = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        while len(js) % 4:
            js += b" "
        while len(bin_chunk) % 4:
            bin_chunk += b"\x00"
        total = 12 + 8 + len(js) + 8 + len(bin_chunk)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total))
            f.write(struct.pack("<II", len(js), 0x4E4F534A))
            f.write(js)
            f.write(struct.pack("<II", len(bin_chunk), 0x004E4942))
            f.write(bin_chunk)
        return path

    def add_texture(self, path: str) -> None:
        if path in self.textures:
            return
        with open(path, "rb") as f:
            data = f.read()
        self.textures[path] = len(self._images)
        self._images.append((path, data))


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------
def quat_from_euler_xyz(rx: float, ry: float, rz: float) -> Tuple[float, float, float, float]:
    """XYZ intrinsic euler (radians) -> quaternion (x,y,z,w)."""
    cx, sx = np.cos(rx / 2), np.sin(rx / 2)
    cy, sy = np.cos(ry / 2), np.sin(ry / 2)
    cz, sz = np.cos(rz / 2), np.sin(rz / 2)
    return (
        float(sx * cy * cz + cx * sy * sz),
        float(cx * sy * cz - sx * cy * sz),
        float(cx * cy * sz + sx * sy * cz),
        float(cx * cy * cz - sx * sy * sz),
    )
