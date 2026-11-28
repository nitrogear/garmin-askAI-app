"""Generate Ask AI icons: speech bubble with "AI" + microphone badge.

Usage: python3 -I store/make_icon.py
Writes store/icon-500.png and resources/drawables/launcher_icon.png (40x40).
Pure Python (no Pillow), 4x4 supersampling.
"""
import math
import os
import struct
import zlib

ORANGE = (255, 85, 0, 255)
WHITE = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)


def seg_dist(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy)))
    return math.hypot(px - (ax + t * vx), py - (ay + t * vy))


def in_round_rect(x, y, x0, y0, x1, y1, r):
    cx = min(max(x, x0 + r), x1 - r)
    cy = min(max(y, y0 + r), y1 - r)
    return math.hypot(x - cx, y - cy) <= r and x0 <= x <= x1 and y0 <= y <= y1


def in_triangle(x, y, a, b, c):
    def s(p, q, r):
        return (p[0] - r[0]) * (q[1] - r[1]) - (q[0] - r[0]) * (p[1] - r[1])
    d1, d2, d3 = s((x, y), a, b), s((x, y), b, c), s((x, y), c, a)
    neg = d1 < 0 or d2 < 0 or d3 < 0
    pos = d1 > 0 or d2 > 0 or d3 > 0
    return not (neg and pos)


def in_letters(x, y, w):
    """'AI' drawn with strokes of half-width w (normalized coords)."""
    dx = 0.06  # horizontal shift to center the pair
    top, base = -0.42, 0.08
    apex = (-0.20 + dx, top)
    lf, rf = (-0.45 + dx, base), (0.05 + dx, base)
    if seg_dist(x, y, *apex, *lf) <= w or seg_dist(x, y, *apex, *rf) <= w:
        return y >= top - w * 0.2 and y <= base
    if abs(y - (-0.07)) <= w * 0.8 and -0.33 + dx <= x <= -0.07 + dx:
        return True
    if abs(x - (0.26 + dx)) <= w and top <= y <= base:
        return True
    return False


def in_mic(x, y, cx, cy, u):
    """Microphone glyph centered at (cx, cy), unit u."""
    x, y = x - cx, y - cy
    if abs(x) <= 4 * u and -7 * u < y <= 2 * u:
        return True
    if math.hypot(x, y + 7 * u) <= 4 * u or math.hypot(x, y - 2 * u) <= 4 * u and y > 2 * u:
        return True
    r = math.hypot(x, y)
    if 7 * u <= r <= 9 * u and y > 0:
        return True
    if abs(x) <= 1.1 * u and 8.5 * u <= y <= 12 * u:
        return True
    if abs(x) <= 5 * u and 11 * u <= y <= 13 * u:
        return True
    return False


def color_at(x, y, badge):
    if math.hypot(x, y) > 1.0:
        return CLEAR
    # microphone badge (bottom-right)
    if badge:
        bx, by, br = 0.47, 0.50, 0.30
        d = math.hypot(x - bx, y - by)
        if d <= br + 0.07 and d > br:
            return ORANGE  # ring separating badge from bubble tail
        if d <= br:
            return ORANGE if in_mic(x, y, bx, by - 0.02, 0.019) else WHITE
    # speech bubble
    in_bubble = in_round_rect(x, y, -0.66, -0.62, 0.66, 0.26, 0.24) or \
        in_triangle(x, y, (-0.42, 0.20), (-0.10, 0.20), (-0.50, 0.58))
    if in_bubble:
        return ORANGE if in_letters(x, y, 0.075) else WHITE
    return ORANGE


def render(size, badge, ss=4):
    rows = []
    for py in range(size):
        row = bytearray([0])
        for px in range(size):
            acc = [0, 0, 0, 0]
            for sy in range(ss):
                for sx in range(ss):
                    x = ((px + (sx + 0.5) / ss) / size) * 2 - 1
                    y = ((py + (sy + 0.5) / ss) / size) * 2 - 1
                    c = color_at(x * 1.01, y * 1.01, badge)
                    for i in range(4):
                        acc[i] += c[i]
            row += bytes(int(v / (ss * ss) + 0.5) for v in acc)
        rows.append(bytes(row))
    return png(size, rows)


def png(size, rows):
    def chunk(t, d):
        c = struct.pack('>I', len(d)) + t + d
        return c + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n'
            + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(b''.join(rows), 9))
            + chunk(b'IEND', b''))


if __name__ == '__main__':
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    with open(os.path.join(root, 'store', 'icon-500.png'), 'wb') as f:
        f.write(render(500, badge=True, ss=3))
    with open(os.path.join(root, 'resources', 'drawables', 'launcher_icon.png'), 'wb') as f:
        f.write(render(40, badge=True, ss=8))
    # big preview of the 40px launcher (for review only)
    with open(os.path.join(root, 'store', 'launcher-preview-200.png'), 'wb') as f:
        f.write(render(200, badge=True, ss=4))
