-- The shelf: a place to put things during a drag, and to drag them out of later. It's the part of the clipboard history that the person has put there, shown as a folder (pdog.shelf_folder). docs/shelf.md
--
--   shelf.new(options) -> OnShelf; options:
--     history: the clipboard history. folder: pdog.shelf_folder's. reach
--     things: pdog.address_resolution's: what is at an address, for what is kept by an address that has no path (a row of a list, a web address)
--     place_of(path): whether it's on an encrypted or a removable disk. kind(path), size(path): of a file on the disk. read_file(path). lasts(path): "stays"; "unsure": another program can remove it at any time; "removed": this program unpacked it for others, and removes it later. is_in_trash(path)
--     copies(things): the copies in the history that these things are, or nothing if one isn't. offered_of(copy): what it gives on the clipboard. file_with(name, content) -> the address of a file with it, or nil
--     offer(things, verb): as pdog.item_transfer. say(text)
--     later(fn): when nobody waits for an answer of another program any more
--     keep(paths): these files and folders are on the shelf, so they're to be found again when another program moves them (pdog.persistent_references); nil: nobody does that
--   OnShelf:
--     holds(at): whether what is dropped into the folder at this address goes on the shelf: the shelf, or the clipboard history
--     real(thing) -> the file or folder itself instead of its entry on the shelf; everything else stays as it is. real_at(at) -> its address: of the file or folder, or the one
--       that the entry was kept by

--     can_cut(thing): whether it's a file or folder on the shelf
--     offered(things, verb) -> what they give when they're copied, cut or dragged, and what dragging does ("move" or "copy"); or nil: they aren't on the shelf
--     take(given, told): what was dropped on it. told(change), or told(nil, why)
--     add(things, told): copies, and anything else by its address: a file or folder as what is at its path, the rest as a link to the address under the name it has now
--     actions_of(things, told, whole). whole(things, told): as of pdog.large_selection
--     handed(text, does): what was offered here as shelf.MARK is moved or copied now ("take": it was cut), and what is moved leaves the shelf. stays(thing): it's only copied, even if the others are moved. It's asked once for each after handed
--     moved(from, to, after): a file or folder has another path. after(path, from, to): as in pdog.program
--   shelf.PLACE: the address of its folder. shelf.TITLE
local clipboard_shelves = require("clipboard.clipboard_history_store")
local doing = require("pdog.undoable_actions")
local formats = require("clipboard.formats")
local handed = require("pdog.item_transfer")
local histories = require("clipboard.history")
local indexed = require("search.indexed_source")
local invoking = require("actions.action")
local json = require("web.json")
local manys = require("pdog.large_selection")
local link_files = require("files.internet_shortcuts")
local links = require("pdog.link_targets")
local naming = require("data_transfer.suggested_file_names")
local percent = require("web.percent_encoding")
local reaching = require("pdog.resource_client")
local rules = require("clipboard.rules")
local selections = require("window.data_exchange")
local shelf_folders = require("pdog.shelf_folder")
local taking = require("data_transfer.received_data")
local thing = require("pdog.resource")
local things_at = require("pdog.address_resolution")
--: local disk = require("pdog.disk")

local M = {}

--: local Copy = clipboard_shelves.Copy
--: local Thing = thing.Resource
--: Options = { history = histories.History, folder = shelf_folders.ShelfFolder, reach = reaching.ResourceClient, things = things_at.ThingsAt, place_of = Function({ String }, { indexed.StorageProperties }), kind = Function({ String }, { Optional(String) }), size = Function({ String }, { Number }), read_file = Function({ String }, { Optional(String), Optional(String) }), lasts = Function({ String }, { String }), is_in_trash = Function({ String }, { Boolean }),
--:   copies = Function({ List(Thing) }, { List(Copy) }), offered_of = Function({ Copy }, { selections.DataSource }), file_with = Function({ String, String }, { Optional(String) }), offer = Function({ List(Thing), String }, { selections.DataSource }), say = Function({ String }, {}), later = Function({ Function({}, {}) }, {}), keep = Optional(Function({ List(String) }, {})) }
--: is_data_type(Options)
--: Whole = Function({ List(Thing), Function({ List(Thing) }, {}) }, { Function({}, {}) })
--: OnShelf = { holds = Function({ String }, { Boolean }), real = Function({ Thing }, { Thing }), real_at = Function({ String }, { String }), can_cut = Function({ Thing }, { Boolean }), offered = Function({ List(Thing), String }, { Optional(selections.DataSource), String }), take = Function({ selections.DataOffer, doing.Done }, {}), add = Function({ List(Thing), doing.Done }, {}),
--:   actions_of = Function({ List(Thing), doing.Done, Whole }, { List(invoking.Action) }), handed = Function({ String, Optional(String) }, {}), stays = Function({ Thing }, { Boolean }), moved = Function({ String, String, Function({ String, String, String }, { Optional(String) }) }, {}) }
-- now: where it was moved to from the shelf. is_back: that was undone
--: Left = { copy = Copy, now = String, is_back = Boolean }

