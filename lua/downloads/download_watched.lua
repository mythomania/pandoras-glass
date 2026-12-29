-- From lua/downloads/download.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local download = require("downloads.download")
local results = require("results")
local watching = require("watching")

--: Download_read_state = { does = "download.Download.read_state", on = download.Download, result = Optional(results.Result(download.State)) }
--: Download_follow = { does = "download.Download.follow", on = download.Download, heard = Optional(watching.Heard(download.State)) }
--: Download_pause = { does = "download.Download.pause", on = download.Download, result = Optional(results.Result(results.Nothing)) }
--: Download_go_on = { does = "download.Download.go_on", on = download.Download, result = Optional(results.Result(results.Nothing)) }
--: Download_remove = { does = "download.Download.remove", on = download.Download, result = Optional(results.Result(results.Nothing)) }
--: Downloads_start = { does = "download.Downloads.start", on = download.Downloads, given = String, result = Optional(results.Result(download.Download)) }
--: Downloads_start_torrent = { does = "download.Downloads.start_torrent", on = download.Downloads, given = watching.Content, result = Optional(results.Result(download.Download)) }
--: Downloads_list = { does = "download.Downloads.list", on = download.Downloads, result = Optional(results.Result(List(download.Download))) }
--: Downloads_limit_speed = { does = "download.Downloads.limit_speed", on = download.Downloads, given = Optional(Number), result = Optional(results.Result(results.Nothing)) }
--: Call = OneOf(Download_read_state, Download_follow, Download_pause, Download_go_on, Download_remove, Downloads_start, Downloads_start_torrent, Downloads_list, Downloads_limit_speed)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ "Downloads.start_torrent" }, { Boolean })) }
--: Visitor = { Download = Optional(Function({ download.Download }, {})), Downloads = Optional(Function({ download.Downloads }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Download_originals = weak_map() --: is(Download_originals, Map(download.Download, download.Download))
local Downloads_originals = weak_map() --: is(Downloads_originals, Map(download.Downloads, download.Downloads))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, "Downloads.start_torrent")
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.LoadedFile(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.LoadedFile, { Watcher }, { watching.Kind(download.LoadedFile, download.LoadedFile) })
function texts.LoadedFile(value)
	--: is(value, download.LoadedFile)
	return watching.fields("LoadedFile", watching.field("path", watching.quoted(value.path)) .. watching.field("size_bytes", watching.number_text(value.size_bytes)) .. watching.field("done_bytes", watching.number_text(value.done_bytes)))
end

function kinds.Stage(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Stage, { Watcher }, { watching.Kind(download.Stage, download.Stage) })
function texts.Stage(value)
	--: is(value, download.Stage)
	return watching.quoted(value)
end

function kinds.State(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.State, { Watcher }, { watching.Kind(download.State, download.State) })
function texts.State(value)
	--: is(value, download.State)
	return watching.fields("State", watching.field("is", texts.Stage(value.is)) .. watching.field("why", watching.quoted(value.why)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("done_bytes", watching.number_text(value.done_bytes)) .. watching.field("total_bytes", watching.optional_text(watching.number_text)(value.total_bytes)) .. watching.field("is_shared", watching.boolean_text(value.is_shared)) .. watching.field("files", watching.list_text(texts.LoadedFile)(value.files)))
end

function kinds.Download(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, download.Download)
		return Download_originals[value] or value
	end
	--: is_function(unwrap, { download.Download }, { download.Download })
	local function wrap(value)
		--: is(value, download.Download)
		local own_read_state = value.read_state
		local own_follow = value.follow
		local own_pause = value.pause
		local own_go_on = value.go_on
		local own_remove = value.remove
		local kept = {} --: is(kept, List(download.Download))
		local function on() return kept[1] or value end
		local wrapped = {
			read_state = watching.called(own_read_state, kinds.State(watcher), watcher.began, function(result)
				local call = { does = "download.Download.read_state", on = on(), result = result } --: is(call, Download_read_state)
				return call
			end),
			follow = watching.followed(own_follow, kinds.State(watcher), watcher.began, function(heard)
				local call = { does = "download.Download.follow", on = on(), heard = heard } --: is(call, Download_follow)
				return call
			end),
			pause = watching.called(own_pause, watching.nothing, watcher.began, function(result)
				local call = { does = "download.Download.pause", on = on(), result = result } --: is(call, Download_pause)
				return call
			end),
			go_on = watching.called(own_go_on, watching.nothing, watcher.began, function(result)
				local call = { does = "download.Download.go_on", on = on(), result = result } --: is(call, Download_go_on)
				return call
			end),
			remove = watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "download.Download.remove", on = on(), result = result } --: is(call, Download_remove)
				return call
			end),
		} --: is(wrapped, download.Download)
		kept[1] = wrapped
		Download_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { download.Download }, { download.Download })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Download, { Watcher }, { watching.Kind(download.Download, download.Download) })
