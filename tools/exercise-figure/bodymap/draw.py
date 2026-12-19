"""Generates male-front.svg and male-back.svg (anatomy-chart muscle drawings).

Only the viewer's LEFT half of the body is listed below (x < 300). Every shape is
mirrored across x = 300 for the other half, so the drawing stays symmetrical and
short. Run: python3 draw.py   (writes the two SVGs next to this file).

Shape = list of points, smoothed into a closed curve. Muscles: (group, name, fibre
angle in degrees from vertical, points[, smooth]). Group is one of the 10 app
groups or "none". Front view: the viewer's left is the figure's right (suffix R).
"""
import math, os

W, H = 600, 1200
K = 1.12  # body width scale (head stays as drawn)
HERE = os.path.dirname(os.path.abspath(__file__))


def mir(pts):
    return [(W - x, y) for x, y in pts]


def full(pts):  # pts run from top-centre to bottom-centre on the left half
    return pts + list(reversed(mir(pts)))[1:-1]


def path(pts, smooth=True):
    n = len(pts)
    if not smooth:
        return "M" + " L".join(f"{x:.1f} {y:.1f}" for x, y in pts) + "Z"
    d = f"M{pts[0][0]:.1f} {pts[0][1]:.1f}"
    for i in range(n):
        p0, p1, p2, p3 = pts[(i - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f"C{c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {p2[0]:.1f} {p2[1]:.1f}"
    return d + "Z"


# ---------- silhouette (shared by both views) ----------
HEAD = full([(300, 52), (272, 58), (256, 80), (254, 112), (260, 145), (272, 172), (286, 188), (300, 191)])
NECK = full([(300, 170), (278, 176), (270, 214), (266, 240), (300, 246)])
TRUNK = full([(300, 238), (274, 240), (236, 250), (196, 262), (204, 310), (210, 370), (222, 440),
              (228, 490), (224, 556), (226, 598), (300, 628)])
EAR = [(256, 100), (248, 106), (247, 122), (256, 130)]
ARM = [(180, 262), (164, 296), (158, 340), (152, 400), (146, 450), (134, 500), (120, 570), (106, 636),
       (130, 636), (150, 570), (170, 500), (182, 450), (190, 380), (204, 310), (208, 280)]
HAND = [(104, 630), (98, 690), (94, 730), (100, 752), (112, 758), (122, 748), (128, 724), (134, 680), (132, 630)]
THUMB = [(106, 648), (92, 672), (84, 700), (88, 714), (98, 706), (108, 690)]
LEG = [(224, 556), (208, 600), (200, 660), (197, 740), (204, 820), (212, 860), (207, 930), (216, 990),
       (224, 1060), (226, 1085), (250, 1085), (247, 1060), (246, 1000), (252, 930), (258, 860), (270, 790),
       (284, 720), (292, 660), (298, 612), (296, 580)]
FOOT = [(226, 1078), (218, 1110), (212, 1140), (220, 1154), (252, 1154), (258, 1130), (252, 1100), (250, 1078)]
HAIR_FRONT = full([(300, 48), (268, 54), (252, 84), (254, 110), (262, 94), (280, 80), (300, 76)])
HAIR_BACK = full([(300, 48), (268, 54), (252, 84), (252, 120), (260, 150), (274, 166), (300, 172)])
SIDE = [ARM, HAND, THUMB, LEG, FOOT]  # drawn on both sides

# ---------- muscles ----------
FRONT = [
    ("none", "sternocleidomastoid", -23, [(266, 168), (274, 168), (298, 242), (288, 246), (268, 200)]),
    ("back", "trapezius-upper", 54, [(276, 206), (284, 238), (240, 248), (198, 264), (214, 250), (250, 230)]),
    ("core", "external-oblique", -30, [(250, 366), (262, 380), (262, 420), (266, 470), (272, 500), (262, 540),
                                       (240, 556), (226, 520), (224, 470), (226, 420), (236, 390)]),
    ("shoulders", "deltoid-anterior", 8, [(200, 260), (210, 276), (208, 306), (198, 338), (186, 336), (180, 296), (188, 266)]),
    ("shoulders", "deltoid-lateral", -6, [(188, 266), (180, 296), (186, 336), (174, 350), (162, 336), (162, 298), (172, 274), (184, 262)]),
    ("chest", "pectoralis-major-clavicular", 70, [(296, 288), (256, 296), (214, 290), (212, 272), (250, 256), (294, 254)]),
    ("chest", "pectoralis-major-sternal", 95, [(296, 292), (256, 300), (214, 294), (208, 316), (214, 340), (240, 358), (272, 362), (296, 352)]),
    ("core", "serratus-anterior", -40, [(210, 346), (240, 364), (230, 378), (246, 388), (232, 402), (246, 414), (224, 424), (216, 400), (212, 372)], False),
    ("core", "rectus-abdominis-1", 0, [(297, 366), (272, 365), (264, 380), (268, 397), (297, 398)]),
    ("core", "rectus-abdominis-2", 0, [(297, 402), (268, 401), (264, 418), (268, 434), (297, 436)]),
    ("core", "rectus-abdominis-3", 0, [(297, 440), (268, 439), (266, 456), (270, 472), (297, 474)]),
    ("core", "rectus-abdominis-4", 0, [(297, 478), (272, 477), (272, 494), (278, 514), (297, 522)]),
    ("none", "tensor-fasciae-latae", 10, [(222, 586), (238, 580), (246, 620), (240, 660), (226, 664), (218, 620)]),
    ("quads", "vastus-lateralis", -4, [(236, 622), (232, 680), (236, 750), (244, 802), (234, 828), (212, 830), (204, 780), (204, 700), (212, 650), (226, 626)]),
    ("quads", "rectus-femoris", -5, [(246, 600), (262, 610), (266, 680), (262, 750), (254, 800), (244, 800), (236, 750), (232, 680), (236, 620)]),
    ("quads", "vastus-medialis", 10, [(256, 730), (266, 752), (274, 792), (268, 826), (250, 836), (242, 812), (248, 780), (250, 750)]),
    ("none", "adductor-longus", -20, [(296, 612), (282, 616), (270, 640), (266, 690), (262, 730), (280, 700), (292, 660)]),
    ("none", "gracilis", -5, [(290, 640), (294, 652), (284, 740), (270, 820), (265, 822), (272, 760), (284, 690)]),
    ("none", "sartorius", -6, [(238, 566), (248, 570), (264, 650), (274, 730), (274, 800), (266, 830), (262, 820), (262, 740), (250, 660), (238, 590)]),
    ("none", "patella", None, [(228, 838), (250, 834), (260, 848), (252, 866), (232, 866), (224, 852)]),
    ("none", "tibialis-anterior", -3, [(230, 882), (242, 886), (240, 940), (238, 1000), (234, 1050), (228, 1050), (226, 990), (224, 930)]),
    ("calves", "gastrocnemius-medial", 0, [(250, 882), (260, 900), (258, 950), (250, 1000), (242, 1000), (243, 940), (244, 900)]),
    ("none", "peroneus-longus", 3, [(214, 886), (224, 890), (224, 950), (226, 1010), (218, 1030), (212, 980), (208, 920)]),
    ("calves", "soleus", 0, [(244, 1004), (254, 1002), (252, 1040), (247, 1062), (240, 1062), (239, 1024)]),
    ("none", "brachioradialis", 8, [(146, 452), (158, 458), (148, 500), (134, 550), (126, 560), (124, 540), (132, 500), (140, 466)]),
    ("none", "forearm-flexors", 12, [(160, 460), (182, 454), (172, 500), (154, 560), (138, 592), (134, 560), (142, 510), (152, 480)]),
    ("biceps", "brachialis", 5, [(170, 372), (158, 378), (152, 406), (150, 434), (160, 442), (164, 410)]),
    ("biceps", "biceps-brachii", 0, [(196, 342), (184, 348), (172, 374), (166, 410), (168, 440), (181, 444), (188, 420), (194, 382)]),
]
FRONT_LINES = [  # (d, stroke, width) drawn once in the centre / mirrored by the caller when marked
    ("M300 366 L300 524", "#a9a9a9", 2.4),
]
FRONT_DOTS = [(300, 458, 3, 5)]

BACK = [
    ("back", "trapezius-upper", 54, [(300, 176), (284, 192), (280, 214), (240, 242), (200, 264), (222, 278), (262, 264), (300, 272)]),
    ("back", "trapezius-middle", 88, [(300, 276), (262, 268), (224, 280), (216, 292), (258, 302), (300, 312)]),
    ("back", "rhomboids", 60, [(300, 314), (258, 304), (250, 332), (254, 346), (300, 348)]),
    ("back", "latissimus-dorsi", -32, [(208, 340), (236, 366), (258, 360), (266, 400), (286, 446), (298, 486), (262, 502), (240, 472), (224, 430), (212, 380)]),
    ("back", "infraspinatus", 100, [(258, 304), (224, 300), (216, 312), (222, 334), (240, 348), (256, 346), (260, 326)]),
    ("back", "teres-major", 45, [(222, 338), (240, 352), (236, 366), (212, 354), (206, 338)]),
    ("back", "trapezius-lower", -25, [(300, 350), (262, 348), (268, 392), (286, 436), (300, 464)]),
    ("back", "erector-spinae", 0, [(298, 468), (288, 446), (276, 424), (272, 480), (274, 540), (298, 558)]),
    ("shoulders", "deltoid-posterior", 8, [(200, 262), (186, 264), (170, 278), (164, 304), (164, 336), (180, 332), (192, 302), (206, 284)]),
    ("triceps", "triceps-long-head", 0, [(202, 304), (192, 338), (184, 380), (180, 430), (168, 438), (172, 390), (178, 342)]),
    ("triceps", "triceps-lateral-head", 2, [(178, 338), (166, 344), (158, 392), (156, 432), (167, 437), (171, 392)]),
    ("none", "forearm-extensors", 12, [(158, 452), (178, 452), (168, 510), (152, 570), (136, 592), (134, 552), (144, 500)]),
    ("glutes", "gluteus-medius", 60, [(262, 522), (234, 520), (216, 544), (220, 576), (250, 584), (268, 566)]),
    ("glutes", "gluteus-maximus", 43, [(300, 552), (270, 562), (248, 588), (224, 608), (226, 642), (250, 658), (284, 654), (300, 632)]),
    ("hamstrings", "biceps-femoris", 0, [(246, 666), (228, 664), (210, 692), (206, 742), (214, 802), (234, 814), (240, 762), (244, 702)]),
    ("hamstrings", "semitendinosus", -3, [(264, 666), (248, 668), (244, 722), (242, 782), (246, 810), (258, 808), (264, 742)]),
    ("hamstrings", "semimembranosus", 3, [(286, 664), (268, 666), (264, 742), (260, 808), (270, 808), (282, 760), (290, 700)]),
    ("none", "adductor-magnus", -10, [(298, 640), (298, 700), (284, 782), (272, 808), (278, 724), (290, 672)]),
    ("calves", "gastrocnemius-medial", 0, [(258, 832), (274, 854), (272, 922), (258, 982), (246, 990), (244, 932), (248, 862)]),
    ("calves", "gastrocnemius-lateral", 0, [(236, 834), (246, 860), (244, 930), (246, 990), (236, 990), (226, 930), (224, 870)]),
    ("calves", "soleus", 0, [(212, 884), (224, 902), (230, 960), (238, 1000), (240, 1040), (230, 1044), (218, 990), (208, 930)]),
    ("none", "achilles-tendon", 0, [(243, 1000), (251, 1000), (251, 1058), (244, 1058)]),
]
BACK_LINES = [("M300 190 L300 560", "#a9a9a9", 2.0), ("M300 560 L300 660", "#a0a0a0", 2.4)]


FEMALE = False
_SX = [(0, .95), (200, .95), (250, .88), (300, .86), (400, .88), (470, .86), (540, 1.0), (620, 1.10),
       (700, 1.06), (820, 1.0), (900, .95), (1200, .95)]


def _sx(y):
    for (y0, a), (y1, b) in zip(_SX, _SX[1:]):
        if y <= y1:
            return a + (b - a) * (y - y0) / (y1 - y0)
    return _SX[-1][1]


def wp(pts):
    """Female reshaping: narrower shoulders and waist, wider hips and thighs, slimmer arms."""
    if not FEMALE:
        return pts
    out = []
    for x, y in pts:
        dx = x - 300
        s = _sx(y)
        if y > 470:
            t = min(1, max(0, (abs(dx) - 110) / 20))
            s = s + (0.92 - s) * t
        out.append((300 + dx * s, y))
    return out


def shrink(pts, f=0.94):
    """Smaller muscle bulk: scale a muscle about its centre (shapes on the centre line stay put)."""
    if not FEMALE or max(x for x, _ in pts) >= 296:
        return pts
    cx = sum(x for x, _ in pts) / len(pts)
    cy = sum(y for _, y in pts) / len(pts)
    return [(cx + (x - cx) * f, cy + (y - cy) * f) for x, y in pts]


def hatch_defs(angles):
    out = []
    for a in sorted(angles):
        pid = hid(a)
        out.append(f'<pattern id="{pid}" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate({a})">'
                   f'<line x1="3" y1="0" x2="3" y2="6" stroke="#6f6f6f" stroke-width="0.9" opacity="0.30"/></pattern>')
    return "".join(out)


def hid(a):
    return f"h{'m' if a < 0 else 'p'}{abs(a)}"


def build(view, female=False):
    global FEMALE
    FEMALE = female
    muscles = FRONT if view == "front" else BACK
    lines = FRONT_LINES if view == "front" else BACK_LINES
    hair = HAIR_FRONT if view == "front" else HAIR_BACK
    left_suffix, right_suffix = ("R", "L") if view == "front" else ("L", "R")
    angles = {0}
    items = []  # (id, class, d, angle)
    for e in muscles:
        grp, name, ang, pts = e[:4]
        smooth = e[4] if len(e) > 4 else True
        pts = shrink(wp(pts))
        for suf, p, a in ((left_suffix, pts, ang), (right_suffix, mir(pts), None if ang is None else -ang)):
            items.append((f"{grp}--{name}-{suf}", grp, path(p, smooth), a))
            if a is not None:
                angles.add(a)
    sil = [path(wp(s)) for s in (NECK, TRUNK)]
    for s in SIDE:
        sil += [path(wp(s)), path(mir(wp(s)))]
    hsil = [path(wp(HEAD)), path(wp(EAR)), path(mir(wp(EAR)))]
    hair = wp(hair)
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">']
    o.append('<defs><radialGradient id="mg" cx="0.5" cy="0.45" r="0.62"><stop offset="0" stop-color="#f0f0f0"/>'
             '<stop offset="1" stop-color="#bcbcbc"/></radialGradient>'
             '<radialGradient id="hg" cx="0.5" cy="0.4" r="0.7"><stop offset="0" stop-color="#6a6a6a"/><stop offset="1" stop-color="#3c3c3c"/></radialGradient>'
             + hatch_defs(angles) +
             '<pattern id="hair" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(25)">'
             '<line x1="2" y1="0" x2="2" y2="5" stroke="#222" stroke-width="1" opacity="0.5"/></pattern></defs>')
    o.append('<g id="silhouette">')
    SC = f'<g transform="translate({300 - 300 * K:.1f} 0) scale({K} 1)">'
    o.append(SC)
    o += [f'<path d="{d}" fill="#999" stroke="#999" stroke-width="5" stroke-linejoin="round"/>' for d in sil]
    o.append("</g>")
    o += [f'<path d="{d}" fill="#999" stroke="#999" stroke-width="5" stroke-linejoin="round"/>' for d in hsil]
    o.append(SC)
    o += [f'<path d="{d}" fill="#dcdcdc"/>' for d in sil]
    o.append("</g>")
    o += [f'<path d="{d}" fill="#dcdcdc"/>' for d in hsil]
    o.append(SC)
    # knuckle/finger lines
    for sx in (False, True):
        for (x1, y1, x2, y2) in ((108, 716, 104, 754), (116, 716, 114, 758), (124, 712, 124, 750)):
            (x1, y1), (x2, y2) = wp([(x1, y1), (x2, y2)])
            if sx:
                x1, x2 = W - x1, W - x2
            o.append(f'<path d="M{x1} {y1} L{x2} {y2}" stroke="#fff" stroke-width="1.6" stroke-linecap="round" fill="none"/>')
        for tx in (222, 232, 242):  # toe divisions
            x = wp([(tx, 1140)])[0][0]
            x = W - x if sx else x
            o.append(f'<path d="M{x} 1140 L{x} 1154" stroke="#fff" stroke-width="1.5" fill="none"/>')
    o.append("</g></g>")
    o.append(SC)
    o.append('<g id="muscles">')
    for mid, grp, d, a in items:
        o.append(f'<path id="{mid}" class="{grp}" d="{d}" fill="url(#mg)" stroke="#fff" stroke-width="1.8" stroke-linejoin="round"/>')
        if a is not None:
            o.append(f'<path class="fibre" d="{d}" fill="url(#{hid(a)})" stroke="none"/>')
    o.append("</g>")
    o.append('<g id="details" fill="none" stroke-linecap="round">')
    for d, c, w in lines:
        o.append(f'<path d="{d}" stroke="{c}" stroke-width="{w}"/>')
    if view == "front":
        for cx, cy, rx, ry in FRONT_DOTS:
            o.append(f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#9a9a9a" stroke="none"/>')
        for tx, ty in ((296, 258),):  # collar bones
            ex = wp([(204, 266), (236, 256), (270, 252)])
            o.append(f'<path d="M294 254 C{ex[2][0]:.0f} 252 {ex[1][0]:.0f} 256 {ex[0][0]:.0f} 266" stroke="#f4f4f4" stroke-width="2"/>'
                     f'<path d="M306 254 C{W-ex[2][0]:.0f} 252 {W-ex[1][0]:.0f} 256 {W-ex[0][0]:.0f} 266" stroke="#f4f4f4" stroke-width="2"/>')
    o.append("</g></g>")
    o.append('<g id="head-hair">')
    hp = path(hair)
    o.append(f'<path class="none" d="{hp}" fill="url(#hg)"/><path d="{hp}" fill="url(#hair)"/>')
    if female:  # hair in a bun on top of the head
        bun = path(full([(300, 14), (282, 18), (274, 32), (282, 50), (300, 54)]))
        o.append(f'<path class="none" d="{bun}" fill="url(#hg)"/><path d="{bun}" fill="url(#hair)"/>')
    o.append("</g></svg>")
    return "\n".join(o)


if __name__ == "__main__":
    for sex in ("male", "female"):
        for v in ("front", "back"):
            with open(os.path.join(HERE, f"{sex}-{v}.svg"), "w") as f:
                f.write(build(v, sex == "female"))
            print("wrote", f"{sex}-{v}.svg")
