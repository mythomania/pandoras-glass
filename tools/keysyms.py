#!/usr/bin/env python3
# Writes lua/input/keysyms.lua, the X keysym tables the keyboard code
# uses, from libxkbcommon's sources and the Unicode Character Database:
#
#   tools/keysyms.py <xkbcommon-src> <ucd-dir> [out-file]
#
# <xkbcommon-src> is a libxkbcommon source tree (for example the output of
# `nix build nixpkgs#libxkbcommon.src`); its version is read from
# meson.build. Used from it:
#   include/xkbcommon/xkbcommon-keysyms.h: every keysym name, including the
#     deprecated aliases xkb_keysym_from_name accepts; a
#     Unicode position in parentheses marks a deprecated mapping, which
#     xkb_utf32_to_keysym never returns.
#   data/keysyms.yaml: each legacy keysym's code point (what
#     xkb_keysym_to_utf32 gives) and its lower/upper case keysym (what
#     xkb_keysym_to_lower/upper give for keysyms up to 0x13be).
# <ucd-dir> holds UnicodeData.txt and DerivedCoreProperties.txt, from which
# the case mappings and properties of Unicode keysyms (0x01000100 and up)
# and the case properties of legacy keysyms' code points are derived, as
# libxkbcommon derives them from ICU: simple case mappings, Lowercase,
# Uppercase and General_Category Lt, with U+00DF ß uppercasing to U+1E9E.
#
# Case data is one number per keysym or code point: offset * 4 + L * 2 + U,
# where L means "has a lower case or is upper/title case", U "has an upper
# case or is lower case", and offset is the distance to the other case
# (keysym + offset is the lower case when L, keysym - offset the upper case
# when U), as in libxkbcommon's src/keysym-case-mappings.c.
import os
import re
import sys

DEFINE = re.compile(r"^#define\s+XKB_KEY_(\w+)\s+(0x[0-9a-fA-F]+)\s*(?:/\*(.*?)\*/)?")
LEGACY_CASE_MAX = 0x13BE
UNICODE_MIN = 0x01000100


def read_header(path):
    names, deprecated_cp = [], set()
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = DEFINE.match(line)
            if not m:
                continue
            value = int(m.group(2), 16)
            names.append((m.group(1), value))
            if m.group(3) and re.match(r"\s*\(U\+", m.group(3)):
                deprecated_cp.add(value)
    return names, deprecated_cp


def read_yaml(path):
    """keysym -> {"code point", "lower", "upper"} from data/keysyms.yaml."""
    entries, cur = {}, None
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = re.match(r"^(0x[0-9a-fA-F]+):", line)
            if m:
                cur = entries.setdefault(int(m.group(1), 16), {})
                continue
            m = re.match(r"^  (code point|lower|upper): (0x[0-9a-fA-F]+)", line)
            if m:
                cur[m.group(1)] = int(m.group(2), 16)
    return entries


def read_ucd(ucd):
    upper, lower, title = {}, {}, set()
    with open(os.path.join(ucd, "UnicodeData.txt"), encoding="utf-8") as f:
        for line in f:
            fields = line.split(";")
            cp = int(fields[0], 16)
            if fields[2] == "Lt":
                title.add(cp)
            if fields[12]:
                upper[cp] = int(fields[12], 16)
            if fields[13]:
                lower[cp] = int(fields[13], 16)
    props = {"Lowercase": set(), "Uppercase": set()}
    with open(os.path.join(ucd, "DerivedCoreProperties.txt"), encoding="utf-8") as f:
        for line in f:
            m = re.match(r"^([0-9A-F]+)(?:\.\.([0-9A-F]+))?\s*;\s*(\w+)", line)
            if m and m.group(3) in props:
                a = int(m.group(1), 16)
                b = int(m.group(2), 16) if m.group(2) else a
                props[m.group(3)].update(range(a, b + 1))
    upper[0xDF] = 0x1E9E
    with open(os.path.join(ucd, "DerivedCoreProperties.txt"), encoding="utf-8") as f:
        version = re.search(r"-(\d+\.\d+\.\d+)\.txt", f.readline())
    return upper, lower, title, props["Lowercase"], props["Uppercase"], version.group(1) if version else "unknown"


def packed(lower_delta, upper_delta, is_lower, is_upper):
    if lower_delta and upper_delta and lower_delta != upper_delta:
        raise ValueError((lower_delta, upper_delta))
    has_lower = is_upper or lower_delta != 0
    has_upper = is_lower or upper_delta != 0
    if not (has_lower or has_upper):
        return 0
    return (lower_delta or upper_delta) * 4 + has_lower * 2 + has_upper


