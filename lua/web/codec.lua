-- How the values of an interface get from the computer to a page and back: a value is copied, and a thing with functions becomes the address where they can be
-- called. What a `find_one` tells by its key has an address too, also without functions: it is a thing of that list, such as a row (search.item_list). lua/web/carried_from_annotations/write_codecs.lua makes a module for each interface with what is here, such as lua/folders/folder_codec.lua. docs/interfaces.md, "From elsewhere",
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
local values = require("web.argument_validation")

local M = {}

--: local Json = json.Json
--: Does = OneOf("reads", "can repeat", "changes")
--: Sensitivity = OneOf("nothing private", "content", "a password")
--: Written = { discriminator = "done", value = String, sensitivity = Sensitivity }
--: Bytes = { discriminator = "bytes", bytes = String, sensitivity = Sensitivity }
--: Told = OneOf(Written, Bytes, results.Failed, results.Unavailable, results.UnknownOutcome, results.Canceled)
--: HeardOne = { discriminator = "heard", value = String, sensitivity = Sensitivity }
--: Started = { discriminator = "started", can_have_missed_events = Boolean }
--: Interrupted = { discriminator = "interrupted", error_message = String }
--: EncodedSubscriptionEvent = OneOf(HeardOne, Started, Interrupted)
--: RemoteMethod = { side_effects = Does, item_method_name = Optional(String), destroys = Optional(Boolean), is_immutable = Optional(Boolean), call = Function({ Optional(Json), String, Function({ Told }, {}) }, { results.Operation }), follow = Optional(Function({ String, Function({ EncodedSubscriptionEvent }, {}) }, { results.Operation })) }
--: Entry = { address = String, type_name = String, text = String, sensitivity = Sensitivity, calls = Map(String, RemoteMethod) }
--: CallRequest = { address = String, name = String, side_effects = Does, argument_json = Optional(String), version = String }
-- type: of a thing that was asked for by its address.
--: HeardDone = { discriminator = "done", value = Optional(Json), type_name = Optional(String) }
--: DecodedResult = OneOf(HeardDone, results.Failed, results.Unavailable, results.UnknownOutcome, results.Canceled)
--: HeardValue = { discriminator = "heard", value = Json }
--: DecodedSubscriptionEvent = OneOf(HeardValue, Started, Interrupted)
--: Endpoint = { register_object = Function({ String, String, String, Map(String, RemoteMethod) }, { Entry }), find_object = Function({ String }, { Optional(Entry) }), create_item_path = Function({ String, Optional(String), Number }, { String }), ask = Function({ CallRequest, Function({ DecodedResult }, {}) }, { results.Operation }), follow = Optional(Function({ String, String, Function({ DecodedSubscriptionEvent }, {}) }, { results.Operation })) }
--: function JsonCodec(T) return { write = Function({ T, String }, { String }), read = Function({ Optional(Json) }, { T }), key = Function({ T }, { Optional(String) }), version = String, bytes = Optional(Function({ T }, { String })) } end

local function only_data() error("this holds a thing that isn't data", 0) end
-- For what is only data, such as to keep it.
M.DATA = { register_object = only_data, find_object = function() return nil end, create_item_path = function(way, name) return way .. "/" .. (name or "") end, ask = only_data, follow = nil } --: is(M.DATA, Endpoint)

-- Writing one answer never waits for anything, so this belongs to one at a time.
local written = "nothing private" --: is(written, Sensitivity)
function M.reset_sensitivity() written = "nothing private" end
function M.get_sensitivity()
	--: returns(Sensitivity)
	return written
end
local function write_content(text)
	--: is(text, String)
	--: returns(String)
	if written ~= "a password" then written = "content" end
	return json.any_text(text)
end
local function write_password(text)
	--: is(text, String)
	--: returns(String)
	written = "a password"
	return json.any_text(text)
end

local function no_key()
	--: returns(Optional(String))
	return nil
end

