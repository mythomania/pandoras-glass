-- Seeing all that is done with an interface, whoever is behind it and without either knowing. lua/watching_from_annotations/write_wrappers.lua makes a wrapper for each of them, such as
-- lua/folders/folder_observer.lua, with what is here. Nothing is made into text: whoever is told gets what really happened, with its type.
--
-- A wrapper module, here folder_observer of folders.folder, has:
--   Folder(folder, watcher) -> a Folder whose functions tell the watcher, and so do those of all that it gives out
--   Watcher: began(call) -> went_on(call). began: for each function that is called. went_on: the same call again, with its result once there is one, or with
--     what was heard. A watcher that takes the calls of several interfaces can be handed to each: OneOf(folder_observer.Call, chat_observer.Call)
--     keeps_content(where): whether the watcher gets this content. nil: none. where: such as "Message.text" for a field, or "File.read" for what a function is
--       given or tells
--   Call.does: "file.File.replace", which tells its type apart from all others
--     on: the File, as whoever called it has it: with it, everything can be done that a File can. given: what the function was given, or no such field
--     result: nil while it runs. Otherwise the Result, as it is. For a list: `part`: the first is 1, and has_more
--     heard: for those that follow: nil at the beginning, and then a SubscriptionEvent each time
--     answer: for those that return something at once instead of telling it: nil at the beginning, and then a ReturnValue. Those that return nothing tell only that they are called
--   Given functions are called from inside. Of a table in which each function takes a value and returns nothing, such as { picture = Function({ PictureNow }, {}) }, that is told, too: what is
--     heard there
--   Types with content in them, such as Message, are there once more under the same name: the same, but Content instead of the text. The functions are there, too.
--     A password isn't there at all
--   whole_Message(message) -> the chat.Message that this was, if the watcher got all of its content; else nil
--   visit(call, visitor): hands over all things that the call has in it, whether it was called on them, given them, or told them: { File = function(file) end }. If two of the
--     interfaces in it have a File, theirs are folder_File and page_File
--   to_text(call) -> a line for people. It has the beginnings of the content that was kept
--
--   Content: "left out": only how many bytes. In an interface, results.Content and results.Password say what is content
--   SubscriptionEvent.discriminator: "started", "heard", "interrupted", "stopped": what a Follower is told, and that it was stopped
--   watching.entries(tools, changed) -> what a Watcher has as `began`: changed(entry) at each beginning and each time it goes on: { number, began_at_ms, now_ms,
--     call }: with the number that this call had before
--
-- For the wrappers: a ValueWrapper says what to do with one type of value: wrap it, if it has functions; unwrap it, if it was wrapped before; and make of it what the watcher
-- gets (create_observed_value).
local memories = require("bind.memory")
local results = require("results")

local M = {}

--: Kept = { discriminator = "kept", text = String }
--: LeftOut = { discriminator = "left out", size_bytes = Number }
--: Content = OneOf(Kept, LeftOut)
--: RedactedCredentials = { user_name = String }
--: function ObservedListPage(T) return { items = List(T), losses = List(SeenLoss), has_more = Boolean } end
--: HeardStarted = { discriminator = "started", can_have_missed_events = Boolean }
--: extends(HeardStarted, results.Gap)
--: function HeardOne(T) return { discriminator = "heard", value = T } end
--: HeardInterrupted = { discriminator = "interrupted", why = String }
--: HeardStopped = { discriminator = "stopped" }
--: function SubscriptionEvent(T) return OneOf(HeardStarted, HeardOne(T), HeardInterrupted, HeardStopped) end
-- value: nil if that is what it returned
--: function ReturnValue(T) return { value = T } end
--: function Entry(C) return { number = Number, began_at_ms = Number, now_ms = Number, call = C } end
--: function CallStartedCallback(C) return Function({ C }, { Function({ C }, {}) }) end
--: function ValueWrapper(T, N) return { wrap = Function({ T }, { T }), unwrap = Function({ T }, { T }), create_observed_value = Function({ T }, { N }) } end

