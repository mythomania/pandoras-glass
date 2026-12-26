-- Seeing all that is done with an interface, whoever is behind it and without either knowing. tools/watched.lua makes a wrapper for each of them, such
-- as lua/folders/folder_watched.lua, from what is here.
--
--   Watcher: began(called) -> a Watched, for each function that is called, also of the things that were given out
--   Called: on: what it was called on, as text: `File { name = "a.txt", size_bytes = 3 }`. name: of the function. with: what it was given, as text, or
--     nil if nothing
--   Watched: heard(what): for a follower: each thing that it was told, as text. ended(is, about): once, what became of it (results), as text. For a
--     follower that is when it's stopped
--   Long texts are cut to MOST_TEXT bytes, but are otherwise as they are: a mail is in it, and so would be a password.
--
--   watching.log(tools, write) -> a Watcher that hands each beginning and each end to write(line)
--
-- For the wrappers: a Kind says what to do with one type of value: wrap it, if it has functions, and describe it.
--   watching.called(watcher, on, name, call, gives), watching.called_with(watcher, on, name, call, takes, gives), watching.following(watcher, on, name,
--     follow, hears): the same function, but watched. on(): the text for Called
local results = require("results")

local M = {}

--: Called = { on = String, name = String, with = Optional(String) }
--: Watched = { heard = Function({ String }, {}), ended = Function({ String, String }, {}) }
--: Watcher = { began = Function({ Called }, { Watched }) }
--: function Kind(T) return { wrap = Function({ T }, { T }), describe = Function({ T }, { String }) } end
--: function Asked(T) return Function({ results.Told(T) }, { results.Running }) end
--: function AskedWith(A, T) return Function({ A, results.Told(T) }, { results.Running }) end

local MOST_TEXT = 60

M.text = { wrap = function(value) return value end, describe = function(value)
	--: is(value, String)
	local shown = ("%q"):format(value:sub(1, MOST_TEXT)):gsub("\\\n", "\\n")
	return #value > MOST_TEXT and ("%s... (%d bytes)"):format(shown, #value) or shown
end } --: is(M.text, Kind(String))
M.number = { wrap = function(value) return value end, describe = function(value) return tostring(value) end } --: is(M.number, Kind(Number))
M.boolean = { wrap = function(value) return value end, describe = function(value) return tostring(value) end } --: is(M.boolean, Kind(Boolean))
M.nothing = { wrap = function(value) return value end, describe = function() return "" end } --: is(M.nothing, Kind(results.Nothing))

function M.list(kind)
	--: is(kind, Kind(T))
	return { wrap = function(value)
		local all = {} --: is(all, List(T))
		for i, one in ipairs(value) do all[i] = kind.wrap(one) end
		return all
	end, describe = function(value)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(value) do all[i] = kind.describe(one) end
		return "{ " .. table.concat(all, ", ") .. " }"
	end }
end
--: is_function(M.list, { Kind(T) }, { Kind(List(T)) })

function M.optional(kind)
	--: is(kind, Kind(T))
	return { wrap = function(value)
		if value == nil then return nil end
		return kind.wrap(value)
	end, describe = function(value)
		if value == nil then return "nil" end
		return kind.describe(value)
	end }
end
--: is_function(M.optional, { Kind(T) }, { Kind(Optional(T)) })

local function ended(watched, kind, told)
	--: is(watched, Watched)
	--: is(kind, Kind(T))
	--: is(told, results.Told(T))
	return function(result)
		--: is(result, results.Result(T))
		if result.is == "done" then
			-- The end first, as what is told can begin the next.
			watched.ended("done", kind.describe(result.value))
			return told(results.done(kind.wrap(result.value)))
		end
		watched.ended(result.is, results.why(result))
		told(result)
	end
end
--: is_function(ended, { Watched, Kind(T), results.Told(T) }, { results.Told(T) })

function M.called(watcher, on, name, call, gives)
	--: is(watcher, Watcher)
	--: is(on, Function({}, { String }))
	--: is(name, String)
	return function(told) return call(ended(watcher.began({ on = on(), name = name, with = nil }), gives, told)) end
end
--: is_function(M.called, { Watcher, Function({}, { String }), String, Asked(T), Kind(T) }, { Asked(T) })

function M.called_with(watcher, on, name, call, takes, gives)
	--: is(watcher, Watcher)
	--: is(on, Function({}, { String }))
	--: is(name, String)
	return function(argument, told) return call(argument, ended(watcher.began({ on = on(), name = name, with = takes.describe(argument) }), gives, told)) end
end
--: is_function(M.called_with, { Watcher, Function({}, { String }), String, AskedWith(A, T), Kind(A), Kind(T) }, { AskedWith(A, T) })

function M.part(watcher, on, name, kind)
	--: is(watcher, Watcher)
	--: is(on, Function({}, { String }))
	--: is(name, String)
	--: is(kind, Kind(T))
	return { wrap = function(part)
		--: is(part, results.Part(T))
		local more = part.list_more
		return { items = M.list(kind).wrap(part.items), list_more = more and M.called(watcher, on, name, more, M.part(watcher, on, name, kind)) or nil }
	end, describe = function(part)
		--: is(part, results.Part(T))
		return M.list(kind).describe(part.items) .. (part.list_more and " and more" or "")
	end }
end
--: is_function(M.part, { Watcher, Function({}, { String }), String, Kind(T) }, { Kind(results.Part(T)) })

function M.following(watcher, on, name, follow, hears)
	--: is(watcher, Watcher)
	--: is(on, Function({}, { String }))
	--: is(name, String)
	return function(follower)
		local watched, is_over = watcher.began({ on = on(), name = name, with = nil }), false
		local running = follow({ started = function(gap)
			watched.heard("started" .. (gap.can_have_missed_some and ", and can have missed some" or ""))
			follower.started(gap)
		end, heard = function(value)
			watched.heard(hears.describe(value))
			follower.heard(hears.wrap(value))
		end, interrupted = function(why)
			watched.heard("interrupted: " .. why)
			follower.interrupted(why)
		end })
		return { stop = function()
			if not is_over then
				is_over = true
				watched.ended("stopped", "")
			end
			running.stop()
		end }
	end
end
--: is_function(M.following, { Watcher, Function({}, { String }), String, Function({ results.Follower(T) }, { results.Running }), Kind(T) }, { Function({ results.Follower(T) }, { results.Running }) })

function M.log(tools, write)
	--: is(tools, results.Tools)
	--: is(write, Function({ String }, {}))
	local count = 0
	return { began = function(called)
		--: is(called, Called)
		count = count + 1
		local number, since = count, tools.now_ms()
		write(("%d %s: %s(%s)"):format(number, called.on, called.name, called.with or ""))
		return { heard = function(what)
			--: is(what, String)
			write(("%d heard %s"):format(number, what))
		end, ended = function(is, about)
			--: is(is, String)
			--: is(about, String)
			write(("%d %s after %d ms%s"):format(number, is, tools.now_ms() - since, about ~= "" and ": " .. about or ""))
		end }
	end }
end
--: is_function(M.log, { results.Tools, Function({ String }, {}) }, { Watcher })

return M
