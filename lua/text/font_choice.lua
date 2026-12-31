-- Which fonts the user has chosen for a kind of text. See docs/fonts.md for the rules.
--
-- family, fallback_families: Names of installed families, or paths of font files that begin with / or ~/, where "#2" at the end stands for
-- the second font in the file. size_scale: Relative to the usual size. features, axes: By OpenType tag. The value 0 turns a feature off.
--: FontChoice = { family = Optional(String), fallback_families = Optional(List(String)), size_scale = Optional(Number), weight = Optional(Number), features = Map(String, Number), axes = Map(String, Number) }

local M = {}

function M.create_empty()
	--: returns(FontChoice)
	return { family = nil, fallback_families = nil, size_scale = nil, weight = nil, features = {}, axes = {} }
end

function M.is_empty(font_choice)
	--: is(font_choice, FontChoice)
	--: returns(Boolean)
	return not (font_choice.family or font_choice.fallback_families or font_choice.size_scale or font_choice.weight or next(font_choice.features) or next(font_choice.axes))
end

-- Returns a choice with what overriding_choice contains, and base_choice for the rest. nil stands for a choice without any content.
function M.override(base_choice, overriding_choice)
	--: is(base_choice, Optional(FontChoice)); is(overriding_choice, Optional(FontChoice))
	--: returns(Optional(FontChoice))
	if not base_choice or not overriding_choice then return overriding_choice or base_choice end
	local merged_choice = { family = overriding_choice.family or base_choice.family, fallback_families = overriding_choice.fallback_families or base_choice.fallback_families, size_scale = overriding_choice.size_scale or base_choice.size_scale, weight = overriding_choice.weight or base_choice.weight, features = {}, axes = {} } --: is(merged_choice, FontChoice)
	-- Features and axes are chosen for one font, so they don't apply to another family.
	for _, applied_choice in ipairs(overriding_choice.family and { overriding_choice } or { base_choice, overriding_choice }) do
		for tag, value in pairs(applied_choice.features) do merged_choice.features[tag] = value end
		for tag, value in pairs(applied_choice.axes) do merged_choice.axes[tag] = value end
	end
	return merged_choice
end

-- Returns text like "wdth=87.5,wght=700", ordered by tag.
function M.serialize_tag_values(value_by_tag)
	--: is(value_by_tag, Map(String, Number))
	--: returns(String)
	local serialized_values = {} --: is(serialized_values, List(String))
	for tag, value in pairs(value_by_tag) do serialized_values[#serialized_values + 1] = tag .. "=" .. tostring(value) end
	table.sort(serialized_values)
	return table.concat(serialized_values, ",")
end

-- Returns the same text for choices that lead to the same fonts. size_scale isn't part of it.
function M.get_cache_key(font_choice)
	--: is(font_choice, FontChoice)
	--: returns(String)
	return table.concat({ font_choice.family or "", table.concat(font_choice.fallback_families or {}, "\1"), tostring(font_choice.weight or ""), M.serialize_tag_values(font_choice.features), M.serialize_tag_values(font_choice.axes) }, "\0")
end

return M
