#!/usr/bin/env python3
"""Procedural GLB generator for Workshop Pro Phase 08.

Generates the ORIGINAL model library: one .glb per model plus
`model_manifest.json` (triangle counts and byte sizes are MEASURED from
the written files — never hand-entered).

Conventions
-----------
* glTF 2.0, metres (scale convention 1.0 = 1 m — recorded per model).
* One node per selectable component; node names are the stable component
  ids the viewer, exports and manifest all share.
* `extras.explode` (unit direction) + `extras.explodeDist` (metres)
  drive the deterministic exploded view.
* Animations are educational visual motion of authored component
  transforms — no physics, no simulation claims.
* Tooth forms and thread ribs are SCHEMATIC representations (disclosed
  in the manifest), never manufacturing geometry. Envelope dimensions
  are either catalogue-verified (6204 bearing: 20x47x14 mm, from the
  Phase 02 component catalogue) or generic-educational.

Run:  python3 docs/phase-08/model_generation/generate_models.py
(from the repo root — writes into app/assets/models/).
"""

import json
import math
import os
import struct
import sys

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT_DIR = os.path.join(REPO, "app", "assets", "models")

TAU = math.tau


# --------------------------------------------------------------------------
# Geometry builders — all return {"pos": [f32...], "nrm": [f32...],
# "idx": [int...]} with CCW winding (glTF convention).
# --------------------------------------------------------------------------

def _empty():
    return {"pos": [], "nrm": [], "idx": []}


def _push(g, p, n):
    g["pos"].extend(p)
    g["nrm"].extend(n)


def tube(r_in, r_out, z0, z1, seg=48, caps=True):
    """Annular cylinder (rings, washers, races, sleeves). Axis = Z.
    r_in <=0 produces a solid cylinder (no degenerate bore wall)."""
    g = _empty()
    solid = r_in <= 0.0
    for i in range(seg):
        a = i / seg * TAU
        c, s = math.cos(a), math.sin(a)
        _push(g, [r_out * c, r_out * s, z0, r_out * c, r_out * s, z1],
              [c, s, 0, c, s, 0])
        if not solid:
            _push(g, [r_in * c, r_in * s, z0, r_in * c, r_in * s, z1],
                  [-c, -s, 0, -c, -s, 0])
    stride = 2 if solid else 4
    for i in range(seg):
        j = (i + 1) % seg
        b = i * stride
        bj = j * stride
        g["idx"] += [b, bj, b + 1, bj, bj + 1, b + 1]
        if not solid:
            g["idx"] += [b + 2, b + 3, bj + 2, bj + 2, b + 3, bj + 3]
    if caps:
        for z, nz, flip in ((z0, -1, True), (z1, 1, False)):
            base = len(g["pos"]) // 3
            if solid:
                # fan from the centre point
                _push(g, [0, 0, z], [0, 0, nz])
                for i in range(seg):
                    a = i / seg * TAU
                    _push(g, [r_out * math.cos(a), r_out * math.sin(a), z],
                          [0, 0, nz])
                for i in range(seg):
                    k0 = base
                    k1 = base + 1 + i
                    k2 = base + 1 + (i + 1) % seg
                    g["idx"] += [k0, k2, k1] if flip else [k0, k1, k2]
            else:
                for i in range(seg):
                    a = i / seg * TAU
                    c, s = math.cos(a), math.sin(a)
                    a2 = (i + 1) / seg * TAU
                    c2, s2 = math.cos(a2), math.sin(a2)
                    _push(g, [r_in * c, r_in * s, z, r_out * c, r_out * s, z,
                              r_in * c2, r_in * s2, z, r_out * c2, r_out * s2, z],
                          [0, 0, nz] * 4)
                    k = base + i * 4
                    if flip:
                        g["idx"] += [k, k + 1, k + 3, k, k + 3, k + 2]
                    else:
                        g["idx"] += [k, k + 3, k + 1, k, k + 2, k + 3]
    return g


def cylinder(r, z0, z1, seg=40, caps=True):
    return tube(0.0, r, z0, z1, seg=seg, caps=caps)


def lathe(profile, seg=48, close=True, normals=None):
    """Revolve a (r, z) profile about Z. Profile runs bottom→top.
    normals: optional per-point (nr, nz); else computed from segments.
    """
    g = _empty()
    pts = list(profile)
    if close and pts[0] != pts[-1]:
        pts.append(pts[0])
    n = len(pts)
    # profile normals
    pn = []
    for i in range(n):
        if normals is not None:
            pn.append(normals[i])
            continue
        i0 = max(0, i - 1)
        i1 = min(n - 1, i + 1)
        dr = pts[i1][0] - pts[i0][0]
        dz = pts[i1][1] - pts[i0][1]
        # outward normal (rotate tangent by -90° in r-z plane)
        ln = math.hypot(dr, dz) or 1.0
        nr, nz = dz / ln, -dr / ln
        pn.append((nr, nz))
    for i in range(n):
        r, z = pts[i]
        nr, nz = pn[i]
        for j in range(seg):
            a = j / seg * TAU
            c, s = math.cos(a), math.sin(a)
            _push(g, [r * c, r * s, z],
                  [nr * c, nr * s, nz])
    for i in range(n - 1):
        for j in range(seg):
            j2 = (j + 1) % seg
            a = i * seg + j
            b = i * seg + j2
            c = (i + 1) * seg + j
            d = (i + 1) * seg + j2
            g["idx"] += [a, c, b, b, c, d]
    return g


def sphere(r, center=(0, 0, 0), lat=8, lon=14):
    g = _empty()
    cx, cy, cz = center
    for i in range(lat + 1):
        theta = i / lat * math.pi
        st, ct = math.sin(theta), math.cos(theta)
        for j in range(lon):
            phi = j / lon * TAU
            sp, cp = math.sin(phi), math.cos(phi)
            nx, ny, nz = st * cp, st * sp, ct
            _push(g, [cx + r * nx, cy + r * ny, cz + r * nz], [nx, ny, nz])
    for i in range(lat):
        for j in range(lon):
            j2 = (j + 1) % lon
            a = i * lon + j
            b = i * lon + j2
            c = (i + 1) * lon + j
            d = (i + 1) * lon + j2
            g["idx"] += [a, c, b, b, c, d]
    return g


def torus(R, r, seg_u=40, seg_v=12, center=(0, 0, 0), axis="z"):
    """Torus in the XY plane (axis z) or XZ plane (axis y)."""
    g = _empty()
    cx, cy, cz = center
    for i in range(seg_u):
        u = i / seg_u * TAU
        cu, su = math.cos(u), math.sin(u)
        for j in range(seg_v):
            v = j / seg_v * TAU
            cv, sv = math.cos(v), math.sin(v)
            if axis == "z":
                nx, ny, nz = cv * cu, cv * su, sv
                px, py, pz = (R + r * cv) * cu, (R + r * cv) * su, r * sv
            else:  # axis y: ring in XZ plane
                nx, ny, nz = cv * cu, sv, cv * su
                px, py, pz = (R + r * cv) * cu, r * sv, (R + r * cv) * su
            _push(g, [cx + px, cy + py, cz + pz], [nx, ny, nz])
    for i in range(seg_u):
        i2 = (i + 1) % seg_u
        for j in range(seg_v):
            j2 = (j + 1) % seg_v
            a = i * seg_v + j
            b = i * seg_v + j2
            c = i2 * seg_v + j
            d = i2 * seg_v + j2
            g["idx"] += [a, c, b, b, c, d]
    return g


def box(cx, cy, cz, sx, sy, sz):
    g = _empty()
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    faces = [
        # (normal, four corners CCW seen from outside)
        ((0, 0, 1), [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)]),
        ((0, 0, -1), [(-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz), (hx, -hy, -hz)]),
        ((0, 1, 0), [(-hx, hy, -hz), (-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz)]),
        ((0, -1, 0), [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)]),
        ((1, 0, 0), [(hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz), (hx, -hy, hz)]),
        ((-1, 0, 0), [(-hx, -hy, -hz), (-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz)]),
    ]
    for n, corners in faces:
        base = len(g["pos"]) // 3
        for c in corners:
            _push(g, [cx + c[0], cy + c[1], cz + c[2]], list(n))
        g["idx"] += [base, base + 1, base + 2, base, base + 2, base + 3]
    return g


def _poly_area(pts):
    a = 0.0
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        a += x1 * y2 - x2 * y1
    return a / 2


def extrude(poly, z0, z1):
    """Extrude a simple 2D polygon (list of (x, y)) along Z."""
    g = _empty()
    pts = list(poly)
    if _poly_area(pts) < 0:
        pts.reverse()  # enforce CCW
    n = len(pts)
    # walls
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        dx, dy = x2 - x1, y2 - y1
        ln = math.hypot(dx, dy) or 1.0
        nx, ny = dy / ln, -dx / ln
        base = len(g["pos"]) // 3
        _push(g, [x1, y1, z0, x2, y2, z0, x1, y1, z1, x2, y2, z1],
              [nx, ny, 0] * 4)
        g["idx"] += [base, base + 1, base + 2, base + 1, base + 3, base + 2]
    # caps (fan from centroid — polygons here are star-shaped about the
    # centroid: gear teeth, hex heads, plates).
    cx = sum(p[0] for p in pts) / n
    cy = sum(p[1] for p in pts) / n
    base = len(g["pos"]) // 3
    _push(g, [cx, cy, z1], [0, 0, 1])
    for p in pts:
        _push(g, [p[0], p[1], z1], [0, 0, 1])
    for i in range(n):
        g["idx"] += [base, base + 1 + i, base + 1 + (i + 1) % n]
    base = len(g["pos"]) // 3
    _push(g, [cx, cy, z0], [0, 0, -1])
    for p in pts:
        _push(g, [p[0], p[1], z0], [0, 0, -1])
    for i in range(n):
        g["idx"] += [base, base + 1 + (i + 1) % n, base + 1 + i]
    return g


