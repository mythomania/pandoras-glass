-- Which fonts the user wants for a text. docs/fonts.md has the rules.
--
--   choice.none(), choice.is_none(choice). choice.over(under, over) -> both, where `over` counts more. nil: nothing is chosen
--   choice.key(choice) -> a text that is the same for choices that lead to the same fonts; the size isn't in it
-- family and those of fallback: the name of an installed family, or a font file's path from / or ~/, where "#2" at the end means the second font in it. size: a factor. features: by four letters, 0: off. axes: by four letters
--: Choice = { family = Optional(String), fallback = Optional(List(String)), size = Optional(Number), weight = Optional(Number), features = Map(String, Number), axes = Map(String, Number) }

local M = {}

function M.none() return { family = nil, fallback = nil, size = nil, weight = nil, features = {}, axes = {} } end
--: is_function(M.none, {}, { Choice })

function M.is_none(one)
	--: is(one, Choice)
	return not (one.family or one.fallback or one.size or one.weight or next(one.features) or next(one.axes))
end
--: is_function(M.is_none, { Choice }, { Boolean })

function M.over(under, over)
	--: is(under, Optional(Choice)); is(over, Optional(Choice))
	if not under or not over then return over or under end
	local out = { family = over.family or under.family, fallback = over.fallback or under.fallback, size = over.size or under.size, weight = over.weight or under.weight, features = {}, axes = {} } --: is(out, Choice)
	-- What is said of another font doesn't fit this one.
	for _, one in ipairs(over.family and { over } or { under, over }) do
		for tag, value in pairs(one.features) do out.features[tag] = value end
		for tag, value in pairs(one.axes) do out.axes[tag] = value end
	end
	return out
end
--: is_function(M.over, { Optional(Choice), Optional(Choice) }, { Optional(Choice) })

-- The values of a map as text, in the order of their names.
function M.said(all)
	--: is(all, Map(String, Number))
	local out = {} --: is(out, List(String))
	for tag, value in pairs(all) do out[#out + 1] = tag .. "=" .. tostring(value) end
	table.sort(out)
	return table.concat(out, ",")
end
--: is_function(M.said, { Map(String, Number) }, { String })

function M.key(one)
	--: is(one, Choice)
	return table.concat({ one.family or "", table.concat(one.fallback or {}, "\1"), tostring(one.weight or ""), M.said(one.features), M.said(one.axes) }, "\0")
end
--: is_function(M.key, { Choice }, { String })

return M