M.text = { write = function(value) return json.any_text(value) end, read = values.text, key = no_key, version = "" } --: is(M.text, JsonCodec(String))
M.number = { write = function(value) return json.number(value) end, read = values.number, key = no_key, version = "" } --: is(M.number, JsonCodec(Number))
M.boolean = { write = function(value) return value and "true" or "false" end, read = values.boolean, key = no_key, version = "" } --: is(M.boolean, JsonCodec(Boolean))
M.password = { write = write_password, read = values.text, key = no_key, version = "" } --: is(M.password, JsonCodec(String))
M.content = { write = write_content, read = values.text, key = no_key, version = "", bytes = function(value)
	write_content("")
	return value
end } --: is(M.content, JsonCodec(String))
M.no_value = { write = function() return "{}" end, read = function(value)
	values.fields(value)
	return {}
end, key = no_key, version = "" } --: is(M.no_value, JsonCodec(results.NoValue))
M.login = { write = function(value) return '{"user_name":' .. json.any_text(value.user_name) .. ',"password":' .. write_password(value.password) .. "}" end, read = function(value)
	local f = values.fields(value)
	return { user_name = values.text(f.user_name), password = values.text(f.password) }
end, key = no_key, version = "" } --: is(M.login, JsonCodec(results.Login))

-- A field of a record: nothing if it's nil.
function M.field(name, text)
	--: is(name, String)
	--: is(text, String)
	--: returns(String)
	if text == "null" then return "" end
	return '"' .. name .. '":' .. text
