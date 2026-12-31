-- From lua/downloads/download.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local download = require("downloads.download")
local results = require("results")
local call_observer = require("call_observer")

--: Download_read_state = { does = "download.Download.read_state", on = download.Download, result = Optional(results.Result(download.State)) }
--: Download_follow = { does = "download.Download.follow", on = download.Download, heard = Optional(call_observer.SubscriptionEvent(download.State)) }
--: Download_pause = { does = "download.Download.pause", on = download.Download, result = Optional(results.Result(results.NoValue)) }
--: Download_go_on = { does = "download.Download.go_on", on = download.Download, result = Optional(results.Result(results.NoValue)) }
--: Download_remove = { does = "download.Download.remove", on = download.Download, result = Optional(results.Result(results.NoValue)) }
--: Downloads_start = { does = "download.Downloads.start", on = download.Downloads, given = String, result = Optional(results.Result(download.Download)) }
--: Downloads_start_torrent = { does = "download.Downloads.start_torrent", on = download.Downloads, given = call_observer.ObservedContent, result = Optional(results.Result(download.Download)) }
--: Downloads_list = { does = "download.Downloads.list", on = download.Downloads, result = Optional(results.Result(List(download.Download))) }
--: Downloads_limit_speed = { does = "download.Downloads.limit_speed", on = download.Downloads, given = Optional(Number), result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(Download_read_state, Download_follow, Download_pause, Download_go_on, Download_remove, Downloads_start, Downloads_start_torrent, Downloads_list, Downloads_limit_speed)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ "Downloads.start_torrent" }, { Boolean })) }
--: Visitor = { Download = Optional(Function({ download.Download }, {})), Downloads = Optional(Function({ download.Downloads }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Download_originals = weak_map() --: is(Download_originals, Map(download.Download, download.Download))
local Downloads_originals = weak_map() --: is(Downloads_originals, Map(download.Downloads, download.Downloads))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Downloads.start_torrent")
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.LoadedFile(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(download.LoadedFile, download.LoadedFile))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LoadedFile(value)
	--: is(value, download.LoadedFile)
	--: returns(String)
	return call_observer.format_record("LoadedFile", call_observer.format_field("path", call_observer.quote_text(value.path)) .. call_observer.format_field("size_bytes", call_observer.text_from_number(value.size_bytes)) .. call_observer.format_field("done_bytes", call_observer.text_from_number(value.done_bytes)))
end

function kinds.Stage(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(download.Stage, download.Stage))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Stage(value)
	--: is(value, download.Stage)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.State(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(download.State, download.State))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.State(value)
	--: is(value, download.State)
	--: returns(String)
	return call_observer.format_record("State", call_observer.format_field("stage", texts.Stage(value.stage)) .. call_observer.format_field("why", call_observer.quote_text(value.why)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("done_bytes", call_observer.text_from_number(value.done_bytes)) .. call_observer.format_field("total_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.total_bytes)) .. call_observer.format_field("is_shared", call_observer.text_from_boolean(value.is_shared)) .. call_observer.format_field("files", call_observer.create_list_formatter(texts.LoadedFile)(value.files)))
end

function kinds.Download(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(download.Download, download.Download))
	local function unwrap(value)
		--: is(value, download.Download)
		--: returns(download.Download)
		return Download_originals[value] or value
	end
	local function wrap(value)
		--: is(value, download.Download)
		--: returns(download.Download)
		local own_read_state = value.read_state
		local own_follow = value.follow
		local own_pause = value.pause
		local own_go_on = value.go_on
		local own_remove = value.remove
		local kept = {} --: is(kept, List(download.Download))
		local function on() return kept[1] or value end
		local wrapped = {
			read_state = call_observer.wrap_async_function(own_read_state, kinds.State(watcher), watcher.began, function(result)
				local call = { does = "download.Download.read_state", on = on(), result = result } --: is(call, Download_read_state)
				return call
			end),
			follow = call_observer.observe_subscription(own_follow, kinds.State(watcher), watcher.began, function(heard)
				local call = { does = "download.Download.follow", on = on(), heard = heard } --: is(call, Download_follow)
				return call
			end),
			pause = call_observer.wrap_async_function(own_pause, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "download.Download.pause", on = on(), result = result } --: is(call, Download_pause)
				return call
			end),
			go_on = call_observer.wrap_async_function(own_go_on, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "download.Download.go_on", on = on(), result = result } --: is(call, Download_go_on)
				return call
			end),
			remove = call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "download.Download.remove", on = on(), result = result } --: is(call, Download_remove)
				return call
			end),
		} --: is(wrapped, download.Download)
		kept[1] = wrapped
		Download_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Download(_)
	--: is(_, download.Download)
	--: returns(String)
	return "Download"
end
function walks.Download(value, visitor)
	--: is(value, download.Download)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Download
	if take then take(value) end
end

function kinds.Downloads(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(download.Downloads, download.Downloads))
	local function unwrap(value)
		--: is(value, download.Downloads)
		--: returns(download.Downloads)
		return Downloads_originals[value] or value
	end
	local function wrap(value)
		--: is(value, download.Downloads)
		--: returns(download.Downloads)
		local own_start = value.start
		local own_start_torrent = value.start_torrent
		local own_list = value.list
		local own_limit_speed = value.limit_speed
		local kept = {} --: is(kept, List(download.Downloads))
		local function on() return kept[1] or value end
		local wrapped = {
			start = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_start(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Download(watcher), watcher.began, function(result)
				local call = { does = "download.Downloads.start", on = on(), given = given_noted, result = result } --: is(call, Downloads_start)
				return call
			end)(told)
		end,
			start_torrent = own_start_torrent and function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "Downloads.start_torrent")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_start_torrent(call_observer.create_content_wrapper(keeps(watcher, "Downloads.start_torrent")).unwrap(given), own_told) end, kinds.Download(watcher), watcher.began, function(result)
				local call = { does = "download.Downloads.start_torrent", on = on(), given = given_noted, result = result } --: is(call, Downloads_start_torrent)
				return call
			end)(told)
		end or nil,
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.Download(watcher)), watcher.began, function(result)
				local call = { does = "download.Downloads.list", on = on(), result = result } --: is(call, Downloads_list)
				return call
			end),
			limit_speed = own_limit_speed and function(given, told)
			local given_noted = call_observer.create_optional_wrapper(call_observer.number_wrapper).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_limit_speed(call_observer.create_optional_wrapper(call_observer.number_wrapper).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "download.Downloads.limit_speed", on = on(), given = given_noted, result = result } --: is(call, Downloads_limit_speed)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, download.Downloads)
		kept[1] = wrapped
		Downloads_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Downloads(_)
	--: is(_, download.Downloads)
	--: returns(String)
	return "Downloads"
