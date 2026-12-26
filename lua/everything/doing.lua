-- Changes things in a way that can be undone, and lists the actions for a thing: the functions of its interface that are intended for users.
--
--   doing.new(options) -> Doing. options:
--     is_wanted(name): whether this function of an interface is offered to users
--     folder(path): the folder on disk. copy(entry, place, told): of folders.on_disk. trash: files.trash' Trash. path_of(at): the path on disk, or nil. folder_at(path): the address of a folder
--     moved(from, to, name): a thing has a new address. changed(folder_at): the content of a folder has changed. another(at): the thing there isn't the one that was displayed, so views have to check again
--   Doing: each function calls told once: told(change), or told(nil, why). If only some of several things could be changed, told(change, why) gets the change for those
--     actions_of(things, told) -> the actions that support all of these. told(change, why) is called after each action. The parameters of a function become the needs of its action, except those that are fields of the thing
--     move(things, folder_at, verb, told); copy(things, folder_at, told) -> a Running, folders with everything in them; remove(things, told)
--     add(name, content, folder_at, told): told(change, "", at)
--     again(data): restores a change from its `kept` (way.Change), after a restart; nil: it isn't from here
--     put_in_trash(at, content, told): moves this content to the trash, as if the thing at that address had been deleted with it. told(nil), or told(why)
--
--   Actions apply to the exact version that was displayed (Thing's `seen`, also for target folders), and fail if something else is there now. Copying is the exception: it uses the current content, since nothing can be lost.
--   Undo finds things by name. Moving back accepts a file that was edited since, but not a different folder. Undoing an addition fails if the item was changed since.
--   Nothing is overwritten: if a name is taken, a number is added. Removed things go to the system's trash.
local described = require("web.described")
local http = require("web.http")
local invoking = require("actions.invoking")
local json = require("web.json")
local reaching = require("everything.reach")
local folders = require("folders.folder")
local property = require("finding.property")
local results = require("results")
local thing = require("everything.thing")
local trashes = require("files.trash")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json
--: local Thing = thing.Thing
--: local Change = way.Change
--: local Told = trashes.Told
--: Done = Function({ Optional(Change), String }, {})
--: Added = Function({ Optional(Change), String, String }, {})
--: Options = { copy = Function({ OneOf(folders.PlacedFile, folders.Subfolder), folders.NewPlace, results.Told(results.WithLosses(results.Nothing)) }, { Optional(results.Running) }), folder = Function({ String }, { folders.Folder }), reach = reaching.Reach, types = described.Types, is_wanted = Function({ String }, { Boolean }), trash = trashes.Trash, path_of = Function({ String }, { Optional(String) }), folder_at = Function({ String }, { String }), moved = Function({ String, String, String }, {}), changed = Function({ String }, {}), another = Function({ String }, {}) }
--: Doing = { actions_of = Function({ List(Thing), Done }, { List(invoking.Action) }), move = Function({ List(Thing), String, String, Done }, {}), copy = Function({ List(Thing), String, Done }, { results.Running }), remove = Function({ List(Thing), Done }, {}), add = Function({ String, String, String, Added, Optional(List(property.Text)) }, {}), put_in_trash = Function({ String, String, Told }, {}), again = Function({ Json }, { Optional(Change) }) }
-- One thing that was moved, and where it is now.
-- is_back: it was already moved back when undoing the others failed. told_by: its version after the last move; nil: unknown.
--: Step = { folder_at = String, name = String, to_folder_at = String, to_name = String, is_back = Optional(Boolean), told_by = Optional(String) }
-- told(nil, told_by) or told(why)
--: Moved = Function({ Optional(String), Optional(String) }, {})

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

local function list(items)
	--: is(items, List(Json))
	return { is = "list", items = items }
end
--: is_function(list, { List(Json) }, { Json })

local function all_in(folder_at, names)
	--: is(folder_at, String); is(names, List(String))
	local out = {} --: is(out, List(way.Brought))
	for i, name in ipairs(names) do out[i] = { folder_at = folder_at, name = name } end
	return out
end
--: is_function(all_in, { String, List(String) }, { List(way.Brought) })

local function called(verb, things)
	--: is(verb, String)
	--: is(things, List(Thing))
	local first = things[1]
	return verb .. " " .. (first and #things == 1 and "“" .. first.name .. "”" or #things .. " items")
end
--: is_function(called, { String, List(Thing) }, { String })
M.called = called

function M.new(o)
	--: is(o, Options)
	local reach, types = o.reach, o.types

	-- The same folder can have several addresses.
	local function is_same(a, b)
		--: is(a, String); is(b, String)
		return a == b or (o.path_of(a) or a) == (o.path_of(b) or b)
	end
	--: is_function(is_same, { String, String }, { Boolean })

	-- Parameters need the address with the version. If a thing has none, it's looked up first.
	local function given_as(at, told)
		--: is(at, String)
		--: is(told, Function({ Optional(Json), String }, {}))
		if at:find("#", 1, true) then return told(object({ at = at }), "") end
		reach.find(at, function(found)
			if found.is ~= "done" then return told(nil, results.why(found)) end
			told(object({ at = found.value.at }), "")
		end)
	end
	--: is_function(given_as, { String, Function({ Optional(Json), String }, {}) }, {})

	-- A name that isn't taken there yet: "sea 2.jpg".
	-- is_folder: a dot in the name isn't an ending.
	local function free_name(folder_at, name, is_folder, told)
		--: is(folder_at, String); is(name, String); is(is_folder, Boolean)
		--: is(told, Function({ Optional(String), String }, {}))
		thing.list(reach, types, folder_at, function(all, why)
			if not all then return told(nil, why) end
			local taken = {} --: is(taken, Set(String))
			for _, one in ipairs(all) do taken[one.name] = true end
			local stem, ending = name:match("^(.+)(%.[^.]+)$")
			if is_folder or not stem or not ending then stem, ending = name, "" end
			local free, number = name, 1
			while taken[free] do
				number = number + 1
				free = stem .. " " .. number .. ending
			end
			told(free, "")
		end)
	end
	--: is_function(free_name, { String, String, Boolean, Function({ Optional(String), String }, {}) }, {})

	-- Why something couldn't be created there, in our own words if we can tell, as the system's message is generic. Nothing is ever overwritten (rename_to_free).
	local function why_not(folder_at, name, why, told)
		--: is(folder_at, String); is(name, String); is(why, String); is(told, Told)
		reach.find(thing.in_folder(reach, folder_at, name), function(there) told(there.is == "done" and "“" .. name .. "” already exists." or why) end)
	end
	--: is_function(why_not, { String, String, String, Told }, {})

	-- The thing that is at an address now, and the address with its version.
	local function look(at, told)
		--: is(at, String)
		--: is(told, Function({ Optional(Thing), String }, {}))
		reach.find(at, function(found)
			if found.is ~= "done" then return told(nil, results.why(found)) end
			local one = thing.read(types, found.value.type, found.value.value)
			if not one then return told(nil, "This type of item isn't supported.") end
			one.at, one.seen = thing.place(at), found.value.at
			told(one, "")
		end)
	end
	--: is_function(look, { String, Function({ Optional(Thing), String }, {}) }, {})

	-- Why an action on the displayed thing failed: `why`, or that something else is there now.
	local function why_with(seen, name, why, told)
		--: is(seen, String); is(name, String); is(why, String); is(told, Told)
		look(seen, function(same)
			if same then return told(why) end
			local at = thing.place(seen)
			reach.find(at, function(found)
				-- It can't be checked right now, for example without a connection.
				if found.is ~= "done" and found.is ~= "failed" then return told(why) end
				o.another(at)
				told(found.is == "done" and "“" .. name .. "” was changed or replaced in the meantime, so nothing was done. The current version is shown now."
					or "“" .. name .. "” no longer exists.")
			end)
		end)
	end
	--: is_function(why_with, { String, String, String, Told }, {})
	-- The same for a target folder.
	local function why_into(folder_at, why, told)
		--: is(folder_at, String); is(why, String); is(told, Told)
		local _, name = thing.place_of(thing.place(folder_at))
		if not name or not folder_at:find("#", 1, true) then return told(why) end
		why_with(folder_at, name, why, told)
	end
	--: is_function(why_into, { String, String, Told }, {})

	-- Finds something that was moved, added or renamed earlier, for undo: told(the address with its version), or told(nil, why). is_own: only if it hasn't changed since.
	local function find_again(folder_at, name, told_by, is_own, told)
		--: is(folder_at, String); is(name, String); is(told_by, Optional(String)); is(is_own, Boolean)
		--: is(told, Function({ Optional(String), String }, {}))
		look(thing.in_folder(reach, folder_at, name), function(one, _)
			if not one then return told(nil, "“" .. name .. "” no longer exists.") end
			local now = thing.told_by(one)
			if told_by and now and now ~= told_by then
				if thing.part(types, one, "folders.folder.Folder") then return told(nil, "“" .. name .. "” was replaced by another folder.") end
				if is_own then return told(nil, "“" .. name .. "” was changed in the meantime. To remove it, move it to the trash.") end
			end
			told(one.seen, "")
		end)
	end
	--: is_function(find_again, { String, String, Optional(String), Boolean, Function({ Optional(String), String }, {}) }, {})

	-- seen: the address with the version. The item is called `name` in the folder.
	local function relocate(seen, folder_at, name, to_folder_at, to_name, told)
		--: is(seen, String); is(folder_at, String); is(name, String); is(to_folder_at, String); is(to_name, String)
		--: is(told, Moved)
		local at, to_place = thing.in_folder(reach, folder_at, name), thing.place(to_folder_at)
		local function fail(why) told(why, nil) end
		--: is(fail, Told)
		local function moved_there()
			local to_at = thing.in_folder(reach, to_place, to_name)
			o.moved(at, to_at, to_name)
			o.changed(folder_at)
			o.changed(to_place)
			look(to_at, function(one) told(nil, one and thing.told_by(one)) end)
		end
		given_as(to_folder_at, function(folder, why)
			if folder == nil then return fail(why) end
			local function failed(trouble)
				--: is(trouble, String)
				why_not(to_place, to_name, name .. ": " .. trouble, function(taken)
					why_with(seen, name, taken or trouble, function(changed) why_into(to_folder_at, changed or trouble, fail) end)
				end)
			end
			--: is_function(failed, { String }, {})
			local from, to = o.path_of(at), o.path_of(to_place)
			if from and to and o.trash.is_in(from) then
				-- The trash uses paths, and compares told_by.
				return look(seen, function(one, trouble)
					if not one then return failed(trouble) end
					o.trash.put_back(from, to .. "/" .. to_name, thing.told_by(one), function(wrong)
						if wrong then return failed(wrong) end
						moved_there()
					end)
				end)
			end
			reach.call(seen, "move_to", object({ folder = folder, name = to_name }), function(moved)
				if moved.is ~= "done" then return failed(results.why(moved)) end
				moved_there()
			end)
		end)
	end
	--: is_function(relocate, { String, String, String, String, String, Moved }, {})

	-- told(where it is now), or told(nil, why). Its name in the trash can be different.
	local function throw_away(seen, folder_at, name, told)
		--: is(seen, String); is(folder_at, String); is(name, String)
		--: is(told, Function({ Optional(Step), String }, {}))
		local at = thing.in_folder(reach, folder_at, name)
		local path = o.path_of(at)
		if not path then return told(nil, "Only files and folders on this computer can be moved to the trash.") end
		local function fail(why)
			--: is(why, String)
			why_with(seen, name, why, function(trouble) told(nil, trouble or why) end)
		end
		--: is_function(fail, { String }, {})
		look(seen, function(one, trouble)
			if not one then return fail(trouble) end
			o.trash.put(path, thing.told_by(one), function(now, why)
				local place, to_name = (now or ""):match("^(.*)/([^/]+)$")
				if not place or not to_name then return fail(why) end
				local to_folder_at = o.folder_at(place)
				local to_at = thing.in_folder(reach, to_folder_at, to_name)
				o.moved(at, to_at, name)
				o.changed(folder_at)
				o.changed(to_folder_at)
				look(to_at, function(there) told({ folder_at = folder_at, name = name, to_folder_at = to_folder_at, to_name = to_name, told_by = there and thing.told_by(there) }, "") end)
			end)
		end)
	end
	--: is_function(throw_away, { String, String, String, Function({ Optional(Step), String }, {}) }, {})

	-- Sequentially: each(item, told), until one fails.
	local function in_turn(count, each, told)
		--: is(count, Number)
		--: is(each, Function({ Number, Told }, {}))
		--: is(told, Told)
		local function go_on(i)
			--: is(i, Number)
			if i > count then return told(nil) end
			each(i, function(why)
				if why then return told(why) end
				go_on(i + 1)
			end)
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end
	--: is_function(in_turn, { Number, Function({ Number, Told }, {}), Told }, {})

	local function moves(text, steps)
		--: is(text, String)
		--: is(steps, List(Step))
		return { text = text, brought = function(is_forth)
			local out = {} --: is(out, List(way.Brought))
			for _, one in ipairs(steps) do
				if is_forth and not one.is_back then out[#out + 1] = { folder_at = one.to_folder_at, name = one.to_name }
				elseif not is_forth and one.is_back then out[#out + 1] = { folder_at = one.folder_at, name = one.name } end
			end
			return out
		end, kept = function()
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(steps) do items[i] = object({ folder_at = one.folder_at, name = one.name, to_folder_at = one.to_folder_at, to_name = one.to_name, is_back = one.is_back, told_by = one.told_by }) end
			return object({ is = "moves", text = text, steps = list(items) })
		end, back = function(told)
			in_turn(#steps, function(i, done)
				local one = steps[#steps + 1 - i]
				if not one or one.is_back then return done(nil) end
				find_again(one.to_folder_at, one.to_name, one.told_by, false, function(seen, trouble)
					if not seen then return done(trouble) end
					relocate(seen, one.to_folder_at, one.to_name, one.folder_at, one.name, function(why, told_by)
						if not why then one.is_back, one.told_by = true, told_by end
						done(why)
					end)
				end)
			end, function(why) told(why) end)
		end, forth = function(told)
			in_turn(#steps, function(i, done)
				local one = steps[i]
				if not one or not one.is_back then return done(nil) end
				find_again(one.folder_at, one.name, one.told_by, false, function(seen, trouble)
					if not seen then return done(trouble) end
					if o.trash.is_in((o.path_of(one.to_folder_at) or "") .. "/" .. one.to_name) then
						return throw_away(seen, one.folder_at, one.name, function(again, why)
							if again then steps[i] = again end
							done(not again and why or nil)
						end)
					end
					relocate(seen, one.folder_at, one.name, one.to_folder_at, one.to_name, function(why, told_by)
						if not why then one.is_back, one.told_by = nil, told_by end
						done(why)
					end)
				end)
			end, function(why) told(why) end)
		end }
	end
	--: is_function(moves, { String, List(Step) }, { Change })

	local function move(all, to_folder_at, verb, told)
		--: is(all, List(Thing)); is(to_folder_at, String); is(verb, String)
		--: is(told, Done)
		local steps, moved, to_place = {}, {}, thing.place(to_folder_at)
		--: is(steps, List(Step)); is(moved, List(Thing))
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			local folder_at, name = thing.place_of(one.at)
			if not folder_at or not name then return done(one.name .. " isn't in a folder.") end
			if is_same(folder_at, to_place) then return done(nil) end
			free_name(to_place, name, thing.part(types, one, "folders.folder.Folder") ~= nil, function(free, why)
				if not free then return done(why) end
				relocate(one.seen, folder_at, name, to_folder_at, free, function(trouble, told_by)
					if trouble then return done(trouble) end
					steps[#steps + 1] = { folder_at = folder_at, name = name, to_folder_at = to_place, to_name = free, told_by = told_by }
					moved[#moved + 1] = one
					done(nil)
				end)
			end)
		end, function(why) told(#steps > 0 and moves(called(verb, moved), steps) or nil, why or "") end)
	end
	--: is_function(move, { List(Thing), String, String, Done }, {})

	local function remove(all, told)
		--: is(all, List(Thing))
		--: is(told, Done)
		local steps, moved = {}, {}
		--: is(steps, List(Step)); is(moved, List(Thing))
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			local folder_at, name = thing.place_of(one.at)
			if not folder_at or not name then return done("Only items in a folder can be moved to the trash.") end
			throw_away(one.seen, folder_at, name, function(step, why)
				if not step then return done(why) end
				steps[#steps + 1], moved[#moved + 1] = step, one
				done(nil)
			end)
		end, function(why) told(#steps > 0 and moves(called("move", moved) .. " to trash", steps) or nil, why or "") end)
	end
	--: is_function(remove, { List(Thing), Done }, {})

	-- Undo moves the added things to the trash.
	-- gone: the change that did so. told_by: the version of each when it was added; "": unknown.
	local function added(text, folder_at, names, told_by, gone)
		--: is(text, String); is(folder_at, String)
		--: is(names, List(String)); is(told_by, List(String)); is(gone, Optional(Change))
		return { text = text, brought = function(is_forth) return is_forth and all_in(folder_at, names) or {} end, kept = function()
			local items, last, marks = {}, gone and gone.kept, {} --: is(items, List(Json)); is(marks, List(Json))
			for i, name in ipairs(names) do items[i], marks[i] = name, told_by[i] or "" end
			return object({ is = "added", text = text, at = folder_at, names = list(items), told_by = list(marks), gone = last and last() or nil })
		end, back = function(told)
			local all = {} --: is(all, List(Thing))
			-- Check all of them first, so that either all or none are removed.
			in_turn(#names, function(i, done)
				local name = names[i] or ""
				find_again(folder_at, name, told_by[i] ~= "" and told_by[i] or nil, true, function(seen, why)
					if not seen then return done(why) end
					all[i] = { at = thing.place(seen), seen = seen, type = "", name = name, value = {}, can = {} }
					done(nil)
				end)
			end, function(why)
				if why then return told(why) end
				remove(all, function(change, trouble)
					gone = change
					told(not change and trouble or nil)
				end)
			end)
		end, forth = function(told)
			if gone then return gone.back(told) end
			told("It no longer exists.")
		end }
	end
	--: is_function(added, { String, String, List(String), List(String), Optional(Change) }, { Change })

	-- properties: for the new file; one that can't be kept there is left out.
	local function add(name, content, folder_at, told, properties)
		--: is(name, String); is(content, String); is(folder_at, String)
		--: is(told, Added); is(properties, Optional(List(property.Text)))
		local place = thing.place(folder_at)
		free_name(place, name, false, function(free, why)
			if not free then return told(nil, why, "") end
			reach.call(folder_at, "add_file", object({ name = free, content = content }), function(result)
				if result.is ~= "done" then return why_into(folder_at, results.why(result), function(trouble) told(nil, trouble or "", "") end) end
				o.changed(place)
				local at, all = thing.in_folder(reach, place, free), properties or {}
				look(at, function(new)
					-- Before its version is noted, which is another one after this.
					in_turn(#all, function(i, done)
						local one, file = all[i], new and thing.part(types, new, "files.file.File")
						if not one or not file or not file.can.set_property then return done(nil) end
						reach.call(file.at, "set_property", object({ is = "text", name = one.name, text = one.text }), function() done(nil) end)
					end, function()
						look(at, function(one) told(added("add “" .. free .. "”", place, { free }, { one and thing.told_by(one) or "" }, nil), "", at) end)
					end)
				end)
			end)
		end)
	end
	--: is_function(add, { String, String, String, Added, Optional(List(property.Text)) }, {})

	-- The content of an item that isn't on a disk of this computer, or goes to such a place.
	local function copy_content(one, folder_at, told)
		--: is(one, Thing); is(folder_at, String)
		--: is(told, Function({ Optional(String), Optional(String) }, {}))
		local file = thing.part(types, one, "files.file.File")
		if not file then return told("Only files can be copied between these places.", nil) end
		reach.call(file.at, "read", nil, function(read)
			local content = read.is == "done" and read.value.value or nil
			if type(content) ~= "string" then return told("Can't read the file.", nil) end
			add(one.name, content, folder_at, function(change, why, at)
				if not change then return told(why, nil) end
				local _, name = thing.place_of(at)
				told(nil, name or one.name)
			end)
		end)
	end
	--: is_function(copy_content, { Thing, String, Function({ Optional(String), Optional(String) }, {}) }, {})

	-- told(why, name): both if it was copied only partly.
	local function copy_one(steps, one, folder_at, told)
		--: is(steps, results.ProgressingSteps); is(one, Thing); is(folder_at, String)
		--: is(told, Function({ Optional(String), Optional(String) }, {}))
		local path, to = o.path_of(one.at), o.path_of(thing.place(folder_at))
		if not path or not to then return copy_content(one, folder_at, told) end
		local parent, name = path:match("^(.*)/([^/]+)/*$")
		if not parent or not name then return told("This folder can't be copied.", nil) end
		local seen = thing.told_by(one)
		steps.now(folders.find_seen(o.folder(parent == "" and "/" or parent), name, seen ~= "" and seen or nil, function(found)
			if found.is ~= "done" then return told(results.why(found), nil) end
			local entry = found.value
			if entry.is ~= "folder" and entry.is ~= "file" then return told("Only files and folders can be copied.", nil) end
			if entry.is == "folder" and ((to .. "/"):sub(1, #path + 1) == path .. "/") then return told("A folder can't be copied into itself.", nil) end
			free_name(thing.place(folder_at), one.name, entry.is == "folder", function(free, why)
				if not free then return told(why, nil) end
				local place = { folder = o.folder(to), name = free } --: is(place, folders.NewPlace)
				local function ended(is, why_not_all, losses)
					--: is(is, Boolean); is(why_not_all, String); is(losses, List(results.Loss))
					if is and #losses == 0 then return told(nil, free) end
					if is then
						local first = losses[1]
						return told((#losses == 1 and "1 thing" or #losses .. " things") .. " couldn't be copied: " .. (first and first.what .. " (" .. first.why .. ")" or ""), free)
					end
					-- What of it is there, so that it can be undone.
					local unfinished = free .. ".part"
					look(thing.in_folder(reach, thing.place(folder_at), unfinished), function(there) told(why_not_all, there and entry.is == "folder" and unfinished or nil) end)
				end
				--: is_function(ended, { Boolean, String, List(results.Loss) }, {})
				local running = o.copy(entry, place, function(copied) ended(copied.is == "done", copied.is ~= "done" and results.why(copied) or "", copied.is == "done" and copied.value.losses or {}) end)
				if not running then return told("Can't be copied.", nil) end
				local follow = running.follow_progress
				if follow then follow(steps.tell_progress) end
				steps.now(running)
			end)
		end))
	end
	--: is_function(copy_one, { results.ProgressingSteps, Thing, String, Function({ Optional(String), Optional(String) }, {}) }, {})

	local function copy(all, folder_at, told)
		--: is(all, List(Thing)); is(folder_at, String)
		--: is(told, Done)
		local steps, names, marks = results.steps_with_progress(), {}, {} --: is(names, List(String)); is(marks, List(String))
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			if steps.is_stopped() then return done("Copying was stopped.") end
			copy_one(steps, one, folder_at, function(why, name)
				local text = why and (steps.is_stopped() and "Copying was stopped." or one.name .. ": " .. why) or nil
				if not name then return done(text) end
				local place = thing.place(folder_at)
				o.changed(place)
				names[#names + 1] = name
				look(thing.in_folder(reach, place, name), function(there)
					marks[#names] = there and thing.told_by(there) or ""
					done(text)
				end)
			end)
		end, function(why)
			o.changed(thing.place(folder_at))
			told(#names > 0 and added(called("copy", all), thing.place(folder_at), names, marks, nil) or nil, why or "")
		end)
		return steps.running
	end
	--: is_function(copy, { List(Thing), String, Done }, { results.Running })

	local function put_in_trash(at, content, told)
		--: is(at, String); is(content, String)
		--: is(told, Told)
		local path = o.path_of(at)
		if not path then return told("Only files and folders on this computer can be moved to the trash.") end
		o.trash.add(path, content, told)
	end
	--: is_function(put_in_trash, { String, String, Told }, {})

	-- A function's parameters as the needs of an action; nil if there is one that the user can't be asked for.
	local function needs_of(takes, one)
		--: is(takes, Optional(described.Kind))
		--: is(one, Thing)
		local out = {} --: is(out, List(invoking.Param))
		if not takes then return out end
		if takes.is == "text" then return { { name = "", wants = "text" } } end
		if takes.is ~= "type" then return nil end
		local record = types[takes.name]
		if not record or record.is ~= "record" then return nil end
		if #record.functions > 0 then return { { name = "", wants = takes.name } } end
		for _, field in ipairs(record.fields) do
			local kind = field.kind
			if kind.is == "text" then
				if one.value[field.name] == nil then out[#out + 1] = { name = field.name, wants = "text" } end
			elseif kind.is == "type" then out[#out + 1] = { name = field.name, wants = kind.name }
			else return nil end
		end
		return out
	end
	--: is_function(needs_of, { Optional(described.Kind), Thing }, { Optional(List(invoking.Param)) })

	-- told_by: the version of the renamed thing, after the renaming or its undo; nil: unknown.
	local function renamed(folder_at, old, new, told_by)
		--: is(folder_at, String); is(old, String); is(new, String); is(told_by, Optional(String))
		local function rename(from, to, told)
			--: is(from, String); is(to, String)
			--: is(told, Told)
			local at, to_at = thing.in_folder(reach, folder_at, from), thing.in_folder(reach, folder_at, to)
			find_again(folder_at, from, told_by, false, function(seen, trouble)
				if not seen then return told(trouble) end
				reach.call(seen, "rename", to, function(result)
					if result.is ~= "done" then return why_not(folder_at, to, results.why(result), function(why) why_with(seen, from, why or "", told) end) end
					o.moved(at, to_at, to)
					o.changed(folder_at)
					look(to_at, function(one)
						told_by = one and thing.told_by(one)
						told(nil)
					end)
				end)
			end)
		end
		--: is_function(rename, { String, String, Told }, {})
		return { text = "rename “" .. old .. "”", brought = function(is_forth) return all_in(folder_at, { is_forth and new or old }) end, kept = function() return object({ is = "renamed", at = folder_at, old = old, new = new, told_by = told_by }) end,
			back = function(told) rename(new, old, function(why) told(why) end) end, forth = function(told) rename(old, new, function(why) told(why) end) end }
	end
	--: is_function(renamed, { String, String, String, Optional(String) }, { Change })

	local function new_folder(at, name, told_by)
		--: is(at, String); is(name, String); is(told_by, Optional(String))
		return { text = "create folder “" .. name .. "”", brought = function(is_forth) return is_forth and all_in(at, { name }) or {} end, kept = function() return object({ is = "new folder", at = at, name = name, told_by = told_by }) end, back = function(told)
			local own = thing.in_folder(reach, at, name)
			find_again(at, name, told_by, true, function(seen, trouble)
				if not seen then return told(trouble) end
				reach.call(seen, "remove_if_empty", nil, function(result)
					o.changed(at)
					if result.is == "done" then return told(nil) end
					thing.list(reach, types, own, function(all)
						if all and #all > 0 then return told("The folder isn't empty.") end
						why_with(seen, name, results.why(result), function(why) told(why) end)
					end)
				end)
			end)
		end, forth = function(told)
			reach.call(at, "add_folder", name, function(result)
				o.changed(at)
				if result.is ~= "done" then return told(results.why(result)) end
				look(thing.in_folder(reach, at, name), function(one)
					told_by = one and thing.told_by(one)
					told(nil)
				end)
			end)
		end }
	end
	--: is_function(new_folder, { String, String, Optional(String) }, { Change })

	local function again(data)
		--: is(data, Json)
		local f = values.fields(data)
		local kind = values.text(f.is)
		-- Earlier versions of the program didn't store it.
		local function told_by(value) return type(value) == "string" and value ~= "" and value or nil end
		--: is_function(told_by, { Optional(Json) }, { Optional(String) })
		if kind == "moves" then
			local steps = {} --: is(steps, List(Step))
			for i, one in ipairs(values.items(f.steps)) do
				local s = values.fields(one)
				steps[i] = { folder_at = values.text(s.folder_at), name = values.text(s.name), to_folder_at = values.text(s.to_folder_at), to_name = values.text(s.to_name), is_back = s.is_back == true or nil, told_by = told_by(s.told_by) }
			end
			return moves(values.text(f.text), steps)
		elseif kind == "added" then
			local names = {} --: is(names, List(String))
			for i, name in ipairs(values.items(f.names)) do names[i] = values.text(name) end
			local marks = {} --: is(marks, List(String))
			for i, one in ipairs(values.is_list(f.told_by) and values.items(f.told_by) or {}) do marks[i] = told_by(one) or "" end
			return added(values.text(f.text), values.text(f.at), names, marks, f.gone ~= nil and again(f.gone) or nil)
		elseif kind == "renamed" then return renamed(values.text(f.at), values.text(f.old), values.text(f.new), told_by(f.told_by))
		elseif kind == "new folder" then return new_folder(values.text(f.at), values.text(f.name), told_by(f.told_by)) end
		return nil
	end
	--: is_function(again, { Json }, { Optional(Change) })

	-- The change for a call, by the function's name, with undo if it's known how.
	local function done(one, name, given, tell, finish)
		--: is(one, Thing); is(name, String); is(given, Json); is(tell, Done)
		--: is(finish, Function({}, {}))
		local folder_at, old = thing.place_of(one.at)
		if name == "rename" and folder_at and old and type(given) == "string" then
			local to_at = thing.in_folder(reach, folder_at, given)
			o.moved(one.at, to_at, given)
			o.changed(folder_at)
			return look(to_at, function(now)
				tell(renamed(folder_at, old, given, now and thing.told_by(now)), "")
				finish()
			end)
		elseif name == "add_folder" and type(given) == "string" then
			o.changed(one.at)
			return look(thing.in_folder(reach, one.at, given), function(now)
				tell(new_folder(one.at, given, now and thing.told_by(now)), "")
				finish()
			end)
		end
		o.changed(folder_at or one.at)
		finish()
	end
	--: is_function(done, { Thing, String, Json, Done, Function({}, {}) }, {})

	local function actions_of(all, tell)
		--: is(all, List(Thing))
		--: is(tell, Done)
		local out, first = {}, all[1]
		--: is(out, List(invoking.Action))
		local record = first and thing.record(types, first)
		if not first or not record then return out end
		for _, can in ipairs(record.functions) do
			local name, is_wanted = can.name, o.is_wanted(can.name) and can.way == "called"
			for _, one in ipairs(all) do is_wanted = is_wanted and one.can[name] == true end
			local needs = is_wanted and needs_of(can.takes, first) or nil
			-- A name or other text can't apply to several things.
			if needs and #all > 1 then for _, need in ipairs(needs) do if need.wants == "text" then needs = nil break end end end
			if needs then
				local asked = needs
				out[#out + 1] = { id = name, needs = asked, run = function(args, context)
					local function finish(change, why)
						--: is(change, Optional(Change)); is(why, String)
						tell(change, why)
						context.finish()
					end
					--: is(finish, Done)
					local folder_at = args.folder
					if name == "move_to" and type(folder_at) == "string" then return move(all, folder_at, "move", finish) end
					in_turn(#all, function(i, told)
						local one = all[i]
						if not one then return told(nil) end
						local given = args[""]
						if #asked > 0 and given == nil then
							local fields = {} --: is(fields, Map(String, Json))
							for _, need in ipairs(asked) do fields[need.name] = args[need.name] end
							local takes = can.takes
							local type_ = takes and takes.is == "type" and types[takes.name] or nil
							if type_ and type_.is == "record" then
								for _, field in ipairs(type_.fields) do if fields[field.name] == nil then fields[field.name] = one.value[field.name] end end
							else fields = {} end
							given = object(fields)
						end
						reach.call(one.seen, name, given, function(result)
							if result.is ~= "done" then return why_with(one.seen, one.name, results.why(result), told) end
							done(one, name, given or "", tell, function() told(nil) end)
						end)
					end, function(why) finish(nil, why or "") end)
				end }
			end
		end
		return out
	end
	--: is_function(actions_of, { List(Thing), Done }, { List(invoking.Action) })

	return { actions_of = actions_of, move = move, copy = copy, remove = remove, add = add, put_in_trash = put_in_trash, again = again }
end
--: is_function(M.new, { Options }, { Doing })

return M
