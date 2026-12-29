-- What a font's own tables say that HarfBuzz isn't asked for: its features and what its axes and named styles are called.
--
--   tables.features(all) -> the features of GSUB and GPOS, by tag, each once: { tag, name }. name: the id of its name in the name table; nil: none
--   tables.variations(fvar) -> { axes, styles }. axes: the id of each axis's name, and whether it's hidden. styles: { name, values }, values in the order of the axes
-- https://learn.microsoft.com/typography/opentype/spec/chapter2 and /fvar. A table that ends early has fewer of them.
local font_file = require("text.font_file")
local memories = require("bind.memory")

local M = {}

--: Feature = { tag = String, name = Optional(Number) }
--: Axis = { tag = String, name = Number, is_hidden = Boolean }
--: Style = { name = Number, values = List(Number) }
--: Variations = { axes = List(Axis), styles = List(Style) }

local MOST_FEATURES, MOST_AXES, MOST_STYLES = 4096, 64, 1000
local number = font_file.number

function M.features(all)
	--: is(all, List(memories.View))
	local out, by_tag = {}, {} --: is(out, List(Feature)); is(by_tag, Map(String, Feature))
	for _, view in ipairs(all) do
		local list = number(view, 6, 2)
		local count = list and list > 0 and number(view, list, 2) or 0
		for i = 0, math.min(count, MOST_FEATURES) - 1 do
			local record = (list or 0) + 2 + i * 6
			local offset = number(view, record + 4, 2)
			if not offset then break end
			local tag = view:text(record, 4)
			local known = by_tag[tag]
			local one = known or { tag = tag, name = nil } --: is(one, Feature)
			local feature = (list or 0) + offset
			local parameters = number(view, feature, 2)
			-- Stylistic sets have a version and a name there, character variants a format and a name.
			if parameters and parameters > 0 and not one.name and tag:find("^[sc][sv]%d%d$") then
				local name = number(view, feature + parameters + 2, 2)
				one.name = name and name >= 256 and name or nil
			end
			if not known then by_tag[tag], out[#out + 1] = one, one end
		end
	end
	table.sort(out, function(a, b) return a.tag < b.tag end)
	return out
end
--: is_function(M.features, { List(memories.View) }, { List(Feature) })

-- 16.16, signed.
local function fixed(view, at)
	--: is(view, memories.View); is(at, Number)
	local value = number(view, at, 4)
	return value and (value >= 2 ^ 31 and value - 2 ^ 32 or value) / 65536 or nil
end
--: is_function(fixed, { memories.View, Number }, { Optional(Number) })

function M.variations(fvar)
	--: is(fvar, memories.View)
	local axes, styles = {}, {} --: is(axes, List(Axis)); is(styles, List(Style))
	local at, count, wide, how_many, style_wide = number(fvar, 4, 2) or 0, number(fvar, 8, 2) or 0, number(fvar, 10, 2) or 0, number(fvar, 12, 2) or 0, number(fvar, 14, 2) or 0
	if count > MOST_AXES or wide < 20 then return { axes = axes, styles = styles } end
	for i = 0, count - 1 do
		local flags, name = number(fvar, at + i * wide + 16, 2), number(fvar, at + i * wide + 18, 2)
		if not flags or not name then break end
		axes[i + 1] = { tag = fvar:text(at + i * wide, 4), name = name, is_hidden = flags % 2 == 1 }
	end
	for i = 0, math.min(how_many, MOST_STYLES) - 1 do
		local from = at + count * wide + i * style_wide
		local name, values = number(fvar, from, 2), {} --: is(values, List(Number))
		for k = 1, count do values[k] = fixed(fvar, from + 4 * k) end
		if not name or #values < count then break end
		styles[#styles + 1] = { name = name, values = values }
	end
	return { axes = axes, styles = styles }
end
--: is_function(M.variations, { memories.View }, { Variations })

return M
