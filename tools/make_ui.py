#!/usr/bin/env python3
"""Draws the menu art (frames, plaques, ornaments, icons) into godot/assets/ui. Needs cairocffi."""
import cairocffi as cairo, math, os
OUT = os.path.join(os.path.dirname(__file__), '..', 'godot', 'assets', 'ui')
os.makedirs(OUT, exist_ok=True)
GOLD = (0.86, 0.72, 0.42); GOLD_HI = (1.0, 0.92, 0.70); ROSE = (1.0, 0.54, 0.77); PLUM = (0.09, 0.06, 0.13); INK = (0.05, 0.035, 0.08)

def surf(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); c = cairo.Context(s); c.set_antialias(cairo.ANTIALIAS_BEST); return s, c
def save(s, name): s.write_to_png(os.path.join(OUT, name + '.png'))
def diamond(c, x, y, r, ry=None):
    ry = ry or r
    c.move_to(x, y - ry); c.line_to(x + r, y); c.line_to(x, y + ry); c.line_to(x - r, y); c.close_path()
def chamfer(c, x0, y0, x1, y1, k):
    c.move_to(x0 + k, y0); c.line_to(x1 - k, y0); c.line_to(x1, y0 + k); c.line_to(x1, y1 - k)
    c.line_to(x1 - k, y1); c.line_to(x0 + k, y1); c.line_to(x0, y1 - k); c.line_to(x0, y0 + k); c.close_path()
def vgrad(c, y0, y1, a, b):
    g = cairo.LinearGradient(0, y0, 0, y1); g.add_color_stop_rgba(0, *a); g.add_color_stop_rgba(1, *b); c.set_source(g)

def frame(name, border, glow=None, fill_a=0.86, top=(0.13, 0.085, 0.19), bot=(0.05, 0.035, 0.085)):
    W = 128; s, c = surf(W, W); m = 6
    if glow:
        for i in range(6, 0, -1):
            chamfer(c, m - i, m - i, W - m + i, W - m + i, 14 + i); c.set_source_rgba(*glow, 0.05 * (7 - i)); c.set_line_width(2); c.stroke()
    chamfer(c, m, m, W - m, W - m, 14); vgrad(c, m, W - m, (*top, fill_a), (*bot, fill_a + 0.06)); c.fill_preserve()
    c.set_source_rgba(*border, 0.95); c.set_line_width(1.6); c.stroke()
    chamfer(c, m + 5, m + 5, W - m - 5, W - m - 5, 11); c.set_source_rgba(*border, 0.32); c.set_line_width(1); c.stroke()
    for x, y in ((m + 7, m + 7), (W - m - 7, m + 7), (m + 7, W - m - 7), (W - m - 7, W - m - 7)):
        diamond(c, x, y, 4.2); c.set_source_rgba(*GOLD_HI, 0.95); c.fill()
    save(s, name)

frame('frame', GOLD)
frame('frame_soft', (0.75, 0.66, 0.78), fill_a=0.72)
frame('frame_sel', GOLD_HI, glow=ROSE, top=(0.26, 0.10, 0.22), bot=(0.10, 0.045, 0.12))
frame('frame_worn', GOLD_HI, glow=GOLD, top=(0.26, 0.19, 0.07), bot=(0.10, 0.07, 0.04))
frame('frame_dim', (0.45, 0.40, 0.50), fill_a=0.6)

def plaque(name, top, bot, border, glow=None, alpha=0.92):
    W, H = 192, 64; s, c = surf(W, H); m = 5; tip = 26
    def path(i=0):
        c.move_to(m + tip, m - i); c.line_to(W - m - tip, m - i); c.line_to(W - m + i, H / 2)
        c.line_to(W - m - tip, H - m + i); c.line_to(m + tip, H - m + i); c.line_to(m - i, H / 2); c.close_path()
    if glow:
        for i in range(5, 0, -1):
            path(i); c.set_source_rgba(*glow, 0.06 * (6 - i)); c.set_line_width(2); c.stroke()
    path(); vgrad(c, m, H - m, (*top, alpha), (*bot, alpha)); c.fill_preserve(); c.set_source_rgba(*border, 0.95); c.set_line_width(1.6); c.stroke()
    # inner hairline
    c.move_to(m + tip + 2, m + 5); c.line_to(W - m - tip - 2, m + 5); c.move_to(m + tip + 2, H - m - 5); c.line_to(W - m - tip - 2, H - m - 5)
    c.set_source_rgba(*border, 0.35); c.set_line_width(1); c.stroke()
    # sheen along the top
    g = cairo.LinearGradient(0, m, 0, H / 2); g.add_color_stop_rgba(0, 1, 1, 1, 0.13); g.add_color_stop_rgba(1, 1, 1, 1, 0)
    path(); c.save(); c.clip(); c.rectangle(0, 0, W, H / 2); c.set_source(g); c.fill(); c.restore()
    for x in (m + 13, W - m - 13):
        diamond(c, x, H / 2, 4.5); c.set_source_rgba(*GOLD_HI, 0.95); c.fill()
    save(s, name)

