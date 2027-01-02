-- What the undoable actions for drafts use of the app (pdog.undoable_actions_for_drafts, DraftAccess): the files of the drafts, the
-- windows that show them, and what is kept of them.
--
--   create_draft_access(dependencies) -> DraftAccess
--: local draft_actions = require("pdog.undoable_actions_for_drafts")
--: local draft_files_module = require("pdog.draft_files")
--: local drafts_set_aside_module = require("pdog.drafts_set_aside")
--: local file_replacing = require("pdog.replacing_shown_files")
--: local copies_module = require("pdog.unsaved_changes_in_copies")
--: local screenshot_draft_storages = require("image.screenshot_draft_storage")
--: local undoable = require("pdog.undoable_actions")
--: local resource_windows = require("pdog.resource_window")
local edited_texts = require("pdog.edited_texts")
local viewers = require("pdog.viewer")

local M = {}

-- key_of_file_address: the path on a disk of this computer, as for all drafts. address_of_path: the reverse.
-- list_windows_of_file: as in pdog.replacing_shown_files. tell_file_moved(from_address, to_address): what is kept of the file follows.
-- remove_from_recent_lists(address): of what was open. write_draft_file(path, bytes) -> nil, or why not. delete_draft_file(path).
-- create_drafts_folder() -> its path, or nil. adjust_active_operation_count(by): the app doesn't end while there are any.
-- on_state_changed(): what is kept beyond a run has to be written.
--: DraftAccessDependencies = {
--:   draft_files = draft_files_module.DraftFiles,
--:   drafts_set_aside = drafts_set_aside_module.DraftsSetAside,
--:   shown_file_replacer = draft_actions.ShownFileReplacer,
--:   unsaved_changes_in_copies = copies_module.UnsavedChangesInCopies,
--:   underlying_undoable_actions = undoable.UndoableActions,
--:   kept_file_states = edited_texts.Written_,
--:   large_selection_access = viewers.Manys,
--:   key_of_file_address = Function({ String }, { String }),
--:   draft_address_of_path = Function({ String }, { String }),
--:   folder_address_of_path = Function({ String }, { String }),
--:   create_address_in_folder = Function({ String, String }, { String }),
--:   list_windows_of_file = Function({ String }, { List(resource_windows.ResourceWindow) }),
--:   is_external_question_open = Function({ String }, { Boolean }),
--:   wait_until_screenshot_draft_is_stored = Function({ String, Function({ Optional(String) }, {}) }, {}),
--:   create_png_of_screenshot_draft = Function({ String, Function({ Optional(String), String }, {}) }, {}),
--:   create_drafts_folder = Function({}, { Optional(String), Optional(String) }),
--:   write_draft_file = Function({ String, String }, { Optional(String) }),
--:   delete_draft_file = Function({ String }, {}),
--:   does_draft_path_exist = Function({ String }, { Boolean }),
--:   tell_file_moved = Function({ String, String }, {}),
--:   remove_from_recent_lists = Function({ String }, {}),
--:   adjust_png_encoding_count = Function({ Number }, {}),
--:   on_kept_draft_data_changed = Function({}, {}),
--: }
--: is_data_type(DraftAccessDependencies); extends(DraftAccessDependencies, draft_actions.FolderAndQuestionAccess); extends(DraftAccessDependencies, file_replacing.ShownFileAccess)
--: extends(DraftAccessDependencies, drafts_set_aside_module.DraftsSetAsideDependency); extends(DraftAccessDependencies, screenshot_draft_storages.StoredScreenshotDraftAccess)

