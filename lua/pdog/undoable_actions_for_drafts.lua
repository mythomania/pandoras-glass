-- Undoable actions for drafts: things that were made here and have no place among the person's files yet, such as an unsaved
-- screenshot (docs/capture.md). A draft has no original, so when it's put into a folder, whether by moving, copying or linking it, a
-- file with what the person sees of it is made there, and the draft goes away once that file has all of it. Everything that isn't a
-- draft is left to the underlying actions.
--
--   create_undoable_actions_for_drafts(draft_access) -> UndoableActionsForDrafts:
--     handle_drafts(underlying_actions): actions that treat drafts as above, and that restore the changes they made after a restart
--     set_copied_drafts_aside(underlying_actions, captured_files): actions whose copy() also makes the copied drafts go away
--
-- A draft that goes away is set aside: its file, with its unsaved changes, is kept for Undo until no step can bring it back. The
-- windows that showed it go on with the new file. It stays a draft if the new file doesn't have all of it, such as what was drawn
-- after it was copied, and while another program waits for an answer about it.
--
-- A screenshot in the trash is a PNG file with the whole picture, and keeps its unsaved changes there, as any file does.
--: local doing = require("pdog.undoable_actions")
--: local draft_files = require("pdog.draft_files")
local invoking = require("actions.action")
local json = require("web.json")
local results = require("results")
local resources = require("pdog.resource")
--: local unsaved_file_contents = require("pdog.unsaved_file_contents")
local values = require("web.json_validation")
local viewers = require("pdog.viewer")

local M = {}

--: local Json = json.Json
--: local Thing = resources.Resource
--: local Change = viewers.Change
--: CapturedFiles = Map(String, unsaved_file_contents.CapturedFile)
-- OnDone(nil), or OnDone(why not)
--: OnDone = Function({ Optional(String) }, {})

-- What the windows of a file show instead, after another file took its place:
--   "file as saved": the other file without unsaved changes
--   "unsaved changes of this file": the other file with the unsaved changes that this one had, which it gets also if no window shows it
--   "kept state of other file": the other file as it was when its last window closed
--: ReplacementState = OneOf("file as saved", "unsaved changes of this file", "kept state of other file")

-- All addresses are of files, without a version.
-- is_draft_file, is_screenshot_draft_file: the latter are stored as QOI. is_drafts_folder: whether it's the folder of the drafts.
-- prepare_copy_of_things(things, on_prepared, on_failed): on_prepared(the things as their copies are called, the actions that copy
--   them with what a file list shows of them).
-- file_key(address): the key of captured files. create_address_in_folder(folder_address, name): of what has this name there. list_all_things(things, on_listed): of a list that can stand for more things than
--   it has. folder_of_large_selection(things): the folder that all things of such a list are in; nil: it's an ordinary list.
-- check_contains_all_changes(address, captured_content, on_checked): as in pdog.unsaved_file_contents.
-- is_external_question_open(address): another program waits for an answer about it.
-- wait_until_draft_is_stored(address, on_stored): see image.screenshot_draft_storage.
-- show_other_file_in_windows(from_address, to_address, replacement_state, on_shown)
-- set_draft_aside(address) -> where it is then, or nil and why not. bring_draft_back(set_aside_address, draft_address) -> nil, or why not.
-- create_png_draft(screenshot_draft_address, wanted_png_address, on_created): a PNG file of the screenshot among the drafts:
--   on_created(its address, ""), or on_created(nil, why). wanted_png_address: where it was before; nil: it's called as the screenshot.
-- delete_png_draft(address) -> nil, or why not.
-- find_screenshot_title(address), set_screenshot_title(address, title)
--: DraftAccess = {
--:   is_draft_file = Function({ String }, { Boolean }),
--:   is_screenshot_draft_file = Function({ String }, { Boolean }),
--:   is_drafts_folder = Function({ String }, { Boolean }),
--:   file_key = Function({ String }, { String }),
--:   create_address_in_folder = Function({ String, String }, { String }),
--:   list_all_things = Function({ List(Thing), Function({ List(Thing) }, {}) }, {}),
--:   folder_of_large_selection = Function({ List(Thing) }, { Optional(String) }),
--:   prepare_copy_of_drafts = Function({ List(Thing), Function({ List(Thing), doing.UndoableActions }, {}), Function({ String }, {}) }, {}),
--:   check_copy_contains_all_changes = Function({ String, Optional(unsaved_file_contents.ShownFileContent), Function({ Boolean }, {}) }, {}),
--:   is_external_question_open = Function({ String }, { Boolean }),
--:   wait_until_draft_is_stored = Function({ String, OnDone }, {}),
--:   show_other_file_in_windows = Function({ String, String, ReplacementState, Function({}, {}) }, {}),
--:   set_draft_aside = Function({ String }, { Optional(String), String }),
--:   bring_draft_back = Function({ String, String }, { Optional(String) }),
--:   create_png_draft = Function({ String, Optional(String), Function({ Optional(String), String }, {}) }, {}),
--:   delete_png_draft = Function({ String }, { Optional(String) }),
--:   find_screenshot_title = Function({ String }, { String }),
--:   change_screenshot_title = Function({ String, String }, {}),
--: }
--: is_data_type(DraftAccess); extends(DraftAccess, FolderAndQuestionAccess); extends(DraftAccess, ShownFileReplacer); extends(DraftAccess, draft_files.DraftsFolderAccess)
--: FolderAndQuestionAccess = { create_address_in_folder = Function({ String, String }, { String }), is_external_question_open = Function({ String }, { Boolean }) }
--: is_data_type(FolderAndQuestionAccess)
--: ShownFileReplacer = { show_other_file_in_windows = Function({ String, String, ReplacementState, Function({}, {}) }, {}) }
--: is_data_type(ShownFileReplacer)
--: SetCopiedDraftsAsideDependency = { set_copied_drafts_aside = Function({ doing.UndoableActions, CapturedFiles }, { doing.UndoableActions }) }
--: is_data_type(SetCopiedDraftsAsideDependency); extends(UndoableActionsForDrafts, SetCopiedDraftsAsideDependency)

