-- The content that a file has for the person who looks at it: with its unsaved changes. That is what a copy of it contains, and what
-- another program gets instead of the file.
--
-- Where the person sees a file decides what that is: in its window, what that window shows; in a file list, what opening the file
-- from there would show, which is the window that has it, or else the view that is restored from what was kept when its last window
-- closed. The latter is opened without a window, so every way of showing a file that can have unsaved changes tells its content
-- (pdog.viewer, View.given). A view that has unsaved changes and doesn't tell them can't be copied.
--
--   create_unsaved_file_contents(dependencies) -> UnsavedFileContents:
--     has_any_unsaved_changes(paths): one of these files, or a file in one of these folders, has unsaved changes, or is a draft
--     capture_file_contents(paths, window_content) -> a CapturedFileContents of the files and folders at these paths, as they are
--       now: window_content is what the window of one of them shows, and nil for a file list
--     check_contains_all_changes(path, content, on_checked): on_checked(whether content, as it was captured earlier, is still all
--       that there is of the file: no window of it shows anything else, and nothing else is kept of it)
local results = require("results")
local way = require("pdog.viewer")

local M = {}

-- What is copied of a file that has unsaved changes. shown_file_name: can differ from the file's name, as its ending says what the
-- bytes are. shown_content_identifier: as in pdog.viewer, Given.
--: ShownFileContent = { shown_file_name = String, shown_media_type = String, shown_file_bytes = String, shown_content_identifier = Optional(String) }
-- A file with unsaved changes below a folder. path_inside_folder: relative to that folder.
--: ChangedFileInsideFolder = { path_inside_folder = String, changed_file_content = ShownFileContent }
-- shown_content: nil: the file is copied as it is. changed_files_inside: of a folder.
--: CapturedFile = { shown_content = Optional(ShownFileContent), changed_files_inside = List(ChangedFileInsideFolder) }
-- read_captured_files(on_read): on_read(the captured files by path), or on_read(nil, why not)
--: CapturedFileContents = { read_captured_files = Function({ Function({ Optional(Map(String, CapturedFile)), String }, {}) }, {}) }
-- A window that shows a file. window_file_path: the file's path now.
--: OpenFileWindow = { window_file_path = String, window_has_unsaved_changes = Function({}, { Boolean }), tell_window_content = Function({}, { Optional(way.Given) }) }
--: is_data_type(OpenFileWindow)
-- What a window that something is copied or dragged from shows of its own file.
--: ResourceWindowShownContent = { window_content_path = String, window_content_has_unsaved_changes = Boolean, window_content_given = Optional(way.Given) }
--: is_data_type(ResourceWindowShownContent)
--: UnsavedFileContents = {
--:   has_any_unsaved_changes = Function({ List(String) }, { Boolean }),
--:   is_draft_file_path = Function({ String }, { Boolean }),
--:   capture_file_contents = Function({ List(String), Optional(ResourceWindowShownContent) }, { CapturedFileContents }),
--:   check_contains_all_changes = Function({ String, Optional(ShownFileContent), Function({ Boolean }, {}) }, {}),
--: }
--: UnsavedChangesCheck = { check_contains_all_changes = Function({ String, Optional(ShownFileContent), Function({ Boolean }, {}) }, {}) }
--: is_data_type(UnsavedChangesCheck); extends(UnsavedFileContents, UnsavedChangesCheck)
-- list_open_file_windows: the window that a file list would bring forward for a path comes first among those of the path.
-- list_paths_with_kept_unsaved_changes: of the files whose changes are kept for when they're opened again (pdog.edited_texts),
-- which includes files that a window shows. open_view_without_window(path, on_opened): restores the view of the file there, as a
-- window would: on_opened(view), or on_opened(nil, why). The caller closes it. count_kept_view_states(path): of how many closed
-- windows of the file there are unsaved changes that can be different (pdog.edited_texts). is_draft_path: pdog.program's drafts.
-- is_file_known_to_be_missing(path): false also where that can't be told without waiting, such as on a server.
--: UnsavedFileContentsDependencies = {
--:   list_open_file_windows = Function({}, { List(OpenFileWindow) }),
--:   list_paths_with_kept_unsaved_changes = Function({}, { List(String) }),
--:   open_view_without_window = Function({ String, Function({ Optional(way.View), String }, {}) }, {}),
--:   count_kept_view_states_of_path = Function({ String }, { Number }),
--:   is_draft_path = Function({ String }, { Boolean }),
--:   is_file_known_to_be_missing = Function({ String }, { Boolean }),
--: }
--: is_data_type(UnsavedFileContentsDependencies)