local BEGINNING = 60

local function same(value)
	--: is(value, T)
	--: returns(T)
	return value
end
M.text = { wrap = same, unwrap = same, create_observed_value = same } --: is(M.text, ValueWrapper(String, String))
M.number = { wrap = same, unwrap = same, create_observed_value = same } --: is(M.number, ValueWrapper(Number, Number))
M.boolean = { wrap = same, unwrap = same, create_observed_value = same } --: is(M.boolean, ValueWrapper(Boolean, Boolean))
M.no_value = { wrap = same, unwrap = same, create_observed_value = same } --: is(M.no_value, ValueWrapper(results.NoValue, results.NoValue))
function M.plain()
	--: returns(ValueWrapper(T, T))
	return { wrap = same, unwrap = same, create_observed_value = same }
end
M.login = { wrap = same, unwrap = same, create_observed_value = function(login) return { user_name = login.user_name } end } --: is(M.login, ValueWrapper(results.Login, RedactedCredentials))

function M.content(is_kept)
	--: is(is_kept, Boolean)
	--: returns(ValueWrapper(String, Content))
	return { wrap = same, unwrap = same, create_observed_value = function(text)
		if is_kept then return { discriminator = "kept", text = text } end
		return { discriminator = "left out", size_bytes = #text }
	end }
end
-- Content that isn't text, such as pixels: its bytes, as they are in memory.
function M.content_in_memory(is_kept, bytes_of)
	--: is(is_kept, Boolean)
	--: is(bytes_of, Function({ T }, { memories.Bytes }))
	--: returns(ValueWrapper(T, Content))
	return { wrap = same, unwrap = same, create_observed_value = function(value)
		local bytes = bytes_of(value)
		local size = bytes:size()
		if is_kept then return { discriminator = "kept", text = bytes:text(0, size) } end
		return { discriminator = "left out", size_bytes = size }
	end }
end

local function each(change, value)
	--: is(change, Function({ A }, { B }))
	--: is(value, List(A))
	--: returns(List(B))
	local all = {} --: is(all, List(B))
	for i, one in ipairs(value) do all[i] = change(one) end
	return all
end
function M.list(kind)
	--: is(kind, ValueWrapper(T, N))
	--: returns(ValueWrapper(List(T), List(N)))
	return { wrap = function(value) return each(kind.wrap, value) end, unwrap = function(value) return each(kind.unwrap, value) end, create_observed_value = function(value) return each(kind.create_observed_value, value) end }
end

function M.map(kind)
	--: is(kind, ValueWrapper(T, N))
	--: returns(ValueWrapper(Map(String, T), Map(String, N)))
	local function each_in(change, value)
		--: is(change, Function({ A }, { B }))
		--: is(value, Map(String, A))
		--: returns(Map(String, B))
		local all = {} --: is(all, Map(String, B))
		for name, one in pairs(value) do all[name] = change(one) end
		return all
	end
	return { wrap = function(value) return each_in(kind.wrap, value) end, unwrap = function(value) return each_in(kind.unwrap, value) end, create_observed_value = function(value) return each_in(kind.create_observed_value, value) end }
end

function M.optional(kind)
	--: is(kind, ValueWrapper(T, N))
	--: returns(ValueWrapper(Optional(T), Optional(N)))
	return { wrap = function(value)
		if value == nil then return nil end
		return kind.wrap(value)
	end, unwrap = function(value)
		if value == nil then return nil end
		return kind.unwrap(value)
	end, create_observed_value = function(value)
		if value == nil then return nil end
		return kind.create_observed_value(value)
	end }
end

--: SeenLoss = { what = String, content = Optional(Content), why = String }
--: function ObservedWithDataLosses(T) return { value = T, losses = List(SeenLoss) } end
-- What was lost in somebody's words is content, which nobody can ask for, as losses have no place of their own in an interface.
local function seen_losses(losses)
	--: is(losses, List(results.DataLoss))
	--: returns(List(SeenLoss))
	local all = {} --: is(all, List(SeenLoss))
	for i, loss in ipairs(losses) do
		local content = loss.content
		local seen = nil --: is(seen, Optional(Content))
		if content then seen = { discriminator = "left out", size_bytes = #content } end
		all[i] = { what = loss.lost_item_description, content = seen, why = loss.reason }
	end
	return all
end
M.loss = { wrap = same, unwrap = same, create_observed_value = function(loss) return { lost_item_description = loss.lost_item_description, content = nil, reason = loss.reason, since_unix_seconds = loss.since_unix_seconds } end } --: is(M.loss, ValueWrapper(results.DataLoss, results.DataLoss))
function M.with_losses(kind)
	--: is(kind, ValueWrapper(T, N))
	--: returns(ValueWrapper(results.WithDataLosses(T), ObservedWithDataLosses(N)))
	return { wrap = function(value) return { value = kind.wrap(value.value), losses = value.losses } end, unwrap = function(value) return { value = kind.unwrap(value.value), losses = value.losses } end,
		create_observed_value = function(value) return { value = kind.create_observed_value(value.value), losses = seen_losses(value.losses) } end }
end

function M.wrap_async_function(call, kind, began, make)
	--: is(call, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: is(kind, ValueWrapper(T, N))
	--: is(began, CallStartedCallback(C))
	--: is(make, Function({ Optional(results.Result(N)) }, { C }))
	--: returns(Function({ results.ResultCallback(T) }, { results.Operation }))
	return function(told)
		local went_on = began(make(nil))
		return call(function(result)
			-- Whoever watches first, as what is told can begin the next.
			if result.discriminator == "done" then
				local wrapped = kind.wrap(result.value)
				went_on(make(results.success(kind.create_observed_value(wrapped))))
				return told(results.success(wrapped))
			end
			went_on(make(result))
			told(result)
		end)
	end
end

-- make(part, result). part: which one of the list
function M.wrap_list_function(call, kind, began, make, part)
	--: is(call, Function({ results.ResultCallback(results.ListPage(T)) }, { results.Operation }))
	--: is(kind, ValueWrapper(T, N))
	--: is(began, CallStartedCallback(C))
	--: is(make, Function({ Number, Optional(results.Result(ObservedListPage(N))) }, { C }))
	--: is(part, Number)
	--: returns(Function({ results.ResultCallback(results.ListPage(T)) }, { results.Operation }))
	local list = M.list(kind)
	local parts = { unwrap = same, wrap = function(some)
		local more = some.list_more
		return { items = list.wrap(some.items), losses = some.losses, list_more = more and M.wrap_list_function(more, kind, began, make, part + 1) or nil }
	end, create_observed_value = function(some) return { items = list.create_observed_value(some.items), losses = seen_losses(some.losses), has_more = some.list_more ~= nil } end } --: is(parts, ValueWrapper(results.ListPage(T), ObservedListPage(N)))
	return M.wrap_async_function(call, parts, began, function(result) return make(part, result) end)
end

-- is_watched: whether the watcher is told of a value.
function M.followed_in_part(follow, kind, began, make, is_watched)
	--: is(follow, Function({ results.Follower(T) }, { results.Operation }))
	--: is(kind, ValueWrapper(T, N))
	--: is(began, CallStartedCallback(C))
	--: is(make, Function({ Optional(SubscriptionEvent(N)) }, { C }))
	--: is(is_watched, Function({ T }, { Boolean }))
	--: returns(Function({ results.Follower(T) }, { results.Operation }))
	return function(follower)
		local went_on, is_over = began(make(nil)), false
		local running = follow({ started = function(gap)
			went_on(make({ discriminator = "started", can_have_missed_events = gap.can_have_missed_events }))
			follower.started(gap)
		end, on_event = function(value)
			local wrapped = kind.wrap(value)
			if is_watched(value) then went_on(make({ discriminator = "heard", value = kind.create_observed_value(wrapped) })) end
			follower.on_event(wrapped)
		end, interrupted = function(why)
			went_on(make({ discriminator = "interrupted", why = why }))
			follower.interrupted(why)
		end })
		return { cancel = function()
			if not is_over then
				is_over = true
				went_on(make({ discriminator = "stopped" }))
			end
			running.cancel()
		end }
	end
end
function M.observe_subscription(follow, kind, began, make)
	--: is(follow, Function({ results.Follower(T) }, { results.Operation })); is(kind, ValueWrapper(T, N)); is(began, CallStartedCallback(C))
	--: is(make, Function({ Optional(SubscriptionEvent(N)) }, { C }))
	--: returns(Function({ results.Follower(T) }, { results.Operation }))
	return M.followed_in_part(follow, kind, began, make, function() return true end)
end

-- Of a function that returns what it has at once.
function M.wrap_sync_function(ask, kind, began, make)
	--: is(ask, Function({}, { T }))
	--: is(kind, ValueWrapper(T, N))
	--: is(began, CallStartedCallback(C))
	--: is(make, Function({ Optional(ReturnValue(N)) }, { C }))
	--: returns(Function({}, { T }))
	return function()
		local went_on = began(make(nil))
		local value = kind.wrap(ask())
		went_on(make({ value = kind.create_observed_value(value) }))
		return value
	end
end

-- Of a function that only compares, which nobody is told of.
function M.compared(compare, kind)
	--: is(compare, Function({ T }, { Boolean })); is(kind, ValueWrapper(T, N))
	--: returns(Function({ T }, { Boolean }))
	return function(other) return compare(kind.unwrap(other)) end
end

function M.entries(tools, changed)
	--: is(tools, results.EventLoop)
	--: is(changed, Function({ Entry(C) }, {}))
	--: returns(CallStartedCallback(C))
	local count = 0
	return function(call)
		count = count + 1
		local number, began_at_ms = count, tools.now_ms()
		changed({ number = number, began_at_ms = began_at_ms, now_ms = began_at_ms, call = call })
		return function(now) changed({ number = number, began_at_ms = began_at_ms, now_ms = tools.now_ms(), call = now }) end
	end
end

-- What visit is made of: hand over all things in a value.
function M.walk_list(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ List(N), V }, {}))
	return function(value, visitor) for _, one in ipairs(value) do walk(one, visitor) end end
end
function M.walk_map(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Map(String, N), V }, {}))
	return function(value, visitor) for _, one in pairs(value) do walk(one, visitor) end end
