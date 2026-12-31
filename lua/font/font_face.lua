-- The description of a font face that font.sandboxed_font_reader writes as JSON. It's validated here, because a malicious font file may
-- have taken over the process that writes it. Pages get the same text and use this file, too.
local contents = require("web.json")
local values = require("web.json_validation")

local M = {}

-- An axis of a variable font. axis_name: "" if the font has no name for it.
--: VariationAxis = { axis_tag = String, axis_name = String, min_axis_value = Number, default_axis_value = Number, max_axis_value = Number, is_hidden = Boolean }
-- A named instance of a variable font, which font menus show as a style.
--: NamedInstance = { instance_name = String, value_by_axis_tag = Map(String, Number) }
--: FontFeature = { feature_tag = String, feature_name = String }
-- Texts are those of the font's name table, or "" if it has none.
-- code_point_ranges: The first and last code point of each range, in ascending order.
-- sample_text, sample_letters: See font.samples.
-- is_incomplete: Whether the file ends before the end of a table.
--: FaceDescription = {
--:   family_name = String,
--:   style_name = String,
--:   version = String,
--:   manufacturer = String,
--:   designer = String,
--:   description = String,
--:   license = String,
--:   license_url = String,
--:   copyright = String,
--:   glyph_count = Number,
--:   character_count = Number,
--:   units_per_em = Number,
--:   ascender = Number,
--:   descender = Number,
--:   code_point_ranges = List(Number),
--:   variation_axes = List(VariationAxis),
--:   named_instances = List(NamedInstance),
--:   font_features = List(FontFeature),
--:   sample_text = String,
--:   sample_letters = String,
--:   is_incomplete = Boolean,
--: }

-- The largest coordinate that is accepted, in font units.
local FARTHEST = 1e7
local WRONG = "its reader answered wrongly"

-- Returns the value. Raises an error if its absolute value is greater than `most`, or if it's NaN.
function M.expect_finite(value, most)
	--: is(value, Number); is(most, Number)
	--: returns(Number)
	-- NaN isn't equal to itself.
	if value ~= value or value > most or value < -most then error(WRONG, 0) end
	return value
end

-- Raises an error if the text can't be a valid description.
function M.parse_face_description(text)
	--: is(text, String)
	--: returns(FaceDescription)
	local f = values.expect_fields((contents.parse(text)))
	local function word(value)
		--: is(value, Optional(contents.Json))
		--: returns(String)
		return value ~= nil and values.expect_text(value) or ""
	end
	local function map(value)
		--: is(value, Optional(contents.Json))
		--: returns(Map(String, Number))
		local out = {} --: is(out, Map(String, Number))
		for key, one in pairs(values.expect_fields(value)) do out[key] = values.expect_number(one) end
		return out
	end
	local ranges, axes, styles, features = {}, {}, {}, {} --: is(ranges, List(Number)); is(axes, List(VariationAxis)); is(styles, List(NamedInstance)); is(features, List(FontFeature))
	local last = -1
	for i, one in ipairs(values.expect_items(f.ranges)) do
		local code = values.expect_number(one)
		-- Ascending, and only characters.
		if code % 1 ~= 0 or code < last or code > 0x10FFFF then error(WRONG, 0) end
		ranges[i], last = code, code
	end
	if #ranges % 2 ~= 0 then error(WRONG, 0) end
	for i, one in ipairs(values.expect_items(f.axes)) do
		local axis = values.expect_fields(one)
		local least, usual, most = values.expect_number(axis.min), values.expect_number(axis.default), values.expect_number(axis.max)
		if not (least <= usual and usual <= most) then error(WRONG, 0) end
		axes[i] = { axis_tag = values.expect_text(axis.tag), axis_name = values.expect_text(axis.name), min_axis_value = M.expect_finite(least, 32768), default_axis_value = usual, max_axis_value = M.expect_finite(most, 32768), is_hidden = values.expect_boolean(axis.is_hidden) }
	end
	for i, one in ipairs(values.expect_items(f.styles)) do
		local style = values.expect_fields(one)
		styles[i] = { instance_name = values.expect_text(style.name), value_by_axis_tag = map(style.axes) }
	end
	for i, one in ipairs(values.expect_items(f.features)) do
		local feature = values.expect_fields(one)
		features[i] = { feature_tag = values.expect_text(feature.tag), feature_name = values.expect_text(feature.name) }
	end
	local units, count = values.expect_number(f.units), 0
	if not (units > 0 and units <= 65536) then error(WRONG, 0) end
	for i = 1, #ranges, 2 do count = count + (ranges[i + 1] or 0) - (ranges[i] or 0) + 1 end
	local out = { family_name = word(f.family), style_name = word(f.style), version = word(f.version), manufacturer = word(f.manufacturer), designer = word(f.designer), description = word(f.description), license = word(f.license),
		license_url = word(f.license_url), copyright = word(f.copyright), glyph_count = values.expect_number(f.glyphs), character_count = count, units_per_em = units, ascender = M.expect_finite(values.expect_number(f.ascender), FARTHEST),
		descender = M.expect_finite(values.expect_number(f.descender), FARTHEST), code_point_ranges = ranges, variation_axes = axes, named_instances = styles, font_features = features, sample_text = word(f.sample), sample_letters = word(f.letters), is_incomplete = values.expect_boolean(f.is_incomplete) }
	--: is(out, FaceDescription)
	return out
end

return M
