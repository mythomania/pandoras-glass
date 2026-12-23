#!/usr/bin/env python3
# Writes the character property tables of the text subsystem from the
# Unicode Character Database into lua/unicode/:
#
#   tools/unicode.py <ucd-dir> [out-dir]
#
# <ucd-dir> holds these files of one Unicode version, as published under
# https://www.unicode.org/Public/<version>/ucd/ (some in the subfolders
# named here), all in <ucd-dir> itself:
#
#   LineBreak.txt, EastAsianWidth.txt, UnicodeData.txt, BidiBrackets.txt,
#   DerivedCoreProperties.txt, Scripts.txt, PropertyValueAliases.txt,
#   emoji/emoji-data.txt, extracted/DerivedGeneralCategory.txt,
#   extracted/DerivedBidiClass.txt, auxiliary/GraphemeBreakProperty.txt,
#   auxiliary/WordBreakProperty.txt.
#
# <out-dir> defaults to lua/unicode. Each range table is a list of
# ranges: starts[i] is the first code point of range i, which runs to
# starts[i + 1] - 1, and values[i] is the value of every code point in it.
#
# linebreak_data.lua (line breaking): value = class * 32 + flags, class an
# index into CLASSES (1-based), flags the sum of the FLAGS that hold.
# bidi_data.lua: value = index into BIDI_CLASSES (1-based).
# segment_data.lua (UAX #29): value = gcb + wb * 16 + incb * 512 +
# pict * 2048 + wordlike * 4096, gcb an index into GCB, wb into WB, incb
# into INCB (all 0-based), pict 1 for Extended_Pictographic, wordlike 1 for
# General_Category L* or N*.
# script_data.lua: value = index into the list of ISO 15924 tags (1-based).
# presentation_data.lua (font fallback): value = emoji_presentation +
# ignorable * 2: Emoji_Presentation, Default_Ignorable_Code_Point.
# brackets_data.lua: the Bidi_Paired_Bracket pairs, each bracket mapped to
# its canonical equivalent so that pairs match under canonical equivalence
# (UAX #9 BD16).
import os
import re
import sys

CLASSES = ["XX", "BK", "CR", "LF", "NL", "SP", "ZW", "WJ", "GL", "CM", "ZWJ", "SA", "SG", "AI", "CJ", "CB",
           "AL", "HL", "NU", "ID", "EB", "EM", "OP", "CL", "CP", "QU", "EX", "IS", "SY", "NS", "BA", "BB",
           "B2", "HY", "HH", "IN", "PR", "PO", "JL", "JV", "JT", "H2", "H3", "RI", "AK", "AP", "AS", "VI", "VF"]
# East_Asian_Width F, W or H; General_Category Pi; Pf; Extended_Pictographic
# and unassigned (Cn); General_Category Mn or Mc.
EAST_ASIAN, PI, PF, PICT_CN, MARK = 1, 2, 4, 8, 16

BIDI_CLASSES = ["L", "R", "AL", "EN", "ES", "ET", "AN", "CS", "NSM", "BN", "B", "S", "WS", "ON",
                "LRE", "LRO", "RLE", "RLO", "PDF", "LRI", "RLI", "FSI", "PDI"]
GCB = ["Other", "CR", "LF", "Control", "Extend", "ZWJ", "Regional_Indicator", "Prepend", "SpacingMark",
       "L", "V", "T", "LV", "LVT"]
WB = ["Other", "CR", "LF", "Newline", "Extend", "ZWJ", "Regional_Indicator", "Format", "Katakana",
      "Hebrew_Letter", "ALetter", "Single_Quote", "Double_Quote", "MidNumLet", "MidLetter", "MidNum",
      "Numeric", "ExtendNumLet", "WSegSpace"]
INCB = ["None", "Linker", "Consonant", "Extend"]

LINE = re.compile(r"^([0-9A-F]+)(?:\.\.([0-9A-F]+))?\s*;\s*([A-Za-z0-9_]+)(?:\s*;\s*([A-Za-z0-9_]+))?")
MISSING = re.compile(
    r"^#\s*@missing:\s*([0-9A-F]+)\.\.([0-9A-F]+)\s*;\s*([A-Za-z0-9_]+)(?:\s*;\s*([A-Za-z0-9_]+))?")


