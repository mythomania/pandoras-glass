-- runner(outside) -> run. run(sources) -> outcome: checks a program, and runs it in LuaJIT whatever was found.
-- sources: { [name] = source } with "main"; they require each other by name
--   errors: those of the checker; crash: what LuaJIT said when a value was of the wrong kind or missing
--   failed: any other error. broken: the checker itself failed
local checker = require("checker")
local show_all = require("errors").show_all

local annotation_names = require("repository").annotation_names

local function is_crash(message)
	message = tostring(message)
	return message:find("attempt to ") or message:find("bad argument.*expected, got") or message:find("value expected")
		or message:find("index is nil") or message:find("invalid replacement value") or message:find("no loop variable")
end

return function(outside)
	local provided = outside.names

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
			local found = outside.globals()
			-- What `attempt` catches counts, too.
			function found.attempt(f)
				local result, message = attempt(f)
				outcome.crash = outcome.crash or message and is_crash(message) and message or nil
				return result, message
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
