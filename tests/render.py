#!/usr/bin/env python3
"""Rasterise the draw calls written by tests/headless.lua into PNG files.
Usage: python3 tests/render.py <dir with .jsonl files>"""
import json, sys, glob, os, struct, math
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
_fonts = {}
def font(size):
    size = max(6, int(round(size)))
    if size not in _fonts:
        try: _fonts[size] = ImageFont.truetype(FONT, size)
        except Exception: _fonts[size] = ImageFont.load_default()
    return _fonts[size]

def rgba(c):
    return tuple(int(max(0, min(1, v)) * 255) for v in c)


def draw_quad(img, dirname, d):
    """Crop before scaling to keep neighboring atlas strips out of the image."""
    x, y, w, h = d["src"]
    with Image.open(os.path.join(dirname, "atlas_%d.png" % d["atlas"])) as atlas:
        if atlas.size != tuple(d["size"]):
            raise ValueError("Quad texture dimensions do not match the atlas")
        card = atlas.crop((x, y, x + w, y + h)).convert("RGBA")
    tint = rgba(d["c"])
    if tint != (255, 255, 255, 255):
        card = ImageChops.multiply(card, Image.new("RGBA", card.size, tint))
    method = Image.NEAREST if d["filter"] == "nearest" else Image.BILINEAR
    card = card.resize((round(d["w"]), round(d["h"])), method)
    img.alpha_composite(card, (round(d["x"]), round(d["y"])))


