-- runner(outside) -> run. run(sources) -> outcome: checks a program, and runs it in LuaJIT whatever was found.
-- sources: { [name] = source } with "main"; they require each other by name
--   errors: those of the checker. broken: the checker itself failed
--   failed: the error that the program ended with. crash: the same, unless an accepted program may end with it; or an `is`
--     that wasn't true, see stated.lua
local checker = require("annotated_lua.checker")
local show_all = require("annotated_lua.errors").show_all
local stated = require("annotated_lua.tests.stated")

local annotation_names = require("pdog.conventions").annotation_names

-- What an accepted program may fail with: an unusual value of the right type. All else counts as a crash, so that nothing
-- is overlooked because its message isn't known here. What `error` and `assert` are called with may be anything.
local MAY_FAIL = {
	"^endless$", "^too long$", "stack overflow", "not enough memory", "string length overflow", "result too long",
	"malformed pattern", "unbalanced pattern", "missing '%[' after", "malformed number", "unfinished capture", "invalid pattern capture", "invalid capture index",
	"pattern too complex", "too many captures", "too many results to unpack", "out of range", "%(invalid value%)",
	"table index is NaN", "invalid key to 'next'", "^[^\n]*: cannot sort a list with a gap",
	"invalid value %(nil%) at index %-?%d+ in table for 'concat'",
}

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

		local instrumented, holds, gives = stated(sources)
		-- The messages that the program itself fails with.
		local own = {}
		local function look_at(message)
			message = message == nil and "nil" or message
			local allowed = own[message]
			for _, pattern in ipairs(MAY_FAIL) do
				allowed = allowed or tostring(message):find(pattern)
			end
			outcome.crash = outcome.crash or not allowed and tostring(message) or nil
		end
		local loaded, attempts = {}, 0
		local function load_file(name)
			local found = outside.globals()
			function found.__is(number, ...)
				outcome.crash = outcome.crash or holds(number, ...)
			end
			function found.__returns(number, ...)
				outcome.crash = outcome.crash or gives(number, ...)
				return ...
			end
			-- What `attempt` catches counts, too.
			function found.attempt(f)
				local ran, message = pcall(f)
				if not ran then
					look_at(message)
				end
				-- `limited` only gives an error, and going on after it at each of many levels would take forever.
				attempts = attempts + 1
				if attempts > 1e4 then
					error("endless", 0)
				end
				return attempt(function()
					if ran then
						return message
					end
					error(message, 0)
				end)
			end
			function found.error(message, level)
				local _, whole = pcall(error, message, level == 0 and 0 or (level or 1) + 2)
				own[whole == nil and "nil" or whole] = true
				error(whole, 0)
			end
			function found.assert(...)
				if select("#", ...) > 0 and not (...) then
					local _, message = pcall(assert, ...)
					own[message == nil and "nil" or message] = true
					error(message, 0)
				end
				return assert(...)
			end
			-- A loop that makes a string longer each time gets to gigabytes in a few steps, which `limited` doesn't count.
			function found.string.rep(text, count, between)
				if #text * count > 1e5 then
					error("too long", 0)
				end
				return string.rep(text, count, between)
			end
			-- Nor does it count the steps from one end of a list to a place far away.
			for _, name in ipairs({ "insert", "move" }) do
				local change = found.table[name]
				found.table[name] = function(...)
					for index = 2, select("#", ...) - (name == "insert" and 1 or 0) do
						local place = tonumber((select(index, ...)))
						if place and not (math.abs(place) < 1e6) then
							error("too long", 0)
						end
					end
					return change(...)
				end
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
			return outside.load_text(instrumented[name], name, found)
		end
		local good, message = outside.limited(100, function()
			return load_file("main")()
		end)
		if not good then
			outcome.failed = tostring(message)
			look_at(message)
		end
		return outcome
	end
end
