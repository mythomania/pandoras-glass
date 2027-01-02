-- The session that a program kept in one folder, brought to another one or together with the session that is there (pdog.startup.fallback_folder_merge). Only texts and tables: nothing here reads or writes a file.
--
--   joined_sessions.led(places) -> led(path): where what had this path is now, or the path itself. places: a list of { moved_from, moved_to }: folders of the program's own that are elsewhere now, and files in them, those first
--   joined_sessions.kept_at(text, led) -> the table of kept things (pdog.disk_references) with the paths that its records have now. The path before stays in `was`, as others can have written it down
--   joined_sessions.steps_at(text, places) -> the text of a session, in which addresses have those folders in them, with where they are now
--   joined_sessions.join(there, came, tools) -> JoinedSession. there, came: the KeptSession of the folder, and the one to be brought to it. Of each text that both have changed, the one that came becomes a draft of its
--     own, so that both can be opened. Windows and closed windows of both are in it
--     tools: was_changed_there(number), was_changed_here(number): since the two were one, the file of that text was changed there, or in the one that came. make_draft(name, content) -> the path of a new draft
--       day_now: in days since 1970. random_hex(count) -> so many bytes that nobody can guess, as hexadecimal digits. session_before: the text of the session when the two were one, if it's known. text_in(bytes) -> what the file of a text says (pdog.journal's Written), or nil if it can't be read
--     JoinedSession: joined_open, joined_table; added_files: { [number] = bytes }: files of typed texts to be added; for_person: what the person has to know
--   joined_sessions.FIELDS: all that a session has (pdog.program's keep), which lua/pdog_tests/taking_over_test.lua compares
local journals = require("pdog.journal")
local json = require("web.json")
local kept_on_disk = require("pdog.disk_references")
local percent = require("web.percent_encoding")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: MovedFolder = { moved_from = String, moved_to = String }
-- open_text, kept_table: the texts of open.json and kept.json, nil without one. text_files: the files of typed texts, by their numbers
--: KeptSession = { open_text = Optional(String), kept_table = Optional(String), text_files = Map(Number, String) }
--: JoiningTools = { was_changed_there = Function({ Number }, { Boolean }), was_changed_here = Function({ Number }, { Boolean }), make_draft = Function({ String, String }, { Optional(String), Optional(String) }),
--:     random_hex = Function({ Number }, { String }), text_in = Function({ String }, { Optional(journals.Written) }), session_before = Optional(String), day_now = Number }
--: is_data_type(JoiningTools)
--: JoinedSession = { joined_open = String, joined_table = Optional(String), added_files = Map(Number, String), for_person = List(String) }

-- joined: both are in the result. first: that of the folder counts, and the other one's only where it has none. They say how the program was used, and nothing that anybody typed for later.
M.FIELDS = { windows = "joined", closed = "joined", written = "joined", recent = "joined", settings = "joined", finding = "first", knows_copies = "first", use = "first", chosen = "first", slots = "first", recently_used_actions = "first", contextual_action_use = "first", screenshot_draft_titles = "joined" } --: is(M.FIELDS, Map(String, String))
local MOST_WAS = 4

local function object(fields)
	--: is(fields, Map(String, Json))
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end
local function list(items)
	--: is(items, List(Json))
	--: returns(Json)
	return { discriminator = "list", items = items }
end
-- The fields of a JSON object, or none.
local function fields_in(value)
	--: is(value, Optional(Json))
	--: returns(Map(String, Json))
	local worked, found_there = pcall(function() return values.expect_fields(value) end)
	return worked and found_there or {}
end
local function items_in(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	local worked, found_there = pcall(function() return values.expect_items(value) end)
	return worked and found_there or {}
end
-- The same as tables of one's own, to change them.
local function own_fields(value)
	--: is(value, Optional(Json))
	--: returns(Map(String, Json))
	local out = {} --: is(out, Map(String, Json))
	for name, one in pairs(fields_in(value)) do out[name] = one end
	return out
end
local function own_items(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	local out = {} --: is(out, List(Json))
	for i, one in ipairs(items_in(value)) do out[i] = one end
	return out
end
local function text_of(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end

function M.led(places)
	--: is(places, List(MovedFolder))
	--: returns(Function({ String }, { String }))
	return function(path)
		--: is(path, String)
		for _, one in ipairs(places) do
			if path == one.moved_from then return one.moved_to end
			if path:sub(1, #one.moved_from + 1) == one.moved_from .. "/" then return one.moved_to .. path:sub(#one.moved_from + 1) end
		end
		return path
	end
end

function M.update_reference_paths(text, led)
	--: is(text, String); is(led, Function({ String }, { String }))
	--: returns(String)
	local worked, found_there = pcall(function()
		local all, records, is_another = {}, {}, false --: is(all, Map(String, Json)); is(records, List(Json))
		for name, value in pairs(values.expect_fields(json.parse_surrogateescape(text))) do all[name] = value end
		for i, item in ipairs(values.expect_items(all.records)) do
			local record = values.expect_fields(item)
			local path = values.expect_text(record.path)
			local now = led(path)
			records[i] = item
			if now ~= path then
				local was = { path } --: is(was, List(Json))
				for _, one in ipairs(items_in(record.was)) do if one ~= path and one ~= now and #was < MOST_WAS then was[#was + 1] = one end end
				local new = own_fields(item)
				new.path, new.was = now, list(was)
				records[i], is_another = object(new), true
			end
		end
		all.records = list(records)
		return is_another and json.serialize_surrogateescape(object(all)) or text
	end)
	return worked and found_there or text
end

-- As an address has a path in it: as JSON, and then encoded (web.resource_server).
local function in_address(path)
	--: is(path, String)
	--: returns(String)
	return percent.encode_resource_address_part(json.serialize_surrogateescape(path):sub(2, -2))
end

function M.steps_at(text, places)
	--: is(text, String); is(places, List(MovedFolder))
	--: returns(String)
	local from, to = {}, {} --: is(from, List(String)); is(to, List(String))
	for _, one in ipairs(places) do
		local before = in_address(one.moved_from)
		-- In the file it's JSON once more. Most sessions have none of them, and aren't read here.
		if text:find(json.serialize_surrogateescape(before):sub(2, -2), 1, true) then from[#from + 1], to[#to + 1] = before, in_address(one.moved_to) end
	end
	if #from == 0 then return text end
	local function now(value, name)
		--: is(value, Json); is(name, String)
		--: returns(Json)
		if type(value) == "string" then
			-- Only addresses: a person can have typed anything elsewhere.
			if name ~= "at" then return value end
			for i, before in ipairs(from) do
				local first, last = value:find(before, 1, true)
				local after, new = last and value:sub(last + 1, last + 3) or "", to[i]
				if first and last and new and (after == "%2F" or after:sub(1, 1) == "\"") then return value:sub(1, first - 1) .. new .. value:sub(last + 1) end
			end
			return value
		end
		if type(value) ~= "table" then return value end
		if value.discriminator == "object" then
			local fields = {} --: is(fields, Map(String, Json))
			for key, one in pairs(value.fields) do fields[key] = now(one, key) end
			return object(fields)
		end
		if value.discriminator == "list" then
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(value.items) do items[i] = now(one, name) end
			return list(items)
		end
		return value
	end
	local read = json.parse_surrogateescape(text)
	if read == nil then return text end
	local all = read
	local worked, value = pcall(function() return json.serialize_surrogateescape(now(all, "")) end)
	return worked and value or text
end

-- Whether one of these is the same as `value`.
local function has(all, value)
	--: is(all, List(Json)); is(value, Json)
	--: returns(Boolean)
	local wanted = json.serialize_surrogateescape(value)
	for _, one in ipairs(all) do if json.serialize_surrogateescape(one) == wanted then return true end end
	return false
end

function M.join(there, came, tools)
	--: is(there, KeptSession); is(came, KeptSession); is(tools, JoiningTools)
	--: returns(JoinedSession)
	local tells, added = {}, {} --: is(tells, List(String)); is(added, Map(Number, String))
	local session = own_fields(there.open_text and json.parse_surrogateescape(there.open_text))
	local kept = own_fields(there.kept_table and json.parse_surrogateescape(there.kept_table))
	local came_kept = fields_in(came.kept_table and json.parse_surrogateescape(came.kept_table))
	local before_session = fields_in(tools.session_before and json.parse_surrogateescape(tools.session_before))

	-- What is kept: the identifiers of both, which are random, so two are only equal if they're the same thing's. Where both have made one for a path, that of the folder is used.
	local records, by_id, by_path, is_now = own_items(kept.records), {}, {}, {} --: is(by_id, Set(String)); is(by_path, Map(String, String)); is(is_now, Map(String, String))
	for _, item in ipairs(records) do
		local f = fields_in(item)
		local id, path = text_of(f.id), text_of(f.path)
		if id then by_id[id] = true end
		if id and path and f.state ~= "lost" then by_path[path] = id end
	end
	for _, item in ipairs(items_in(came_kept.records)) do
		local f = fields_in(item)
		local id, path = text_of(f.id), text_of(f.path)
		if not id or not path or by_id[id] then continue end
		local same = f.state ~= "lost" and by_path[path] or nil
		if same then is_now[id] = same
		else
			records[#records + 1], by_id[id] = item, true
			if f.state ~= "lost" then by_path[path] = id end
		end
	end
	local maker = text_of(kept.maker) or text_of(came_kept.maker) or tools.random_hex(16)
	kept.maker, kept.records, kept.version = maker, list(records), kept.version or came_kept.version or 1

	-- All identifiers are as long, so this changes no length that is written down in a file.
	local function with_ids(text)
		--: is(text, String)
		--: returns(String)
		if next(is_now) == nil then return text end
		return (text:gsub("%x%x%x%x%x%x%.%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x", is_now))
	end
	local came_session = fields_in(came.open_text and json.parse_surrogateescape(with_ids(came.open_text)))

	-- The typed texts, and what else views keep of things without a window.
	local entries, came_entries = own_fields(session.written), own_fields(came_session.written)
	local last = 0
	for number in pairs(there.text_files) do last = math.max(last, number) end
	for number in pairs(came.text_files) do last = math.max(last, number) end
	-- The file of a text begins with a line about it. Only that has its thing.
	local function about(bytes, key)
		--: is(bytes, String); is(key, String)
		--: returns(String)
		local line, rest = bytes:match("^([^\n]*)(.*)$")
		local own = tools.text_in(bytes)
		if not line or not rest or not own then return bytes end
		local from, to = json.serialize_surrogateescape(own.of), json.serialize_surrogateescape(key)
		local first, final = line:find("\"of\":" .. from, 1, true)
		if not first or not final then return bytes end
		return line:sub(1, first - 1) .. "\"of\":" .. to .. line:sub(final + 1) .. rest
	end
	local function add_file(bytes, key)
		--: is(bytes, String); is(key, String)
		--: returns(Number)
		last = last + 1
		added[last] = about(bytes, key)
		return last
	end
	-- By key and field: the files that no session names, as the program ended right after it began them.
	local named = {} --: is(named, Set(Number))
	for _, entry in pairs(came_entries) do for _, number in pairs(fields_in(fields_in(entry).texts)) do if type(number) == "number" then named[number] = true end end end
	for number, bytes in pairs(came.text_files) do
		local own = not named[number] and tools.text_in(bytes)
		if own then
			local key = with_ids(own.of)
			local entry = own_fields(came_entries[key])
			local texts = own_fields(entry.texts)
			local other = texts[own.name]
			-- As pdog.edited_texts has it: the later one began with all of the earlier one.
			if type(other) ~= "number" or other < number then texts[own.name] = number end
			entry.texts, entry.is_unsaved, entry.seen = object(texts), true, entry.seen or 0
			came_entries[key] = object(entry)
		end
	end
	local keys = {} --: is(keys, List(String))
	for key in pairs(came_entries) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local theirs, mine = fields_in(came_entries[key]), own_fields(entries[key])
		local texts, names = own_fields(mine.texts), {} --: is(names, List(String))
		local is_new = entries[key] == nil
		for name in pairs(fields_in(theirs.texts)) do names[#names + 1] = name end
		table.sort(names)
		for _, name in ipairs(names) do
			local number, own = fields_in(theirs.texts)[name], texts[name]
			local bytes = type(number) == "number" and came.text_files[number]
			if type(number) ~= "number" or not bytes or not tools.was_changed_here(number) then continue end
			local other = type(own) == "number" and there.text_files[own] or nil
			if other and with_ids(bytes) == other then continue end
			if not other or type(own) == "number" and not tools.was_changed_there(own) then
				texts[name], mine.is_unsaved = add_file(bytes, key), theirs.is_unsaved == true or mine.is_unsaved == true
				continue
			end
			-- Both were changed.
			local written = tools.text_in(bytes)
			local path = nil --: is(path, Optional(String))
			for _, item in ipairs(records) do
				local f = fields_in(item)
				if kept_on_disk.PREFIX .. (text_of(f.id) or "") == key then path = text_of(f.path) end
			end
			local title = path and path:match("([^/]+)/*$") or "Untitled.txt"
			-- What can't be read is given to the person as it is.
			local draft, why = tools.make_draft(title, written and require("text.piece_tree").get_text(written.saved.content) or bytes)
			if not draft then error("the unsaved changes of " .. title .. " can't be kept: " .. (why or ""), 0) end
			local id = maker:sub(1, 6) .. "." .. tools.random_hex(8)
			records[#records + 1] = object({ id = id, path = draft, token = "", state = "there", used = tools.day_now, was = list({}) })
			local new = kept_on_disk.PREFIX .. id
			-- With its undo steps. Any other field than that of a text file has nothing to be shown in there.
			if name == "text" and written then entries[new] = object({ texts = object({ [name] = add_file(bytes, new) }), is_unsaved = true, seen = theirs.seen or 0 }) end
			tells[#tells + 1] = "“" .. title .. "” had two versions of unsaved changes. One of them is now the draft “" .. (draft:match("[^/]*$") or draft) .. "”."
		end
		-- Unsaved changes that aren't a text are in the state of the view: those of several windows are kept one after another (pdog.edited_texts).
		-- Not that of a text alone: it says where the caret was, and would open one more window of the same text.
		local how = fields_in(theirs.how)
		local is_text_alone = #names > 0 and mine.how ~= nil and fields_in(how.view).caret ~= nil and #items_in(how.done) == 0 and #items_in(how.undone) == 0
		if theirs.how ~= nil and theirs.is_unsaved == true and not is_text_alone then
			local more = own_items(mine.more)
			local all = { unpack(more) } --: is(all, List(Json))
			if mine.how ~= nil then all[#all + 1] = mine.how end
			local came_states = { unpack(items_in(theirs.more)) } --: is(came_states, List(Json))
			came_states[#came_states + 1] = theirs.how
			for _, state in ipairs(came_states) do
				if has(all, state) then continue end
				all[#all + 1] = state
				if mine.how ~= nil then table.insert(more, 1, state) else mine.how = state end
				mine.is_unsaved = true
			end
			mine.more = list(more)
		elseif is_new and theirs.how ~= nil then mine.how = theirs.how end
		if is_new and next(texts) == nil and mine.how == nil then continue end
		mine.texts, mine.seen, mine.is_unsaved, mine.more = object(texts), mine.seen or theirs.seen or 0, mine.is_unsaved == true or theirs.is_unsaved == true and is_new, mine.more or list({})
		entries[key] = object(mine)
	end
	session.written = object(entries)

	-- What nobody touched since the two were one is in both, or was closed there.
	local windows, windows_before = own_items(session.windows), items_in(before_session.windows)
	for _, window in ipairs(items_in(came_session.windows)) do
		if has(windows, window) or has(windows_before, window) then continue end
		local f, is_there = fields_in(window), false
		for _, other in ipairs(windows) do
			local g = fields_in(other)
			if g.at == f.at and g.as == f.as then
				local key = text_of(f.at) or ""
				-- A text is one for all windows of its file, and is in the entries above.
				is_there = is_there or next(fields_in(fields_in(entries[key]).texts)) ~= nil or has({ g.view or false }, f.view or false)
			end
		end
		if not is_there then windows[#windows + 1] = window end
	end
	session.windows = list(windows)
	local closed = own_items(session.closed)
	for _, one in ipairs(items_in(came_session.closed)) do if not has(closed, one) and not has(items_in(before_session.closed), one) then closed[#closed + 1] = one end end
	table.sort(closed, function(a, b)
		local one, other = fields_in(a).closed_at, fields_in(b).closed_at
		return (type(one) == "number" and one or 0) < (type(other) == "number" and other or 0)
	end)
	session.closed = list(closed)
	local recent, is_recent = own_items(session.recent), {} --: is(is_recent, Set(String))
	for _, one in ipairs(recent) do is_recent[text_of(fields_in(one).key) or ""] = true end
	for _, one in ipairs(items_in(came_session.recent)) do if not is_recent[text_of(fields_in(one).key) or ""] then recent[#recent + 1] = one end end
	session.recent = list(recent)
	local titles = own_fields(session.screenshot_draft_titles)
	for key, title in pairs(fields_in(came_session.screenshot_draft_titles)) do if titles[key] == nil then titles[key] = title end end
	session.screenshot_draft_titles = object(titles)

	-- Changed settings that couldn't be written to their file.
	local mine, theirs = session.settings, came_session.settings
	if theirs ~= nil and not has({ mine or false, before_session.settings or false }, theirs) then
		local held = text_of(fields_in(theirs).held)
		if text_of(fields_in(mine).held) == nil then session.settings = theirs
		elseif held and held ~= text_of(fields_in(mine).held) then
			local draft, why = tools.make_draft("settings.toml", held)
			if not draft then error("changed settings can't be kept: " .. (why or ""), 0) end
			tells[#tells + 1] = "The settings had two versions of changes that aren't in their file. One of them is now the draft “" .. (draft:match("[^/]*$") or draft) .. "”."
		end
	end
	for name, value in pairs(came_session) do if M.FIELDS[name] ~= "joined" and session[name] == nil then session[name] = value end end
	local out = { joined_open = json.serialize_surrogateescape(object(session)), joined_table = (there.kept_table or came.kept_table or #records > 0) and json.serialize_surrogateescape(object(kept)) or nil, added_files = added, for_person = tells } --: is(out, JoinedSession)
	return out
end

return M
