-- The clipboard history as a read-only folder: each copy is a file with its most useful format. So everything that shows, searches and copies files works with copies as well.
--
--   history_folder.folder(history, tools) -> a Folder. history_folder.file(copy, tools) -> its File
local files = require("files.file")
local folders = require("folders.folder")
local formats = require("clipboard.formats")
local histories = require("clipboard.history")
local results = require("results")
local shelves = require("clipboard.shelf")

local M = {}

--: local Copy = shelves.Copy

-- What is shown of it: the first format, or the text, if the first one is only for programs or there is nothing else.
local function shown(copy)
	--: is(copy, Copy)
	local first, text = copy.formats[1], copy.text
	local as_text = nil --: is(as_text, Optional(shelves.Format))
	for _, one in ipairs(copy.formats) do if one.type == formats.TEXT then as_text = one end end
	if first and (first.type == formats.LINK or formats.is_picture(first.type) or first.type:find("^audio/") or not text) then return first end
	local all = text or ""
	return as_text or { type = formats.TEXT, size = #all, read = function(at, count) return all:sub(at + 1, at + count), nil end }
end
--: is_function(shown, { Copy }, { shelves.Format })

function M.file(copy, tools)
	--: is(copy, Copy); is(tools, results.Tools)
	local format, version = shown(copy), copy.id .. " " .. ("%.0f"):format(copy.copied)
	local file = { size_bytes = format.size, changed_at_unix_seconds = copy.copied, version = version, is_program = false, unpacks_before_bytes = nil, loses_if_changed = {},
		is_same_as = function(other) return other.version ~= nil and other.version == version end, read = function() error("it's set below") end, read_part = function(range, told)
			local bytes, why = format.read(range.from_byte, range.count_bytes)
			if not bytes then return results.later(tools, told, results.failed(why or "the clipboard item can't be read")) end
			return results.later(tools, told, results.done(bytes))
		end } --: is(file, files.File)
	file.read = function(told) return files.read_whole(file, told) end
	return file
end
--: is_function(M.file, { Copy, results.Tools }, { files.File })

function M.folder(history, tools)
	--: is(history, histories.History); is(tools, results.Tools)
	local function entry_of(copy)
		--: is(copy, Copy)
		return { is = "file", told_by = copy.id .. " " .. ("%.0f"):format(copy.copied), name = copy.name, file = M.file(copy, tools), is_same_place = function(other) return other.name == copy.name end }
	end
	--: is_function(entry_of, { Copy }, { folders.PlacedFile })
	-- told once, and never before this has returned.
	local function answer(ask, told)
		--: is(ask, Function({ results.Told(T) }, {})); is(told, results.Told(T))
		local is_over = false
		local function once(result)
			--: is(result, results.Result(T))
			if is_over then return end
			is_over = true
			results.later(tools, told, result)
		end
		--: is(once, results.Told(T))
		ask(once)
		return { stop = function() once({ is = "stopped" }) end }
	end
	--: is_function(answer, { Function({ results.Told(T) }, {}), results.Told(T) }, { results.Running })
	return { list = function(told)
		return answer(function(tell)
			history.find("", function(all)
				local out = {} --: is(out, List(folders.Entry))
				for i, one in ipairs(all) do out[i] = entry_of(one) end
				tell(results.part(out))
			end)
		end, told)
	end, find_one = function(name, told)
		return answer(function(tell) history.one(name, function(copy) tell(results.done(copy and entry_of(copy) or nil)) end) end, told)
	end, follow_changes = function(follower)
		local is_over = false
		local stop = history.follow(function(name)
			if is_over then return end
			if name then return follower.heard(name) end
			follower.interrupted("many copies have changed")
			follower.started({ can_have_missed_some = true })
		end)
		tools.wake(function() if not is_over then follower.started({ can_have_missed_some = false }) end end, tools.now_ms())
		return { stop = function()
			is_over = true
			stop()
		end }
	end }
end
--: is_function(M.folder, { histories.History, results.Tools }, { folders.Folder })

return M
