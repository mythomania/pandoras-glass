-- parse.lua [--tree] <file>...: prints the syntax errors of the files, or also the trees of those without one.
local outside = ...
local source_file = require("source_file")
local syntax = require("syntax")
local paths = outside.arguments
local show_tree = paths[1] == "--tree"

local function print_node(node, label, indent)
	local fields, parts = {}, {}
	for name, value in pairs(node) do
		if type(value) ~= "table" and name ~= "type" and name ~= "from" and name ~= "to" and value ~= false then
			fields[#fields + 1] = name
		end
	end
	table.sort(fields)
	for index, name in ipairs(fields) do
		local value = node[name]
		local shown = type(value) == "string" and ("%q"):format(value) or tostring(value)
		parts[index] = " " .. name .. (value == true and "" or "=" .. shown)
	end
	outside.print(indent .. label .. node.type .. " " .. node.from .. "-" .. node.to .. table.concat(parts))
	for _, field in ipairs(syntax.children[node.type]) do
		local value = node[field]
		if value and value.type then
			print_node(value, field .. ": ", indent .. "  ")
		elseif value then
			for index = 1, #value do
				print_node(value[index], field .. "[" .. index .. "]: ", indent .. "  ")
			end
		end
	end
end

local failed = false
for index = show_tree and 2 or 1, #paths do
	local source = outside.read(paths[index])
	local chunk, problem = syntax.parse(source)
	if not chunk then
		failed = true
		local opener = problem.opener and " (opened at " .. source_file.place(source, problem.opener) .. ")" or ""
		outside.print_error(paths[index] .. ":" .. source_file.place(source, problem.from) .. ": "
			.. problem.message .. opener)
	elseif show_tree then
		print_node(chunk, "", "")
	end
end
return not failed
