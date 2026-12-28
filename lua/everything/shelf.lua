-- The shelf: a place to put things during a drag, and to drag them out of later. It's the part of the clipboard history that the person has put there, shown as a folder (everything.shelf_folder). docs/shelf.md
--
--   shelf.new(options) -> OnShelf; options:
--     history: the clipboard history. folder: everything.shelf_folder's. reach
--     things: everything.things_at's: what is at an address, for what is kept by an address that has no path (a row of a list, a web address)
--     place_of(path): whether it's on an encrypted or a removable disk. kind(path), size(path): of a file on the disk. read_file(path). lasts(path): "stays"; "unsure": another program can remove it at any time; "removed": this program unpacked it for others, and removes it later. is_in_trash(path)
--     copies(things): the copies in the history that these things are, or nothing if one isn't. offered_of(copy): what it gives on the clipboard. file_with(name, content) -> the address of a file with it, or nil
--     offer(things, verb): as everything.handed. say(text)
--     later(fn): when nobody waits for an answer of another program any more
--     keep(paths): these files and folders are on the shelf, so they're to be found again when another program moves them (everything.keeping); nil: nobody does that
--   OnShelf:
--     holds(at): whether what is dropped into the folder at this address goes on the shelf: the shelf, or the clipboard history
--     real(thing) -> the file or folder itself instead of its entry on the shelf; everything else stays as it is. real_at(at) -> its address: of the file or folder, or the one
--       that the entry was kept by

--     can_cut(thing): whether it's a file or folder on the shelf
--     offered(things, verb) -> what they give when they're copied, cut or dragged, and what dragging does ("move" or "copy"); or nil: they aren't on the shelf
--     take(given, told): what was dropped on it. told(change), or told(nil, why)
--     add(things, told): copies, and anything else by its address: a file or folder as what is at its path, the rest as a link to the address under the name it has now
--     actions_of(things, told, whole). whole(things, told): as of everything.many
--     handed(text, does): what was offered here as shelf.MARK is moved or copied now ("take": it was cut), and what is moved leaves the shelf. stays(thing): it's only copied, even if the others are moved. It's asked once for each after handed
--     moved(from, to, after): a file or folder has another path. after(path, from, to): as in everything.program
--   shelf.PLACE: the address of its folder. shelf.TITLE
local clipboard_shelves = require("clipboard.shelf")
local disk = require("everything.disk")
local doing = require("everything.doing")
local formats = require("clipboard.formats")
local handed = require("everything.handed")
local histories = require("clipboard.history")
local indexed = require("finding.indexed")
local invoking = require("actions.invoking")
local json = require("web.json")
local manys = require("everything.many")
local link_files = require("files.link_files")
local links = require("everything.links")
local naming = require("loose.naming")
local percent = require("web.percent")
local reaching = require("everything.reach")
local rules = require("clipboard.rules")
local selections = require("window.selections")
local shelf_folders = require("everything.shelf_folder")
local taking = require("loose.taking")
local thing = require("everything.thing")
local things_at = require("everything.things_at")

local M = {}

--: local Copy = clipboard_shelves.Copy
--: local Thing = thing.Thing
--: Options = { history = histories.History, folder = shelf_folders.ShelfFolder, reach = reaching.Reach, things = things_at.ThingsAt, place_of = Function({ String }, { indexed.Place }), kind = Function({ String }, { Optional(String) }), size = Function({ String }, { Number }), read_file = Function({ String }, { Optional(String), Optional(String) }), lasts = Function({ String }, { String }), is_in_trash = Function({ String }, { Boolean }),
--:   copies = Function({ List(Thing) }, { List(Copy) }), offered_of = Function({ Copy }, { selections.Offered }), file_with = Function({ String, String }, { Optional(String) }), offer = Function({ List(Thing), String }, { selections.Offered }), say = Function({ String }, {}), later = Function({ Function({}, {}) }, {}), keep = Optional(Function({ List(String) }, {})) }
--: Whole = Function({ List(Thing), Function({ List(Thing) }, {}) }, { Function({}, {}) })
--: OnShelf = { holds = Function({ String }, { Boolean }), real = Function({ Thing }, { Thing }), real_at = Function({ String }, { String }), can_cut = Function({ Thing }, { Boolean }), offered = Function({ List(Thing), String }, { Optional(selections.Offered), String }), take = Function({ selections.Given, doing.Done }, {}), add = Function({ List(Thing), doing.Done }, {}),
--:   actions_of = Function({ List(Thing), doing.Done, Whole }, { List(invoking.Action) }), handed = Function({ String, Optional(String) }, {}), stays = Function({ Thing }, { Boolean }), moved = Function({ String, String, Function({ String, String, String }, { Optional(String) }) }, {}) }
-- now: where it was moved to from the shelf. is_back: that was undone
--: Left = { copy = Copy, now = String, is_back = Boolean }

