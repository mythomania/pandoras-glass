-- Cards as files in a folder, one for each, as vdirsyncer, khal and khard have them.
--
--   in_folder({ folder, ending, remove_all }) -> card.Cards. ending: ".ics" or ".vcf"; others are left alone. remove_all: removes the folder itself, or nil if that can't be
local card = require("cards.card")
local folders = require("folders.folder")
local results = require("results")

--: Options = { folder = folders.Folder, ending = String, remove_all = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }

local function make(file, text)
	--: is(file, folders.File)
	--: is(text, String)
	return { key = file.name, text = text, replace = function(new, told)
		return file.replace(new, function(result) if result.is == "done" then told(results.done(make(result.value, new))) else told(result) end end)
	end, remove = file.remove }
end
--: is_function(make, { folders.File, String }, { card.Card })

local function in_folder(options)
	--: is(options, Options)
	local folder, ending = options.folder, options.ending
	return { list = function(_, told)
		local steps, all = results.steps(), {}
		--: is(all, List(card.Card))
		steps.now(results.list_all(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local files = {}
			--: is(files, List(folders.File))
			for _, one in ipairs(listed.value) do if one.is == "file" then if one.name:sub(-#ending):lower() == ending and one.name:sub(1, 1) ~= "." then files[#files + 1] = one end else continue end end
			local function go_on()
				local file = files[#files]
				if not file then return told(results.done(all)) end
				if steps.is_stopped() then return told({ is = "stopped" }) end
				steps.now(file.read(function(read)
					if read.is ~= "done" then return told(read) end
					files[#files] = nil
					all[#all + 1] = make(file, read.value)
					go_on()
				end))
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
		return steps.running
	end, add = function(new, told)
		return folder.add_file({ name = new.uid:gsub("[^%w@._-]", "-"):gsub("^%.", "-"):sub(1, 200) .. ending, content = new.text }, function(result)
			if result.is == "done" then told(results.done(make(result.value, new.text))) else told(result) end
		end)
	end, remove_all = options.remove_all }
end
--: is_function(in_folder, { Options }, { card.Cards })

return in_folder
