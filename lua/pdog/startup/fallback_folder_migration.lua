-- Puts what an earlier run could only keep in memory (files.app_folders) into the state folder, now that it can be written to. The stand-in is removed once all of it is there, on the disk.
--
--   taking_over.begun(files, stand_in): to be called once a stand-in for the state has been begun: keeps the session that it begins with, by which join tells later what is new
--   taking_over.moved(taking, own) -> MovedFolders: from where anything in stand-ins for these OwnPlaces could be to where it is now
--   taking_over.renamed(files, folders) -> MovedFolders: for each of these folders of all programs in which the program's own has its new name and nothing has the earlier one (files.former_app_name): from where to where it went
--   taking_over.lead_on(files, taking, state, own, others): makes the session in this folder have the paths that things have now. To be called at each start, before the session is read. others: MovedFolders for other reasons than a stand-in
--   taking_over.take(o, folder, stand_in, places) -> what the person has to know, a list, or nil and why it isn't all in the folder; then the program has to go on in the stand-in, in which nothing is missing
--     o: a Computer. places: the program's folders that can have been elsewhere (pdog.joined_sessions). Nobody else may use either folder
--   As long as nobody else changed the folder since the stand-in was filled from it, the stand-in is what comes after it, and takes its place, part by part. A part that both have changed:
--     the session, typed texts and drafts are joined, and nothing of either is left out (pdog.joined_sessions)
--     a store, and any other file, can't be joined: that of the folder stays, the other one is put beside it, whole, as NAME.apart, and the person is told
local abilities = require("computer.platform_interface")
local earlier_name = require("files.former_app_name")
local journals = require("pdog.journal")
local json = require("web.json")
local joined_sessions = require("pdog.joined_sessions")
local on_disk = require("files.file_system")
local own_places = require("files.app_folders")
local paths = require("path")
local stand_ins = require("files.fallback_folders")
local values = require("web.json_validation")

--: local Json = json.Json

local M = {}

local SESSION, NEWER_SESSION, KEPT, BEFORE = "open.json", "open.new.json", "kept.json", ".session-before"
local APART = ".apart"
-- In the stand-in, while it's taken over: what was put into the folder under a name that nothing else had, so that an attempt after one that was cut off doesn't add it twice.
local ADDED = ".added"

function M.begun(files, stand_in)
	--: is(files, on_disk.Files); is(stand_in, String)
	--: returns()
	local before = stand_in .. "/" .. BEFORE
	if not files.find_file_type(before) then files.replace_file(before, files.read_file(stand_in .. "/" .. SESSION) or "", true) end
end

