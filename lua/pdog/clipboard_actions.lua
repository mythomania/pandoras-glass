-- Cutting, copying and pasting things, and adding files, from any window: the same on the desktop and in a page.
--
--   pasting.new(options) -> Pasting. options:
--     work: pdog.undoable_actions's Doing. key(at): the same for all addresses of a thing
--     cancel_key(): how the shortcut for canceling is shown, or nil. busy(by): that many more things are being done, or fewer, for which the program goes on
--     own_folder(told): the address of the folder for what is pasted without a target: told(address, ""), or told(nil, why). open(at, name, told, spot, onto): in a window. onto: the window it was dropped on
--   Pasting: cut: thing_window's Cutting. stop_copying(from): what was started in that window -> whether there was anything
--     add(name, content, folder_at, from, told, said, properties, spot, opens): a new file. spot: where its window should be, if it's opened. Without a folder, it's added to own_folder and opened. opens: it's opened in any case. told: its window, if it was opened, or why not; or nil. said: as in thing_window's Program
--     copy(things, folder_at, from, told), move(things, folder_at, from, told): with the progress shown in that window
--     unpack(things, from, told): each archive to where it is, one after the other; told for each
--     pack(things, folder_at, name, format, from, told): doing's pack, with the progress shown in that window
--     download(address, folder_at, from, opens): the file at that address of the web, opened if `opens`; nil: not possible on this system
--     put(text, folder_at, from, spot): what was cut, copied or dragged in this program, as pdog.item_transfer wrote it
local changes = require("object_store.change_tracking")
local described = require("web.type_descriptions")
local doing = require("pdog.undoable_actions")
local handed = require("pdog.item_transfer")
local property = require("search.property")
local reaching = require("pdog.resource_client")
local results = require("results")
local presentations = require("pdog.presentation")
local thing = require("pdog.resource")
local way = require("pdog.viewer")
local thing_windows = require("pdog.resource_window")
local unsaved_file_contents = require("pdog.unsaved_file_contents")

local M = {}

--: local Thing = thing.Resource
--: local Own = thing_windows.ResourceWindow
-- A copy of a file has its unsaved changes (pdog.unsaved_file_contents): those that were captured when it was copied or, without
-- that, what is seen now. on_prepared(the things to copy, the actions that copy them) once they're read; on_failed(why not).
--: PrepareCopyWithUnsavedChanges = Function({ List(thing.Resource), Optional(unsaved_file_contents.CapturedFileContents), Function({ List(thing.Resource), doing.UndoableActions }, {}), Function({ String }, {}) }, {})
--: Opened = Function({ Optional(Own), String }, {})
-- stays(thing): it's copied even when it's to be moved. nil: nothing is
--: Options = { stays = Optional(Function({ Thing }, { Boolean })), many = Optional(way.Manys), resource_client = reaching.ResourceClient, types = described.TypeDescriptions, work = doing.UndoableActions, key = Function({ String }, { String }), cancel_key = Function({}, { Optional(String) }), adjust_active_operation_count = Function({ Number }, {}), download = Optional(Function({ String, Function({ Optional(Downloaded), Optional(String) }, {}) }, { results.Operation })), log = Function({ String }, {}), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), own_folder = Function({ Function({ Optional(String), String }, {}) }, {}), open = Function({ String, String, Opened, Optional(presentations.Spot), Optional(Own) }, {}), prepare_copy_with_unsaved_changes = PrepareCopyWithUnsavedChanges }
--: is_data_type(Options)
--: Pasting = { pack = Function({ List(Thing), String, String, String, Optional(Own), doing.Done }, {}), put_list = Function({ List(Thing), String, String, Optional(Own), Optional(String) }, {}), unpack = Function({ List(Thing), Optional(Own), doing.Done }, {}), download = Optional(Function({ String, String, Own, Boolean }, {})), cut_state = thing_windows.Cutting, stop_copying = Function({ Own }, { Boolean }), create_file = Function({ String, doing.Content, Optional(String), Optional(Own), Optional(Opened), Optional(String), Optional(List(property.TextProperty)), Optional(presentations.Spot), Optional(Boolean) }, {}), copy = Function({ List(Thing), String, Optional(Own), doing.Done, Optional(unsaved_file_contents.CapturedFileContents) }, {}), move = Function({ List(Thing), String, Optional(Own), doing.Done }, {}), insert_transferred_items = Function({ String, Optional(String), Optional(Own), Optional(presentations.Spot), Optional(String), Optional(unsaved_file_contents.CapturedFileContents) }, {}) }
--: Downloaded = { name = String, content = String, properties = List(property.TextProperty) }
--: Copying = { from = Optional(Own), running = results.Operation, told = doing.Done }
-- numbers: by key, of the thing in it. thing(i): as it was when it was cut
--: Cut = { all = List(Thing), numbers = Map(String, Number), thing = Function({ Number }, { Optional(Thing) }) }