-- set_aside_address: nil: it's a draft now. replacing_file_address: what the windows show meanwhile. has_unsaved_changes_of_draft: the
-- replacing file took over the unsaved changes; otherwise they're part of its content, which is called content_identifier.
--: DraftSetAside = { draft_address = String, set_aside_address = Optional(String), replacing_file_address = String, has_unsaved_changes_of_draft = Boolean, content_identifier = Optional(String) }

--: UndoableActionsForDrafts = {
--:   handle_drafts = Function({ doing.UndoableActions }, { doing.UndoableActions }),
--:   set_copied_drafts_aside = Function({ doing.UndoableActions, CapturedFiles }, { doing.UndoableActions }),
--: }

local COMBINED, SET_ASIDE, PNG_DRAFT, TITLE = "several changes", "draft set aside", "PNG of screenshot draft", "screenshot title"

local function json_object(fields)
	--: is(fields, Map(String, Json))
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end
local function json_list(items)
	--: is(items, List(Json))
	--: returns(Json)
	return { discriminator = "list", items = items }
end

-- Calls each(i, on_done) for 1 to count, one after the other, until one of them fails.
local function do_in_turn(count, each, on_done)
	--: is(count, Number); is(each, Function({ Number, OnDone }, {})); is(on_done, OnDone)
	--: returns()
	local function go_on(i)
		--: is(i, Number)
		--: returns()
		if i > count then return on_done(nil) end
		each(i, function(why) if why then on_done(why) else go_on(i + 1) end end)
	end
	go_on(1)
end

