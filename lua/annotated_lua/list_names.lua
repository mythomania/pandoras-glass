-- list_names.lua <file>...: prints a tab-separated line for each symbol declared or used in these files: path, line of the declaration or "-" if it's in another file, role, name, type, number of
-- uses in the file, "exported" or "-". Occurrences of fields without a single known declaration have the role "unresolved field". --all: all Lua files that aren't generated.
-- The standard input lists all Lua files of the repository, each followed by a zero byte.
local outside = ...
local named_symbols = require("annotated_lua.named_symbols")
local source_file = require("annotated_lua.source_file")

local files, paths, is_all = {}, {}, false
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then files[#files + 1] = path end
end
for _, argument in ipairs(outside.arguments) do
	if argument == "--all" then is_all = true else paths[#paths + 1] = argument end
end
local symbols, error_message = named_symbols(outside, files)
if not symbols then
	outside.print_error(error_message)
	return false
end
symbols.each_file(is_all and files or paths, function(file)
	if file.is_fixed then return end
	for _, symbol in ipairs(file.symbols) do
		local line = symbol.from and tostring(source_file.place(file.source, symbol.from)):match("^%d+") or "-"
		outside.print(table.concat({ file.path, line, symbol.role, symbol.name, (symbol.type or "?"):gsub("%s+", " "), #symbol.occurrences, symbol.is_exported and "exported" or "-" }, "\t"))
	end
	for _, occurrence in ipairs(file.unresolved) do
		outside.print(table.concat({ file.path, tostring(source_file.place(file.source, occurrence.from)):match("^%d+"), "unresolved field", occurrence.name, #occurrence.keys, 1, "-" }, "\t"))
	end
end)
return true
