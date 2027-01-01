-- What is only in a stand-in gets into the folder that it stands for (pdog.startup.fallback_folder_merge, files.fallback_folders): read again as the program reads it, also after an attempt that failed or was killed at any point.
local journals = require("pdog.journal")
local json = require("web.json")
local own_places = require("files.app_folders")
local pieces = require("text.piece_tree")
local rows = require("object_store.sqlite_database")
local stand_ins = require("files.fallback_folders")
local taking_over = require("pdog.startup.fallback_folder_merge")
local values = require("web.json_validation")
local writtens = require("pdog.edited_texts")
local support = ...
local eq = support.eq
local T = {}

local disk = support.files.get_file_system()
-- Nobody turns the computer off here, and waiting for the disk after each file takes most of a minute.
do
	local create, replace = disk.create_private_file, disk.replace_file_without_sync
	disk.sync_directory = function() return true end
	disk.replace_file = function(path, bytes) return replace(path, bytes) end
	disk.create_private_file = function(path)
		local file, why = create(path)
		if file then file.sync = function() return true end end
		return file, why
	end
end
local function written_in(folder)
	return { read = function(name) return disk.find_file_type(folder .. "/" .. name) and disk.read_file(folder .. "/" .. name) or nil end, replace = function(name, bytes, done)
		assert(disk.replace_file(folder .. "/" .. name, bytes))
		done(true)
	end, begin = function(name)
		local all = ""
		return { append = function(text)
			all = all .. text
			assert(disk.replace_file(folder .. "/" .. name, all))
		end, call_when_written = function(done) done(true) end, close = function() end }
	end, remove = function(name) disk.remove_file_or_link(folder .. "/" .. name) end, list = function()
		local out = {}
		for i, one in ipairs(disk.list_directory(folder)) do out[i] = one.name end
		return out
	end }
end
local function json_of(value) return assert(json.parse_surrogateescape(value)) end
local function record(id, path) return '{"id":"abcdef.' .. id:rep(16) .. '","path":"' .. path .. '","state":"there","token":"","used":1,"was":[]}' end
local KEY = { a = "kept/abcdef." .. ("a"):rep(16), b = "kept/abcdef." .. ("b"):rep(16), d = "kept/abcdef." .. ("d"):rep(16) }

-- One run of the program in this folder: types these texts { [key] = text }, all unsaved, adds to the store, and has these windows.
local function run_in(folder, typed, stored, windows, records)
	local on_disk = written_in(folder)
	local journal = journals.new(on_disk, error)
	local state = journal:load()
	local written = writtens.new({ journal = journal, saved = state and values.expect_fields(state).written, now_unix_seconds = function() return 0 end, now_ms = function() return 0 end, wake = function() end, changed = function() end, trouble = error })
	for key, text in pairs(typed) do
		written.adopt(key, "text", { content = pieces.from_text(text), anchor = 0, caret = 0, affinity = "before", undo_stack = {}, redo_stack = {} })
		written.closed(key, json_of('{"done":[],"undone":[],"view":{"caret":0}}'), true, true)
	end
	written.settle()
	local all = {}
	for i, at in ipairs(windows) do all[i] = '{"at":"' .. at .. '"}' end
	journal:keep({ discriminator = "object", fields = { written = written.out(), windows = json_of("[" .. table.concat(all, ",") .. "]"), closed = json_of("[]"), recent = json_of("[]") } }, function() end)
	assert(disk.replace_file(folder .. "/kept.json", '{"version":1,"maker":"abcdef00000000000000000000000000","records":[' .. table.concat(records, ",") .. ']}'))
	if stored then
		assert(disk.create_private_directories(folder .. "/stores"))
		local database = assert(rows.open_database(support.sqlite, folder .. "/stores/pdog"))
		database:execute("create table if not exists copied (text text not null) strict")
		database:execute("insert into copied values ('" .. stored .. "')")
		database:close()
	end
