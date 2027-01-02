-- Adds files of this device to a folder of the computer: small ones at once, larger ones in pieces, and folders with everything in them.
--
--   uploading.new({ browser, bytes, reach, doing, now_ms }) -> an Uploading. bytes: as in browser_client.resource_requests
--     uploading.add_from(given, folder_at, from, picture_name) -> whether there were files in it (browser_client.data_transfer). from: the window that says how far it is. picture_name: without an ending, for a picture that isn't a file
--     uploading.stop(from) -> whether something was being added from that window
local asking = require("browser_client.resource_requests")
local browsers = require("web.browser")
local doings = require("pdog.undoable_actions")
local json = require("web.json")
local reaching = require("pdog.resource_client")
local results = require("results")
local selections = require("window.data_exchange")
local thing = require("pdog.resource")
local thing_windows = require("pdog.resource_window")
local transfer = require("browser_client.data_transfer")

local M = {}

--: local Json = json.Json
--: local Own = thing_windows.ResourceWindow
--: local Came = transfer.Came
-- nil: it worked; or why not.
--: local Told = Function({ Optional(String) }, {})
--: State = { is_stopped = Boolean }
--: Running = { from = Own, state = State }
--: local json_codec_types = require("web.json_codec_types")
--: Options = { folder_change_json_codecs = json_codec_types.FolderChangeJsonCodecs, browser = browsers.Window, bytes = asking.Bytes, reach = reaching.ResourceClient, doing = doings.UndoableActions, now_ms = Function({}, { Number }) }
--: is_data_type(Options)
--: extends(Options, json_codec_types.FolderChangeJsonCodecsNeed)
--: Uploading = { add_from = Function({ selections.DataOffer, String, Own, String }, { Boolean }), stop = Function({ Own }, { Boolean }) }

-- Bytes. The computer takes 32 MB with a request, and a text can be longer in it than here.
local AT_ONCE, PIECE = 1024 * 1024, 4 * 1024 * 1024
-- How often it's said how far it is, and after which time at first (ms).
local PROGRESS_MS = 500

local function object(fields)
	--: is(fields, Map(String, Json))
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end