end
function M.join(fields)
	--: is(fields, List(String))
	--: returns(String)
	local all = {} --: is(all, List(String))
	for _, one in ipairs(fields) do if one ~= "" then all[#all + 1] = one end end
	return table.concat(all, ",")
end

function M.optional(kind)
	--: is(kind, JsonCodec(T))
	--: returns(JsonCodec(Optional(T)))
	return { write = function(value, way)
		if value == nil then return "null" end
		return kind.write(value, way)
	end, read = function(value)
		if values.is_nil(value) then return nil end
		return kind.read(value)
	end, key = no_key, version = kind.version }
end

M.loss = { write = function(value)
	local content, since = value.content, value.since_unix_seconds
	return '{"what":' .. json.any_text(value.lost_item_description) .. ',"why":' .. json.any_text(value.reason) .. (content and ',"content":' .. write_content(content) or "") .. (since and ',"since_unix_seconds":' .. json.number(since) or "") .. "}"
end, read = function(value)
	local f = values.fields(value)
	local content = nil --: is(content, Optional(String))
	if not values.is_nil(f.content) then content = values.text(f.content) end
	local since = nil --: is(since, Optional(Number))
	if not values.is_nil(f.since_unix_seconds) then since = values.number(f.since_unix_seconds) end
	return { lost_item_description = values.text(f.what), content = content, reason = values.text(f.why), since_unix_seconds = since }
end, key = no_key, version = "" } --: is(M.loss, JsonCodec(results.DataLoss))

function M.list(kind, side)
	--: is(kind, JsonCodec(T))
	--: is(side, Endpoint)
	--: returns(JsonCodec(List(T)))
	return { write = function(value, way)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(value) do all[i] = kind.write(one, side.create_item_path(way, kind.key(one), i)) end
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

function M.with_losses(kind, side)
	--: is(kind, JsonCodec(T))
	--: is(side, Endpoint)
	--: returns(JsonCodec(results.WithDataLosses(T)))
	local losses = M.list(M.loss, side)
	return { write = function(value, way) return '{"value":' .. kind.write(value.value, way) .. ',"losses":' .. losses.write(value.losses, way) .. "}" end, read = function(value)
		local f = values.fields(value)
		return { value = kind.read(f.value), losses = losses.read(f.losses) }
	end, key = no_key, version = kind.version }
end

-- A reference to a thing that came from the computer. fields: those that tell it from others in a OneOf
function M.reference(at, fields)
	--: is(at, String)
	--: is(fields, List(String))
	--: returns(String)
	local all = { M.field("at", json.any_text(at)) } --: is(all, List(String))
	for _, one in ipairs(fields) do all[#all + 1] = one end
	return "{" .. M.join(all) .. "}"
end

-- What a thing can, as the computer said it.
function M.names(value)
	--: is(value, Optional(Json))
	--: returns(Map(String, Boolean))
	local all = {} --: is(all, Map(String, Boolean))
	for _, one in ipairs(values.items(value)) do all[values.text(one)] = true end
	return all
end

-- Whether two are known to be the same one: at the same place, and as it was. at: nil if it isn't from the computer.
function M.is_same(at, other)
	--: is(at, Optional(String))
	--: is(other, Optional(String))
	--: returns(Boolean)
	return at ~= nil and at == other
end

-- On the computer: a call that somebody far away made.
function M.give(call, kind, way, hear)
	--: is(call, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: is(kind, JsonCodec(T))
	--: is(way, String)
	--: is(hear, Function({ Told }, {}))
	--: returns(results.Operation)
	return call(function(result)
		if result.discriminator ~= "done" then return hear(result) end
		local bytes = kind.bytes
		M.reset_sensitivity()
		if bytes then return hear({ discriminator = "bytes", bytes = bytes(result.value), sensitivity = M.get_sensitivity() }) end
		local value = kind.write(result.value, way)
		hear({ discriminator = "done", value = value, sensitivity = M.get_sensitivity() })
	end)
end

-- What is followed can't be called.
function M.only_followed(_, _, hear)
	--: is(_, Optional(Json)); is(_, String); is(hear, Function({ Told }, {}))
	--: returns(results.Operation)
	hear(results.failed("This is only available as live updates."))
	return { cancel = function() end }
end

-- On the computer: somebody far away follows.
function M.give_followed(follow, kind, way, hear)
	--: is(follow, Function({ results.Follower(T) }, { results.Operation }))
	--: is(kind, JsonCodec(T))
	--: is(way, String)
	--: is(hear, Function({ EncodedSubscriptionEvent }, {}))
	--: returns(results.Operation)
	return follow({ started = function(gap) hear({ discriminator = "started", can_have_missed_events = gap.can_have_missed_events }) end, interrupted = function(why) hear({ discriminator = "interrupted", error_message = why }) end,
		on_event = function(value)
			M.reset_sensitivity()
			local text = kind.write(value, way)
			hear({ discriminator = "heard", value = text, sensitivity = M.get_sensitivity() })
		end })
end

-- In the page: follows what is there.
function M.follow(side, at, name, kind, follower)
	--: is(side, Endpoint)
	--: is(at, String)
	--: is(name, String)
	--: is(kind, JsonCodec(T))
	--: is(follower, results.Follower(T))
	--: returns(results.Operation)
	local follow = side.follow
	if not follow then
		follower.interrupted("Live updates aren't supported here yet.")
		return { cancel = function() end }
	end
	return follow(at, name, function(heard)
		if heard.discriminator == "started" then return follower.started({ can_have_missed_events = heard.can_have_missed_events }) end
		if heard.discriminator == "interrupted" then return follower.interrupted(heard.error_message) end
		local worked, ok = pcall(function()
			follower.on_event(kind.read(heard.value))
			return true
		end)
		if not worked then ok = nil end
		if not ok then follower.interrupted("This page can't read the computer's response. Reload the page.") end
	end)
end

-- In the page: calls what is there. given: JSON, or nil.
function M.ask(side, at, name, does, given, kind, told)
	--: is(side, Endpoint)
	--: is(at, String)
	--: is(name, String)
	--: is(does, Does)
	--: is(given, Optional(String))
	--: is(kind, JsonCodec(T))
	--: is(told, results.ResultCallback(T))
	--: returns(results.Operation)
	return side.ask({ address = at, name = name, side_effects = does, argument_json = given, version = kind.version }, function(heard)
		if heard.discriminator ~= "done" then return told(heard) end
		local result = results.failed("Unexpected response from the computer.") --: is(result, results.Result(T))
		pcall(function()
			result = results.success(kind.read(heard.value))
		end)
		told(result)
	end)
end

-- A list in parts. The way of the next part is that of the list with "+" after it, so that what is in it has the same way whichever part it's in.
function M.list_page(kind, side)
	--: is(kind, JsonCodec(T))
	--: is(side, Endpoint)
	--: returns(JsonCodec(results.ListPage(T)))
	local list, losses = M.list(kind, side), M.list(M.loss, side)
	return { write = function(value, way)
		local more, text = value.list_more, '{"items":' .. list.write(value.items, way)
		if #value.losses > 0 then text = text .. ',"losses":' .. losses.write(value.losses, way) end
		if not more then return text .. "}" end
		local entry = side.register_object(way .. "+", "", "", { list_more = { side_effects = "reads", call = function(_, _, hear) return M.give(more, M.list_page(kind, side), way .. "+", hear) end } })
		return text .. ',"more":' .. json.any_text(entry.address) .. "}"
	end, read = function(value)
		local f = values.fields(value)
		local items, lost, list_more = list.read(f.items), {}, nil
		--: is(lost, List(results.DataLoss))
		if not values.is_nil(f.losses) then lost = losses.read(f.losses) end
		--: is(list_more, Optional(Function({ results.ResultCallback(results.ListPage(T)) }, { results.Operation })))
		if not values.is_nil(f.more) then
			local at = values.text(f.more)
			list_more = function(told) return M.ask(side, at, "list_more", "reads", nil, M.list_page(kind, side), told) end
		end
		return { items = items, losses = lost, list_more = list_more }
	end, key = no_key, version = kind.version }
end

return M
