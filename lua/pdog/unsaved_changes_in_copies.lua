-- Connects what copies, drags and shares files with the unsaved changes of this program's windows, so that a copy contains what the
-- person sees (pdog.unsaved_file_contents).
--
-- The key of a file is its path where it's a file on this computer, and its address without a version otherwise, as in what keeps
-- the unsaved changes (pdog.address_references).
--: local doing = require("pdog.undoable_actions")
--: local draft_actions = require("pdog.undoable_actions_for_drafts")
--: local pasting = require("pdog.clipboard_actions")
--: local offers_module = require("pdog.offers_with_unsaved_changes")
--: local copying_module = require("pdog.copying_with_unsaved_changes")
local reaching = require("pdog.resource_client")
local selections = require("window.data_exchange")
local thing = require("pdog.resource")
--: local thing_windows = require("pdog.resource_window")
local unsaved_file_contents = require("pdog.unsaved_file_contents")
local way = require("pdog.viewer")

local M = {}

--: local Thing = thing.Resource
--: local Own = thing_windows.ResourceWindow

--: UnsavedChangesInCopies = {
--:   include_unsaved_changes_in_offer = Function({ selections.DataSource, List(Thing), String, Optional(Own) }, { selections.DataSource, Optional(unsaved_file_contents.CapturedFileContents) }),
--:   find_captured_contents_of_offer = Function({ Map(String, Boolean) }, { Optional(unsaved_file_contents.CapturedFileContents) }),
--:   is_offer_with_unshared_unsaved_changes = Function({ Map(String, Boolean) }, { Boolean }),
--:   prepare_copy_of_things = pasting.PrepareCopyWithUnsavedChanges,
--:   check_contains_all_changes = Function({ String, Optional(unsaved_file_contents.ShownFileContent), Function({ Boolean }, {}) }, {}),
--:   create_files_for_other_programs = Function({ List(Thing), Boolean, Function({ Map(Number, String) }, {}) }, {}),
--: }

-- list_resource_windows(): the one that a file list brings forward for a file comes first among those of the file. open_view_without_window:
-- as in pdog.unsaved_file_contents, by key. find_thing_by_file_key(key, on_found): on_found(the thing), or on_found(nil, why not).
-- create_folder_for_copies(): the path of a new empty folder for files that other programs read. create_file_for_other_programs(name, bytes, original_path):
-- the path of a new file with them. is_draft_path(path): whether the file there has no place yet (docs/capture.md).
-- create_undoable_actions_over_files(files): the program's undoable actions, over these file operations.
-- set_copied_drafts_aside: as in pdog.undoable_actions_for_drafts.

--: UnsavedChangesInCopiesDependencies = {
--:   create_unsaved_file_contents_reader = Function({ Function({}, { List(unsaved_file_contents.OpenFileWindow) }) }, { unsaved_file_contents.UnsavedFileContents }),
--:   create_offers_with_unsaved_changes = Function({ offers_module.OtherProgramAccessForCopies, unsaved_file_contents.UnsavedFileContents, Function({ String, unsaved_file_contents.CapturedFile, Function({ Optional(String) }, {}) }, {}) }, { offers_module.UnsavedChangesInOffers }),
--:   create_files_writing_unsaved_changes = Function({ copying_module.DiskFileAccessForCopies, Map(String, unsaved_file_contents.CapturedFile) }, { doing.Files }),
--:   disk_file_access_for_copies = copying_module.DiskFileAccessForCopies,
--:   other_program_access_for_copies = offers_module.OtherProgramAccessForCopies,
--:   list_resource_windows = Function({}, { List(Own) }),
--:   find_thing_by_file_key = Function({ String, Function({ Optional(Thing), String }, {}) }, {}),
--:   program_undoable_actions = doing.UndoableActions,
--:   create_undoable_actions_over_files = Function({ doing.Files }, { doing.UndoableActions }),
--:   set_copied_drafts_aside = Function({ doing.UndoableActions, Map(String, unsaved_file_contents.CapturedFile) }, { doing.UndoableActions }),
--: }
--: is_data_type(UnsavedChangesInCopiesDependencies); extends(UnsavedChangesInCopiesDependencies, draft_actions.SetCopiedDraftsAsideDependency)
--: extends(UnsavedChangesInCopies, unsaved_file_contents.UnsavedChangesCheck)

local function name_things_by_shown_content(things, captured_files, key_of_file_address)
	--: is(things, List(Thing)); is(captured_files, Map(String, unsaved_file_contents.CapturedFile)); is(key_of_file_address, Function({ String }, { String }))
	--: returns(List(Thing))
	local named = {} --: is(named, List(Thing))
	for i, one in ipairs(things) do
		local captured = captured_files[key_of_file_address(thing.strip_version(one.address))]
		local shown_content = captured and captured.shown_content
		if shown_content and shown_content.shown_file_name ~= one.name then
			local renamed = { address = one.address, versioned_address = one.versioned_address, type_name = one.type_name, name = shown_content.shown_file_name, value = one.value, can = one.can } --: is(renamed, Thing)
			named[i] = renamed
		else named[i] = one end
	end
	return named
end

