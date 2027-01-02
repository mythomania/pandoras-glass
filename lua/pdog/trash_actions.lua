-- The trash as a place of the program: what is done with the items in it and with all of it. What lists it is files.trash_rows, and what shows it pdog.viewers.trash.
--
--   trash_place.new(options) -> TrashPlace. options:
--     trash: files.trash' Trash. reach. kind(path): "dir", "file" for everything else that is there, or nil. make_folders(path): makes the folder and those above it that aren't there; nil, or why not
--     find(at, name, told): the thing there, or nil and why not.
--     confirm(asked): pdog.confirmation_dialog's. shown(path): as displayed to users. put_back(places, told): pdog.undoable_actions's. delete(items, from, as): pdog.permanent_deletion's ask
--   TrashPlace:
--     at: the address of the place (trash_place.PLACE). is_in(thing): it's in a trash, at any depth. holds(thing): it's an item of a trash itself, with a noted origin to go back to
--     put_back(things, from): each to where it was, in one step that can be undone. Folders that are gone are made again. If something has one of the names now, it asks
--       first, and then keeps both (the item gets a number), replaces (what is there goes to the trash first, as a step before), or does nothing
--     empty(from): deletes every item of every trash permanently, after asking with how much that is
--     take(things, from): moves them to the trash, those that aren't in it
--     above(at) -> the address of the place and its name, if what is at this address is an item of a trash itself; nil: it isn't
local confirms = require("pdog.confirmation_dialog")
local deleting = require("pdog.permanent_deletion")
local doing = require("pdog.undoable_actions")
local reaching = require("pdog.resource_client")
local thing = require("pdog.resource")
local trashes = require("files.trash")
--: local disk = require("pdog.disk")

local M = {}

M.PLACE, M.TITLE = "trash", "Trash"

--: local Thing = thing.Resource
-- The window that asked.
--: From = {
--:   show_message = Function({ String }, {}),
--:   on_action_finished = doing.Done,
--: }
--: is_data_type(From)
--: extends(From, deleting.From)
--: Options = {
--:   trash = trashes.Trash,
--:   reach = reaching.ResourceClient,
--:   kind = Function({ String }, { Optional(String) }),
--:   make_folders = Function({ String }, { Optional(String) }),
--:   find = Function({ String, String, Function({ Optional(Thing), String }, {}) }, {}),
--:   confirm = Function({ confirms.Asked }, {}),
--:   shown = Function({ String }, { String }),
--:   put_back = Function({ List(doing.BackPlace), doing.Done }, {}),
--:   remove = Function({ List(Thing), doing.Done }, {}),
--:   delete = Function({ List(deleting.Item), deleting.From, Optional(deleting.As) }, {}),
--: }
--: is_data_type(Options)
--: TrashPlace = {
--:   at = String,
--:   is_in = Function({ Thing }, { Boolean }),
--:   holds = Function({ Thing }, { Boolean }),
--:   put_back = Function({ List(Thing), From }, {}),
--:   empty = Function({ From }, {}),
--:   take = Function({ List(Thing), From }, {}),
--:   above = Function({ String }, { Optional(String), String }),
--: }

local function split(path)
	--: is(path, String)
	--: returns(Optional(String), Optional(String))
	local place, name = path:match("^(.*)/([^/]+)/*$")
	return place == "" and "/" or place, name
end

function M.new(disk_addresses, o)
	--: is(disk_addresses, disk.DiskAddresses); is(o, Options)
	--: returns(TrashPlace)
	local trash = o.trash
	-- By its path alone, as it's asked for every menu: an item is directly in the "files" of a trash.
	local function is_item(path)
		--: is(path, Optional(String))
		--: returns(Boolean)
		return path ~= nil and trash.find_trash_info ~= nil and trash.is_in_trash(path) and path:match("/files/[^/]+$") ~= nil
	end

	local function put_back(things, from)
		--: is(things, List(Thing)); is(from, From)
		--: returns()
		local noted_of = trash.find_trash_info
		local places, taken = {}, {} --: is(places, List({ thing = Thing, folder = String, name = String })); is(taken, List(String))
		for i, one in ipairs(things) do
			local path = disk_addresses.path_from_address(one.address)
			local noted = path and noted_of and noted_of(path)
			local folder, name = split(noted and noted.origin or "")
			if not noted or not folder or not name then return from.show_message("Can't put back “" .. one.name .. "”: its original location isn't known.") end
			places[i] = { thing = one, folder = folder, name = name }
			if o.kind(noted.origin) then taken[#taken + 1] = noted.origin end
		end
		local function go()
			local all = {} --: is(all, List(doing.BackPlace))
			for i, place in ipairs(places) do
				local why = o.make_folders(place.folder)
				if why then return from.show_message("Can't put back “" .. place.name .. "”: " .. why) end
				all[i] = { thing = place.thing, folder_at = disk_addresses.folder_address_from_path(o.reach, place.folder), name = place.name }
			end
			o.put_back(all, function(change, why) from.on_action_finished(change, why) end)
		end
		local first = taken[1]
		if not first then return go() end
		local folder, name = split(first)
		local _, in_folder = split(folder or "")
		o.confirm({ question = #taken == 1 and "“" .. (name or first) .. "” already exists in “" .. (in_folder or folder or "/") .. "”" or #taken .. " items already exist in their original locations",
			description = (#taken == 1 and o.shown(first) .. "\nKeep both puts the item back under a name with a number.\nReplace moves the one that is there to the trash first." or "Keep both puts these items back under names with a number.\nReplace moves those that are there to the trash first."),
			yes = "Keep both", run = go, other = { text = "Replace", is_destructive = true, run = function()
				-- What is there goes to the trash, as a step of its own that Undo takes back, and then each item has its name free.
				local there = {} --: is(there, List(Thing))
				local function find(i)
					--: is(i, Number)
					--: returns()
					local path = taken[i]
					if not path then
						return o.remove(there, function(change, why)
							from.on_action_finished(change, why)
							if change then go() end
						end)
					end
					o.find(disk_addresses.entry_address_from_path(o.reach, path), path:match("([^/]+)/*$") or path, function(one, why)
						if not one then return from.show_message(why) end
						there[#there + 1] = one
						find(i + 1)
					end)
				end
				find(1)
			end } })
	end

	return { at = M.PLACE, is_in = function(one)
		local path = disk_addresses.path_from_address(one.address)
		return path ~= nil and trash.is_in_trash(path)
	end, holds = function(one) return is_item(disk_addresses.path_from_address(one.address)) end, put_back = put_back, empty = function(from)
		local list = trash.list_trash_items
		if not list then return from.show_message("Can't empty the trash here.") end
		list(function(all)
			local items = {} --: is(items, List(deleting.Item))
			for i, one in ipairs(all) do items[i] = { path = one.path, entity_tag = nil, through = nil } end
			if #items == 0 then return from.show_message("The trash is empty.") end
			o.delete(items, from, { question = "Empty trash?", yes = "Empty trash", first = #items == 1 and "The 1 item in the trash is deleted permanently." or "All " .. #items .. " items in the trash are deleted permanently." })
		end)
	end, take = function(things, from)
		local others = {} --: is(others, List(Thing))
		for _, one in ipairs(things) do
			local path = disk_addresses.path_from_address(one.address)
			if not path or not trash.is_in_trash(path) then others[#others + 1] = one end
		end
		if #others > 0 then o.remove(others, function(change, why) from.on_action_finished(change, why) end) end
	end, above = function(at)
		if is_item(disk_addresses.path_from_address(at)) then return M.PLACE, M.TITLE end
		return nil, ""
	end }
end

return M