local function name_of(path)
	--: is(path, String)
	--: returns(String)
	return path:match("[^/]*$") or path
end

local function is_inside(path, folder_path)
	--: is(path, String); is(folder_path, String)
	--: returns(Boolean)
	return path:sub(1, #folder_path + 1) == folder_path .. "/"
end

function M.create_unsaved_file_contents(dependencies)
	--: is(dependencies, UnsavedFileContentsDependencies)
	--: returns(UnsavedFileContents)

	-- The paths of all files that are copied with other content than they have on the disk.
	local function list_changed_paths()
		--: returns(Set(String))
		local changed, windows_by_path = {}, {} --: is(changed, Set(String)); is(windows_by_path, Map(String, Boolean))
		for _, open_window in ipairs(dependencies.list_open_file_windows()) do
			local path = open_window.window_file_path
			windows_by_path[path] = windows_by_path[path] or open_window.window_has_unsaved_changes()
		end
		for path, has_changes in pairs(windows_by_path) do
			if has_changes or dependencies.is_draft_path(path) then changed[path] = true end
		end
		-- Of a file that a window shows, the window knows best.
		for _, path in ipairs(dependencies.list_paths_with_kept_unsaved_changes()) do
			if windows_by_path[path] == nil then changed[path] = true end
		end
		return changed
	end

	-- on_told(content, why): content nil and why "": the file is copied as it is.
	local function write_given(given, path, on_told)
		--: is(given, way.Given); is(path, String); is(on_told, Function({ Optional(ShownFileContent), String }, {}))
		--: returns()
		given.write(function(bytes)
			if not bytes then return on_told(nil, "Can't read “" .. name_of(path) .. "” with its unsaved changes.") end
			on_told({ shown_file_name = given.name, shown_media_type = given.type, shown_file_bytes = bytes, shown_content_identifier = given.unsaved_content_identifier }, "")
		end)
	end

	local function cannot_tell(path)
		--: is(path, String)
		--: returns(String)
		return "“" .. name_of(path) .. "” has unsaved changes that can't be copied. Save or discard them first."
	end

	-- Starts at once, as a window's content is what it shows at this moment.
	local function read_file_content(path, window_content, on_read)
		--: is(path, String); is(window_content, Optional(ResourceWindowShownContent)); is(on_read, Function({ Optional(ShownFileContent), String }, {}))
		--: returns()
		if window_content and window_content.window_content_path == path then
			local given = window_content.window_content_given
			if given then return write_given(given, path, on_read) end
			return on_read(nil, window_content.window_content_has_unsaved_changes and cannot_tell(path) or "")
		end
		for _, open_window in ipairs(dependencies.list_open_file_windows()) do
			if open_window.window_file_path == path then
				local given = open_window.tell_window_content()
				if given then return write_given(given, path, on_read) end
				return on_read(nil, open_window.window_has_unsaved_changes() and cannot_tell(path) or "")
			end
		end
		local has_kept_changes = dependencies.is_draft_path(path)
		for _, kept_path in ipairs(dependencies.list_paths_with_kept_unsaved_changes()) do has_kept_changes = has_kept_changes or kept_path == path end
		if not has_kept_changes then return on_read(nil, "") end
		dependencies.open_view_without_window(path, function(view, why)
			if not view then return on_read(nil, why) end
			local function finish(content, trouble)
				--: is(content, Optional(ShownFileContent)); is(trouble, String)
				--: returns()
				view.close(function() end)
				on_read(content, trouble)
			end
			local tell = view.given
			local given = tell and tell()
			if given then return write_given(given, path, finish) end
			local has_unsaved_changes = view.unsaved
			finish(nil, not tell and has_unsaved_changes and has_unsaved_changes() and cannot_tell(path) or "")
		end)
	end

	local function capture_file_contents(paths, window_content)
		--: is(paths, List(String)); is(window_content, Optional(ResourceWindowShownContent))
		--: returns(CapturedFileContents)
		local changed = list_changed_paths()
		local captured, waiting, failure = {}, {}, "" --: is(captured, Map(String, CapturedFile)); is(waiting, List(Function({}, {}))); is(failure, String)
		local unfinished_count = 1
		local function finish_one()
			--: returns()
			unfinished_count = unfinished_count - 1
			if unfinished_count > 0 then return end
			local all = waiting
			waiting = {}
			for _, each in ipairs(all) do each() end
		end
		local function read(path, on_content)
			--: is(path, String); is(on_content, Function({ ShownFileContent }, {}))
			--: returns()
			unfinished_count = unfinished_count + 1
			read_file_content(path, window_content, function(content, why)
				if why ~= "" and failure == "" then failure = why end
				if content then on_content(content) end
				finish_one()
			end)
		end
		for _, path in ipairs(paths) do
			if captured[path] then continue end
			local entry = { shown_content = nil, changed_files_inside = {} } --: is(entry, CapturedFile)
			captured[path] = entry
			-- What the window itself shows of its file counts, not what other windows have of it.
			if changed[path] or window_content and window_content.window_content_path == path then
				read(path, function(content) entry.shown_content = content end)
			end
			for changed_path in pairs(changed) do
				-- Unsaved changes are kept also of a file that was removed from the folder, and a copy of the folder doesn't contain it.
				if is_inside(changed_path, path) and not dependencies.is_file_known_to_be_missing(changed_path) then
					read(changed_path, function(content)
						entry.changed_files_inside[#entry.changed_files_inside + 1] = { path_inside_folder = changed_path:sub(#path + 2), changed_file_content = content }
					end)
				end
			end
		end
		finish_one()
		return { read_captured_files = function(on_read)
			local function tell()
				--: returns()
				if failure ~= "" then return on_read(nil, failure) end
				on_read(captured, "")
			end
			if unfinished_count == 0 then return tell() end
			waiting[#waiting + 1] = tell
		end }
	end

	local function check_contains_all_changes(path, content, on_checked)
		--: is(path, String); is(content, Optional(ShownFileContent)); is(on_checked, Function({ Boolean }, {}))
		--: returns()
		local function is_content(given, has_unsaved_changes)
			--: is(given, Optional(way.Given)); is(has_unsaved_changes, Boolean)
			--: returns(Boolean)
			if not given then return not has_unsaved_changes end
			return content ~= nil and given.unsaved_content_identifier ~= nil and given.unsaved_content_identifier == content.shown_content_identifier
		end
		for _, open_window in ipairs(dependencies.list_open_file_windows()) do
			if open_window.window_file_path == path and not is_content(open_window.tell_window_content(), open_window.window_has_unsaved_changes()) then return on_checked(false) end
		end
		if dependencies.count_kept_view_states_of_path(path) > 1 then return on_checked(false) end
		local is_kept = false
		for _, kept_path in ipairs(dependencies.list_paths_with_kept_unsaved_changes()) do is_kept = is_kept or kept_path == path end
		if not is_kept then return on_checked(true) end
		dependencies.open_view_without_window(path, function(view)
			if not view then return on_checked(false) end
			local tell, has_unsaved_changes = view.given, view.unsaved
			local is_all = is_content(tell and tell() or nil, has_unsaved_changes ~= nil and has_unsaved_changes())
			view.close(function() end)
			on_checked(is_all)
		end)
	end

	-- Each changed path is looked up with the folders that it's in, as there can be very many paths.
	local function has_any_unsaved_changes(paths)
		--: is(paths, List(String))
		--: returns(Boolean)
		local is_asked_about = {} --: is(is_asked_about, Set(String))
		for _, path in ipairs(paths) do
			if dependencies.is_draft_path(path) then return true end
			is_asked_about[path] = true
		end
		for changed_path in pairs(list_changed_paths()) do
			local ancestor = changed_path --: is(ancestor, Optional(String))
			while ancestor do
				if is_asked_about[ancestor] then
					if ancestor == changed_path or not dependencies.is_file_known_to_be_missing(changed_path) then return true end
					break
				end
				ancestor = ancestor:match("^(.+)/[^/]*$")
			end
		end
		return false
	end

	local own = { check_contains_all_changes = check_contains_all_changes, capture_file_contents = capture_file_contents, has_any_unsaved_changes = has_any_unsaved_changes, is_draft_file_path = dependencies.is_draft_path } --: is(own, UnsavedFileContents)
	return own
end

return M
