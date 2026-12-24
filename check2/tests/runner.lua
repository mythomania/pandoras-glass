-- runner(outside) -> run. run(sources) -> outcome: checks a program, and runs it in LuaJIT whatever was found.
-- sources: { [name] = source } with "main"; they require each other by name
--   errors: those of the checker; crash: what LuaJIT said when a value was of the wrong kind or missing
--   failed: any other error. broken: the checker itself failed
local checker = require("checker")
local library = require("tests.library")
local show_all = require("errors").show_all

local names = { "is", "extends", "is_function", "inline_for_typechecking", "Function", "Optional", "String", "Number",
	"Boolean", "Map", "List", "OneOf", "Method", "Distinct" }

local function is_crash(message)
	message = tostring(message)
	return message:find("attempt to ") or message:find("bad argument.*expected, got") or message:find("value expected")
		or message:find("index is nil") or message:find("invalid replacement value") or message:find("no loop variable")
end

return function(outside)
	local annotation_names = {}
	for _, name in ipairs(names) do
		annotation_names[name] = true
	end
	local globals = { attempt = true, weak_map = true }
	for name, value in pairs(outside.names.globals) do
		globals[name] = value
	end
	local provided = { globals = globals, modules = outside.names.modules }

	return function(sources, without_running)
		local paths = {}
		for name in pairs(sources) do
			paths[#paths + 1] = name .. ".lua"
		end
		table.sort(paths)
		local function read(path)
			return sources[path:sub(1, -5)]
		end
		local outcome = { errors = {} }
		local ran, problem = pcall(function()
			local check = checker({ provided = provided, annotation_names = annotation_names,
				module_roots = { { "", "" } }, outside = {} }, provided, paths, read)
			check("main.lua")
			outcome.errors = check.errors()
			outcome.text = show_all(outcome.errors, read)
		end)
		outcome.broken = not ran and tostring(problem) or nil
		if without_running then
			return outcome
		end

		local loaded = {}
		local function load_file(name)
			local found = library(function(message)
				outcome.crash = outcome.crash or is_crash(message) and message or nil
			end)
			-- The library of the old checker refuses patterns that capture a position. Here LuaJIT's own functions run.
			for _, name in ipairs({ "find", "match", "gmatch", "gsub" }) do
				found.string[name] = string[name]
			end
			-- A loop that makes a string longer each time gets to gigabytes in a few steps, which `limited` doesn't count.
			function found.string.rep(text, count, between)
				if #text * count > 1e5 then
					error("too long", 0)
				end
				return string.rep(text, count, between)
			end
			function found.require(other)
				if other == "bit" then
					return found.bit
				elseif loaded[other] == nil then
					local result = load_file(other)()
					loaded[other] = result == nil or result
				end
				return loaded[other]
			end
			return outside.load_text(sources[name], name, found)
		end
		local good, message = outside.limited(100, function()
			return load_file("main")()
		end)
		if not good then
			outcome.failed = tostring(message)
			outcome.crash = outcome.crash or is_crash(message) and outcome.failed or nil
		end
		return outcome
	end
end
