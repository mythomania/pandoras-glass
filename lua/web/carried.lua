-- How the values of an interface get from the computer to a page and back: a value is copied, and a thing with functions becomes the address where they can be
-- called. What a `find_one` tells by its key has an address too, also without functions: it is a thing of that list, such as a row (finding.listing). lua/web/carried_from_annotations/write.lua makes a module for each interface with what is here, such as lua/folders/folder_carried.lua. docs/interfaces.md, "From elsewhere",
-- has the reasons.
--
-- Both sides use the same modules, in the page as JavaScript. A Carried(T) says how one type is written as JSON and read:
--   write(value, way): way: where this value is, as a beginning of the addresses of all things in it
--   read(json): an error if it's something else, as it comes from strangers
--   key(value): what results.Key marks: by what it's found again among others; nil if nothing does
--   bytes(value): for what is sent as it is if it's all of an answer; nil: as JSON
--   version: another one if the types are others
--
--   Side: what is different on the two sides, handed to the modules
--     add(way, type, values, calls) -> the Entry of a thing that is given out; only on the computer. type: what it is, such as "folders.folder.Folder". values: its fields as JSON, `"name":"a","size_bytes":3`
--     find(at) -> the Entry that has this address, or nil; only on the computer
--     step(way, key, number) -> the way of one in a list; only on the computer. key: nil: only its number is known
--     ask(asked, hear) -> a Running; only in the page. Asked: given: JSON, or nil; version: of the answer's type, or "" for what can't change
--     follow(at, name, hear) -> a Running; only in the page. nil: it can't follow anything yet
--   Entry: at: its address; type: as it was added; text: the whole thing as JSON; calls: what can be called there; holds: what is in the text
--   Callable: one: what else can be called there, for what tells a list: given a key it tells that one of these, so that nobody has to go through all. does: as the interface marks it. destroys: that it's marked Destructive, too. lasts: that it's Lasting. follow(way, hear): for one that is followed; call only says so then. call(given, way, hear): way: that of what it tells
--   Told, Heard: a Result whose value is JSON. "bytes": it's done, with these. holds: what is in it, by what results.Content and Password mark
--   Followed: what a Follower hears, whose value is JSON
--   M.holds() -> what was written since M.begin()
local json = require("web.json")
local results = require("results")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Does = OneOf("reads", "can repeat", "changes")
--: Holds = OneOf("nothing private", "content", "a password")
--: Written = { is = "done", value = String, holds = Holds }
--: Bytes = { is = "bytes", bytes = String, holds = Holds }
--: Told = OneOf(Written, Bytes, results.Failed, results.NotNow, results.Unclear, results.Stopped)
--: HeardOne = { is = "heard", value = String, holds = Holds }
--: Started = { is = "started", can_have_missed_some = Boolean }
--: Interrupted = { is = "interrupted", why = String }
--: Followed = OneOf(HeardOne, Started, Interrupted)
--: Callable = { does = Does, one = Optional(String), destroys = Optional(Boolean), lasts = Optional(Boolean), call = Function({ Optional(Json), String, Function({ Told }, {}) }, { results.Running }), follow = Optional(Function({ String, Function({ Followed }, {}) }, { results.Running })) }
--: Entry = { at = String, type = String, text = String, holds = Holds, calls = Map(String, Callable) }
--: Asked = { at = String, name = String, does = Does, given = Optional(String), version = String }
-- type: of a thing that was asked for by its address.
--: HeardDone = { is = "done", value = Optional(Json), type = Optional(String) }
--: Heard = OneOf(HeardDone, results.Failed, results.NotNow, results.Unclear, results.Stopped)
--: HeardValue = { is = "heard", value = Json }
--: HeardFollowed = OneOf(HeardValue, Started, Interrupted)
--: Side = { add = Function({ String, String, String, Map(String, Callable) }, { Entry }), find = Function({ String }, { Optional(Entry) }), step = Function({ String, Optional(String), Number }, { String }), ask = Function({ Asked, Function({ Heard }, {}) }, { results.Running }), follow = Optional(Function({ String, String, Function({ HeardFollowed }, {}) }, { results.Running })) }
--: function Carried(T) return { write = Function({ T, String }, { String }), read = Function({ Optional(Json) }, { T }), key = Function({ T }, { Optional(String) }), version = String, bytes = Optional(Function({ T }, { String })) } end

local function only_data() error("this holds a thing that isn't data", 0) end
-- For what is only data, such as to keep it.
M.DATA = { add = only_data, find = function() return nil end, step = function(way, name) return way .. "/" .. (name or "") end, ask = only_data, follow = nil } --: is(M.DATA, Side)

-- Writing one answer never waits for anything, so this belongs to one at a time.
local written = "nothing private" --: is(written, Holds)
function M.begin() written = "nothing private" end
function M.holds() return written end
--: is_function(M.holds, {}, { Holds })
local function write_content(text)
	--: is(text, String)
	if written ~= "a password" then written = "content" end
	return json.any_text(text)
end
local function write_password(text)
	--: is(text, String)
	written = "a password"
	return json.any_text(text)