M.PLACE, M.TITLE = "shelf", "Shelf"
-- Offered together with things from the shelf.
M.MARK = "application/x-pdog-shelf"
local HISTORY = "copies"
-- Larger files in temporary folders stay references (bytes).
local MOST_KEPT = 64 * 2 ^ 20
-- The history shows at most 300 things.
M.MOST = 150

function M.new(disk_addresses, o)
	--: is(disk_addresses, disk.DiskAddresses); is(o, Options)
	--: returns(OnShelf)
	local folder, history = o.folder, o.history
	local function keep(items)
		--: is(items, List(shelf_folders.Item))
		--: returns()
		local keep_all, paths = o.keep, {} --: is(paths, List(String))
		for _, item in ipairs(items) do paths[#paths + 1] = item.path end
		if keep_all then keep_all(paths) end
	end

	-- The item that this address is or is in, and the rest of the address behind it.
	local function item_at(at)
		--: is(at, String)
		--: returns(Optional(shelf_folders.Item), String)
		local name, rest = thing.strip_version(at):match("^shelf/list/([^/]+)(.*)$")
		if not name or not rest then return nil, "" end
		return folder.item(percent.decode(name)), rest
	end
	local function real_at(at)
		--: is(at, String)
		--: returns(String)
		local item, rest = item_at(at)
		local path, kept_at = item and item.path, item and item.at
		return path and disk_addresses.entry_address_from_path(o.reach, path) .. rest or kept_at and kept_at .. rest or at
	end
	local function real(one)
		--: is(one, Thing)
		--: returns(Thing)
		local at = real_at(one.address)
		if at == one.address then return one end
		local _, name = thing.split_entry_address(at)
		return { address = at, versioned_address = at, type_name = one.type_name, name = name or one.name, value = one.value, can = one.can }
	end
	-- Only if all of them are entries of the shelf itself.
	local function items_of(all)
		--: is(all, List(Thing))
		--: returns(List(shelf_folders.Item))
		local out = {} --: is(out, List(shelf_folders.Item))
		for i, one in ipairs(all) do
			local item, rest = item_at(one.address)
			if not item or rest ~= "" then return {} end
			out[i] = item
		end
		return out
	end
	local function called(count, name)
		--: is(count, Number); is(name, Optional(String))
		--: returns(String)
		return count == 1 and name and "“" .. name .. "”" or count .. " items"
	end

	-- One change for the undo of a window: these copies are on the shelf now, or not anymore.
	local function change_of(copies, is_on, name, told)
		--: is(copies, List(Copy)); is(is_on, Boolean); is(name, Optional(String)); is(told, doing.Done)
		--: returns()
		local function set(is_so)
			--: is(is_so, Boolean)
			--: returns(Function({ Function({ Optional(String) }, {}) }, {}))
			return function(hear)
				--: is(hear, Function({ Optional(String) }, {}))
				history.set_on_shelf(copies, is_so, function(why) hear(why) end)
			end
		end
		local what = called(#copies, name or copies[1] and copies[1].name)
		told({ text = is_on and "put " .. what .. " on the shelf" or "remove " .. what .. " from the shelf", back = set(not is_on), forth = set(is_on) }, "")
	end

	local function source_of(types, read, origin, place)
		--: is(types, List(String)); is(read, Function({ String, Function({ Optional(String) }, {}) }, {})); is(origin, String); is(place, Optional(indexed.StorageProperties))
		--: returns(histories.Source)
		return { types = types, read = read, types_to_store = nil, origin = origin, program = nil, is_guess = false, is_encrypted = place ~= nil and place.is_encrypted == true, is_removable = place ~= nil and place.is_removable == true }
	end
	local function whole_of(bytes_by_type)
		--: is(bytes_by_type, Map(String, String))
		--: returns(Function({ String, Function({ Optional(String) }, {}) }, {}))
		return function(type_, give)
			--: is(type_, String); is(give, Function({ Optional(String) }, {}))
			give(bytes_by_type[type_])
		end
	end
	local function reference(at)
		--: is(at, String)
		--: returns(String)
		return json.serialize_surrogateescape({ discriminator = "object", fields = { verb = "copy", at = { discriminator = "list", items = { at } } } })
	end
	--: Kept = Function({ Optional(Copy), Optional(String) }, {})
	local function put_path(path, origin, only_copies, at, told)
		--: is(path, String); is(origin, String); is(only_copies, Boolean); is(at, Optional(Number)); is(told, Kept)
		--: returns()
		local name = path:match("([^/]+)/*$") or path
		local lasts = o.lasts(path)
		if lasts ~= "stays" and o.kind(path) == "file" and o.size(path) <= MOST_KEPT then
			local bytes, type_ = o.read_file(path), formats.of_name(name)
			if bytes and bytes ~= "" then return history.add_to_shelf(source_of({ type_ }, whole_of({ [type_] = bytes }), origin, o.place_of(path)), { name = name, title = name, only_copies = true, added_at_unix_seconds = at }, told) end
		end
		if lasts == "removed" then return told(nil, "“" .. name .. "” is a folder or a large file in an archive. Extract it first.") end
		history.add_to_shelf(source_of({ handed.OWN }, whole_of({ [handed.OWN] = reference(disk_addresses.entry_address_from_path(o.reach, path)) }), origin, o.place_of(path)), { name = name, title = name, only_copies = only_copies, added_at_unix_seconds = at }, told)
	end
	-- An entry is written with the path that its file had then. One whose file was found elsewhere since (pdog.persistent_references) is written anew, whenever that shows: a move
	-- can be learned of before anything here hears of moves.
	local function renew(items)
		--: is(items, List(shelf_folders.Item))
		--: returns()
		keep(items)
		for _, item in ipairs(items) do
			local copy, path = item.copy, item.path
			if path and item.written ~= path and not o.is_in_trash(path) then
				put_path(path, copy.origin, copy.only_copies, copy.copied_at_unix_seconds, function(new) if new and new.id ~= copy.id then history.erase({ copy }, function() end) end end)
			end
		end
	end
	folder.read(renew)
	folder.follow(function() renew(folder.items()) end)
	-- What has no path is kept as its address, under the name that it has now; name: the one that the caller knows, or "". It stays on the shelf when it's dragged out,
	-- as nothing moves it. An entry of a folder has no "/" in its name, so the division slash stands for one.
	local function put_address(at, name, told)
		--: is(at, String); is(name, String); is(told, Kept)
		--: returns()
		o.things.find(at, function(found)
			if found.discriminator == "gone" then return told(nil, "no longer there") end
			local called = ((name ~= "" and name or found.name):gsub("[/%z]", "∕"))
			if called == "" then called = "Item" end
			history.add_to_shelf(source_of({ handed.OWN }, whole_of({ [handed.OWN] = reference(at) }), rules.THIS, nil), { name = called, title = called, only_copies = true, added_at_unix_seconds = nil }, told)
		end)
	end

	-- One after the other: each(i, told).
	local function put_all(count, each, name, told)
		--: is(count, Number); is(each, Function({ Number, Kept }, {})); is(name, Optional(String)); is(told, doing.Done)
		--: returns()
		if #folder.items() + count > M.MOST then return told(nil, "The shelf holds up to " .. M.MOST .. " items. To keep more together, put their folder on it.") end
		local done, trouble = {}, nil --: is(done, List(Copy)); is(trouble, Optional(String))
		local function go_on(i)
			--: is(i, Number)
			--: returns()
			if i <= count then
				return each(i, function(copy, why)
					if copy then done[#done + 1] = copy else trouble = trouble or why end
					go_on(i + 1)
				end)
			end
			if #done > 0 then change_of(done, true, name, told) end
			if trouble then told(nil, "Can't put it on the shelf: " .. trouble) end
		end
		go_on(1)
	end
	-- names: what the things are called, as far as the caller knows, in the same order.
	local function add_addresses(addresses, names, told)
		--: is(addresses, List(String)); is(names, List(String)); is(told, doing.Done)
		--: returns()
		if #addresses == 0 then return told(nil, "This can't be put on the shelf.") end
		local first = disk_addresses.path_from_address(thing.strip_version(addresses[1] or ""))
		put_all(#addresses, function(i, hear)
			local at = thing.strip_version(addresses[i] or "")
			local path = disk_addresses.path_from_address(at)
			if path then put_path(path, rules.THIS, false, nil, hear) else put_address(at, names[i] or "", hear) end
		end, first and first:match("([^/]+)/*$") or nil, told)
	end
	local function add(all, told)
		--: is(all, List(Thing)); is(told, doing.Done)
		--: returns()
		local copies = o.copies(all)
		if #copies > 0 then
			return history.set_on_shelf(copies, true, function(why)
				if why then return told(nil, "Can't put it on the shelf: " .. why) end
				change_of(copies, true, copies[1] and copies[1].name, told)
			end)
		end
		local addresses, names = {}, {} --: is(addresses, List(String)); is(names, List(String))
		for i, one in ipairs(all) do addresses[i], names[i] = real_at(one.address), one.name end
		add_addresses(addresses, names, told)
	end

	-- The formats of a text that is dropped, besides the text.
	local RICH = { "text/html", "text/rtf", "application/rtf" }
	local function put_came(given, came, only_copies, told)
		--: is(given, selections.DataOffer); is(came, taking.ReceivedItem); is(only_copies, Boolean); is(told, Kept)
		--: returns()
		local path, bytes, text, link, origin = came.path, came.bytes, came.text, came.link, rules.ANOTHER
		if path then return put_path(path, origin, only_copies, nil, told) end
		if bytes then
			local name = naming.of_bytes(came.name, came.source_url, came.media_type)
			local type_ = came.media_type or formats.of_name(name or "")
			local own = name or "Image" .. naming.file_extension_from_media_type(type_)
			return history.add_to_shelf(source_of({ type_ }, whole_of({ [type_] = bytes }), origin, nil), { name = own, title = came.title or own, only_copies = true, added_at_unix_seconds = nil }, told)
		end
		if link then
			local name = link_files.create_shortcut_file_name(link, came.title)
			return history.add_to_shelf(source_of({ formats.LINK, formats.TEXT }, whole_of({ [formats.LINK] = link_files.create_shortcut_content(link), [formats.TEXT] = link }), origin, nil), { name = name, title = came.title or link, only_copies = true, added_at_unix_seconds = nil }, told)
		end
		if not text then return told(nil, "it's empty") end
		local own, types = text, { came.media_type or formats.TEXT } --: is(types, List(String))
		if not came.media_type then for _, one in ipairs(RICH) do if given.media_types[one] then types[#types + 1] = one end end end
		history.add_to_shelf(source_of(types, function(type_, give) if type_ == types[1] then give(own) else given.read(type_, give) end end, origin, nil), { name = nil, title = nil, only_copies = true, added_at_unix_seconds = nil }, told)
	end
	local function take(given, told)
		--: is(given, selections.DataOffer); is(told, doing.Done)
		--: returns()
		if given.media_types[M.MARK] then
			-- It's there already.
			given.finish_reading()
			return
		end
		local many = manys.find_offered_selection(given.media_types)
		if many then
			given.finish_reading()
			local count = manys.count(many)
			return put_all(count, function(_, hear) hear(nil, "too many items") end, nil, told)
		end
		if given.media_types[handed.OWN] then
			return given.read(handed.OWN, function(text)
				local _, addresses = handed.read(text or "")
				-- What isn't a file is a copy in the history.
				local all = {} --: is(all, List(Thing))
				local has_loose = false
				for i, one in ipairs(addresses) do
					local at = thing.strip_version(one)
					all[i] = { address = at, versioned_address = one, type_name = "", name = "", value = {}, can = {} }
					has_loose = has_loose or not disk_addresses.path_from_address(at) and not at:find("^" .. HISTORY .. "/")
				end
				if not has_loose or not given.media_types["text/uri-list"] then
					given.finish_reading()
					return add(all, told)
				end
				-- What is in an archive has no path until it's unpacked for this. What no file can be made of is kept by its address.
				given.read("text/uri-list", function(list)
					given.finish_reading()
					local paths = taking.addresses(list or "")
					if #paths == 0 then return add(all, told) end
					-- Those among them that are neither files, nor in an archive, nor copies came with no path: they follow as one more part of the same step.
					local others = {} --: is(others, List(Thing))
					for _, one in ipairs(all) do if not disk_addresses.path_from_address(one.address) and not disk_addresses.inside_of(one.address) and not one.address:find("^" .. HISTORY .. "/") then others[#others + 1] = one end end
					put_all(#paths + #others, function(i, hear)
						local other = others[i - #paths]
						if other then put_address(other.address, other.name, hear) else put_path(paths[i] or "", rules.THIS, true, nil, hear) end
					end, (paths[1] or ""):match("([^/]+)/*$"), told)
				end)
			end)
		end
		local can_move = given.is_move_allowed
		local only_copies = not (can_move and can_move())
		-- What comes with a text is read after it, so the other program has to wait until then.
		local still = { media_types = given.media_types, read = given.read, set_accepted_type = given.set_accepted_type, finish_reading = function() end } --: is(still, selections.DataOffer)
		taking.read_items(still, { path_exists = function(path) return o.kind(path) ~= nil end, schedule_timeout = o.later }, function(came, why)
			if #came == 0 then
				given.finish_reading()
				return told(nil, why or "This can't be put on the shelf.")
			end
			put_all(#came, function(i, hear) put_came(given, came[i] or {}, only_copies, hear) end, #came == 1 and came[1] and (came[1].path or ""):match("([^/]+)/*$") or nil, function(change, trouble)
				given.finish_reading()
				told(change, trouble)
			end)
		end)
	end

	-- Things that are on their way from the shelf to another folder, by path.
	-- kept: of these, the ones that are only copied while others are moved.
	local leaving, kept, usual_now, left = {}, {}, "move", {} --: is(leaving, Set(String)); is(kept, Set(String)); is(usual_now, String); is(left, Map(String, Left))
	local function stays(one)
		--: is(one, Thing)
		--: returns(Boolean)
		local item = item_at(one.address)
		if item then return true end
		local path = disk_addresses.path_from_address(one.address)
		if not path or not kept[path] then return false end
		kept[path] = nil
		return true
	end

	-- What only the shelf has, as files for other programs, which are made once one asks for them.
	local function files_of(items)
		--: is(items, List(shelf_folders.Item))
		--: returns(String)
		local out = {} --: is(out, List(String))
		for _, item in ipairs(items) do
			local path, kept_at, first = item.path, item.at, item.copy.formats[1]
			local bytes = not path and not kept_at and (first and first.media_type ~= formats.TEXT and first.read(0, first.size) or item.copy.text) or nil
			-- Of what is kept by an address, another program gets the address if it's one of the web, and nothing otherwise.
			local address = path and percent.file_url_from_path(path) or kept_at and (links.is_web(kept_at) and kept_at or nil) or bytes and o.file_with(item.name, bytes) or nil
			out[#out + 1] = address
		end
		return table.concat(out, "\r\n") .. "\r\n"
	end
	local function offered(all, verb)
		--: is(all, List(Thing)); is(verb, String)
		--: returns(Optional(selections.DataSource), String)
		local items = items_of(all)
		local first = items[1]
		if not first then return nil, "" end
		local reals, are_files, are_kept = {}, true, true --: is(reals, List(Thing)); is(are_files, Boolean); is(are_kept, Boolean)
		for i, one in ipairs(items) do
			reals[i] = real(all[i] or { address = "", versioned_address = "", type_name = "", name = "", value = {}, can = {} })
			are_files = are_files and one.path ~= nil
			are_kept = are_kept and (one.path == nil or one.copy.only_copies)
		end
		local usual = are_kept and "copy" or "move"
		usual_now = usual
		local base = o.offer(reals, verb) --: is(base, selections.DataSource)
		if not are_files then
			-- On the clipboard it's as if it had been copied where it comes from.
			local content = #items == 1 and o.offered_of(first.copy) or nil
			if content and verb == "copy" then return content, usual end
			local own, types = base, { handed.OWN } --: is(types, List(String))
			for _, one in ipairs(content and content.media_types or {}) do types[#types + 1] = one end
			if not content or not first.copy.text then types[#types + 1] = "text/uri-list" end
			base = { media_types = types, media_types_to_store = { "text/uri-list" }, provide_data = function(mime, give)
				if mime == handed.OWN then return own.provide_data(mime, give) end
				if mime == "text/uri-list" then return give(files_of(items)) end
				if content then return content.provide_data(mime, give) end
				give(nil)
			end }
		end
		if verb == "copy" then return base, usual end
		local now, types = base, {} --: is(types, List(String))
		for i, one in ipairs(now.media_types) do types[i] = one end
		types[#types + 1] = M.MARK
		return { allows_move = now.allows_move and usual == "move", media_types = types, media_types_to_store = now.media_types_to_store, provide_data = function(mime, give) if mime == M.MARK then give("") else now.provide_data(mime, give) end end }, usual
	end

	return { holds = function(at)
		local place = thing.strip_version(at)
		return place == M.PLACE or place == HISTORY
	end, real = real, real_at = real_at, can_cut = function(one)
		local item, rest = item_at(one.address)
		return item ~= nil and rest == "" and item.path ~= nil
	end, offered = offered, take = take, add = add, stays = stays, handed = function(text, does)
		leaving, kept = {}, {}
		local verb, addresses = handed.read(text)
		if verb ~= "take" and does ~= "move" then return end
		-- If all are only copied by themselves, or they were cut, the person asked for moving them.
		if verb ~= "take" and usual_now == "move" then
			local moves = {} --: is(moves, Set(String))
			for _, one in ipairs(addresses) do moves[disk_addresses.path_from_address(thing.strip_version(one)) or ""] = true end
			for _, item in ipairs(folder.items()) do if item.path and moves[item.path] and item.copy.only_copies then kept[item.path] = true end end
		end
		for _, one in ipairs(addresses) do
			local path = disk_addresses.path_from_address(thing.strip_version(one))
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
		-- Read anew: a move that is learned of at a start (pdog.persistent_references) can come before the shelf was read.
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
					put_path(now, copy.origin, copy.only_copies, copy.copied_at_unix_seconds, function(new) if new and new.id ~= copy.id then history.erase({ copy }, function() end) end end)
				end
			end
		end)
	end, actions_of = function(all, told, whole)
		local out, first = {}, all[1] --: is(out, List(invoking.Action))
		if not first then return out end
		local items = items_of(all)
		if #items > 0 then
			out[1] = { id = "remove_from_shelf", required_parameters = {}, run = function(_, context)
				local copies = {} --: is(copies, List(Copy))
				for i, one in ipairs(items) do copies[i] = one.copy end
				history.set_on_shelf(copies, false, function(why)
					if why then told(nil, "Can't remove it from the shelf: " .. why) else change_of(copies, false, items[1] and items[1].name, told) end
					context.finish()
				end)
			end }
			return out
		end
		if first.address == M.PLACE then
			local now = folder.items()
			if #now == 0 then return out end
			out[1] = { id = "clear_shelf", required_parameters = {}, run = function(_, context)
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
		if first.address ~= HISTORY then
			out[1] = { id = "put_on_shelf", required_parameters = {}, run = function(_, context)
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

return M
