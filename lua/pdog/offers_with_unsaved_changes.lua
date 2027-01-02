-- Adds unsaved changes to what is offered to the clipboard or to a drag. What is offered by pdog.item_transfer names the files
-- themselves, which is right for moving and linking them within this app, but a copy contains what the person sees
-- (pdog.unsaved_file_contents). So:
--
--   Within this app (a receiver that shares the unsaved changes): the offer has a media type of its own, by which the receiver
--     finds what was captured of the files, and copies that. Moving and linking use the files themselves, and the unsaved changes
--     stay with them.
--   Other apps, and another instance of this app, which doesn't share them: they get the addresses of new files with the changes
--     instead, and are never offered to move. A drag or cut of a file without unsaved changes is offered as before.
--
--   create_unsaved_changes_in_offers(dependencies) -> UnsavedChangesInOffers:
--     include_unsaved_changes(offered, paths, verb, window_content) -> the DataSource to offer instead, and the
--       CapturedFileContents of what is copied or cut, which is read by itself. paths: of the files and folders that are offered.
--       verb: as in pdog.item_transfer.offer. window_content: as in pdog.unsaved_file_contents
--     find_captured_file_contents(media_types) -> of an offer of this instance, or nil
--     has_unshared_unsaved_changes(media_types) -> whether it's offered by an instance that doesn't share its unsaved changes
--       with this one, so that it's to be taken like another app's files: by its addresses, and only as copies
local percent = require("web.percent_encoding")
local selections = require("window.data_exchange")
local unsaved_file_contents = require("pdog.unsaved_file_contents")

local M = {}

-- Offered if a file has unsaved changes. A receiver that doesn't share them neither moves nor links what is offered.
local UNSAVED_CHANGES_MEDIA_TYPE = "application/x-pdog-unsaved-changes"
-- Followed by the instance and a number.
local CAPTURED_CONTENTS_MEDIA_TYPE_PREFIX = "application/x-pdog-captured-contents-"
local URI_LIST, GNOME_COPIED_FILES = "text/uri-list", "x-special/gnome-copied-files"

--: UnsavedChangesInOffers = {
--:   include_unsaved_changes = Function({ selections.DataSource, List(String), String, Optional(unsaved_file_contents.ResourceWindowShownContent) }, { selections.DataSource, Optional(unsaved_file_contents.CapturedFileContents) }),
--:   find_captured_file_contents = Function({ Map(String, Boolean) }, { Optional(unsaved_file_contents.CapturedFileContents) }),
--:   has_unshared_unsaved_changes = Function({ Map(String, Boolean) }, { Boolean }),
--: }
-- running_instance_identifier: differs between running instances; only letters and digits. show_path_to_other_programs(path): the path as shown to the
-- user and given to programs that only take text. create_file_for_other_programs(name, bytes, original_path): the path of a new file
-- with them, which is a program if the original is one, or nil. copy_folder_for_other_apps(path, captured, on_copied): copies the folder to a new place, with the unsaved changes of the
-- files in it: on_copied(its path), or on_copied(nil). report_unsaved_changes_problem(text): tells the person.
--: OtherProgramAccessForCopies = {
--:   running_instance_identifier = String,
--:   show_path_to_other_programs = Function({ String }, { String }),
--:   create_file_for_other_programs = Function({ String, String, String }, { Optional(String) }),
--:   report_unsaved_changes_problem = Function({ String }, {}),
--: }
--: is_data_type(OtherProgramAccessForCopies)

