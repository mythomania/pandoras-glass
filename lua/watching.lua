-- Seeing all that is done with an interface, whoever is behind it and without either knowing. tools/watched/write.lua makes a wrapper for each of them,
-- such as lua/folders/folder_watched.lua, from what is here.
--
--   Watcher: began(called) -> a Watched, for each function that is called, also of the things that were given out
--     show(where, text) -> what the watcher gets to see of a text. where: "File.name" for a field, or "Folder.add_folder" for what a function was given or told.
--       It never gets a password
--   Called: on: what it was called on, as text: `File { name = (5 bytes), size_bytes = 3 }`. name: of the function. with: what it was given, as text, or
--     nil if nothing
--   Watched: heard(what): for a follower: each thing that it was told, as text. ended(is, about): once, what became of it (results), as text. For a
--     follower that is when it's stopped
--
--   watching.log(tools, write, show) -> a Watcher that hands each beginning and each end to write(line). show: nil for watching.lengths
--   watching.lengths(where, text): only how long it is, so that nothing private is in a log
--   watching.beginnings(most) -> a show that has the first `most` bytes of all texts
--   What the log shows of its own is why something failed, which can name a file or repeat what a server said.
--
-- For the wrappers: a Kind says what to do with one type of value: wrap it, if it has functions; unwrap it, if it was wrapped before; and describe it.
--   watching.called(watcher, on, name, call, gives), watching.called_with(watcher, on, name, call, takes, gives), watching.following(watcher, on, name,
--     follow, hears): the same function, but watched. on(): the text for Called
--   watching.same(compare, kind): of a function that only compares, which isn't told
local results = require("results")

local M = {}

--: Called = { on = String, name = String, with = Optional(String) }
--: Watched = { heard = Function({ String }, {}), ended = Function({ String, String }, {}) }
--: Show = Function({ String, String }, { String })
--: Watcher = { began = Function({ Called }, { Watched }), show = Show }
--: function Kind(T) return { wrap = Function({ T }, { T }), unwrap = Function({ T }, { T }), describe = Function({ T }, { String }) } end
--: function Asked(T) return Function({ results.Told(T) }, { results.Running }) end
--: function AskedWith(A, T) return Function({ A, results.Told(T) }, { results.Running }) end

function M.lengths(_, text) return ("(%d bytes)"):format(#text) end
--: is_function(M.lengths, { String, String }, { String })
function M.beginnings(most)
	--: is(most, Number)
	return function(_, text)
		--: is(text, String)
		local shown = ("%q"):format(text:sub(1, most)):gsub("\\\n", "\\n")
		return #text > most and ("%s... (%d bytes)"):format(shown, #text) or shown
	end
end
--: is_function(M.beginnings, { Number }, { Show })

local function same(value) return value end
--: is_function(same, { T }, { T })
function M.text(watcher, where)
	--: is(watcher, Watcher)
	--: is(where, String)
	return { wrap = same, unwrap = same, describe = function(value) return watcher.show(where, value) end }
end
--: is_function(M.text, { Watcher, String }, { Kind(String) })
-- Of a password.
M.secret = { wrap = same, unwrap = same, describe = function() return "(secret)" end } --: is(M.secret, Kind(String))
M.number = { wrap = same, unwrap = same, describe = function(value) return tostring(value) end } --: is(M.number, Kind(Number))
M.boolean = { wrap = same, unwrap = same, describe = function(value) return tostring(value) end } --: is(M.boolean, Kind(Boolean))
M.nothing = { wrap = same, unwrap = same, describe = function() return "" end } --: is(M.nothing, Kind(results.Nothing))

function M.login(watcher)
	--: is(watcher, Watcher)
	return { wrap = same, unwrap = same, describe = function(value) return "Login { user_name = " .. watcher.show("Login.user_name", value.user_name) .. ", password = (secret) }" end }
end
--: is_function(M.login, { Watcher }, { Kind(results.Login) })

function M.list(kind)
	--: is(kind, Kind(T))
	local function each(change, value)
		--: is(change, Function({ T }, { T }))
		--: is(value, List(T))
		local all = {} --: is(all, List(T))
		for i, one in ipairs(value) do all[i] = change(one) end
		return all
	end
	return { wrap = function(value) return each(kind.wrap, value) end, unwrap = function(value) return each(kind.unwrap, value) end, describe = function(value)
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
	end, unwrap = function(value)
		if value == nil then return nil end
		return kind.unwrap(value)
	end, describe = function(value)
		if value == nil then return "nil" end
		return kind.describe(value)
	end }
end
--: is_function(M.optional, { Kind(T) }, { Kind(Optional(T)) })

function M.with_losses(watcher, kind)
	--: is(watcher, Watcher)
	--: is(kind, Kind(T))
	return { wrap = function(value) return { value = kind.wrap(value.value), losses = value.losses } end, unwrap = function(value) return { value = kind.unwrap(value.value), losses = value.losses } end, describe = function(value)
		local all = { kind.describe(value.value) } --: is(all, List(String))
		for _, loss in ipairs(value.losses) do all[#all + 1] = "lost " .. watcher.show("Loss.what", loss.what) .. ": " .. loss.why end
		return table.concat(all, "; ")
	end }
end
--: is_function(M.with_losses, { Watcher, Kind(T) }, { Kind(results.WithLosses(T)) })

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
	return function(argument, told) return call(takes.unwrap(argument), ended(watcher.began({ on = on(), name = name, with = takes.describe(argument) }), gives, told)) end
end
--: is_function(M.called_with, { Watcher, Function({}, { String }), String, AskedWith(A, T), Kind(A), Kind(T) }, { AskedWith(A, T) })

function M.same(compare, kind) return function(other) return compare(kind.unwrap(other)) end end
--: is_function(M.same, { Function({ T }, { Boolean }), Kind(T) }, { Function({ T }, { Boolean }) })

function M.part(watcher, on, name, kind)
	--: is(watcher, Watcher)
	--: is(on, Function({}, { String }))
	--: is(name, String)
	--: is(kind, Kind(T))
	return { unwrap = same, wrap = function(part)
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

function M.log(tools, write, show)
	--: is(tools, results.Tools)
	--: is(write, Function({ String }, {}))
	--: is(show, Optional(Show))
	local count = 0
	return { show = show or M.lengths, began = function(called)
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
--: is_function(M.log, { results.Tools, Function({ String }, {}), Optional(Show) }, { Watcher })

return M