end

local function no_key() return nil end
--: is_function(no_key, { T }, { Optional(String) })

M.text = { write = function(value) return json.any_text(value) end, read = values.text, key = no_key, version = "" } --: is(M.text, Carried(String))
M.number = { write = function(value) return json.number(value) end, read = values.number, key = no_key, version = "" } --: is(M.number, Carried(Number))
M.boolean = { write = function(value) return value and "true" or "false" end, read = values.boolean, key = no_key, version = "" } --: is(M.boolean, Carried(Boolean))
M.password = { write = write_password, read = values.text, key = no_key, version = "" } --: is(M.password, Carried(String))
M.content = { write = write_content, read = values.text, key = no_key, version = "", bytes = function(value)
	write_content("")
	return value
end } --: is(M.content, Carried(String))
M.nothing = { write = function() return "{}" end, read = function(value)
	values.fields(value)
	return {}
end, key = no_key, version = "" } --: is(M.nothing, Carried(results.Nothing))
M.login = { write = function(value) return '{"user_name":' .. json.any_text(value.user_name) .. ',"password":' .. write_password(value.password) .. "}" end, read = function(value)
	local f = values.fields(value)
	return { user_name = values.text(f.user_name), password = values.text(f.password) }
end, key = no_key, version = "" } --: is(M.login, Carried(results.Login))

-- A field of a record: nothing if it's nil.
function M.field(name, text)
	--: is(name, String)
	--: is(text, String)
	if text == "null" then return "" end
	return '"' .. name .. '":' .. text