def extrude_ring(outer, inner, z0, z1):
    """Extrude an annulus: outer polygon + inner polygon (both CCW),
    with ring caps connecting them (gears with bores, nuts, flanges)."""
    g = _empty()
    o = list(outer)
    if _poly_area(o) < 0:
        o.reverse()
    i_pts = list(inner)
    if _poly_area(i_pts) < 0:
        i_pts.reverse()
    # resample inner to the same vertex count as outer for clean caps.
    if len(i_pts) != len(o):
        i_pts = _resample(i_pts, len(o))
    n = len(o)
    # outer wall
    for k in range(n):
        x1, y1 = o[k]
        x2, y2 = o[(k + 1) % n]
        dx, dy = x2 - x1, y2 - y1
        ln = math.hypot(dx, dy) or 1.0
        nx, ny = dy / ln, -dx / ln
        base = len(g["pos"]) // 3
        _push(g, [x1, y1, z0, x2, y2, z0, x1, y1, z1, x2, y2, z1],
              [nx, ny, 0] * 4)
        g["idx"] += [base, base + 1, base + 2, base + 1, base + 3, base + 2]
    # inner wall (normals point into the bore → reversed)
    for k in range(n):
        x1, y1 = i_pts[k]
        x2, y2 = i_pts[(k + 1) % n]
        dx, dy = x2 - x1, y2 - y1
        ln = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / ln, dx / ln
        base = len(g["pos"]) // 3
        _push(g, [x1, y1, z0, x2, y2, z0, x1, y1, z1, x2, y2, z1],
              [nx, ny, 0] * 4)
        g["idx"] += [base, base + 2, base + 1, base + 1, base + 2, base + 3]
    # caps: strip between outer and inner rings
    for z, nz, flip in ((z1, 1, False), (z0, -1, True)):
        base = len(g["pos"]) // 3
        for k in range(n):
            _push(g, [o[k][0], o[k][1], z], [0, 0, nz])
        for k in range(n):
            _push(g, [i_pts[k][0], i_pts[k][1], z], [0, 0, nz])
        for k in range(n):
            k2 = (k + 1) % n
            a, b = base + k, base + k2
            c, d = base + n + k, base + n + k2
            if flip:
                g["idx"] += [a, c, b, b, c, d]
            else:
                g["idx"] += [a, b, c, b, d, c]
    return g


def _resample(pts, count):
    """Resample a closed polygon to `count` vertices by arc length."""
    n = len(pts)
    seg_len = []
    total = 0.0
    for k in range(n):
        x1, y1 = pts[k]
        x2, y2 = pts[(k + 1) % n]
        d = math.hypot(x2 - x1, y2 - y1)
        seg_len.append(d)
        total += d
    out = []
    target = 0.0
    step = total / count
    seg = 0
    acc = 0.0
    for i in range(count):
        target = i * step
        while seg < n - 1 and acc + seg_len[seg] < target:
            acc += seg_len[seg]
            seg += 1
        t = 0.0 if seg_len[seg] == 0 else (target - acc) / seg_len[seg]
        x1, y1 = pts[seg]
        x2, y2 = pts[(seg + 1) % n]
        out.append((x1 + (x2 - x1) * t, y1 + (y2 - y1) * t))
    return out


def gear_profile(module, teeth, pressure_deg=20.0, fillet_frac=0.35):
    """SCHEMATIC spur-gear profile: trapezoid teeth on the pitch circle.
    Involute-accurate flanks are explicitly NOT claimed — the manifest
    marks every gear `schematic tooth form`.
    """
    pa = math.radians(pressure_deg)
    r_p = module * teeth / 2.0
    r_a = r_p + module
    r_f = r_p - 1.25 * module
    tooth_angle = TAU / teeth
    # tooth thickness at pitch circle ≈ half the space (with backlash)
    half_tooth = tooth_angle * 0.24
    # widths scale roughly with radius (trapezoid flanks)
    w_a = half_tooth * (r_a / r_p) * 0.72
    w_f = half_tooth * (r_f / r_p) * 1.25
    pts = []
    for t in range(teeth):
        c = t * tooth_angle
        # root arc points before/after the tooth
        pts.append((r_f * math.cos(c - half_tooth * 1.6),
                    r_f * math.sin(c - half_tooth * 1.6)))
        pts.append((r_f * math.cos(c - w_f), r_f * math.sin(c - w_f)))
        pts.append((r_a * math.cos(c - w_a), r_a * math.sin(c - w_a)))
        pts.append((r_a * math.cos(c + w_a), r_a * math.sin(c + w_a)))
        pts.append((r_f * math.cos(c + w_f), r_f * math.sin(c + w_f)))
        pts.append((r_f * math.cos(c + half_tooth * 1.6),
                    r_f * math.sin(c + half_tooth * 1.6)))
    # dedendum circle points between teeth are already implied by the
    # paired root points; the polygon stays simple and star-shaped.
    _ = pa, r_f
    return pts, r_p, r_a, r_f


def helix_ribbon(radius, z0, z1, pitch, rib_width=0.0012, rib_height=0.0009,
                 seg_per_turn=24):
    """SCHEMATIC thread: a raised helical rib around a shank. Not a
    standardized helix envelope — disclosed in the manifest."""
    g = _empty()
    turns = max(0.0, (z1 - z0) / pitch)
    steps = max(2, int(turns * seg_per_turn))
    for i in range(steps + 1):
        t = i / steps
        a = t * turns * TAU
        z = z0 + t * (z1 - z0)
        ca, sa = math.cos(a), math.sin(a)
        # ribbon: inner edge on the shank surface, outer edge raised
        r0 = radius
        r1 = radius + rib_height
        # local frame: radial (ca, sa), up z
        _push(g, [r0 * ca, r0 * sa, z - rib_width / 2], [ca, sa, 0])
        _push(g, [r1 * ca, r1 * sa, z - rib_width / 2], [ca, sa, 0])
        _push(g, [r0 * ca, r0 * sa, z + rib_width / 2], [ca, sa, 0])
        _push(g, [r1 * ca, r1 * sa, z + rib_width / 2], [ca, sa, 0])
    for i in range(steps):
        b = i * 4
        n = (i + 1) * 4
        # outer face of the rib
        g["idx"] += [b + 1, n + 1, b + 3, b + 3, n + 1, n + 3]
        # side faces
        g["idx"] += [b + 2, n + 2, b + 3, b + 3, n + 2, n + 3]
        g["idx"] += [b, b + 1, n, n, b + 1, n + 1]
        g["idx"] += [b + 3, n + 3, b + 2, b + 2, n + 3, n + 2]
    return g


def hexagon(radius):
    return [(radius * math.cos(i / 6 * TAU), radius * math.sin(i / 6 * TAU))
            for i in range(6)]


def circle_poly(radius, seg=32):
    return [(radius * math.cos(i / seg * TAU), radius * math.sin(i / seg * TAU))
            for i in range(seg)]


def merge(*geoms):
    out = _empty()
    for g in geoms:
        base = len(out["pos"]) // 3
        out["pos"] += g["pos"]
        out["nrm"] += g["nrm"]
        out["idx"] += [i + base for i in g["idx"]]
    return out


def translate(g, dx, dy, dz):
    out = _empty()
    out["pos"] = list(g["pos"])
    out["nrm"] = list(g["nrm"])
    out["idx"] = list(g["idx"])
    for i in range(0, len(out["pos"]), 3):
        out["pos"][i] += dx
        out["pos"][i + 1] += dy
        out["pos"][i + 2] += dz
    return out


def rotate_z(g, angle):
    c, s = math.cos(angle), math.sin(angle)
    out = _empty()
    out["pos"] = list(g["pos"])
    out["nrm"] = list(g["nrm"])
    out["idx"] = list(g["idx"])
    for i in range(0, len(out["pos"]), 3):
        x, y = out["pos"][i], out["pos"][i + 1]
        out["pos"][i] = x * c - y * s
        out["pos"][i + 1] = x * s + y * c
        nx, ny = out["nrm"][i], out["nrm"][i + 1]
        out["nrm"][i] = nx * c - ny * s
        out["nrm"][i + 1] = nx * s + ny * c
    return out


# --------------------------------------------------------------------------
# Scene assembly + GLB writer
# --------------------------------------------------------------------------