-- Several changes as one step: undone from the last to the first. What fails leaves the rest for the next attempt.
local function combine_changes(text, changes, undone_indexes)
	--: is(text, String); is(changes, List(Change)); is(undone_indexes, Set(Number))
	--: returns(Change)
	local first = changes[1]
	if first and #changes == 1 then return first end
	return { text = text, offers_name = nil, stop = function()
		for _, one in ipairs(changes) do
			local stop = one.stop
			if stop then stop() end
		end
	end, brought = function(is_forth)
		local brought = {} --: is(brought, List(viewers.Brought))
		for _, one in ipairs(changes) do
			local of_one = one.brought
			for _, item in ipairs(of_one and of_one(is_forth) or {}) do brought[#brought + 1] = item end
		end
		return brought
	end, kept = function()
		local kept_changes, kept_indexes = {}, {} --: is(kept_changes, List(Json)); is(kept_indexes, List(Json))
		for i, one in ipairs(changes) do
			local keep = one.kept
			kept_changes[i] = keep and keep() or { discriminator = "null" }
			if undone_indexes[i] then kept_indexes[#kept_indexes + 1] = i end
		end
		return json_object({ is = COMBINED, text = text, changes = json_list(kept_changes), undone = json_list(kept_indexes) })
	end, back = function(on_undone)
		do_in_turn(#changes, function(turn, on_done)
			local i = #changes + 1 - turn
			local one = changes[i]
			if not one or undone_indexes[i] then return on_done(nil) end
			one.back(function(why)
				if not why then undone_indexes[i] = true end
				on_done(why)
			end)
		end, function(why) on_undone(why) end)
	end, forth = function(on_redone)
		do_in_turn(#changes, function(i, on_done)
			local one = changes[i]
			if not one or not undone_indexes[i] then return on_done(nil) end
			one.forth(function(why)
				if not why then undone_indexes[i] = nil end
				on_done(why)
			end)
		end, function(why) on_redone(why) end)
	end }
end

function M.create_undoable_actions_for_drafts(draft_access)
	--: is(draft_access, DraftAccess)
	--: returns(UndoableActionsForDrafts)

	-- on_done(whether it was set aside)
	local function set_aside(draft, on_done)
		--: is(draft, DraftSetAside); is(on_done, Function({ Boolean }, {}))
		--: returns()
		local draft_address, file_address = draft.draft_address, draft.replacing_file_address
		if draft_access.is_external_question_open(draft_address) then return on_done(false) end
		local function check(on_checked)
			--: is(on_checked, Function({ Boolean }, {}))
			--: returns()
			if draft.has_unsaved_changes_of_draft then return on_checked(true) end
			local identifier = draft.content_identifier
			local content = identifier and { shown_file_name = "", shown_media_type = "", shown_file_bytes = "", shown_content_identifier = identifier } or nil --: is(content, Optional(unsaved_file_contents.ShownFileContent))
			draft_access.check_copy_contains_all_changes(draft_address, content, on_checked)
		end
		local function keep_as_draft()
			--: returns()
			draft_access.show_other_file_in_windows(file_address, draft_address, "kept state of other file", function() on_done(false) end)
		end
		draft_access.wait_until_draft_is_stored(draft_address, function(why)
			if why then return on_done(false) end
			check(function(has_all)
				if not has_all then return on_done(false) end
				draft_access.show_other_file_in_windows(draft_address, file_address, draft.has_unsaved_changes_of_draft and "unsaved changes of this file" or "file as saved", function()
					-- The person can have changed it until the window showed the other file.
					check(function(still_has_all)
						if not still_has_all then return keep_as_draft() end
						local address = draft_access.set_draft_aside(draft_address)
						if not address then return keep_as_draft() end
						draft.set_aside_address = address
						on_done(true)
					end)
				end)
			end)
		end)
	end

	local function create_set_aside_change(drafts)
		--: is(drafts, List(DraftSetAside))
		--: returns(Change)
		return { text = "", kept = function()
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(drafts) do
				local fields = { draft = one.draft_address, file = one.replacing_file_address, has_changes = one.has_unsaved_changes_of_draft } --: is(fields, Map(String, Json))
				if one.set_aside_address then fields.set_aside = one.set_aside_address end
				if one.content_identifier then fields.content = one.content_identifier end
				items[i] = json_object(fields)
			end
			return json_object({ is = SET_ASIDE, drafts = json_list(items) })
		end, back = function(on_undone)
			do_in_turn(#drafts, function(i, on_done)
				local one = drafts[i]
				local address = one and one.set_aside_address
				if not one or not address then return on_done(nil) end
				local why = draft_access.bring_draft_back(address, one.draft_address)
				if why then return on_done(why) end
				one.set_aside_address = nil
				draft_access.show_other_file_in_windows(one.replacing_file_address, one.draft_address, "kept state of other file", function() on_done(nil) end)
			end, function(why) on_undone(why) end)
		end, forth = function(on_redone)
			do_in_turn(#drafts, function(i, on_done)
				local one = drafts[i]
				if not one or one.set_aside_address then return on_done(nil) end
				-- If it was changed since, it stays, as nothing else has those changes.
				set_aside(one, function() on_done(nil) end)
			end, function(why) on_redone(why) end)
		end }
	end

	local function create_png_draft_change(screenshot_draft_address, png_address)
		--: is(screenshot_draft_address, String); is(png_address, String)
		--: returns(Change)
		return { text = "", kept = function() return json_object({ is = PNG_DRAFT, draft = screenshot_draft_address, png = png_address }) end,
			back = function(on_undone) on_undone(draft_access.delete_png_draft(png_address)) end, forth = function(on_redone)
				draft_access.create_png_draft(screenshot_draft_address, png_address, function(created_address, why) on_redone(not created_address and why or nil) end)
			end }
	end

	local function create_title_change(screenshot_draft_address, old_title, new_title)
		--: is(screenshot_draft_address, String); is(old_title, String); is(new_title, String)
		--: returns(Change)
		local function set_title(title, on_done)
			--: is(title, String); is(on_done, OnDone)
			--: returns()
			if not draft_access.is_screenshot_draft_file(screenshot_draft_address) then return on_done("This screenshot isn't a draft any more.") end
			draft_access.change_screenshot_title(screenshot_draft_address, title)
			on_done(nil)
		end
		return { text = "rename “" .. old_title .. "”", kept = function() return json_object({ is = TITLE, draft = screenshot_draft_address, old = old_title, new = new_title }) end,
			back = function(on_undone) set_title(old_title, function(why) on_undone(why) end) end, forth = function(on_redone) set_title(new_title, function(why) on_redone(why) end) end }
	end

	local function split_by_is_draft(things)
		--: is(things, List(Thing))
		--: returns(List(Thing), List(Thing))
		local drafts, others = {}, {} --: is(drafts, List(Thing)); is(others, List(Thing))
		for _, one in ipairs(things) do
			if draft_access.is_draft_file(one.address) then drafts[#drafts + 1] = one else others[#others + 1] = one end
		end
		return drafts, others
	end

	local function set_copied_drafts_aside(underlying_actions, captured_files)
		--: is(underlying_actions, doing.UndoableActions); is(captured_files, CapturedFiles)
		--: returns(doing.UndoableActions)
		local function copy(things, target_folder_address, on_action_done)
			--: is(things, List(Thing)); is(target_folder_address, String); is(on_action_done, doing.Done)
			--: returns(results.Operation)
			return underlying_actions.copy(things, target_folder_address, function(change, why)
				local list_brought = change and change.brought
				local brought, set_aside_drafts, left_titles = list_brought and list_brought(true) or {}, {}, {} --: is(set_aside_drafts, List(DraftSetAside)); is(left_titles, List(String))
				if not change or draft_access.is_drafts_folder(target_folder_address) then return on_action_done(change, why) end
				do_in_turn(#things, function(i, on_done)
					local one, file = things[i], brought[i]
					if not one or not file or not draft_access.is_draft_file(one.address) then return on_done(nil) end
					local address = resources.strip_version(one.address)
					local captured = captured_files[draft_access.file_key(address)]
					local content = captured and captured.shown_content
					local draft = { draft_address = address, set_aside_address = nil, replacing_file_address = draft_access.create_address_in_folder(file.folder_at, file.name), has_unsaved_changes_of_draft = false,
						content_identifier = content and (content.shown_content_identifier or "unknown") or nil } --: is(draft, DraftSetAside)
					set_aside(draft, function(is_set_aside)
						if is_set_aside then set_aside_drafts[#set_aside_drafts + 1] = draft else left_titles[#left_titles + 1] = one.name end
						on_done(nil)
					end)
				end, function()
					local left_title = left_titles[1]
					if why == "" and left_title then why = (#left_titles == 1 and "“" .. left_title .. "”" or #left_titles .. " drafts") .. " also stayed unsaved, as not all changes are in the copy." end
					if #set_aside_drafts == 0 then return on_action_done(change, why) end
					on_action_done(combine_changes(change.text, { change, create_set_aside_change(set_aside_drafts) }, {}), why)
				end)
			end)
		end
		return {
			copy = copy, move = underlying_actions.move, link = underlying_actions.link, remove = underlying_actions.remove, pack = underlying_actions.pack, unpack = underlying_actions.unpack,
			actions_of = underlying_actions.actions_of, create_file = underlying_actions.create_file, note_files_written = underlying_actions.note_files_written, add_all = underlying_actions.add_all,
			put_in_trash = underlying_actions.put_in_trash, put_back = underlying_actions.put_back, again = underlying_actions.again,
		}
	end

	local function handle_drafts(underlying_actions)
		--: is(underlying_actions, doing.UndoableActions)
		--: returns(doing.UndoableActions)

		-- The copies have the unsaved changes, and the drafts are set aside (set_copied_drafts_aside).
		local function put_drafts_into_folder(drafts, target_folder_address, steps, on_action_done)
			--: is(drafts, List(Thing)); is(target_folder_address, String); is(steps, results.OperationSequenceWithProgress); is(on_action_done, doing.Done)
			--: returns()
			draft_access.prepare_copy_of_drafts(drafts, function(things_to_copy, copying_actions)
				if steps.is_canceled() then return on_action_done(nil, "Copying was stopped.") end
				local running = copying_actions.copy(things_to_copy, target_folder_address, on_action_done)
				local follow = running.subscribe_to_progress
				if follow then follow(steps.report_progress) end
				steps.set_current_operation(running)
			end, function(why) on_action_done(nil, why) end)
		end

		-- Runs an action on what isn't a draft, and then puts the drafts into the folder, as one step for Undo.
		local function put_into_folder(things, target_folder_address, act_on_others, act_on_undivided, on_action_done)
			--: is(things, List(Thing)); is(target_folder_address, String); is(on_action_done, doing.Done)
			--: is(act_on_others, Function({ List(Thing), results.OperationSequenceWithProgress, doing.Done }, {})); is(act_on_undivided, Function({}, { results.Operation }))
			--: returns(results.Operation)
			local folder_of_all = draft_access.folder_of_large_selection(things)
			local has_drafts = folder_of_all ~= nil and draft_access.is_drafts_folder(folder_of_all)
			if not folder_of_all then for _, one in ipairs(things) do has_drafts = has_drafts or draft_access.is_draft_file(one.address) end end
			if not has_drafts or draft_access.is_drafts_folder(target_folder_address) then return act_on_undivided() end
			local steps = results.create_operation_sequence_with_progress()
			draft_access.list_all_things(things, function(all_things)
				local drafts, others = split_by_is_draft(all_things)
				if #others == 0 then return put_drafts_into_folder(drafts, target_folder_address, steps, on_action_done) end
				act_on_others(others, steps, function(change, why)
					if not change then return on_action_done(nil, why) end
					put_drafts_into_folder(drafts, target_folder_address, steps, function(change_of_drafts, why_of_drafts)
						on_action_done(combine_changes(change.text, { change, change_of_drafts }, {}), why ~= "" and why or why_of_drafts)
					end)
				end)
			end)
			return steps.operation
		end

		local function move(things, target_folder_address, move_verb, on_action_done)
			--: is(things, List(Thing)); is(target_folder_address, String); is(move_verb, String); is(on_action_done, doing.Done)
			--: returns(results.Operation)
			return put_into_folder(things, target_folder_address, function(others, steps, on_others_done)
				steps.set_current_operation(underlying_actions.move(others, target_folder_address, move_verb, on_others_done))
			end, function() return underlying_actions.move(things, target_folder_address, move_verb, on_action_done) end, on_action_done)
		end
		local function copy(things, target_folder_address, on_action_done)
			--: is(things, List(Thing)); is(target_folder_address, String); is(on_action_done, doing.Done)
			--: returns(results.Operation)
			return put_into_folder(things, target_folder_address, function(others, steps, on_others_done)
				steps.set_current_operation(underlying_actions.copy(others, target_folder_address, on_others_done))
			end, function() return underlying_actions.copy(things, target_folder_address, on_action_done) end, on_action_done)
		end
		local function link(things, target_folder_address, on_action_done)
			--: is(things, List(Thing)); is(target_folder_address, String); is(on_action_done, doing.Done)
			--: returns()
			put_into_folder(things, target_folder_address, function(others, _, on_others_done) underlying_actions.link(others, target_folder_address, on_others_done) end, function()
				underlying_actions.link(things, target_folder_address, on_action_done)
				return { cancel = function() end }
			end, on_action_done)
		end

		local function put_screenshot_into_trash(screenshot_draft, on_action_done)
			--: is(screenshot_draft, Thing); is(on_action_done, doing.Done)
			--: returns()
			local draft_address = resources.strip_version(screenshot_draft.address)
			local title = draft_access.find_screenshot_title(draft_address)
			local function fail(why)
				--: is(why, String)
				--: returns()
				on_action_done(nil, "Can't move “" .. title .. "” to the trash: " .. why)
			end
			if draft_access.is_external_question_open(draft_address) then return fail("another app waits for an answer about it") end
			draft_access.create_png_draft(draft_address, nil, function(png_address, why)
				if not png_address then return fail(why) end
				local draft = { draft_address = draft_address, set_aside_address = nil, replacing_file_address = png_address, has_unsaved_changes_of_draft = true, content_identifier = nil } --: is(draft, DraftSetAside)
				set_aside(draft, function(is_set_aside)
					if not is_set_aside then
						draft_access.delete_png_draft(png_address)
						return fail("it couldn't be stored")
					end
					local _, png_name = resources.split_entry_address(png_address)
					local png = { address = png_address, versioned_address = png_address, type_name = screenshot_draft.type_name, name = png_name or title, value = {}, can = {} } --: is(png, Thing)
					underlying_actions.remove({ png }, function(change, why_not_removed)
						local undoable = { create_png_draft_change(draft_address, png_address), create_set_aside_change({ draft }) } --: is(undoable, List(Change))
						if not change then
							return combine_changes("", undoable, {}).back(function() on_action_done(nil, why_not_removed) end)
						end
						undoable[3] = change
						on_action_done(combine_changes("move “" .. title .. "” to trash", undoable, {}), why_not_removed)
					end)
				end)
			end)
		end

		local function remove(things, on_action_done)
			--: is(things, List(Thing)); is(on_action_done, doing.Done)
			--: returns()
			draft_access.list_all_things(things, function(all_things)
				local screenshots, others = {}, {} --: is(screenshots, List(Thing)); is(others, List(Thing))
				for _, one in ipairs(all_things) do
					if draft_access.is_screenshot_draft_file(one.address) then screenshots[#screenshots + 1] = one else others[#others + 1] = one end
				end
				if #screenshots == 0 then return underlying_actions.remove(things, on_action_done) end
				local undoable, messages = {}, {} --: is(undoable, List(Change)); is(messages, List(String))
				local function add(change, why)
					undoable[#undoable + 1] = change
					if why ~= "" then messages[#messages + 1] = why end
				end
				--: is(add, doing.Done)
				local function remove_screenshots()
					--: returns()
					do_in_turn(#screenshots, function(i, on_done)
						local one = screenshots[i]
						if not one then return on_done(nil) end
						put_screenshot_into_trash(one, function(change, why)
							add(change, why)
							on_done(nil)
						end)
					end, function()
						local first = undoable[1]
						on_action_done(first and combine_changes(#undoable == 1 and first.text or "move " .. #things .. " items to trash", undoable, {}) or nil, table.concat(messages, " "))
					end)
				end
				if #others == 0 then return remove_screenshots() end
				underlying_actions.remove(others, function(change, why)
					add(change, why)
					remove_screenshots()
				end)
			end)
		end

		local function pack(things, target_folder_address, archive_name, archive_format, on_action_done)
			--: is(things, List(Thing)); is(target_folder_address, String); is(archive_name, String); is(archive_format, String); is(on_action_done, doing.Done)
			--: returns(results.Operation)
			if #(split_by_is_draft(things)) == 0 then return underlying_actions.pack(things, target_folder_address, archive_name, archive_format, on_action_done) end
			local steps = results.create_operation_sequence_with_progress()
			draft_access.prepare_copy_of_drafts(things, function(things_to_pack, packing_actions)
				steps.set_current_operation(packing_actions.pack(things_to_pack, target_folder_address, archive_name, archive_format, on_action_done))
			end, function(why) on_action_done(nil, why) end)
			return steps.operation
		end

		local function actions_of(things, on_action_done, move_resources)
			--: is(things, List(Thing)); is(on_action_done, doing.Done); is(move_resources, Optional(doing.Mover))
			--: returns(List(invoking.Action))
			local actions = underlying_actions.actions_of(things, on_action_done, move_resources or function(moved_things, target_folder_address, on_moved) move(moved_things, target_folder_address, "move", on_moved) end)
			local only = #things == 1 and things[1] or nil
			if not only or not draft_access.is_screenshot_draft_file(only.address) then return actions end
			local adjusted = {} --: is(adjusted, List(invoking.Action))
			for i, action in ipairs(actions) do
				if action.id ~= "rename" then adjusted[i] = action else
					-- Its file's name isn't what people know it by.
					local name_parameter = action.required_parameters[1]
					local title_parameter = name_parameter and { label = name_parameter.label, get_initial_text = function() return draft_access.find_screenshot_title(resources.strip_version(only.address)) end, name = name_parameter.name, value_type = name_parameter.value_type } or nil --: is(title_parameter, Optional(invoking.ActionParameter))
					adjusted[i] = { id = action.id, required_parameters = { title_parameter }, run = function(action_arguments, context)
						local new_title, draft_address = action_arguments[""], resources.strip_version(only.address)
						local old_title = draft_access.find_screenshot_title(draft_address)
						if type(new_title) ~= "string" or not new_title:find("%S") or new_title:find("/", 1, true) then on_action_done(nil, "A name can't be empty or contain “/”.")
						elseif new_title ~= old_title then
							draft_access.change_screenshot_title(draft_address, new_title)
							on_action_done(create_title_change(draft_address, old_title, new_title), "")
						end
						context.finish()
					end }
				end
			end
			return adjusted
		end

		local function again(saved_change_json)
			--: is(saved_change_json, Json)
			--: returns(Optional(Change))
			local fields = values.expect_fields(saved_change_json)
			if fields.is == COMBINED then
				local changes, undone_indexes = {}, {} --: is(changes, List(Change)); is(undone_indexes, Set(Number))
				for i, one in ipairs(values.expect_items(fields.changes)) do
					local change = again(one)
					-- Without all of its parts it can't be undone.
					if not change then return nil end
					changes[i] = change
				end
				for _, index in ipairs(values.expect_items(fields.undone)) do undone_indexes[values.expect_number(index)] = true end
				return combine_changes(values.expect_text(fields.text), changes, undone_indexes)
			elseif fields.is == SET_ASIDE then
				local drafts = {} --: is(drafts, List(DraftSetAside))
				for i, one in ipairs(values.expect_items(fields.drafts)) do
					local of_one = values.expect_fields(one)
					drafts[i] = { draft_address = values.expect_text(of_one.draft), set_aside_address = of_one.set_aside ~= nil and values.expect_text(of_one.set_aside) or nil, replacing_file_address = values.expect_text(of_one.file),
						has_unsaved_changes_of_draft = of_one.has_changes == true, content_identifier = of_one.content ~= nil and values.expect_text(of_one.content) or nil }
				end
				return create_set_aside_change(drafts)
			elseif fields.is == PNG_DRAFT then return create_png_draft_change(values.expect_text(fields.draft), values.expect_text(fields.png))
			elseif fields.is == TITLE then return create_title_change(values.expect_text(fields.draft), values.expect_text(fields.old), values.expect_text(fields.new)) end
			return underlying_actions.again(saved_change_json)
		end

		return {
			copy = copy, move = move, link = link, remove = remove, pack = pack, unpack = underlying_actions.unpack, actions_of = actions_of, create_file = underlying_actions.create_file,
			note_files_written = underlying_actions.note_files_written, add_all = underlying_actions.add_all, put_in_trash = underlying_actions.put_in_trash, put_back = underlying_actions.put_back, again = again,
		}
	end

	return { handle_drafts = handle_drafts, set_copied_drafts_aside = set_copied_drafts_aside }
end

return M