_tex = {}
def load_tex(dirname, tid):
    """Texture mip chain (box filtered) as float arrays, level 0 first."""
    key = (dirname, tid)
    if key in _tex: return _tex[key]
    path = os.path.join(dirname, "tex_%d.rgb" % tid)
    if not os.path.exists(path):
        _tex[key] = None; return None
    raw = open(path, "rb").read()
    w, h = struct.unpack("<II", raw[:8])
    img = Image.frombytes("RGB", (w, h), raw[8:])
    chain = []
    while True:
        chain.append(np.asarray(img, dtype=np.float32) / 255.0)
        if img.size[0] <= 1: break
        img = img.resize((max(1, img.size[0] // 2), max(1, img.size[1] // 2)), Image.BOX)
    _tex[key] = chain
    return chain

def draw_mesh(canvas, dirname, d):
    """Rasterise the triangles of one mesh draw into canvas (H, W, 3 float)."""
    H, W, _ = canvas.shape
    chain = load_tex(dirname, d["tex"]) if d["tex"] else None
    verts = [[float(x) for x in v.split(",")] for v in d["v"]]
    for t in range(0, len(verts) - 2, 3):
        (x0, y0, u0, v0, r0, g0, b0), (x1, y1, u1, v1, r1, g1, b1), (x2, y2, u2, v2, r2, g2, b2) = verts[t:t + 3]
        minx = max(0, int(math.floor(min(x0, x1, x2)))); maxx = min(W - 1, int(math.ceil(max(x0, x1, x2))))
        miny = max(0, int(math.floor(min(y0, y1, y2)))); maxy = min(H - 1, int(math.ceil(max(y0, y1, y2))))
        if minx > maxx or miny > maxy: continue
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-9: continue
        xs = np.arange(minx, maxx + 1) + 0.5
        ys = np.arange(miny, maxy + 1) + 0.5
        X, Y = np.meshgrid(xs, ys)
        a = ((y1 - y2) * (X - x2) + (x2 - x1) * (Y - y2)) / den
        b = ((y2 - y0) * (X - x2) + (x0 - x2) * (Y - y2)) / den
        c = 1 - a - b
        eps = -0.02
        m = (a >= eps) & (b >= eps) & (c >= eps)
        if not m.any(): continue
        col = np.stack([a * r0 + b * r1 + c * r2, a * g0 + b * g1 + c * g2, a * b0 + b * b1 + c * b2], axis=-1)
        if chain is not None:
            u = a * u0 + b * u1 + c * u2
            v = a * v0 + b * v1 + c * v2
            # Mip level from texels per pixel (area ratio).
            area_px = abs(den) / 2
            area_uv = abs((u1 - u0) * (v2 - v0) - (u2 - u0) * (v1 - v0)) / 2 * chain[0].shape[0] * chain[0].shape[1]
            ratio = area_uv / max(area_px, 1e-6)
            lod = int(max(0, min(len(chain) - 1, round(0.5 * math.log2(max(ratio, 1))))))
            tex = chain[lod]
            th, tw = tex.shape[:2]
            ix = np.floor((u % 1.0) * tw).astype(int) % tw
            iy = np.floor((v % 1.0) * th).astype(int) % th
            col = col * tex[iy, ix]
        sub = canvas[miny:maxy + 1, minx:maxx + 1]
        sub[m] = np.clip(col[m], 0, 1)

def wrap(dr, text, f, width):
    out = []
    for para in text.split("\n"):
        line = ""
        for word in para.split(" "):
            trial = word if not line else line + " " + word
            if line and dr.textlength(trial, font=f) > width:
                out.append(line)
                line = word
            else:
                line = trial
        out.append(line)
    return out

def render(path):
    W, H = 640, 480
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    for line in open(path):
        line = line.strip()
        if not line: continue
        d = json.loads(line)
        op = d["op"]
        if op == "clear":
            img.paste(rgba(d["c"] + [1]), (0, 0, W, H)); continue
        if op == "quad":
            draw_quad(img, os.path.dirname(path), d)
            continue
        if op == "mesh":
            canvas = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
            canvas = canvas.copy()
            draw_mesh(canvas, os.path.dirname(path), d)
            img = Image.fromarray((canvas * 255 + 0.5).astype(np.uint8), "RGB").convert("RGBA")
            continue
        c = rgba(d["c"])
        alpha = c[3] < 255
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0)) if alpha else img
        dr = ImageDraw.Draw(layer)
        if op == "rect":
            box = [d["x"], d["y"], d["x"] + d["w"], d["y"] + d["h"]]
            if box[2] < box[0]: box[0], box[2] = box[2], box[0]
            if box[3] < box[1]: box[1], box[3] = box[3], box[1]
            if d["m"] == "fill":
                if d.get("r", 0) > 0: dr.rounded_rectangle(box, radius=d["r"], fill=c)
                else: dr.rectangle(box, fill=c)
            else:
                if d.get("r", 0) > 0: dr.rounded_rectangle(box, radius=d["r"], outline=c, width=max(1, int(d["lw"])))
                else: dr.rectangle(box, outline=c, width=max(1, int(d["lw"])))
        elif op == "ellipse":
            box = [d["x"] - d["rx"], d["y"] - d["ry"], d["x"] + d["rx"], d["y"] + d["ry"]]
            if d["m"] == "fill": dr.ellipse(box, fill=c)
            else: dr.ellipse(box, outline=c, width=max(1, int(d["lw"])))
        elif op == "poly":
            p = d["p"]; pts = list(zip(p[0::2], p[1::2]))
            if len(pts) >= 3:
                if d["m"] == "fill": dr.polygon(pts, fill=c)
                else: dr.polygon(pts, outline=c)
        elif op == "line":
            p = d["p"]; pts = list(zip(p[0::2], p[1::2]))
            if len(pts) >= 2: dr.line(pts, fill=c, width=max(1, int(round(d["lw"]))))
        elif op in ("text", "textf"):
            f = font(d["s"])
            x = d["x"]
            if op == "textf":
                # Wrap to the width as LOVE's printf does, so overflow shows.
                for i, ln in enumerate(wrap(dr, d["t"], f, d["w"])):
                    if d["a"] != "left":
                        x = d["x"] + (d["w"] - dr.textlength(ln, font=f)) / (2 if d["a"] == "center" else 1)
                    dr.text((x, d["y"] + i * int(round(d["s"] * 1.17))), ln, font=f, fill=c)
            else:
                dr.text((x, d["y"]), d["t"], font=f, fill=c)
        if alpha:
            img = Image.alpha_composite(img, layer)
    out = path[:-6] + ".png"
    img.convert("RGB").save(out)
    return out

for p in sorted(glob.glob(os.path.join(sys.argv[1], "*.jsonl"))):
    print(render(p))
