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
local MAX_COORDINATE = 1e7
local INVALID_DESCRIPTION = "its reader answered wrongly"

-- Returns the value. Raises an error if its absolute value is greater than `most`, or if it's NaN.
function M.expect_finite(value, max_absolute_value)
	--: is(value, Number); is(max_absolute_value, Number)
	--: returns(Number)
	-- NaN isn't equal to itself.
	if value ~= value or value > max_absolute_value or value < -max_absolute_value then error(INVALID_DESCRIPTION, 0) end
	return value
end

-- Raises an error if the text can't be a valid description.
function M.parse_face_description(text)
	--: is(text, String)
	--: returns(FaceDescription)
	local face_fields = values.expect_fields((contents.parse(text)))
	local function optional_text(value)
		--: is(value, Optional(contents.Json))
		--: returns(String)
		return value ~= nil and values.expect_text(value) or ""
	end
	local function number_by_key(value)
		--: is(value, Optional(contents.Json))
		--: returns(Map(String, Number))
		local numbers = {} --: is(numbers, Map(String, Number))
		for key, one in pairs(values.expect_fields(value)) do numbers[key] = values.expect_number(one) end
		return numbers
	end
	local ranges, axes, styles, features = {}, {}, {}, {} --: is(ranges, List(Number)); is(axes, List(VariationAxis)); is(styles, List(NamedInstance)); is(features, List(FontFeature))
	local previous_code_point = -1
	for i, one in ipairs(values.expect_items(face_fields.ranges)) do
		local code_point = values.expect_number(one)
		-- Ascending, and only characters.
		if code_point % 1 ~= 0 or code_point < previous_code_point or code_point > 0x10FFFF then error(INVALID_DESCRIPTION, 0) end
		ranges[i], previous_code_point = code_point, code_point
	end
	if #ranges % 2 ~= 0 then error(INVALID_DESCRIPTION, 0) end
	for i, one in ipairs(values.expect_items(face_fields.axes)) do
		local axis = values.expect_fields(one)
		local min_value, default_value, max_value = values.expect_number(axis.min), values.expect_number(axis.default), values.expect_number(axis.max)
		if not (min_value <= default_value and default_value <= max_value) then error(INVALID_DESCRIPTION, 0) end
		axes[i] = { axis_tag = values.expect_text(axis.tag), axis_name = values.expect_text(axis.name), min_axis_value = M.expect_finite(min_value, 32768), default_axis_value = default_value, max_axis_value = M.expect_finite(max_value, 32768), is_hidden = values.expect_boolean(axis.is_hidden) }
	end
	for i, one in ipairs(values.expect_items(face_fields.styles)) do
		local style = values.expect_fields(one)
		styles[i] = { instance_name = values.expect_text(style.name), value_by_axis_tag = number_by_key(style.axes) }
	end
	for i, one in ipairs(values.expect_items(face_fields.features)) do
		local feature = values.expect_fields(one)
		features[i] = { feature_tag = values.expect_text(feature.tag), feature_name = values.expect_text(feature.name) }
	end
	local units_per_em, character_count = values.expect_number(face_fields.units), 0
	if not (units_per_em > 0 and units_per_em <= 65536) then error(INVALID_DESCRIPTION, 0) end
	for i = 1, #ranges, 2 do character_count = character_count + (ranges[i + 1] or 0) - (ranges[i] or 0) + 1 end
	local description = { family_name = optional_text(face_fields.family), style_name = optional_text(face_fields.style), version = optional_text(face_fields.version), manufacturer = optional_text(face_fields.manufacturer), designer = optional_text(face_fields.designer), description = optional_text(face_fields.description), license = optional_text(face_fields.license),
		license_url = optional_text(face_fields.license_url), copyright = optional_text(face_fields.copyright), glyph_count = values.expect_number(face_fields.glyphs), character_count = character_count, units_per_em = units_per_em, ascender = M.expect_finite(values.expect_number(face_fields.ascender), MAX_COORDINATE),
		descender = M.expect_finite(values.expect_number(face_fields.descender), MAX_COORDINATE), code_point_ranges = ranges, variation_axes = axes, named_instances = styles, font_features = features, sample_text = optional_text(face_fields.sample), sample_letters = optional_text(face_fields.letters), is_incomplete = values.expect_boolean(face_fields.is_incomplete) }
	--: is(description, FaceDescription)
	return description
end

return M
