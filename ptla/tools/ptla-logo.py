#!/usr/bin/env python3
"""Make the PTLA logo in a theme's colours.

  ptla-logo.py --accent '#E6C15A' --outer '#E9E9EC' -o ptla-logo.svg [--png 256]

accent = the theme's accent (halo, light carpet, inner arch);
outer  = the theme's text colour (outer arch: light on dark themes, dark on light ones).
App tiles, fox, lion and bird keep their own colours. All drawings are our own.
"""
import argparse, os, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, '..', 'data', 'logo', 'ptla-logo-template.svg')

def rgb(h):
    h = h.lstrip('#')
    if len(h) != 6:
        raise SystemExit(f'not a colour: #{h}')
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]

def tint(c, t):  # mix with white
    return '#%02X%02X%02X' % tuple(round(v * (1 - t) + 255 * t) for v in c)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--accent', required=True)
    ap.add_argument('--outer', required=True)
    ap.add_argument('-o', '--out', required=True)
    ap.add_argument('--png', type=int, help='also write a PNG of this size (needs rsvg-convert)')
    a = ap.parse_args()
    acc = rgb(a.accent)
    svg = open(TEMPLATE).read()
    for key, val in {'{ACCENT}': '#%02X%02X%02X' % tuple(acc), '{OUTER}': '#' + a.outer.lstrip('#').upper(),
                     '{TINT78}': tint(acc, .78), '{TINT75}': tint(acc, .75), '{TINT88}': tint(acc, .88),
                     '{TINT45}': tint(acc, .45), '{TINT80}': tint(acc, .80)}.items():
        svg = svg.replace(key, val)
    with open(a.out, 'w') as f:
        f.write(svg)
    if a.png:
        png = os.path.splitext(a.out)[0] + '.png'
        subprocess.run(['rsvg-convert', '-w', str(a.png), '-h', str(a.png), a.out, '-o', png], check=True)

if __name__ == '__main__':
    main()