M.PLACE, M.TITLE = "shelf", "Shelf"
-- Offered together with things from the shelf.
M.MARK = "application/x-everything-shelf"
local HISTORY = "copies"
-- Larger files in temporary folders stay references (bytes).
local MOST_KEPT = 64 * 2 ^ 20
-- The history shows at most 300 things.
M.MOST = 150

function M.new(o)
	--: is(o, Options)
	local folder, history = o.folder, o.history
	local function keep(items)
		--: is(items, List(shelf_folders.Item))
		local keep_all, paths = o.keep, {} --: is(paths, List(String))
		for _, item in ipairs(items) do paths[#paths + 1] = item.path end
		if keep_all then keep_all(paths) end
	end
	--: is_function(keep, { List(shelf_folders.Item) }, {})

	-- The item that this address is or is in, and the rest of the address behind it.
	local function item_at(at)
		--: is(at, String)
		local name, rest = thing.place(at):match("^shelf/list/([^/]+)(.*)$")
		if not name or not rest then return nil, "" end
		return folder.item(percent.decoded(name)), rest
	end
	--: is_function(item_at, { String }, { Optional(shelf_folders.Item), String })
	local function real_at(at)
		--: is(at, String)
		local item, rest = item_at(at)
		local path, kept_at = item and item.path, item and item.at
		return path and disk.at_of(o.reach, path) .. rest or kept_at and kept_at .. rest or at
	end
	--: is_function(real_at, { String }, { String })
	local function real(one)
		--: is(one, Thing)
		local at = real_at(one.at)
		if at == one.at then return one end
		local _, name = thing.place_of(at)
		return { at = at, seen = at, type = one.type, name = name or one.name, value = one.value, can = one.can }
	end
	--: is_function(real, { Thing }, { Thing })
	-- Only if all of them are entries of the shelf itself.
	local function items_of(all)
		--: is(all, List(Thing))
		local out = {} --: is(out, List(shelf_folders.Item))
		for i, one in ipairs(all) do
			local item, rest = item_at(one.at)
			if not item or rest ~= "" then return {} end
			out[i] = item
		end
		return out
	end
	--: is_function(items_of, { List(Thing) }, { List(shelf_folders.Item) })
	local function called(count, name)
		--: is(count, Number); is(name, Optional(String))
		return count == 1 and name and "“" .. name .. "”" or count .. " items"
	end
	--: is_function(called, { Number, Optional(String) }, { String })

	-- One change for the undo of a window: these copies are on the shelf now, or not anymore.
	local function change_of(copies, is_on, name, told)
		--: is(copies, List(Copy)); is(is_on, Boolean); is(name, Optional(String)); is(told, doing.Done)
		local function set(is_so)
			--: is(is_so, Boolean)
			return function(hear)
				--: is(hear, Function({ Optional(String) }, {}))
				history.set_on_shelf(copies, is_so, function(why) hear(why) end)
			end
		end
		--: is_function(set, { Boolean }, { Function({ Function({ Optional(String) }, {}) }, {}) })
		local what = called(#copies, name or copies[1] and copies[1].name)
		told({ text = is_on and "put " .. what .. " on the shelf" or "remove " .. what .. " from the shelf", back = set(not is_on), forth = set(is_on) }, "")
	end
	--: is_function(change_of, { List(Copy), Boolean, Optional(String), doing.Done }, {})

	local function source_of(types, read, origin, place)
		--: is(types, List(String)); is(read, Function({ String, Function({ Optional(String) }, {}) }, {})); is(origin, String); is(place, Optional(indexed.Place))
		return { types = types, read = read, keeps = nil, origin = origin, program = nil, is_guess = false, is_encrypted = place ~= nil and place.is_encrypted == true, is_removable = place ~= nil and place.is_removable == true }
	end
	--: is_function(source_of, { List(String), Function({ String, Function({ Optional(String) }, {}) }, {}), String, Optional(indexed.Place) }, { histories.Source })
	local function whole_of(bytes_by_type)
		--: is(bytes_by_type, Map(String, String))
		return function(type_, give)
			--: is(type_, String); is(give, Function({ Optional(String) }, {}))
			give(bytes_by_type[type_])
		end
	end
	--: is_function(whole_of, { Map(String, String) }, { Function({ String, Function({ Optional(String) }, {}) }, {}) })
	local function reference(at)
		--: is(at, String)
		return json.write_any({ is = "object", fields = { verb = "copy", at = { is = "list", items = { at } } } })
	end
	--: is_function(reference, { String }, { String })
	--: Kept = Function({ Optional(Copy), Optional(String) }, {})
	local function put_path(path, origin, only_copies, at, told)
		--: is(path, String); is(origin, String); is(only_copies, Boolean); is(at, Optional(Number)); is(told, Kept)
		local name = path:match("([^/]+)/*$") or path
		local lasts = o.lasts(path)
		if lasts ~= "stays" and o.kind(path) == "file" and o.size(path) <= MOST_KEPT then
			local bytes, type_ = o.read_file(path), formats.of_name(name)
			if bytes and bytes ~= "" then return history.put(source_of({ type_ }, whole_of({ [type_] = bytes }), origin, o.place_of(path)), { name = name, title = name, only_copies = true, at = at }, told) end
		end
		if lasts == "removed" then return told(nil, "“" .. name .. "” is a folder or a large file in an archive. Extract it first.") end
		history.put(source_of({ handed.OWN }, whole_of({ [handed.OWN] = reference(disk.at_of(o.reach, path)) }), origin, o.place_of(path)), { name = name, title = name, only_copies = only_copies, at = at }, told)
	end
	--: is_function(put_path, { String, String, Boolean, Optional(Number), Kept }, {})
	-- An entry is written with the path that its file had then. One whose file was found elsewhere since (everything.keeping) is written anew, whenever that shows: a move
	-- can be learned of before anything here hears of moves.
	local function renew(items)
		--: is(items, List(shelf_folders.Item))
		keep(items)
		for _, item in ipairs(items) do
			local copy, path = item.copy, item.path
			if path and item.written ~= path and not o.is_in_trash(path) then
				put_path(path, copy.origin, copy.only_copies, copy.copied, function(new) if new and new.id ~= copy.id then history.erase({ copy }, function() end) end end)
			end
		end
	end
	--: is_function(renew, { List(shelf_folders.Item) }, {})
	folder.read(renew)
	folder.follow(function() renew(folder.items()) end)
	-- What has no path is kept as its address, under the name that it has now; name: the one that the caller knows, or "". It stays on the shelf when it's dragged out,
	-- as nothing moves it. An entry of a folder has no "/" in its name, so the division slash stands for one.
	local function put_address(at, name, told)
		--: is(at, String); is(name, String); is(told, Kept)
		o.things.find(at, function(found)
			if found.is == "gone" then return told(nil, "no longer there") end
			local called = ((name ~= "" and name or found.name):gsub("[/%z]", "∕"))
			if called == "" then called = "Item" end
			history.put(source_of({ handed.OWN }, whole_of({ [handed.OWN] = reference(at) }), rules.THIS, nil), { name = called, title = called, only_copies = true, at = nil }, told)
		end)
	end
	--: is_function(put_address, { String, String, Kept }, {})

	-- One after the other: each(i, told).
	local function put_all(count, each, name, told)
		--: is(count, Number); is(each, Function({ Number, Kept }, {})); is(name, Optional(String)); is(told, doing.Done)
		if #folder.items() + count > M.MOST then return told(nil, "The shelf holds up to " .. M.MOST .. " items. To keep more together, put their folder on it.") end
		local done, trouble = {}, nil --: is(done, List(Copy)); is(trouble, Optional(String))
		local function go_on(i)
			--: is(i, Number)
			if i <= count then
				return each(i, function(copy, why)
					if copy then done[#done + 1] = copy else trouble = trouble or why end
					go_on(i + 1)
				end)
			end
			if #done > 0 then change_of(done, true, name, told) end
			if trouble then told(nil, "Can't put it on the shelf: " .. trouble) end
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end
	--: is_function(put_all, { Number, Function({ Number, Kept }, {}), Optional(String), doing.Done }, {})
	-- names: what the things are called, as far as the caller knows, in the same order.
	local function add_addresses(addresses, names, told)
		--: is(addresses, List(String)); is(names, List(String)); is(told, doing.Done)
		if #addresses == 0 then return told(nil, "This can't be put on the shelf.") end
		local first = disk.path_of(thing.place(addresses[1] or ""))
		put_all(#addresses, function(i, hear)
			local at = thing.place(addresses[i] or "")
			local path = disk.path_of(at)
			if path then put_path(path, rules.THIS, false, nil, hear) else put_address(at, names[i] or "", hear) end
		end, first and first:match("([^/]+)/*$") or nil, told)
	end
	--: is_function(add_addresses, { List(String), List(String), doing.Done }, {})
	local function add(all, told)
		--: is(all, List(Thing)); is(told, doing.Done)
		local copies = o.copies(all)
		if #copies > 0 then
			return history.set_on_shelf(copies, true, function(why)
				if why then return told(nil, "Can't put it on the shelf: " .. why) end
				change_of(copies, true, copies[1] and copies[1].name, told)
			end)
		end
		local addresses, names = {}, {} --: is(addresses, List(String)); is(names, List(String))
		for i, one in ipairs(all) do addresses[i], names[i] = real_at(one.at), one.name end
		add_addresses(addresses, names, told)
	end
	--: is_function(add, { List(Thing), doing.Done }, {})

	-- The formats of a text that is dropped, besides the text.
	local RICH = { "text/html", "text/rtf", "application/rtf" }
	local function put_came(given, came, only_copies, told)
		--: is(given, selections.Given); is(came, taking.Came); is(only_copies, Boolean); is(told, Kept)
		local path, bytes, text, link, origin = came.path, came.bytes, came.text, came.link, rules.ANOTHER
		if path then return put_path(path, origin, only_copies, nil, told) end
		if bytes then
			local name = naming.of_bytes(came.name, came.from, came.type)
			local type_ = came.type or formats.of_name(name or "")
			local own = name or "Image" .. naming.ending(type_)
			return history.put(source_of({ type_ }, whole_of({ [type_] = bytes }), origin, nil), { name = own, title = came.title or own, only_copies = true, at = nil }, told)
		end
		if link then
			local name = link_files.name(link, came.title)
			return history.put(source_of({ formats.LINK, formats.TEXT }, whole_of({ [formats.LINK] = link_files.content(link), [formats.TEXT] = link }), origin, nil), { name = name, title = came.title or link, only_copies = true, at = nil }, told)
		end
		if not text then return told(nil, "it's empty") end
		local own, types = text, { came.type or formats.TEXT } --: is(types, List(String))
		if not came.type then for _, one in ipairs(RICH) do if given.types[one] then types[#types + 1] = one end end end
		history.put(source_of(types, function(type_, give) if type_ == types[1] then give(own) else given.read(type_, give) end end, origin, nil), { name = nil, title = nil, only_copies = true, at = nil }, told)
	end
	--: is_function(put_came, { selections.Given, taking.Came, Boolean, Kept }, {})
	local function take(given, told)
		--: is(given, selections.Given); is(told, doing.Done)
		if given.types[M.MARK] then
			-- It's there already.
			given.done()
			return
		end
		local many = manys.given(given.types)
		if many then
			given.done()
			local count = manys.count(many)
			return put_all(count, function(_, hear) hear(nil, "too many items") end, nil, told)
		end
		if given.types[handed.OWN] then
			return given.read(handed.OWN, function(text)
				local _, addresses = handed.read(text or "")
				-- What isn't a file is a copy in the history.
				local all = {} --: is(all, List(Thing))
				local has_loose = false
				for i, one in ipairs(addresses) do
					local at = thing.place(one)
					all[i] = { at = at, seen = one, type = "", name = "", value = {}, can = {} }
					has_loose = has_loose or not disk.path_of(at) and not at:find("^" .. HISTORY .. "/")
				end
				if not has_loose or not given.types["text/uri-list"] then
					given.done()
					return add(all, told)
				end
				-- What is in an archive has no path until it's unpacked for this. What no file can be made of is kept by its address.
				given.read("text/uri-list", function(list)
					given.done()
					local paths = taking.addresses(list or "")
					if #paths == 0 then return add(all, told) end
					-- Those among them that are neither files, nor in an archive, nor copies came with no path: they follow as one more part of the same step.
					local others = {} --: is(others, List(Thing))
					for _, one in ipairs(all) do if not disk.path_of(one.at) and not disk.inside_of(one.at) and not one.at:find("^" .. HISTORY .. "/") then others[#others + 1] = one end end
					put_all(#paths + #others, function(i, hear)
						local other = others[i - #paths]
						if other then put_address(other.at, other.name, hear) else put_path(paths[i] or "", rules.THIS, true, nil, hear) end
					end, (paths[1] or ""):match("([^/]+)/*$"), told)
				end)
			end)
		end
		local can_move = given.can_move
		local only_copies = not (can_move and can_move())
		-- What comes with a text is read after it, so the other program has to wait until then.
		local still = { types = given.types, read = given.read, take = given.take, done = function() end } --: is(still, selections.Given)
		taking.take(still, { is_there = function(path) return o.kind(path) ~= nil end, later = o.later }, function(came, why)
			if #came == 0 then
				given.done()
				return told(nil, why or "This can't be put on the shelf.")
			end
			put_all(#came, function(i, hear) put_came(given, came[i] or {}, only_copies, hear) end, #came == 1 and came[1] and (came[1].path or ""):match("([^/]+)/*$") or nil, function(change, trouble)
				given.done()
				told(change, trouble)
			end)
		end)
	end
	--: is_function(take, { selections.Given, doing.Done }, {})

	-- Things that are on their way from the shelf to another folder, by path.
	-- kept: of these, the ones that are only copied while others are moved.
	local leaving, kept, usual_now, left = {}, {}, "move", {} --: is(leaving, Set(String)); is(kept, Set(String)); is(usual_now, String); is(left, Map(String, Left))
	local function stays(one)
		--: is(one, Thing)
		local item = item_at(one.at)
		if item then return true end
		local path = disk.path_of(one.at)
		if not path or not kept[path] then return false end
		kept[path] = nil
		return true
	end
	--: is_function(stays, { Thing }, { Boolean })

	-- What only the shelf has, as files for other programs, which are made once one asks for them.
	local function files_of(items)
		--: is(items, List(shelf_folders.Item))
		local out = {} --: is(out, List(String))
		for _, item in ipairs(items) do
			local path, kept_at, first = item.path, item.at, item.copy.formats[1]
			local bytes = not path and not kept_at and (first and first.type ~= formats.TEXT and first.read(0, first.size) or item.copy.text) or nil
			-- Of what is kept by an address, another program gets the address if it's one of the web, and nothing otherwise.
			local address = path and percent.file(path) or kept_at and (links.is_web(kept_at) and kept_at or nil) or bytes and o.file_with(item.name, bytes) or nil
			out[#out + 1] = address
		end
		return table.concat(out, "\r\n") .. "\r\n"
	end
	--: is_function(files_of, { List(shelf_folders.Item) }, { String })
	local function offered(all, verb)
		--: is(all, List(Thing)); is(verb, String)
		local items = items_of(all)
		local first = items[1]
		if not first then return nil, "" end
		local reals, are_files, are_kept = {}, true, true --: is(reals, List(Thing)); is(are_files, Boolean); is(are_kept, Boolean)
		for i, one in ipairs(items) do
			reals[i] = real(all[i] or { at = "", seen = "", type = "", name = "", value = {}, can = {} })
			are_files = are_files and one.path ~= nil
			are_kept = are_kept and (one.path == nil or one.copy.only_copies)
		end
		local usual = are_kept and "copy" or "move"
		usual_now = usual
		local base = o.offer(reals, verb) --: is(base, selections.Offered)
		if not are_files then
			-- On the clipboard it's as if it had been copied where it comes from.
			local content = #items == 1 and o.offered_of(first.copy) or nil
			if content and verb == "copy" then return content, usual end
			local own, types = base, { handed.OWN } --: is(types, List(String))
			for _, one in ipairs(content and content.types or {}) do types[#types + 1] = one end
			if not content or not first.copy.text then types[#types + 1] = "text/uri-list" end
			base = { types = types, keeps = { "text/uri-list" }, write = function(mime, give)
				if mime == handed.OWN then return own.write(mime, give) end
				if mime == "text/uri-list" then return give(files_of(items)) end
				if content then return content.write(mime, give) end
				give(nil)
			end }
		end
		if verb == "copy" then return base, usual end
		local now, types = base, {} --: is(types, List(String))
		for i, one in ipairs(now.types) do types[i] = one end
		types[#types + 1] = M.MARK
		return { can_move = now.can_move and usual == "move", types = types, keeps = now.keeps, write = function(mime, give) if mime == M.MARK then give("") else now.write(mime, give) end end }, usual
	end
	--: is_function(offered, { List(Thing), String }, { Optional(selections.Offered), String })

	return { holds = function(at)
		local place = thing.place(at)
		return place == M.PLACE or place == HISTORY
	end, real = real, real_at = real_at, can_cut = function(one)
		local item, rest = item_at(one.at)
		return item ~= nil and rest == "" and item.path ~= nil
	end, offered = offered, take = take, add = add, stays = stays, handed = function(text, does)
		leaving, kept = {}, {}
		local verb, addresses = handed.read(text)
		if verb ~= "take" and does ~= "move" then return end
		-- If all are only copied by themselves, or they were cut, the person asked for moving them.
		if verb ~= "take" and usual_now == "move" then
			local moves = {} --: is(moves, Set(String))
			for _, one in ipairs(addresses) do moves[disk.path_of(thing.place(one)) or ""] = true end
			for _, item in ipairs(folder.items()) do if item.path and moves[item.path] and item.copy.only_copies then kept[item.path] = true end end
		end
		for _, one in ipairs(addresses) do
			local path = disk.path_of(thing.place(one))
			if path then leaving[path] = true end
		end
	end, moved = function(from, to, after)
		local before, again = left[to], left[from]
		if before and before.now == from and not before.is_back then
			-- The move was undone.
			before.is_back = true
			return history.set_on_shelf({ before.copy }, true, function() end)
		end
		if again and again.is_back and again.now == to then
			again.is_back = false
			return history.set_on_shelf({ again.copy }, false, function() end)
		end
		-- Read anew: a move that is learned of at a start (everything.keeping) can come before the shelf was read.
		folder.read(function(items)
			for _, item in ipairs(items) do
				local copy, path = item.copy, item.path
				path = item.written or path
				local now = path and after(path, from, to)
				-- What is in the trash counts as gone, and is there again after an undo.
				if not path or not now or o.is_in_trash(now) then continue end
				if leaving[path] and path == from then
					leaving[path] = nil
					left[from] = { copy = copy, now = to, is_back = false }
					history.set_on_shelf({ copy }, false, function() end)
				else
					put_path(now, copy.origin, copy.only_copies, copy.copied, function(new) if new and new.id ~= copy.id then history.erase({ copy }, function() end) end end)
				end
			end
		end)
	end, actions_of = function(all, told, whole)
		local out, first = {}, all[1] --: is(out, List(invoking.Action))
		if not first then return out end
		local items = items_of(all)
		if #items > 0 then
			out[1] = { id = "remove_from_shelf", needs = {}, run = function(_, context)
				local copies = {} --: is(copies, List(Copy))
				for i, one in ipairs(items) do copies[i] = one.copy end
				history.set_on_shelf(copies, false, function(why)
					if why then told(nil, "Can't remove it from the shelf: " .. why) else change_of(copies, false, items[1] and items[1].name, told) end
					context.finish()
				end)
			end }
			return out
		end
		if first.at == M.PLACE then
			local now = folder.items()
			if #now == 0 then return out end
			out[1] = { id = "clear_shelf", needs = {}, run = function(_, context)
				local copies = {} --: is(copies, List(Copy))
				for i, one in ipairs(now) do copies[i] = one.copy end
				history.set_on_shelf(copies, false, function(why)
					if why then told(nil, "Can't clear the shelf: " .. why) else change_of(copies, false, now[1] and now[1].name, told) end
					context.finish()
				end)
			end }
			return out
		end
		-- Anything has an address to be kept by; only the clipboard history itself, which is where the shelf's things are, isn't put on it.
		if first.at ~= HISTORY then
			out[1] = { id = "put_on_shelf", needs = {}, run = function(_, context)
				if manys.count(all) > M.MOST then
					told(nil, "The shelf holds up to " .. M.MOST .. " items. To keep more together, put their folder on it.")
					return context.finish()
				end
				whole(all, function(every) add(every, told) end)
				context.finish()
			end }
		end
		return out
	end }
end
--: is_function(M.new, { Options }, { OnShelf })

return M
