-- Cards as files in a folder, one for each, as vdirsyncer, khal and khard have them.
--
--   in_folder({ folder, ending, remove_all }) -> card.Cards. ending: ".ics" or ".vcf"; others are left alone. remove_all: removes the folder itself, or nil if that can't be
local card = require("cards.card")
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")

--: Options = { folder = folders.Folder, ending = String, remove_all = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }

-- A place whose file was replaced isn't the one that was told any more, so it's looked for again, and only removed with the text that is known.
local function remove_again(folder, name, text)
	--: is(folder, folders.Folder)
	--: is(name, String)
	--: is(text, String)
	return function(told)
		--: is(told, results.Told(results.Nothing))
		local steps = results.steps()
		steps.now(folders.find(folder, name, function(found)
			if found.is ~= "done" then return told(found) end
			local entry = found.value
			if entry.is ~= "file" then return told(results.failed(name .. " was changed since")) end
			steps.now(entry.file.read(function(read)
				if read.is ~= "done" then return told(read) end
				local remove = entry.remove
				if read.value == text and remove then steps.now(remove(told)) else told(results.failed(name .. " was changed since")) end
			end))
		end))
		return steps.running
	end
end
--: is_function(remove_again, { folders.Folder, String, String }, { Function({ results.Told(results.Nothing) }, { results.Running }) })

local function make(folder, placed, file, text, remove)
	--: is(folder, folders.Folder)
	--: is(placed, folders.PlacedFile)
	--: is(file, files.File)
	--: is(text, String)
	--: is(remove, Optional(Function({ results.Told(results.Nothing) }, { results.Running })))
	local replace = file.replace
	return { key = placed.name, text = text, replace = replace and function(new, told)
		return replace(new, function(result) if result.is == "done" then told(results.done(make(folder, placed, result.value, new, remove and remove_again(folder, placed.name, new)))) else told(result) end end)
	end, remove = remove }
end
--: is_function(make, { folders.Folder, folders.PlacedFile, files.File, String, Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }, { card.Card })

local function in_folder(options)
	--: is(options, Options)
	local folder, ending = options.folder, options.ending
	local add_file = folder.add_file
	return { list = function(_, told)
		local steps, all = results.steps(), {}
		--: is(all, List(card.Card))
		steps.now(results.list_all(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local left = {}
			--: is(left, List(folders.PlacedFile))
			for _, one in ipairs(listed.value) do if one.is == "file" then if one.name:sub(-#ending):lower() == ending and one.name:sub(1, 1) ~= "." then left[#left + 1] = one end else continue end end
			local function go_on()
				local placed = left[#left]
				if not placed then return told(results.done(all)) end
				if steps.is_stopped() then return told({ is = "stopped" }) end
				steps.now(placed.file.read(function(read)
					if read.is ~= "done" then return told(read) end
					left[#left] = nil
					all[#all + 1] = make(folder, placed, placed.file, read.value, placed.remove)
					go_on()
				end))
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
		return steps.running
	end, add = add_file and function(new, told)
		return add_file({ name = new.uid:gsub("[^%w@._-]", "-"):gsub("^%.", "-"):sub(1, 200) .. ending, content = new.text }, function(result)
			if result.is == "done" then told(results.done(make(folder, result.value, result.value.file, new.text, result.value.remove))) else told(result) end
		end)
	end, remove_all = options.remove_all }
end
--: is_function(in_folder, { Options }, { card.Cards })

return in_folder