function M.create_draft_access(dependencies)
	--: is(dependencies, DraftAccessDependencies)
	--: returns(draft_actions.DraftAccess)
	local draft_files, drafts_set_aside, unsaved_changes_in_copies, path_of = dependencies.draft_files, dependencies.drafts_set_aside, dependencies.unsaved_changes_in_copies, dependencies.key_of_file_address

	local function create_png_draft(screenshot_draft_address, wanted_png_address, on_created)
		--: is(screenshot_draft_address, String); is(wanted_png_address, Optional(String)); is(on_created, Function({ Optional(String), String }, {}))
		--: returns()
		dependencies.adjust_png_encoding_count(1)
		dependencies.create_png_of_screenshot_draft(path_of(screenshot_draft_address), function(png_bytes, why)
			dependencies.adjust_png_encoding_count(-1)
			if not png_bytes then return on_created(nil, why) end
			if wanted_png_address then
				local wanted_path = path_of(wanted_png_address)
				if dependencies.does_draft_path_exist(wanted_path) then return on_created(nil, "“" .. wanted_path .. "” already exists") end
				local write_error = dependencies.write_draft_file(wanted_path, png_bytes)
				return on_created(not write_error and wanted_png_address or nil, write_error or "")
			end
			local folder_path, folder_error = dependencies.create_drafts_folder()
			if not folder_path then return on_created(nil, folder_error or "there is no folder for drafts") end
			local file_name = draft_files.create_png_file_name_of_screenshot(screenshot_draft_address)
			dependencies.underlying_undoable_actions.create_file(file_name, png_bytes, dependencies.folder_address_of_path(folder_path), function(change, write_error, png_address) on_created(change and png_address or nil, write_error) end)
		end)
	end

	return {
		is_draft_file = draft_files.is_existing_draft,
		is_screenshot_draft_file = function(address) return draft_files.is_screenshot_draft_address(address) and draft_files.is_existing_draft(address) end,
		is_drafts_folder = draft_files.is_drafts_folder,
		file_key = path_of,
		create_address_in_folder = dependencies.create_address_in_folder,
		list_all_things = function(things, on_listed) dependencies.large_selection_access.whole(things, on_listed) end,
		folder_of_large_selection = function(things)
			local selection = dependencies.large_selection_access.of(things)
			return selection and selection.folder_at or nil
		end,
		prepare_copy_of_drafts = function(things, on_prepared, on_failed) unsaved_changes_in_copies.prepare_copy_of_things(things, nil, on_prepared, on_failed) end,
		check_copy_contains_all_changes = function(address, content, on_checked) unsaved_changes_in_copies.check_contains_all_changes(path_of(address), content, on_checked) end,
		is_external_question_open = dependencies.is_external_question_open,
		wait_until_draft_is_stored = function(address, on_stored) dependencies.wait_until_screenshot_draft_is_stored(path_of(address), on_stored) end,
		show_other_file_in_windows = dependencies.shown_file_replacer.show_other_file_in_windows,
		set_draft_aside = function(address)
			local path, why = drafts_set_aside.set_draft_file_aside(path_of(address))
			if not path then return nil, why end
			dependencies.remove_from_recent_lists(address)
			local new_address = dependencies.draft_address_of_path(path)
			dependencies.tell_file_moved(address, new_address)
			dependencies.on_kept_draft_data_changed()
			return new_address, ""
		end,
		bring_draft_back = function(set_aside_address, draft_address)
			local why = drafts_set_aside.bring_draft_file_back(path_of(set_aside_address), path_of(draft_address))
			if why then return why end
			dependencies.tell_file_moved(set_aside_address, draft_address)
			dependencies.on_kept_draft_data_changed()
			return nil
		end,
		create_png_draft = create_png_draft,
		delete_png_draft = function(address)
			local path = path_of(address)
			dependencies.remove_from_recent_lists(address)
			dependencies.kept_file_states.forget(function(key) return key == path end)
			dependencies.delete_draft_file(path)
			return nil
		end,
		find_screenshot_title = function(address) return draft_files.find_shown_name(address, "") end,
		change_screenshot_title = function(address, title)
			draft_files.set_screenshot_title(address, title)
			for _, window in ipairs(dependencies.list_windows_of_file(address)) do window.update_address(address, title) end
			dependencies.on_kept_draft_data_changed()
		end,
	}
end

return M