def read(path, default=None, prop=None):
    """Per-code-point values of a UCD file, @missing defaults first. With
    prop, the file has lines "range; prop; value" and only those of that
    property count."""
    values = [default] * 0x110000
    explicit = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = MISSING.match(line)
            if m:
                if prop is None or m.group(3) == prop:
                    a, b = int(m.group(1), 16), int(m.group(2), 16)
                    values[a:b + 1] = [m.group(4) if prop else m.group(3)] * (b - a + 1)
                continue
            m = LINE.match(line.split("#", 1)[0])
            if m and (prop is None or m.group(3) == prop):
                a = int(m.group(1), 16)
                b = int(m.group(2), 16) if m.group(2) else a
                explicit.append((a, b, m.group(4) if prop else m.group(3)))
    for a, b, v in explicit:
        values[a:b + 1] = [v] * (b - a + 1)
    return values


def version(path):
    with open(path, encoding="utf-8") as f:
        m = re.search(r"-(\d+\.\d+\.\d+)\.txt", f.readline())
    return m.group(1) if m else "unknown"


def aliases(ucd, prop):
    """Maps every name of a value of property prop to its short name."""
    names = {}
    with open(os.path.join(ucd, "PropertyValueAliases.txt"), encoding="utf-8") as f:
        for line in f:
            fields = [x.strip() for x in line.split("#", 1)[0].split(";")]
            if len(fields) >= 3 and fields[0] == prop:
                for name in fields[1:]:
                    names[name] = fields[1]
    return names


def ranges(value):
    """Range table (starts, values) of value(cp) over all code points."""
    starts, values = [], []
    for cp in range(0x110000):
        v = value(cp)
        if not values or values[-1] != v:
            starts.append(cp)
            values.append(v)
    return starts, values


def lua_list(items):
    lines, line = [], []
    for x in items:
        line.append(str(x))
        if len(line) == 24:
            lines.append("\t\t" + ", ".join(line) + ",")
            line = []
    if line:
        lines.append("\t\t" + ", ".join(line) + ",")
    return "\n".join(lines)


def lua_strings(items):
    return "{ " + ", ".join('"' + x + '"' for x in items) + " }"


def write(out_dir, name, ver, about, fields, table=None):
    """Writes module name: a header (about), the version, fields
    (preformatted "key = value") and optionally a range table."""
    path = os.path.join(out_dir, name)
    with open(path, "w", encoding="utf-8") as f:
        f.write("-- Generated by tools/unicode.py from the Unicode Character Database " + ver + ". Do not edit.\n")
        f.write(about)
        f.write("return {\n")
        f.write('\tversion = "' + ver + '",\n')
        for line in fields:
            f.write("\t" + line + ",\n")
        if table:
            starts, values = table
            f.write("\tstarts = {\n" + lua_list(starts) + "\n\t},\n")
            f.write("\tvalues = {\n" + lua_list(values) + "\n\t},\n")
        f.write("}\n")
    print(path, len(table[0]) if table else 0, "ranges")


def line_break(ucd, out_dir, ver, gc, pict):
    lb = read(os.path.join(ucd, "LineBreak.txt"), "XX")
    ea = read(os.path.join(ucd, "EastAsianWidth.txt"), "N")
    index = {c: i + 1 for i, c in enumerate(CLASSES)}

    def value(cp):
        flags = 0
        if ea[cp] in ("F", "W", "H"):
            flags |= EAST_ASIAN
        if gc[cp] == "Pi":
            flags |= PI
        if gc[cp] == "Pf":
            flags |= PF
        if pict[cp] and gc[cp] == "Cn":
            flags |= PICT_CN
        if gc[cp] in ("Mn", "Mc"):
            flags |= MARK
        return index[lb[cp]] * 32 + flags

    write(out_dir, "linebreak_data.lua", ver,
          "-- Ranges of code points with one line break class and set of flags; see\n"
          "-- tools/unicode.py for the encoding.\n",
          ["classes = " + lua_strings(CLASSES),
           "flags = { east_asian = %d, pi = %d, pf = %d, pict_cn = %d, mark = %d }"
           % (EAST_ASIAN, PI, PF, PICT_CN, MARK)],
          ranges(value))


def bidi(ucd, out_dir, ver):
    names = aliases(ucd, "bc")
    bc = read(os.path.join(ucd, "DerivedBidiClass.txt"), "L")
    index = {c: i + 1 for i, c in enumerate(BIDI_CLASSES)}
    write(out_dir, "bidi_data.lua", ver,
          "-- Ranges of code points with one Bidi_Class; values index classes.\n",
          ["classes = " + lua_strings(BIDI_CLASSES)],
          ranges(lambda cp: index[names[bc[cp]]]))


