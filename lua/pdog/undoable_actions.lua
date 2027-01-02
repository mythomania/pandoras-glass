-- Changes things in a way that can be undone, and lists the actions for a thing: the functions of its interface that are intended for users.
--
--   doing.new(options) -> Doing. options:
--     is_wanted(name): whether this function of an interface is offered to users
--     many, move_all: for many things that a list stands for (pdog.large_selection). move_all(from_at, to_at, items, told): folders.disk_folder's; nil: things are only moved one by one
--     find_item_containing_folder: what can't be moved into a folder (pdog.find_item_containing_folder)
--     files: what depends on where the files are. pdog.local_file_operations on the computer that has them, pdog.remote_file_operations for a page
--     moved(from, to, name): a thing has a new address. changed(folder_at): the content of a folder has changed. another(at): the thing there isn't the one that was displayed, so views have to check again
--   Doing: each function calls told once: told(change), or told(nil, why). If only some of several things could be changed, told(change, why) gets the change for those
--     actions_of(things, told) -> the actions that support all of these. told(change, why) is called after each action. mover(things, folder_at, told): moves them instead of `move`, for one who shows progress. The parameters of a function become the needs of its action, except those that are fields of the thing
--     move(things, folder_at, verb, told) -> a Running, with progress between file systems; copy(things, folder_at, told) -> a Running, folders with everything in them; remove(things, told)
--     add(name, content, folder_at, told): told(change, "", at). content: a text, or a function that writes the file: content(folder_at, name, told); told(nil), or told(why). add_all(all, folder_at, told): the same for several, as one change; at: of the last one
--       New: name, which gets a number if it's taken. write(name, told): writes it, with the name that it gets; told(nil), or told(why)
--     note_files_written(text, all, told): the change for files that somebody else has just written there, in any folders. text: what it did, as in "convert 40 pictures"
--     unpack(thing, told) -> a Running: copies what an archive contains to where the archive is (docs/archives.md). One top entry comes as itself, several in a folder named after the archive
--     pack(things, folder_at, name, format, told) -> a Running: a new archive in that folder with these things in it (docs/archives.md). name gets a number if it's taken. format: a files.archive_writer's id
--     again(data): restores a change from its `kept` (way.Change), after a restart; nil: it isn't from here
--     put_in_trash(at, content, told): moves this content to the trash, as if the thing at that address had been deleted with it. told(nil), or told(why)
--     put_back(places, told): moves items of the trash to the folders and names that they are to have again (BackPlace), which get a number if they're taken
--
--   Files, by address:
--     key(at): the same for all addresses of a thing. is_in_trash(at)
--     put_in_trash(thing, told, as): told(its address in the trash, ""), or told(nil, why). put_back(thing, folder, folder_at, name, told): out of it, into the folder, which is also given by its address; the name must be free. told(nil), or told(why)
--       as: what the trash notes of it instead of where it is and the time of now (Noted), where the trash can do that
--     trashed(at) -> what the trash has noted of the item at this address: where it was, and when it was trashed; nil: it isn't an item of the trash
--     keep_in_trash(at, content, told): as Doing's put_in_trash
--     carry(thing, folder_at, name, trouble, told): moves it to another file system, after the usual way has failed with this trouble. told as for `copy`; if told(why, …), nothing has changed. nil: that wasn't the reason
--     inside_at(at) -> the address of what the file there contains, as a folder; nil: nothing here can look into it
--     copy(thing, folder_at, name, told): with everything in it; the name must be free. told(nil, what it lost), or told(why, {}). Returns nil, and doesn't call told, if it can't copy between these places
--
--   Actions apply to the exact version that was displayed (Thing's `seen`), and fail if something else is there now. A folder counts as the same one however its content and its date have changed. Target folders go by their place. Copying is the exception: it uses the current content, since nothing can be lost.
--   Undo and redo find things by name, but only act on the item that the step put there, and otherwise fail and say so. In an ordinary folder, a file that has the name of the step's file is that file,
--   edited or saved by replacing it since; a folder or link there has to be the same one. In the trash nothing is saved, and names are given again, so there it always has to be the same item.
--   Undoing an addition also fails if the item was changed since.
--   Nothing is overwritten: if a name is taken, a number is added. Removed things go to the system's trash.
--: local containing_folders = require("pdog.find_item_containing_folder")
local text_operations = require("unicode.text_operations")
local described = require("web.type_descriptions")
local folders = require("folders.folder")
local http = require("web.http")
local invoking = require("actions.action")
local json = require("web.json")
local reaching = require("pdog.resource_client")
local property = require("search.property")
local results = require("results")
local thing = require("pdog.resource")
local entity_tags = require("folders.entity_tags")
local trashes = require("files.trash")
local values = require("web.json_validation")
local way = require("pdog.viewer")

local M = {}

--: local Json = json.Json
--: local Thing = thing.Resource
--: local Change = way.Change
-- told(nil), or told(why)
--: Told = Function({ Optional(String) }, {})
--: Put = Function({ Optional(String), String }, {})
-- why not all of it, what is missing, and what a folder that isn't finished is called meanwhile; nil: there's nothing of it
--: Copied = Function({ Optional(String), List(results.DataLoss), Optional(String) }, {})
--: local Noted = trashes.TrashInfo
--: BackPlace = {
--:   thing = Thing,
--:   folder_at = String,
--:   name = String,
--: }
local Files = {} --: is_interface(Files)
function Files.trashed(item_address)
	--: is(item_address, String)
	--: returns(Optional(Noted))
end
function Files.inside_at(file_address)
	--: is(file_address, String)
	--: returns(Optional(String))
end
function Files.carry(thing_resource, target_folder_address, target_name, move_failure_reason, on_moved)
	--: is(thing_resource, Thing); is(target_folder_address, String); is(target_name, String); is(move_failure_reason, String); is(on_moved, Copied)
	--: returns(Optional(results.Operation))
end
function Files.key(thing_address)
	--: is(thing_address, String)
	--: returns(String)
end
function Files.is_in_trash(thing_address)
	--: is(thing_address, String)
	--: returns(Boolean)
end
function Files.put_in_trash(thing_resource, on_put_in_trash, restored_trash_info)
	--: is(thing_resource, Thing); is(on_put_in_trash, Put); is(restored_trash_info, Optional(Noted))
	--: returns()
end
function Files.put_back(thing_resource, destination_folder, target_folder_address, target_name, on_put_back)
	--: is(thing_resource, Thing); is(destination_folder, folders.Folder); is(target_folder_address, String); is(target_name, String); is(on_put_back, Told)
	--: returns()
end
function Files.keep_in_trash(file_address, expected_content, on_kept_in_trash)
	--: is(file_address, String); is(expected_content, String); is(on_kept_in_trash, Told)
	--: returns()
end
function Files.copy(thing_resource, target_folder_address, target_name, on_copied)
	--: is(thing_resource, Thing); is(target_folder_address, String); is(target_name, String); is(on_copied, Copied)
	--: returns(Optional(results.Operation))
end
Files.pack = {} --: is_interface_field(Files.pack, Optional(Function({ List(Thing), String, String, String, Copied }, { Optional(results.Operation) })))

--: Done = Function({ Optional(Change), String }, {})
--: NewItem = { name = String, is_folder = Boolean, write = Function({ String, Told }, {}) }
--: is_data_type(NewItem)
--: Mover = Function({ List(Thing), String, Done }, {})
--: Added = Function({ Optional(Change), String, String }, {})
--: local json_codec_types = require("web.json_codec_types")
--: local folders = require("folders.folder")
--: Options = { find_item_containing_folder = containing_folders.FindItemContainingFolder, folder_change_json_codecs = json_codec_types.FolderChangeJsonCodecs, files = Files, resource_client = reaching.ResourceClient, types = described.TypeDescriptions, is_user_facing_function = Function({ String }, { Boolean }), on_resource_moved = Function({ String, String, String }, {}), on_folder_content_changed = Function({ String }, {}), another = Function({ String }, {}), path_of = Optional(Function({ String }, { Optional(String) })), many = Optional(way.Manys), move_all = Optional(Function({ String, String, List(folders.EntryMoveRequest), Function({ List(folders.MovedEntry), String }, {}) }, {})) }
--: extends(Options, json_codec_types.FolderChangeJsonCodecsNeed); extends(Options, containing_folders.FindItemContainingFolderDependency)
--: is_data_type(Options)
--: Content = OneOf(String, Function({ String, String, Told }, {}))
local UndoableActions = {} --: is_interface(UndoableActions)
function UndoableActions.link(thing_resources, target_folder_address, on_action_done)
	--: is(thing_resources, List(Thing)); is(target_folder_address, String); is(on_action_done, Done)
	--: returns()
end
function UndoableActions.unpack(archive_resource, on_action_done)
	--: is(archive_resource, Thing); is(on_action_done, Done)
	--: returns(results.Operation)
end
function UndoableActions.pack(thing_resources, target_folder_address, archive_name, archive_format, on_action_done)
	--: is(thing_resources, List(Thing)); is(target_folder_address, String); is(archive_name, String); is(archive_format, String); is(on_action_done, Done)
	--: returns(results.Operation)
end
function UndoableActions.actions_of(thing_resources, on_action_done, move_resources)
	--: is(thing_resources, List(Thing)); is(on_action_done, Done); is(move_resources, Optional(Mover))
	--: returns(List(invoking.Action))
end
function UndoableActions.move(thing_resources, target_folder_address, move_verb, on_action_done)
	--: is(thing_resources, List(Thing)); is(target_folder_address, String); is(move_verb, String); is(on_action_done, Done)
	--: returns(results.Operation)
end
function UndoableActions.copy(thing_resources, target_folder_address, on_action_done)
	--: is(thing_resources, List(Thing)); is(target_folder_address, String); is(on_action_done, Done)
	--: returns(results.Operation)
end
function UndoableActions.remove(thing_resources, on_action_done)
	--: is(thing_resources, List(Thing)); is(on_action_done, Done)
	--: returns()
end
function UndoableActions.create_file(file_name, file_content, folder_address, on_file_added, text_properties)
	--: is(file_name, String); is(file_content, Content); is(folder_address, String); is(on_file_added, Added); is(text_properties, Optional(List(property.TextProperty)))
	--: returns()
end
function UndoableActions.note_files_written(change_description, written_files, on_change_recorded)
	--: is(change_description, String); is(written_files, List(way.Brought)); is(on_change_recorded, Done)
	--: returns()
end
function UndoableActions.add_all(new_items, folder_address, on_items_added)
	--: is(new_items, List(NewItem)); is(folder_address, String); is(on_items_added, Added)
	--: returns()
end
function UndoableActions.put_in_trash(file_address, expected_content, on_put_in_trash)
	--: is(file_address, String); is(expected_content, String); is(on_put_in_trash, Told)
	--: returns()
end
function UndoableActions.put_back(items_to_put_back, on_action_done)
	--: is(items_to_put_back, List(BackPlace)); is(on_action_done, Done)
	--: returns()
end
function UndoableActions.again(saved_change_json)
	--: is(saved_change_json, Json)
	--: returns(Optional(Change))
end

-- One thing that was moved, and where it is now.
-- is_back: it was already moved back when undoing the others failed. entity_tag: its version after the last move; nil: unknown.
-- noted: it was moved out of the trash, which had noted this of it: moving it back puts it into the trash again as it was, wherever the trash then has it.
--: Step = { folder_at = String, name = String, to_folder_at = String, to_name = String, is_back = Optional(Boolean), entity_tag = Optional(String), noted = Optional(Noted) }
-- told(nil, entity_tag, what the other file system couldn't keep) or told(why)
--: NewLink = { name = String, leads_to = String, entity_tag = String }
--: Moved = Function({ Optional(String), Optional(String), Optional(String) }, {})
--: FindMoveDestinationFolder = Function({ String, Function({ Optional(folders.Folder), String }, {}) }, {})

local function object(fields)
	--: is(fields, Map(String, Json))
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end

-- entity_tag: a version, as below; nil: unknown.
local function with_mark(fields, entity_tag)
	--: is(fields, Map(String, Json)); is(entity_tag, Optional(String))
	--: returns(Map(String, Json))
	if entity_tag then fields.told_by = entity_tag end
	return fields
end

local function list(items)
	--: is(items, List(Json))
	--: returns(Json)
	return { discriminator = "list", items = items }
end

local function all_in(folder_at, names)
	--: is(folder_at, String); is(names, List(String))
	--: returns(List(way.Brought))
	local out = {} --: is(out, List(way.Brought))
	for i, name in ipairs(names) do out[i] = { folder_at = folder_at, name = name } end
	return out
end

-- count: nil: as many as there are.
local function called(verb, things, count)
	--: is(verb, String); is(count, Optional(Number))
	--: is(things, List(Thing))
	--: returns(String)
	local first = things[1]
	return verb .. " " .. (first and #things == 1 and "“" .. first.name .. "”" or (count or #things) .. " items")
end
M.describe_action = called

function M.new(o)
	--: is(o, Options)
	--: returns(UndoableActions)
	local reach, types, files, folder_change_json_codecs = o.resource_client, o.types, o.files, o.folder_change_json_codecs

	-- The same folder can have several addresses.
	local function is_same(a, b)
		--: is(a, String); is(b, String)
		--: returns(Boolean)
		return a == b or files.key(a) == files.key(b)
	end

	-- Returns a function that looks up folders to move items into, each of them once: looking one up reads the folder that contains it again. What it gives
	-- refers to the folder without its version, which changes with each item that is moved into it.
	local function create_move_destination_folder_finder()
		--: returns(FindMoveDestinationFolder)
		local found_folders_by_address = {} --: is(found_folders_by_address, Map(String, folders.Folder))
		return function(at, told)
			local cached_folder = found_folders_by_address[at]
			if cached_folder then return told(cached_folder, "") end
			reach.find_resource(at, function(found)
				if found.discriminator ~= "done" then return told(nil, results.error_message_from_result(found)) end
				local is_read, folder = pcall(function()
					local value = values.expect_fields(found.value.value)
					value.at = thing.strip_version(found.value.address)
					return folder_change_json_codecs.folder_json_codec.read(found.value.value)
				end)
				if not is_read then return told(nil, "Invalid response.") end
				found_folders_by_address[at] = folder
				told(folder, "")
			end)
		end
	end

	-- A name that isn't taken there yet: "sea 2.jpg".
	-- is_folder: a dot in the name isn't an ending.
	local function free_name(folder_at, name, is_folder, told)
		--: is(folder_at, String); is(name, String); is(is_folder, Boolean)
		--: is(told, Function({ Optional(String), String }, {}))
		--: returns()
		local stem, ending = name:match("^(.+)(%.[^.]+)$")
		local before, after = name, "" --: is(before, String); is(after, String)
		if not is_folder and stem and ending then before, after = stem, ending end
		local function try(free, number)
			--: is(free, String); is(number, Number)
			--: returns()
			reach.call(folder_at, "find_entry_by_name", free, function(found)
				if found.discriminator ~= "done" then return told(nil, results.error_message_from_result(found)) end
				if values.is_null_or_missing(found.value.value) then return told(free, "") end
				try(before .. " " .. number + 1 .. after, number + 1)
			end)
		end
		try(name, 1)
	end

	-- Why something couldn't be created there, in our own words if we can tell, as the system's message is generic. Nothing is ever overwritten (rename_to_free).
	local function why_not(folder_at, name, why, told)
		--: is(folder_at, String); is(name, String); is(why, String); is(told, Told)
		--: returns()
		reach.find_resource(thing.in_folder(reach, folder_at, name), function(there) told(there.discriminator == "done" and "“" .. name .. "” already exists." or why) end)
	end

	-- The thing that is at an address now, and the address with its version.
	local function look(at, told)
		--: is(at, String)
		--: is(told, Function({ Optional(Thing), String }, {}))
		--: returns()
		reach.find_resource(at, function(found)
			if found.discriminator ~= "done" then return told(nil, results.error_message_from_result(found)) end
			local one = thing.read(types, found.value.type_name, found.value.value)
			if not one then return told(nil, "This type of item isn't supported.") end
			one.address, one.versioned_address = thing.strip_version(at), found.value.address
			told(one, "")
		end)
	end

	-- The address of the version to change: the displayed one, or for a folder the current one if it's still that folder, because its date is in the address as well and changes with each file in it.
	local function version_of(one, told)
		--: is(one, Thing); is(told, Function({ String }, {}))
		--: returns()
		local entity_tag = thing.find_entity_tag(one)
		if not entity_tag or not thing.find_part_of_type(types, one, "folders.folder.Folder") then return told(one.versioned_address) end
		look(thing.strip_version(one.address), function(now) told(now and thing.find_entity_tag(now) == entity_tag and now.versioned_address or one.versioned_address) end)
	end

	-- Why an action on the displayed thing failed: `why`, or that something else is there now.
	local function why_with(seen, name, why, told)
		--: is(seen, String); is(name, String); is(why, String); is(told, Told)
		--: returns()
		look(seen, function(same)
			if same then return told(why) end
			local at = thing.strip_version(seen)
			reach.find_resource(at, function(found)
				-- It can't be checked right now, for example without a connection.
				if found.discriminator ~= "done" and found.discriminator ~= "failed" then return told(why) end
				o.another(at)
				told(found.discriminator == "done" and "“" .. name .. "” has changed on disk. Nothing was done."
					or "“" .. name .. "” no longer exists.")
			end)
		end)
	end
	-- The same for a target folder.
	local function why_into(folder_at, why, told)
		--: is(folder_at, String); is(why, String); is(told, Told)
		--: returns()
		local _, name = thing.split_entry_address(thing.strip_version(folder_at))
		if not name or not folder_at:find("#", 1, true) then return told(why) end
		why_with(folder_at, name, why, told)
	end

	-- Finds something that was moved, added or renamed earlier, for undo: told(the address with its version), or told(nil, why). is_own: only if it hasn't changed since.
	-- called: what people know it as; its name in the trash can be another one.
	local function find_again(folder_at, name, entity_tag, is_own, called, told)
		--: is(folder_at, String); is(name, String); is(entity_tag, Optional(String)); is(is_own, Boolean); is(called, String)
		--: is(told, Function({ Optional(String), String }, {}))
		--: returns()
		local at = thing.in_folder(reach, folder_at, name)
		local is_in_trash = files.is_in_trash(at)
		look(at, function(one, _)
			if not one then return told(nil, "“" .. called .. (is_in_trash and "” is no longer in the trash." or "” no longer exists.")) end
			local now, is_folder = thing.find_entity_tag(one), thing.find_part_of_type(types, one, "folders.folder.Folder") ~= nil
			local is_file = not is_folder and thing.find_part_of_type(types, one, "files.file.File") ~= nil
			-- Some servers have nothing to tell items apart by, and then don't for the one that is there now either.
			if not entity_tag and (now or is_in_trash) then return told(nil, "Can't tell whether “" .. called .. "” is still the same item.") end
			if is_in_trash then
				if not entity_tag or not now or not entity_tags.is_same_item(entity_tag, now) then return told(nil, "“" .. called .. "” is no longer in the trash. Another item has its name there now.") end
			elseif entity_tag and now ~= entity_tag and (is_file and is_own or not (now and entity_tags.is_same_item(entity_tag, now))) then
				if is_folder then return told(nil, "“" .. called .. "” was replaced by another folder.") end
				if not is_file or entity_tags.is_file_entity_tag(entity_tag) == false then return told(nil, "“" .. called .. "” was replaced by another item.") end
				if is_own then return told(nil, "“" .. called .. "” has changed on disk. To remove it, move it to the trash.") end
			end
			told(one.versioned_address, "")
		end)
	end

	local function losses_text(verb, losses)
		--: is(verb, String); is(losses, List(results.DataLoss))
		--: returns(Optional(String))
		local first = losses[1]
		return first and (#losses == 1 and "1 item" or #losses .. " items") .. " couldn't be " .. verb .. ": " .. first.lost_item_description .. " (" .. first.reason .. ")" or nil
	end

	-- seen: the address with the version. The item is called `name` in the folder. steps: of what it's a part of; nil: nobody follows or stops it.
	local function relocate(find_move_destination_folder, seen, folder_at, name, to_folder_at, to_name, steps, told)
		--: is(find_move_destination_folder, FindMoveDestinationFolder); is(steps, Optional(results.OperationSequenceWithProgress))
		--: is(seen, String); is(folder_at, String); is(name, String); is(to_folder_at, String); is(to_name, String)
		--: is(told, Moved)
		--: returns()
		local at, to_place = thing.in_folder(reach, folder_at, name), thing.strip_version(to_folder_at)
		local function fail(why) told(why, nil, nil) end
		--: is(fail, Told)
		local function moved_there(lost)
			--: is(lost, Optional(String))
			--: returns()
			local to_at = thing.in_folder(reach, to_place, to_name)
			o.on_resource_moved(at, to_at, to_name)
			o.on_folder_content_changed(folder_at)
			o.on_folder_content_changed(to_place)
			look(to_at, function(one) told(nil, one and thing.find_entity_tag(one), lost) end)
		end
		find_move_destination_folder(to_folder_at, function(folder, why)
			if folder == nil then return fail(why) end
			local function failed(trouble)
				--: is(trouble, String)
				--: returns()
				why_not(to_place, to_name, name .. ": " .. trouble, function(taken)
					why_with(seen, name, taken or trouble, function(changed) why_into(to_folder_at, changed or trouble, fail) end)
				end)
			end
			if files.is_in_trash(at) then
				return look(seen, function(one, trouble)
					if not one then return failed(trouble) end
					files.put_back(one, folder, to_place, to_name, function(wrong)
						if wrong then return failed(wrong) end
						moved_there(nil)
					end)
				end)
			end
			reach.call(seen, "move_to", folder_change_json_codecs.folder_entry_destination_json_codec.write({ folder = folder, name = to_name }, ""), function(moved)
				if moved.discriminator == "done" then return moved_there(nil) end
				local why = results.error_message_from_result(moved)
				look(seen, function(one)
					local running = one and files.carry(one, to_place, to_name, why, function(wrong, losses)
						if steps and steps.is_canceled() and wrong then return fail("Moving was stopped.") end
						if wrong then return failed(wrong) end
						moved_there(losses_text("kept", losses))
					end)
					if not running then return failed(why) end
					local follow = running.subscribe_to_progress
					if follow and steps then follow(steps.report_progress) end
					if steps then steps.set_current_operation(running) end
				end)
			end)
		end)
	end

	-- told(where it is now), or told(nil, why). Its name in the trash can be different.
	local function throw_away(seen, folder_at, name, told, as)
		--: is(seen, String); is(folder_at, String); is(name, String)
		--: is(told, Function({ Optional(Step), String }, {}))
		--: is(as, Optional(Noted))
		--: returns()
		local at = thing.in_folder(reach, folder_at, name)
		local function fail(why)
			--: is(why, String)
			--: returns()
			why_with(seen, name, why, function(trouble) told(nil, trouble or why) end)
		end
		look(seen, function(one, trouble)
			if not one then return fail(trouble) end
			files.put_in_trash(one, function(to_at, why)
				local to_folder_at, to_name = thing.split_entry_address(to_at or "")
				if not to_at or not to_folder_at or not to_name then return fail(why) end
				o.on_resource_moved(at, to_at, name)
				o.on_folder_content_changed(folder_at)
				o.on_folder_content_changed(to_folder_at)
				-- It's the item that was looked at, or put_in_trash would have failed. What has the name by now can be another one.
				local step = { folder_at = folder_at, name = name, to_folder_at = to_folder_at, to_name = to_name, entity_tag = thing.find_entity_tag(one) } --: is(step, Step)
				told(step, "")
			end, as)
		end)
	end

	-- Sequentially: each(item, told), until one fails.
	local function in_turn(count, each, told)
		--: is(count, Number)
		--: is(each, Function({ Number, Told }, {}))
		--: is(told, Told)
		--: returns()
		-- In a loop: what is told at once would otherwise need stack for each of them.
		local i, is_going, is_told = 1, false, false
		local function go_on()
			--: returns()
			if is_going then return end
			is_going = true
			while is_told do
				if i > count then
					is_told = false
					told(nil)
					break
				end
				is_told = false
				each(i, function(why)
					if why then return told(why) end
					i, is_told = i + 1, true
					go_on()
				end)
			end
			is_going = false
		end
		is_told = true
		go_on()
	end

	local function moves(text, steps)
		--: is(text, String)
		--: is(steps, List(Step))
		--: returns(Change)
		local is_stopped = false
		return { text = text, stop = function() is_stopped = true end, brought = function(is_forth)
			local out = {} --: is(out, List(way.Brought))
			for _, one in ipairs(steps) do
				if is_forth and not one.is_back then out[#out + 1] = { folder_at = one.to_folder_at, name = one.to_name }
				elseif not is_forth and one.is_back then out[#out + 1] = { folder_at = one.folder_at, name = one.name } end
			end
			return out
		end, kept = function()
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(steps) do 
				local fields = { folder_at = one.folder_at, name = one.name, to_folder_at = one.to_folder_at, to_name = one.to_name } --: is(fields, Map(String, Json))
				if one.is_back then fields.is_back = true end
				if one.entity_tag then fields.told_by = one.entity_tag end
				local noted = one.noted
				if noted then
					local of = { path = noted.path, origin = noted.origin } --: is(of, Map(String, Json))
					local at = noted.trashed_at_unix_seconds
					if at then of.trashed_at_unix_seconds = at end
					fields.noted = object(of)
				end
				items[i] = object(fields)
			end
			return object({ is = "moves", text = text, steps = list(items) })
		end, back = function(told)
			is_stopped = false
			local find_move_destination_folder = create_move_destination_folder_finder()
			in_turn(#steps, function(i, done)
				local one = steps[#steps + 1 - i]
				if not one or one.is_back then return done(nil) end
				if is_stopped then return done(way.STOPPED) end
				find_again(one.to_folder_at, one.to_name, one.entity_tag, false, files.is_in_trash(thing.in_folder(reach, one.to_folder_at, one.to_name)) and one.name or one.to_name, function(seen, trouble)
					if not seen then return done(trouble) end
					-- It came out of the trash: the trash takes it again, under a name that it chooses, with what it had noted.
					if one.noted then
						return throw_away(seen, one.to_folder_at, one.to_name, function(again, why)
							if again then one.folder_at, one.name, one.entity_tag, one.is_back = again.to_folder_at, again.to_name, again.entity_tag, true end
							done(not again and why or nil)
						end, one.noted)
					end
					relocate(find_move_destination_folder, seen, one.to_folder_at, one.to_name, one.folder_at, one.name, nil, function(why, entity_tag)
						if not why then one.is_back, one.entity_tag = true, entity_tag end
						done(why)
					end)
				end)
			end, function(why) told(why) end)
		end, forth = function(told)
			is_stopped = false
			local find_move_destination_folder = create_move_destination_folder_finder()
			in_turn(#steps, function(i, done)
				local one = steps[i]
				if not one or not one.is_back then return done(nil) end
				if is_stopped then return done(way.STOPPED) end
				find_again(one.folder_at, one.name, one.entity_tag, false, files.is_in_trash(thing.in_folder(reach, one.folder_at, one.name)) and one.to_name or one.name, function(seen, trouble)
					if not seen then return done(trouble) end
					if files.is_in_trash(thing.in_folder(reach, one.to_folder_at, one.to_name)) then
						return throw_away(seen, one.folder_at, one.name, function(again, why)
							if again then one.to_folder_at, one.to_name, one.entity_tag, one.is_back = again.to_folder_at, again.to_name, again.entity_tag, nil end
							done(not again and why or nil)
						end)
					end
					relocate(find_move_destination_folder, seen, one.folder_at, one.name, one.to_folder_at, one.to_name, nil, function(why, entity_tag)
						if not why then one.is_back, one.entity_tag = nil, entity_tag end
						done(why)
					end)
				end)
			end, function(why) told(why) end)
		end }
	end

	-- Steps for each of several things, whose own progress isn't told, since how many of them are done is.
	local function counting(steps)
		--: is(steps, results.OperationSequenceWithProgress)
		--: returns(results.OperationSequenceWithProgress)
		local out = { set_current_operation = steps.set_current_operation, operation = steps.operation, is_canceled = steps.is_canceled, report_progress = function() end } --: is(out, results.OperationSequenceWithProgress)
		return out
	end

	-- Moves items of one folder to another in batches, from the first on. each(i, item) -> what to move, or nil: nothing more. moved(i, item): after each. told(nil), or told(why): one of them can't be moved
	local BATCH = 500
	local function in_batches(from_at, to_at, each, moved, is_stopped, told)
		--: is(from_at, String); is(to_at, String); is(each, Function({ Number }, { Optional(folders.EntryMoveRequest) })); is(moved, Function({ Number, folders.MovedEntry }, {}))
		--: is(is_stopped, Function({}, { Boolean })); is(told, Told)
		--: returns()
		local ask, at = o.move_all, 0
		if not ask then return told("Moving several items at once isn't supported here.") end
		local function go_on()
			local items = {} --: is(items, List(folders.EntryMoveRequest))
			if not is_stopped() then
				for i = at + 1, at + BATCH do
					local one = each(i)
					if not one then break end
					items[#items + 1] = one
				end
			end
			if #items == 0 then return told(nil) end
			ask(from_at, to_at, items, function(done, why)
				for i, one in ipairs(done) do
					local item = items[i]
					at = at + 1
					if item then o.on_resource_moved(thing.in_folder(reach, from_at, item.name), thing.in_folder(reach, to_at, one.name), one.name) end
					moved(at, one)
				end
				if #done > 0 then
					o.on_folder_content_changed(from_at)
					o.on_folder_content_changed(to_at)
				end
				if why ~= "" then return told(why) end
				if #done < #items then return told("Moving ended unexpectedly.") end
				go_on()
			end)
		end
		go_on()
	end

	-- As `moves`, for many from one folder to another. new_names: where they differ. marks: the status of those that aren't files, as only the same one may be moved back; another file counts as the same (above).
	-- back_count: so many, from the first on, are back where they were.
	local function moves_of_many(text, from_at, to_at, names, new_names, marks, back_count)
		--: is(text, String); is(from_at, String); is(to_at, String); is(names, List(String)); is(new_names, Map(String, String)); is(marks, Map(String, String)); is(back_count, Number)
		--: returns(Change)
		local is_stopped = false
		local function stopped() return is_stopped end
		return { text = text, stop = function() is_stopped = true end, brought = function(is_forth)
			local there = {} --: is(there, List(String))
			for i, name in ipairs(names) do if is_forth == (i > back_count) then there[#there + 1] = is_forth and new_names[name] or name end end
			return all_in(is_forth and to_at or from_at, there)
		end, kept = function()
			local items, renamed_ones, folders = {}, {}, {} --: is(items, List(Json)); is(renamed_ones, Map(String, Json)); is(folders, Map(String, Json))
			for i, name in ipairs(names) do items[i] = name end
			for name, new in pairs(new_names) do renamed_ones[name] = new end
			for name, mark in pairs(marks) do folders[name] = mark end
			return object({ is = "moves of many", text = text, from = from_at, to = to_at, names = list(items), new_names = object(renamed_ones), folders = object(folders), back_count = back_count })
		end, back = function(told)
			local function ended(why) told(why or back_count < #names and way.STOPPED or nil) end
			--: is(ended, Told)
			is_stopped = false
			local first = back_count
			in_batches(to_at, from_at, function(i)
				local name = names[first + i]
				return name and { name = new_names[name] or name, version_tag = marks[name] or "file", destination_name = name } or nil
			end, function() back_count = back_count + 1 end, stopped, ended)
		end, forth = function(told)
			local function ended(why) told(why or back_count > 0 and way.STOPPED or nil) end
			--: is(ended, Told)
			is_stopped = false
			local first = back_count
			in_batches(from_at, to_at, function(i)
				local name = i <= first and names[first + 1 - i] or nil
				return name and { name = name, version_tag = marks[name] or "file", destination_name = "" } or nil
			end, function(i, now)
				local name = names[first + 1 - i]
				if name then new_names[name] = now.name ~= name and now.name or nil end
				back_count = back_count - 1
			end, stopped, ended)
		end }
	end

	local move
	-- If already the first can't be moved this way, they are moved one by one, which can also copy to another disk. So are those of the trash, each of which has to be the same item when it's undone.
	local function move_many(all, many, to_folder_at, verb, told)
		--: is(all, List(Thing)); is(many, way.Many); is(to_folder_at, String); is(verb, String); is(told, Done)
		--: returns(results.Operation)
		local steps, from_at, to_at = results.create_operation_sequence_with_progress(), thing.strip_version(many.folder_at), thing.strip_version(to_folder_at)
		if is_same(from_at, to_at) then
			told(nil, "")
			return steps.operation
		end
		local names, new_names, marks = {}, {}, {} --: is(names, List(String)); is(new_names, Map(String, String)); is(marks, Map(String, String))
		local is_of_trash = files.is_in_trash(many.at(1)) or files.is_in_trash(thing.in_folder(reach, to_at, many.name(1)))
		in_batches(from_at, to_at, function(i) return not is_of_trash and i <= many.count and { name = many.name(i), version_tag = many.status(i), destination_name = "" } or nil end, function(i, now)
			local name = many.name(i)
			names[#names + 1] = name
			if now.name ~= name then new_names[name] = now.name end
			if now.version_tag:match("^%a+") ~= "file" then marks[name] = now.version_tag end
			if i % BATCH == 0 or i == many.count then steps.report_progress({ completed_count = i, total_count = many.count, unit = "files" }) end
		end, steps.is_canceled, function(why)
			local change = #names > 0 and moves_of_many(called(verb, all, #names), from_at, to_at, names, new_names, marks, 0) or nil
			if steps.is_canceled() then return told(change, "Moving was stopped.") end
			local whole = o.many and o.many.whole
			if change or not why and not is_of_trash or not whole then return told(change, why or "") end
			local stop = whole(all, function(each) steps.set_current_operation(move(each, to_folder_at, verb, told)) end)
			steps.set_current_operation({ cancel = function()
				stop()
				told(nil, "Moving was stopped.")
			end })
		end)
		return steps.operation
	end

	function move(all, to_folder_at, verb, told)
		--: is(all, List(Thing)); is(to_folder_at, String); is(verb, String)
		--: is(told, Done)
		--: returns(results.Operation)
		local containing_folder_name = o.find_item_containing_folder(all, to_folder_at)
		if containing_folder_name then
			told(nil, "“" .. containing_folder_name .. "” can't be moved into itself or into a folder inside it.")
			return results.create_operation_sequence().operation
		end
		local many = o.many and o.many.of(all)
		if many then return move_many(all, many, to_folder_at, verb, told) end
		local steps, moved, to_place, running, notes = {}, {}, thing.strip_version(to_folder_at), results.create_operation_sequence_with_progress(), {}
		--: is(steps, List(Step)); is(moved, List(Thing)); is(notes, List(String))
		local inner = #all == 1 and running or counting(running)
		local find_move_destination_folder = create_move_destination_folder_finder()
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			local folder_at, name = thing.split_entry_address(one.address)
			if not folder_at or not name then return done(one.name .. " isn't in a folder.") end
			if is_same(folder_at, to_place) then return done(nil) end
			if running.is_canceled() then return done("Moving was stopped.") end
			local noted = files.trashed(one.address)
			free_name(to_place, name, thing.find_part_of_type(types, one, "folders.folder.Folder") ~= nil, function(free, why)
				if not free then return done(why) end
				version_of(one, function(seen) relocate(find_move_destination_folder, seen, folder_at, name, to_place, free, inner, function(trouble, entity_tag, lost)
					if trouble then return done(trouble) end
					if lost then notes[#notes + 1] = "“" .. name .. "” was moved, but " .. lost end
					steps[#steps + 1] = { folder_at = folder_at, name = name, to_folder_at = to_place, to_name = free, entity_tag = entity_tag, noted = noted }
					moved[#moved + 1] = one
					if #all > 1 then running.report_progress({ completed_count = i, total_count = #all, unit = "files" }) end
					done(nil)
				end) end)
			end)
		end, function(why) told(#steps > 0 and moves(called(verb, moved), steps) or nil, why or notes[1] or "") end)
		return running.operation
	end

	local function put_back(all, told)
		--: is(all, List(BackPlace)); is(told, Done)
		--: returns()
		local steps, moved = {}, {} --: is(steps, List(Step)); is(moved, List(Thing))
		local find_move_destination_folder = create_move_destination_folder_finder()
		in_turn(#all, function(i, done)
			local place = all[i]
			if not place then return done(nil) end
			local one, to_place = place.thing, thing.strip_version(place.folder_at)
			local folder_at, name = thing.split_entry_address(one.address)
			if not folder_at or not name then return done(one.name .. " isn't in a folder.") end
			local noted = files.trashed(one.address)
			free_name(to_place, place.name, thing.find_part_of_type(types, one, "folders.folder.Folder") ~= nil, function(free, why)
				if not free then return done(why) end
				version_of(one, function(seen) relocate(find_move_destination_folder, seen, folder_at, name, to_place, free, nil, function(trouble, entity_tag)
					if trouble then return done(trouble) end
					steps[#steps + 1] = { folder_at = folder_at, name = name, to_folder_at = to_place, to_name = free, entity_tag = entity_tag, noted = noted }
					moved[#moved + 1] = { address = one.address, versioned_address = one.versioned_address, type_name = one.type_name, name = free, value = one.value, can = one.can }
					done(nil)
				end) end)
			end)
		end, function(why) told(#steps > 0 and moves(called("put back", moved), steps) or nil, why or "") end)
	end

	local function remove(all, told)
		--: is(all, List(Thing))
		--: is(told, Done)
		--: returns()
		local steps, moved = {}, {}
		--: is(steps, List(Step)); is(moved, List(Thing))
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			local folder_at, name = thing.split_entry_address(one.address)
			if not folder_at or not name then return done("Only items in a folder can be moved to the trash.") end
			-- It's there already.
			if files.is_in_trash(one.address) then return done(nil) end
			version_of(one, function(seen) throw_away(seen, folder_at, name, function(step, why)
				if not step then return done(why) end
				steps[#steps + 1], moved[#moved + 1] = step, one
				done(nil)
			end) end)
		end, function(why) told(#steps > 0 and moves(called("move", moved) .. " to trash", steps) or nil, why or "") end)
	end

	-- Undo moves the added things to the trash.
	-- gone: the change that did so. entity_tag: the version of each when it was added; "": unknown.
	-- folders: the folder of each; nil: all are in folder_at.
	local function added(text, folder_at, names, entity_tag, gone, folders)
		--: is(text, String); is(folder_at, String)
		--: is(names, List(String)); is(entity_tag, List(String)); is(gone, Optional(Change)); is(folders, Optional(List(String)))
		--: returns(Change)
		local function folder_of(i)
			--: is(i, Number)
			--: returns(String)
			return folders and folders[i] or folder_at
		end
		return { text = text, brought = function(is_forth)
			local out = {} --: is(out, List(way.Brought))
			for i, name in ipairs(is_forth and names or {}) do out[i] = { folder_at = folder_of(i), name = name } end
			return out
		end, kept = function()
			local items, last, marks = {}, gone and gone.kept, {} --: is(items, List(Json)); is(marks, List(Json))
			for i, name in ipairs(names) do items[i], marks[i] = name, entity_tag[i] or "" end
						local fields = { is = "added", text = text, at = folder_at, names = list(items), told_by = list(marks) } --: is(fields, Map(String, Json))
			if folders then
				local places = {} --: is(places, List(Json))
				for i, one in ipairs(folders) do places[i] = one end
				fields.folders = list(places)
			end
			if last then fields.gone = last() end
			return object(fields)
		end, back = function(told)
			local all = {} --: is(all, List(Thing))
			-- Check all of them first, so that either all or none are removed.
			in_turn(#names, function(i, done)
				local name = names[i] or ""
				find_again(folder_of(i), name, entity_tag[i] ~= "" and entity_tag[i] or nil, true, name, function(seen, why)
					if not seen then return done(why) end
					all[#all + 1] = { address = thing.strip_version(seen), versioned_address = seen, type_name = "", name = name, value = {}, can = {} }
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

	local function note_files_written(text, all, told)
		--: is(text, String); is(all, List(way.Brought)); is(told, Done)
		--: returns()
		local names, marks, places, changed = {}, {}, {}, {} --: is(names, List(String)); is(marks, List(String)); is(places, List(String)); is(changed, Set(String))
		for i, one in ipairs(all) do
			local place = thing.strip_version(one.folder_at)
			names[i], places[i] = one.name, place
			if not changed[place] then
				changed[place] = true
				o.on_folder_content_changed(place)
			end
		end
		in_turn(#all, function(i, done)
			look(thing.in_folder(reach, places[i] or "", names[i] or ""), function(there)
				marks[#marks + 1] = there and thing.find_entity_tag(there) or ""
				done(nil)
			end)
		end, function() told(#all > 0 and added(text, places[1] or "", names, marks, nil, places) or nil, "") end)
	end

	local function add_all(all, folder_at, told)
		--: is(all, List(NewItem)); is(folder_at, String)
		--: is(told, Added)
		--: returns()
		local place, names, marks, last_at = thing.strip_version(folder_at), {}, {}, "" --: is(names, List(String)); is(marks, List(String))
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			free_name(place, one.name, one.is_folder, function(free, why)
				if not free then return done(why) end
				one.write(free, function(trouble)
					o.on_folder_content_changed(place)
					local at = thing.in_folder(reach, place, free)
					look(at, function(there)
						-- What of a folder is there, so that it can be undone.
						if trouble and not (there and one.is_folder) then return done(trouble) end
						last_at = at
						names[#names + 1] = free
						marks[#marks + 1] = there and thing.find_entity_tag(there) or ""
						done(trouble)
					end)
				end)
			end)
		end, function(why)
			local first = names[1]
			if not first then return told(nil, why or "", "") end
			told(added(#names == 1 and "add “" .. first .. "”" or "add " .. #names .. " items", place, names, marks, nil), why or "", last_at)
		end)
	end

	-- properties: for the new file; one that can't be kept there is left out.
	local function add(name, content, folder_at, told, properties)
		--: is(name, String); is(content, Content); is(folder_at, String)
		--: is(told, Added); is(properties, Optional(List(property.TextProperty)))
		--: returns()
		folder_at = thing.strip_version(folder_at)
		add_all({ { name = name, is_folder = false, write = function(free, report_write_outcome)
			-- It is written under a free name. Why that failed is said with the name that was asked for.
			local report_write_outcome_naming_requested_file = function(why)
				report_write_outcome(why and text_operations.replace_first_occurrence(why, free, name))
			end --: is(report_write_outcome_naming_requested_file, Told)
			if type(content) ~= "string" then return content(folder_at, free, report_write_outcome_naming_requested_file) end
			reach.call(folder_at, "add_file", folder_change_json_codecs.new_file_json_codec.write({ name = free, content = content }, ""), function(result)
				if result.discriminator ~= "done" then return why_into(folder_at, results.error_message_from_result(result), report_write_outcome_naming_requested_file) end
				local all = properties or {}
				if #all == 0 then return report_write_outcome_naming_requested_file(nil) end
				look(thing.in_folder(reach, thing.strip_version(folder_at), free), function(new)
					in_turn(#all, function(i, done)
						local one, file = all[i], new and thing.find_part_of_type(types, new, "files.file.File")
						if not one or not file or not file.can.set_property then return done(nil) end
						reach.call(file.address, "set_property", folder_change_json_codecs.text_property_json_codec.write(one, ""), function() done(nil) end)
					end, report_write_outcome_naming_requested_file)
				end)
			end)
		end } }, folder_at, told)
	end

	-- The content of an item that isn't on a disk of this computer, or goes to such a place.
	local function copy_content(one, folder_at, told)
		--: is(one, Thing); is(folder_at, String)
		--: is(told, Function({ Optional(String), Optional(String) }, {}))
		--: returns()
		local file = thing.find_part_of_type(types, one, "files.file.File")
		if not file then return told("Only files can be copied between these places.", nil) end
		reach.call(file.address, "read", nil, function(read)
			local content = read.discriminator == "done" and read.value.value or nil
			if type(content) ~= "string" then return told("Can't read the file.", nil) end
			add(one.name, content, folder_at, function(change, why, at)
				if not change then return told(why, nil) end
				local _, name = thing.split_entry_address(at)
				told(nil, name or one.name)
			end)
		end)
	end

	-- told(why, name): both if it was copied only partly.
	local function copy_one(steps, one, folder_at, told)
		--: is(steps, results.OperationSequenceWithProgress); is(one, Thing); is(folder_at, String)
		--: is(told, Function({ Optional(String), Optional(String) }, {}))
		--: returns()
		local is_folder, place = thing.find_part_of_type(types, one, "folders.folder.Folder") ~= nil, thing.strip_version(folder_at)
		free_name(place, one.name, is_folder, function(free, trouble)
			if not free then return told(trouble, nil) end
			local running = files.copy(one, folder_at, free, function(why, losses, unfinished)
				if why and not unfinished then return told(why, nil) end
				-- What of it is there, so that it can be undone.
				if why then return look(thing.in_folder(reach, place, unfinished or ""), function(there) told(why, there and is_folder and unfinished or nil) end) end
				told(losses_text("copied", losses), free)
			end)
			if not running then return copy_content(one, folder_at, told) end
			local follow = running.subscribe_to_progress
			if follow then follow(steps.report_progress) end
			steps.set_current_operation(running)
		end)
	end

	-- text: what undo calls it; nil: a copy.
	local function copy_as(all, folder_at, text, told)
		--: is(all, List(Thing)); is(folder_at, String); is(text, Optional(String))
		--: is(told, Done)
		--: returns(results.Operation)
		local steps, names, marks = results.create_operation_sequence_with_progress(), {}, {} --: is(names, List(String)); is(marks, List(String))
		local inner = #all == 1 and steps or counting(steps)
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			if steps.is_canceled() then return done("Copying was stopped.") end
			copy_one(inner, one, folder_at, function(why, name)
				local text = why and (steps.is_canceled() and "Copying was stopped." or one.name .. ": " .. why) or nil
				if not name then return done(text) end
				local place = thing.strip_version(folder_at)
				o.on_folder_content_changed(place)
				names[#names + 1] = name
				if #all > 1 then steps.report_progress({ completed_count = i, total_count = #all, unit = "files" }) end
				look(thing.in_folder(reach, place, name), function(there)
					marks[#marks + 1] = there and thing.find_entity_tag(there) or ""
					done(text)
				end)
			end)
		end, function(why)
			o.on_folder_content_changed(thing.strip_version(folder_at))
			told(#names > 0 and added(text or called("copy", all), thing.strip_version(folder_at), names, marks, nil) or nil, why or "")
		end)
		return steps.operation
	end
	local function copy(all, folder_at, told)
		--: is(all, List(Thing)); is(folder_at, String); is(told, Done)
		--: returns(results.Operation)
		return copy_as(all, folder_at, nil, told)
	end

	local function unpack(one, told)
		--: is(one, Thing); is(told, Done)
		--: returns(results.Operation)
		local steps = results.create_operation_sequence_with_progress()
		local folder_at, inside_at = thing.split_entry_address(one.address), files.inside_at(thing.strip_version(one.address))
		if not folder_at or not inside_at then
			told(nil, "“" .. one.name .. "” can't be extracted here.")
			return steps.operation
		end
		thing.list(reach, types, inside_at, function(all, why)
			if not all then return told(nil, why) end
			if steps.is_canceled() then return told(nil, "Extracting was stopped.") end
			local what = all --: is(what, List(Thing))
			if #all ~= 1 then
				-- "photos.tar.gz" is a "photos.tar" that was packed once more.
				local stem = one.name:match("^(.+)%.[^.]+$") or one.name
				what = { { address = inside_at, versioned_address = inside_at, type_name = "folders.folder.Folder", name = stem:match("^(.+)%.tar$") or stem, value = {}, can = {} } }
			end
			local running = copy_as(what, folder_at, called("extract", { one }), function(change, trouble) told(change, trouble == "Copying was stopped." and "Extracting was stopped." or trouble) end)
			local follow = running.subscribe_to_progress
			if follow then follow(steps.report_progress) end
			steps.set_current_operation(running)
		end)
		return steps.operation
	end

	local function pack(all, folder_at, name, format, told)
		--: is(all, List(Thing)); is(folder_at, String); is(name, String); is(format, String); is(told, Done)
		--: returns(results.Operation)
		local steps, place, make = results.create_operation_sequence_with_progress(), thing.strip_version(folder_at), files.pack
		free_name(place, name, false, function(free, trouble)
			if not free then return told(nil, trouble) end
			if steps.is_canceled() then return told(nil, "Compressing was stopped.") end
			local running = make and make(all, folder_at, free, format, function(why, losses)
				if why then return told(nil, steps.is_canceled() and "Compressing was stopped." or "Can't compress: " .. why) end
				o.on_folder_content_changed(place)
				look(thing.in_folder(reach, place, free), function(there)
					told(added(called("compress", all, nil), place, { free }, { there and thing.find_entity_tag(there) or "" }, nil), losses_text("compressed", losses) or "")
				end)
			end)
			if not running then return told(nil, "Only files and folders on this computer can be compressed.") end
			local follow = running.subscribe_to_progress
			if follow then follow(steps.report_progress) end
			steps.set_current_operation(running)
		end)
		return steps.operation
	end

	local function put_in_trash(at, content, told)
		--: is(at, String); is(content, String)
		--: is(told, Told)
		--: returns()
		files.keep_in_trash(at, content, told)
	end

	-- A function's parameters as the needs of an action; nil if there is one that the user can't be asked for.
	local function needs_of(takes, one)
		--: is(takes, Optional(described.TypeExpression))
		--: is(one, Thing)
		--: returns(Optional(List(invoking.ActionParameter)))
		local out = {} --: is(out, List(invoking.ActionParameter))
		if not takes then return out end
		-- A password is asked for as a text that isn't shown while it's typed.
		if takes.discriminator == "text" then return { { name = "", value_type = takes.sensitivity == "a password" and "password" or "text" } } end
		if takes.discriminator ~= "type" then return nil end
		local record = types[takes.name]
		if not record or record.discriminator ~= "record" then return nil end
		if #record.functions > 0 then return { { name = "", value_type = takes.name } } end
		for _, field in ipairs(record.fields) do
			local kind = field.data_type
			if kind.discriminator == "text" then
				if one.value[field.name] == nil then out[#out + 1] = { name = field.name, value_type = "text" } end
			elseif kind.discriminator == "type" then out[#out + 1] = { name = field.name, value_type = kind.name }
			else return nil end
		end
		return out
	end

	-- entity_tag: the version of the renamed thing, after the renaming or its undo; nil: unknown.
	local function renamed(folder_at, old, new, entity_tag)
		--: is(folder_at, String); is(old, String); is(new, String); is(entity_tag, Optional(String))
		--: returns(Change)
		local function rename(from, to, told)
			--: is(from, String); is(to, String)
			--: is(told, Told)
			--: returns()
			local at, to_at = thing.in_folder(reach, folder_at, from), thing.in_folder(reach, folder_at, to)
			find_again(folder_at, from, entity_tag, false, from, function(seen, trouble)
				if not seen then return told(trouble) end
				reach.call(seen, "rename", to, function(result)
					if result.discriminator ~= "done" then return why_not(folder_at, to, results.error_message_from_result(result), function(why) why_with(seen, from, why or "", told) end) end
					o.on_resource_moved(at, to_at, to)
					o.on_folder_content_changed(folder_at)
					look(to_at, function(one)
						entity_tag = one and thing.find_entity_tag(one)
						told(nil)
					end)
				end)
			end)
		end
		return { text = "rename “" .. old .. "”", brought = function(is_forth) return all_in(folder_at, { is_forth and new or old }) end, kept = function() return object(with_mark({ is = "renamed", at = folder_at, old = old, new = new }, entity_tag)) end,
			back = function(told) rename(new, old, function(why) told(why) end) end, forth = function(told) rename(old, new, function(why) told(why) end) end }
	end

	local function new_folder(at, name, entity_tag)
		--: is(at, String); is(name, String); is(entity_tag, Optional(String))
		--: returns(Change)
		return { text = "create folder “" .. name .. "”", brought = function(is_forth) return is_forth and all_in(at, { name }) or {} end, kept = function() return object(with_mark({ is = "new folder", at = at, name = name }, entity_tag)) end, back = function(told)
			local own = thing.in_folder(reach, at, name)
			find_again(at, name, entity_tag, true, name, function(seen, trouble)
				if not seen then return told(trouble) end
				reach.call(seen, "remove_if_empty", nil, function(result)
					o.on_folder_content_changed(at)
					if result.discriminator == "done" then return told(nil) end
					thing.list(reach, types, own, function(all)
						if all and #all > 0 then return told("The folder isn't empty.") end
						why_with(seen, name, results.error_message_from_result(result), function(why) told(why) end)
					end)
				end)
			end)
		end, forth = function(told)
			reach.call(at, "add_folder", name, function(result)
				o.on_folder_content_changed(at)
				if result.discriminator ~= "done" then return told(results.error_message_from_result(result)) end
				look(thing.in_folder(reach, at, name), function(one)
					entity_tag = one and thing.find_entity_tag(one)
					told(nil)
				end)
			end)
		end }
	end

	local function add_link(folder_at, name, leads_to, told)
		--: is(folder_at, String); is(name, String); is(leads_to, String)
		--: is(told, Function({ Optional(NewLink), Optional(String) }, {}))
		--: returns()
		reach.call(folder_at, "add_link", folder_change_json_codecs.new_link_json_codec.write({ name = name, link_target = leads_to }, ""), function(result)
			if result.discriminator ~= "done" then return why_not(folder_at, name, results.error_message_from_result(result), function(why) told(nil, why) end) end
			look(thing.in_folder(reach, folder_at, name), function(there) told({ name = name, leads_to = leads_to, entity_tag = there and thing.find_entity_tag(there) or "" }, nil) end)
		end)
	end
	-- links: what is or was created in the folder. entity_tag: "": unknown.
	local function linked(text, folder_at, links)
		--: is(text, String); is(folder_at, String); is(links, List(NewLink))
		--: returns(Change)
		local names = {} --: is(names, List(String))
		for i, one in ipairs(links) do names[i] = one.name end
		return { text = text, brought = function(is_forth) return is_forth and all_in(folder_at, names) or {} end, kept = function()
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(links) do items[i] = object({ name = one.name, leads_to = one.leads_to, told_by = one.entity_tag }) end
			return object({ is = "linked", text = text, at = folder_at, links = list(items) })
		end, back = function(told)
			local all = {} --: is(all, List(String))
			-- Check all of them first, so that either all or none are removed.
			in_turn(#links, function(i, done)
				local one = links[i]
				if not one then return done(nil) end
				find_again(folder_at, one.name, one.entity_tag ~= "" and one.entity_tag or nil, true, one.name, function(seen, why)
					if not seen then return done(why) end
					all[#all + 1] = seen
					done(nil)
				end)
			end, function(why)
				if why then return told(why) end
				in_turn(#all, function(i, done)
					local seen, one = all[i], links[i]
					if not seen or not one then return done(nil) end
					reach.call(seen, "remove", nil, function(result)
						if result.discriminator == "done" then return done(nil) end
						why_with(seen, one.name, results.error_message_from_result(result), done)
					end)
				end, function(trouble)
					o.on_folder_content_changed(folder_at)
					told(trouble)
				end)
			end)
		end, forth = function(told)
			in_turn(#links, function(i, done)
				local one = links[i]
				if not one then return done(nil) end
				add_link(folder_at, one.name, one.leads_to, function(made, why)
					if made then one.leads_to, one.entity_tag = made.leads_to, made.entity_tag end
					done(why)
				end)
			end, function(why)
				o.on_folder_content_changed(folder_at)
				told(why)
			end)
		end }
	end

	-- Links lead to the path as it is now, as file managers create them.
	local function link(all, to_folder_at, told)
		--: is(all, List(Thing)); is(to_folder_at, String); is(told, Done)
		--: returns()
		local place, links, path_of = thing.strip_version(to_folder_at), {}, o.path_of --: is(links, List(NewLink))
		in_turn(#all, function(i, done)
			local one = all[i]
			if not one then return done(nil) end
			local path = path_of and path_of(one.address)
			if not path then return done("Can't create a link to “" .. one.name .. "”: it isn't on this computer's disk.") end
			free_name(place, one.name, thing.find_part_of_type(types, one, "folders.folder.Folder") ~= nil, function(free, why)
				if not free then return done(why) end
				add_link(place, free, path, function(made, trouble)
					links[#links + 1] = made
					done(trouble)
				end)
			end)
		end, function(why)
			o.on_folder_content_changed(place)
			local first = links[1]
			told(first and linked("create " .. (#links == 1 and "link “" .. first.name .. "”" or #links .. " links"), place, links) or nil, why or "")
		end)
	end

	local function again(data)
		--: is(data, Json)
		--: returns(Optional(Change))
		local f = values.expect_fields(data)
		-- A View's own changes don't have it.
		local kind = f.is
		-- Earlier versions of the program didn't store it.
		local function read_entity_tag(value)
			--: is(value, Optional(Json))
			--: returns(Optional(String))
			return type(value) == "string" and value ~= "" and value or nil
		end
		if kind == "moves" then
			local steps = {} --: is(steps, List(Step))
			for i, one in ipairs(values.expect_items(f.steps)) do
				local s = values.expect_fields(one)
				local n, noted = s.noted, nil --: is(noted, Optional(Noted))
				local of = type(n) == "table" and n.discriminator == "object" and n.fields or nil
				if of then
					local at, time = of.trashed_at_unix_seconds, nil --: is(time, Optional(Number))
					if type(at) == "number" then time = at end
					noted = { path = values.expect_text(of.path), origin = values.expect_text(of.origin), trashed_at_unix_seconds = time }
				end
				steps[i] = { folder_at = values.expect_text(s.folder_at), name = values.expect_text(s.name), to_folder_at = values.expect_text(s.to_folder_at), to_name = values.expect_text(s.to_name), is_back = s.is_back == true or nil, entity_tag = read_entity_tag(s.told_by), noted = noted }
			end
			return moves(values.expect_text(f.text), steps)
		elseif kind == "moves of many" then
			local names, new_names, folders = {}, {}, {} --: is(names, List(String)); is(new_names, Map(String, String)); is(folders, Map(String, String))
			for i, one in ipairs(values.expect_items(f.names)) do names[i] = values.expect_text(one) end
			for name, one in pairs(values.expect_fields(f.new_names)) do new_names[name] = values.expect_text(one) end
			for name, one in pairs(values.expect_fields(f.folders)) do folders[name] = values.expect_text(one) end
			return moves_of_many(values.expect_text(f.text), values.expect_text(f.from), values.expect_text(f.to), names, new_names, folders, values.expect_number(f.back_count))
		elseif kind == "added" then
			local names = {} --: is(names, List(String))
			for i, name in ipairs(values.expect_items(f.names)) do names[i] = values.expect_text(name) end
			local marks = {} --: is(marks, List(String))
			for i, one in ipairs(values.is_list(f.told_by) and values.expect_items(f.told_by) or {}) do marks[i] = read_entity_tag(one) or "" end
			local folders = nil --: is(folders, Optional(List(String)))
			if values.is_list(f.folders) then
				local places = {} --: is(places, List(String))
				for i, one in ipairs(values.expect_items(f.folders)) do places[i] = values.expect_text(one) end
				folders = places
			end
						local gone = f.gone
			return added(values.expect_text(f.text), values.expect_text(f.at), names, marks, gone ~= nil and again(gone) or nil, folders)
		elseif kind == "linked" then
			local links = {} --: is(links, List(NewLink))
			for i, one in ipairs(values.expect_items(f.links)) do
				local s = values.expect_fields(one)
				links[i] = { name = values.expect_text(s.name), leads_to = values.expect_text(s.leads_to), entity_tag = values.expect_text(s.told_by) }
			end
			return linked(values.expect_text(f.text), values.expect_text(f.at), links)
		elseif kind == "renamed" then return renamed(values.expect_text(f.at), values.expect_text(f.old), values.expect_text(f.new), read_entity_tag(f.told_by))
		elseif kind == "new folder" then return new_folder(values.expect_text(f.at), values.expect_text(f.name), read_entity_tag(f.told_by)) end
		return nil
	end

	-- The change for a call, by the function's name, with undo if it's known how.
	local function done(one, name, given, tell, finish)
		--: is(one, Thing); is(name, String); is(given, Json); is(tell, Done)
		--: is(finish, Function({}, {}))
		--: returns()
		local folder_at, old = thing.split_entry_address(one.address)
		if name == "rename" and folder_at and old and type(given) == "string" then
			local to_at = thing.in_folder(reach, folder_at, given)
			o.on_resource_moved(one.address, to_at, given)
			o.on_folder_content_changed(folder_at)
			return look(to_at, function(now)
				tell(renamed(folder_at, old, given, now and thing.find_entity_tag(now)), "")
				finish()
			end)
		elseif name == "add_folder" and type(given) == "string" then
			o.on_folder_content_changed(one.address)
			return look(thing.in_folder(reach, one.address, given), function(now)
				tell(new_folder(one.address, given, now and thing.find_entity_tag(now)), "")
				finish()
			end)
		end
		o.on_folder_content_changed(folder_at or one.address)
		finish()
	end

	local function actions_of(all, tell, mover)
		--: is(mover, Optional(Mover))
		--: is(all, List(Thing))
		--: is(tell, Done)
		--: returns(List(invoking.Action))
		local out, first = {}, all[1]
		--: is(out, List(invoking.Action))
		local record = first and thing.record(types, first)
		if not first or not record then return out end
		for _, can in ipairs(record.functions) do
			local name, is_wanted = can.name, o.is_user_facing_function(can.name) and can.response_type == "called"
			for _, one in ipairs(all) do is_wanted = is_wanted and one.can[name] == true end
			local needs = is_wanted and needs_of(can.parameter_type, first) or nil
			-- A name or other text can't apply to several things.
			if needs and #all > 1 then for _, need in ipairs(needs) do if need.value_type == "text" or need.value_type == "password" then needs = nil break end end end
			if needs then
				local asked = needs
				out[#out + 1] = { id = name, required_parameters = asked, run = function(args, context)
					local function finish(change, why)
						--: is(change, Optional(Change)); is(why, String)
						tell(change, why)
						context.finish()
					end
					--: is(finish, Done)
					local folder_at = args.folder
					if name == "move_to" and type(folder_at) == "string" then
						if mover then return mover(all, folder_at, finish) end
						move(all, folder_at, "move", finish)
						return
					end
					in_turn(#all, function(i, told)
						local one = all[i]
						if not one then return told(nil) end
						local given = args[""]
						if #asked > 0 and given == nil then
							local fields = {} --: is(fields, Map(String, Json))
							for _, need in ipairs(asked) do fields[need.name] = args[need.name] end
							local takes = can.parameter_type
							local type_ = takes and takes.discriminator == "type" and types[takes.name] or nil
							if type_ and type_.discriminator == "record" then
								for _, field in ipairs(type_.fields) do if fields[field.name] == nil then fields[field.name] = one.value[field.name] end end
							else fields = {} end
							given = object(fields)
						end
						version_of(one, function(seen) reach.call(seen, name, given, function(result)
							if result.discriminator ~= "done" then return why_with(seen, one.name, results.error_message_from_result(result), told) end
							done(one, name, given or "", tell, function() told(nil) end)
						end) end)
					end, function(why) finish(nil, why or "") end)
				end }
			end
		end
		return out
	end

	return { link = link, unpack = unpack, pack = pack, actions_of = actions_of, move = move, copy = copy, remove = remove, create_file = add, note_files_written = note_files_written, add_all = add_all, put_in_trash = put_in_trash, put_back = put_back, again = again }
end

return M
