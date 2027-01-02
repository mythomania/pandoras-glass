-- Writes lua/input/keysyms.lua from the sources of libxkbcommon and the Unicode Character Database:
--
--   bin/luajit lua/input/from_xkbcommon.lua XKBCOMMON UCD [OUTPUT-FILE]
--
-- XKBCOMMON: The source folder of libxkbcommon, such as the output of `nix build nixpkgs#libxkbcommon.src`. These files are used:
--   meson.build: For the version.
--   include/xkbcommon/xkbcommon-keysyms.h: For the names, including the deprecated ones that xkb_keysym_from_name accepts. A code point in
--     parentheses marks a deprecated mapping, which xkb_utf32_to_keysym never returns.
--   data/keysyms.yaml: For the code points of legacy keysyms (xkb_keysym_to_utf32), and for the lowercase and uppercase keysyms of keysyms
--     up to 0x13be (xkb_keysym_to_lower, xkb_keysym_to_upper).
-- UCD: A folder with UnicodeData.txt and DerivedCoreProperties.txt. See ucd.lua. The case of Unicode keysyms (from 0x01000100 on) and the
-- case properties of legacy keysyms come from there. libxkbcommon gets them from ICU in the same way: simple case mappings, Lowercase,
-- Uppercase and General_Category Lt, and U+1E9E as the uppercase of U+00DF.
--
-- Case data is one number for each keysym or code point, offset * 4 + L * 2 + U, as in src/keysym-case-mappings.c in libxkbcommon:
--   L: 1 if it has a lowercase form, or is uppercase or titlecase itself.
--   U: 1 if it has an uppercase form, or is lowercase itself.
--   offset: The distance to the other form. If L is 1, keysym + offset is the lowercase form. If U is 1, keysym - offset is the uppercase
--     form.
local root = arg[0]:match("^(.*)lua/input/[^/]*$")
local xkbcommon_folder = arg[1]
local formatted = loadfile(root .. "lua/pdog/formatted_text.lua")(root .. ".")
local ucd = dofile(root .. "lua/unicode/from_ucd/ucd.lua")(assert(arg[2], "lua/input/from_xkbcommon.lua XKBCOMMON UCD [OUTPUT-FILE]"))
local output_path = arg[3] or root .. "lua/input/keysyms.lua"
local LEGACY_CASE_MAX = 0x13BE
local UNICODE_OFFSET, UNICODE_FIRST, UNICODE_LAST = 0x01000000, 0x100, 0x10FFFF

local function open_source_file(path) return assert(io.open(xkbcommon_folder .. "/" .. path, "rb")) end

local function sorted_keys(map)
	local keys = {}
	for key in pairs(map) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end

local meson = open_source_file("meson.build")
local xkbcommon_version = meson:read("*a"):match("version:%s*'([^']+)'")
meson:close()

