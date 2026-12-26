-- Cards as files in a folder, one for each, as vdirsyncer, khal and khard have them.
--
--   in_folder({ tools, folder, ending, remove_all }) -> card.Cards. ending: ".ics" or ".vcf"; others are left alone. remove_all: removes the folder itself, or nil if that can't be
local card = require("cards.card")
local changes = require("finding.changes")
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, folder = folders.Folder, ending = String, remove_all = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }

local function make(tools, placed, file, text)
	--: is(tools, results.Tools)
	--: is(placed, folders.PlacedFile)
	--: is(file, files.File)
	--: is(text, String)
	local replace, remove, is_replaced = file.replace, placed.remove, false
	return { key = placed.name, text = text, replace = replace and function(new, told)
		return replace(new, function(result)
			if result.is ~= "done" then return told(result) end
			is_replaced = true
			told(results.done(make(tools, placed, result.value, new)))
		end)
	end, remove = remove and function(told)
		-- The place goes on with what was made of its file, but this card is the text it was read with.
		if is_replaced then return results.later(tools, told, results.failed(placed.name .. " was changed since")) end
		return remove(told)
	end }
end
--: is_function(make, { results.Tools, folders.PlacedFile, files.File, String }, { card.Card })

local function in_folder(options)
	--: is(options, Options)
	local tools, folder, ending = options.tools, options.folder, options.ending
	local add_file = folder.add_file
	local function is_card(name)
		--: is(name, String)
		return name:sub(-#ending):lower() == ending and name:sub(1, 1) ~= "."
	end
	local function list_changes(known, told)
		--: is(known, changes.Known); is(told, results.Told(changes.Changes(card.Card)))
		local steps, new = results.steps(), { token = "", is_all = true, same = {}, changed = {}, gone = {}, losses = {} }
		--: is(new, changes.Changes(card.Card))
		steps.now(results.list_all(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local left, stamps, at = {}, {}, 0
			--: is(left, List(folders.PlacedFile)); is(stamps, List(String))
			for _, one in ipairs(listed.value) do if one.is == "file" then if is_card(one.name) then
				local stamp = changes.stamp(one.file, tools.unix_time())
				if stamp ~= "" and stamp == known.stamp_of(one.name) then new.same[#new.same + 1] = one.name else left[#left + 1], stamps[#stamps + 1] = one, stamp end
			end else continue end end
			local function go_on()
				at = at + 1
				local placed, stamp = left[at], stamps[at] or ""
				if not placed then return told(results.done(new)) end
				if steps.is_stopped() then return told({ is = "stopped" }) end
				steps.now(placed.file.read(function(read)
					if read.is ~= "done" then return told(read) end
					new.changed[#new.changed + 1] = { key = placed.name, stamp = stamp, thing = make(tools, placed, placed.file, read.value) }
					go_on()
				end))
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
		return steps.running
	end
	--: is_function(list_changes, { changes.Known, results.Told(changes.Changes(card.Card)) }, { results.Running })
	return { list_changes = list_changes, list = function(_, told)
		return list_changes(changes.NOTHING, function(new)
			if new.is ~= "done" then return told(new) end
			local all = {}
			--: is(all, List(card.Card))
			for i, one in ipairs(new.value.changed) do all[i] = one.thing end
			told(results.done(all))
		end)
	end, find_one = function(key, told)
		if not is_card(key) then return results.later(tools, told, results.done(nil)) end
		local steps = results.steps()
		steps.now(folder.find_one(key, function(found)
			if found.is ~= "done" then return told(found) end
			local placed = found.value
			if not placed or placed.is ~= "file" then return told(results.done(nil)) end
			steps.now(placed.file.read(function(read) if read.is == "done" then told(results.done(make(tools, placed, placed.file, read.value))) else told(read) end end))
		end))
		return steps.running
	end, add = add_file and function(new, told)
		return add_file({ name = new.uid:gsub("[^%w@._-]", "-"):gsub("^%.", "-"):sub(1, 200) .. ending, content = new.text }, function(result)
			if result.is == "done" then told(results.done(make(tools, result.value, result.value.file, new.text))) else told(result) end
		end)
	end, remove_all = options.remove_all }
end
--: is_function(in_folder, { Options }, { card.Cards })

return in_folder
