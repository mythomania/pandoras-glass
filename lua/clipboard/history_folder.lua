-- The clipboard history as a read-only folder: each copy is a file with its most useful format. So everything that shows, searches and copies files works with copies as well.
--
--   history_folder.folder(history, tools) -> a Folder. history_folder.file(copy, tools) -> its File
local files = require("files.file")
local folders = require("folders.folder")
local formats = require("clipboard.formats")
local histories = require("clipboard.history")
local results = require("results")
local shelves = require("clipboard.clipboard_history_store")

local M = {}

--: local Copy = shelves.Copy

-- What is shown of it: the first format, or the text, if the first one is only for programs or there is nothing else.
local function shown(copy)
	--: is(copy, Copy)
	--: returns(shelves.Format)
	local first, text = copy.formats[1], copy.text
	local as_text = nil --: is(as_text, Optional(shelves.Format))
	for _, one in ipairs(copy.formats) do if one.media_type == formats.TEXT then as_text = one end end
	if first and (first.media_type == formats.LINK or formats.is_picture(first.media_type) or first.media_type:find("^audio/") or not text) then return first end
	local all = text or ""
	return as_text or { media_type = formats.TEXT, size = #all, read = function(at, count) return all:sub(at + 1, at + count), nil end }
end

function M.file(copy, tools)
	--: is(copy, Copy); is(tools, results.EventLoop)
	--: returns(files.File)
	local format, version = shown(copy), copy.id .. " " .. ("%.0f"):format(copy.copied_at_unix_seconds)
	local file = { size_bytes = format.size, changed_at_unix_seconds = copy.copied_at_unix_seconds, version = version, is_program = false, unpacked_bytes_before_start = nil, data_losses_on_change = {},
		is_same_as = function(other) return other.version ~= nil and other.version == version end, read = function() error("it's set below") end, read_part = function(range, told)
			local bytes, why = format.read(range.from_byte, range.byte_count)
			if not bytes then return results.deliver_later(tools, told, results.failed(why or "the clipboard item can't be read")) end
			return results.deliver_later(tools, told, results.success(bytes))
		end } --: is(file, files.File)
	file.read = function(told) return files.read_whole_file(file, told) end
	return file
end

function M.folder(history, tools)
	--: is(history, histories.History); is(tools, results.EventLoop)
	--: returns(folders.Folder)
	local function entry_of(copy)
		--: is(copy, Copy)
		--: returns(folders.FileEntry)
		return { discriminator = "file", entity_tag = copy.id .. " " .. ("%.0f"):format(copy.copied_at_unix_seconds), name = copy.name, file = M.file(copy, tools), has_same_path = function(other) return other.name == copy.name end }
	end
	-- told once, and never before this has returned.
	local function answer(ask, told)
		--: is(ask, Function({ results.ResultCallback(T) }, {})); is(told, results.ResultCallback(T))
		--: returns(results.Operation)
		local is_over = false
		local function once(result)
			--: is(result, results.Result(T))
			if is_over then return end
			is_over = true
			results.deliver_later(tools, told, result)
		end
		--: is(once, results.ResultCallback(T))
		ask(once)
		return { cancel = function() once({ discriminator = "stopped" }) end }
	end
	return { list = function(told)
		return answer(function(tell)
			history.find_copies("", function(all)
				local out = {} --: is(out, List(folders.Entry))
				for i, one in ipairs(all) do out[i] = entry_of(one) end
				tell(results.success_with_list_page(out))
			end)
		end, told)
	end, find_entry_by_name = function(name, told)
		return answer(function(tell) history.find_copy_by_name(name, function(copy) tell(results.success(copy and entry_of(copy) or nil)) end) end, told)
	end, subscribe_to_changes = function(follower)
		local is_over = false
		local stop = history.follow(function(name)
			if is_over then return end
			if name then return follower.on_event(name) end
			follower.on_interrupted("many copies have changed")
			follower.on_started({ can_have_missed_events = true })
		end)
		tools.schedule(function() if not is_over then follower.on_started({ can_have_missed_events = false }) end end, tools.now_ms())
		return { cancel = function()
			is_over = true
			stop()
		end }
	end }
end

return M
