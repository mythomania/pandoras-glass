-- Makes the list of what is in the trash (files.trashed) from a Trash that can be listed (files.trash), on any system.
--
--   listed_trash({ trash, at, tools }) -> a trashed.Listing, or nil if this trash can't be listed
--     at(path) -> a folder.Folder, for hearing of changes. tools: results.Tools
--   listed_trash.key(path) -> the key of the row for the item at this path of the trash
--
-- While it's followed, it lists again 100 ms after one of the trash's folders has changed, and looks every 5 s whether the folders are still the same ones: a disk
-- can be mounted or taken away, and the first item on a disk makes its trash. Nothing is watched or read while nobody follows.
local folder = require("folders.folder")
local results = require("results")
local trashed = require("files.trashed")
local trashes = require("files.trash")

--: local Row = trashed.Row
--: local Changes = trashed.Changes
--: local Running = results.Operation
--: Options = {
--:   trash = trashes.Trash,
--:   get_folder = Function({ String }, { folder.Folder }),
--:   event_loop = results.EventLoop,
--: }
-- row: as it's told. mark: another one when the row is.
--: Known = {
--:   row = Row,
--:   mark = String,
--: }

local M = {}

-- Rows that are carried cost a third of a millisecond each, so a list is told in parts of this many.
local PART = 32
local PAUSE_MS, LOOK_MS = 100, 5000

function M.key(path)
	--: is(path, String)
	--: returns(String)
	return (path:gsub("[^%w_%-]", function(one)
		--: is(one, String)
		return (".%02x"):format(one:byte() or 0)
	end))
end

local function row_of(noted)
	--: is(noted, trashes.TrashInfo)
	--: returns(Known)
	local at = noted.trashed_at_unix_seconds
	local row = { key = M.key(noted.path), name = noted.origin:match("([^/]+)/*$") or noted.origin, properties = { { discriminator = "text", name = trashed.PATH, text = noted.path }, { discriminator = "text", name = trashed.ORIGIN, text = noted.origin } } } --: is(row, Row)
	if at then row.properties[3] = { discriminator = "time", name = trashed.TRASHED, unix_seconds = at } end
	local known = { row = row, mark = noted.origin .. "\0" .. tostring(at) } --: is(known, Known)
	return known
end

function M.new(o)
	--: is(o, Options)
	--: returns(Optional(trashed.Listing))
	local list, folders, tools = o.trash.list, o.trash.folders, o.event_loop
	if not list or not folders then return nil end
	local known, is_listed = {}, false --: is(known, Map(String, Known))
	local followers = {} --: is(followers, List(results.EventListener(Changes)))
	-- The trash's folders that are followed, by path.
	local watched = {} --: is(watched, Map(String, Running))
	local is_asked, looks = false, nil --: is(looks, Optional(Function({}, {})))

	-- done(rows): all there are now. Followers hear what is different from before.
	local function look(done)
		--: is(done, Function({ List(Row) }, {}))
		--: returns()
		list(function(all)
			local now, rows, changes = {}, {}, { changed_rows = {}, removed_keys = {} } --: is(now, Map(String, Known)); is(rows, List(Row)); is(changes, Changes)
			for i, noted in ipairs(all) do
				local own = row_of(noted)
				local key, before = own.row.key, known[own.row.key]
				-- The same row as before, so that what compares rows finds it unchanged.
				if before and before.mark == own.mark then own = before else changes.changed_rows[#changes.changed_rows + 1] = own.row end
				now[key], rows[i] = own, own.row
			end
			for key in pairs(known) do if not now[key] then changes.removed_keys[#changes.removed_keys + 1] = key end end
			local was_listed = is_listed
			known, is_listed = now, true
			if was_listed and (#changes.changed_rows > 0 or #changes.removed_keys > 0) then
				for from = 1, math.max(#changes.changed_rows, 1), PART do
					local part = { changed_rows = {}, removed_keys = from == 1 and changes.removed_keys or {} } --: is(part, Changes)
					for i = from, math.min(from + PART - 1, #changes.changed_rows) do part.changed_rows[#part.changed_rows + 1] = changes.changed_rows[i] end
					for _, follower in ipairs({ unpack(followers) }) do follower.on_event(part) end
				end
			end
			done(rows)
		end)
	end

	local function ask()
		--: returns()
		if is_asked then return end
		is_asked = true
		tools.schedule(function()
			is_asked = false
			if #followers > 0 then look(function() end) end
		end, tools.now_ms() + PAUSE_MS)
	end
	-- Follows the folders that the trash has now -> whether they are others than before.
	local function watch()
		--: returns(Boolean)
		local wanted, is_other = {}, false --: is(wanted, Set(String))
		for _, path in ipairs(#followers > 0 and folders() or {}) do wanted[path] = true end
		for path, one in pairs(watched) do
			if not wanted[path] then
				watched[path], is_other = nil, true
				one.cancel()
			end
		end
		for path in pairs(wanted) do
			if watched[path] then continue end
			local follow = o.get_folder(path).subscribe_to_changes
			is_other = true
			watched[path] = follow and follow({ on_started = function() end, on_interrupted = function() end, on_event = function() ask() end }) or { cancel = function() end }
		end
		return is_other
	end
	local function look_on()
		--: returns()
		if #followers == 0 then
			looks = nil
			return
		end
		if watch() then ask() end
		tools.schedule(look_on, tools.now_ms() + LOOK_MS)
	end

	local own = { list = function(told)
		local is_over = false
		look(function(found)
			if is_over then return end
			is_over = true
			local function part(from)
				--: is(from, Number)
				--: returns(results.Success(results.ListPage(Row)))
				local items = {} --: is(items, List(Row))
				for i = from, math.min(from + PART - 1, #found) do items[#items + 1] = found[i] end
				local more = nil --: is(more, Optional(Function({ results.ResultCallback(results.ListPage(Row)) }, { Running })))
				if from + PART <= #found then more = function(hear) return results.deliver_later(tools, hear, part(from + PART)) end end
				return results.success_with_list_page(items, more, {})
			end
			results.deliver_later(tools, told, part(1))
		end)
		return { cancel = function()
			if is_over then return end
			is_over = true
			told({ discriminator = "stopped" })
		end }
	end, find_row_by_key = function(key, told)
		local is_over = false
		look(function()
			if is_over then return end
			is_over = true
			local one = known[key]
			results.deliver_later(tools, told, results.success(one and one.row or nil))
		end)
		return { cancel = function()
			if is_over then return end
			is_over = true
			told({ discriminator = "stopped" })
		end }
	end, subscribe_to_changes = function(follower)
		followers[#followers + 1] = follower
		follower.on_started({ can_have_missed_events = false })
		watch()
		if not looks then
			looks = look_on
			tools.schedule(look_on, tools.now_ms() + LOOK_MS)
		end
		return { cancel = function()
			for i, one in ipairs(followers) do
				if one == follower then
					table.remove(followers, i)
					break
				end
			end
			if #followers == 0 then watch() end
		end }
	end } --: is(own, trashed.Listing)
	return own
end

return M
