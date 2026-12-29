-- form.lua [--rules <file>]... [--count]: checks the form of the codebase whose files are read from the standard input, as check_names.lua
-- reads them, against the rules of form that repository.lua names, and prints what they refuse, each with what to write instead.
--   --rules <file>: these rule files and not the repository's
--   --count: prints no errors, but for each rule the places where it refuses something, and how often each kind of node stands below each
local outside = ...
local count = require("annotated_lua.form.count")
local repository = require("everything.conventions")
local rules = require("annotated_lua.form.rules")
local source_file = require("annotated_lua.source_file")
local syntax = require("annotated_lua.syntax")

local rule_files
local has_count = false
local arguments = outside.arguments
local at = 1
while arguments[at] do
	if arguments[at] == "--rules" and arguments[at + 1] then
		rule_files = rule_files or {}
		rule_files[#rule_files + 1] = arguments[at + 1]
		at = at + 2
	elseif arguments[at] == "--count" then
		has_count = true
		at = at + 1
	else
		outside.print_error("form.lua [--rules <file>]... [--count]")
		return false
	end
end

local set, problems = rules.load(rule_files or repository.forms, outside)
if not set then
	for _, problem in ipairs(problems) do
		outside.print_error(rules.show(problem))
	end
	outside.print(("form: %d errors in the rules"):format(#problems))
	return false
end

local files = {}
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then files[#files + 1] = path end
end

local counting = count.start(set, has_count)
local failures = 0
-- The source that was read last: the errors of a file are shown before the next is read.
local source
local function read_source()
	return source
end
for _, path in ipairs(files) do
	source = outside.read(path)
	local first = #counting.places + 1
	local chunk = syntax.parse(source)
	-- A file that can't be read as the language is check_names.lua's to report.
	if chunk then
		counting.add(path, chunk, source)
	end
	for index = first, has_count and 0 or #counting.places do
		local place = counting.places[index]
		local rule = place.rule
		local instead = place.written and "`" .. place.written .. "`" or rule.instead
		if place.written and rule.instead then
			instead = instead .. ", or " .. rule.instead
		end
		failures = failures + 1
		outside.print_error(source_file.show({
			file = path, from = place.from, to = place.to, message = "'" .. rule.id .. "' refuses this: write " .. instead,
		}, read_source))
	end
	for _, failure in ipairs(set.failures) do
		failures = failures + 1
		outside.print_error(source_file.show({
			file = path, from = failure.node.from, to = failure.node.to,
			message = "'where' of '" .. failure.rule.id .. "' cannot be told here: " .. failure.message,
		}, read_source))
	end
	set.failures = {}
end

if has_count then
	local by_rule = {}
	for _, place in ipairs(counting.places) do
		local own = by_rule[place.rule] or {}
		by_rule[place.rule] = own
		own[#own + 1] = place
	end
	local lines_of = {}
	for _, rule in ipairs(set.rules) do
		local own = by_rule[rule] or {}
		outside.print(("%s: %d places"):format(rule.id, #own))
		for _, place in ipairs(own) do
			lines_of[place.file] = lines_of[place.file] or outside.read(place.file)
			outside.print("  " .. place.file .. ":" .. source_file.place(lines_of[place.file], place.from))
		end
	end
	for _, row in ipairs(counting.rows()) do
		outside.print(("%s%s.%s: %s %d"):format(row.parent == "" and "" or row.parent .. " > ", row.kind, row.field, row.child == "" and "nothing" or row.child, row.count))
	end
end
outside.print(("form: %d files, %d errors"):format(#files, failures))
return failures == 0 and #files > 0
