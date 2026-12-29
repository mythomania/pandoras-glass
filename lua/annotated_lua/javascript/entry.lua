-- The module that a program of others starts with and that hands our code what it uses, as Lua doesn't import modules of JavaScript itself. An example is the extension for VS Code.
--
-- entry(facts_of, path, name) -> its text, or nil and problems
--   path, name: a function that the file returns in its table. Its first parameter is a record whose fields have types of the files in provided.lua. The module exports a function of the same
--     name that takes the others
local new_plan = require("annotated_lua.javascript.plan")
local paths = require("annotated_lua.javascript.paths")
local provided = require("annotated_lua.javascript.provided")
local shapes = require("annotated_lua.javascript.shapes")
local tree = require("annotated_lua.javascript.tree")

return function(facts_of, path, name)
	local facts = facts_of(path)
	local function refuse(message) return nil, { { file = path, from = 1, to = 1, message = message } } end
	-- Whatever else it refuses is told when the file itself is compiled.
	local export = new_plan(facts, function() end).exports[name]
	local func = export and export.kind == "function" and tree.strip(export.node.func or export.node.value or export.node)
	local type = func and facts.function_type(func)
	if not type then return refuse("this file returns no function " .. name) end
	local first = shapes.members(type.params[1])
	if #first ~= 1 or shapes.shape(first[1]) ~= "record" then return refuse("the first parameter of " .. name .. " has to be a record of what it uses") end
	local record, names = first[1].bound or first[1], {}
	for field in pairs(record.fields) do names[#names + 1] = field end
	table.sort(names)
	local imports, given, is_imported = {}, {}, {}
	for index, field in ipairs(names) do
		local list = shapes.members(record.fields[field].get)
		local from = #list == 1 and provided[(list[1].bound or list[1]).file]
		if not from then return refuse("the field " .. field .. " of what " .. name .. " takes first has no type of a file in lua/annotated_lua/javascript/provided.lua") end
		local as = from:gsub("^node:", ""):gsub("[^%w_]", "_")
		if from ~= "" and not is_imported[from] then
			is_imported[from], imports[#imports + 1] = true, ("import * as %s from %q;"):format(as, from)
		end
		given[index] = ("\t%s: %s,"):format(field, from == "" and "globalThis" or as)
	end
	imports[#imports + 1] = ('import * as own from "./%s";'):format(paths.output(path))
	return "// Made by lua/annotated_lua/javascript/entry.lua: hands " .. path .. " what it uses.\n" .. table.concat(imports, "\n") .. "\n\nconst given = {\n" .. table.concat(given, "\n") .. "\n};\n"
		.. ("export const %s = (...others) => own.%s(given, ...others);\n"):format(name, name)
end