local name_items, is_deprecated = {}, {}
for line in open_source_file("include/xkbcommon/xkbcommon-keysyms.h"):lines() do
	local name, value, rest = line:match("^#define%s+XKB_KEY_([%w_]+)%s+(0x%x+)%s*(.*)")
	if name then
		name_items[#name_items + 1] = ('["%s"] = 0x%x'):format(name, tonumber(value))
		if rest:find("^/%*%s*%(U%+") then is_deprecated[tonumber(value)] = true end
	end
end

-- The properties are named as in the file: "code point", "lower" and "upper", each only if the keysym has one.
local properties_by_keysym, current_properties = {}, nil
for line in open_source_file("data/keysyms.yaml"):lines() do
	local keysym = line:match("^(0x%x+):")
	if keysym then
		current_properties = {}
		properties_by_keysym[tonumber(keysym)] = current_properties
	else
		local field, value = line:match("^  (%l[%l ]*): (0x%x+)")
		if field then current_properties[field] = tonumber(value) end
	end
end

local uppercase_code_points, lowercase_code_points, is_uppercase_or_titlecase, is_lowercase = {}, {}, {}, {}
for fields in ucd.iterate_rows("UnicodeData") do
	local code_point = tonumber(fields[1], 16)
	if fields[3] == "Lt" then is_uppercase_or_titlecase[code_point] = true end
	uppercase_code_points[code_point], lowercase_code_points[code_point] = tonumber(fields[13], 16), tonumber(fields[14], 16)
end
uppercase_code_points[0xDF] = 0x1E9E
for property, has_property in pairs({ Lowercase = is_lowercase, Uppercase = is_uppercase_or_titlecase }) do
	for _, range in ipairs(ucd.read_ranges("DerivedCoreProperties", property)) do
		for code_point = range.first_code_point, range.last_code_point do has_property[code_point] = true end
	end
end
local unicode_version = ucd.read_version("DerivedCoreProperties")

-- lowercase_distance: How much greater the lowercase form is. uppercase_distance: How much smaller the uppercase form is.
-- Returns the case data, or nil if the code point has no case.
local function pack_case_data(lowercase_distance, uppercase_distance, code_point)
	assert(lowercase_distance == 0 or uppercase_distance == 0 or lowercase_distance == uppercase_distance, "a character between two cases with different distances")
	local has_lower, has_upper = is_uppercase_or_titlecase[code_point] or lowercase_distance ~= 0, is_lowercase[code_point] or uppercase_distance ~= 0
	if not has_lower and not has_upper then return nil end
	return (lowercase_distance ~= 0 and lowercase_distance or uppercase_distance) * 4 + (has_lower and 2 or 0) + (has_upper and 1 or 0)
end

local code_points_by_keysym, keysyms_by_code_point, legacy_case_data, unicode_case_data = {}, {}, {}, {}
for _, keysym in ipairs(sorted_keys(properties_by_keysym)) do
	local properties = properties_by_keysym[keysym]
	local code_point = properties["code point"]
	if code_point and keysym < UNICODE_OFFSET then
		if not (keysym >= 0x20 and keysym <= 0x7E or keysym >= 0xA0 and keysym <= 0xFF) then code_points_by_keysym[keysym] = code_point end
		if not is_deprecated[keysym] and not keysyms_by_code_point[code_point] then keysyms_by_code_point[code_point] = keysym end
	end
	if code_point and keysym <= LEGACY_CASE_MAX then
		legacy_case_data[keysym] = pack_case_data((properties.lower or keysym) - keysym, keysym - (properties.upper or keysym), code_point)
	end
end
for code_point = UNICODE_FIRST, UNICODE_LAST do
	unicode_case_data[code_point] = pack_case_data((lowercase_code_points[code_point] or code_point) - code_point, code_point - (uppercase_code_points[code_point] or code_point), code_point)
end

local function format_entries(number_map)
	local items = {}
	for position, key in ipairs(sorted_keys(number_map)) do items[position] = ("[0x%x] = 0x%x"):format(key, number_map[key]) end
	return ucd.format_items(items, 8, "\t")
end

-- Returns runs of keys with the same value: the first key, the number of keys, the distance between them (1 or 2), and the value.
local function format_runs(number_map)
	local is_done, items = {}, {}
	for _, key in ipairs(sorted_keys(number_map)) do
		if not is_done[key] then
			local value, count, step = number_map[key], 1, 1
			for candidate_step = 1, 2 do
				local candidate_count = 1
				while number_map[key + candidate_count * candidate_step] == value and not is_done[key + candidate_count * candidate_step] do candidate_count = candidate_count + 1 end
				if candidate_count > count then count, step = candidate_count, candidate_step end
			end
			for index = 0, count - 1 do is_done[key + index * step] = true end
			items[#items + 1] = ("0x%x, %d, %d, %d"):format(key, count, step, value)
		end
	end
	return ucd.format_items(items, 6, "\t")
end

local FUNCTIONS = [==[

-- Functions for X keysyms. They return the same as the ones of libxkbcommon @XKB@, with the case of Unicode keysyms from
-- Unicode @UCD@.
local utf8 = require("unicode.utf8")

local function expand_runs(runs)
	local values = {}
	for position = 1, #runs, 4 do
		local first, count, step, value = runs[position], runs[position + 1], runs[position + 2], runs[position + 3]
		assert(first and count and step and value)
		for index = 0, count - 1 do values[first + index * step] = value end
	end
	return values
end
local legacy_case_data, unicode_case_data = expand_runs(legacy_case_runs), expand_runs(unicode_case_runs)

local M = { keysyms_by_name = KEYSYMS_BY_NAME }

local UNICODE_OFFSET, UNICODE_MIN, UNICODE_MAX = 0x01000000, 0x01000100, 0x0110ffff
local KEYSYM_MAX = 0x1fffffff
local LEGACY_CASE_MAX = 0x13be

function M.code_point_from_keysym(keysym)
	if (keysym >= 0x20 and keysym <= 0x7e) or (keysym >= 0xa0 and keysym <= 0xff) then return keysym end
	if keysym >= 0x0100d800 and keysym <= 0x0100dfff then return nil end
	if keysym >= UNICODE_OFFSET and keysym <= UNICODE_MAX then return keysym - UNICODE_OFFSET end
	if keysym >= 0x10081200 and keysym <= 0x10081209 then return keysym - 0x10081200 + 0x30 end -- XF86Numeric0..9
	if keysym == 0x1008120a then return 0x2a end -- XF86NumericStar
	if keysym == 0x1008120b then return 0x23 end -- XF86NumericPound
	return code_points_by_keysym[keysym]
end

function M.keysym_from_code_point(code_point)
	if (code_point >= 0x20 and code_point <= 0x7e) or (code_point >= 0xa0 and code_point <= 0xff) then return code_point end
	if (code_point >= 0x08 and code_point <= 0x0b) or code_point == 0x0d or code_point == 0x1b then return 0xff00 + code_point end
	if code_point == 0x7f then return 0xffff end
	if code_point == 0 or (code_point >= 0xd800 and code_point <= 0xdfff) or code_point > 0x10ffff then return 0 end
	return keysyms_by_code_point[code_point] or UNICODE_OFFSET + code_point
end

function M.text_from_keysym(keysym)
	local code_point = M.code_point_from_keysym(keysym)
	if not code_point or code_point == 0 then return nil end
	return utf8.encode_code_point(code_point)
end

local function parse_hexadecimal(digits)
	--: is(digits, String)
	if #digits == 0 or #digits > 8 or digits:find("[^0-9A-Fa-f]") then return nil end
	return tonumber(digits, 16)
end

-- name: A name from xkbcommon-keysyms.h, "U" and a hexadecimal code point, or "0x" and a hexadecimal keysym.
function M.keysym_from_name(name)
	--: is(name, String)
	local keysym = KEYSYMS_BY_NAME[name]
	if keysym then return keysym end
	if name:sub(1, 1) == "U" then
		local code_point = parse_hexadecimal(name:sub(2))
		if not code_point then return nil end
		if code_point > 0xff and code_point <= 0x10ffff then return UNICODE_OFFSET + code_point end
		keysym = M.keysym_from_code_point(code_point)
		return keysym ~= 0 and keysym or nil
	elseif name:sub(1, 2) == "0x" then
		keysym = parse_hexadecimal(name:sub(3))
		if not keysym or keysym > KEYSYM_MAX then return nil end
		return keysym
	elseif name:sub(1, 5) == "XF86_" then
		return M.keysym_from_name("XF86" .. name:sub(6))
	end
	return nil
end

local function get_case_data_and_offset(keysym)
	if keysym <= LEGACY_CASE_MAX then return legacy_case_data[keysym] or 0, 0 end
	if keysym >= UNICODE_MIN and keysym <= UNICODE_MAX then return unicode_case_data[keysym - UNICODE_OFFSET] or 0, UNICODE_OFFSET end
	return 0, 0
end

-- Returns the offset, L and U, as lua/input/from_xkbcommon.lua describes them.
local function unpack_case_data(case_data)
	local flags = case_data % 4
	return (case_data - flags) / 4, flags >= 2, flags % 2 == 1
end

-- Unicode characters below U+0100 have keysyms without the offset.
local function keysym_from_cased_keysym(keysym, base_offset)
	if base_offset ~= 0 and keysym < UNICODE_MIN then return keysym - UNICODE_OFFSET end
	return keysym
end

function M.convert_to_lowercase(keysym)
	local case_data, base_offset = get_case_data_and_offset(keysym)
	if case_data == 0 then return keysym end
	local offset, has_lower = unpack_case_data(case_data)
	return has_lower and keysym_from_cased_keysym(keysym + offset, base_offset) or keysym
end

function M.convert_to_uppercase(keysym)
	local case_data, base_offset = get_case_data_and_offset(keysym)
	if case_data == 0 then return keysym end
	local offset, _, has_upper = unpack_case_data(case_data)
	return has_upper and keysym_from_cased_keysym(keysym - offset, base_offset) or keysym
end

function M.is_lowercase(keysym)
	local _, has_lower, has_upper = unpack_case_data((get_case_data_and_offset(keysym)))
	return has_upper and not has_lower
end

function M.is_uppercase_or_titlecase(keysym)
	local _, has_lower = unpack_case_data((get_case_data_and_offset(keysym)))
	return has_lower
end

function M.is_keypad(keysym)
	return keysym >= 0xff80 and keysym <= 0xffbd
end

function M.is_modifier(keysym)
	return (keysym >= 0xffe1 and keysym <= 0xffee) -- Shift_L .. Hyper_R
		or (keysym >= 0xfe01 and keysym <= 0xfe13) -- ISO_Lock .. ISO_Level5_Lock
		or keysym == 0xff7e or keysym == 0xff7f -- Mode_switch, Num_Lock
end

return M
]==]

local file = assert(io.open(output_path, "wb"))
file:write(formatted(table.concat({ "-- Generated by lua/input/from_xkbcommon.lua from libxkbcommon ", xkbcommon_version, " and the Unicode Character\n",
	"-- Database ", unicode_version, ". Do not edit; the generator documents the data.\n",
	"-- In the order of xkbcommon-keysyms.h.\n",
	"local KEYSYMS_BY_NAME = {\n", ucd.format_items(name_items, 6, "\t"), "\n}\n--: is(KEYSYMS_BY_NAME, Map(String, Number))\n",
	"local code_points_by_keysym = {\n", format_entries(code_points_by_keysym), "\n}\n",
	"local keysyms_by_code_point = {\n", format_entries(keysyms_by_code_point), "\n}\n",
	"-- Runs of case data: the first key, the number of keys, the distance between them, and the value.\n",
	"local legacy_case_runs = {\n", format_runs(legacy_case_data), "\n}\n",
	"local unicode_case_runs = {\n", format_runs(unicode_case_data), "\n}\n",
	(FUNCTIONS:gsub("@(%u+)@", { XKB = xkbcommon_version, UCD = unicode_version })) })))
file:close()
print(output_path, #name_items .. " names, " .. #sorted_keys(code_points_by_keysym) .. " legacy code points, " .. #sorted_keys(legacy_case_data) + #sorted_keys(unicode_case_data) .. " case entries")
