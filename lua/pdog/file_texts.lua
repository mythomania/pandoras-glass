-- The texts of several files as they are now, with what isn't saved yet, whether they're open in a window or not: for changes in many files at once, which only "Save" writes.
--
--   texts_at.new({ folder, windows, written, at_of, now_ms }) -> Texts
--     folder(path): the folder there. windows(): the open things, by path. written: pdog.edited_texts. at_of(path): its address
--     An open one: field(): what is typed, or nil if it isn't shown as a text now. is_unsaved(). save(): as if the person had asked for it in its window
--   changed(path) -> the texts below this folder that differ from their files, by path, and which files have other changes that aren't saved, such as in the cells of a table
--   apply(set, chosen, told): makes these edits. set: a text.edit_set whose addresses are paths. told(back): it's done, and back(told) takes it back, which gives such a one again; or told(nil, why)
--   unsaved(path) -> how many files below this folder have unsaved changes. Everywhere here, the path of a file stands for that file alone
--   save(path, told): saves them. told(how many, why): why: what couldn't be saved, or nil. One in a window says that itself
-- A file whose window is closed gets the edits as unsaved changes, with what can be undone in it, so that it opens with them.
local edit_set = require("text.edit_set")
local edits = require("text.edit")
local fields = require("ui.text_field")
local files = require("files.file")
local folders = require("folders.folder")
local json = require("web.json")
local results = require("results")
local pieces = require("text.piece_tree")
local text_files = require("pdog.text_files")
local values = require("web.json_validation")
local written = require("pdog.edited_texts")

local M = {}

--: local Json = json.Json
local Open = {} --: is_interface(Open)
function Open.field()
	--: returns(Optional(fields.Field))
end
function Open.is_unsaved()
	--: returns(Boolean)
end
function Open.save()
	--: returns()
end
--: Options = { folder = Function({ String }, { folders.Folder }), windows = Function({}, { Map(String, Open) }), written = written.Written_, at_of = Function({ String }, { String }), now_ms = Function({}, { Number }) }
--: is_data_type(Options)
-- Gives how to take it back, or why it couldn't be done.
--: Told = Function({ Optional(Back), Optional(String) }, {})
--: Back = Function({ Told }, {})
--: Texts = { changed = Function({ String }, { Map(String, String), Set(String) }), apply = Function({ edit_set.EditSet, edit_set.SelectedEntryIndices, Told }, {}), unsaved = Function({ String }, { Number }), save = Function({ String, Function({ Number, Optional(String) }, {}) }, {}) }
-- One text while it's changed. field: it's open. in_file: what the file has.
--: One = { path = String, on = edits.Text, field = Optional(fields.Field), in_file = String, was_unsaved = Boolean }

-- What pdog.viewers.table shows as a table, unless its text was changed.
local TABLES = { csv = true, tsv = true, tab = true } --: is(TABLES, Set(String))

local function name_of(path)
	--: is(path, String)
	--: returns(String)
	return path:match("[^/]*$") or path