end
-- What a person can get at there: every unsaved text by the path of its thing, every draft's content, the windows, and the rows of each store.
local function seen_in(folder)
	local journal = journals.new(written_in(folder), error)
	local state = values.expect_fields(assert(journal:load()))
	local written = writtens.new({ journal = journal, saved = state.written, now_unix_seconds = function() return 0 end, now_ms = function() return 0 end, wake = function() end, changed = function() end, trouble = error })
	local out = { typed = {}, count = #written.unsaved(), windows = {}, stores = {}, paths = {} }
	for _, item in ipairs(values.expect_items(values.expect_fields(json_of(disk.read_file(folder .. "/kept.json"))).records)) do out.paths["kept/" .. values.expect_fields(item).id] = values.expect_fields(item).path end
	for _, key in ipairs(written.unsaved()) do
		assert(next(written.texts(key)), "unsaved changes of " .. key .. " without a text")
		for _, one in pairs(written.texts(key)) do out.typed[pieces.get_text(one.content)] = out.paths[key] or key end
	end
	for i, one in ipairs(values.expect_items(state.windows)) do out.windows[i] = values.expect_fields(one).at end
	table.sort(out.windows)
	for _, one in ipairs(disk.list_directory(folder .. "/stores") or {}) do
		if one.name:find("%-") then continue end
		local database = assert(rows.open_database(support.sqlite, folder .. "/stores/" .. one.name))
		local texts = {}
		local all = database:prepare("select text from copied order by rowid")
		all:for_each_row({}, function() texts[#texts + 1] = all:get_text_or_blob(1) end)
		out.stores[one.name] = table.concat(texts, " ")
		database:close()
	end
	return out
end
local function draft(folder, name, text)
	assert(disk.create_private_directories(folder .. "/drafts"))
	assert(disk.replace_file(folder .. "/drafts/" .. name, text))
end
local function contents(folder)
	local out = {}
	for _, one in ipairs(disk.list_directory(folder) or {}) do if one.file_type ~= "dir" then out[disk.read_file(folder .. "/" .. one.name)] = one.name end end
	return out
end
local function computer(files)
	return { files = files, random_bytes = support.files.random, now_unix_seconds = function() return 86400 * 20000 end, replace_database_file = function(from, to, coming) return require("object_store.replace_database_file")(support.sqlite, files, from, to, coming) end, memory = support.memory }
end

-- A folder, the stand-in that was filled from it, and what each of the two had since.
local function begun(change_here, change_there)
	local own = support.directory()
	local folder, stand_in = own.path .. "/state", own.path .. "/memory"
	assert(disk.create_private_directories(folder)) assert(disk.create_private_directories(stand_in))
	run_in(folder, { [KEY.a] = "before" }, "first", { KEY.a }, { record("a", "/one.txt") })
	draft(folder, "old.txt", "an old draft")
	draft(folder, "both.txt", "a draft")
	stand_ins.create_fallback_folders(disk, support.memory.view).initialize_fallback_folder(folder, stand_in, own_places.choose_initial_state_content)
	taking_over.begun(disk, stand_in)
	change_here(stand_in)
	if change_there then change_there(folder) end
	return own, folder, stand_in
end
local function here(stand_in)
	run_in(stand_in, { [KEY.a] = "typed in memory", [KEY.b] = "another one" }, "second", { KEY.b }, { record("a", "/one.txt"), record("b", "/two.txt"), record("d", stand_in .. "/drafts/new.txt") })
	draft(stand_in, "new.txt", "a new draft")
	draft(stand_in, "both.txt", "a draft in memory")
	assert(disk.remove_file_or_link(stand_in .. "/drafts/old.txt"))
	disk.replace_file(stand_in .. "/devices.json", "of memory")
end
local function there(folder)
	run_in(folder, { [KEY.a] = "typed on the disk" }, "third", { KEY.a }, { record("a", "/one.txt") })
	draft(folder, "both.txt", "a draft on the disk")
	disk.replace_file(folder .. "/devices.json", "of the disk")
end
local function after_one(folder)
	local seen, drafts = seen_in(folder), contents(folder .. "/drafts")
	eq(seen.typed["typed in memory"], "/one.txt") eq(seen.typed["another one"], "/two.txt") eq(seen.typed.before, nil)
	eq(table.concat(seen.windows, " "), KEY.b) eq(seen.stores.pdog, "first second") eq(seen.stores["pdog.apart"], nil)
	eq(drafts["a new draft"], "new.txt") eq(drafts["a draft in memory"], "both.txt") eq(drafts["an old draft"], nil) eq(drafts["a draft"], nil)
	eq(disk.read_file(folder .. "/devices.json"), "of memory")
end
local function after_both(folder, stand_in)
	local seen, drafts = seen_in(folder), contents(folder .. "/drafts")
	eq(seen.typed["typed on the disk"], "/one.txt") eq(seen.typed["another one"], "/two.txt")
	local path = assert(seen.typed["typed in memory"], "the text typed in memory")
	eq(path:sub(1, #folder + 8), folder .. "/drafts/") eq(disk.find_file_type(path), "file")
	-- Each once, also after an attempt that had written the session already.
	eq(seen.count, 3)
	eq(table.concat(seen.windows, " "), KEY.a .. " " .. KEY.b)
	assert(drafts["a new draft"] and drafts["a draft in memory"] and drafts["a draft on the disk"], "every draft")
	eq(seen.stores.pdog, "first third")
	local others = contents(folder)
	assert(others["of memory"] and others["of the disk"], "both of a file that can't be joined")
	local apart = false
	for name, texts in pairs(seen.stores) do apart = apart or name ~= "pdog" and texts == "first second" end
	eq(apart, true) eq(disk.find_file_type(stand_in), nil)
end

function T.what_was_only_in_memory_comes_after_what_nobody_changed()
	local own, folder, stand_in = begun(here)
	local places = { { moved_from = stand_in, moved_to = folder } }
	local tells = assert(taking_over.merge_fallback_folder(computer(disk), folder, stand_in, places))
	eq(#tells, 0) eq(disk.find_file_type(stand_in), nil)
	after_one(folder)
	local place = own_places.app_folder_from_path(disk, folder)
	place.list_possible_paths = function() return { folder, stand_in } end
	taking_over.lead_on(disk, stand_ins.create_fallback_folders(disk, support.memory.view), folder, { place })
	eq(seen_in(folder).paths[KEY.d], folder .. "/drafts/new.txt")
	own.remove()
end

-- What the program begins to save would otherwise be left out where two sessions are joined.
function T.every_part_of_a_session_has_a_way_to_be_joined()
	local source = assert(support.files.read_file(support.root .. "/lua/pdog/program.lua"))
	local given = assert(source:match("o%.journal:keep%(object(%b())"), "where the session is saved"):sub(3, -3)
	local found = {}
	for name in given:gsub("%b{}", ""):gsub("%b()", ""):gmatch("([%w_]+) = ") do found[#found + 1] = name end
	table.sort(found)
	local known = {}
	for name in pairs(require("pdog.joined_sessions").FIELDS) do known[#known + 1] = name end
	table.sort(known)
	eq(table.concat(found, " "), table.concat(known, " "))
end

function T.what_was_only_read_in_memory_leaves_the_folder_alone()
	local own, folder, stand_in = begun(function() end, there)
	eq(#assert(taking_over.merge_fallback_folder(computer(disk), folder, stand_in, {})), 0)
	local seen = seen_in(folder)
	eq(seen.typed["typed on the disk"], "/one.txt") eq(seen.stores.pdog, "first third") eq(disk.find_file_type(stand_in), nil)
	eq(#disk.list_directory(folder .. "/drafts"), 2)
	own.remove()
end

function T.of_two_versions_both_stay_and_the_person_is_told()
	local own, folder, stand_in = begun(here, there)
	local tells = assert(taking_over.merge_fallback_folder(computer(disk), folder, stand_in, { { moved_from = stand_in, moved_to = folder } }))
	after_both(folder, stand_in)
	local all = table.concat(tells, "\n")
	for _, what in ipairs({ "devices.json", "clipboard history", "“both.txt”", "“one.txt”" }) do assert(all:find(what, 1, true), what .. ": " .. all) end
	eq(#tells, 4)
	own.remove()
end

-- is_killed: from that operation on, nothing is done any more; else only nothing can be written in this folder, as on a full disk.
local function stopped_at(count, is_killed, folder)
	local files, done = setmetatable({}, { __index = disk }), 0
	for _, name in ipairs({ "create_private_file", "replace_file", "rename_and_replace", "create_private_directories", "sync_directory", "remove_file_or_link", "remove_empty_directory" }) do
		files[name] = function(...)
			done = done + 1
			local is_there = (...):sub(1, #folder) == folder and not name:find("^remove")
			if done >= count and (is_killed or is_there) then return nil, "stopped" end
			return disk[name](...)
		end
	end
	return files, function() return done >= count end
end
local function stopped_anywhere(change_there, check)
	for _, is_killed in ipairs({ true, false }) do
		local count, is_over = 0, false
		while not is_over do
			count = count + 1
			local own, folder, stand_in = begun(here, change_there)
			local places = { { moved_from = stand_in, moved_to = folder } }
			local files, is_stopped = stopped_at(count, is_killed, folder)
			local tells = taking_over.merge_fallback_folder(computer(files), folder, stand_in, places)
			is_over = not is_stopped()
			if not tells then
				-- The program goes on there.
				local seen = seen_in(stand_in)
				assert(seen.typed["typed in memory"] and seen.typed["another one"] and seen.stores.pdog == "first second", "the stand-in is whole")
			end
			if disk.find_file_type(stand_in) then assert(taking_over.merge_fallback_folder(computer(disk), folder, stand_in, places)) end
			local ok, why = pcall(check, folder, stand_in)
			assert(ok, (is_killed and "killed" or "full") .. " at " .. count .. ": " .. tostring(why))
			own.remove()
		end
		assert(count > 20, "it was stopped at each of its steps")
	end
end
function T.an_attempt_that_was_stopped_anywhere_is_made_good_by_the_next() stopped_anywhere(nil, after_one) end
function T.so_is_one_that_had_two_versions() stopped_anywhere(there, after_both) end

return T