plaque('btn', (0.15, 0.10, 0.23), (0.06, 0.04, 0.11), GOLD)
plaque('btn_hover', (0.62, 0.24, 0.44), (0.28, 0.09, 0.22), GOLD_HI, glow=ROSE)
plaque('btn_press', (0.40, 0.14, 0.28), (0.20, 0.06, 0.16), GOLD_HI)
plaque('btn_dis', (0.10, 0.09, 0.13), (0.06, 0.05, 0.08), (0.42, 0.38, 0.45), alpha=0.7)

# ornament divider: line, three diamonds, line
s, c = surf(640, 28); y = 14
for sgn in (-1, 1):
    g = cairo.LinearGradient(320, 0, 320 + sgn * 310, 0); g.add_color_stop_rgba(0, *GOLD, 0.95); g.add_color_stop_rgba(1, *GOLD, 0)
    c.set_source(g); c.set_line_width(1.4); c.move_to(320 + sgn * 34, y); c.line_to(320 + sgn * 310, y); c.stroke()
    diamond(c, 320 + sgn * 22, y, 4); c.set_source_rgba(*GOLD, 0.9); c.fill()
diamond(c, 320, y, 9); c.set_source_rgba(*GOLD_HI, 1); c.set_line_width(1.5); c.stroke()
diamond(c, 320, y, 4.5); c.set_source_rgba(*ROSE, 1); c.fill()
save(s, 'divider')

# header rule that fades to the right
s, c = surf(640, 20); y = 10
g = cairo.LinearGradient(0, 0, 640, 0); g.add_color_stop_rgba(0, *GOLD, 0.95); g.add_color_stop_rgba(1, *GOLD, 0)
c.set_source(g); c.set_line_width(1.4); c.move_to(26, y); c.line_to(640, y); c.stroke()
diamond(c, 10, y, 8); c.set_source_rgba(*GOLD_HI, 1); c.set_line_width(1.5); c.stroke(); diamond(c, 10, y, 4); c.set_source_rgba(*ROSE, 1); c.fill()
save(s, 'rule')

def node(name, on):
    s, c = surf(96, 96); x = y = 48
    if on:
        for i in range(10, 0, -1):
            diamond(c, x, y, 34 + i); c.set_source_rgba(*ROSE, 0.035 * (11 - i)); c.fill()
    diamond(c, x, y, 34)
    g = cairo.LinearGradient(0, 14, 0, 82)
    if on: g.add_color_stop_rgba(0, 0.80, 0.34, 0.58, 0.98); g.add_color_stop_rgba(1, 0.34, 0.10, 0.26, 0.98)
    else: g.add_color_stop_rgba(0, 0.17, 0.12, 0.25, 0.95); g.add_color_stop_rgba(1, 0.07, 0.05, 0.12, 0.95)
    c.set_source(g); c.fill_preserve(); c.set_source_rgba(*(GOLD_HI if on else GOLD), 1); c.set_line_width(2); c.stroke()
    diamond(c, x, y, 28); c.set_source_rgba(*(GOLD_HI if on else GOLD), 0.4); c.set_line_width(1); c.stroke()
    save(s, name)
node('node', False); node('node_on', True)

# soft selection bar: rose light fading to the right
s, c = surf(512, 64)
g = cairo.LinearGradient(0, 0, 512, 0); g.add_color_stop_rgba(0, *ROSE, 0.0); g.add_color_stop_rgba(0.08, *ROSE, 0.55); g.add_color_stop_rgba(0.5, 1, 0.75, 0.88, 0.22); g.add_color_stop_rgba(1, 1, 1, 1, 0)
c.rectangle(0, 6, 512, 52); c.set_source(g); c.fill()
for yy in (6, 58):
    g2 = cairo.LinearGradient(0, 0, 512, 0); g2.add_color_stop_rgba(0, *GOLD_HI, 0); g2.add_color_stop_rgba(0.1, *GOLD_HI, 0.95); g2.add_color_stop_rgba(1, *GOLD_HI, 0)
    c.set_source(g2); c.set_line_width(1.4); c.move_to(0, yy); c.line_to(512, yy); c.stroke()
save(s, 'selbar')

# petal
s, c = surf(48, 48)
c.move_to(24, 4); c.curve_to(42, 12, 40, 34, 24, 44); c.curve_to(8, 34, 6, 12, 24, 4)
g = cairo.RadialGradient(24, 30, 2, 24, 24, 24); g.add_color_stop_rgba(0, 1, 0.86, 0.93, 1); g.add_color_stop_rgba(1, 1, 0.55, 0.78, 0.85)
c.set_source(g); c.fill()
save(s, 'petal')