class Scene:
    def __init__(self, generator="WorkshopPro Phase 08 procedural generator"):
        self.generator = generator
        self.nodes = []          # dict(name, mesh, children, t, r, s, extras, parent)
        self.meshes = []         # list of list of (geom, material_name)
        self.materials = {}      # name -> dict
        self.material_order = []
        self.animations = []     # dict(name, channels=[...])
        self._mesh_cache = {}

    def material(self, name, color, metallic=0.2, roughness=0.7,
                 double_sided=False):
        if name not in self.materials:
            self.materials[name] = {
                "color": list(color), "metallic": metallic,
                "roughness": roughness, "doubleSided": double_sided,
            }
            self.material_order.append(name)
        return name

    def add(self, name, primitives, translation=(0, 0, 0),
            rotation=None, scale=(1, 1, 1), extras=None, parent=None):
        """primitives: list of (geom, material_name)."""
        mesh_index = None
        if primitives:
            key = tuple(id(p[0]) for p in primitives)
            if key in self._mesh_cache:
                mesh_index = self._mesh_cache[key]
            else:
                self.meshes.append(primitives)
                mesh_index = len(self.meshes) - 1
                self._mesh_cache[key] = mesh_index
        node = {
            "name": name, "mesh": mesh_index, "children": [],
            "t": list(translation), "r": list(rotation) if rotation else [0, 0, 0, 1],
            "s": list(scale), "extras": dict(extras or {}),
            "parent": parent,
        }
        self.nodes.append(node)
        if parent is not None:
            parent_node = self.nodes[parent]
            parent_node["children"].append(len(self.nodes) - 1)
        return len(self.nodes) - 1

    def animate(self, name, channels):
        """channels: list of dicts(node=name, path, times=[f], values=[f...],
        interpolation='LINEAR'|'STEP')."""
        self.animations.append({"name": name, "channels": channels})

    # -- writing ---------------------------------------------------------

    def _build_json_bin(self):
        bin_parts = []
        bin_len = [0]

        def add_bytes(b):
            off = bin_len[0]
            # 4-byte align
            pad = (4 - (off % 4)) % 4
            if pad:
                bin_parts.append(b"\x00" * pad)
                bin_len[0] += pad
            bin_parts.append(b)
            bin_len[0] += len(b)
            return off

        def f32(values):
            return add_bytes(struct.pack("<%df" % len(values), *values))

        def u16(values):
            return add_bytes(struct.pack("<%dH" % len(values), *values))

        json_out = {
            "asset": {"version": "2.0", "generator": self.generator},
            "scene": 0,
            "scenes": [{"nodes": []}],
            "nodes": [],
            "meshes": [],
            "materials": [],
            "accessors": [],
            "bufferViews": [],
            "buffers": [],
        }

        # materials
        for mname in self.material_order:
            m = self.materials[mname]
            c = m["color"]
            json_out["materials"].append({
                "name": mname,
                "pbrMetallicRoughness": {
                    "baseColorFactor": [
                        c[0], c[1], c[2], c[3] if len(c) > 3 else 1.0],
                    "metallicFactor": m["metallic"],
                    "roughnessFactor": m["roughness"],
                },
                "doubleSided": m["doubleSided"],
            })
        mat_index = {n: i for i, n in enumerate(self.material_order)}

        def accessor_float(data, typ, comps, with_bounds=False):
            off = f32(data)
            view = {"buffer": 0, "byteOffset": off,
                    "byteLength": len(data) * 4}
            json_out["bufferViews"].append(view)
            acc = {"bufferView": len(json_out["bufferViews"]) - 1,
                   "componentType": 5126, "count": len(data) // comps,
                   "type": typ}
            if with_bounds and data:
                mins = [min(data[c::comps]) for c in range(comps)]
                maxs = [max(data[c::comps]) for c in range(comps)]
                acc["min"] = mins
                acc["max"] = maxs
            json_out["accessors"].append(acc)
            return len(json_out["accessors"]) - 1

        def accessor_idx(data):
            off = u16(data)
            pad = (4 - ((len(data) * 2) % 4)) % 4
            if pad:
                bin_parts.append(b"\x00" * pad)
                bin_len[0] += pad
            view = {"buffer": 0, "byteOffset": off,
                    "byteLength": len(data) * 2}
            json_out["bufferViews"].append(view)
            json_out["accessors"].append({
                "bufferView": len(json_out["bufferViews"]) - 1,
                "componentType": 5123, "count": len(data), "type": "SCALAR",
            })
            return len(json_out["accessors"]) - 1

        # meshes
        for prim_list in self.meshes:
            prims = []
            for geom, mname in prim_list:
                pos = geom["pos"]
                nrm = geom["nrm"]
                idx = geom["idx"]
                assert len(pos) % 3 == 0, "position not multiple of 3"
                assert len(nrm) == len(pos), "normal/position mismatch"
                assert max(idx) < len(pos) // 3 if idx else True, "index range"
                for v in pos:
                    assert math.isfinite(v), "non-finite position"
                prims.append({
                    "attributes": {
                        "POSITION": accessor_float(pos, "VEC3", 3, True),
                        "NORMAL": accessor_float(nrm, "VEC3", 3),
                    },
                    "indices": accessor_idx(idx),
                    "material": mat_index.get(mname, 0),
                    "mode": 4,
                })
            json_out["meshes"].append({"primitives": prims})

        # nodes
        for n in self.nodes:
            node = {"name": n["name"]}
            if n["mesh"] is not None:
                node["mesh"] = n["mesh"]
            if n["children"]:
                node["children"] = n["children"]
            node["translation"] = n["t"]
            node["rotation"] = n["r"]
            node["scale"] = n["s"]
            if n["extras"]:
                node["extras"] = n["extras"]
            json_out["nodes"].append(node)
        roots = [i for i, n in enumerate(self.nodes) if n["parent"] is None]
        json_out["scenes"][0]["nodes"] = roots

        # animations
        if self.animations:
            anims = []
            for anim in self.animations:
                samplers = []
                channels = []
                for ch in anim["channels"]:
                    node_index = next(
                        i for i, n in enumerate(self.nodes)
                        if n["name"] == ch["node"])
                    comps = 4 if ch["path"] == "rotation" else 3
                    input_off = accessor_float(ch["times"], "SCALAR", 1,
                                               with_bounds=True)
                    output_off = accessor_float(ch["values"],
                                                "VEC4" if comps == 4 else "VEC3",
                                                comps)
                    samplers.append({
                        "input": input_off, "output": output_off,
                        "interpolation": ch.get("interpolation", "LINEAR"),
                    })
                    channels.append({
                        "sampler": len(samplers) - 1,
                        "target": {"node": node_index, "path": ch["path"]},
                    })
                anims.append({"name": anim["name"], "samplers": samplers,
                              "channels": channels})
            json_out["animations"] = anims

        payload = b"".join(bin_parts)
        json_out["buffers"] = [{"byteLength": len(payload)}]
        return json_out, payload

    def write_glb(self, path):
        json_out, payload = self._build_json_bin()
        json_bytes = json.dumps(json_out, separators=(",", ":")).encode("utf-8")
        json_pad = (4 - (len(json_bytes) % 4)) % 4
        bin_pad = (4 - (len(payload) % 4)) % 4
        total = 12 + 8 + len(json_bytes) + json_pad + 8 + len(payload) + bin_pad
        out = bytearray()
        out += struct.pack("<III", 0x46546C67, 2, total)
        out += struct.pack("<II", len(json_bytes) + json_pad, 0x4E4F534A)
        out += json_bytes + b" " * json_pad
        out += struct.pack("<II", len(payload) + bin_pad, 0x004E4942)
        out += payload + b"\x00" * bin_pad
        assert len(out) == total
        with open(path, "wb") as f:
            f.write(out)
        return total


def quat_z(angle):
    """Quaternion rotating about +Z."""
    return [0.0, 0.0, math.sin(angle / 2), math.cos(angle / 2)]


def spin_channel(node, duration, turns=1.0, reverse=False, phase=0.0):
    """Rotation channel: `turns` revolutions about Z over `duration`s."""
    times = [0.0, duration / 2, duration]
    sign = -1.0 if reverse else 1.0
    vals = []
    for t in times:
        a = phase + sign * turns * TAU * (t / duration) if duration else phase
        vals += quat_z(a)
    return {"node": node, "path": "rotation", "times": times,
            "values": vals, "interpolation": "LINEAR"}


def translate_channel(node, times, points, path="translation"):
    vals = []
    for p in points:
        vals += list(p)
    return {"node": node, "path": path, "times": list(times),
            "values": vals, "interpolation": "LINEAR"}


# --------------------------------------------------------------------------
# extra helpers used by the model builders
# --------------------------------------------------------------------------

def rotate_x(g, angle):
    c, s = math.cos(angle), math.sin(angle)
    out = _empty()
    out["pos"] = list(g["pos"])
    out["nrm"] = list(g["nrm"])
    out["idx"] = list(g["idx"])
    for i in range(0, len(out["pos"]), 3):
        y, z = out["pos"][i + 1], out["pos"][i + 2]
        out["pos"][i + 1] = y * c - z * s
        out["pos"][i + 2] = y * s + z * c
        ny, nz = out["nrm"][i + 1], out["nrm"][i + 2]
        out["nrm"][i + 1] = ny * c - nz * s
        out["nrm"][i + 2] = ny * s + nz * c
    return out


def rotate_y(g, angle):
    c, s = math.cos(angle), math.sin(angle)
    out = _empty()
    out["pos"] = list(g["pos"])
    out["nrm"] = list(g["nrm"])
    out["idx"] = list(g["idx"])
    for i in range(0, len(out["pos"]), 3):
        x, z = out["pos"][i], out["pos"][i + 2]
        out["pos"][i] = x * c + z * s
        out["pos"][i + 2] = -x * s + z * c
        nx, nz = out["nrm"][i], out["nrm"][i + 2]
        out["nrm"][i] = nx * c + nz * s
        out["nrm"][i + 2] = -nx * s + nz * c
    return out