def brackets(ucd, out_dir, ver):
    decomposition = {}
    with open(os.path.join(ucd, "UnicodeData.txt"), encoding="utf-8") as f:
        for line in f:
            fields = line.split(";")
            d = fields[5].split()
            if len(d) == 1 and not d[0].startswith("<"):
                decomposition[int(fields[0], 16)] = int(d[0], 16)

    def canonical(cp):
        while cp in decomposition:
            cp = decomposition[cp]
        return cp

    opening, closing = [], []
    with open(os.path.join(ucd, "BidiBrackets.txt"), encoding="utf-8") as f:
        for line in f:
            fields = [x.strip() for x in line.split("#", 1)[0].split(";")]
            if len(fields) == 3:
                cp, pair = int(fields[0], 16), int(fields[1], 16)
                if fields[2] == "o":
                    opening.append((cp, canonical(pair)))
                else:
                    closing.append((cp, canonical(cp)))

    def table(pairs):
        return "{\n" + "\n".join("\t\t[%d] = %d," % p for p in sorted(pairs)) + "\n\t}"

    write(out_dir, "brackets_data.lua", ver,
          "-- Bidi_Paired_Bracket pairs under canonical equivalence: opening[cp] is\n"
          "-- the canonical form of the closing bracket that pairs with opening\n"
          "-- bracket cp; closing[cp] the canonical form of closing bracket cp.\n",
          ["opening = " + table(opening), "closing = " + table(closing)])


def segment(ucd, out_dir, ver, gc, pict):
    gcb = read(os.path.join(ucd, "GraphemeBreakProperty.txt"), "Other")
    wb = read(os.path.join(ucd, "WordBreakProperty.txt"), "Other")
    incb = read(os.path.join(ucd, "DerivedCoreProperties.txt"), "None", "InCB")
    gi = {c: i for i, c in enumerate(GCB)}
    wi = {c: i for i, c in enumerate(WB)}
    ii = {c: i for i, c in enumerate(INCB)}

    def value(cp):
        wordlike = 1 if gc[cp][0] in ("L", "N") else 0
        return gi[gcb[cp]] + wi[wb[cp]] * 16 + ii[incb[cp]] * 512 + pict[cp] * 2048 + wordlike * 4096

    write(out_dir, "segment_data.lua", ver,
          "-- Ranges of code points with one set of UAX #29 properties; see\n"
          "-- tools/unicode.py for the encoding.\n",
          ["gcb = " + lua_strings(GCB), "wb = " + lua_strings(WB), "incb = " + lua_strings(INCB)],
          ranges(value))


def script(ucd, out_dir, ver):
    names = aliases(ucd, "sc")
    sc = read(os.path.join(ucd, "Scripts.txt"), "Unknown")
    tags = sorted(set(names[v] for v in sc))
    index = {t: i + 1 for i, t in enumerate(tags)}
    write(out_dir, "script_data.lua", ver,
          "-- Ranges of code points with one Script; values index tags (ISO 15924).\n",
          ["tags = " + lua_strings(tags)],
          ranges(lambda cp: index[names[sc[cp]]]))


def presentation(ucd, out_dir, ver):
    emoji = read(os.path.join(ucd, "emoji-data.txt"), "N", "Emoji_Presentation")
    ignorable = read(os.path.join(ucd, "DerivedCoreProperties.txt"), "N", "Default_Ignorable_Code_Point")
    write(out_dir, "presentation_data.lua", ver,
          "-- Ranges of code points with one value of Emoji_Presentation and\n"
          "-- Default_Ignorable_Code_Point; see tools/unicode.py for the encoding.\n",
          [], ranges(lambda cp: (emoji[cp] != "N") + (ignorable[cp] != "N") * 2))


def main():
    ucd = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "..", "lua", "unicode")
    ver = version(os.path.join(ucd, "LineBreak.txt"))
    gc = read(os.path.join(ucd, "DerivedGeneralCategory.txt"), "Cn")
    pict = [0] * 0x110000
    with open(os.path.join(ucd, "emoji-data.txt"), encoding="utf-8") as f:
        for line in f:
            m = LINE.match(line.split("#", 1)[0])
            if m and m.group(3) == "Extended_Pictographic":
                a = int(m.group(1), 16)
                b = int(m.group(2), 16) if m.group(2) else a
                for cp in range(a, b + 1):
                    pict[cp] = 1
    line_break(ucd, out, ver, gc, pict)
    bidi(ucd, out, ver)
    brackets(ucd, out, ver)
    segment(ucd, out, ver, gc, pict)
    script(ucd, out, ver)
    presentation(ucd, out, ver)


main()
