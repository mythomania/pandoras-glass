-- edit_test.lua <seed> <programs> [file]...: makes random edits, and asks one type checker again after each. It has to
-- say exactly what a new one says. The files are random programs of several files and the two below, with some edits of
-- each, or those given, with all kinds of edits; then the standard input lists what else can be required, as for
-- types.lua.
local outside = ...
local names = require("names")
local programs = require("tests.programs")
local repository = require("repository")
local source_file = require("source_file")
local typecheck = outside.typecheck or require("typecheck")

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local EDITS = 12  -- of one random program

local annotation_names = {}
for name in ("is extends is_function inline_for_typechecking Function Optional String Number Boolean Map List OneOf Method Distinct Given")
	:gmatch("%S+") do
	annotation_names[name] = true
end
local provided = require("tests.provided")(outside)
local plain = { provided = provided, annotation_names = annotation_names, module_roots = { { "", "" } }, outside = {} }

-- Files that use as much as possible of each other, and errors with places in other files.
local MODULES = { ["shapes.lua"] = [[
--: Point = { x = Number, y = Number }
--: Circle = { kind = "circle", center = Point, radius = Number }
--: Box = { kind = "box", from = Point, to = Point, name = Optional(String) }
--: Shape = OneOf(Circle, Box)
local M = {}
M.unit = 1
function M.point(x, y)
	--: is(x, Number) is(y, Number)
	return { x = x, y = y }
end
function M.circle(center, radius)
	return { kind = "circle", center = center, radius = radius }
end --: is(M.circle, Function({ Point, Number }, { Circle }))
function M.name(box)
	--: is(box, Box)
	return box.name
end
function M.first(list)
	for index, item in ipairs(list) do
		if index > 2 then
			return item
		end
	end
	return nil
end
return M
]], ["list.lua"] = [[
local List = {}
List.__index = List
local function new()
	return setmetatable({ count = 0, last = tonumber("1") }, List)
end
function List:add(text) --: is(text, String)
	self.count = self.count + 1
	return #text
end
function List:size()
	return self.count
end
function List:latest()
	return self.last
end
local M = {}
M.new = new
M.zero = 0
return M
]], ["same.lua"] = [[
local M = {}
function M.same(value)
	return value
end
function M.each(list, visit)
	local made = {}
	for index, item in ipairs(list) do
		made[index] = visit(item)
	end
	return made
end
return M
]], ["store.lua"] = [[
local shapes = require("shapes")
local list = require("list")
local same = require("same")
local M = {}
M.list = list
M.point = shapes.point
function M.make(count)
	local made = list.new()
	for index = 1, count do
		made:add("text " .. index)
	end
	return made
end
function M.corner(box)
	--: is(box, shapes.Box)
	local found = shapes.name(box)
	return same.same(box.from), found
end
function M.twice(numbers)
	return same.each(numbers, function(number) return number * 2 end)
end
return M
]], ["uses.lua"] = [[
local store = require("store")
local shapes = require("shapes")
local made = store.make(3)
local size = made:size() + store.list.zero
local function area(circle)
	return 3 * circle.radius * circle.radius
end
local origin = store.point(0, 0)
local box = { kind = "box", from = origin, to = store.point(1, size) } --: is(box, shapes.Box)
local corner, name = store.corner(box)
local doubled = store.twice({ corner.x, 2 })
local first = shapes.first(doubled)
return (first or 0) + #(name or "") + made:add("x")
]], ["wrong.lua"] = [[
local store = require("store")
local shapes = require("shapes")
local made = store.make("3")
local latest = made:latest() + 1
local first = shapes.first({ 1, 2 }) + 1
local point = store.point(1, "2")
local text = shapes.name({ kind = "box", from = point, to = point }) .. "!"
local missing = made.nothing
return latest + first
]], ["lonely.lua"] = [[
local same = require("same")
local text = same.same("text")
local number = same.same(1) .. nil
return text
]] }

