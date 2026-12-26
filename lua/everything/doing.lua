-- Changes things, each so that it can be taken back, and says what a person can do with a thing: what the functions of its interface can do, as far as somebody has said that people want it.
--
--   doing.new(options) -> Doing. options:
--     is_wanted(name): whether people want that function of an interface
--     trash: files.trash' Trash. path_of(at): where something is on the disk, or nil. folder_at(path): the address of a folder there
--     moved(from, to, name): something has another address now. changed(folder_at): there is something else in it. another(at): what is there isn't what somebody saw, so whoever shows it has to look again
--   Doing: each tells once: told(change), or told(nil, why). If only some of several could be done, the change is about these, and why says what went wrong
--     actions_of(things, told) -> what can be done with all of these; told(change, why) as above, for each time that one of them has done something. What a function takes is what the action needs; what the thing says itself is not asked for
--     move(things, folder_at, verb, told); copy(things, folder_at, told); remove(things, told)
--     add(name, content, folder_at, told): told(change, "", at)
--     again(data): the change that said this about itself in an earlier run of the program (way.Change's kept); nil: nobody here did
--     put_in_trash(at, content, told): this content, as if what is at that address had been removed with it: told(nil), or told(why)
--   What is done with a thing is done to the one that was seen (Thing's `seen`, and so with the address of a folder that something is put into), or it fails and says so: never to another one that
--   has its place by then. Copying takes a file as it is by then, as nothing is lost by that. What is taken back is found by its name again: a file that was edited since is still that
--   file for whoever moved it, but another folder isn't that folder, and what was put there and changed since isn't thrown away.
--   Nothing is written over: what has a name that is taken gets a number. What is removed goes to the trash of the desktop, so nothing is gone
local described = require("web.described")
local http = require("web.http")
local invoking = require("actions.invoking")
local json = require("web.json")
local reaching = require("everything.reach")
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
--: Options = { reach = reaching.Reach, types = described.Types, is_wanted = Function({ String }, { Boolean }), trash = trashes.Trash, path_of = Function({ String }, { Optional(String) }), folder_at = Function({ String }, { String }), moved = Function({ String, String, String }, {}), changed = Function({ String }, {}), another = Function({ String }, {}) }
--: Doing = { actions_of = Function({ List(Thing), Done }, { List(invoking.Action) }), move = Function({ List(Thing), String, String, Done }, {}), copy = Function({ List(Thing), String, Done }, {}), remove = Function({ List(Thing), Done }, {}), add = Function({ String, String, String, Added }, {}), put_in_trash = Function({ String, String, Told }, {}), again = Function({ Json }, { Optional(Change) }) }
-- One thing that was moved: at: where it is by then.
-- is_back: it was put back again, of several of which another couldn't be. told_by: of what is there since it was moved the last time; nil: nobody knows.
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
	return verb .. " " .. (first and #things == 1 and "“" .. first.name .. "”" or #things .. " things")
end
--: is_function(called, { String, List(Thing) }, { String })
M.called = called

function M.new(o)
	--: is(o, Options)
	local reach, types = o.reach, o.types

	-- One place can be reached in several ways.
	local function is_same(a, b)
		--: is(a, String); is(b, String)
		return a == b or (o.path_of(a) or a) == (o.path_of(b) or b)
	end
	--: is_function(is_same, { String, String }, { Boolean })

	-- A thing is given by the address that also says which one it was. If nobody has seen it, it's looked at first.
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

	-- A name that nothing there has yet: "sea 2.jpg".
	local function free_name(folder_at, name, told)
		--: is(folder_at, String); is(name, String)
		--: is(told, Function({ Optional(String), String }, {}))
		thing.list(reach, types, folder_at, function(all, why)
			if not all then return told(nil, why) end
			local taken = {} --: is(taken, Set(String))
			for _, one in ipairs(all) do taken[one.name] = true end
			local stem, ending = name:match("^(.+)(%.[^.]+)$")
			if not stem or not ending then stem, ending = name, "" end
			local free, number = name, 1
			while taken[free] do
				number = number + 1
				free = stem .. " " .. number .. ending
			end
			told(free, "")
		end)
	end
	--: is_function(free_name, { String, String, Function({ Optional(String), String }, {}) }, {})

	-- Why something couldn't come to be there: said by what is seen, as the system only has a sentence of its own for it. Nothing is ever written over (rename_to_free).
	local function why_not(folder_at, name, why, told)
		--: is(folder_at, String); is(name, String); is(why, String); is(told, Told)
		reach.find(thing.in_folder(reach, folder_at, name), function(there) told(there.is == "done" and "There is something else called “" .. name .. "” by now." or why) end)
	end
	--: is_function(why_not, { String, String, String, Told }, {})

	-- What is at an address now, and the address that says which one that is.
	local function look(at, told)
		--: is(at, String)
		--: is(told, Function({ Optional(Thing), String }, {}))
		reach.find(at, function(found)
			if found.is ~= "done" then return told(nil, results.why(found)) end
			local one = thing.read(types, found.value.type, found.value.value)
			if not one then return told(nil, "It's nothing that is known here.") end
			one.at, one.seen = thing.place(at), found.value.at
			told(one, "")
		end)
	end
	--: is_function(look, { String, Function({ Optional(Thing), String }, {}) }, {})

	-- Why something couldn't be done with what was seen: `why`, unless it isn't that one any more.
	local function why_with(seen, name, why, told)
		--: is(seen, String); is(name, String); is(why, String); is(told, Told)
		look(seen, function(same)
			if same then return told(why) end
			local at = thing.place(seen)
			reach.find(at, function(found)
				-- Nothing is known of what can't be looked at now, such as while there is no connection.
				if found.is ~= "done" and found.is ~= "failed" then return told(why) end
				o.another(at)
				told(found.is == "done" and "“" .. name .. "” was changed or replaced by something else in the meantime, so nothing was done with it. What you see now is what is there."
					or "“" .. name .. "” isn't there any more.")
			end)
		end)
	end
	--: is_function(why_with, { String, String, String, Told }, {})
	-- The same with a folder that something should go into.
	local function why_into(folder_at, why, told)
		--: is(folder_at, String); is(why, String); is(told, Told)
		local _, name = thing.place_of(thing.place(folder_at))
		if not name or not folder_at:find("#", 1, true) then return told(why) end
		why_with(folder_at, name, why, told)
	end
	--: is_function(why_into, { String, String, Told }, {})

	-- What was moved, added or renamed earlier, to take that back: told(the address that says which one it is), or told(nil, why). is_own: only if nobody has changed it.
	local function find_again(folder_at, name, told_by, is_own, told)
		--: is(folder_at, String); is(name, String); is(told_by, Optional(String)); is(is_own, Boolean)
		--: is(told, Function({ Optional(String), String }, {}))
		look(thing.in_folder(reach, folder_at, name), function(one, _)
			if not one then return told(nil, "“" .. name .. "” isn't there any more.") end
			local now = thing.told_by(one)
			if told_by and now and now ~= told_by then
				if thing.part(types, one, "folders.folder.Folder") then return told(nil, "“" .. name .. "” is another folder by now.") end
				if is_own then return told(nil, "“" .. name .. "” was changed since. It can still be moved to the trash by itself.") end
			end
			told(one.seen, "")
		end)
	end
	--: is_function(find_again, { String, String, Optional(String), Boolean, Function({ Optional(String), String }, {}) }, {})

	-- seen: which one; that is what is called `name` in the folder.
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
				-- The trash goes by the path, and compares told_by.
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

	-- told(where it is by then), or told(nil, why). In the trash it can be called something else.
	local function throw_away(seen, folder_at, name, told)
		--: is(seen, String); is(folder_at, String); is(name, String)
		--: is(told, Function({ Optional(Step), String }, {}))
		local at = thing.in_folder(reach, folder_at, name)
		local path = o.path_of(at)
		if not path then return told(nil, "Only what is in a folder of this computer can go to the trash.") end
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

	-- One after the other: each(item, told), until one can't be done.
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
			-- It's there already.
			if is_same(folder_at, to_place) then return done(nil) end
			free_name(to_place, name, function(free, why)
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
			if not folder_at or not name then return done("Only what is in a folder can be removed.") end
			throw_away(one.seen, folder_at, name, function(step, why)
				if not step then return done(why) end
				steps[#steps + 1], moved[#moved + 1] = step, one
				done(nil)
			end)
		end, function(why) told(#steps > 0 and moves(called("move", moved) .. " to trash", steps) or nil, why or "") end)
	end
	--: is_function(remove, { List(Thing), Done }, {})

	-- What was put there goes to the trash when that is taken back.
	-- gone: the change that did that. told_by: of each, as it was when it was put there; "": nobody knows.
	local function added(text, folder_at, names, told_by, gone)
		--: is(text, String); is(folder_at, String)
		--: is(names, List(String)); is(told_by, List(String)); is(gone, Optional(Change))
		return { text = text, brought = function(is_forth) return is_forth and all_in(folder_at, names) or {} end, kept = function()
			local items, last, marks = {}, gone and gone.kept, {} --: is(items, List(Json)); is(marks, List(Json))
			for i, name in ipairs(names) do items[i], marks[i] = name, told_by[i] or "" end
			return object({ is = "added", text = text, at = folder_at, names = list(items), told_by = list(marks), gone = last and last() or nil })
		end, back = function(told)
			local all = {} --: is(all, List(Thing))
			-- All of them are looked at before anything is done, so that it's one or the other.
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
			told("It isn't there any more.")
		end }
	end
	--: is_function(added, { String, String, List(String), List(String), Optional(Change) }, { Change })

	local function add(name, content, folder_at, told)
		--: is(name, String); is(content, String); is(folder_at, String)
		--: is(told, Added)
		local place = thing.place(folder_at)
		free_name(place, name, function(free, why)
			if not free then return told(nil, why, "") end
			reach.call(folder_at, "add_file", object({ name = free, content = content }), function(result)
				if result.is ~= "done" then return why_into(folder_at, results.why(result), function(trouble) told(nil, trouble or "", "") end) end
				o.changed(place)
				local at = thing.in_folder(reach, place, free)
				look(at, function(one) told(added("add “" .. free .. "”", place, { free }, { one and thing.told_by(one) or "" }, nil), "", at) end)
			end)
		end)
	end
	--: is_function(add, { String, String, String, Added }, {})

	local function copy(all, folder_at, told)
		--: is(all, List(Thing)); is(folder_at, String)
		--: is(told, Done)
		local names, marks = {}, {} --: is(names, List(String)); is(marks, List(String))
		in_turn(#all, function(i, done)
			local one = all[i]
			local file = one and thing.part(types, one, "files.file.File")
			if not one or not file then return done((one and one.name or "") .. ": only files can be copied yet.") end
			reach.call(file.at, "read", nil, function(read)
				local content = read.is == "done" and read.value.value or nil
				if type(content) ~= "string" then return done(one.name .. ": it can't be read.") end
				add(one.name, content, folder_at, function(change, why, at)
					if not change then return done(why) end
					local _, name = thing.place_of(at)
					names[#names + 1] = name or one.name
					look(at, function(there)
						marks[#names] = there and thing.told_by(there) or ""
						done(nil)
					end)
				end)
			end)
		end, function(why) told(#names > 0 and added(called("copy", all), thing.place(folder_at), names, marks, nil) or nil, why or "") end)
	end
	--: is_function(copy, { List(Thing), String, Done }, {})

	local function put_in_trash(at, content, told)
		--: is(at, String); is(content, String)
		--: is(told, Told)
		local path = o.path_of(at)
		if not path then return told("Only what is in a folder of this computer can go to the trash.") end
		o.trash.add(path, content, told)
	end
	--: is_function(put_in_trash, { String, String, Told }, {})

	-- What a function takes, as what an action needs; nil if somebody would have to be asked for something that nobody can say by hand.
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

	-- told_by: of what has the new name, or the old one since it was taken back; nil: nobody knows.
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
		return { text = "new folder “" .. name .. "”", brought = function(is_forth) return is_forth and all_in(at, { name }) or {} end, kept = function() return object({ is = "new folder", at = at, name = name, told_by = told_by }) end, back = function(told)
			local own = thing.in_folder(reach, at, name)
			find_again(at, name, told_by, true, function(seen, trouble)
				if not seen then return told(trouble) end
				reach.call(seen, "remove_if_empty", nil, function(result)
					o.changed(at)
					if result.is == "done" then return told(nil) end
					thing.list(reach, types, own, function(all)
						if all and #all > 0 then return told("There is something in it.") end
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
		-- Earlier versions didn't keep it.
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

	-- What is known of how to take something back, by the function's name.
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
			-- A text is for one of them.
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
