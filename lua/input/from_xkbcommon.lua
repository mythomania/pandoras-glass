-- Writes lua/input/keysyms.lua, the X keysym tables the keyboard code uses, from libxkbcommon's sources and the Unicode Character Database:
--
--   bin/luajit lua/input/from_xkbcommon.lua XKBCOMMON UCD [OUT-FILE]
--
-- XKBCOMMON: a libxkbcommon source tree (for example the output of `nix build nixpkgs#libxkbcommon.src`); its version is read from
-- meson.build. Used from it:
--   include/xkbcommon/xkbcommon-keysyms.h: every keysym name, including the deprecated aliases xkb_keysym_from_name accepts; a
--     Unicode position in parentheses marks a deprecated mapping, which xkb_utf32_to_keysym never returns.
--   data/keysyms.yaml: each legacy keysym's code point (what xkb_keysym_to_utf32 gives) and its lower/upper case keysym (what
--     xkb_keysym_to_lower/upper give for keysyms up to 0x13be).
-- UCD: a folder with UnicodeData.txt and DerivedCoreProperties.txt, see ucd.lua, from which the case mappings and properties of Unicode
-- keysyms (0x01000100 and up) and the case properties of legacy keysyms' code points are derived, as libxkbcommon derives them from ICU:
-- simple case mappings, Lowercase, Uppercase and General_Category Lt, with U+00DF ß uppercasing to U+1E9E.
--
-- Case data is one number per keysym or code point: offset * 4 + L * 2 + U, where L means "has a lower case or is upper/title case", U "has an
-- upper case or is lower case", and offset is the distance to the other case (keysym + offset is the lower case when L, keysym - offset the
-- upper case when U), as in libxkbcommon's src/keysym-case-mappings.c.
local root = arg[0]:match("^(.*)lua/input/[^/]*$")
local source = arg[1]
local formatted = loadfile(root .. "lua/pdog/formatted_text.lua")(root .. ".")
local ucd = dofile(root .. "lua/unicode/from_ucd/ucd.lua")(assert(arg[2], "lua/input/from_xkbcommon.lua XKBCOMMON UCD [OUT-FILE]"))
local out = arg[3] or root .. "lua/input/keysyms.lua"
local LEGACY_CASE_MAX = 0x13BE
local UNICODE_OFFSET, UNICODE_FIRST, UNICODE_LAST = 0x01000000, 0x100, 0x10FFFF

local function open(path) return assert(io.open(source .. "/" .. path, "rb")) end

local function sorted_keys(map)
	local keys = {}
	for key in pairs(map) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end

local meson = open("meson.build")
local xkb_version = meson:read("*a"):match("version:%s*'([^']+)'")
meson:close()