function M.new(o)
	--: is(o, Options)
	--: returns(Uploading)
	local browser, bytes, reach, now_ms, folder_change_json_codecs = o.browser, o.bytes, o.reach, o.now_ms, o.folder_change_json_codecs
	local running = {} --: is(running, List(Running))
	local function end_of(state)
		--: is(state, State)
		for i, one in ipairs(running) do
			if one.state == state then return table.remove(running, i) end
		end
	end

	local function call(at, name, given, told)
		--: is(at, String); is(name, String); is(given, Optional(Json)); is(told, Function({ Optional(Json), Optional(String) }, {}))
		--: returns()
		reach.call(at, name, given, function(got) if got.discriminator == "done" then told(got.value.value, nil) else told(nil, results.error_message_from_result(got)) end end)
	end
	-- As a text, which is what goes to the computer.
	local function read(blob, told)
		--: is(blob, browsers.Blob); is(told, Function({ Optional(String), Optional(String) }, {}))
		--: returns()
		blob.arrayBuffer()["then"](function(buffer) told(bytes.text_of(browser.Uint8Array.new(buffer)), nil) end, function(trouble) told(nil, trouble.message) end)
	end

	local function add(files, folder_at, from)
		--: is(files, List(Came)); is(folder_at, String); is(from, Own)
		--: returns()
		local state = { is_stopped = false } --: is(state, State)
		local done, total, said = 0, 0, now_ms()
		running[#running + 1] = { from = from, state = state }
		local first = files[1]
		local what = #files == 1 and first and "“" .. first.name .. "”" or #files .. " items"
		-- Goes on, unless it was stopped.
		local function sent(count, told, go_on)
			--: is(count, Number); is(told, Told); is(go_on, Function({}, {}))
			--: returns()
			if state.is_stopped then return told("Upload canceled.") end
			done = done + count
			if now_ms() - said >= PROGRESS_MS then
				said = now_ms()
				from.show_message("Uploading " .. what .. ": " .. math.floor(100 * done / math.max(1, total)) .. "%. Press Esc to cancel.")
			end
			go_on()
		end
		local function write_file(at, name, file, told)
			--: is(at, String); is(name, String); is(file, browsers.File); is(told, Told)
			--: returns()
			if file.size <= AT_ONCE then
				return read(file, function(content, why)
					if not content then return told(why) end
					call(at, "add_file", folder_change_json_codecs.new_file_json_codec.write({ name = name, content = content }, ""), function(_, trouble)
						if trouble then told(trouble) else sent(file.size, told, function() told(nil) end) end
					end)
				end)
			end
			call(at, "add_file_in_chunks", folder_change_json_codecs.new_file_metadata_json_codec.write({ name = name, size_bytes = file.size }, ""), function(writing, why)
				if why then return told(why) end
				local own_at = type(writing) == "table" and writing.discriminator == "object" and writing.fields.at or nil
				if type(own_at) ~= "string" then return told("Unexpected response from the computer.") end
				local function give_up(trouble)
					--: is(trouble, Optional(String))
					--: returns()
					call(own_at, "cancel", nil, function() told(trouble) end)
				end
				local function go(at_byte)
					--: is(at_byte, Number)
					--: returns()
					if at_byte >= file.size then
						return call(own_at, "finish", nil, function(_, trouble) if trouble then give_up(trouble) else told(nil) end end)
					end
					local piece = file.slice(at_byte, at_byte + PIECE)
					read(piece, function(content, trouble)
						if not content then return give_up(trouble) end
						call(own_at, "write", content, function(_, wrong)
							if wrong then return give_up(wrong) end
							sent(piece.size, give_up, function() go(at_byte + PIECE) end)
						end)
					end)
				end
				go(0)
			end)
		end
		local function write(at, name, came, told)
			--: is(at, String); is(name, String); is(came, Came); is(told, Told)
			--: returns()
			local file, list = came.file, came.list
			if file then return write_file(at, name, file, told) end
			if not list then return told("It can't be read.") end
			call(at, "add_folder", name, function(_, why)
				if why then return told(why) end
				local own_at = thing.in_folder(reach, thing.strip_version(at), name)
				list(function(all, trouble)
					if not all then return told(trouble) end
					for _, one in ipairs(all) do
						local own = one.file
						if own then total = total + own.size end
					end
					local function go(i)
						--: is(i, Number)
						--: returns()
						local one = all[i]
						if not one then return told(nil) end
						write(own_at, one.name, one, function(wrong) if wrong then told(wrong) else go(i + 1) end end)
					end
					go(1)
				end)
			end)
		end
		local new = {} --: is(new, List(doings.NewItem))
		for i, one in ipairs(files) do
			local file = one.file
			if file then total = total + file.size end
			new[i] = { name = one.name, is_folder = file == nil, write = function(name, told) write(folder_at, name, one, told) end }
		end
		o.doing.add_all(new, folder_at, function(change, why)
			end_of(state)
			if why == "" then from.show_message("") end
			if change then change.offers_name = true end
			from.on_action_finished(change, why)
		end)
	end

	return { add_from = function(given, folder_at, from, picture_name)
		local files = {} --: is(files, List(Came))
		for i, one in ipairs(transfer.files_of(given)) do files[i] = one.is_bare and { name = picture_name .. (one.name:match("%.%w+$") or ""), file = one.file, list = one.list, is_bare = true } or one end
		if #files > 0 then add(files, folder_at, from) end
		return #files > 0
	end, stop = function(from)
		local is_any = false
		for _, one in ipairs(running) do
			if one.from == from then one.state.is_stopped, is_any = true, true end
		end
		return is_any
	end }
end

return M
