-- What a copy of a file with unsaved changes contains (pdog.unsaved_file_contents), what ends in a window that was replaced meanwhile
-- (pdog.window_replacements), and the execute permission of copies (files.execute_permission).
local support = ...
local execute_permission = require("files.execute_permission")
local unsaved_file_contents = require("pdog.unsaved_file_contents")
local window_replacements = require("pdog.window_replacements")
local eq = support.eq
local T = {}

local function create_given(content) return { name = "shown", type = "text/plain", unsaved_content_identifier = content, write = function(on_written) on_written(content) end } end

-- windows: { path, content or nil }, where no content means no unsaved changes. kept: what closed windows left unsaved, by path.
local function create_contents(windows, kept, draft_path, missing_path)
	local opened = {}
	local contents = unsaved_file_contents.create_unsaved_file_contents({
		list_open_file_windows = function()
			local list = {}
			for i, one in ipairs(windows) do
				list[i] = { window_file_path = one.path, window_has_unsaved_changes = function() return one.content ~= nil end,
					tell_window_content = function() return one.content and not one.cannot_tell and create_given(one.content) or nil end }
			end
			return list
		end,
		list_paths_with_kept_unsaved_changes = function()
			local paths = {}
			for path in pairs(kept) do paths[#paths + 1] = path end
			return paths
		end,
		open_view_without_window = function(path, on_opened)
			opened[#opened + 1] = path
			on_opened({ given = function() return create_given(kept[path]) end, unsaved = function() return true end, close = function() opened[#opened + 1] = "closed" end }, "")
		end,
		count_kept_view_states_of_path = function(path) return kept[path] and 1 or 0 end, is_draft_path = function(path) return path == draft_path end,
		is_file_known_to_be_missing = function(path) return path == missing_path end,
	})
	return contents, opened
end

local function read(captured)
	local files, why = nil, nil
	captured.read_captured_files(function(read_files, trouble) files, why = read_files, trouble end)
	return files, why
end
local function content_of(files, path) return files[path].shown_content and files[path].shown_content.shown_file_bytes end

function T.a_list_copies_what_opening_the_file_there_would_show()
	local contents, opened = create_contents({ { path = "/a", content = "first window" }, { path = "/a", content = "second window" }, { path = "/b" } }, { ["/b"] = "kept, but a window shows the file", ["/c"] = "kept" })
	local files = read(contents.capture_file_contents({ "/a", "/b", "/c", "/d" }, nil))
	eq(content_of(files, "/a"), "first window") eq(content_of(files, "/b"), nil) eq(content_of(files, "/c"), "kept") eq(content_of(files, "/d"), nil)
	eq(table.concat(opened, " "), "/c closed")
end

function T.a_window_copies_what_it_shows()
	local contents = create_contents({ { path = "/a", content = "first window" }, { path = "/a" } }, {})
	local files = read(contents.capture_file_contents({ "/a" }, { window_content_path = "/a", window_content_has_unsaved_changes = false, window_content_given = nil }))
	eq(content_of(files, "/a"), nil)
	files = read(contents.capture_file_contents({ "/a" }, { window_content_path = "/a", window_content_has_unsaved_changes = true, window_content_given = create_given("this window") }))
	eq(content_of(files, "/a"), "this window")
end

function T.a_folder_is_copied_with_the_changes_of_the_files_in_it()
	local contents = create_contents({ { path = "/box/inner/a", content = "changed" }, { path = "/box 2/b", content = "elsewhere" } }, { ["/box/c"] = "kept" })
	local inside = read(contents.capture_file_contents({ "/box" }, nil))["/box"].changed_files_inside
	table.sort(inside, function(one, other) return one.path_inside_folder < other.path_inside_folder end)
	eq(#inside, 2)
	eq(inside[1].path_inside_folder, "c") eq(inside[1].changed_file_content.shown_file_bytes, "kept")
	eq(inside[2].path_inside_folder, "inner/a") eq(inside[2].changed_file_content.shown_file_bytes, "changed")
	eq(contents.has_any_unsaved_changes({ "/box/inner" }), true) eq(contents.has_any_unsaved_changes({ "/box/other", "/bo" }), false)
end

function T.a_folder_is_copied_without_files_that_were_removed_from_it()
	local contents, opened = create_contents({}, { ["/box/removed"] = "kept" }, nil, "/box/removed")
	eq(#read(contents.capture_file_contents({ "/box" }, nil))["/box"].changed_files_inside, 0) eq(#opened, 0)
	eq(contents.has_any_unsaved_changes({ "/box" }), false)
end

function T.changes_that_cannot_be_read_stop_the_copy()
	local contents = create_contents({ { path = "/a", content = "changed", cannot_tell = true } }, {})
	local files, why = read(contents.capture_file_contents({ "/a" }, nil))
	eq(files, nil) assert(why:find("unsaved changes that can't be copied", 1, true), why)
end

function T.a_copy_has_all_changes_only_if_nothing_else_is_kept_of_the_file()
	local windows = { { path = "/draft", content = "drawn on" } }
	local contents = create_contents(windows, {}, "/draft")
	local function has_all(identifier)
		local result
		contents.check_contains_all_changes("/draft", { shown_content_identifier = identifier }, function(is_all) result = is_all end)
		return result
	end
	eq(has_all("drawn on"), true) eq(has_all("earlier"), false)
	windows[2] = { path = "/draft", content = "another window" }
	eq(has_all("drawn on"), false)
end

function T.what_ends_in_a_replaced_window_belongs_to_the_new_one()
	local replacements = window_replacements.create_window_replacements()
	local first, second, third, log = {}, {}, {}, {}
	local name_by_window = { [first] = "first", [second] = "second", [third] = "third" }
	local function add() replacements.run_in_current_window(first, function(window, has_same_undo_history) log[#log + 1] = name_by_window[window] .. (has_same_undo_history and " same" or " other") end) end
	add()
	replacements.begin_replacement(first) add() eq(#log, 1, "waits")
	replacements.finish_replacement(first, second, true) eq(log[2], "second same")
	replacements.begin_replacement(second) add() replacements.finish_replacement(second, third, false) eq(log[3], "third other")
	replacements.begin_replacement(third) add() replacements.finish_replacement(third, nil, false) eq(log[4], "third other", "the new window couldn't be opened")
	eq(#log, 4)
end

function T.the_copy_of_a_program_is_a_program()
	eq(execute_permission.permissions_with_execute_bits(420, true), 493, "644 to 755") eq(execute_permission.permissions_with_execute_bits(384, true), 448, "600 to 700")
	eq(execute_permission.permissions_with_execute_bits(493, false), 420, "755 to 644")
	local folder, files = support.directory(), support.files
	folder.write("program", "a") folder.write("copy", "b") folder.write("text", "c")
	local function path(name) return folder.path .. "/" .. name end
	assert(files.set_permissions(path("program"), 448))
	eq(execute_permission.copy_execute_permission(files, path("text"), path("copy")), nil)
	eq(execute_permission.has_execute_bit(files.status(path("copy")).permission_bits), false)
	eq(execute_permission.copy_execute_permission(files, path("program"), path("copy")), nil)
	eq(execute_permission.has_execute_bit(files.status(path("copy")).permission_bits), true)
end

return T