end
function M.walk_answer(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Optional(ReturnValue(N)), V }, {}))
	return function(value, visitor) if value ~= nil then walk(value.value, visitor) end end
end
function M.walk_optional(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Optional(N), V }, {}))
	return function(value, visitor) if value ~= nil then walk(value, visitor) end end
end
function M.walk_losses(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ ObservedWithDataLosses(N), V }, {}))
	return function(value, visitor) walk(value.value, visitor) end
end
function M.walk_some(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ ObservedListPage(N), V }, {}))
	return function(value, visitor) for _, one in ipairs(value.items) do walk(one, visitor) end end
end
function M.walk_result(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Optional(results.Result(N)), V }, {}))
	return function(value, visitor)
	if value == nil or value.discriminator ~= "done" then return end
	walk(value.value, visitor)
end end
function M.walk_heard(walk)
	--: is(walk, Function({ N, V }, {}))
	--: returns(Function({ Optional(SubscriptionEvent(N)), V }, {}))
	return function(value, visitor)
	if value == nil or value.discriminator ~= "heard" then return end
	walk(value.value, visitor)
end end

-- What to_text is made of.
function M.quoted(text)
	--: is(text, String)
	--: returns(String)
	return (("%q"):format(text):gsub("\\\n", "\\n"))
end
function M.number_text(value)
	--: is(value, Number)
	--: returns(String)
	return tostring(value)