local PROGRESS_MS = 500

function M.new(o)
	--: is(o, Options)
	--: returns(Pasting)
	local reach, work, own_folder = o.resource_client, o.work, o.own_folder

	-- What was cut and hasn't been pasted yet, by its key.
	local cut, cut_noted = nil, changes.create_change_log() --: is(cut, Optional(Cut))
	local cutting = { has = function(at)
		cut_noted:record_read("all")
		return cut ~= nil and cut.numbers[o.key(at)] ~= nil
	end, begin = function(what)
		local many = o.many and o.many.of(what)
		local new = { all = what, numbers = {}, thing = many and many.thing or function(i) return what[i] end } --: is(new, Cut)
		if many then for i = 1, many.count do new.numbers[o.key(many.at(i))] = i end
		else for i, one in ipairs(what) do new.numbers[o.key(one.address)] = i end end
		cut = new
		cut_noted:record_change("all")
		return function()
			if cut ~= new then return end
			cut = nil
			cut_noted:record_change("all")
		end
	end, stop = function()
		local was = cut
		if not was then return nil end
		cut = nil
		cut_noted:record_change("all")
		return was.all
	end } --: is(cutting, thing_windows.Cutting)

	-- told: its window, if it was opened, or why not. said: as in thing_window's Program.
	local function add(name, content, folder_at, from, told, said, properties, spot, opens)
		--: is(spot, Optional(presentations.Spot)); is(opens, Optional(Boolean))
		--: is(said, Optional(String)); is(properties, Optional(List(property.TextProperty)))
		--: is(name, String); is(content, doing.Content)
		--: is(folder_at, Optional(String))
		--: is(from, Optional(Own))
		--: is(told, Optional(Function({ Optional(Own), String }, {})))
		--: returns()
		local function tell(own, why)
			--: is(own, Optional(Own)); is(why, String)
			--: returns()
			if told then told(own, why) end
		end
		local function put(to, is_open)
			--: is(to, String); is(is_open, Boolean)
			--: returns()
			o.adjust_active_operation_count(1)
			work.create_file(name, content, to, function(change, why, at)
				o.adjust_active_operation_count(-1)
				if not change then
					o.log(why)
					if from then from.show_message(why) end
					return tell(nil, why)
				end
				if not is_open then
					change.offers_name = true
					if from then from.on_action_finished(change, said or "") end
					return tell(nil, "")
				end
				local _, own_name = thing.split_entry_address(at)
				o.open(at, own_name or name, function(own, trouble)
					if own then own.on_action_finished(change, said or "") end
					tell(own, trouble)
				end, spot)
			end, properties)
		end
		if folder_at then return put(folder_at, opens == true) end
		own_folder(function(own, why)
			if own then return put(own, true) end
			o.log(why)
			tell(nil, why)
		end)
	end
	-- What is being copied, and the window that says so.
	local copying = {} --: is(copying, List(Copying))
	-- Large copies take a while, so progress is shown, and the program goes on until they're finished.
	-- how: "move", "copy", "unpack", which has no folder_at, or "pack", which has the name and the format of the archive.
	local function transfer(how, things, folder_at, from, told, name_of_new, format, copying_actions)
		--: is(how, String); is(things, List(Thing)); is(folder_at, String); is(from, Optional(Own)); is(told, doing.Done)
		--: is(name_of_new, Optional(String)); is(format, Optional(String)); is(copying_actions, Optional(doing.UndoableActions))
		--: returns()
		o.adjust_active_operation_count(1)
		local many = o.many and o.many.of(things)
		local files, of, percent, is_over = 0, "", nil, false --: is(percent, Optional(Number)); is(of, String)
		local name, is_said = doing.describe_action(how == "move" and "Moving" or how == "copy" and "Copying" or how == "pack" and "Compressing" or "Extracting", things, many and many.count), false
		local function ended(change, why)
			is_over = true
			o.adjust_active_operation_count(-1)
			for i, one in ipairs(copying) do if one.told == told then table.remove(copying, i) break end end
			if is_said and why == "" and from then from.show_message("") end
			if how == "copy" and change then change.offers_name = true end
			told(change, why)
		end
		--: is(ended, doing.Done)
		local running = nil --: is(running, Optional(results.Operation))
		local first = things[1]
		if how == "move" then running = work.move(things, folder_at, "move", ended) elseif how == "copy" then running = (copying_actions or work).copy(things, folder_at, ended)
		elseif how == "pack" then running = (copying_actions or work).pack(things, folder_at, name_of_new or "", format or "", ended) elseif first then running = work.unpack(first, ended) end
		if is_over or not running then return end
		copying[#copying + 1] = { from = from, running = running, told = told }
		local follow = running.subscribe_to_progress
		if follow then follow(function(progress)
			local total = progress.total_count
			if progress.unit == "files" then files, of = progress.completed_count, total and " of " .. total or "" elseif total and total > 0 then percent = math.floor(math.min(progress.completed_count / total, 1) * 100) end
		end) end
		local function show()
			if is_over or not from then return end
			is_said = true
			local key = o.cancel_key()
			from.show_message(name .. (files > 0 and ": " .. files .. (of ~= "" and of or files == 1 and " file" or " files") or percent and ": " .. percent .. "%" or "") .. "…" .. (key and " To stop, press " .. key .. "." or ""))
			o.schedule(show, o.now_ms() + PROGRESS_MS)
		end
		o.schedule(show, o.now_ms() + PROGRESS_MS)
	end
	local function pack(things, folder_at, name, format, from, told)
		--: is(things, List(Thing)); is(folder_at, String); is(name, String); is(format, String); is(from, Optional(Own))
		--: is(told, doing.Done)
		--: returns()
		o.prepare_copy_with_unsaved_changes(things, nil, function(things_to_copy, undoable_actions_for_copy)
			transfer("pack", things_to_copy, folder_at, from, told, name, format, undoable_actions_for_copy)
		end, function(why) told(nil, why) end)
	end
	local function copy(things, folder_at, from, told, captured_file_contents)
		--: is(things, List(Thing)); is(folder_at, String); is(from, Optional(Own)); is(told, doing.Done)
		--: is(captured_file_contents, Optional(unsaved_file_contents.CapturedFileContents))
		--: returns()
		o.prepare_copy_with_unsaved_changes(things, captured_file_contents, function(things_to_copy, undoable_actions_for_copy)
			transfer("copy", things_to_copy, folder_at, from, told, nil, nil, undoable_actions_for_copy)
		end, function(why) told(nil, why) end)
	end
	local function move(things, folder_at, from, told)
		--: is(things, List(Thing)); is(folder_at, String); is(from, Optional(Own)); is(told, doing.Done)
		--: returns()
		transfer("move", things, folder_at, from, told)
	end
	local function unpack(things, from, told)
		--: is(things, List(Thing)); is(from, Optional(Own)); is(told, doing.Done)
		--: returns()
		local function go_on(i)
			--: is(i, Number)
			--: returns()
			local one = things[i]
			if not one then return end
			transfer("unpack", { one }, "", from, function(change, why)
				told(change, why)
				-- What was stopped isn't followed by the next one.
				if change or why == "" then go_on(i + 1) end
			end)
		end
		go_on(1)
	end
	local fetch = o.download
	local function download(address, folder_at, from, opens)
		--: is(address, String); is(folder_at, String); is(from, Own); is(opens, Boolean)
		--: returns()
		if not fetch then return end
		o.adjust_active_operation_count(1)
		local key, one = o.cancel_key(), nil --: is(one, Optional(Copying))
		local is_over = false
		local function over()
			is_over = true
			o.adjust_active_operation_count(-1)
			for i, other in ipairs(copying) do if other == one then table.remove(copying, i) break end end
		end
		from.show_message("Downloading…" .. (key and " To stop, press " .. key .. "." or ""))
		local running = fetch(address, function(got, why)
			over()
			if not got then return from.show_message("Can't download " .. address .. ": " .. (why or "unknown error")) end
			from.show_message("")
			add(got.name, got.content, folder_at, from, nil, nil, got.properties, nil, opens)
		end)
		if is_over then return end
		one = { from = from, running = { cancel = function()
			running.cancel()
			over()
			from.show_message("Stopped")
		end }, told = function() end }
		copying[#copying + 1] = one
	end
	local function stop_copying(from)
		--: is(from, Own)
		--: returns(Boolean)
		local is_any = false
		local all = {} --: is(all, List(Copying))
		for i, one in ipairs(copying) do all[i] = one end
		for _, one in ipairs(all) do
			if one.from == from then
				one.running.cancel()
				is_any = true
			end
		end
		return is_any
	end
	-- As put_things, for a list that stands for many things, into a folder.
	local function put_list(things, verb, folder_at, from, does)
		--: is(things, List(Thing)); is(verb, String); is(folder_at, String); is(from, Optional(Own)); is(does, Optional(String))
		--: returns()
		if verb == "carry" then verb = does or "move" end
		local function told(change, why)
			if from then from.on_action_finished(change, why) elseif why ~= "" then o.log(why) end
		end
		--: is(told, doing.Done)
		if verb == "take" then cutting.stop() end
		local many = o.many
		if verb == "trash" then
			if many then many.whole(things, function(all) work.remove(all, told) end) end
			return
		end
		if verb == "take" or verb == "move" then return move(things, folder_at, from, told) end
		if not many then return end
		many.whole(things, function(all) if verb == "link" then work.link(all, folder_at, told) else copy(all, folder_at, from, told) end end)
	end
	-- does: for things that were dragged, into a folder: "copy", "move" or "link"; nil: "move". "trash": into the trash (pdog.trash_actions), which moves them there.
	local function put_things(text, folder_at, from, spot, does, captured_file_contents)
		--: is(captured_file_contents, Optional(unsaved_file_contents.CapturedFileContents))
		--: is(does, Optional(String))
		--: is(spot, Optional(presentations.Spot))
		--: is(text, String)
		--: is(folder_at, Optional(String))
		--: is(from, Optional(Own))
		--: returns()
		local verb, addresses = handed.read(text)
		if not verb then return end
		local is_dragged = verb == "carry"
		if verb == "carry" and folder_at and does then verb = does end
		if verb == "carry" and not folder_at and #addresses > thing_windows.MOST_WINDOWS then
			if from then from.show_message(("That would open %d windows. Drop at most %d items."):format(#addresses, thing_windows.MOST_WINDOWS)) end
			return
		end
		local found, lost = {}, {} --: is(found, List(Thing)); is(lost, List(String))
		local function put()
			local function told(change, why)
				if from then from.on_action_finished(change, why) elseif why ~= "" then o.log(why) end
			end
			--: is(told, doing.Done)
			-- A folder and the trash take what a folder has: files, folders, links. Anything else, such as a row of a list that isn't a folder, has nothing that could be
			-- moved or copied there: dragged onto a folder it only opens, as where there's no folder, and otherwise it's said.
			if folder_at or verb == "trash" then
				local kept, others = {}, {} --: is(kept, List(Thing)); is(others, List(Thing))
				for _, one in ipairs(found) do
					if described.is_assignable(o.types, one.type_name, "folders.folder.Entry") or thing.find_part_of_type(o.types, one, "files.file.File") or thing.find_part_of_type(o.types, one, "folders.folder.Folder") then kept[#kept + 1] = one else others[#others + 1] = one end
				end
				local first = others[1]
				if first then
					if is_dragged and verb ~= "trash" then
						for _, one in ipairs(others) do o.open(one.address, one.name, function(own, why) if not own then told(nil, why) end end, spot, from) end
					else
						local named, why = #others == 1 and "“" .. first.name .. "”" or #others .. " items", #others == 1 and ": not a file." or ": not files."
						told(nil, (verb == "trash" and "Can't move " .. named .. " to trash" or "Can't paste " .. named) .. why)
					end
					if #kept == 0 then return end
					for _ = #kept + 1, #found do table.remove(found) end
					for i, one in ipairs(kept) do found[i] = one end
				end
			end
			if verb == "trash" then
				if #found > 0 then work.remove(found, told) end
			elseif folder_at then
				if verb == "take" then cutting.stop() end
				if verb == "copy" then copy(found, folder_at, from, told, captured_file_contents) elseif verb == "link" then work.link(found, folder_at, told) else
					local staying, moving, stays = {}, {}, o.stays --: is(staying, List(Thing)); is(moving, List(Thing))
					for _, one in ipairs(found) do
						if stays and stays(one) then staying[#staying + 1] = one else moving[#moving + 1] = one end
					end
					if #staying > 0 then copy(staying, folder_at, from, told, captured_file_contents) end
					if #moving > 0 or #staying == 0 then move(moving, folder_at, from, told) end
				end
			elseif verb == "copy" then
				own_folder(function(own_at, trouble)
					if not own_at then return told(nil, trouble) end
					for _, one in ipairs(found) do
						copy({ one }, own_at, from, function(change, why)
							local brought = change and change.brought
							local new = brought and brought(true)[1]
							if not change or not new then return told(change, why) end
							o.open(thing.in_folder(reach, new.folder_at, new.name), new.name, function(own, not_opened)
								if own then own.on_action_finished(change, why) else told(change, not_opened) end
							end)
						end, captured_file_contents)
					end
				end)
			elseif verb == "carry" then
				-- Dropped where there's no folder, they only open.
				for _, one in ipairs(found) do o.open(one.address, one.name, function(own, why) if not own then told(nil, why) end end, spot, from) end
			elseif verb == "take" then told(nil, "Files can only be moved into a folder.") end
			if #lost > 0 then told(nil, table.concat(lost, " ")) end
		end
		local function ask(i)
			--: is(i, Number)
			--: returns()
			local at = addresses[i]
			if not at then return put() end
			local place = thing.strip_version(at)
			-- Copying uses the current content. Moving only applies to the version that was cut.
			reach.find_resource(verb == "copy" and place or at, function(there)
				if there.discriminator == "done" then
					local one = thing.read(o.types, there.value.type_name, there.value.value)
					if one then found[#found + 1] = { address = place, versioned_address = there.value.address, type_name = one.type_name, name = one.name, value = one.value, can = one.can } end
					return ask(i + 1)
				end
				local _, name = thing.split_entry_address(place)
				local function find_changed()
					--: returns()
					reach.find_resource(place, function(other)
						-- A folder has another address with each file in it, but it's still the one that was cut.
						local own, now = nil, other.discriminator == "done" and thing.read(o.types, other.value.type_name, other.value.value) or nil --: is(own, Optional(Thing))
						local number = verb == "take" and cut and cut.numbers[o.key(place)]
						if cut and number then own = cut.thing(number) end
						if other.discriminator == "done" and own and now and thing.find_part_of_type(o.types, now, "folders.folder.Folder") and thing.find_entity_tag(now) and thing.find_entity_tag(now) == thing.find_entity_tag(own) then
							found[#found + 1] = { address = place, versioned_address = other.value.address, type_name = now.type_name, name = now.name, value = now.value, can = now.can }
							return ask(i + 1)
						end
						local called = "“" .. (name or "It") .. "”"
						lost[#lost + 1] = other.discriminator == "done" and called .. " has changed since it was cut: not moved." or called .. " no longer exists."
						ask(i + 1)
					end)
				end
				if verb ~= "copy" or not captured_file_contents then return find_changed() end
				-- What was captured of a file can be pasted also after it went away, as a draft does once it was pasted into a folder.
				captured_file_contents.read_captured_files(function(captured_files)
					local captured = captured_files and captured_files[o.key(place)]
					local shown_content = captured and captured.shown_content
					if not shown_content then return find_changed() end
					found[#found + 1] = { address = place, versioned_address = place, type_name = "files.file.File", name = shown_content.shown_file_name, value = {}, can = {} }
					ask(i + 1)
				end)
			end)
		end
		ask(1)
	end


	local pasting = { unpack = unpack, pack = pack, download = fetch and download or nil, cut_state = cutting, stop_copying = stop_copying, create_file = add, copy = copy, move = move, insert_transferred_items = put_things, put_list = put_list } --: is(pasting, Pasting)
	return pasting
end

return M
