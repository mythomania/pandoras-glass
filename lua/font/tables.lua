-- Reads what HarfBuzz isn't used for from the tables of a font: the OpenType features, and the names of axes and named instances. If a
-- table is truncated, the results have fewer items.
-- https://learn.microsoft.com/typography/opentype/spec/chapter2 and https://learn.microsoft.com/typography/opentype/spec/fvar
local font_file = require("text.font_file")
local memories = require("bind.memory")

local M = {}

-- name: In all of these types, an ID in the name table. Is nil for features without a name.
--: FeatureRecord = { tag = String, name = Optional(Number) }
--: AxisRecord = { tag = String, name = Number, is_hidden = Boolean }
-- values: In the order of the axes.
--: InstanceRecord = { name = Number, values = List(Number) }
--: Variations = { axes = List(AxisRecord), styles = List(InstanceRecord) }

local MOST_FEATURES, MOST_AXES, MOST_STYLES = 4096, 64, 1000
local number = font_file.number

-- Returns the features of the tables GSUB and GPOS, sorted by tag, each of them once.
function M.list_features(all)
	--: is(all, List(memories.View))
	--: returns(List(FeatureRecord))
	local out, by_tag = {}, {} --: is(out, List(FeatureRecord)); is(by_tag, Map(String, FeatureRecord))
	for _, view in ipairs(all) do
		local list = number(view, 6, 2)
		local count = list and list > 0 and number(view, list, 2) or 0
		for i = 0, math.min(count, MOST_FEATURES) - 1 do
			local record = (list or 0) + 2 + i * 6
			local offset = number(view, record + 4, 2)
			if not offset then break end
			local tag = view:text(record, 4)
			local known = by_tag[tag]
			local one = known or { tag = tag, name = nil } --: is(one, FeatureRecord)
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

-- Reads a signed 16.16 fixed-point number.
local function fixed(view, at)
	--: is(view, memories.View); is(at, Number)
	--: returns(Optional(Number))
	local value = number(view, at, 4)
	return value and (value >= 2 ^ 31 and value - 2 ^ 32 or value) / 65536 or nil
end

function M.read_variations(fvar)
	--: is(fvar, memories.View)
	--: returns(Variations)
	local axes, styles = {}, {} --: is(axes, List(AxisRecord)); is(styles, List(InstanceRecord))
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

return M