function M.create_unsaved_changes_in_copies(dependencies)
	--: is(dependencies, UnsavedChangesInCopiesDependencies)
	--: returns(UnsavedChangesInCopies)
	local disk_file_access, other_program_access = dependencies.disk_file_access_for_copies, dependencies.other_program_access_for_copies
	local key_of_file_address = disk_file_access.key_of_file_address

	local unsaved_file_contents_reader = dependencies.create_unsaved_file_contents_reader(function()
		local open_windows = {} --: is(open_windows, List(unsaved_file_contents.OpenFileWindow))
		for _, own in ipairs(dependencies.list_resource_windows()) do
			if own.folder() or own.against then continue end
			open_windows[#open_windows + 1] = { window_file_path = key_of_file_address(own.resource.address), window_has_unsaved_changes = own.is_unsaved, tell_window_content = own.tell_content_shown_in_window }
		end
		return open_windows
	end)

	local function keys_of(things)
		--: is(things, List(Thing))
		--: returns(List(String))
		local keys = {} --: is(keys, List(String))
		for i, one in ipairs(things) do keys[i] = key_of_file_address(thing.strip_version(one.address)) end
		return keys
	end

	local function create_files_writing(captured_files)
		--: is(captured_files, Map(String, unsaved_file_contents.CapturedFile))
		--: returns(doing.Files)
		return dependencies.create_files_writing_unsaved_changes(disk_file_access, captured_files)
	end

	local function copy_folder_for_other_programs(path, captured, on_copied)
		--: is(path, String); is(captured, unsaved_file_contents.CapturedFile); is(on_copied, Function({ Optional(String) }, {}))
		--: returns()
		local folder_path, why_not = disk_file_access.create_folder_for_copies()
		local function fail(why)
			--: is(why, String)
			--: returns()
			other_program_access.report_unsaved_changes_problem(why)
			on_copied(nil)
		end
		if not folder_path then return fail(why_not) end
		dependencies.find_thing_by_file_key(path, function(one, why)
			if not one then return fail(why) end
			local writing = create_files_writing({ [path] = captured })
			local running = writing.copy(one, disk_file_access.folder_address_of_disk_path(folder_path), one.name, function(trouble)
				if trouble then return fail(trouble) end
				on_copied(folder_path .. "/" .. one.name)
			end)
			if not running then fail("“" .. one.name .. "” can't be copied.") end
		end)
	end

	local unsaved_changes_offers = dependencies.create_offers_with_unsaved_changes(other_program_access, unsaved_file_contents_reader, copy_folder_for_other_programs)

	local unsaved_changes_in_copies = {
		check_contains_all_changes = unsaved_file_contents_reader.check_contains_all_changes,
		include_unsaved_changes_in_offer = function(offered, things, verb, from_window)
			local window_content = nil --: is(window_content, Optional(unsaved_file_contents.ResourceWindowShownContent))
			if from_window and not from_window.folder() and not from_window.against then
				local path = key_of_file_address(from_window.resource.address)
				window_content = { window_content_path = path, window_content_has_unsaved_changes = from_window.is_unsaved() or unsaved_file_contents_reader.is_draft_file_path(path), window_content_given = from_window.tell_content_shown_in_window() }
			end
			return unsaved_changes_offers.include_unsaved_changes(offered, keys_of(things), verb, window_content)
		end,
		find_captured_contents_of_offer = unsaved_changes_offers.find_captured_file_contents,
		is_offer_with_unshared_unsaved_changes = unsaved_changes_offers.has_unshared_unsaved_changes,
		prepare_copy_of_things = function(things, captured_file_contents, on_prepared, on_failed)
			local captured = captured_file_contents or unsaved_file_contents_reader.capture_file_contents(keys_of(things), nil)
			captured.read_captured_files(function(captured_files, why)
				if not captured_files then return on_failed(why) end
				local has_changes = false
				for _, captured_file in pairs(captured_files) do has_changes = has_changes or captured_file.shown_content ~= nil or #captured_file.changed_files_inside > 0 end
				local copying_actions = has_changes and dependencies.create_undoable_actions_over_files(create_files_writing(captured_files)) or dependencies.program_undoable_actions
				on_prepared(has_changes and name_things_by_shown_content(things, captured_files, key_of_file_address) or things, dependencies.set_copied_drafts_aside(copying_actions, captured_files))
			end)
		end,
		create_files_for_other_programs = function(things, is_only_drafts, on_created)
			local paths, chosen = keys_of(things), {} --: is(chosen, List(String))
			for _, path in ipairs(paths) do
				if unsaved_file_contents_reader.is_draft_file_path(path) or not is_only_drafts and unsaved_file_contents_reader.has_any_unsaved_changes({ path }) then chosen[#chosen + 1] = path end
			end
			if #chosen == 0 then return on_created({}) end
			unsaved_file_contents_reader.capture_file_contents(chosen, nil).read_captured_files(function(captured_files, why)
				if not captured_files then
					other_program_access.report_unsaved_changes_problem(why)
					return
				end
				local created = {} --: is(created, Map(Number, String))
				local function create(i)
					--: is(i, Number)
					--: returns()
					local path = paths[i]
					if not path then return on_created(created) end
					local captured = captured_files[path]
					local shown_content = captured and captured.shown_content
					if shown_content then
						local new_path = other_program_access.create_file_for_other_programs(shown_content.shown_file_name, shown_content.shown_file_bytes, path)
						created[i] = new_path and other_program_access.show_path_to_other_programs(new_path)
						if not created[i] then return other_program_access.report_unsaved_changes_problem("Can't create a file with the unsaved changes.") end
					elseif captured and #captured.changed_files_inside > 0 then
						return copy_folder_for_other_programs(path, captured, function(new_path)
							if not new_path then return end
							created[i] = other_program_access.show_path_to_other_programs(new_path)
							create(i + 1)
						end)
					end
					create(i + 1)
				end
				create(1)
			end)
		end,
	} --: is(unsaved_changes_in_copies, UnsavedChangesInCopies)
	return unsaved_changes_in_copies
end

return M