def mirror_z(g):
    out = _empty()
    out["pos"] = list(g["pos"])
    out["nrm"] = list(g["nrm"])
    out["idx"] = list(g["idx"])
    for i in range(0, len(out["pos"]), 3):
        out["pos"][i + 2] = -out["pos"][i + 2]
        out["nrm"][i + 2] = -out["nrm"][i + 2]
    # flip winding
    idx = out["idx"]
    for k in range(0, len(idx), 3):
        idx[k + 1], idx[k + 2] = idx[k + 2], idx[k + 1]
    return out


def sweep_circle(path, radius, seg=14):
    """Sweep a circle of `radius` along a 3D `path` (list of (x,y,z)).
    Cross-section plane: perpendicular to the path direction, using the
    path's local radial frame (Z-up paths use X/Y). Used for the pump
    volute spiral."""
    g = _empty()
    n = len(path)
    # tangents
    tans = []
    for i in range(n):
        a = path[max(0, i - 1)]
        b = path[min(n - 1, i + 1)]
        d = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
        ln = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2) or 1.0
        tans.append((d[0] / ln, d[1] / ln, d[2] / ln))
    for i in range(n):
        px, py, pz = path[i]
        tx, ty, tz = tans[i]
        # frame: pick up not parallel to tangent
        ux, uy, uz = (0.0, 0.0, 1.0)
        if abs(tz) > 0.9:
            ux, uy, uz = (1.0, 0.0, 0.0)
        # b1 = tangent × up
        b1 = (ty * uz - tz * uy, tz * ux - tx * uz, tx * uy - ty * ux)
        l1 = math.sqrt(b1[0] ** 2 + b1[1] ** 2 + b1[2] ** 2) or 1.0
        b1 = (b1[0] / l1, b1[1] / l1, b1[2] / l1)
        b2 = (ty * b1[2] - tz * b1[1],
              tz * b1[0] - tx * b1[2],
              tx * b1[1] - ty * b1[0])
        for j in range(seg):
            a = j / seg * TAU
            ca, sa = math.cos(a), math.sin(a)
            nx = b1[0] * ca + b2[0] * sa
            ny = b1[1] * ca + b2[1] * sa
            nz = b1[2] * ca + b2[2] * sa
            _push(g, [px + radius * nx, py + radius * ny, pz + radius * nz],
                  [nx, ny, nz])
    for i in range(n - 1):
        for j in range(seg):
            j2 = (j + 1) % seg
            a = i * seg + j
            b = i * seg + j2
            c = (i + 1) * seg + j
            d = (i + 1) * seg + j2
            g["idx"] += [a, c, b, b, c, d]
    return g


STEEL = (0.72, 0.74, 0.78, 1.0)
STEEL_DARK = (0.42, 0.45, 0.50, 1.0)
POLISHED = (0.85, 0.87, 0.90, 1.0)
BRASS = (0.85, 0.62, 0.22, 1.0)
IRON = (0.35, 0.36, 0.38, 1.0)
BLUE = (0.06, 0.32, 0.70, 1.0)
GREEN = (0.13, 0.42, 0.30, 1.0)
RED = (0.62, 0.16, 0.14, 1.0)
GASKET = (0.12, 0.12, 0.13, 1.0)


# --------------------------------------------------------------------------
# Model builders — one function per shipped model
# --------------------------------------------------------------------------