function M.list_moved_folders(taking, own)
	--: is(taking, stand_ins.StandIns); is(own, List(own_places.AppFolder))
	--: returns(List(joined_sessions.MovedFolder))
	local out = {} --: is(out, List(joined_sessions.MovedFolder))
	for _, place in ipairs(own) do
		for from, to in pairs(taking.renamed_in(place.place_path)) do out[#out + 1] = { moved_from = from, moved_to = to } end
		for _, one in ipairs(place.possible_paths()) do if one ~= place.place_path and one ~= place.stands_for then out[#out + 1] = { moved_from = one, moved_to = place.place_path } end end
	end
	return out
end

function M.renamed(files, folders)
	--: is(files, on_disk.Files); is(folders, List(String))
	--: returns(List(joined_sessions.MovedFolder))
	local out = {} --: is(out, List(joined_sessions.MovedFolder))
	for _, folder in ipairs(folders) do
		local before, now = paths.join(folder, earlier_name.EARLIER), paths.join(folder, earlier_name.NAME)
		if files.find_file_type(now) and files.is_free(before) then out[#out + 1] = { moved_from = before, moved_to = now } end
	end
	return out
end

function M.lead_on(files, taking, state, own, others)
	--: is(files, on_disk.Files); is(taking, stand_ins.StandIns); is(state, String); is(own, List(own_places.AppFolder)); is(others, List(joined_sessions.MovedFolder))
	--: returns()
	local all_moved = M.list_moved_folders(taking, own)
	for _, one in ipairs(others) do all_moved[#all_moved + 1] = one end
	local function change(name, now)
		--: is(name, String); is(now, Function({ String }, { String }))
		--: returns()
		local path = state .. "/" .. name
		local text = files.find_file_type(path) and files.read_file(path)
		local new = text and now(text)
		if new and new ~= text then files.replace_file(path, new) end
	end
	for _, name in ipairs({ SESSION, NEWER_SESSION }) do change(name, function(text) return joined_sessions.steps_at(text, all_moved) end) end
	-- Drafts are found by their folder, so those of the folder itself are followed into its stand-in too. Things in the data folder can be read where they were.
	local all = { unpack(all_moved) }
 --: is(all, List(joined_sessions.MovedFolder))
	for _, place in ipairs(own) do if place.place_path == state and place.is_stand_in then all[#all + 1] = { moved_from = place.stands_for, moved_to = state } end end
	change(KEPT, function(text) return joined_sessions.update_reference_paths(text, joined_sessions.led(all)) end)
end

local function part_of(name)
	--: is(name, String)
	--: returns(String)
	if name == SESSION or name == NEWER_SESSION or name == KEPT or name:find("^written%.%d+$") or name:find("^drafts/") then return "session" end
	return name:find("^stores/") and "store" or "file"
end

-- What the file of a typed text says.
local function text_in(bytes)
	--: is(bytes, String)
	--: returns(Optional(journals.Written))
	local disk = { read = function(name) return name == "written.1" and bytes or nil end, replace = function() end, begin = function() error("nothing is written here", 0) end, remove = function() end,
		list = function() return { "written.1" } end } --: is(disk, journals.Disk)
	return journals.new(disk, function() end):text(1)
end

function M.migrate_fallback_folder(o, folder, stand_in, places)
	--: is(o, abilities.Computer); is(folder, String); is(stand_in, String); is(places, List(joined_sessions.MovedFolder))
	--: returns(Optional(List(String)), Optional(String))
	local files, taking, tells = o.files, stand_ins.new(o.files, o.memory.view), {} --: is(tells, List(String))
	-- The marks (files.fallback_folders) that they had, by path. planned: the session that names them, once nothing else is missing.
	local added, planned = {}, "" --: is(added, Map(String, String)); is(planned, String)
	local function note_added()
		local marks, said = {}, {} --: is(marks, Map(String, Json)); is(said, List(Json))
		for path, mark in pairs(added) do marks[path] = mark end
		for i, one in ipairs(tells) do said[i] = one end
		local ok, why = files.replace_file(stand_in .. "/" .. ADDED, json.serialize_surrogateescape({ discriminator = "object", fields = { added = { discriminator = "object", fields = marks }, tells = { discriminator = "list", items = said }, planned = planned } }), true)
		if not ok then error(why or "it can't be written", 0) end
	end
	local function adding(path)
		--: is(path, String)
		--: returns(stand_ins.BeforeRenameCallback)
		return function(mark)
			added[path] = mark
			note_added()
		end
	end
	-- All of it is still in the stand-in. What somebody changed since is no copy any more.
	local function take_back()
		for path, mark in pairs(added) do
			if taking.find_version_tag(path) == mark then files.remove(path) end
			-- Only an empty one can be removed.
			files.remove_dir(path:match("^(.*)/") or path)
		end
		added, tells, planned = {}, {}, ""
	end
	local since = taking.changes_since(folder, stand_in)
	local function must(ok, why)
		--: is(ok, Optional(Boolean)); is(why, Optional(String))
		--: returns()
		if not ok then error(why or "it can't be written", 0) end
	end
	local function there(name)
		--: is(name, String)
		--: returns(String)
		return folder .. "/" .. name
	end
	local function here(name)
		--: is(name, String)
		--: returns(String)
		return stand_in .. "/" .. name
	end
	local function is_file_here(name)
		--: is(name, String)
		--: returns(Boolean)
		local status = files.status(here(name))
		return status ~= nil and status.file_type == "file"
	end
	local parts = { session = {}, store = {}, file = {} } --: is(parts, Map(String, List(String)))
	for _, name in ipairs(since.all_names()) do
		if name ~= BEFORE and name ~= ADDED and own_places.begins_state(name) ~= "nothing" then
			local part = parts[part_of(name)]
			if part then part[#part + 1] = name end
		end
	end
	local function any(names, is_so)
		--: is(names, List(String)); is(is_so, Function({ String }, { Boolean }))
		--: returns(Boolean)
		for _, name in ipairs(names) do if is_so(name) then return true end end
		return false
	end
	-- The folder has these as it had them, so they're only older.
	local function put(names)
		--: is(names, List(String))
		--: returns()
		for _, name in ipairs(names) do if since.is_stand_in_changed(name) and is_file_here(name) then must(taking.copy_safely(here(name), there(name))) end end
		-- Only now is nothing needed any more that the program had removed.
		for _, name in ipairs(names) do if since.was_in_both(name) and not files.status(here(name)) and files.status(there(name)) then must(files.remove(there(name))) end end
		for _, name in ipairs(names) do since.now_equal(name) end
		since.keep_marks()
	end
	local function set_apart(name)
		--: is(name, String)
		--: returns(String)
		return taking.first_free(there(name) .. APART)
	end
	local function tell_apart(what, path)
		--: is(what, String); is(path, String)
		--: returns()
		tells[#tells + 1] = what .. " had been changed in two places, which can't be brought together. The changes that were only in memory are kept in " .. path .. ", but aren't shown."
	end

	local function take_files()
		for _, name in ipairs(parts.file or {}) do
			if not since.is_stand_in_changed(name) then continue end
			if not since.is_folder_changed(name) then put({ name })
			elseif is_file_here(name) then
				local path = set_apart(name)
				tell_apart(name, path)
				must(taking.copy_safely(here(name), path, adding(path)))
			end
		end
		-- Asked for by a start that couldn't write to the folder.
		for _, one in ipairs(files.list(here("asked")) or {}) do
			local name = "asked/" .. one.name
			if is_file_here(name) and files.is_free(there(name)) then must(taking.copy_safely(here(name), there(name))) end
		end
	end
	local function take_stores()
		local stores = {} --: is(stores, List(String))
		for _, name in ipairs(parts.store or {}) do if not name:find("%-wal$") and not name:find("%-contents/") and is_file_here(name) then stores[#stores + 1] = name end end
		for _, store in ipairs(stores) do
			local own, contents = { store, store .. "-wal" }, {} --: is(contents, List(String))
			for _, name in ipairs(parts.store or {}) do if name:sub(1, #store + 10) == store .. "-contents/" then contents[#contents + 1] = name end end
			if not any(own, since.is_stand_in_changed) then continue end
			local move, why = o.replace_database_file, "SQLite is missing" --: is(why, Optional(String))
			local function moved(to, coming)
				--: is(to, String); is(coming, stand_ins.BeforeRenameCallback)
				--: returns(Optional(Boolean))
				if not move then return nil end
				local ok, trouble = move(here(store), to, function(path) coming(taking.find_version_tag(path) or "") end)
				why = trouble
				return ok
			end
			-- Of the large contents, those that the folder has already are links. They come first, as the store names them.
			local function take_contents(to, is_whole)
				--: is(to, String); is(is_whole, Boolean)
				--: returns()
				for _, name in ipairs(contents) do
					local target = to .. "-contents/" .. name:sub(#store + 11)
					if (is_file_here(name) or is_whole and files.find_file_type(here(name)) == "file") and files.is_free(target) then must(taking.copy_safely(here(name), target, is_whole and adding(target) or nil)) end
				end
			end
			if not any(own, since.is_folder_changed) then
				take_contents(there(store), false)
				if moved(there(store), function(mark) since.record_incoming_file(store, mark) end) then
					-- What was erased for good isn't to stay in the folder.
					for _, name in ipairs(contents) do if since.was_in_both(name) and not files.status(here(name)) then files.remove(there(name)) end end
					for _, name in ipairs({ unpack(own), unpack(contents) }) do since.now_equal(name) end
					since.keep_marks()
					continue
				end
			end
			local path = set_apart(store)
			take_contents(path, true)
			if not moved(path, adding(path)) then
				-- One that SQLite can't read is kept as it is. On a full disk that fails as well.
				for _, name in ipairs(own) do
					local target = path .. name:sub(#store + 1)
					if is_file_here(name) then must(taking.copy_safely(here(name), target, adding(target))) end
				end
				tells[#tells + 1] = "The clipboard history, the shelf, and properties and saved searches that were only in memory can't be read: " .. (why or "") .. ". It's kept in " .. path .. "."
			else tell_apart("The clipboard history, the shelf, and properties and saved searches", path) end
		end
	end
	local function take_session()
		local names = parts.session or {}
		if not any(names, since.is_stand_in_changed) then return end
		if not any(names, since.is_folder_changed) then
			-- The session names the others, so it comes last.
			local all = {} --: is(all, List(String))
			for _, name in ipairs(names) do if name ~= SESSION and name ~= NEWER_SESSION then all[#all + 1] = name end end
			for _, name in ipairs(names) do if name == SESSION or name == NEWER_SESSION then all[#all + 1] = name end end
			return put(all)
		end
		local function number_in(name)
			--: is(name, String)
			--: returns(Optional(Number))
			return tonumber(name:match("^written%.(%d+)$") or "")
		end
		local led = {} --: is(led, List(joined_sessions.MovedFolder))
		for _, name in ipairs(names) do
			if not name:find("^drafts/") or not is_file_here(name) or not since.is_stand_in_changed(name) then continue end
			local to = there(name)
			if not files.is_free(to) then
				if taking.is_same_file(here(name), to) then continue end
				if since.is_folder_changed(name) then
					to = taking.first_free(to)
					led[#led + 1] = { moved_from = here(name), moved_to = to }
					tells[#tells + 1] = "The draft “" .. (name:match("[^/]*$") or name) .. "” had two versions. One of them is now “" .. (to:match("[^/]*$") or to) .. "”."
				end
			end
			must(taking.copy_safely(here(name), to, since.is_folder_changed(name) and adding(to) or nil))
		end
		for _, one in ipairs(places) do led[#led + 1] = one end
		-- By what is read at the start (pdog.journal's load): the other name is used once the first one can't be read.
		local function side(of)
			--: is(of, Function({ String }, { String }))
			--: returns(joined_sessions.KeptSession, Boolean)
			local first, second, texts = files.read_file(of(SESSION)), files.read_file(of(NEWER_SESSION)), {} --: is(texts, Map(Number, String))
			local is_read = not first or json.parse_surrogateescape(first) ~= nil
			local kept = files.read_file(of(KEPT))
			for _, name in ipairs(names) do
				local number = number_in(name)
				local bytes = number and files.find_file_type(of(name)) and files.read_file(of(name))
				if number and bytes then texts[number] = bytes end
			end
			local session = is_read and first or not is_read and second or nil
			local out = { open_text = session and joined_sessions.steps_at(session, led) or nil, kept_table = kept and joined_sessions.update_reference_paths(kept, joined_sessions.led(led)) or nil, text_files = texts } --: is(out, joined_sessions.KeptSession)
			return out, is_read
		end
		local first, is_read = side(there)
		local second, is_read_here = side(here)
		if not is_read_here then
			local path = set_apart(SESSION)
			must(taking.copy_safely(here(SESSION), path, adding(path)))
			tell_apart("The list of open windows", path)
		end
		local before = files.read_file(here(BEFORE))
		local joined = joined_sessions.join(first, second, {
			was_changed_there = function(number) return since.is_folder_changed(("written.%d"):format(number)) end, was_changed_here = function(number) return since.is_stand_in_changed(("written.%d"):format(number)) end,
			make_draft = function(name, content)
				local path = taking.first_free(there("drafts/" .. name))
				local ok, why = taking.write_safely(content, path, adding(path))
				return ok and path or nil, why
			end, random_hex = function(count)
				return (o.random_bytes(count):gsub(".", function(one) return ("%02x"):format(one:byte() or 0) end))
			end, day_now = math.floor(o.now_unix_seconds() / 86400), text_in = text_in, session_before = before ~= "" and before or nil })
		for number, bytes in pairs(joined.added_files) do
			local path = there(("written.%d"):format(number))
			must(taking.write_safely(bytes, path, adding(path)))
		end
		for _, one in ipairs(joined.for_person) do tells[#tells + 1] = one end
		local kept = joined.joined_table
		if kept then must(files.replace_file(there(KEPT), kept)) end
		planned = joined.joined_open
		note_added()
		must(files.replace_file(there(is_read and SESSION or NEWER_SESSION), joined.joined_open))
	end
	local earlier = files.find_file_type(stand_in .. "/" .. ADDED) and files.read_file(stand_in .. "/" .. ADDED)
	local is_whole = false
	if earlier then
		pcall(function()
			local f = values.expect_fields(json.parse_surrogateescape(earlier))
			for path, mark in pairs(values.expect_fields(f.added)) do added[path] = values.expect_text(mark) end
			for i, one in ipairs(values.expect_items(f.tells)) do tells[i] = values.expect_text(one) end
			planned = values.expect_text(f.planned)
		end)
		for _, name in ipairs({ SESSION, NEWER_SESSION }) do is_whole = is_whole or planned ~= "" and files.read_file(there(name)) == planned end
	end
	if is_whole then
		taking.remove_stand_in(stand_in)
		return tells
	end
	take_back()
	local ok, why = pcall(function()
		must(files.make_private(folder))
		take_files()
		take_stores()
		-- Last: after it, the folder has more than the stand-in, so nothing may go wrong that would make the program go on there.
		take_session()
	end)
	if not ok then
		take_back()
		files.remove(stand_in .. "/" .. ADDED)
		return nil, why
	end
	taking.remove_stand_in(stand_in)
	return tells
end

return M