end
function M.join(fields)
	--: is(fields, List(String))
	local all = {} --: is(all, List(String))
	for _, one in ipairs(fields) do if one ~= "" then all[#all + 1] = one end end
	return table.concat(all, ",")
end

function M.optional(kind)
	--: is(kind, Carried(T))
	return { write = function(value, way)
		if value == nil then return "null" end
		return kind.write(value, way)
	end, read = function(value)
		if values.is_nil(value) then return nil end
		return kind.read(value)
	end, key = no_key, version = kind.version }
end
--: is_function(M.optional, { Carried(T) }, { Carried(Optional(T)) })

M.loss = { write = function(value)
	local content, since = value.content, value.since_unix_seconds
	return '{"what":' .. json.any_text(value.what) .. ',"why":' .. json.any_text(value.why) .. (content and ',"content":' .. write_content(content) or "") .. (since and ',"since_unix_seconds":' .. json.number(since) or "") .. "}"
end, read = function(value)
	local f = values.fields(value)
	local content = nil --: is(content, Optional(String))
	if not values.is_nil(f.content) then content = values.text(f.content) end
	local since = nil --: is(since, Optional(Number))
	if not values.is_nil(f.since_unix_seconds) then since = values.number(f.since_unix_seconds) end
	return { what = values.text(f.what), content = content, why = values.text(f.why), since_unix_seconds = since }
end, key = no_key, version = "" } --: is(M.loss, Carried(results.Loss))

function M.list(kind, side)
	--: is(kind, Carried(T))
	--: is(side, Side)
	return { write = function(value, way)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(value) do all[i] = kind.write(one, side.step(way, kind.key(one), i)) end
		return "[" .. table.concat(all, ",") .. "]"
	end, read = function(value)
		local all = {} --: is(all, List(T))
		for _, one in ipairs(values.items(value)) do
			local item = kind.read(one)
			if item ~= nil then all[#all + 1] = item end
		end
		return all
	end, key = no_key, version = kind.version }
end
--: is_function(M.list, { Carried(T), Side }, { Carried(List(T)) })

function M.with_losses(kind, side)
	--: is(kind, Carried(T))
	--: is(side, Side)
	local losses = M.list(M.loss, side)
	return { write = function(value, way) return '{"value":' .. kind.write(value.value, way) .. ',"losses":' .. losses.write(value.losses, way) .. "}" end, read = function(value)
		local f = values.fields(value)
		return { value = kind.read(f.value), losses = losses.read(f.losses) }
	end, key = no_key, version = kind.version }
end
--: is_function(M.with_losses, { Carried(T), Side }, { Carried(results.WithLosses(T)) })

-- A reference to a thing that came from the computer. fields: those that tell it from others in a OneOf
function M.reference(at, fields)
	--: is(at, String)
	--: is(fields, List(String))
	local all = { M.field("at", json.any_text(at)) } --: is(all, List(String))
	for _, one in ipairs(fields) do all[#all + 1] = one end
	return "{" .. M.join(all) .. "}"
end

-- What a thing can, as the computer said it.
function M.names(value)
	--: is(value, Optional(Json))
	local all = {} --: is(all, Map(String, Boolean))
	for _, one in ipairs(values.items(value)) do all[values.text(one)] = true end
	return all
end

-- Whether two are known to be the same one: at the same place, and as it was. at: nil if it isn't from the computer.
function M.is_same(at, other)
	--: is(at, Optional(String))
	--: is(other, Optional(String))
	return at ~= nil and at == other
end

-- On the computer: a call that somebody far away made.
function M.give(call, kind, way, hear)
	--: is(call, Function({ results.Told(T) }, { results.Running }))
	--: is(kind, Carried(T))
	--: is(way, String)
	--: is(hear, Function({ Told }, {}))
	return call(function(result)
		if result.is ~= "done" then return hear(result) end
		local bytes = kind.bytes
		M.begin()
		if bytes then return hear({ is = "bytes", bytes = bytes(result.value), holds = M.holds() }) end
		local value = kind.write(result.value, way)
		hear({ is = "done", value = value, holds = M.holds() })
	end)
end
--: is_function(M.give, { Function({ results.Told(T) }, { results.Running }), Carried(T), String, Function({ Told }, {}) }, { results.Running })

-- What is followed can't be called.
function M.only_followed(_, _, hear)
	hear(results.failed("This is only available as live updates."))
	return { stop = function() end }
end
--: is_function(M.only_followed, { Optional(Json), String, Function({ Told }, {}) }, { results.Running })

-- On the computer: somebody far away follows.
function M.give_followed(follow, kind, way, hear)
	--: is(follow, Function({ results.Follower(T) }, { results.Running }))
	--: is(kind, Carried(T))
	--: is(way, String)
	--: is(hear, Function({ Followed }, {}))
	return follow({ started = function(gap) hear({ is = "started", can_have_missed_some = gap.can_have_missed_some }) end, interrupted = function(why) hear({ is = "interrupted", why = why }) end,
		heard = function(value)
			M.begin()
			local text = kind.write(value, way)
			hear({ is = "heard", value = text, holds = M.holds() })
		end })
end
--: is_function(M.give_followed, { Function({ results.Follower(T) }, { results.Running }), Carried(T), String, Function({ Followed }, {}) }, { results.Running })

-- In the page: follows what is there.
function M.follow(side, at, name, kind, follower)
	--: is(side, Side)
	--: is(at, String)
	--: is(name, String)
	--: is(kind, Carried(T))
	--: is(follower, results.Follower(T))
	local follow = side.follow
	if not follow then
		follower.interrupted("Live updates aren't supported here yet.")
		return { stop = function() end }
	end
	return follow(at, name, function(heard)
		if heard.is == "started" then return follower.started({ can_have_missed_some = heard.can_have_missed_some }) end
		if heard.is == "interrupted" then return follower.interrupted(heard.why) end
		local ok = attempt(function()
			follower.heard(kind.read(heard.value))
			return true
		end)
		if not ok then follower.interrupted("This page can't read the computer's response. Reload the page.") end
	end)
end
--: is_function(M.follow, { Side, String, String, Carried(T), results.Follower(T) }, { results.Running })

-- In the page: calls what is there. given: JSON, or nil.
function M.ask(side, at, name, does, given, kind, told)
	--: is(side, Side)
	--: is(at, String)
	--: is(name, String)
	--: is(does, Does)
	--: is(given, Optional(String))
	--: is(kind, Carried(T))
	--: is(told, results.Told(T))
	return side.ask({ at = at, name = name, does = does, given = given, version = kind.version }, function(heard)
		if heard.is ~= "done" then return told(heard) end
		local result = results.failed("Unexpected response from the computer.") --: is(result, results.Result(T))
		attempt(function()
			result = results.done(kind.read(heard.value))
			return true
		end)
		told(result)
	end)
end
--: is_function(M.ask, { Side, String, String, Does, Optional(String), Carried(T), results.Told(T) }, { results.Running })

-- A list in parts. The way of the next part is that of the list with "+" after it, so that what is in it has the same way whichever part it's in.
function M.part(kind, side)
	--: is(kind, Carried(T))
	--: is(side, Side)
	local list, losses = M.list(kind, side), M.list(M.loss, side)
	return { write = function(value, way)
		local more, text = value.list_more, '{"items":' .. list.write(value.items, way)
		if #value.losses > 0 then text = text .. ',"losses":' .. losses.write(value.losses, way) end
		if not more then return text .. "}" end
		local entry = side.add(way .. "+", "", "", { list_more = { does = "reads", call = function(_, _, hear) return M.give(more, M.part(kind, side), way .. "+", hear) end } })
		return text .. ',"more":' .. json.any_text(entry.at) .. "}"
	end, read = function(value)
		local f = values.fields(value)
		local items, lost, list_more = list.read(f.items), {}, nil
		--: is(lost, List(results.Loss))
		if not values.is_nil(f.losses) then lost = losses.read(f.losses) end
		--: is(list_more, Optional(Function({ results.Told(results.Part(T)) }, { results.Running })))
		if not values.is_nil(f.more) then
			local at = values.text(f.more)
			list_more = function(told) return M.ask(side, at, "list_more", "reads", nil, M.part(kind, side), told) end
		end
		return { items = items, losses = lost, list_more = list_more }
	end, key = no_key, version = kind.version }
end
--: is_function(M.part, { Carried(T), Side }, { Carried(results.Part(T)) })

return M
