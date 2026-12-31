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

local MAX_FEATURES, MAX_AXES, MAX_INSTANCES = 4096, 64, 1000
local read_number = font_file.read_big_endian_number

-- Returns the features of the tables GSUB and GPOS, sorted by tag, each of them once.
function M.list_features(tables)
	--: is(tables, List(memories.View))
	--: returns(List(FeatureRecord))
	local features, by_tag = {}, {} --: is(features, List(FeatureRecord)); is(by_tag, Map(String, FeatureRecord))
	for _, view in ipairs(tables) do
		local feature_list_offset = read_number(view, 6, 2)
		local count = feature_list_offset and feature_list_offset > 0 and read_number(view, feature_list_offset, 2) or 0
		for i = 0, math.min(count, MAX_FEATURES) - 1 do
			local record_offset = (feature_list_offset or 0) + 2 + i * 6
			local feature_offset = read_number(view, record_offset + 4, 2)
			if not feature_offset then break end
			local tag = view:text(record_offset, 4)
			local known_feature = by_tag[tag]
			local feature_record = known_feature or { tag = tag, name = nil } --: is(feature_record, FeatureRecord)
			local feature_table_offset = (feature_list_offset or 0) + feature_offset
			local parameters_offset = read_number(view, feature_table_offset, 2)
			-- Stylistic sets have a version and a name there, character variants a format and a name.
			if parameters_offset and parameters_offset > 0 and not feature_record.name and tag:find("^[sc][sv]%d%d$") then
				local name = read_number(view, feature_table_offset + parameters_offset + 2, 2)
				feature_record.name = name and name >= 256 and name or nil
			end
			if not known_feature then by_tag[tag], features[#features + 1] = feature_record, feature_record end
		end
	end
	table.sort(features, function(a, b) return a.tag < b.tag end)
	return features
end

-- Reads a signed 16.16 fixed-point number.
local function read_fixed(view, offset)
	--: is(view, memories.View); is(offset, Number)
	--: returns(Optional(Number))
	local value = read_number(view, offset, 4)
	return value and (value >= 2 ^ 31 and value - 2 ^ 32 or value) / 65536 or nil
end

function M.read_variations(fvar)
	--: is(fvar, memories.View)
	--: returns(Variations)
	local axes, instances = {}, {} --: is(axes, List(AxisRecord)); is(instances, List(InstanceRecord))
	local axes_offset, axis_count, axis_size, instance_count, instance_size = read_number(fvar, 4, 2) or 0, read_number(fvar, 8, 2) or 0, read_number(fvar, 10, 2) or 0, read_number(fvar, 12, 2) or 0, read_number(fvar, 14, 2) or 0
	if axis_count > MAX_AXES or axis_size < 20 then return { axes = axes, styles = instances } end
	for i = 0, axis_count - 1 do
		local flags, name = read_number(fvar, axes_offset + i * axis_size + 16, 2), read_number(fvar, axes_offset + i * axis_size + 18, 2)
		if not flags or not name then break end
		axes[i + 1] = { tag = fvar:text(axes_offset + i * axis_size, 4), name = name, is_hidden = flags % 2 == 1 }
	end
	for i = 0, math.min(instance_count, MAX_INSTANCES) - 1 do
		local instance_offset = axes_offset + axis_count * axis_size + i * instance_size
		local name, values = read_number(fvar, instance_offset, 2), {} --: is(values, List(Number))
		for k = 1, axis_count do values[k] = read_fixed(fvar, instance_offset + 4 * k) end
		if not name or #values < axis_count then break end
		instances[#instances + 1] = { name = name, values = values }
	end
	return { axes = axes, styles = instances }
end

return M