def main():
    src, ucd = sys.argv[1], sys.argv[2]
    out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(__file__), "..", "lua", "input",
                                                             "keysyms.lua")
    with open(os.path.join(src, "meson.build"), encoding="utf-8") as f:
        xkb_version = re.search(r"version:\s*'([^']+)'", f.read()).group(1)
    names, deprecated_cp = read_header(os.path.join(src, "include", "xkbcommon", "xkbcommon-keysyms.h"))
    yaml = read_yaml(os.path.join(src, "data", "keysyms.yaml"))
    upper, lower, title, lowercase, uppercase, ucd_version = read_ucd(ucd)

    def case_of_cp(cp):
        return (cp in lowercase, cp in uppercase or cp in title)

    utf32, reverse = {}, {}
    for ks in sorted(yaml):
        cp = yaml[ks].get("code point")
        if cp is None or ks >= 0x01000000:
            continue
        if not (0x20 <= ks <= 0x7E or 0xA0 <= ks <= 0xFF):
            utf32[ks] = cp
        if ks not in deprecated_cp and cp not in reverse:
            reverse[cp] = ks

    legacy_case = {}
    for ks, e in yaml.items():
        cp = e.get("code point")
        if ks > LEGACY_CASE_MAX or cp is None:
            continue
        v = packed(e.get("lower", ks) - ks, ks - e.get("upper", ks), *case_of_cp(cp))
        if v:
            legacy_case[ks] = v

    unicode_case = {}
    for cp in range(UNICODE_MIN - 0x01000000, 0x110000):
        lo, up = lower.get(cp, cp), upper.get(cp, cp)
        v = packed(lo - cp, cp - up, *case_of_cp(cp))
        if v:
            unicode_case[cp] = v

    def lua_list(items, per_line):
        lines = []
        for i in range(0, len(items), per_line):
            lines.append("\t" + " ".join(x + "," for x in items[i:i + per_line]))
        return "\n".join(lines)

    def runs(entries):
        """Runs of keys k, k + step, ... with one value, as start, count, step, value."""
        done, out = set(), []
        for k in sorted(entries):
            if k in done:
                continue
            best = (1, 1)
            for step in (1, 2):
                n = 1
                while k + n * step in entries and k + n * step not in done and entries[k + n * step] == entries[k]:
                    n += 1
                if n > best[0]:
                    best = (n, step)
            n, step = best
            done.update(k + i * step for i in range(n))
            out.append((k, n, step, entries[k]))
        return out

    def run_items(entries):
        return ["0x%x, %d, %d, %d" % r for r in runs(entries)]

    with open(out, "w", encoding="utf-8") as f:
        f.write("-- Generated by tools/keysyms.py from libxkbcommon %s and the Unicode Character\n" % xkb_version)
        f.write("-- Database %s. Do not edit; the generator documents the data.\n" % ucd_version)
        f.write("-- Names in header order.\n")
        f.write("local names = {\n%s\n}\n--: is(names, Map(String, Number))\n" % lua_list(['["%s"] = 0x%x' % nv for nv in names], 6))
        f.write("local utf32 = {\n%s\n}\n" % lua_list(["[0x%x] = 0x%x" % kv for kv in sorted(utf32.items())], 8))
        f.write("local from_utf32 = {\n%s\n}\n" % lua_list(["[0x%x] = 0x%x" % kv for kv in sorted(reverse.items())], 8))
        f.write("-- Case data as runs: start, count, step, packed value.\n")
        f.write("local legacy_case_runs = {\n%s\n}\n" % lua_list(run_items(legacy_case), 6))
        f.write("local unicode_case_runs = {\n%s\n}\n" % lua_list(run_items(unicode_case), 6))
        f.write(FUNCTIONS.replace("@XKB@", xkb_version).replace("@UCD@", ucd_version))
    print(out, len(names), "names,", len(utf32), "legacy code points,", len(legacy_case) + len(unicode_case), "case entries")