-- Wrappers. What `caretaker` and `membrane` say depends on all these files together, and is only seen in main.lua.
local WRAPPERS = { ["files.lua"] = [=[
--: File = { read = Method({}, { String }), close = Method({}, { Boolean }) }
--: Folder = { all = Method({}, { Given(List(File)) }), open = Method({ String }, { File }) }
--: Bare = { all = Method({}, { List(File) }) }
local M = {}
M.count = 1
return M
]=], ["disk.lua"] = [=[
local files = require("files")
local M = {}
local Memory = {} --: extends(Memory, files.File)
Memory.__index = Memory
function Memory:read()
	return self.text
end
function Memory:close()
	return self.owner:remove(self.text)
end
local Disk = {} --: extends(Disk, files.Folder)
Disk.__index = Disk
function Disk:all()
	local list = {} --: is(list, List(files.File))
	for index, file in ipairs(self.list) do
		list[index] = file
	end
	return list
end
function Disk:open(name)
	return setmetatable({ text = name, owner = self }, Memory)
end
function Disk:remove(name)
	return #self.list > #name
end
function M.new()
	return setmetatable({ list = {} }, Disk)
end
return M
]=], ["guard.lua"] = [=[
local M = {}
local calls = 0
function M.noted(name, ...)
	calls = calls + 1
	return ...
end
function M.logged(object)
	return caretaker(object, function(name, call, ...)
		return M.noted(name, call(...))
	end)
end
function M.revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then
			error("revoked")
		end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
function M.has(list, wanted)
	for _, one in ipairs(list) do
		if one == wanted then
			return true
		end
	end
	return false
end
return M
]=], ["main.lua"] = [=[
local files = require("files")
local disk = require("disk")
local guard = require("guard")
local folder = disk.new() --: is(folder, files.Folder)
local safe, revoke = guard.revocable(folder)
local file = guard.logged(safe:open("a"))
local loud = caretaker(folder, function(name, call, ...)
	return call(...)
end, { open = function(call, self, name)
	return call(self, name .. "!")
end })
local is_there = guard.has(loud:all(), file)
revoke()
return file:read() .. #safe:all()
]=] }

local function sorted_keys(map)
	local keys = {}
	for key in pairs(map) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	return keys
end

-- Edits --------------------------------------------------------------------------------------------------------------

