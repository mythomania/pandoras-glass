-- Cards as files in a folder, one for each, as vdirsyncer, khal and khard have them.
--
--   in_folder({ tools, folder, ending, remove_all }) -> card.Cards. ending: ".ics" or ".vcf"; others are left alone. remove_all: removes the folder itself, or nil if that can't be
local card = require("icalendar_vcard.card")
local changes = require("search.change_detection")
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")

--: Tools = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Tools, results.EventLoop)
--: Options = { tools = Tools, folder = folders.Folder, ending = String, remove_all = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })) }

local function make(tools, placed, file, text)
	--: is(tools, results.EventLoop)
	--: is(placed, folders.FileEntry)
	--: is(file, files.File)
	--: is(text, String)
	--: returns(card.Card)
	local replace, remove, is_replaced = file.replace, placed.remove, false
	return { key = placed.name, text = text, replace = replace and function(new, told)
		return replace(new, function(result)
			if result.discriminator ~= "done" then return told(result) end
			is_replaced = true
			told(results.success(make(tools, placed, result.value, new)))
		end)
	end, remove = remove and function(told)
		-- The place goes on with what was made of its file, but this card is the text it was read with.
		if is_replaced then return results.deliver_later(tools, told, results.failed(placed.name .. " has changed since it was loaded")) end
		return remove(told)
	end }
end

local function in_folder(options)
	--: is(options, Options)
	--: returns(card.Cards)
	local tools, folder, ending = options.tools, options.folder, options.ending
	local add_file = folder.add_file
	local function is_card(name)
		--: is(name, String)
		--: returns(Boolean)
		return name:sub(-#ending):lower() == ending and name:sub(1, 1) ~= "."
	end
	local function list_changes(known, told)
		--: is(known, changes.PreviousState); is(told, results.ResultCallback(changes.ChangeSet(card.Card)))
		--: returns(results.Operation)
		local steps, new = results.create_operation_sequence(), changes.create_empty_change_set(true)
		--: is(new, changes.ChangeSet(card.Card))
		steps.set_current_operation(results.list_all_ignoring_data_losses(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.discriminator ~= "done" then return told(listed) end
			local all, there, left, at = {}, {}, {}, 0
			--: is(all, Map(String, folders.FileEntry)); is(there, List(changes.StampedKey)); is(left, List(changes.StampedKey))
			for _, one in ipairs(listed.value) do if one.discriminator == "file" then if is_card(one.name) then
				all[one.name] = one
				there[#there + 1] = { key = one.name, stamp = changes.stamp_from_file(one.file, tools.now_unix_seconds()) }
			end else continue end end
			local function go_on()
				--: returns()
				at = at + 1
				local one = left[at]
				local placed = one and all[one.key]
				if not placed or not one then return told(results.success(new)) end
				if steps.is_canceled() then return told({ discriminator = "stopped" }) end
				steps.set_current_operation(placed.file.read(function(read)
					if read.discriminator ~= "done" then return told(read) end
					new.changed_items[#new.changed_items + 1] = { key = placed.name, stamp = one.stamp, item = make(tools, placed, placed.file, read.value) }
					go_on()
				end))
			end
			steps.set_current_operation(changes.compare_stamps(known, there, told, function(same, others)
				new.unchanged_keys, left = same, others
				go_on()
			end))
		end))
		return steps.operation
	end
	return { list_changes = list_changes, list = function(_, told)
		return list_changes(changes.create_empty_previous_state(tools), function(new)
			if new.discriminator ~= "done" then return told(new) end
			local all = {}
			--: is(all, List(card.Card))
			for _, one in ipairs(new.value.changed_items) do all[#all + 1] = one.item end
			told(results.success(all))
		end)
	end, find_one = function(key, told)
		if not is_card(key) then return results.deliver_later(tools, told, results.success(nil)) end
		local steps = results.create_operation_sequence()
		steps.set_current_operation(folder.find_entry_by_name(key, function(found)
			if found.discriminator ~= "done" then return told(found) end
			local placed = found.value
			if not placed or placed.discriminator ~= "file" then return told(results.success(nil)) end
			steps.set_current_operation(placed.file.read(function(read) if read.discriminator == "done" then told(results.success(make(tools, placed, placed.file, read.value))) else told(read) end end))
		end))
		return steps.operation
	end, add_card = add_file and function(new, told)
		return add_file({ name = new.uid:gsub("[^%w@._-]", "-"):gsub("^%.", "-"):sub(1, 200) .. ending, content = new.text }, function(result)
			if result.discriminator == "done" then told(results.success(make(tools, result.value, result.value.file, new.text))) else told(result) end
		end)
	end, remove_all = options.remove_all }
end

return in_folder