local function lines_of(text, separator)
	--: is(text, String); is(separator, String)
	--: returns(List(String))
	local lines, from = {}, 1 --: is(lines, List(String)); is(from, Number)
	while from <= #text do
		local first, last = text:find(separator, from, true)
		if not first or not last then
			lines[#lines + 1] = text:sub(from)
			break
		end
		lines[#lines + 1] = text:sub(from, first - 1)
		from = last + 1
	end
	return lines
end

function M.create_unsaved_changes_in_offers(other_program_access, unsaved_file_contents_reader, copy_folder_for_other_programs)
	--: is(other_program_access, OtherProgramAccessForCopies); is(unsaved_file_contents_reader, unsaved_file_contents.UnsavedFileContents)
	--: is(copy_folder_for_other_programs, Function({ String, unsaved_file_contents.CapturedFile, Function({ Optional(String) }, {}) }, {}))
	--: returns(UnsavedChangesInOffers)
	local own_prefix = CAPTURED_CONTENTS_MEDIA_TYPE_PREFIX .. other_program_access.running_instance_identifier .. "-"
	local offer_count = 0
	-- The last one of the clipboard and the last one of a drag: earlier offers have ended.
	local latest_by_place = {} --: is(latest_by_place, Map(String, { captured_media_type = String, capture_offered_files = Function({}, { unsaved_file_contents.CapturedFileContents }) }))

	local function include_unsaved_changes(offered, paths, verb, window_content)
		--: is(offered, selections.DataSource); is(paths, List(String)); is(verb, String)
		--: is(window_content, Optional(unsaved_file_contents.ResourceWindowShownContent))
		--: returns(selections.DataSource, Optional(unsaved_file_contents.CapturedFileContents))
		local contents = unsaved_file_contents_reader
		local has_unsaved_changes = window_content ~= nil and window_content.window_content_has_unsaved_changes
		has_unsaved_changes = has_unsaved_changes or contents.has_any_unsaved_changes(paths)
		offer_count = offer_count + 1
		local captured_media_type = own_prefix .. offer_count
		local captured = nil --: is(captured, Optional(unsaved_file_contents.CapturedFileContents))
		local function capture()
			--: returns(unsaved_file_contents.CapturedFileContents)
			local existing = captured
			if existing then return existing end
			local new = contents.capture_file_contents(paths, window_content)
			captured = new
			return new
		end
		local captured_now = nil --: is(captured_now, Optional(unsaved_file_contents.CapturedFileContents))
		if verb ~= "carry" then captured_now = capture()
		-- Some programs, such as PCManFM, only accept a drop after they have received the addresses, and only check that when the
		-- pointer moves. So encoding a picture can't wait until they ask.
		elseif has_unsaved_changes then capture() end
		latest_by_place[verb == "carry" and "drag" or "clipboard"] = { captured_media_type = captured_media_type, capture_offered_files = capture }

		local media_types = {} --: is(media_types, List(String))
		local function add_own_types()
			--: returns()
			media_types[#media_types + 1] = captured_media_type
			if has_unsaved_changes then media_types[#media_types + 1] = UNSAVED_CHANGES_MEDIA_TYPE end
		end
		if not has_unsaved_changes then
			for i, one in ipairs(offered.media_types) do media_types[i] = one end
			add_own_types()
			local unchanged = { allows_move = offered.allows_move, media_types = media_types, media_types_to_store = offered.media_types_to_store, provide_data = offered.provide_data, on_offer_ended = offered.on_offer_ended } --: is(unchanged, selections.DataSource)
			return unchanged, captured_now
		end

		local text_source = selections.create_text_source("")
		local is_text_media_type = {} --: is(is_text_media_type, Set(String))
		for _, one in ipairs(text_source.media_types) do is_text_media_type[one] = true end

		-- The paths that other programs get: told(other path by path) once all of them exist, or told(nil).
		local function create_files_for_other_apps(told)
			--: is(told, Function({ Optional(Map(String, String)) }, {}))
			--: returns()
			capture().read_captured_files(function(files, why)
				if not files then
					other_program_access.report_unsaved_changes_problem(why)
					return told(nil)
				end
				local other_paths = {} --: is(other_paths, Map(String, String))
				local function next_path(i)
					--: is(i, Number)
					--: returns()
					local path = paths[i]
					if not path then return told(other_paths) end
					local file = files[path]
					local shown_content = file and file.shown_content
					if shown_content then
						local new_path = other_program_access.create_file_for_other_programs(shown_content.shown_file_name, shown_content.shown_file_bytes, path)
						if not new_path then return told(nil) end
						other_paths[path] = new_path
					elseif file and #file.changed_files_inside > 0 then
						return copy_folder_for_other_programs(path, file, function(new_path)
							if not new_path then return told(nil) end
							other_paths[path] = new_path
							next_path(i + 1)
						end)
					end
					next_path(i + 1)
				end
				next_path(1)
			end)
		end

		-- A picture is also offered as one, for programs that take no files.
		local picture_media_type = nil --: is(picture_media_type, Optional(String))
		local only_path = paths[1]
		if #paths == 1 and only_path then
			local ending = (only_path:match("%.([^./]*)$") or ""):lower()
			local given = window_content and window_content.window_content_given
			local media_type = given and given.type
			if media_type and media_type:find("^image/") then picture_media_type = media_type
			elseif ending == "qoi" or ending == "png" or ending == "jpg" or ending == "jpeg" or ending == "gif" or ending == "webp" or ending == "avif" or ending == "bmp" or ending == "svg" then picture_media_type = "image/png" end
		end
		for _, one in ipairs(offered.media_types) do
			if not picture_media_type or not one:find("^image/") then media_types[#media_types + 1] = one end
		end
		if picture_media_type then media_types[#media_types + 1] = picture_media_type end
		add_own_types()

		local function provide_data(media_type, give)
			--: is(media_type, String); is(give, Function({ Optional(String) }, {}))
			--: returns()
			if media_type == picture_media_type then
				return capture().read_captured_files(function(files, why)
					local file = files and only_path and files[only_path]
					local shown_content = file and file.shown_content
					if shown_content and shown_content.shown_media_type == media_type then return give(shown_content.shown_file_bytes) end
					if why ~= "" then other_program_access.report_unsaved_changes_problem(why) end
					give(nil)
				end)
			end
			local is_text = is_text_media_type[media_type] == true
			if media_type ~= URI_LIST and media_type ~= GNOME_COPIED_FILES and not is_text then return offered.provide_data(media_type, give) end
			create_files_for_other_apps(function(other_paths)
				if not other_paths then return give(nil) end
				offered.provide_data(media_type, function(data)
					if not data then return give(nil) end
					local replacements = {} --: is(replacements, Map(String, String))
					for path, other_path in pairs(other_paths) do
						if is_text then replacements[other_program_access.show_path_to_other_programs(path)] = other_program_access.show_path_to_other_programs(other_path)
						else replacements[percent.file_url_from_path(path)] = percent.file_url_from_path(other_path) end
					end
					local separator = media_type == URI_LIST and "\r\n" or "\n"
					local lines = lines_of(data, separator)
					for i, line in ipairs(lines) do lines[i] = replacements[line] or line end
					-- Cut files would be moved.
					if media_type == GNOME_COPIED_FILES and lines[1] == "cut" then lines[1] = "copy" end
					give(table.concat(lines, separator) .. (media_type == URI_LIST and "\r\n" or ""))
				end)
			end)
		end
		-- The clipboard's history keeps the picture as it was copied.
		local media_types_to_store = {} --: is(media_types_to_store, List(String))
		for i, one in ipairs(offered.media_types_to_store or {}) do media_types_to_store[i] = one end
		if picture_media_type and window_content and window_content.window_content_given then media_types_to_store[#media_types_to_store + 1] = picture_media_type end
		local changed = { allows_move = false, media_types = media_types, media_types_to_store = media_types_to_store, provide_data = provide_data, on_offer_ended = offered.on_offer_ended } --: is(changed, selections.DataSource)
		return changed, captured_now
	end

	local own = {
		include_unsaved_changes = include_unsaved_changes,
		find_captured_file_contents = function(media_types)
			for _, latest in pairs(latest_by_place) do
				if media_types[latest.captured_media_type] then return latest.capture_offered_files() end
			end
			return nil
		end,
		has_unshared_unsaved_changes = function(media_types)
			if not media_types[UNSAVED_CHANGES_MEDIA_TYPE] then return false end
			for media_type in pairs(media_types) do
				if media_type:sub(1, #own_prefix) == own_prefix then return false end
			end
			return true
		end,
	} --: is(own, UnsavedChangesInOffers)
	return own
end

return M
