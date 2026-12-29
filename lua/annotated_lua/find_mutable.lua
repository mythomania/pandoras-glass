-- find_mutable.lua [<file>...]: finds where `Mutable` is missing in the annotations of these files, or of all that are checked for types, in one pass over them and what they
-- require (readonly.lua). The standard input lists all Lua files, as for check.lua. Changes nothing. Prints a line for each place, with tabs between:
--   path, first and last byte of the type that has to be in a Mutable(...), what it is for, how that is needed, and where: path:from:to
--   what it is for: "is parameter", "function/result", "declaration/field/item" and so on, the outermost first
--   how: "write", if it is changed right there, "handed", if it gets where it can be changed, or "same", as what is in a table that can be changed has to be of exactly one type
-- find_mutable.lua --check [<file>...]: checks them as if nothing could be changed without `Mutable`, and prints the errors.
local outside = ...
local checker = require("annotated_lua.checker")
local readonly = require("annotated_lua.readonly")
local repository = require("pdog.conventions")
local show_all = require("annotated_lua.errors").show_all
local typed = require("annotated_lua.typed")

local paths, known = outside.arguments, {}
local only_checks = paths[1] == "--check"
if only_checks then
	table.remove(paths, 1)
end
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then known[#known + 1] = path end
end
if #paths == 0 then
	for _, path in ipairs(known) do
		if typed(repository, path) then paths[#paths + 1] = path end
	end
end
local sources = {}
local function read(path)
	sources[path] = sources[path] or outside.read(path)
	return sources[path]
end
readonly.mode = only_checks and "check" or "infer"
local start = outside.clock()
local check = checker(repository, outside.names, known, read)
for _, path in ipairs(paths) do
	check(path)
end
local errors = {}
for _, one in ipairs(check.errors()) do
	-- As in check.lua: another file can require one that isn't checked.
	if typed(repository, one.file) then errors[#errors + 1] = one end
end
if #errors > 0 then
	outside.print_error(show_all(errors, read))
end
local needed = readonly.needed()
for _, one in ipairs(needed) do
	local place, why = one.place, one.why or {}
	outside.print(table.concat({ place.path, place.from, place.to, place.context, why.how or "", why.path and ("%s:%d:%d"):format(why.path, why.from, why.to) or "" }, "\t"))
end
outside.print_error(("mutable: %d files, %d errors, %d places, %.2f s, %d MB"):format(#paths, #errors, #needed, outside.clock() - start, outside.collectgarbage("count") / 1024))
return #errors == 0