local names, is_deprecated = {}, {}
for line in open("include/xkbcommon/xkbcommon-keysyms.h"):lines() do
	local name, value, rest = line:match("^#define%s+XKB_KEY_([%w_]+)%s+(0x%x+)%s*(.*)")
	if name then
		names[#names + 1] = ('["%s"] = 0x%x'):format(name, tonumber(value))
		if rest:find("^/%*%s*%(U%+") then is_deprecated[tonumber(value)] = true end
	end
end

-- By keysym: ["code point"], lower, upper, each if it has it.
local keysyms, current = {}, nil
for line in open("data/keysyms.yaml"):lines() do
	local keysym = line:match("^(0x%x+):")
	if keysym then
		current = {}
		keysyms[tonumber(keysym)] = current
	else
		local field, value = line:match("^  (%l[%l ]*): (0x%x+)")
		if field then current[field] = tonumber(value) end
	end
end

local upper, lower, is_upper, is_lower = {}, {}, {}, {}
for fields in ucd.iterate_rows("UnicodeData") do
	local cp = tonumber(fields[1], 16)
	if fields[3] == "Lt" then is_upper[cp] = true end
	upper[cp], lower[cp] = tonumber(fields[13], 16), tonumber(fields[14], 16)
end
upper[0xDF] = 0x1E9E
for property, set in pairs({ Lowercase = is_lower, Uppercase = is_upper }) do
	for _, range in ipairs(ucd.read_ranges("DerivedCoreProperties", property)) do
		for cp = range.first_code_point, range.last_code_point do set[cp] = true end
	end
end
local ucd_version = ucd.read_version("DerivedCoreProperties")

-- The case data of what has this code point, or nil if it has no case. The deltas are how far the lower case is above it, and the upper case below.
local function packed(lower_delta, upper_delta, cp)
	assert(lower_delta == 0 or upper_delta == 0 or lower_delta == upper_delta, "a character between two cases with different distances")
	local has_lower, has_upper = is_upper[cp] or lower_delta ~= 0, is_lower[cp] or upper_delta ~= 0
	if not has_lower and not has_upper then return nil end
	return (lower_delta ~= 0 and lower_delta or upper_delta) * 4 + (has_lower and 2 or 0) + (has_upper and 1 or 0)
end

local utf32, from_utf32, legacy_case, unicode_case = {}, {}, {}, {}
for _, keysym in ipairs(sorted_keys(keysyms)) do
	local one = keysyms[keysym]
	local cp = one["code point"]
	if cp and keysym < UNICODE_OFFSET then
		if not (keysym >= 0x20 and keysym <= 0x7E or keysym >= 0xA0 and keysym <= 0xFF) then utf32[keysym] = cp end
		if not is_deprecated[keysym] and not from_utf32[cp] then from_utf32[cp] = keysym end
	end
	if cp and keysym <= LEGACY_CASE_MAX then
		legacy_case[keysym] = packed((one.lower or keysym) - keysym, keysym - (one.upper or keysym), cp)
	end
end
for cp = UNICODE_FIRST, UNICODE_LAST do
	unicode_case[cp] = packed((lower[cp] or cp) - cp, cp - (upper[cp] or cp), cp)
end

local function entries(map)
	local items = {}
	for i, key in ipairs(sorted_keys(map)) do items[i] = ("[0x%x] = 0x%x"):format(key, map[key]) end
	return ucd.format_items(items, 8, "\t")
end

-- Runs of keys k, k + step, ... with one value, as start, count, step, value.
local function runs(map)
	local is_done, items = {}, {}
	for _, key in ipairs(sorted_keys(map)) do
		if not is_done[key] then
			local value, count, step = map[key], 1, 1
			for try = 1, 2 do
				local n = 1
				while map[key + n * try] == value and not is_done[key + n * try] do n = n + 1 end
				if n > count then count, step = n, try end
			end
			for i = 0, count - 1 do is_done[key + i * step] = true end
			items[#items + 1] = ("0x%x, %d, %d, %d"):format(key, count, step, value)
		end
	end
	return ucd.format_items(items, 6, "\t")
end

local FUNCTIONS = [==[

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

-- Case entries: offset * 4 + L * 2 + U (see lua/input/from_xkbcommon.lua).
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
]==]

local file = assert(io.open(out, "wb"))
file:write(formatted(table.concat({ "-- Generated by lua/input/from_xkbcommon.lua from libxkbcommon ", xkb_version, " and the Unicode Character\n",
	"-- Database ", ucd_version, ". Do not edit; the generator documents the data.\n",
	"-- Names in header order.\n",
	"local names = {\n", ucd.format_items(names, 6, "\t"), "\n}\n--: is(names, Map(String, Number))\n",
	"local utf32 = {\n", entries(utf32), "\n}\n",
	"local from_utf32 = {\n", entries(from_utf32), "\n}\n",
	"-- Case data as runs: start, count, step, packed value.\n",
	"local legacy_case_runs = {\n", runs(legacy_case), "\n}\n",
	"local unicode_case_runs = {\n", runs(unicode_case), "\n}\n",
	(FUNCTIONS:gsub("@(%u+)@", { XKB = xkb_version, UCD = ucd_version })) })))
file:close()
print(out, #names .. " names, " .. #sorted_keys(utf32) .. " legacy code points, " .. #sorted_keys(legacy_case) + #sorted_keys(unicode_case) .. " case entries")