end
function M.boolean_text(value)
	--: is(value, Boolean)
	--: returns(String)
	return tostring(value)
end
function M.nothing_text()
	--: returns(String)
	return ""
end
function M.loss_text(value)
	--: is(value, results.DataLoss)
	--: returns(String)
	return M.quoted(value.lost_item_description .. ": " .. value.reason)
end
function M.login_text(value)
	--: is(value, RedactedCredentials)
	--: returns(String)
	return "Login { user_name = " .. M.quoted(value.user_name) .. " }"
end
function M.content_text(value)
	--: is(value, Content)
	--: returns(String)
	if value.discriminator == "left out" then return ("(%d bytes)"):format(value.size_bytes) end
	local text = value.text
	return M.quoted(text:sub(1, BEGINNING)) .. (#text > BEGINNING and ("... (%d bytes)"):format(#text) or "")
end
function M.list_text(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ List(N) }, { String }))
	return function(value)
	local all = {} --: is(all, List(String))
	for i, one in ipairs(value) do all[i] = to_text(one) end
	return "{ " .. table.concat(all, ", ") .. " }"
end end
function M.map_text(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Map(String, N) }, { String }))
	return function(value)
	local names, all = {}, {}
	--: is(names, List(String)); is(all, List(String))
	for name in pairs(value) do names[#names + 1] = name end
	table.sort(names)
	for i, name in ipairs(names) do
		local one = value[name]
		if one ~= nil then all[i] = name .. " = " .. to_text(one) end
	end
	return "{ " .. table.concat(all, ", ") .. " }"
end end
-- What isn't there, and an empty list, aren't told. text: of the value, where only nil gives "nil" and only an empty list "{  }"
function M.field(name, text)
	--: is(name, String)
	--: is(text, String)
	--: returns(String)
	if text == "nil" or text == "{  }" then return "" end
	return ", " .. name .. " = " .. text
end
function M.fields(name, text)
	--: is(name, String)
	--: is(text, String)
	--: returns(String)
	if text == "" then return name end
	return name .. " { " .. text:sub(3) .. " }"
end
function M.optional_text(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Optional(N) }, { String }))
	return function(value)
	if value == nil then return "nil" end
	return to_text(value)