# corner flourish (top-left; flip for the others)
s, c = surf(160, 160)
c.set_line_cap(cairo.LINE_CAP_ROUND)
def curl(pts, w, a):
    c.move_to(*pts[0]); c.curve_to(*pts[1], *pts[2], *pts[3]); c.set_source_rgba(*GOLD, a); c.set_line_width(w); c.stroke()
curl([(8, 150), (8, 60), (30, 14), (150, 8)], 2.2, 0.95)
curl([(20, 120), (22, 70), (44, 34), (120, 20)], 1.2, 0.6)
curl([(8, 96), (36, 92), (50, 70), (40, 54)], 1.8, 0.9); curl([(96, 8), (92, 36), (70, 50), (54, 40)], 1.8, 0.9)
curl([(40, 54), (32, 44), (22, 52), (28, 60)], 1.6, 0.9); curl([(54, 40), (44, 32), (52, 22), (60, 28)], 1.6, 0.9)
diamond(c, 22, 22, 7); c.set_source_rgba(*GOLD_HI, 1); c.fill(); diamond(c, 22, 22, 3); c.set_source_rgba(*ROSE, 1); c.fill()
for p in ((8, 150), (150, 8)):
    diamond(c, p[0], p[1], 4); c.set_source_rgba(*GOLD_HI, 1); c.fill()
save(s, 'corner')

# crest: a five-petal blossom in a ring, crossed by a blade
s, c = surf(256, 256); x = y = 128
for i in range(12, 0, -1):
    c.arc(x, y, 92 + i, 0, math.tau); c.set_source_rgba(*ROSE, 0.012 * (13 - i)); c.fill()
c.arc(x, y, 92, 0, math.tau); c.set_source_rgba(*INK, 0.55); c.fill_preserve(); c.set_source_rgba(*GOLD, 1); c.set_line_width(3); c.stroke()
c.arc(x, y, 84, 0, math.tau); c.set_source_rgba(*GOLD, 0.45); c.set_line_width(1.2); c.stroke()
for k in range(24):
    a = k / 24 * math.tau; diamond(c, x + math.cos(a) * 101, y + math.sin(a) * 101, 2.4 if k % 2 else 4); c.set_source_rgba(*GOLD_HI, 0.9); c.fill()
for k in range(5):
    a = -math.pi / 2 + k * math.tau / 5
    c.save(); c.translate(x, y); c.rotate(a + math.pi / 2)
    c.move_to(0, -8); c.curve_to(34, -30, 30, -74, 0, -78); c.curve_to(-30, -74, -34, -30, 0, -8)
    g = cairo.LinearGradient(0, -78, 0, -8); g.add_color_stop_rgba(0, 1, 0.80, 0.90, 1); g.add_color_stop_rgba(1, 0.86, 0.34, 0.60, 1)
    c.set_source(g); c.fill_preserve(); c.set_source_rgba(*GOLD_HI, 0.9); c.set_line_width(1.4); c.stroke()
    c.move_to(0, -14); c.line_to(0, -60); c.set_source_rgba(1, 1, 1, 0.35); c.set_line_width(1); c.stroke(); c.restore()
c.arc(x, y, 11, 0, math.tau); c.set_source_rgba(*GOLD_HI, 1); c.fill()
c.move_to(x, 6); c.line_to(x + 7, 40); c.line_to(x, 250); c.line_to(x - 7, 40); c.close_path()   # blade
g = cairo.LinearGradient(x - 7, 0, x + 7, 0); g.add_color_stop_rgba(0, 0.75, 0.78, 0.9, 0.9); g.add_color_stop_rgba(0.5, 1, 1, 1, 0.95); g.add_color_stop_rgba(1, 0.6, 0.62, 0.78, 0.9)
c.set_source(g); c.fill_preserve(); c.set_source_rgba(*GOLD, 0.9); c.set_line_width(1); c.stroke()
c.arc(x, y, 11, 0, math.tau); c.set_source_rgba(*GOLD_HI, 1); c.fill(); c.arc(x, y, 5, 0, math.tau); c.set_source_rgba(*ROSE, 1); c.fill()
save(s, 'crest')

# menu glyphs, white line art on clear
def glyph(name, draw):
    s, c = surf(64, 64); c.set_source_rgba(1, 1, 1, 1); c.set_line_width(3); c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND); draw(c); save(s, 'ic_' + name)