FUNCTIONS = r'''
-- X keysyms: names, Unicode and case, as libxkbcommon @XKB@ defines them
-- (xkb_keysym_from_name, xkb_keysym_to_utf32,
-- xkb_utf32_to_keysym, xkb_keysym_to_upper/lower, xkb_keysym_is_lower,
-- xkb_keysym_is_upper_or_title, xkb_keysym_is_keypad, xkb_keysym_is_modifier).
-- Unicode keysyms' case comes from Unicode @UCD@.
local bit = require("bit")

local function expand(runs)
	local t = {}
	for i = 1, #runs, 4 do
		local start, count, step, value = runs[i], runs[i + 1], runs[i + 2], runs[i + 3]
		assert(start and count and step and value)
		for k = 0, count - 1 do t[start + k * step] = value end
	end
	return t
end
local legacy_case, unicode_case = expand(legacy_case_runs), expand(unicode_case_runs)

local M = { names = names }

local UNICODE_OFFSET, UNICODE_MIN, UNICODE_MAX = 0x01000000, 0x01000100, 0x0110ffff
local KEYSYM_MAX = 0x1fffffff
local LEGACY_CASE_MAX = 0x13be

function M.to_utf32(ks)
	if (ks >= 0x20 and ks <= 0x7e) or (ks >= 0xa0 and ks <= 0xff) then return ks end
	if ks >= 0x0100d800 and ks <= 0x0100dfff then return nil end
	if ks >= UNICODE_OFFSET and ks <= UNICODE_MAX then return ks - UNICODE_OFFSET end
	if ks >= 0x10081200 and ks <= 0x10081209 then return ks - 0x10081200 + 0x30 end -- XF86Numeric0..9
	if ks == 0x1008120a then return 0x2a end -- XF86NumericStar
	if ks == 0x1008120b then return 0x23 end -- XF86NumericPound
	return utf32[ks]
end

function M.from_utf32(cp)
	if (cp >= 0x20 and cp <= 0x7e) or (cp >= 0xa0 and cp <= 0xff) then return cp end
	if (cp >= 0x08 and cp <= 0x0b) or cp == 0x0d or cp == 0x1b then return 0xff00 + cp end
	if cp == 0x7f then return 0xffff end
	if cp == 0 or (cp >= 0xd800 and cp <= 0xdfff) or cp > 0x10ffff then return 0 end
	return from_utf32[cp] or UNICODE_OFFSET + cp
end

local function utf8(cp)
	if cp < 0x80 then return string.char(cp) end
	if cp < 0x800 then return string.char(0xc0 + bit.rshift(cp, 6), 0x80 + bit.band(cp, 0x3f)) end
	if cp < 0x10000 then
		return string.char(0xe0 + bit.rshift(cp, 12), 0x80 + bit.band(bit.rshift(cp, 6), 0x3f), 0x80 + bit.band(cp, 0x3f))
	end
	return string.char(0xf0 + bit.rshift(cp, 18), 0x80 + bit.band(bit.rshift(cp, 12), 0x3f),
		0x80 + bit.band(bit.rshift(cp, 6), 0x3f), 0x80 + bit.band(cp, 0x3f))
end
M.utf8 = utf8

-- The UTF-8 text of a keysym, or nil when it has none.
function M.to_utf8(ks)
	local cp = M.to_utf32(ks)
	if not cp or cp == 0 then return nil end
	return utf8(cp)
end

local function hex(s)
	--: is(s, String)
	if #s == 0 or #s > 8 or s:find("[^0-9A-Fa-f]") then return nil end
	return tonumber(s, 16)
end

-- The keysym named name (a keysym name, "U<hex>" for a Unicode character
-- or "0x<hex>" for a raw value), or nil.
function M.from_name(name)
	--: is(name, String)
	local v = names[name]
	if v then return v end
	local first = name:sub(1, 1)
	if first == "U" then
		v = hex(name:sub(2))
		if not v then return nil end
		if v > 0xff and v <= 0x10ffff then return UNICODE_OFFSET + v end
		v = M.from_utf32(v)
		return v ~= 0 and v or nil
	elseif name:sub(1, 2) == "0x" then
		v = hex(name:sub(3))
		if not v or v > KEYSYM_MAX then return nil end
		return v
	elseif name:sub(1, 5) == "XF86_" then
		return M.from_name("XF86" .. name:sub(6))
	end
	return nil
end

local function case_entry(ks)
	if ks <= LEGACY_CASE_MAX then return legacy_case[ks] or 0, 0 end
	if ks >= UNICODE_MIN and ks <= UNICODE_MAX then return unicode_case[ks - UNICODE_OFFSET] or 0, UNICODE_OFFSET end
	return 0, 0
end

-- Case entries: offset * 4 + L * 2 + U (see tools/keysyms.py).
local function unpack_case(v)
	local flags = v % 4
	return (v - flags) / 4, flags >= 2, flags % 2 == 1
end

local function rebase(ks, base)
	if base ~= 0 and ks < UNICODE_MIN then return ks - UNICODE_OFFSET end
	return ks
end

function M.to_lower(ks)
	local v, base = case_entry(ks)
	if v == 0 then return ks end
	local offset, has_lower = unpack_case(v)
	return has_lower and rebase(ks + offset, base) or ks
end

function M.to_upper(ks)
	local v, base = case_entry(ks)
	if v == 0 then return ks end
	local offset, _, has_upper = unpack_case(v)
	return has_upper and rebase(ks - offset, base) or ks
end

function M.is_lower(ks)
	local _, has_lower, has_upper = unpack_case((case_entry(ks)))
	return has_upper and not has_lower
end

function M.is_upper_or_title(ks)
	local _, has_lower = unpack_case((case_entry(ks)))
	return has_lower
end

function M.is_keypad(ks)
	return ks >= 0xff80 and ks <= 0xffbd
end

function M.is_modifier(ks)
	return (ks >= 0xffe1 and ks <= 0xffee) -- Shift_L .. Hyper_R
		or (ks >= 0xfe01 and ks <= 0xfe13) -- ISO_Lock .. ISO_Level5_Lock
		or ks == 0xff7e or ks == 0xff7f -- Mode_switch, Num_Lock
end

return M
'''

main()