end end
local function with_lost(text, losses)
	--: is(text, String)
	--: is(losses, List(SeenLoss))
	--: returns(String)
	local all = { text } --: is(all, List(String))
	for _, loss in ipairs(losses) do
		local content = loss.content
		all[#all + 1] = "lost " .. loss.what .. (content and " (" .. M.content_text(content) .. ")" or "") .. ": " .. loss.why
	end
	return table.concat(all, "; ")
end
function M.losses_text(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ ObservedWithDataLosses(N) }, { String }))
	return function(value) return with_lost(to_text(value.value), value.losses) end
end
function M.some_text(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ ObservedListPage(N) }, { String }))
	return function(value) return with_lost(M.list_text(to_text)(value.items) .. (value.has_more and " and more" or ""), value.losses) end
end
function M.answer_text(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Optional(ReturnValue(N)) }, { String }))
	return function(value)
	if value == nil then return "" end
	return " -> " .. to_text(value.value)
end end
function M.result_text(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Optional(results.Result(N)) }, { String }))
	return function(value)
	if value == nil then return "" end
	if value.discriminator ~= "done" then return " -> " .. value.discriminator .. ": " .. results.error_message_from_result(value) end
	local text = to_text(value.value)
	return " -> done" .. (text ~= "" and ": " .. text or "")
end end
function M.heard_text(to_text)
	--: is(to_text, Function({ N }, { String }))
	--: returns(Function({ Optional(SubscriptionEvent(N)) }, { String }))
	return function(value)
	if value == nil then return "" end
	if value.discriminator == "started" then return " -> started" .. (value.can_have_missed_events and ", and can have missed some" or "") end
	if value.discriminator == "heard" then return " -> heard " .. to_text(value.value) end
	if value.discriminator == "interrupted" then return " -> interrupted: " .. value.why end
	return " -> stopped"
end end

return M
