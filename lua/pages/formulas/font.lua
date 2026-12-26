-- What a font says about formulas: OpenType's MATH table (OpenType 1.9, "MATH - The mathematical typesetting table"), which HarfBuzz's functions for it would only read once more.
--
--   font.of(face) -> Metrics of a text.fonts Face, kept with it. All in font units
--   Metrics.has_table: whether the font has the table. Without it, constants has nothing and there are no variants
--   Metrics:variants(gid, is_across) -> its glyphs in all sizes it has, itself first
--   Metrics:parts(gid, is_across) -> what it is put together from in any size, bottom to top or left to right, or nil
--   Metrics:advance(gid) -> how wide it is, without variations
--   Metrics:italics(gid) -> its italics correction, 0 if there is none
local fonts = require("text.fonts")

--: local Face = fonts.Face

local M = {}

-- In the order of the table.
local CONSTANTS = "math_leading axis_height accent_base_height flattened_accent_base_height subscript_shift_down subscript_top_max subscript_baseline_drop_min superscript_shift_up " ..
	"superscript_shift_up_cramped superscript_bottom_min superscript_baseline_drop_max sub_superscript_gap_min superscript_bottom_max_with_subscript space_after_script upper_limit_gap_min " ..
	"upper_limit_baseline_rise_min lower_limit_gap_min lower_limit_baseline_drop_min stack_top_shift_up stack_top_display_shift_up stack_bottom_shift_down stack_bottom_display_shift_down stack_gap_min " ..
	"stack_display_gap_min stretch_stack_top_shift_up stretch_stack_bottom_shift_down stretch_stack_gap_above_min stretch_stack_gap_below_min fraction_numerator_shift_up " ..
	"fraction_numerator_display_shift_up fraction_denominator_shift_down fraction_denominator_display_shift_down fraction_numerator_gap_min fraction_numerator_display_gap_min fraction_rule_thickness " ..
	"fraction_denominator_gap_min fraction_denominator_display_gap_min skewed_fraction_horizontal_gap skewed_fraction_vertical_gap overbar_vertical_gap overbar_rule_thickness overbar_extra_ascender " ..
	"underbar_vertical_gap underbar_rule_thickness underbar_extra_descender radical_vertical_gap radical_display_vertical_gap radical_rule_thickness radical_extra_ascender radical_kern_before_degree " ..
	"radical_kern_after_degree"

--: Part = { gid = Number, from = Number, to = Number, advance = Number, is_extender = Boolean }
-- overlap: how much two parts have to overlap at least.
--: Parts = { list = List(Part), italics = Number, overlap = Number }
local Metrics = {}
Metrics.__index = Metrics

-- The number of two bytes at an offset, or nil if the table ends before.
local function number(view, at)
	--: is(view, String); is(at, Number)
	local a, b = view:byte(at + 1, at + 2)
	return a and b and a * 256 + b or nil
end
--: is_function(number, { String, Number }, { Optional(Number) })

local function signed(view, at)
	--: is(view, String); is(at, Number)
	local v = number(view, at)
	if not v then return nil end
	return v >= 32768 and v - 65536 or v
end
--: is_function(signed, { String, Number }, { Optional(Number) })

-- The place of a glyph in a coverage table, from 0.
local function covered(view, at, gid)
	--: is(view, String); is(at, Number); is(gid, Number)
	local format, count = number(view, at), number(view, at + 2)
	if not format or not count then return nil end
	local size = format == 1 and 2 or 6
	local low, high = 0, count - 1
	while low <= high do
		local middle = math.floor((low + high) / 2)
		local place = at + 4 + middle * size
		local first = number(view, place)
		if not first then return nil end
		local last = first
		if format == 2 then last = number(view, place + 2) or first end
		if gid < first then high = middle - 1
		elseif gid > last then low = middle + 1
		elseif format == 2 then
			local start = number(view, place + 4)
			return start and start + gid - first
		else return middle end
	end
	return nil
end
--: is_function(covered, { String, Number, Number }, { Optional(Number) })

local known = weak_map()
--: is(known, Map(Face, Metrics))