end
function walks.Downloads(value, visitor)
	--: is(value, download.Downloads)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Downloads
	if take then take(value) end
end

function M.Download(value, watcher)
	--: is(value, download.Download)
	--: is(watcher, Watcher)
	--: returns(download.Download)
	return kinds.Download(watcher).wrap(value)
end

function M.Downloads(value, watcher)
	--: is(value, download.Downloads)
	--: is(watcher, Watcher)
	--: returns(download.Downloads)
	return kinds.Downloads(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "download.Download.read_state" then
		walks.Download(call.on, visitor)
	elseif call.does == "download.Download.follow" then
		walks.Download(call.on, visitor)
	elseif call.does == "download.Download.pause" then
		walks.Download(call.on, visitor)
	elseif call.does == "download.Download.go_on" then
		walks.Download(call.on, visitor)
	elseif call.does == "download.Download.remove" then
		walks.Download(call.on, visitor)
	elseif call.does == "download.Downloads.start" then
		walks.Downloads(call.on, visitor)
		call_observer.walk_result(walks.Download)(call.result, visitor)
	elseif call.does == "download.Downloads.start_torrent" then
		walks.Downloads(call.on, visitor)
		call_observer.walk_result(walks.Download)(call.result, visitor)
	elseif call.does == "download.Downloads.list" then
		walks.Downloads(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Download))(call.result, visitor)
	else
		walks.Downloads(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "download.Download.read_state" then
		return texts.Download(call.on) .. ": read_state()" .. call_observer.create_result_formatter(texts.State)(call.result)
	elseif call.does == "download.Download.follow" then
		return texts.Download(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.State)(call.heard)
	elseif call.does == "download.Download.pause" then
		return texts.Download(call.on) .. ": pause()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "download.Download.go_on" then
		return texts.Download(call.on) .. ": go_on()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "download.Download.remove" then
		return texts.Download(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "download.Downloads.start" then
		return texts.Downloads(call.on) .. ": start(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Download)(call.result)
	elseif call.does == "download.Downloads.start_torrent" then
		return texts.Downloads(call.on) .. ": start_torrent(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.Download)(call.result)
	elseif call.does == "download.Downloads.list" then
		return texts.Downloads(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Download))(call.result)
	else
		return texts.Downloads(call.on) .. ": limit_speed(" .. call_observer.create_optional_formatter(call_observer.text_from_number)(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
