-- Deletes files and folders permanently. It always asks first, says exactly what goes, and can't be undone.
--
--   deleting.new(options) -> Deleting. options:
--     folder(path): the folder on disk. trash: files.trash' Trash. file_system_of(path): differs between file systems; nil: unknown
--     confirm(asked): pdog.confirmation_dialog's. shown(path): as displayed to users. count_unsaved(path): how many files there have unsaved changes in the app
--     deleted(paths): these are gone, with everything in them, so nothing of them may be kept
--     busy(by): 1 when it begins to delete, -1 when it's over. cancel_key(): how the key is called that stops it, or nil
--   Deleting: ask(items, from, as): asks, and deletes them if that's what the user wants. While it's asking, another ask is ignored, so a held key asks once
--     as: how it's asked when the items aren't named one by one, as for emptying the trash: the question, the button that does it, and the first line below the question; nil: as for these items
--     stop(from): stops what was started in that window -> whether there was anything. What is already deleted is gone
--   Item: path, and entity_tag as displayed: it fails if something else is there now. nil: what is there when it's counted for the question, and nothing else later. through: the path of a link that it was opened by
--
--   Links are deleted themselves, never their targets. Folders that contain a mount point aren't deleted, since that may be a whole disk.
local changes = require("object_store.change_tracking")
local confirms = require("pdog.confirmation_dialog")
local folders = require("folders.folder")
local results = require("results")
local trashes = require("files.trash")
local words = require("pdog.display_text")

local M = {}

--: Item = { path = String, entity_tag = Optional(String), through = Optional(String) }
-- The window that asked.
local From = {} --: is_interface(From)
function From.show_message(message_text)
	--: is(message_text, String)
	--: returns()