function M.of(face)
	--: is(face, Face)
	local before = known[face]
	if before then return before end
	local view = face.hb:table("MATH")
	local constants = {}
	--: is(constants, Map(String, Number))
	local at = view and number(view, 4)
	if view and at then
		constants.script_percent, constants.script_script_percent = signed(view, at), signed(view, at + 2)
		constants.display_operator_min_height = number(view, at + 6)
		local place = at + 8
		for name in CONSTANTS:gmatch("%S+") do
			constants[name] = signed(view, place)
			place = place + 4
		end
		constants.radical_degree_bottom_raise_percent = signed(view, place)
	end
	-- OS/2, sxHeight, from version 2 on.
	local os2, x_height = face.hb:table("OS/2"), nil
	--: is(x_height, Optional(Number))
	if os2 and (number(os2, 0) or 0) >= 2 then x_height = signed(os2, 86) end
	if not x_height or x_height <= 0 then
		local x = face.font:glyph(0x78)
		local box = x and face.font:glyph_extents(x)
		x_height = box and box.y_bearing or face.units / 2
	end
	-- hhea, numberOfHMetrics; hmtx: all after them are as wide as the last.
	local hhea = face.hb:table("hhea")
	local width_count = hhea and number(hhea, 34) or 1
	local made = setmetatable({ widths = face.hb:table("hmtx") or "", width_count = width_count, face = face, view = at and view or nil, has_table = at ~= nil and view ~= nil, constants = constants, x_height = x_height }, Metrics)
	--: is(made.view, Optional(String))
	known[face] = made
	return made
end
--: is_function(M.of, { Face }, { Metrics })

-- Where MathGlyphConstruction of a glyph is.
local function construction(self, gid, is_across)
	--: is(self, Metrics); is(gid, Number); is(is_across, Boolean)
	local view = self.view
	local base = view and number(view, 8)
	if not view or not base or base == 0 then return nil end
	local coverage, upward = number(view, base + (is_across and 4 or 2)), number(view, base + 6)
	if not coverage or coverage == 0 or not upward then return nil end
	local index = covered(view, base + coverage, gid)
	local offset = index and number(view, base + 10 + 2 * (index + (is_across and upward or 0)))
	return offset and offset ~= 0 and base + offset or nil
end
--: is_function(construction, { Metrics, Number, Boolean }, { Optional(Number) })

function Metrics:variants(gid, is_across)
	--: is(gid, Number); is(is_across, Boolean)
	local out, view = { gid }, self.view
	--: is(out, List(Number))
	local at = construction(self, gid, is_across)
	if not view or not at then return out end
	for i = 0, (number(view, at + 2) or 0) - 1 do
		local one = number(view, at + 4 + 4 * i)
		if one and one ~= gid then out[#out + 1] = one end
	end
	return out
end
--: is_function(Metrics.variants, { Metrics, Number, Boolean }, { List(Number) })

function Metrics:parts(gid, is_across)
	--: is(gid, Number); is(is_across, Boolean)
	local view = self.view
	local at = construction(self, gid, is_across)
	local base, offset = view and number(view, 8), view and at and number(view, at)
	if not view or not at or not base or not offset or offset == 0 then return nil end
	local from = at + offset
	local list = {}
	--: is(list, List(Part))
	for i = 0, (number(view, from + 4) or 0) - 1 do
		local place = from + 6 + 10 * i
		local one, first, last, advance, flags = number(view, place), number(view, place + 2), number(view, place + 4), number(view, place + 6),
			number(view, place + 8)
		if one and first and last and advance and flags then list[#list + 1] = { gid = one, from = first, to = last, advance = advance, is_extender = flags % 2 == 1 } end
	end
	if #list == 0 then return nil end
	return { list = list, italics = signed(view, from) or 0, overlap = number(view, base) or 0 }
end
--: is_function(Metrics.parts, { Metrics, Number, Boolean }, { Optional(Parts) })

function Metrics:advance(gid)
	--: is(gid, Number)
	local widths, count = self.widths, self.width_count
	return number(widths, 4 * math.min(gid, count - 1)) or 0
end
--: is_function(Metrics.advance, { Metrics, Number }, { Number })

function Metrics:italics(gid)
	--: is(gid, Number)
	local view = self.view
	local info = view and number(view, 6)
	local offset = view and info and info ~= 0 and number(view, info)
	if not view or not info or not offset or offset == 0 then return 0 end
	local at = info + offset
	local coverage = number(view, at)
	local index = coverage and coverage ~= 0 and covered(view, at + coverage, gid)
	return index and signed(view, at + 4 + 4 * index) or 0
end
--: is_function(Metrics.italics, { Metrics, Number }, { Number })

return M