-- The lines of a source, and those that have a pattern.
local function split(source)
	local lines = {}
	for line in (source .. "\n"):gmatch("(.-)\n") do
		lines[#lines + 1] = line
	end
	return lines
end
local function with(lines, pattern)
	local found = {}
	for index, line in ipairs(lines) do
		if line:find(pattern) then
			found[#found + 1] = index
		end
	end
	return found
end

-- Each changes files, { [path] = source }, and returns whether it could. path: one of them. removed: what isn't there
-- any more, in the same form
local KINDS = {}

-- Changes one line that has the pattern.
local function change_line(pattern, change)
	return function(files, path, random)
		local lines = split(files[path])
		local found = with(lines, pattern)
		if #found == 0 then
			return false
		end
		local index = found[random(#found)]
		local changed = change(lines[index], random, lines)
		if changed == lines[index] then
			return false
		end
		lines[index] = changed
		files[path] = table.concat(lines, "\n")
		return true
	end
end

KINDS["a comment"] = change_line("^%s*local ", function(line, random)
	return "-- comment " .. random(1000) .. "\n" .. line
end)
KINDS["an empty line at the top"] = function(files, path)
	files[path] = "\n" .. files[path]
	return true
end
KINDS["spaces"] = change_line("^%s+%S", function(line)
	return " " .. line
end)
KINDS["a wrong operand"] = change_line("^%s*local ", function(line)
	return "local wrong_operand = {} .. 1\n" .. line
end)
KINDS["a value that may be nil"] = change_line("^%s*local ", function(line)
	return "local may_be_nil = tonumber('1')\nmay_be_nil = may_be_nil + 1\n" .. line
end)
KINDS["another constant"] = change_line("[^%w_]%d+[^%w_.]", function(line, random)
	return (line:gsub("([^%w_])%d+([^%w_.])", "%1" .. random(100) .. "%2", 1))
end)
KINDS["a string for a number"] = change_line("[^%w_]%d+[^%w_.]", function(line)
	return (line:gsub("([^%w_])%d+([^%w_.])", "%1'text'%2", 1))
end)
KINDS["a line less"] = change_line("%S", function()
	return ""
end)
KINDS["a line twice"] = change_line("%S", function(line)
	return line .. "\n" .. line
end)
KINDS["a method that compares `self`"] = change_line("^function [%w_]+:", function(line)
	return (line:gsub("%b()", "%0 local is_same = self == self", 1))
end)
KINDS["a method that hands on `self`"] = change_line("^function [%w_]+:", function(line)
	return (line:gsub("%b()", "%0 local other = self", 1))
end)
KINDS["a list that isn't given away"] = change_line("Given%(", function(line)
	return (line:gsub("Given(%b())", "%1", 1))
end)
KINDS["a list that is kept"] = change_line("^\treturn list$", function()
	return "\tself.list = list\n\treturn list"
end)
KINDS["a caretaker that is a membrane"] = change_line("caretaker%(", function(line)
	return (line:gsub("caretaker(%(.-function%()", "membrane%1is_inward, ", 1))
end)
KINDS["an object that isn't wrapped"] = change_line("caretaker%(object", function(line)
	return "local other = object\n" .. line
end)
KINDS["a syntax error"] = change_line("%S", function(line)
	return line .. " )("
end)
KINDS["an unknown name"] = change_line("^%s*local ", function(line)
	return "local _ = a_name_that_is_not_there\n" .. line
end)
KINDS["a function that returns more"] = change_line("^%s*return [%w_]+$", function(line)
	return line .. ", 1"
end)
KINDS["a function that may return nil"] = change_line("^%s*return [%w_]+$", function(line)
	return "if tonumber('1') then return nil end\n" .. line
end)
KINDS["another parameter"] = change_line("^function [%w_.:]+%(", function(line)
	return (line:gsub("%(", "(another, ", 1):gsub("%(another, %)", "(another)"))
end)
KINDS["another written type"] = function(files, path, random)
	-- One with the same fields as another can make unclear in other files which one is meant.
	local pattern = "^%-%-: [%w_]+ = {.*}$"
	local lines = split(files[path])
	local written = with(lines, pattern)
	for _, source in pairs(#written == 0 and files or {}) do
		if #with(split(source), pattern) > 0 then
			return false
		end
	end
	local fields = #written > 0 and lines[written[random(#written)]]:match("= (.*)") or "{ another = Number }"
	table.insert(lines, (written[#written] or 0) + 1, "--: Another" .. random(3) .. " = " .. fields)
	files[path] = table.concat(lines, "\n")
	return true
end
KINDS["a written type less"] = change_line("%-%-:", function(line)
	return (line:gsub("%-%-:", "--", 1))
end)
KINDS["another export"] = change_line("^return [%w_]+$", function(line, random)
	local name = line:match("^return ([%w_]+)$")
	return "function " .. name .. ".added" .. random(3) .. "(x) return x + 1 end\n" .. line
end)
KINDS["another name of an export"] = change_line("^function [%w_]+[.:][%w_]+%(", function(line)
	return (line:gsub("%(", "_renamed(", 1))
end)
KINDS["a field with another type"] = change_line("%-%-:.*= Number", function(line)
	return (line:gsub("= Number", "= String", 1))
end)
KINDS["an export less"] = change_line("^[%w_]+%.[%w_]+ = [%w_.]+$", function()
	return ""
end)
KINDS["another result"] = change_line("^%s*return [%w_.]+$", function(line)
	return (line:gsub("return .*", "return 'text'", 1))
end)
KINDS["a file less"] = function(files, path, _, removed)
	removed[path], files[path] = files[path], nil
	return next(files) ~= nil
end
KINDS["a file more"] = function(files, _, random, removed)
	local path = sorted_keys(removed)[1]
	if path then
		files[path], removed[path] = removed[path], nil
	else
		local directory = sorted_keys(files)[1]:match("^.*/") or ""
		path = directory .. "more" .. random(1000) .. ".lua"
		files[path] = "local M = {}\nfunction M.one() return 1 end\nreturn M\n"
	end
	return true
end
KINDS["another name of a file"] = function(files, path, random)
	files[path:gsub("%.lua$", random(9) .. ".lua")], files[path] = files[path], nil
	return true
end
local function module_of(path)
	return (path:gsub("%.lua$", ""):gsub("^lua/", ""):gsub("/", "."))
end
KINDS["two files that require each other"] = function(files, path)
	for _, other in ipairs(sorted_keys(files)) do
		if other ~= path and files[path]:find("require(\"" .. module_of(other) .. "\")", 1, true) then
			files[other] = "local back = require(\"" .. module_of(path) .. "\")\n" .. files[other]
			return true
		end
	end
	return false
end
KINDS["a file that requires another"] = function(files, path, random)
	local paths = sorted_keys(files)
	local other = module_of(paths[random(#paths)])
	files[path] = "local required" .. random(100) .. " = require(\"" .. other .. "\")\n" .. files[path]
	return true
end
-- After these, no types are looked for in the file.
local STOPS = { ["a syntax error"] = true, ["an unknown name"] = true, ["a file less"] = true,
	["a line less"] = true, ["an export less"] = true, ["another name of a file"] = true }
-- There is nothing for these in lua/.
local ONLY_BELOW = { ["two files that require each other"] = true, ["a list that isn't given away"] = true, ["a list that is kept"] = true,
	["a caretaker that is a membrane"] = true, ["an object that isn't wrapped"] = true }
-- Below, as it isn't an edit of one file.
KINDS["back to before"] = true

-- Comparing ----------------------------------------------------------------------------------------------------------

local function copy(map)
	local made = {}
	for key, value in pairs(map) do
		made[key] = value
	end
	return made
end

-- subject: { files, config, others }. others: { [path] = source }, which can be required and don't change
local function checker_of(subject)
	local known = sorted_keys(subject.others)
	for _, path in ipairs(sorted_keys(subject.files)) do
		known[#known + 1] = path
	end
	return names(subject.config, provided, known)
end

local function make_checker(subject)
	return { typecheck(checker_of(subject), function(path)
		return subject.files[path] or subject.others[path]
	end) }
end

local function errors_of(checker, subject)
	return source_file.show_all(checker[2](sorted_keys(subject.files)), function(path)
		return subject.files[path] or subject.others[path]
	end)
end

local covered, tried, failures = {}, 0, 0
local kinds = sorted_keys(KINDS)

-- steps: kinds of edits to make one after the other, as far as they are possible
local function follow(subject, steps, random, label)
	local checker, removed, history = make_checker(subject), {}, {}
	errors_of(checker, subject)
	local done = {}
	for _, kind in ipairs(steps) do
		local before, was_removed = copy(subject.files), copy(removed)
		local paths = sorted_keys(subject.files)
		local path, is_done = paths[1], nil
		if kind == "back to before" then
			local last = table.remove(history)
			is_done = last ~= nil
			subject.files, removed = last and last.files or before, last and last.removed or removed
		else
			-- Not each file has something for each kind of edit.
			local first = random(#paths)
			for index = 0, #paths - 1 do
				path = paths[(first + index - 1) % #paths + 1]
				is_done = KINDS[kind](subject.files, path, random, removed)
				if is_done then
					break
				end
				subject.files, removed = copy(before), copy(was_removed)
			end
			history[#history + 1] = is_done and { files = before, removed = was_removed } or nil
		end
		if is_done then
			covered[kind], tried, done[#done + 1] = true, tried + 1, kind .. " (" .. path .. ")"
			checker[3](checker_of(subject))
			local again, fresh = errors_of(checker, subject), errors_of(make_checker(subject), subject)
			if again ~= fresh then
				failures = failures + 1
				if failures <= 5 then
					local at = 1
					while again:byte(at) == fresh:byte(at) do
						at = at + 1
					end
					outside.print("FAIL " .. label .. ", after " .. table.concat(done, ", ") .. ": there it says\n"
						.. again:sub(math.max(1, at - 200), at + 200) .. "\n---- and a new checker\n"
						.. fresh:sub(math.max(1, at - 200), at + 200))
				end
				return
			end
		end
	end
end

if #outside.arguments > 2 then
	local others, files = {}, {}
	for path in outside.input():gmatch("[^%z]+") do
		others[path] = outside.read(path)
	end
	for index = 3, #outside.arguments do
		local path = outside.arguments[index]
		files[path], others[path] = outside.read(path), nil
	end
	local config = copy(repository)
	config.outside = copy(repository.outside)
	local random = outside.random(seed)
	for _ = 1, count do
		local steps = copy(kinds)
		for index = #steps, 2, -1 do
			local other = random(index)
			steps[index], steps[other] = steps[other], steps[index]
		end
		-- Only every other one is undone. Not each file has a written type, which some kinds need.
		local all = { "another written type" }
		for index, kind in ipairs(steps) do
			all[#all + 1] = kind
			all[#all + 1] = index % 2 == 0 and "back to before" or nil
		end
		follow({ files = copy(files), others = others, config = config }, all, random, "seed " .. seed)
	end
	for _, kind in ipairs(kinds) do
		if not covered[kind] and not ONLY_BELOW[kind] then
			failures = failures + 1
			outside.print("FAIL: nothing tried '" .. kind .. "'")
		end
	end
else
	local WILDNESS = { 0, 0, 0.003, 0.01 }
	for number = seed, seed + count - 1 do
		local random = outside.random(number)
		local sources, files = programs(random)(WILDNESS[number % #WILDNESS + 1]), {}
		for name, source in pairs(sources) do
			files[name .. ".lua"] = source
		end
		for _, one in ipairs({ sources.m1 and files or MODULES, copy(MODULES), copy(WRAPPERS) }) do
			local steps = {}
			while #steps < EDITS do
				local kind = kinds[random(#kinds)]
				steps[#steps + 1] = random(4) == 1 and "back to before" or kind
				steps[#steps + 1] = STOPS[steps[#steps]] and "back to before" or nil
			end
			follow({ files = copy(one), others = {}, config = plain }, steps, random, "program " .. number)
		end
		-- What only wrappers read of another file.
		local is_tenth = number % 10 == 0
		follow({ files = copy(WRAPPERS), others = {}, config = plain }, is_tenth and { "a list that isn't given away",
			"back to before", "a method that hands on `self`", "back to before", "an object that isn't wrapped",
			"a method that compares `self`", "back to before", "a list that is kept" } or {}, random, "wrappers " .. number)
		-- A circle that stays while other things change, which hardly comes up above.
		follow({ files = copy(MODULES), others = {}, config = plain }, is_tenth and { "a file that requires another",
			"two files that require each other", "another export", "another constant", "another export", "another export" } or {},
			random, "circle " .. number)
	end
end
outside.print(("%d edits of %d kinds, %d failures"):format(tried, #sorted_keys(covered), failures))
return failures == 0
