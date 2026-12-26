-- Changes things, each so that it can be taken back, and says what a person can do with a thing: what the functions of its interface can do, as far as somebody has said that people want it.
--
--   doing.new(options) -> Doing. options:
--     is_wanted(name): whether people want that function of an interface
--     bin(path, told): for what is at that path: told(where it goes, where what is known about it goes, "", top), or told(nil, nil, why, ""). top: the paths there begin below it. path_of(at): where something is on the disk, or nil
--     moved(from, to, name): something has another address now. changed(folder_at): there is something else in it. date_text(): now, here: "2026-12-26T21:15:00"
--   Doing: each tells once: told(change), or told(nil, why). If only some of several could be done, the change is about these, and why says what went wrong
--     actions_of(things, told) -> what can be done with all of these; told(change, why) as above, for each time that one of them has done something. What a function takes is what the action needs; what the thing says itself is not asked for
--     move(things, folder_at, verb, told); copy(things, folder_at, told); remove(things, told)
--     add(name, content, folder_at, told): told(change, "", at)
--     again(data): the change that said this about itself in an earlier run of the program (way.Change's kept); nil: nobody here did
--     put_in_trash(at, content, told): this content, as if what is at that address had been removed with it: told(nil), or told(why)
--   Nothing is written over: what has a name that is taken gets a number. What is removed goes to the bin of the desktop (freedesktop.org, Trash 1.0), so nothing is gone
local described = require("web.described")
local http = require("web.http")
local invoking = require("actions.invoking")
local json = require("web.json")
local reaching = require("everything.reach")
local results = require("results")
local thing = require("everything.thing")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json
--: local Thing = thing.Thing
--: local Change = way.Change
--: Done = Function({ Optional(Change), String }, {})
--: Added = Function({ Optional(Change), String, String }, {})
--: Options = { reach = reaching.Reach, types = described.Types, is_wanted = Function({ String }, { Boolean }), bin = Function({ String, Function({ Optional(String), Optional(String), String, String }, {}) }, {}), path_of = Function({ String }, { Optional(String) }), moved = Function({ String, String, String }, {}), changed = Function({ String }, {}), date_text = Function({}, { String }) }
--: Doing = { actions_of = Function({ List(Thing), Done }, { List(invoking.Action) }), move = Function({ List(Thing), String, String, Done }, {}), copy = Function({ List(Thing), String, Done }, {}), remove = Function({ List(Thing), Done }, {}), add = Function({ String, String, String, Added }, {}), put_in_trash = Function({ String, String, Told }, {}), again = Function({ Json }, { Optional(Change) }) }
-- One thing that was moved: at: where it is by then.
-- is_back: it was put back again, of several of which another couldn't be.
--: Step = { folder_at = String, name = String, to_folder_at = String, to_name = String, is_back = Optional(Boolean) }
-- What the bin has to say of what was moved there: at: where that goes, by what the files are called.
--: Note = { at = String, texts = Map(String, String) }
--: Told = Function({ Optional(String) }, {})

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

	-- A thing is given by the address that also says which one it was, so it has to be looked at first.
	local function given_as(at, told)
		--: is(at, String)
		--: is(told, Function({ Optional(Json), String }, {}))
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

	local function relocate(folder_at, name, to_folder_at, to_name, told)
		--: is(folder_at, String); is(name, String); is(to_folder_at, String); is(to_name, String)
		--: is(told, Told)
		local at = thing.in_folder(reach, folder_at, name)
		given_as(to_folder_at, function(folder, why)
			if folder == nil then return told(why) end
			-- As it is by now.
			reach.find(at, function(found)
				if found.is ~= "done" then return told("“" .. name .. "” isn't there any more.") end
				reach.call(at, "move_to", object({ folder = folder, name = to_name }), function(moved)
					if moved.is ~= "done" then return why_not(to_folder_at, to_name, name .. ": " .. results.why(moved), told) end
					o.moved(at, thing.in_folder(reach, to_folder_at, to_name), to_name)
					o.changed(folder_at)
					o.changed(to_folder_at)
					told(nil)
				end)
			end)
		end)
	end
	--: is_function(relocate, { String, String, String, String, Told }, {})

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

	local function moves(text, steps, note)
		--: is(text, String)
		--: is(steps, List(Step))
		--: is(note, Optional(Note))
		return { text = text, brought = function(is_forth)
			local out = {} --: is(out, List(way.Brought))
			for _, one in ipairs(steps) do
				if is_forth and not one.is_back then out[#out + 1] = { folder_at = one.to_folder_at, name = one.to_name }
				elseif not is_forth and one.is_back then out[#out + 1] = { folder_at = one.folder_at, name = one.name } end
			end
			return out
		end, kept = function()
			local items, texts = {}, {} --: is(items, List(Json)); is(texts, Map(String, Json))
			for i, one in ipairs(steps) do items[i] = object({ folder_at = one.folder_at, name = one.name, to_folder_at = one.to_folder_at, to_name = one.to_name, is_back = one.is_back }) end
			for name, content in pairs(note and note.texts or {}) do texts[name] = content end
			return object({ is = "moves", text = text, steps = list(items), note = note and object({ at = note.at, texts = object(texts) }) or nil })
		end, back = function(told)
			in_turn(#steps, function(i, done)
				local one = steps[#steps + 1 - i]
				if not one or one.is_back then return done(nil) end
				relocate(one.to_folder_at, one.to_name, one.folder_at, one.name, function(why)
					if not why then one.is_back = true end
					done(why)
				end)
			end, function(why)
				-- What is known of a thing in the bin comes and goes with it. Without it nothing is lost, so nobody is told if that can't be done.
				if not why and note then for name in pairs(note.texts) do
					local at = thing.in_folder(reach, note.at, name)
					reach.find(at, function(there)
						if there.is ~= "done" then return end
						reach.call(at, "remove", nil, function() end)
					end)
				end end
				told(why)
			end)
		end, forth = function(told)
			if note then for name, content in pairs(note.texts) do reach.call(note.at, "add_file", object({ name = name, content = content }), function() end) end end
			in_turn(#steps, function(i, done)
				local one = steps[i]
				if not one or not one.is_back then return done(nil) end
				relocate(one.folder_at, one.name, one.to_folder_at, one.to_name, function(why)
					if not why then one.is_back = nil end
					done(why)
				end)
			end, function(why) told(why) end)
		end }
	end
	--: is_function(moves, { String, List(Step), Optional(Note) }, { Change })

	local function move(all, to_folder_at, verb, told)
		--: is(all, List(Thing)); is(to_folder_at, String); is(verb, String)
		--: is(told, Done)
		local steps, moved = {}, {}
		--: is(steps, List(Step)); is(moved, List(Thing))
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			local folder_at, name = thing.place_of(one.at)
			if not folder_at or not name then return done(one.name .. " isn't in a folder.") end
			-- It's there already.
			if is_same(folder_at, to_folder_at) then return done(nil) end
			free_name(to_folder_at, name, function(free, why)
				if not free then return done(why) end
				relocate(folder_at, name, to_folder_at, free, function(trouble)
					if trouble then return done(trouble) end
					steps[#steps + 1] = { folder_at = folder_at, name = name, to_folder_at = to_folder_at, to_name = free }
					moved[#moved + 1] = one
					done(nil)
				end)
			end)
		end, function(why) told(#steps > 0 and moves(called(verb, moved), steps, nil) or nil, why or "") end)
	end
	--: is_function(move, { List(Thing), String, String, Done }, {})

	-- What was put there goes to the bin when that is taken back.
	-- gone: the change that did that.
	local function added(text, folder_at, names, gone)
		--: is(text, String); is(folder_at, String)
		--: is(names, List(String)); is(gone, Optional(Change))
		return { text = text, brought = function(is_forth) return is_forth and all_in(folder_at, names) or {} end, kept = function()
			local items, last = {}, gone and gone.kept --: is(items, List(Json))
			for i, name in ipairs(names) do items[i] = name end
			return object({ is = "added", text = text, at = folder_at, names = list(items), gone = last and last() or nil })
		end, back = function(told)
			o.bin(o.path_of(folder_at) or "", function(bin_at, _, why)
				if not bin_at then return told(why) end
				local all = {} --: is(all, List(Thing))
				for i, name in ipairs(names) do all[i] = { at = thing.in_folder(reach, folder_at, name), type = "", name = name, value = {}, can = {} } end
				move(all, bin_at, "remove", function(change, trouble)
					gone = change
					told(not change and trouble or nil)
				end)
			end)
		end, forth = function(told)
			if gone then return gone.back(told) end
			told("It isn't there any more.")
		end }
	end
	--: is_function(added, { String, String, List(String), Optional(Change) }, { Change })

	local function add(name, content, folder_at, told)
		--: is(name, String); is(content, String); is(folder_at, String)
		--: is(told, Added)
		free_name(folder_at, name, function(free, why)
			if not free then return told(nil, why, "") end
			reach.call(folder_at, "add_file", object({ name = free, content = content }), function(result)
				if result.is ~= "done" then return told(nil, results.why(result), "") end
				o.changed(folder_at)
				told(added("add “" .. free .. "”", folder_at, { free }, nil), "", thing.in_folder(reach, folder_at, free))
			end)
		end)
	end
	--: is_function(add, { String, String, String, Added }, {})

	local function copy(all, folder_at, told)
		--: is(all, List(Thing)); is(folder_at, String)
		--: is(told, Done)
		local names = {} --: is(names, List(String))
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
					done(nil)
				end)
			end)
		end, function(why) told(#names > 0 and added(called("copy", all), folder_at, names, nil) or nil, why or "") end)
	end
	--: is_function(copy, { List(Thing), String, Done }, {})

	local function info_of(at, name, top)
		--: is(at, String); is(name, String); is(top, String)
		local path = o.path_of(at) or name
		if top ~= "" and path:sub(1, #top + 1) == top .. "/" then path = path:sub(#top + 2) end
		return "[Trash Info]\nPath=" .. path:gsub("[^%w%-%._~/]", function(c)
			--: is(c, String)
			return ("%%%02X"):format(c:byte() or 0)
		end) .. "\nDeletionDate=" .. o.date_text() .. "\n"
	end
	--: is_function(info_of, { String, String, String }, { String })

	local function put_in_trash(at, content, told)
		--: is(at, String); is(content, String)
		--: is(told, Told)
		local _, name = thing.place_of(at)
		if not name then return told("Only what is in a folder can go to the trash.") end
		o.bin(o.path_of(at) or "", function(bin_at, info_at, why, top)
			if not bin_at or not info_at then return told(why) end
			free_name(bin_at, name, function(free, trouble)
				if not free then return told(trouble) end
				reach.call(info_at, "add_file", object({ name = free .. ".trashinfo", content = info_of(at, name, top) }), function(written)
					if written.is ~= "done" then return told(results.why(written)) end
					reach.call(bin_at, "add_file", object({ name = free, content = content }), function(put) told(put.is ~= "done" and results.why(put) or nil) end)
				end)
			end)
		end)
	end
	--: is_function(put_in_trash, { String, String, Told }, {})

	local function remove(all, told)
		--: is(all, List(Thing))
		--: is(told, Done)
		local first = all[1]
		o.bin(first and o.path_of(first.at) or "", function(bin_at, info_at, why, top)
			if not bin_at or not info_at then return told(nil, why) end
			local steps, moved, said = {}, {}, {}
			--: is(steps, List(Step)); is(moved, List(Thing)); is(said, Map(String, String))
			in_turn(#all, function(i, done)
				local one = all[i]
				if not one then return done(nil) end
				local folder_at, name = thing.place_of(one.at)
				if not folder_at or not name then return done("Only what is in a folder can be removed.") end
				free_name(bin_at, name, function(free, trouble)
					if not free then return done(trouble) end
					-- The place is said first, so that nothing is ever in the bin that nobody knows the place of.
					local info = info_of(one.at, name, top)
					reach.call(info_at, "add_file", object({ name = free .. ".trashinfo", content = info }), function(written)
						if written.is ~= "done" then return done(results.why(written)) end
						said[free .. ".trashinfo"] = info
						relocate(folder_at, name, bin_at, free, function(problem)
							if problem then return done(problem) end
							steps[#steps + 1] = { folder_at = folder_at, name = name, to_folder_at = bin_at, to_name = free }
							moved[#moved + 1] = one
							done(nil)
						end)
					end)
				end)
			end, function(trouble)
				if #steps == 0 then return told(nil, trouble or "") end
				told(moves(called("move", moved) .. " to trash", steps, { at = info_at, texts = said }), trouble or "")
			end)
		end)
	end
	--: is_function(remove, { List(Thing), Done }, {})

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

	local function renamed(folder_at, old, new)
		--: is(folder_at, String); is(old, String); is(new, String)
		local function rename(from, to, told)
			--: is(from, String); is(to, String)
			--: is(told, Told)
			local at = thing.in_folder(reach, folder_at, from)
			reach.find(at, function(found)
				if found.is ~= "done" then return told("“" .. from .. "” isn't there any more.") end
				reach.call(at, "rename", to, function(result)
					if result.is ~= "done" then return why_not(folder_at, to, results.why(result), told) end
					o.moved(at, thing.in_folder(reach, folder_at, to), to)
					o.changed(folder_at)
					told(nil)
				end)
			end)
		end
		--: is_function(rename, { String, String, Told }, {})
		return { text = "rename “" .. old .. "”", brought = function(is_forth) return all_in(folder_at, { is_forth and new or old }) end, kept = function() return object({ is = "renamed", at = folder_at, old = old, new = new }) end,
			back = function(told) rename(new, old, function(why) told(why) end) end, forth = function(told) rename(old, new, function(why) told(why) end) end }
	end
	--: is_function(renamed, { String, String, String }, { Change })

	local function new_folder(at, name)
		--: is(at, String); is(name, String)
		return { text = "new folder “" .. name .. "”", brought = function(is_forth) return is_forth and all_in(at, { name }) or {} end, kept = function() return object({ is = "new folder", at = at, name = name }) end, back = function(told)
			local own = thing.in_folder(reach, at, name)
			reach.find(own, function(found)
				if found.is ~= "done" then return told("It isn't there any more.") end
				reach.call(own, "remove_if_empty", nil, function(result)
					o.changed(at)
					if result.is == "done" then return told(nil) end
					thing.list(reach, types, own, function(all) told(all and #all > 0 and "There is something in it." or results.why(result)) end)
				end)
			end)
		end, forth = function(told)
			reach.call(at, "add_folder", name, function(result)
				o.changed(at)
				told(result.is ~= "done" and results.why(result) or nil)
			end)
		end }
	end
	--: is_function(new_folder, { String, String }, { Change })

	local function again(data)
		--: is(data, Json)
		local f = values.fields(data)
		local kind = values.text(f.is)
		if kind == "moves" then
			local steps, note = {}, nil --: is(steps, List(Step)); is(note, Optional(Note))
			for i, one in ipairs(values.items(f.steps)) do
				local s = values.fields(one)
				steps[i] = { folder_at = values.text(s.folder_at), name = values.text(s.name), to_folder_at = values.text(s.to_folder_at), to_name = values.text(s.to_name), is_back = s.is_back == true or nil }
			end
			if f.note ~= nil then
				local n, texts = values.fields(f.note), {} --: is(texts, Map(String, String))
				for name, content in pairs(values.fields(n.texts)) do texts[name] = values.text(content) end
				note = { at = values.text(n.at), texts = texts }
			end
			return moves(values.text(f.text), steps, note)
		elseif kind == "added" then
			local names = {} --: is(names, List(String))
			for i, name in ipairs(values.items(f.names)) do names[i] = values.text(name) end
			return added(values.text(f.text), values.text(f.at), names, f.gone ~= nil and again(f.gone) or nil)
		elseif kind == "renamed" then return renamed(values.text(f.at), values.text(f.old), values.text(f.new))
		elseif kind == "new folder" then return new_folder(values.text(f.at), values.text(f.name)) end
		return nil
	end
	--: is_function(again, { Json }, { Optional(Change) })

	-- What is known of how to take something back, by the function's name.
	local function done(one, name, given, tell, finish)
		--: is(one, Thing); is(name, String); is(given, Json); is(tell, Done)
		--: is(finish, Function({}, {}))
		local folder_at, old = thing.place_of(one.at)
		if name == "rename" and folder_at and old and type(given) == "string" then
			o.moved(one.at, thing.in_folder(reach, folder_at, given), given)
			o.changed(folder_at)
			tell(renamed(folder_at, old, given), "")
		elseif name == "add_folder" and type(given) == "string" then
			o.changed(one.at)
			tell(new_folder(one.at, given), "")
		else
			o.changed(folder_at or one.at)
		end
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
						reach.call(one.at, name, given, function(result)
							if result.is ~= "done" then return told(results.why(result)) end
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