end
--: Options = { folder = Function({ String }, { folders.Folder }), trash = trashes.Trash, file_system_of = Function({ String }, { Optional(Number) }), confirm = Function({ confirms.Asked }, {}), shown = Function({ String }, { String }), count_unsaved = Function({ String }, { Number }), deleted = Function({ List(String) }, {}), busy = Function({ Number }, {}), cancel_key = Function({}, { Optional(String) }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: is_data_type(Options)
--: As = {
--:   question = String,
--:   yes = String,
--:   first = String,
--: }
--: Deleting = { ask = Function({ List(Item), From, Optional(As) }, {}), stop = Function({ From }, { Boolean }) }
-- items: in the folders. kind: of the only one.
--: Counted = { links = Number, files = Number, folders = Number, bytes = Number, kind = String, leads_to = String }
--: Now = { from = From, running = results.Operation }

local PROGRESS_MS = 1000

local function split(path)
	--: is(path, String)
	--: returns(Optional(String), Optional(String))
	local parent, name = path:match("^(.*)/([^/]+)/*$")
	return parent == "" and "/" or parent, name
end

-- nil: any item, where the server has nothing to tell them apart by.
local function seen_of(item)
	--: is(item, Item)
	--: returns(Optional(String))
	return item.entity_tag ~= "" and item.entity_tag or nil
end

local function number_of(count, one, several)
	--: is(count, Number); is(one, String); is(several, String)
	--: returns(String)
	return ("%.0f"):format(count) .. " " .. (count == 1 and one or several)
end

function M.new(o)
	--: is(o, Options)
	--: returns(Deleting)
	local is_asking, now = false, {} --: is(now, List(Now))

	-- Counts everything, without following links. counted(nil), or counted(why it can't be deleted). seen: gets the items as they were counted.
	local function count(items, sum, seen, counted)
		--: is(items, List(Item)); is(sum, Counted); is(seen, List(Item)); is(counted, Function({ Optional(String) }, {}))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		-- The folders left to look into, with the file system that they have to be on.
		local left = {} --: is(left, List({ path = String, folder = folders.Folder, on = Optional(Number) }))
		local function add(entry, path, on)
			--: is(entry, folders.Entry); is(path, String); is(on, Optional(Number))
			--: returns(Optional(String))
			if entry.discriminator == "folder" then
				local own = o.file_system_of(path)
				if on and own and own ~= on then return "“" .. o.shown(path) .. "” is on another file system. Unmount it first." end
				sum.folders = sum.folders + 1
				left[#left + 1] = { path = path, folder = entry, on = own }
			else
				if entry.discriminator == "link" then sum.links = sum.links + 1 else sum.files = sum.files + 1 end
				local file = entry.discriminator == "file" and entry or nil
				if file then sum.bytes = sum.bytes + (file.file.size_bytes or 0) end
			end
			return nil
		end
		local function look()
			local one = table.remove(left)
			if not one then return counted(nil) end
			steps.set_current_operation(results.list_all_ignoring_data_losses(one.folder.list, function(listed)
				if listed.discriminator == "stopped" then return end
				if listed.discriminator ~= "done" then return counted("Can't read “" .. o.shown(one.path) .. "”: " .. results.error_message_from_result(listed)) end
				for _, entry in ipairs(listed.value) do
					local why = add(entry, one.path .. "/" .. entry.name, one.on)
					if why then return counted(why) end
				end
				look()
			end))
		end
		local function begin(i)
			--: is(i, Number)
			--: returns()
			local item = items[i]
			if not item then return look() end
			local parent, name = split(item.path)
			if not parent or not name then return counted("The root folder can't be deleted.") end
			steps.set_current_operation(folders.get_entry_if_unchanged(o.folder(parent), name, seen_of(item), function(found)
				if found.discriminator == "stopped" then return end
				if found.discriminator ~= "done" then return counted(results.error_message_from_result(found)) end
				local entry = found.value
				seen[i] = { path = item.path, entity_tag = entry.entity_tag, through = item.through }
				sum.kind, sum.leads_to = entry.discriminator, entry.discriminator == "link" and entry.link_target or ""
				local why = add(entry, item.path, o.file_system_of(parent))
				if why then return counted(why) end
				begin(i + 1)
			end))
		end
		begin(1)
		return steps.operation
	end

	-- One after the other, until one fails.
	local function delete(items, from)
		--: is(items, List(Item)); is(from, From)
		--: returns()
		local steps, gone, is_over = results.create_operation_sequence(), {}, false --: is(gone, List(String))
		local own = { from = from, running = steps.operation } --: is(own, Now)
		now[#now + 1] = own
		o.busy(1)
		local function over(why, was_stopped)
			--: is(why, Optional(String)); is(was_stopped, Boolean)
			--: returns()
			is_over = true
			for i, one in ipairs(now) do if one == own then table.remove(now, i) break end end
			local done = #gone == #items and "Deleted" or "Deleted " .. #gone .. " of " .. #items
			if was_stopped then from.show_message("Stopped. Deleted items can't be restored.")
			elseif why then from.show_message("Can't delete everything: " .. why)
			else from.show_message(done .. " permanently") end
			-- This can close the window that was told.
			o.deleted(gone)
			o.busy(-1)
		end
		local function next_(i)
			--: is(i, Number)
			--: returns()
			local item = items[i]
			if not item then return over(nil, false) end
			if steps.is_canceled() then return over(nil, true) end
			local parent, name = split(item.path)
			local seen = seen_of(item)
			local function told(why)
				--: is(why, Optional(String))
				if why then return over(why, steps.is_canceled()) end
				gone[#gone + 1] = item.path
				next_(i + 1)
			end
			--: is(told, trashes.TrashCompletionCallback)
			if o.trash.is_in_trash(item.path) then
				if not seen then return told("It's unknown whether “" .. (name or item.path) .. "” is still the same item.") end
				steps.set_current_operation(o.trash.delete_permanently(item.path, seen, told))
			else
				local containing_folder, entry_name = o.folder(parent or "/"), name or ""
				local function on_removed(removed)
					--: is(removed, results.Result(results.NoValue))
					told(removed.discriminator ~= "done" and results.error_message_from_result(removed) or nil)
				end
				--: is(on_removed, results.ResultCallback(results.NoValue))
				steps.set_current_operation(seen and folders.remove_entry_with_contents_if_unchanged(containing_folder, entry_name, seen, on_removed) or folders.remove_entry_with_contents_by_name(containing_folder, entry_name, on_removed))
			end
		end
		next_(1)
		local function show()
			if is_over then return end
			local key = o.cancel_key()
			from.show_message("Deleting…" .. (key and " To stop, press " .. key .. "." or ""))
			o.wake(show, o.now_ms() + PROGRESS_MS)
		end
		if not is_over then o.wake(show, o.now_ms() + PROGRESS_MS) end
	end

	-- "4 files, 1 link and 2 folders", or "" for nothing.
	local function counts_of(sum, folder_count)
		--: is(sum, Counted); is(folder_count, Number)
		--: returns(String)
		local all = {} --: is(all, List(String))
		if sum.files > 0 then all[1] = number_of(sum.files, "file", "files") end
		if sum.links > 0 then all[#all + 1] = number_of(sum.links, "link", "links") end
		if folder_count > 0 then all[#all + 1] = number_of(folder_count, "folder", "folders") end
		local last = table.remove(all) or ""
		return #all > 0 and table.concat(all, ", ") .. " and " .. last or last
	end

	local function about(items, sum, as)
		--: is(items, List(Item)); is(sum, Counted); is(as, Optional(As))
		--: returns(String)
		local first, lines = items[1], {} --: is(lines, List(String))
		if not first then return "" end
		if as then
			lines[1] = as.first
			lines[2] = "In total " .. counts_of(sum, sum.folders) .. ", " .. words.bytes(sum.bytes)
		elseif #items == 1 then
			local at = o.shown(first.path)
			if sum.kind == "link" then
				lines[1] = "This is a link: " .. at
				lines[2] = "Only the link is deleted, not its target: " .. sum.leads_to
			elseif sum.kind == "folder" then
				lines[1] = at
				local inside = counts_of(sum, sum.folders - 1)
				lines[2] = inside == "" and "The folder is empty." or "Including its contents: " .. inside .. ", " .. words.bytes(sum.bytes)
			else
				lines[1] = at
				lines[2] = words.bytes(sum.bytes)
			end
			if first.through then lines[#lines + 1] = "Opened through the link " .. o.shown(first.through) .. ". The original is deleted; the link stays and is broken." end
		else
			lines[1] = "In total " .. counts_of(sum, sum.folders) .. ", " .. words.bytes(sum.bytes)
		end
		local unsaved = 0
		for _, one in ipairs(items) do unsaved = unsaved + o.count_unsaved(one.path) end
		if unsaved > 0 then lines[#lines + 1] = (unsaved == 1 and "Unsaved changes are" or "Unsaved changes in " .. unsaved .. " files are") .. " deleted, too." end
		lines[#lines + 1] = "This can't be undone."
		return table.concat(lines, "\n")
	end

	return { ask = function(items, from, as)
		local first = items[1]
		if is_asking or not first then return end
		is_asking = true
		local seen = {} --: is(seen, List(Item))
		local noted, sum = changes.create_change_log(), { links = 0, files = 0, folders = 0, bytes = 0, kind = "", leads_to = "" } --: is(sum, Counted)
		local text, is_ready = "Counting…", false
		local _, name = split(first.path)
		local counting = count(items, sum, seen, function(why)
			text, is_ready = why or about(items, sum, as), why == nil
			noted:record_change("counted")
		end)
		o.confirm({ is_destructive = true, question = as and as.question or #items == 1 and "Delete “" .. (name or first.path) .. "” permanently?" or "Delete " .. #items .. " items permanently?", description = function()
			noted:record_read("counted")
			return text
		end, is_ready = function()
			noted:record_read("counted")
			return is_ready
		end, yes = as and as.yes or "Delete", run = function() delete(seen, from) end, closed = function()
			is_asking = false
			counting.cancel()
		end })
	end, stop = function(from)
		local all, is_any = {}, false --: is(all, List(Now))
		for i, one in ipairs(now) do all[i] = one end
		for _, one in ipairs(all) do if one.from == from then
			one.running.cancel()
			is_any = true
		end end
		return is_any
	end }
end

M.From = From
return M