def g_book(c):
    c.move_to(32, 20); c.curve_to(24, 14, 14, 14, 10, 17); c.line_to(10, 46); c.curve_to(14, 43, 24, 43, 32, 49); c.curve_to(40, 43, 50, 43, 54, 46); c.line_to(54, 17); c.curve_to(50, 14, 40, 14, 32, 20); c.close_path(); c.stroke(); c.move_to(32, 20); c.line_to(32, 49); c.stroke()
def g_swords(c):
    for sgn in (-1, 1):
        c.move_to(32 - sgn * 20, 12); c.line_to(32 + sgn * 14, 46); c.stroke(); c.move_to(32 + sgn * 6, 46); c.line_to(32 + sgn * 20, 38); c.stroke(); c.move_to(32 + sgn * 14, 46); c.line_to(32 + sgn * 20, 52); c.stroke()
def g_storm(c):
    pts = []
    for i in range(0, 300):
        a = i / 300 * math.tau * 2.4; r = 3 + i / 300 * 21; pts.append((32 + math.cos(a) * r, 32 + math.sin(a) * r))
    c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]; c.stroke()
def g_camp(c):
    c.move_to(10, 50); c.line_to(32, 14); c.line_to(54, 50); c.close_path(); c.stroke(); c.move_to(32, 50); c.line_to(32, 32); c.stroke(); c.move_to(26, 50); c.line_to(32, 32); c.line_to(38, 50); c.stroke()
def g_note(c):
    c.move_to(26, 44); c.line_to(26, 16); c.line_to(48, 12); c.line_to(48, 40); c.stroke(); c.arc(20, 44, 6, 0, math.tau); c.fill(); c.arc(42, 40, 6, 0, math.tau); c.fill(); c.move_to(26, 24); c.line_to(48, 20); c.stroke()
def g_cog(c):
    c.arc(32, 32, 8, 0, math.tau); c.stroke(); c.arc(32, 32, 16, 0, math.tau); c.stroke()
    for k in range(8):
        a = k / 8 * math.tau; c.move_to(32 + math.cos(a) * 16, 32 + math.sin(a) * 16); c.line_to(32 + math.cos(a) * 23, 32 + math.sin(a) * 23); c.stroke()
def g_door(c):
    c.move_to(36, 12); c.line_to(14, 12); c.line_to(14, 52); c.line_to(36, 52); c.stroke(); c.move_to(26, 32); c.line_to(52, 32); c.stroke(); c.move_to(43, 23); c.line_to(52, 32); c.line_to(43, 41); c.stroke()
def g_lock(c):
    c.rectangle(18, 30, 28, 22); c.stroke(); c.arc(32, 30, 10, math.pi, 0); c.stroke(); c.arc(32, 41, 2.5, 0, math.tau); c.fill()
def g_check(c):
    c.move_to(14, 34); c.line_to(27, 46); c.line_to(50, 18); c.stroke()
for n, f in (('campaign', g_book), ('free', g_swords), ('run', g_storm), ('camp', g_camp), ('music', g_note), ('settings', g_cog), ('quit', g_door), ('lock', g_lock), ('check', g_check)):
    glyph(n, f)

# small controls
s, c = surf(32, 32); diamond(c, 16, 16, 12); c.set_source_rgba(*ROSE, 1); c.fill_preserve(); c.set_source_rgba(*GOLD_HI, 1); c.set_line_width(2); c.stroke(); save(s, 'grab')
s, c = surf(64, 16); c.move_to(4, 8); c.line_to(60, 8); c.set_source_rgba(0.2, 0.15, 0.28, 0.95); c.set_line_width(6); c.set_line_cap(cairo.LINE_CAP_ROUND); c.stroke(); c.move_to(4, 8); c.line_to(60, 8); c.set_source_rgba(*GOLD, 0.7); c.set_line_width(1); c.stroke(); save(s, 'track')
s, c = surf(64, 16); c.move_to(4, 8); c.line_to(60, 8); c.set_source_rgba(*ROSE, 1); c.set_line_width(6); c.set_line_cap(cairo.LINE_CAP_ROUND); c.stroke(); save(s, 'track_fill')
def toggle(name, on):
    s, c = surf(72, 36)
    c.move_to(18, 6); c.line_to(54, 6); c.line_to(66, 18); c.line_to(54, 30); c.line_to(18, 30); c.line_to(6, 18); c.close_path()
    c.set_source_rgba(*((0.5, 0.2, 0.36) if on else (0.12, 0.09, 0.17)), 0.95); c.fill_preserve(); c.set_source_rgba(*(GOLD_HI if on else GOLD), 0.9); c.set_line_width(1.5); c.stroke()
    diamond(c, 50 if on else 22, 18, 9); c.set_source_rgba(*(GOLD_HI if on else (0.6, 0.55, 0.65)), 1); c.fill()
    save(s, name)
toggle('tog_on', True); toggle('tog_off', False)
print('ui art written to', os.path.normpath(OUT))
