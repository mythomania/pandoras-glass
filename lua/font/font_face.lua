-- What a font says of itself, as font.sandboxed_font_reader writes it. It's checked here, as a broken file may have taken that over; on the computer and in a page, which gets the same text.
--
--   face.read(text) -> a Face; an error if it can't be right. face.finite(value, most) -> value; an error if it's farther from 0 than that, or no number
--   Face: in the font's own words; "" where it says nothing. ranges: its code points, as text.harfbuzz' unicodes has them. characters: how many. sample: a text for it. letters: one or two characters
local contents = require("web.json")
local values = require("web.argument_validation")

local M = {}

--: Axis = { tag = String, name = String, min = Number, default = Number, max = Number, is_hidden = Boolean }
--: Style = { name = String, axes = Map(String, Number) }
--: Feature = { tag = String, name = String }
--: Face = {
--:   family = String,
--:   style = String,
--:   version = String,
--:   manufacturer = String,
--:   designer = String,
--:   description = String,
--:   license = String,
--:   license_url = String,
--:   copyright = String,
--:   glyphs = Number,
--:   characters = Number,
--:   units = Number,
--:   ascender = Number,
--:   descender = Number,
--:   ranges = List(Number),
--:   axes = List(Axis),
--:   styles = List(Style),
--:   features = List(Feature),
--:   sample = String,
--:   letters = String,
--:   is_incomplete = Boolean,
--: }

-- No position in a font is farther out, in its units.
local FARTHEST = 1e7
local WRONG = "its reader answered wrongly"

function M.finite(value, most)
	--: is(value, Number); is(most, Number)
	--: returns(Number)
	-- NaN isn't as large as itself.
	if value ~= value or value > most or value < -most then error(WRONG, 0) end
	return value
end

-- What a face says of itself, from the JSON object that font.sandboxed_font_reader has written.
function M.read(text)
	--: is(text, String)
	--: returns(Face)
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
	local ranges, axes, styles, features = {}, {}, {}, {} --: is(ranges, List(Number)); is(axes, List(Axis)); is(styles, List(Style)); is(features, List(Feature))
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
		axes[i] = { tag = values.expect_text(axis.tag), name = values.expect_text(axis.name), min = M.finite(least, 32768), default = usual, max = M.finite(most, 32768), is_hidden = values.expect_boolean(axis.is_hidden) }
	end
	for i, one in ipairs(values.expect_items(f.styles)) do
		local style = values.expect_fields(one)
		styles[i] = { name = values.expect_text(style.name), axes = map(style.axes) }
	end
	for i, one in ipairs(values.expect_items(f.features)) do
		local feature = values.expect_fields(one)
		features[i] = { tag = values.expect_text(feature.tag), name = values.expect_text(feature.name) }
	end
	local units, count = values.expect_number(f.units), 0
	if not (units > 0 and units <= 65536) then error(WRONG, 0) end
	for i = 1, #ranges, 2 do count = count + (ranges[i + 1] or 0) - (ranges[i] or 0) + 1 end
	local out = { family = word(f.family), style = word(f.style), version = word(f.version), manufacturer = word(f.manufacturer), designer = word(f.designer), description = word(f.description), license = word(f.license),
		license_url = word(f.license_url), copyright = word(f.copyright), glyphs = values.expect_number(f.glyphs), characters = count, units = units, ascender = M.finite(values.expect_number(f.ascender), FARTHEST),
		descender = M.finite(values.expect_number(f.descender), FARTHEST), ranges = ranges, axes = axes, styles = styles, features = features, sample = word(f.sample), letters = word(f.letters), is_incomplete = values.expect_boolean(f.is_incomplete) }
	--: is(out, Face)
	return out
end

return M