def build_bearing_6204():
    s = Scene()
    steel = s.material("steel-races", STEEL, 0.9, 0.30)
    ball_m = s.material("steel-balls", POLISHED, 0.95, 0.18)
    cage_m = s.material("brass-cage", BRASS, 0.85, 0.35)

    r_bore, r_in_out = 0.010, 0.0145       # inner race: 20 mm bore
    r_out_in, r_out = 0.0175, 0.0235       # outer race: 47 mm OD
    half_w = 0.007                         # 14 mm width

    inner = tube(r_bore, r_in_out, -half_w, half_w, seg=52)
    outer = tube(r_out_in, r_out, -half_w, half_w, seg=52)

    balls = _empty()
    r_pitch = (r_in_out + r_out_in) / 2
    ball_r = 0.003175                      # 6.35 mm balls (generic)
    for k in range(8):
        a = k / 8 * TAU
        balls = merge(balls, sphere(
            ball_r, center=(r_pitch * math.cos(a), r_pitch * math.sin(a), 0),
            lat=7, lon=12))
    cage = torus(r_pitch, 0.0016, seg_u=44, seg_v=8)

    s.add("inner-race", [(inner, steel)],
          extras={"label": "Inner race",
                  "explode": [0, 0, -1], "explodeDist": 0.015})
    s.add("outer-race", [(outer, steel)],
          extras={"label": "Outer race",
                  "explode": [0, 0, 1], "explodeDist": 0.015})
    s.add("rolling-elements", [(balls, ball_m)],
          extras={"label": "8 × ball rolling elements",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("cage", [(cage, cage_m)],
          extras={"label": "Brass cage",
                  "explode": [0, 0, 1], "explodeDist": 0.010})
    s.animate("bearing-spin", [
        spin_channel("inner-race", 4.0, turns=1.0),
        spin_channel("cage", 4.0, turns=0.6),
        spin_channel("rolling-elements", 4.0, turns=1.0),
    ])
    return s


def build_fastener_hex_m12():
    s = Scene()
    zinc = s.material("zinc-steel", (0.60, 0.63, 0.68, 1.0), 0.8, 0.42)
    nut_m = s.material("nut-steel", (0.50, 0.53, 0.58, 1.0), 0.8, 0.5)
    wash_m = s.material("washer-steel", (0.66, 0.68, 0.72, 1.0), 0.7, 0.55)

    shank_r = 0.006          # M12 → 12 mm diameter
    shank_len = 0.060        # 60 mm under head
    head = extrude(hexagon(0.01039), shank_len, shank_len + 0.0075)
    shank = cylinder(shank_r, 0.0, shank_len, seg=36)
    thread = helix_ribbon(shank_r, 0.002, 0.032, pitch=0.00175)
    shank_g = merge(shank, thread)
    # nut: hex ring (M12 nut:19 mm across flats → R = 11 mm)
    nut = extrude_ring(hexagon(0.011), circle_poly(shank_r + 0.001, 24),
                       0.030, 0.030 + 0.0108)
    washer = tube(0.0066, 0.012, 0.0280, 0.0280 + 0.0016, seg=36)

    s.add("head", [(head, zinc)],
          extras={"label": "Hex head (M12)",
                  "explode": [0, 0, 1], "explodeDist": 0.055})
    s.add("shank", [(shank_g, zinc)],
          extras={"label": "Shank with schematic thread rib",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("nut", [(nut, nut_m)],
          extras={"label": "Hex nut (M12)",
                  "explode": [0, 0, 1], "explodeDist": 0.030})
    s.add("washer", [(washer, wash_m)],
          extras={"label": "Flat washer",
                  "explode": [0, 0, 1], "explodeDist": 0.016})
    s.animate("nut-travel", [
        translate_channel("nut", [0.0, 2.0, 4.0],
                          [(0, 0, 0.030), (0, 0, 0.006), (0, 0, 0.030)]),
    ])
    return s


def _gear_node(s, name, module, teeth, bore_r, face_half, label,
               explode_dir, explode_dist):
    profile, r_p, r_a, r_f = gear_profile(module, teeth)
    inner = circle_poly(bore_r, 28)
    g = extrude_ring(profile, inner, -face_half, face_half)
    node = s.add(name, [(g, s.material("gear-steel", (0.55, 0.58, 0.63, 1.0),
                                       0.85, 0.40))],
                 extras={"label": label,
                         "explode": explode_dir, "explodeDist": explode_dist,
                         "teeth": teeth, "module_mm": module * 1000,
                         "toothForm": "schematic-trapezoid"})
    return node, r_p


def build_gear_assembly():
    s = Scene()
    shaft_m = s.material("shaft-steel", STEEL_DARK, 0.85, 0.45)
    module = 0.002
    # pinion 20T (pd 40 mm), gear 40T (pd 80 mm) → centre distance 60 mm
    s.add("pinion", [], translation=(-0.030, 0, 0))
    # replace placeholder with real primitives (add() above created an
    # empty node; rebuild properly instead)
    s.nodes.pop()
    _, _ = _gear_node(s, "pinion", module, 20, 0.004, 0.006,
                      "Pinion — 20 teeth, module 2 (schematic teeth)",
                      [-1, 0, 0], 0.035)
    s.nodes[-1]["t"] = [-0.030, 0, 0]
    _gear_node(s, "gear", module, 40, 0.006, 0.006,
               "Gear — 40 teeth, module 2 (schematic teeth)",
               [1, 0, 0], 0.035)
    s.nodes[-1]["t"] = [0.030, 0, 0]

    shaft_a = merge(cylinder(0.004, -0.055, 0.055, seg=28),
                    translate(tube(0.004, 0.008, -0.008, 0.008, seg=28,
                                   caps=False), 0, 0, 0))
    shaft_b = merge(cylinder(0.006, -0.055, 0.055, seg=28),
                    tube(0.006, 0.010, -0.009, 0.009, seg=28, caps=False))
    s.add("shaft-drive", [(shaft_a, shaft_m)],
          translation=(-0.030, 0, 0),
          extras={"label": "Drive shaft (pinion)",
                  "explode": [-1, 0, 0], "explodeDist": 0.055})
    s.add("shaft-driven", [(shaft_b, shaft_m)],
          translation=(0.030, 0, 0),
          extras={"label": "Driven shaft (gear)",
                  "explode": [1, 0, 0], "explodeDist": 0.055})
    s.animate("meshing", [
        spin_channel("pinion", 6.0, turns=2.0),
        spin_channel("gear", 6.0, turns=1.0, reverse=True,
                     phase=math.pi / 20),  # approximate tooth phasing
        spin_channel("shaft-drive", 6.0, turns=2.0),
        spin_channel("shaft-driven", 6.0, turns=1.0, reverse=True),
    ])
    return s


def build_shaft_stepped():
    s = Scene()
    steel = s.material("shaft-steel", (0.58, 0.61, 0.66, 1.0), 0.85, 0.42)
    key_m = s.material("key-steel", (0.50, 0.52, 0.56, 1.0), 0.8, 0.5)

    body = merge(
        tube(0.0, 0.015, -0.090, -0.050, seg=40),
        tube(0.0, 0.012, -0.050, 0.020, seg=40),
        tube(0.0, 0.010, 0.020, 0.060, seg=40),
        tube(0.0, 0.008, 0.060, 0.090, seg=40),
    )
    # shoulder faces between steps (annular rings)
    shoulder1 = tube(0.012, 0.015, -0.050, -0.048, seg=40, caps=False)
    shoulder2 = tube(0.010, 0.012, 0.020, 0.022, seg=40, caps=False)
    shoulder3 = tube(0.008, 0.010, 0.060, 0.062, seg=40, caps=False)
    shaft = merge(body, shoulder1, shoulder2, shoulder3)

    # seated parallel key on the Ø24 section (key seat shown by the key;
    # no material removal is modelled — disclosed as schematic)
    key = box(0, 0.012, -0.015, 0.004, 0.0035, 0.020)

    s.add("shaft", [(shaft, steel)],
          extras={"label": "Stepped shaft",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("key", [(key, key_m)],
          extras={"label": "Parallel key (seated; seat is schematic)",
                  "explode": [0, 1, 0], "explodeDist": 0.030})
    # key rides with the shaft
    s.nodes[1]["parent"] = 0
    s.nodes[0]["children"].append(1)
    s.animate("shaft-rotation", [
        spin_channel("shaft", 3.0, turns=1.0),
    ])
    return s


def build_pulley_v_belt():
    s = Scene()
    cast = s.material("cast-iron", (0.30, 0.32, 0.36, 1.0), 0.6, 0.62)
    belt_m = s.material("belt-rubber", GASKET, 0.05, 0.9)
    steel = s.material("shaft-steel", STEEL_DARK, 0.85, 0.45)

    # sheave: bore wall + faces + V groove on the rim (pitch Ø125 mm)
    profile = [
        (0.008, -0.015), (0.008, 0.015), (0.0625, 0.015),
        (0.0625, 0.009), (0.0535, 0.0045), (0.0625, 0.0),
        (0.0535, -0.0045), (0.0625, -0.009), (0.0625, -0.015),
    ]
    sheave = lathe(profile, seg=52)
    belt = torus(0.0575, 0.0052, seg_u=52, seg_v=10)
    shaft = cylinder(0.007, -0.050, 0.050, seg=32)

    s.add("sheave", [(sheave, cast)],
          extras={"label": "V-belt sheave — pitch Ø125 mm",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("belt", [(belt, belt_m)],
          extras={"label": "V-belt (round-section band, schematic)",
                  "explode": [0, 0, 1], "explodeDist": 0.050})
    s.add("shaft", [(shaft, steel)],
          extras={"label": "Shaft",
                  "explode": [0, 0, -1], "explodeDist": 0.045})
    s.animate("drive", [
        spin_channel("sheave", 3.0, turns=2.0),
        spin_channel("shaft", 3.0, turns=2.0),
        spin_channel("belt", 3.0, turns=2.0),
    ])
    return s


def build_coupling_jaw():
    s = Scene()
    hub_m = s.material("coupling-steel", (0.44, 0.47, 0.52, 1.0), 0.8, 0.48)
    spider_m = s.material("spider-elastomer", (0.85, 0.55, 0.15, 1.0),
                          0.05, 0.85)

    # hub: body + flange + three jaws (all one component per hub)
    body = tube(0.010, 0.025, -0.040, 0.004, seg=40)
    flange = tube(0.010, 0.035, 0.004, 0.016, seg=40)
    jaws = _empty()
    for k in range(3):
        a = k / 3 * TAU
        j = box(0.024 * math.cos(a), 0.024 * math.sin(a), 0.023,
                0.014, 0.014, 0.014)
        jaws = merge(jaws, rotate_z(j, a))
    hub_a = merge(body, flange, jaws)
    hub_b = mirror_z(hub_a)

    # spider: three-lobe ring between the jaw sets
    lobes = []
    for k in range(6):
        a = k / 6 * TAU
        r = 0.030 if k % 2 == 0 else 0.020
        lobes.append((r * math.cos(a), r * math.sin(a)))
    spider = extrude_ring(lobes, circle_poly(0.011, 24),
                          -0.012, 0.012)

    s.add("hub-drive", [(hub_a, hub_m)],
          extras={"label": "Drive hub with jaws",
                  "explode": [0, 0, -1], "explodeDist": 0.050})
    s.add("hub-driven", [(hub_b, hub_m)],
          extras={"label": "Driven hub with jaws",
                  "explode": [0, 0, 1], "explodeDist": 0.050})
    s.add("spider", [(spider, spider_m)],
          extras={"label": "Elastomer spider insert",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.animate("coupling-rotation", [
        spin_channel("hub-drive", 3.0, turns=1.0),
        spin_channel("hub-driven", 3.0, turns=1.0),
    ])
    return s


def build_pump_end_suction():
    s = Scene()
    case_m = s.material("pump-casing", (0.18, 0.38, 0.60, 1.0), 0.5, 0.55)
    imp_m = s.material("impeller-bronze", (0.72, 0.52, 0.24, 1.0), 0.8, 0.42)
    steel = s.material("shaft-steel", STEEL_DARK, 0.85, 0.42)
    seal_m = s.material("seal-plate", (0.5, 0.52, 0.56, 1.0), 0.7, 0.5)

    # volute: Archimedean spiral sweep (radius grows toward discharge)
    path = []
    turns = 1.15
    steps = 56
    for i in range(steps + 1):
        t = i / steps
        a = t * turns * TAU
        r = 0.030 + 0.020 * t
        path.append((r * math.cos(a), r * math.sin(a), 0.0))
    volute = sweep_circle(path, 0.015, seg=14)
    # suction nozzle (axial, front) + flange
    suction = merge(cylinder(0.020, -0.075, -0.020, seg=36),
                    tube(0.020, 0.032, -0.082, -0.070, seg=36))
    # discharge nozzle (tangential, pointing +Y)
    discharge = translate(
        merge(cylinder(0.016, 0.030, 0.085, seg=32),
              tube(0.016, 0.028, 0.085, 0.095, seg=32)),
        0.045, 0.0, 0.0)
    discharge = rotate_x(discharge, -math.pi / 2)  # +Z → +Y
    casing = merge(volute, suction, discharge)

    # impeller: shroud disc + hub + six blades
    imp = merge(
        cylinder(0.034, -0.007, 0.007, seg=40, caps=True),
        tube(0.0, 0.014, -0.014, 0.014, seg=28),
    )
    blades = _empty()
    for k in range(6):
        b = box(0.022, 0.0, 0.0, 0.024, 0.004, 0.012)
        blades = merge(blades, rotate_z(
            translate(b, 0.017, 0, 0), k / 6 * TAU))
    imp = merge(imp, blades)

    shaft = cylinder(0.008, 0.014, 0.095, seg=32)
    seal = tube(0.010, 0.028, 0.020, 0.032, seg=36)

    s.add("casing", [(casing, case_m)],
          extras={"label": "Volute casing with suction/discharge flanges",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("impeller", [(imp, imp_m)],
          extras={"label": "Six-blade impeller (inside casing)",
                  "explode": [0, 0, -1], "explodeDist": 0.075})
    s.add("seal-plate", [(seal, seal_m)],
          extras={"label": "Seal plate",
                  "explode": [0, 0, 1], "explodeDist": 0.035})
    s.add("shaft", [(shaft, steel)],
          extras={"label": "Pump shaft",
                  "explode": [0, 0, 1], "explodeDist": 0.065})
    s.animate("impeller-spin", [
        spin_channel("impeller", 2.0, turns=3.0),
        spin_channel("shaft", 2.0, turns=3.0),
    ])
    return s


def build_valve_gate():
    s = Scene()
    body_m = s.material("valve-body", (0.24, 0.30, 0.44, 1.0), 0.7, 0.5)
    bonnet_m = s.material("bonnet", (0.30, 0.36, 0.50, 1.0), 0.7, 0.5)
    stem_m = s.material("stem-steel", POLISHED, 0.9, 0.3)
    wheel_m = s.material("handwheel", RED, 0.4, 0.55)
    gate_m = s.material("gate-disc", (0.62, 0.64, 0.68, 1.0), 0.85, 0.4)

    # body: horizontal run along X + central cavity bulge + end flanges
    run = rotate_y(cylinder(0.028, -0.080, 0.080, seg=36), math.pi / 2)
    bulge = sphere(0.042, center=(0, 0, 0), lat=8, lon=16)
    fa = translate(rotate_y(tube(0.028, 0.050, -0.016, 0.000, seg=36),
                            math.pi / 2), -0.088, 0, 0)
    fb = translate(rotate_y(tube(0.028, 0.050, -0.016, 0.000, seg=36),
                            math.pi / 2), 0.088, 0, 0)
    body = merge(run, bulge, fa, fb)

    bonnet = merge(
        cylinder(0.022, 0.040, 0.078, seg=36),
        tube(0.022, 0.036, 0.078, 0.086, seg=36),
    )
    stem = merge(cylinder(0.006, 0.086, 0.150, seg=24),
                 cylinder(0.004, 0.150, 0.162, seg=20))
    # handwheel: rim + hub + three spokes
    rim = torus(0.045, 0.005, seg_u=44, seg_v=10, center=(0, 0, 0.155),
                axis="z")
    hub = tube(0.005, 0.014, 0.149, 0.161, seg=24)
    spokes = _empty()
    for k in range(3):
        sp = box(0.0225, 0, 0.155, 0.045, 0.006, 0.006)
        spokes = merge(spokes, rotate_z(sp, k / 3 * TAU))
    wheel = merge(rim, hub, spokes)
    gate = box(0, 0, 0.006, 0.006, 0.052, 0.052)

    s.add("body", [(body, body_m)],
          extras={"label": "Valve body (DN50 nominal; envelope generic)",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("gate", [(gate, gate_m)],
          extras={"label": "Gate disc (slides to open)",
                  "explode": [0, 0, 1], "explodeDist": 0.020})
    s.add("bonnet", [(bonnet, bonnet_m)],
          extras={"label": "Bonnet",
                  "explode": [0, 0, 1], "explodeDist": 0.045})
    s.add("stem", [(stem, stem_m)],
          extras={"label": "Stem",
                  "explode": [0, 0, 1], "explodeDist": 0.075})
    s.add("handwheel", [(wheel, wheel_m)],
          extras={"label": "Handwheel",
                  "explode": [0, 0, 1], "explodeDist": 0.110})
    s.animate("open-close", [
        spin_channel("handwheel", 4.0, turns=2.0),
        spin_channel("stem", 4.0, turns=2.0),
        translate_channel("gate", [0.0, 2.0, 4.0],
                          [(0, 0, 0.006), (0, 0, 0.050), (0, 0, 0.006)]),
    ])
    return s


def build_cylinder_hydraulic():
    s = Scene()
    barrel_m = s.material("barrel", (0.55, 0.57, 0.60, 1.0), 0.8, 0.45)
    piston_m = s.material("piston", (0.70, 0.72, 0.75, 1.0), 0.9, 0.3)
    rod_m = s.material("chromed-rod", POLISHED, 0.95, 0.15)
    cap_m = s.material("end-caps", (0.35, 0.40, 0.48, 1.0), 0.7, 0.5)

    # geometry pre-positioned in local space; node translations are 0 so
    # animation channels can carry the full translation (glTF semantics).
    barrel = tube(0.0315, 0.0365, -0.100, 0.060, seg=48)
    rear = merge(
        tube(0.0, 0.0365, -0.112, -0.100, seg=44),
        box(0, 0, -0.122, 0.030, 0.016, 0.024),
        torus(0.014, 0.005, seg_u=28, seg_v=8, center=(0, 0, -0.134),
              axis="y"),
    )
    piston = merge(
        cylinder(0.0305, 0.018, 0.044, seg=44),
        tube(0.0305, 0.0315, 0.044, 0.046, seg=44, caps=False),
    )
    rod = merge(
        cylinder(0.016, 0.046, 0.190, seg=36),
        cylinder(0.012, 0.190, 0.202, seg=28),
        box(0, 0.016, 0.210, 0.014, 0.010, 0.020),
        torus(0.012, 0.005, seg_u=26, seg_v=8, center=(0, 0.028, 0.210),
              axis="y"),
    )
    front = merge(
        tube(0.018, 0.0365, 0.060, 0.086, seg=44),
        tube(0.018, 0.026, 0.086, 0.094, seg=36),
    )

    s.add("barrel", [(barrel, barrel_m)],
          extras={"label": "Cylinder barrel (Ø63 bore, generic)",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("piston", [(piston, piston_m)],
          extras={"label": "Piston",
                  "explode": [0, 0, 1], "explodeDist": 0.060})
    s.add("front-cap", [(front, cap_m)],
          extras={"label": "Front end cap / gland",
                  "explode": [0, 0, 1], "explodeDist": 0.045})
    s.add("rod", [(rod, rod_m)],
          extras={"label": "Chrome rod with rod eye",
                  "explode": [0, 0, 1], "explodeDist": 0.120})
    s.add("rear-mount", [(rear, cap_m)],
          extras={"label": "Rear clevis mount",
                  "explode": [0, 0, -1], "explodeDist": 0.055})
    s.animate("extend-retract", [
        translate_channel("rod", [0.0, 2.0, 4.0],
                          [(0, 0, 0), (0, 0, 0.060), (0, 0, 0)]),
        translate_channel("piston", [0.0, 2.0, 4.0],
                          [(0, 0, 0), (0, 0, 0.060), (0, 0, 0)]),
    ])
    return s


def build_gearbox_spur():
    s = Scene()
    case_m = s.material("gearbox-case", (0.30, 0.44, 0.56, 1.0), 0.55, 0.6)
    cover_m = s.material("gearbox-cover", (0.26, 0.38, 0.50, 1.0), 0.55, 0.62)
    gear_m = s.material("gear-steel", (0.55, 0.58, 0.63, 1.0), 0.85, 0.40)
    shaft_m = s.material("shaft-steel", STEEL_DARK, 0.85, 0.45)

    housing = merge(
        box(0, 0, 0, 0.150, 0.120, 0.086),
        # bearing bosses on the -Z face, axes along Z (matching shafts)
        translate(tube(0.014, 0.024, -0.055, -0.041, seg=28, caps=False),
                  -0.026, 0, 0),
        translate(tube(0.018, 0.028, -0.055, -0.041, seg=28, caps=False),
                  0.026, 0, 0),
        translate(tube(0.014, 0.024, 0.041, 0.052, seg=28, caps=False),
                  -0.026, 0, 0),
        translate(tube(0.018, 0.028, 0.041, 0.052, seg=28, caps=False),
                  0.026, 0, 0),
    )
    cover = box(0, 0, 0.047, 0.150, 0.120, 0.008)

    module = 0.0018
    profile_p, _, _, _ = gear_profile(module, 16)
    pinion = extrude_ring(profile_p, circle_poly(0.005, 24), -0.005, 0.005)
    profile_g, _, _, _ = gear_profile(module, 32)
    gear = extrude_ring(profile_g, circle_poly(0.009, 28), -0.005, 0.005)

    input_shaft = merge(cylinder(0.005, -0.075, 0.030, seg=28),
                        cylinder(0.008, -0.075, -0.060, seg=28))
    output_shaft = merge(cylinder(0.008, -0.030, 0.075, seg=28),
                         cylinder(0.011, 0.060, 0.075, seg=28))

    s.add("housing", [(housing, case_m)],
          extras={"label": "Gearbox housing with bearing bosses",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("cover", [(cover, cover_m)],
          extras={"label": "Inspection cover",
                  "explode": [0, 0, 1], "explodeDist": 0.060})
    s.add("pinion", [(pinion, gear_m)],
          translation=(-0.026, 0, 0.0),
          extras={"label": "Input pinion — 16 teeth (schematic)",
                  "explode": [-1, 0, 0], "explodeDist": 0.030,
                  "toothForm": "schematic-trapezoid"})
    s.add("gear", [(gear, gear_m)],
          translation=(0.026, 0, 0.0),
          extras={"label": "Output gear — 32 teeth (schematic), 2:1",
                  "explode": [1, 0, 0], "explodeDist": 0.030,
                  "toothForm": "schematic-trapezoid"})
    s.add("input-shaft", [(input_shaft, shaft_m)],
          translation=(-0.026, 0, 0),
          extras={"label": "Input shaft",
                  "explode": [0, 0, -1], "explodeDist": 0.055})
    s.add("output-shaft", [(output_shaft, shaft_m)],
          translation=(0.026, 0, 0),
          extras={"label": "Output shaft",
                  "explode": [0, 0, 1], "explodeDist": 0.055})
    s.animate("gear-train", [
        spin_channel("pinion", 6.0, turns=3.0),
        spin_channel("input-shaft", 6.0, turns=3.0),
        spin_channel("gear", 6.0, turns=1.5, reverse=True,
                     phase=math.pi / 16),
        spin_channel("output-shaft", 6.0, turns=1.5, reverse=True),
    ])
    return s


def build_motor_industrial():
    s = Scene()
    blue = s.material("motor-blue", BLUE, 0.45, 0.52)
    dark = s.material("motor-dark", (0.14, 0.15, 0.17, 1.0), 0.5, 0.6)
    steel = s.material("shaft-steel", POLISHED, 0.9, 0.3)
    foot_m = s.material("foot-steel", (0.30, 0.32, 0.36, 1.0), 0.7, 0.55)

    # housing: finned stator barrel + end bells (one component)
    barrel = tube(0.0, 0.045, -0.095, 0.080, seg=48)
    fins = _empty()
    for i in range(9):
        z = -0.080 + i * 0.018
        fins = merge(fins, torus(0.0465, 0.0022, seg_u=44, seg_v=6,
                                 center=(0, 0, z)))
    front_bell = lathe([
        (0.045, 0.080), (0.044, 0.092), (0.036, 0.104), (0.020, 0.108),
        (0.014, 0.108),
    ], seg=44)
    rear_bell = lathe([
        (0.014, -0.095), (0.020, -0.098), (0.036, -0.104), (0.046, -0.116),
        (0.048, -0.140), (0.040, -0.152), (0.020, -0.156), (0.010, -0.156),
    ], seg=44)
    housing = merge(barrel, fins, front_bell, rear_bell)

    terminal = merge(
        box(0, 0.050, 0.012, 0.048, 0.030, 0.058),
        box(0, 0.067, 0.012, 0.052, 0.006, 0.062),
    )
    shaft = merge(
        cylinder(0.008, 0.104, 0.185, seg=32),
        box(0, 0.008, 0.160, 0.004, 0.003, 0.030),  # key flat marker
    )
    feet = merge(
        box(-0.052, -0.055, -0.030, 0.030, 0.026, 0.150),
        box(0.052, -0.055, -0.030, 0.030, 0.026, 0.150),
        box(-0.052, -0.068, -0.090, 0.036, 0.012, 0.050),
        box(0.052, -0.068, -0.090, 0.036, 0.012, 0.050),
    )
    fan = lathe([
        (0.010, -0.156), (0.030, -0.160), (0.044, -0.170), (0.048, -0.184),
        (0.040, -0.194), (0.020, -0.198), (0.008, -0.198),
    ], seg=40)

    s.add("housing", [(housing, blue)],
          extras={"label": "Finned motor housing (generic industrial motor)",
                  "explode": [0, 0, 0], "explodeDist": 0.0})
    s.add("terminal-box", [(terminal, dark)],
          extras={"label": "Terminal box",
                  "explode": [0, 1, 0], "explodeDist": 0.045})
    s.add("mounting-feet", [(feet, foot_m)],
          extras={"label": "Mounting feet",
                  "explode": [0, -1, 0], "explodeDist": 0.045})
    s.add("shaft", [(shaft, steel)],
          extras={"label": "Output shaft with key",
                  "explode": [0, 0, 1], "explodeDist": 0.045})
    s.add("fan-cover", [(fan, dark)],
          extras={"label": "Fan cover",
                  "explode": [0, 0, -1], "explodeDist": 0.055})
    s.animate("shaft-rotation", [
        spin_channel("shaft", 3.0, turns=3.0),
    ])
    return s


# --------------------------------------------------------------------------
# Registry + manifest
# --------------------------------------------------------------------------

LICENCE_HUMAN = (
    "Original procedural geometry created for Workshop Pro Phase 08; "
    "released with the application under the project licence — "
    "redistribution permitted with the app."
)

ANIM_DESCRIPTIONS = {
    "bearing-6204": "Inner race, cage and rolling elements spin about the "
                    "bearing axis (educational playback).",
    "fastener-hex-m12x60": "Nut travels along the threaded shank "
                           "(assembly motion demonstration).",
    "gear-assembly-20-40": "Pinion and gear counter-rotate at the drawn "
                           "2:1 ratio — visualisation only, tooth contact "
                           "is not simulated.",
    "shaft-stepped": "Shaft and seated key rotate about the shaft axis.",
    "pulley-v-belt-125": "Sheave and shaft rotate; belt follows "
                         "(loop band shows no tread motion).",
    "coupling-jaw": "Both hubs rotate together — torque path "
                    "visualisation.",
    "pump-end-suction": "Impeller and shaft spin about the pump axis "
                       "(visualisation; no fluid behaviour).",
    "valve-gate-dn50": "Handwheel and stem rotate while the gate lifts to "
                       "open and returns to close.",
    "cylinder-hydraulic-63": "Rod and piston extend and retract together "
                            "inside the barrel (kinematic demo only).",
    "gearbox-spur-2to1": "Input train spins3× while the output train "
                         "spins1.5× in reverse — the drawn2:1 ratio, "
                         "not a contact simulation.",
    "motor-industrial-blue": "Output shaft rotates about its axis "
                             "(visualisation; no electrical or thermal "
                             "behaviour modelled).",
}

MODELS = [
    {
        "id": "bearing-6204",
        "family": "bearings",
        "name": "Deep-groove ball bearing 6204",
        "file": "bearing-6204.glb",
        "builder": build_bearing_6204,
        "description": "Four-part bearing: inner race, outer race, eight "
                       "ball rolling elements and a brass cage. Internal "
                       "geometry is simplified for education.",
        "tags": ["bearing", "ball-bearing", "6204", "rotating-element"],
        "dimensions": [
            ("Bore diameter", 20.0, "mm", "catalogue-verified",
             "6204 envelope confirmed against the Phase 02 component "
             "catalogue"),
            ("Outside diameter", 47.0, "mm", "catalogue-verified",
             "6204 envelope confirmed against the Phase 02 component "
             "catalogue"),
            ("Width", 14.0, "mm", "catalogue-verified",
             "6204 envelope confirmed against the Phase 02 component "
             "catalogue"),
            ("Ball diameter", 6.35, "mm", "generic-educational",
             "Representative ball size — internal geometry simplified"),
            ("Ball count", 8.0, "count", "generic-educational", None),
        ],
    },
    {
        "id": "fastener-hex-m12x60",
        "family": "fasteners",
        "name": "Hex bolt M12×60 with nut and washer",
        "file": "fastener-hex-m12x60.glb",
        "builder": build_fastener_hex_m12,
        "description": "Hex-head bolt with schematic thread rib, hex nut "
                       "and flat washer as separate components.",
        "tags": ["bolt", "fastener", "M12", "nut", "washer"],
        "dimensions": [
            ("Thread", 12.0, "mm", "standard-size",
             "ISO metric coarse M12 (pitch1.75 mm standard)"),
            ("Length under head", 60.0, "mm", "standard-size",
             "Common M12×60 length"),
            ("Head across flats", 18.0, "mm", "standard-size",
             "ISO hex head size for M12"),
            ("Nut across flats", 19.0, "mm", "standard-size",
             "ISO4032 size for M12"),
            ("Washer outside diameter", 24.0, "mm", "generic-educational",
             "Representative flat washer"),
        ],
    },
    {
        "id": "gear-assembly-20-40",
        "family": "gears",
        "name": "Gear assembly —20:40 spur, module2",
        "file": "gear-assembly-20-40.glb",
        "builder": build_gear_assembly,
        "description": "Pinion and gear on separate shafts. Tooth flanks "
                       "are a schematic trapezoid form, not involute "
                       "manufacturing geometry.",
        "tags": ["gear", "spur", "pinion", "assembly"],
        "dimensions": [
            ("Module", 2.0, "mm", "generic-educational", None),
            ("Pinion teeth", 20.0, "count", "generic-educational", None),
            ("Gear teeth", 40.0, "count", "generic-educational", None),
            ("Pinion pitch diameter", 40.0, "mm", "generic-educational", None),
            ("Gear pitch diameter", 80.0, "mm", "generic-educational", None),
            ("Face width", 12.0, "mm", "generic-educational", None),
        ],
    },
    {
        "id": "shaft-stepped",
        "family": "shafts",
        "name": "Stepped shaft with parallel key",
        "file": "shaft-stepped.glb",
        "builder": build_shaft_stepped,
        "description": "Four-step shaft with a seated parallel key. The "
                       "key seat is shown by the seated key; no material "
                       "removal is modelled (schematic).",
        "tags": ["shaft", "stepped", "key"],
        "dimensions": [
            ("Overall length", 180.0, "mm", "generic-educational", None),
            ("Largest diameter", 30.0, "mm", "generic-educational", None),
            ("Journal diameters", 24.0, "mm", "generic-educational",
             "Steps:24 /20 /16 mm"),
            ("Key section", 4.0, "mm", "generic-educational",
             "4×3.5×20 mm parallel key (representative)"),
        ],
    },
    {
        "id": "pulley-v-belt-125",
        "family": "pulleys",
        "name": "V-belt pulley system — sheave and belt",
        "file": "pulley-v-belt-125.glb",
        "builder": build_pulley_v_belt,
        "description": "V-groove sheave, belt band and shaft. The belt is "
                       "shown as a round-section band (schematic).",
        "tags": ["pulley", "sheave", "v-belt", "belt", "drive"],
        "dimensions": [
            ("Pitch diameter", 125.0, "mm", "generic-educational", None),
            ("Bore diameter", 16.0, "mm", "generic-educational", None),
            ("Groove angle", 40.0, "degree", "generic-educational",
             "Common V-belt groove angle"),
            ("Sheave width", 30.0, "mm", "generic-educational", None),
        ],
    },
    {
        "id": "coupling-jaw",
        "family": "couplings",
        "name": "Jaw coupling with elastomer spider",
        "file": "coupling-jaw.glb",
        "builder": build_coupling_jaw,
        "description": "Two jaw hubs with an elastomer spider insert as "
                       "three separate components.",
        "tags": ["coupling", "jaw", "spider", "flexible"],
        "dimensions": [
            ("Overall length", 80.0, "mm", "generic-educational", None),
            ("Outer diameter", 70.0, "mm", "generic-educational", None),
            ("Bore diameter", 20.0, "mm", "generic-educational", None),
            ("Jaw count", 3.0, "count", "generic-educational", None),
        ],
    },
    {
        "id": "pump-end-suction",
        "family": "pumps",
        "name": "Centrifugal pump — volute and impeller",
        "file": "pump-end-suction.glb",
        "builder": build_pump_end_suction,
        "description": "Volute casing with axial suction and top "
                       "discharge, six-blade impeller, seal plate and "
                       "shaft. Interior is visible through the section "
                       "plane.",
        "tags": ["pump", "centrifugal", "volute", "impeller"],
        "dimensions": [
            ("Impeller diameter", 68.0, "mm", "generic-educational", None),
            ("Suction flange outside diameter", 64.0, "mm",
             "generic-educational", None),
            ("Discharge flange outside diameter", 56.0, "mm",
             "generic-educational", None),
            ("Casing outside diameter", 110.0, "mm",
             "generic-educational", None),
        ],
    },
    {
        "id": "valve-gate-dn50",
        "family": "valves",
        "name": "Gate valve DN50",
        "file": "valve-gate-dn50.glb",
        "builder": build_valve_gate,
        "description": "Rising-stem gate valve: body, gate, bonnet, stem "
                       "and handwheel. Nominal size DN50 is a standard "
                       "designation; envelope dimensions are generic.",
        "tags": ["valve", "gate", "DN50", "handwheel"],
        "dimensions": [
            ("Nominal size", 50.0, "mm", "standard-size",
             "DN50 designation"),
            ("Face-to-face length", 200.0, "mm", "generic-educational",
             "Representative envelope"),
            ("Flange outside diameter", 100.0, "mm",
             "generic-educational", None),
            ("Handwheel diameter", 100.0, "mm", "generic-educational",
             None),
        ],
    },
    {
        "id": "cylinder-hydraulic-63",
        "family": "hydraulic-cylinders",
        "name": "Hydraulic cylinder — bore Ø63",
        "file": "cylinder-hydraulic-63.glb",
        "builder": build_cylinder_hydraulic,
        "description": "Double-acting cylinder: barrel, piston, chrome "
                       "rod with rod eye, front cap and rear clevis. No "
                       "fluid, seals or pressure behaviour is modelled.",
        "tags": ["cylinder", "hydraulic", "piston", "rod"],
        "dimensions": [
            ("Bore diameter", 63.0, "mm", "generic-educational", None),
            ("Rod diameter", 32.0, "mm", "generic-educational", None),
            ("Modelled stroke", 60.0, "mm", "generic-educational",
             "Animation travel distance in this model"),
            ("Barrel length", 160.0, "mm", "generic-educational", None),
        ],
    },
    {
        "id": "gearbox-spur-2to1",
        "family": "gearboxes",
        "name": "Spur gearbox2:1",
        "file": "gearbox-spur-2to1.glb",
        "builder": build_gearbox_spur,
        "description": "Two-stage-look housing with one16T pinion and one "
                       "32T gear on separate shafts. Tooth forms are "
                       "schematic.",
        "tags": ["gearbox", "spur", "housing", "reduction"],
        "dimensions": [
            ("Ratio", 2.0, "ratio", "generic-educational",
             "16T input to32T output"),
            ("Housing length", 150.0, "mm", "generic-educational", None),
            ("Housing width", 120.0, "mm", "generic-educational", None),
            ("Input shaft diameter", 10.0, "mm", "generic-educational",
             None),
            ("Output shaft diameter", 16.0, "mm", "generic-educational",
             None),
        ],
    },
    {
        "id": "motor-industrial-blue",
        "family": "workshop-machines",
        "name": "Industrial motor (generic)",
        "file": "motor-industrial-blue.glb",
        "builder": build_motor_industrial,
        "description": "Generic blue industrial motor: finned housing, "
                       "terminal box, mounting feet, output shaft with "
                       "key, fan cover. No manufacturer, power rating, "
                       "frame code or performance data is claimed.",
        "tags": ["motor", "electric-motor", "workshop-machine"],
        "dimensions": [
            ("Overall length", 383.0, "mm", "generic-educational", None),
            ("Housing diameter", 90.0, "mm", "generic-educational", None),
            ("Shaft diameter", 16.0, "mm", "generic-educational", None),
            ("Foot spacing", 104.0, "mm", "generic-educational", None),
        ],
    },
]


def measure_glb(path):
    """Read back a GLB we just wrote: triangle count, bytes, node names,
    animation durations — the manifest reports MEASURED values."""
    with open(path, "rb") as f:
        data = f.read()
    magic, version, length = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67 and version == 2, "bad GLB header"
    assert length == len(data), "length mismatch"
    json_len, json_type = struct.unpack_from("<II", data, 12)
    assert json_type == 0x4E4F534A, "missing JSON chunk"
    js = json.loads(data[20:20 + json_len].decode("utf-8"))
    tris = 0
    for mesh in js.get("meshes", []):
        for prim in mesh["primitives"]:
            acc = js["accessors"][prim["indices"]]
            tris += acc["count"] // 3
    anims = []
    for anim in js.get("animations", []):
        dur = 0.0
        for sampler in anim["samplers"]:
            acc = js["accessors"][sampler["input"]]
            # min/max present on our time accessors
            dur = max(dur, acc.get("max", [0])[0])
        anims.append((anim["name"], round(dur, 3)))
    nodes = [(n["name"], n.get("extras", {})) for n in js.get("nodes", [])]
    return {
        "triangles": tris,
        "bytes": len(data),
        "animations": anims,
        "nodes": nodes,
        "generator": js.get("asset", {}).get("generator", ""),
    }


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    manifest_models = []
    for spec in MODELS:
        scene = spec["builder"]()
        path = os.path.join(OUT_DIR, spec["file"])
        scene.write_glb(path)
        info = measure_glb(path)

        # component hierarchy measured from the written file
        with open(path, "rb") as f:
            data = f.read()
        json_len = struct.unpack_from("<I", data, 12)[0]
        js = json.loads(data[20:20 + json_len].decode("utf-8"))
        node_index = {n["name"]: i for i, n in enumerate(js["nodes"])}
        child_of = {}
        for i, n in enumerate(js["nodes"]):
            for c in n.get("children", []):
                child_of[c] = i
        components = []
        for i, n in enumerate(js["nodes"]):
            extras = n.get("extras", {})
            parent_i = child_of.get(i)
            components.append({
                "id": n["name"],
                "label": extras.get("label", n["name"]),
                "parentId": js["nodes"][parent_i]["name"]
                if parent_i is not None else None,
                "explodeDirection": extras.get("explode"),
                "explodeDistanceM": extras.get("explodeDist"),
            })

        animations = []
        for name, dur in info["animations"]:
            animations.append({
                "name": name,
                "durationSeconds": dur,
                "description": ANIM_DESCRIPTIONS.get(spec["id"], ""),
            })

        dims = [
            {"label": d[0], "value": d[1], "unit": d[2],
             "certainty": d[3], "note": d[4]}
            for d in spec["dimensions"]
        ]
        manifest_models.append({
            "id": spec["id"],
            "family": spec["family"],
            "name": spec["name"],
            "path": "assets/models/" + spec["file"],
            "description": spec["description"],
            "dimensions": dims,
            "scaleConvention":
                "glTF 1.0 =1 metre; all listed dimensions in millimetres",
            "source": "original-procedural",
            "licence": LICENCE_HUMAN,
            "attribution":
                "Workshop Pro Phase 08 procedural generator "
                "(docs/phase-08/model_generation/generate_models.py)",
            "geometryRevision": "g1",
            "components": components,
            "animations": animations,
            "explodeSupported": any(
                (c.get("explodeDistanceM") or 0) > 0 for c in components),
            "sectionCapability": "clip-plane",
            "triangleCount": info["triangles"],
            "byteSize": info["bytes"],
            "textureCount": 0,
            "reviewStatus": "pending-technical-review",
            "manufacturerValidated": False,
            "tags": spec["tags"],
            "nodeCount": len(js["nodes"]),
            "generator": info["generator"],
        })
        print("wrote %-32s %7d tris %8d bytes  %d nodes" % (
            spec["file"], info["triangles"], info["bytes"],
            len(js["nodes"])))

    manifest = {
        "schemaVersion": 1,
        "generatedBy":
            "docs/phase-08/model_generation/generate_models.py",
        "scaleConvention": "glTF 1.0 =1 metre",
        "reviewPolicy":
            "Every model ships with reviewStatus=pending-technical-review; "
            "public release requires owner sign-off.",
        "models": manifest_models,
    }
    out_path = os.path.join(OUT_DIR, "model_manifest.json")
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, sort_keys=False)
        f.write("\n")
    print("wrote model_manifest.json with %d models" % len(manifest_models))
    families = sorted({m["family"] for m in manifest_models})
    print("families (%d): %s" % (len(families), ", ".join(families)))


if __name__ == "__main__":
    sys.exit(main())