end
local function is_below(path, folder)
	--: is(path, String); is(folder, String)
	--: returns(Boolean)
	local from = folder == "/" and "/" or folder .. "/"
	return path == folder or path:sub(1, #from) == from
end
local function object(given)
	--: is(given, Map(String, Json))
	--: returns(Json)
	return { discriminator = "object", fields = given }
end
local function fields_of(given)
	--: is(given, Optional(Json))
	--: returns(Map(String, Json))
	local out = {} --: is(out, Map(String, Json))
	if type(given) == "table" and given.discriminator == "object" then
		for key, one in pairs(given.fields) do out[key] = one end
	else return out end
	return out
end

local function is_text_of(content, text)
	--: is(content, pieces.PieceTree); is(text, String)
	--: returns(Boolean)
	return pieces.is_equal(content, pieces.from_text(text))
end

function M.new(o)
	--: is(o, Options)
	--: returns(Texts)
	-- The view's state of a closed one whose changes are in a table and not in its text, which can't be changed here.
	local function is_in_table(path)
		--: is(path, String)
		--: returns(Boolean)
		local view = fields_of(fields_of(o.written.before(path)).view)
		if not TABLES[(path:match("%.([^./]*)$") or ""):lower()] or view.as == "text" then return false end
		if view.draft ~= nil then return true end
		for _, one in pairs(fields_of(view.tables)) do if #values.expect_items(fields_of(one).changes) > 0 then return true end end
		return false
	end
	local function changed(folder)
		--: is(folder, String)
		--: returns(Map(String, String), Set(String))
		local out, others, open = {}, {}, o.windows() --: is(out, Map(String, String)); is(others, Set(String))
		for path, one in pairs(open) do
			if not is_below(path, folder) or not one.is_unsaved() then continue end
			local field = one.field()
			if field then out[path] = field:get_text() else others[path] = true end
		end
		for _, path in ipairs(o.written.unsaved()) do
			if open[path] or not is_below(path, folder) then continue end
			local saved = o.written.texts(path).text
			if saved and not is_in_table(path) then out[path] = pieces.get_text(saved.content) else others[path] = true end
		end
		return out, others
	end

	local function read(path, told)
		--: is(path, String); is(told, Function({ Optional(files.File), String, Optional(String) }, {}))
		--: returns()
		folders.get_entry_by_name(o.folder(path:match("^(.*)/[^/]*$") ~= "" and path:match("^(.*)/[^/]*$") or "/"), name_of(path), function(found)
			if found.discriminator ~= "done" then return told(nil, "", results.error_message_from_result(found)) end
			local entry = found.value
			if entry.discriminator ~= "file" then return told(nil, "", "It isn't a file anymore.") end
			entry.file.read(function(got)
				if got.discriminator ~= "done" then return told(nil, "", results.error_message_from_result(got)) end
				if not text_files.is_text(got.value) then return told(nil, "", "It isn't text anymore.") end
				told(entry.file, got.value, nil)
			end)
		end)
	end

	-- Reads what isn't open, one after the other, and then calls told with what each has, all of it at once so that nothing can be opened meanwhile.
	local function take(paths, told)
		--: is(paths, List(String)); is(told, Function({ Optional(Map(String, One)), Optional(String) }, {}))
		--: returns()
		local contents = {} --: is(contents, Map(String, String))
		local function next_(i)
			--: is(i, Number)
			--: returns()
			local path = paths[i]
			if path and o.windows()[path] then return next_(i + 1) end
			if path then
				read(path, function(file, bytes, why)
					if not file then return told(nil, "“" .. name_of(path) .. "”: " .. (why or "")) end
					contents[path] = (text_files.read(bytes))
					next_(i + 1)
				end)
				return
			end
			local out, open, is_missing = {}, o.windows(), false --: is(out, Map(String, One))
			for _, one in ipairs(paths) do
				local window, in_file = open[one], contents[one]
				local field = window and window.field()
				if window then
					if not field then return told(nil, "“" .. name_of(one) .. "” is open, but not as text.") end
					out[one] = { path = one, on = field.edited_text, field = field, in_file = "", was_unsaved = true }
				elseif not in_file then is_missing = true
				elseif is_in_table(one) then return told(nil, "“" .. name_of(one) .. "” has unsaved changes in its table.")
				else
					local saved, was_unsaved = o.written.texts(one).text, o.written.is_unsaved(one)
					local before = saved and (was_unsaved or is_text_of(saved.content, in_file)) and { content = saved.content, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, undo_stack = saved.undo_stack, redo_stack = saved.redo_stack }
						or { content = pieces.from_text(in_file), anchor = 0, caret = 0, affinity = "down", undo_stack = {}, redo_stack = {} }
					--: is(before, edits.SavedTextState)
					out[one] = { path = one, on = edits.new({ multiline = true, now_ms = o.now_ms, saved_state = before }), field = nil, in_file = in_file, was_unsaved = was_unsaved }
				end
			end
			-- Its window was closed while the others were read.
			if is_missing then return next_(1) end
			told(out, nil)
		end
		next_(1)
	end

	-- The state of its view, with which it opens again. in_file: what its text was made from.
	local function close(path, in_file, is_unsaved)
		--: is(path, String); is(in_file, Optional(String)); is(is_unsaved, Boolean)
		--: returns()
		local how = fields_of(o.written.before(path))
		local view = fields_of(how.view)
		if in_file then view.given = text_files.digest(in_file) end
		if is_unsaved and TABLES[(path:match("%.([^./]*)$") or ""):lower()] then view.as = "text" end
		how.at, how.view = how.at or o.at_of(path), object(view)
		o.written.closed(path, object(how), is_unsaved, true)
	end
	local function put_back(one)
		--: is(one, One)
		--: returns()
		local field = one.field
		if field then return field:record_change() end
		local saved = one.on:create_saved_state()
		if not saved then return end
		o.written.adopt(one.path, "text", { content = saved.content, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, undo_stack = saved.undo_stack, redo_stack = saved.redo_stack })
		-- If the file was changed by others since, it has to be asked about when it's opened, so what it was made from stays.
		local view = fields_of(fields_of(o.written.before(one.path)).view)
		local made_from = one.in_file --: is(made_from, Optional(String))
		if one.was_unsaved and view.given ~= nil then made_from = nil end
		close(one.path, made_from, not is_text_of(saved.content, one.in_file))
	end

	local function step(paths, texts, go, told)
		--: is(paths, Map(Number, String)); is(texts, List(edits.Text)); is(go, edit_set.UndoFunction); is(told, Told)
		--: returns()
		local all = {} --: is(all, List(String))
		for _, path in pairs(paths) do all[#all + 1] = path end
		table.sort(all)
		take(all, function(now, why)
			if not now then return told(nil, why) end
			-- They're others by now if a window was opened or closed.
			for i, path in pairs(paths) do
				local one = now[path]
				if one then texts[i] = one.on end
			end
			local done, wrong, bad = go()
			if not done then
				local first = paths[bad[1] or 0]
				return told(nil, first and "“" .. name_of(first) .. "”: " .. (wrong or "") or wrong)
			end
			for _, path in ipairs(all) do
				local one = now[path]
				if one then put_back(one) end
			end
			told(function(told_back) step(paths, texts, done.undo, told_back) end, nil)
		end)
	end

	local function unsaved(folder)
		--: is(folder, String)
		--: returns(Number)
		local count, open = 0, o.windows()
		for path, one in pairs(open) do if is_below(path, folder) and one.is_unsaved() then count = count + 1 end end
		for _, path in ipairs(o.written.unsaved()) do if not open[path] and is_below(path, folder) then count = count + 1 end end
		return count
	end
	local function save_closed(path, told)
		--: is(path, String); is(told, Function({ Optional(String) }, {}))
		--: returns()
		local saved, view = o.written.texts(path).text, fields_of(fields_of(o.written.before(path)).view)
		if not saved or is_in_table(path) then return told("It has to be opened to be saved.") end
		read(path, function(file, bytes, why)
			if not file then return told(why) end
			local in_file, form = text_files.read(bytes)
			if is_text_of(saved.content, in_file) then
				close(path, in_file, false)
				return told(nil)
			end
			if view.given ~= in_file and view.given ~= text_files.digest(in_file) then return told("Another app changed this file.") end
			local replace = file.replace
			if not replace then return told("The file can't be changed.") end
			local now = pieces.get_text(saved.content)
			replace(text_files.write(now, form), function(result)
				if result.discriminator ~= "done" then return told(results.error_message_from_result(result)) end
				-- Whoever opened it meanwhile has noticed that the file was changed.
				if not o.windows()[path] then close(path, now, false) end
				told(nil)
			end)
		end)
	end

	return { changed = changed, unsaved = unsaved, apply = function(set, chosen, told)
		local paths, texts = {}, {} --: is(paths, Map(Number, String)); is(texts, List(edits.Text))
		-- Also those without an edit, as a List has no gaps.
		for i, text in ipairs(set.texts) do texts[i] = edits.new({ text = text.content, multiline = true, now_ms = o.now_ms }) end
		for i, entry in ipairs(set.entries) do
			if chosen[i] then for _, part in ipairs(entry.edit_parts) do
				local text = set.texts[part.text]
				if text then paths[part.text] = text.address end
			end end
		end
		step(paths, texts, function() return edit_set.apply(set, chosen, texts) end, told)
	end, save = function(folder, told)
		local open, all, count, wrong = o.windows(), {}, 0, nil --: is(all, List(String)); is(wrong, Optional(String))
		for path, one in pairs(open) do
			if is_below(path, folder) and one.is_unsaved() then
				one.save()
				count = count + 1
			end
		end
		for _, path in ipairs(o.written.unsaved()) do if not open[path] and is_below(path, folder) then all[#all + 1] = path end end
		table.sort(all)
		local function next_(i)
			--: is(i, Number)
			--: returns()
			local path = all[i]
			if not path then return told(count, wrong) end
			save_closed(path, function(why)
				if why then wrong = wrong or "“" .. name_of(path) .. "”: " .. why else count = count + 1 end
				next_(i + 1)
			end)
		end
		next_(1)
	end }
end

return M
