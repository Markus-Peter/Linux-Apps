#!/usr/bin/env python3
"""Prototype: one app icon in a theme's colours (PTLA "App icons").

  icon-tint.py ICON.png OUT.png --accent '#E6C15A' --dark '#14161B' --light '#E9E9EC'
               [--accent2 '#2556C9'] [--version shaded|flat|inverted|two-accents|hue-shift|soft-mono]

Default version: shaded. Works on PNG; SVG icons are recoloured by their fills in the real tool.
Only ever writes a copy – the original icon is never changed (Avola never ships changed logos;
users may tint their own icons locally – rule of 2026-12-20).
"""
import argparse, colorsys
import numpy as np
from PIL import Image

VERSIONS = ['shaded', 'flat', 'inverted', 'two-accents', 'hue-shift', 'soft-mono']

def hx(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)

def lum(a):
    l = (0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]) / 255
    m = a[..., 3] > 40
    if m.any():
        lo, hi = np.percentile(l[m], 3), np.percentile(l[m], 97)
        l = np.clip((l - lo) / max(hi - lo, 1e-3), 0, 1)
    return l

def grad(t, stops):
    t = t[..., None]; n = len(stops) - 1; out = np.zeros(t.shape[:-1] + (3,))
    for i in range(n):
        a, b = stops[i], stops[i + 1]; lo, hi = i / n, (i + 1) / n
        w = np.clip((t - lo) / (hi - lo), 0, 1); m = ((t >= lo) & (t <= hi))[..., 0]
        out[m] = (a + (b - a) * w)[m]
    return out

def tint(a, version, acc, dark, light, acc2):
    l = lum(a); deep = acc * 0.35 + dark * 0.65; hi = acc * 0.25 + light * 0.75
    if version == 'shaded':
        rgb = grad(l, [deep, acc, hi])
    elif version == 'flat':
        rgb = np.where((l > 0.62)[..., None], light, acc)
    elif version == 'inverted':
        rgb = grad(1 - l, [deep, acc, hi])
    elif version == 'two-accents':
        rgb = grad(l, [acc2 * 0.6 + dark * 0.4, acc2, acc, acc * 0.3 + light * 0.7])
    elif version == 'hue-shift':
        h0 = colorsys.rgb_to_hsv(*(acc / 255))[0]
        src = a[..., :3] / 255; r, g, b = src[..., 0], src[..., 1], src[..., 2]
        mx = src.max(-1); mn = src.min(-1); d = mx - mn + 1e-6
        hh = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
        hn = (h0 + (hh - 0.5) * 0.12) % 1; s = np.where(mx > 0, d / (mx + 1e-6), 0); v = mx
        i = (hn * 6).astype(int) % 6; f = hn * 6 - np.floor(hn * 6)
        P = v * (1 - s); Q = v * (1 - f * s); T = v * (1 - (1 - f) * s); o = np.zeros_like(src)
        for k, (x, y, z) in enumerate([(v, T, P), (Q, v, P), (P, v, T), (P, Q, v), (T, P, v), (v, P, Q)]):
            m = i == k; o[m, 0] = x[m]; o[m, 1] = y[m]; o[m, 2] = z[m]
        rgb = o * 255
    else:  # soft-mono
        rgb = grad(l, [dark * 0.6 + light * 0.2, light]) * 0.8 + acc * 0.2
    return np.dstack([np.clip(rgb, 0, 255), a[..., 3]]).astype('uint8')

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('icon'); ap.add_argument('out')
    ap.add_argument('--accent', required=True); ap.add_argument('--dark', required=True)
    ap.add_argument('--light', required=True); ap.add_argument('--accent2')
    ap.add_argument('--version', default='shaded', choices=VERSIONS)
    a = ap.parse_args()
    img = np.asarray(Image.open(a.icon).convert('RGBA')).astype(float)
    acc = hx(a.accent)
    out = tint(img, a.version, acc, hx(a.dark), hx(a.light), hx(a.accent2) if a.accent2 else acc)
    Image.fromarray(out, 'RGBA').save(a.out)

if __name__ == '__main__':
    main()
