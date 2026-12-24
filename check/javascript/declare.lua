-- What a file that isn't in the page, or has JavaScript by hand, is for the checks of the others: a .d.ts.
--
-- declare(facts_of, path, wanted, with_exports) -> text or nil if nothing is wanted, needs
--   wanted: { [name] = true }: its types that others name. with_exports: also all that the file exports
--   needs: { [path] = { [name] = true } }: types of other files that it names
local paths = require("javascript.paths")
local names = require("javascript.names")
local new_plan = require("javascript.plan")
local shapes = require("javascript.shapes")
local new_types = require("javascript.types")

return function(facts_of, path, wanted, with_exports)
	local facts = facts_of(path)
	local needs, aliases, waiting, seen = {}, {}, {}, {}
	local function want(name)
		if not seen[name] then
			seen[name] = true
			waiting[#waiting + 1] = name
		end
	end
	local writer = new_types(path, function(other, name)
		needs[other] = needs[other] or {}
		needs[other][name] = true
		aliases[other] = paths.name(other)
		return aliases[other]
	end, want)
	local lines = {}

	if with_exports then
		local plan = new_plan(facts, function() end)
		local exported = {}
		for name in pairs(plan.exports) do
			exported[#exported + 1] = name
		end
		table.sort(exported)
		for _, name in ipairs(exported) do
			local export = plan.exports[name]
			local func = export.kind == "function" and facts.function_type(export.node.func)
			if func then
				local text, letters, done = writer.generic({}, function() return writer.call(func) end)
				done()
				lines[#lines + 1] = "export const " .. name .. ": " .. (#letters > 0 and "<" .. table.concat(letters, ", ") .. ">" or "") .. text .. ";"
			elseif export.kind == "value" then
				lines[#lines + 1] = "export const " .. name .. ": " .. writer.value(facts.type(export.node.values[1])) .. ";"
			end
		end
	end

	local sorted = {}
	for name in pairs(wanted) do
		sorted[#sorted + 1] = name
	end
	table.sort(sorted)
	for _, name in ipairs(sorted) do
		want(name)
	end
	while #waiting > 0 do
		local name = table.remove(waiting, 1)
		local type = facts.declared(name)
		if not type then
			lines[#lines + 1] = "export type " .. name .. " = unknown;"
		elseif type.kind == "table" and (type.class or shapes.shape(type) == "record") then
			lines[#lines + 1] = "export interface " .. name .. " {"
			for _, field in ipairs(writer.fields(type)) do
				local text, is_optional = field.text, writer.is_optional(field.text)
				local key = names.is_word(field.name) and field.name or '"' .. field.name .. '"'
				lines[#lines + 1] = "\t" .. key .. (is_optional and "?" or "") .. ": " .. text .. ";"
			end
			lines[#lines + 1] = "}"
		else
			lines[#lines + 1] = "export type " .. name .. " = " .. writer.definition(type) .. ";"
		end
	end
	local head = { "// The types of " .. path .. "." }
	local others = {}
	for other in pairs(aliases) do
		others[#others + 1] = other
	end
	table.sort(others)
	for _, other in ipairs(others) do
		head[#head + 1] = "import type * as " .. aliases[other] .. ' from "' .. paths.relative(path, other) .. '";'
	end
	return #lines > 0 and table.concat(head, "\n") .. "\n\n" .. table.concat(lines, "\n") .. "\n" or nil, needs
end