function texts.Download(_)
	--: is(_, download.Download)
	return "Download"
end
function walks.Download(value, visitor)
	--: is(value, download.Download)
	--: is(visitor, Visitor)
	local take = visitor.Download
	if take then take(value) end
end

function kinds.Downloads(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, download.Downloads)
		return Downloads_originals[value] or value
	end
	--: is_function(unwrap, { download.Downloads }, { download.Downloads })
	local function wrap(value)
		--: is(value, download.Downloads)
		local own_start = value.start
		local own_start_torrent = value.start_torrent
		local own_list = value.list
		local own_limit_speed = value.limit_speed
		local kept = {} --: is(kept, List(download.Downloads))
		local function on() return kept[1] or value end
		local wrapped = {
			start = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_start(watching.text.unwrap(given), own_told) end, kinds.Download(watcher), watcher.began, function(result)
				local call = { does = "download.Downloads.start", on = on(), given = given_noted, result = result } --: is(call, Downloads_start)
				return call
			end)(told)
		end,
			start_torrent = own_start_torrent and function(given, told)
			local given_noted = watching.content(keeps(watcher, "Downloads.start_torrent")).note(given)
			return watching.called(function(own_told) return own_start_torrent(watching.content(keeps(watcher, "Downloads.start_torrent")).unwrap(given), own_told) end, kinds.Download(watcher), watcher.began, function(result)
				local call = { does = "download.Downloads.start_torrent", on = on(), given = given_noted, result = result } --: is(call, Downloads_start_torrent)
				return call
			end)(told)
		end or nil,
			list = watching.called(own_list, watching.list(kinds.Download(watcher)), watcher.began, function(result)
				local call = { does = "download.Downloads.list", on = on(), result = result } --: is(call, Downloads_list)
				return call
			end),
			limit_speed = own_limit_speed and function(given, told)
			local given_noted = watching.optional(watching.number).note(given)
			return watching.called(function(own_told) return own_limit_speed(watching.optional(watching.number).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "download.Downloads.limit_speed", on = on(), given = given_noted, result = result } --: is(call, Downloads_limit_speed)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, download.Downloads)
		kept[1] = wrapped
		Downloads_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { download.Downloads }, { download.Downloads })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Downloads, { Watcher }, { watching.Kind(download.Downloads, download.Downloads) })
function texts.Downloads(_)
	--: is(_, download.Downloads)
	return "Downloads"
end
function walks.Downloads(value, visitor)
	--: is(value, download.Downloads)
	--: is(visitor, Visitor)
	local take = visitor.Downloads
	if take then take(value) end
end

function M.Download(value, watcher)
	--: is(value, download.Download)
	--: is(watcher, Watcher)
	return kinds.Download(watcher).wrap(value)
end
--: is_function(M.Download, { download.Download, Watcher }, { download.Download })

function M.Downloads(value, watcher)
	--: is(value, download.Downloads)
	--: is(watcher, Watcher)
	return kinds.Downloads(watcher).wrap(value)
end
--: is_function(M.Downloads, { download.Downloads, Watcher }, { download.Downloads })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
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
		watching.walk_result(walks.Download)(call.result, visitor)
	elseif call.does == "download.Downloads.start_torrent" then
		walks.Downloads(call.on, visitor)
		watching.walk_result(walks.Download)(call.result, visitor)
	elseif call.does == "download.Downloads.list" then
		walks.Downloads(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Download))(call.result, visitor)
	else
		walks.Downloads(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "download.Download.read_state" then
		return texts.Download(call.on) .. ": read_state()" .. watching.result_text(texts.State)(call.result)
	elseif call.does == "download.Download.follow" then
		return texts.Download(call.on) .. ": follow()" .. watching.heard_text(texts.State)(call.heard)
	elseif call.does == "download.Download.pause" then
		return texts.Download(call.on) .. ": pause()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "download.Download.go_on" then
		return texts.Download(call.on) .. ": go_on()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "download.Download.remove" then
		return texts.Download(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "download.Downloads.start" then
		return texts.Downloads(call.on) .. ": start(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Download)(call.result)
	elseif call.does == "download.Downloads.start_torrent" then
		return texts.Downloads(call.on) .. ": start_torrent(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Download)(call.result)
	elseif call.does == "download.Downloads.list" then
		return texts.Downloads(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Download))(call.result)
	else
		return texts.Downloads(call.on) .. ": limit_speed(" .. watching.optional_text(watching.number_text)(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
