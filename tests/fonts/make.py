# Builds the fonts tests/glyphs_test.lua draws (needs fontTools):
#   python3 tests/fonts/make.py tests/fonts
# colrv1.ttf: each of A..H maps to a glyph exercising one kind of paint:
#   solid fill, linear, radial and sweep gradients, a transform, a
#   composite, a nested color glyph and the text color.
# cff.otf: CFF (cubic) outlines: "O" a ring, "I" a bar.
# var.ttf: TrueType outlines with a wght axis (100..900): "I" a bar whose
#   width follows the weight.
import os, sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.colorLib.builder import buildCOLR, buildCPAL
from fontTools.ttLib.tables.otTables import PaintFormat, CompositeMode, ExtendMode

UPEM = 1000

def rect(x0, y0, x1, y1):
    pen = TTGlyphPen(None)
    pen.moveTo((x0, y0)); pen.lineTo((x0, y1)); pen.lineTo((x1, y1)); pen.lineTo((x1, y0)); pen.closePath()
    return pen.glyph()

def empty():
    return TTGlyphPen(None).glyph()

names = [".notdef", "square", "bar", "A", "B", "C", "D", "E", "F", "G", "H"]
glyphs = {n: empty() for n in names}
glyphs["square"] = rect(100, 0, 900, 800)
glyphs["bar"] = rect(100, 300, 900, 500)
glyphs[".notdef"] = rect(100, 0, 500, 700)
for n in "ABCDEFGH":
    glyphs[n] = rect(100, 0, 900, 800)

fb = FontBuilder(UPEM, isTTF=True)
fb.setupGlyphOrder(names)
fb.setupCharacterMap({ord(c): c for c in "ABCDEFGH"})
fb.setupGlyf(glyphs)
fb.setupHorizontalMetrics({n: (1000, 100) for n in names})
fb.setupHorizontalHeader(ascent=900, descent=-200)
fb.setupNameTable({"familyName": "Test COLRv1", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=900, sTypoDescender=-200, usWinAscent=900, usWinDescent=200)
fb.setupPost()

RED, GREEN, BLUE, HALF = 0, 1, 2, 3
fb.font["CPAL"] = buildCPAL([[(1, 0, 0, 1), (0, 0.5, 0, 1), (0, 0, 1, 1), (0, 0, 0, 0.5)]])

def solid(i, a=1.0):
    return {"Format": PaintFormat.PaintSolid, "PaletteIndex": i, "Alpha": a}

def glyph(name, paint):
    return {"Format": PaintFormat.PaintGlyph, "Glyph": name, "Paint": paint}

def line(stops, extend=ExtendMode.PAD):
    return {"Extend": extend, "ColorStop": [{"StopOffset": o, "PaletteIndex": i, "Alpha": 1.0} for o, i in stops]}

colr = {
    "A": glyph("square", solid(RED)),
    "B": glyph("square", {"Format": PaintFormat.PaintLinearGradient, "ColorLine": line([(0, RED), (1, BLUE)]),
                          "x0": 100, "y0": 0, "x1": 900, "y1": 0, "x2": 100, "y2": 800}),
    "C": glyph("square", {"Format": PaintFormat.PaintRadialGradient, "ColorLine": line([(0, RED), (1, BLUE)]),
                          "x0": 500, "y0": 400, "r0": 0, "x1": 500, "y1": 400, "r1": 400}),
    "D": glyph("square", {"Format": PaintFormat.PaintSweepGradient, "ColorLine": line([(0, RED), (0.5, GREEN), (1, BLUE)]),
                          "centerX": 500, "centerY": 400, "startAngle": 0, "endAngle": 360}),
    "E": {"Format": PaintFormat.PaintTranslate, "dx": 0, "dy": 300, "Paint": glyph("bar", solid(GREEN))},
    "F": {"Format": PaintFormat.PaintComposite, "CompositeMode": CompositeMode.MULTIPLY,
          "SourcePaint": glyph("square", solid(BLUE)), "BackdropPaint": glyph("bar", solid(RED))},
    "G": {"Format": PaintFormat.PaintColrLayers, "Layers": [
        {"Format": PaintFormat.PaintColrGlyph, "Glyph": "A"},
        glyph("bar", solid(HALF))]},
    "H": glyph("square", {"Format": PaintFormat.PaintSolid, "PaletteIndex": 0xFFFF, "Alpha": 1.0}),
}
fb.font["COLR"] = buildCOLR(colr, version=1)
fb.save(os.path.join(sys.argv[1], "colrv1.ttf"))

from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.basePen import BasePen

K = 0.5523

def ring(pen, cx, cy, r, ccw):
    k = K * r
    pts = [(cx + r, cy), (cx, cy + r), (cx - r, cy), (cx, cy - r)]
    if not ccw:
        pts = [pts[0], pts[3], pts[2], pts[1]]
    pen.moveTo(pts[0])
    for i in range(4):
        a, b = pts[i], pts[(i + 1) % 4]
        ta = (-(a[1] - cy), a[0] - cx) if ccw else (a[1] - cy, -(a[0] - cx))
        tb = (-(b[1] - cy), b[0] - cx) if ccw else (b[1] - cy, -(b[0] - cx))
        c1 = (a[0] + ta[0] * K, a[1] + ta[1] * K)
        c2 = (b[0] - tb[0] * K, b[1] - tb[1] * K)
        pen.curveTo(c1, c2, b)
    pen.closePath()

cnames = [".notdef", "O", "I"]
charstrings = {}
for n in cnames:
    pen = T2CharStringPen(600, None)
    if n == "O":
        ring(pen, 300, 350, 300, True)
        ring(pen, 300, 350, 200, False)
    elif n == "I":
        pen.moveTo((250, 0)); pen.lineTo((350, 0)); pen.lineTo((350, 700)); pen.lineTo((250, 700)); pen.closePath()
    charstrings[n] = pen.getCharString()
fb = FontBuilder(UPEM, isTTF=False)
fb.setupGlyphOrder(cnames)
fb.setupCharacterMap({ord("O"): "O", ord("I"): "I"})
fb.setupCFF("TestCFF", {"FullName": "Test CFF"}, charstrings, {})
fb.setupHorizontalMetrics({n: (600, 0) for n in cnames})
fb.setupHorizontalHeader(ascent=800, descent=-200)
fb.setupNameTable({"familyName": "Test CFF", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200)
fb.setupPost()
fb.save(os.path.join(sys.argv[1], "cff.otf"))

from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates
vnames = [".notdef", "I"]
fb = FontBuilder(UPEM, isTTF=True)
fb.setupGlyphOrder(vnames)
fb.setupCharacterMap({ord("I"): "I"})
fb.setupGlyf({".notdef": rect(100, 0, 500, 700), "I": rect(250, 0, 350, 700)})
fb.setupHorizontalMetrics({n: (600, 0) for n in vnames})
fb.setupHorizontalHeader(ascent=800, descent=-200)
fb.setupNameTable({"familyName": "Test Var", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200, usWeightClass=100)
fb.setupPost()
fb.setupFvar([("wght", 100, 100, 900, "Weight")], [])
from fontTools.ttLib.tables.TupleVariation import TupleVariation
# rect points in TTGlyphPen order: (x0,y0) (x0,y1) (x1,y1) (x1,y0), then 4 phantom points
fb.setupGvar({"I": [TupleVariation({"wght": (0, 1.0, 1.0)}, [(-100, 0), (-100, 0), (100, 0), (100, 0), (0, 0), (0, 0), (0, 0), (0, 0)])],
              ".notdef": []})
fb.save(os.path.join(sys.argv[1], "var.ttf"))
