-- Copies and moves between folders of different kinds, where at least one is on another machine (folders.remote): from this computer's disk there, from there here, and from one
-- server to another. Everything goes through this computer, piece by piece (folders.folder's add_copy and copy_folder), so it tells its progress and can be stopped.
--
--   files_between({ reach, folder, place }) -> transfer
--     folder(path): the folder on this computer's disk. place(address, told): everything.opener's open_place, with the address alone
--   transfer(one, folder_at, name, takes, told) -> Running, or nil if neither is on another machine
--     as everything.files_here's: `one` gets to the folder at folder_at with this name. takes: the original is removed after all of it is there
--     A folder is called NAME.part there until all of it is there. told(why, losses, unfinished) as everything.doing's Copied
local addresses = require("folders.remote_address")
local disk = require("everything.disk")
local doing = require("everything.doing")
local folders = require("folders.folder")
local reaching = require("everything.reach")
local results = require("results")
local thing = require("everything.thing")

--: Options = { reach = reaching.Reach, folder = Function({ String }, { folders.Folder }), place = Function({ String, results.Told(folders.Folder) }, { results.Running }) }
--: Transfer = Function({ thing.Thing, String, String, Boolean, doing.Copied }, { Optional(results.Running) })
-- A folder and the names from it to what is meant. written: the address of that as people see it, for comparing; nil on the disk.
--: Side = { open = Function({ results.Told(folders.Folder) }, { results.Running }), names = List(String), written = Optional(String) }

return function(o)
	--: is(o, Options)
	local function side_of(at)
		--: is(at, String)
		local path, place = disk.path_of(at), disk.place_of(at)
		if path then
			local names = {} --: is(names, List(String))
			for name in path:gmatch("[^/]+") do names[#names + 1] = name end
			local side = { open = function(told)
				told(results.done(o.folder("/")))
				return { stop = function() end }
			end, names = names, written = nil } --: is(side, Side)
			return side, false
		end
		if not place then return nil, false end
		local read = addresses.read(place.address, true)
		local address = place.address
		local side = { open = function(told) return o.place(address, told) end, names = place.names, written = read and addresses.write(addresses.below(read, place.names)) or nil } --: is(side, Side)
		return side, true
	end
	--: is_function(side_of, { String }, { Optional(Side), Boolean })

	-- The entry at the end of the names; next_(nil, folder) for the opened folder itself. seen: what the last one was told by, or nil for any.
	local function find_below(steps, folder, names, seen, fail, next_)
		--: is(steps, results.Steps); is(folder, folders.Folder); is(names, List(String)); is(seen, Optional(String))
		--: is(fail, Function({ String }, {})); is(next_, Function({ Optional(folders.Entry), folders.Folder }, {}))
		local function go_on(from, i)
			--: is(from, folders.Folder); is(i, Number)
			local name = names[i]
			if not name then return next_(nil, from) end
			local is_last = not names[i + 1]
			steps.now(folders.find_seen(from, name, is_last and seen or nil, function(found)
				if found.is ~= "done" then return fail(results.why(found)) end
				local entry = found.value
				if is_last then return next_(entry, from) end
				if entry.is ~= "folder" then return fail("“" .. name .. "” isn't a folder.") end
				go_on(entry, i + 1)
			end))
		end
		--: is_function(go_on, { folders.Folder, Number }, {})
		go_on(folder, 1)
	end
	--: is_function(find_below, { results.Steps, folders.Folder, List(String), Optional(String), Function({ String }, {}), Function({ Optional(folders.Entry), folders.Folder }, {}) }, {})

	local function transfer(one, folder_at, name, takes, told)
		--: is(one, thing.Thing); is(folder_at, String); is(name, String); is(takes, Boolean); is(told, doing.Copied)
		local from, from_far = side_of(one.at)
		local to, to_far = side_of(thing.place(folder_at))
		if not from or not to or not (from_far or to_far) then return nil end
		local steps = results.steps_with_progress()
		local function fail(why)
			--: is(why, String)
			told(why, {}, nil)
		end
		--: is_function(fail, { String }, {})
		local here, there = from.written, to.written
		if here and there and (there .. "/"):sub(1, #here + 1) == here .. "/" then
			fail(takes and "A folder can't be moved into itself." or "A folder can't be copied into itself.")
			return steps.running
		end
		local seen = thing.told_by(one)
		local function follow(running)
			--: is(running, results.Running)
			local hear = running.follow_progress
			if hear then hear(steps.tell_progress) end
			steps.now(running)
		end
		--: is_function(follow, { results.Running }, {})
		steps.now(to.open(function(target_opened)
			if target_opened.is ~= "done" then return fail(results.why(target_opened)) end
			find_below(steps, target_opened.value, to.names, nil, fail, function(into, top)
				local target = top --: is(target, folders.Folder)
				if into then
					if into.is ~= "folder" then return fail("“" .. into.name .. "” isn't a folder.") end
					target = into
				end
				steps.now(from.open(function(source_opened)
					if source_opened.is ~= "done" then return fail(results.why(source_opened)) end
					find_below(steps, source_opened.value, from.names, seen ~= "" and seen or nil, fail, function(entry)
						if not entry or (entry.is ~= "file" and entry.is ~= "folder") then return fail(takes and "Only files and folders can be moved between these places." or "Only files and folders can be copied between these places.") end
						if entry.is == "file" then
							local place = { folder = target, name = name } --: is(place, folders.NewPlace)
							local function copied(result)
								--: is(result, results.Result(results.WithLosses(folders.PlacedFile)))
								if result.is ~= "done" then return fail(results.why(result)) end
								told(nil, result.value.losses, nil)
							end
							--: is(copied, results.Told(results.WithLosses(folders.PlacedFile)))
							return follow(takes and folders.move_by_copying(entry, place, copied) or folders.add_copy(entry.file, place, copied))
						end
						local part = name .. ".part"
						follow(folders.copy_folder(entry, { folder = target, name = part }, nil, function(copied)
							if copied.is ~= "done" then return told(results.why(copied), {}, part) end
							local rename = copied.value.value.rename
							if not rename then return told("It can't be renamed there.", {}, part) end
							steps.now(rename(name, function(renamed)
								if renamed.is ~= "done" then return told(results.why(renamed), {}, part) end
								local losses = copied.value.losses
								if not takes then return told(nil, losses, nil) end
								-- Only now that all of it is there under its name. If something was lost on the way, the original stays.
								if #losses > 0 then return told("“" .. one.name .. "” was copied, but not everything of it, so the original was kept.", losses, nil) end
								steps.now(folders.remove_with_contents(entry, function(removed)
									if removed.is ~= "done" then return told("“" .. one.name .. "” was copied, but the original wasn't removed: " .. results.why(removed), losses, nil) end
									told(nil, losses, nil)
								end))
							end))
						end))
					end)
				end))
			end)
		end))
		return steps.running
	end
	--: is(transfer, Transfer)
	return transfer
end
