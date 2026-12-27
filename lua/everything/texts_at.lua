-- The texts of several files as they are now, with what isn't saved yet, whether they're open in a window or not: for changes in many files at once, which only "Save" writes.
--
--   texts_at.new({ folder, windows, written, at_of, now_ms }) -> Texts
--     folder(path): the folder there. windows(): the open things, by path. written: everything.written. at_of(path): its address
--     An open one: field(): what is typed, or nil if it isn't shown as a text now. is_unsaved(). save(): as if the person had asked for it in its window
--   changed(path) -> the texts below this folder that differ from their files, by path, and which files have other changes that aren't saved, such as in the cells of a table
--   apply(set, chosen, told): makes these edits. set: a text.edit_set whose addresses are paths. told(back): it's done, and back(told) takes it back, which gives such a one again; or told(nil, why)
--   unsaved(path) -> how many files below this folder have unsaved changes. Everywhere here, the path of a file stands for that file alone
--   save(path, told): saves them. told(how many, why): why: what couldn't be saved, or nil. One in a window says that itself
-- A file whose window is closed gets the edits as unsaved changes, with what can be undone in it, so that it opens with them.
local edit_set = require("text.edit_set")
local edits = require("text.edit")
local fields = require("ui.field")
local files = require("files.file")
local folders = require("folders.folder")
local json = require("web.json")
local results = require("results")
local pieces = require("text.pieces")
local text_files = require("everything.text_files")
local values = require("web.values")
local written = require("everything.written")

local M = {}

--: local Json = json.Json
--: Open = { field = Function({}, { Optional(fields.Field) }), is_unsaved = Function({}, { Boolean }), save = Function({}, {}) }
--: Options = { folder = Function({ String }, { folders.Folder }), windows = Function({}, { Map(String, Open) }), written = written.Written_, at_of = Function({ String }, { String }), now_ms = Function({}, { Number }) }
-- Gives how to take it back, or why it couldn't be done.
--: Told = Function({ Optional(Back), Optional(String) }, {})
--: Back = Function({ Told }, {})
--: Texts = { changed = Function({ String }, { Map(String, String), Set(String) }), apply = Function({ edit_set.EditSet, edit_set.Chosen, Told }, {}), unsaved = Function({ String }, { Number }), save = Function({ String, Function({ Number, Optional(String) }, {}) }, {}) }
-- One text while it's changed. field: it's open. in_file: what the file has.
--: One = { path = String, on = edits.Text, field = Optional(fields.Field), in_file = String, was_unsaved = Boolean }

-- What everything.ways.table shows as a table, unless its text was changed.
local TABLES = { csv = true, tsv = true, tab = true } --: is(TABLES, Set(String))

local function name_of(path) return path:match("[^/]*$") or path end
--: is_function(name_of, { String }, { String })
local function is_below(path, folder)
	--: is(path, String); is(folder, String)
	local from = folder == "/" and "/" or folder .. "/"
	return path == folder or path:sub(1, #from) == from
end
--: is_function(is_below, { String, String }, { Boolean })
local function object(given)
	--: is(given, Map(String, Json))
	return { is = "object", fields = given }
end
--: is_function(object, { Map(String, Json) }, { Json })
local function fields_of(given)
	--: is(given, Optional(Json))
	local out = {} --: is(out, Map(String, Json))
	if type(given) == "table" and given.is == "object" then
		for key, one in pairs(given.fields) do out[key] = one end
	else return out end
	return out
end
--: is_function(fields_of, { Optional(Json) }, { Map(String, Json) })

local function is_text_of(content, text)
	--: is(content, pieces.Pieces); is(text, String)
	return pieces.is_equal(content, pieces.of(text))
end
--: is_function(is_text_of, { pieces.Pieces, String }, { Boolean })

function M.new(o)
	--: is(o, Options)
	-- The view's state of a closed one whose changes are in a table and not in its text, which can't be changed here.
	local function is_in_table(path)
		--: is(path, String)
		local view = fields_of(fields_of(o.written.before(path)).view)
		if not TABLES[(path:match("%.([^./]*)$") or ""):lower()] or view.as == "text" then return false end
		if view.draft ~= nil then return true end
		for _, one in pairs(fields_of(view.tables)) do if #values.items(fields_of(one).changes) > 0 then return true end end
		return false
	end
	--: is_function(is_in_table, { String }, { Boolean })
	local function changed(folder)
		--: is(folder, String)
		local out, others, open = {}, {}, o.windows() --: is(out, Map(String, String)); is(others, Set(String))
		for path, one in pairs(open) do
			if not is_below(path, folder) or not one.is_unsaved() then continue end
			local field = one.field()
			if field then out[path] = field:text() else others[path] = true end
		end
		for _, path in ipairs(o.written.unsaved()) do
			if open[path] or not is_below(path, folder) then continue end
			local saved = o.written.texts(path).text
			if saved and not is_in_table(path) then out[path] = pieces.whole(saved.content) else others[path] = true end
		end
		return out, others
	end
	--: is_function(changed, { String }, { Map(String, String), Set(String) })

	local function read(path, told)
		--: is(path, String); is(told, Function({ Optional(files.File), String, Optional(String) }, {}))
		folders.find(o.folder(path:match("^(.*)/[^/]*$") ~= "" and path:match("^(.*)/[^/]*$") or "/"), name_of(path), function(found)
			if found.is ~= "done" then return told(nil, "", results.why(found)) end
			local entry = found.value
			if entry.is ~= "file" then return told(nil, "", "It isn't a file anymore.") end
			entry.file.read(function(got)
				if got.is ~= "done" then return told(nil, "", results.why(got)) end
				if not text_files.is_text(got.value) then return told(nil, "", "It isn't text anymore.") end
				told(entry.file, got.value, nil)
			end)
		end)
	end
	--: is_function(read, { String, Function({ Optional(files.File), String, Optional(String) }, {}) }, {})

	-- Reads what isn't open, one after the other, and then calls told with what each has, all of it at once so that nothing can be opened meanwhile.
	local function take(paths, told)
		--: is(paths, List(String)); is(told, Function({ Optional(Map(String, One)), Optional(String) }, {}))
		local contents = {} --: is(contents, Map(String, String))
		local function next_(i)
			--: is(i, Number)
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
					out[one] = { path = one, on = field.on, field = field, in_file = "", was_unsaved = true }
				elseif not in_file then is_missing = true
				elseif is_in_table(one) then return told(nil, "“" .. name_of(one) .. "” has unsaved changes in its table.")
				else
					local saved, was_unsaved = o.written.texts(one).text, o.written.is_unsaved(one)
					local before = saved and (was_unsaved or is_text_of(saved.content, in_file)) and { content = saved.content, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, done = saved.done, undone = saved.undone }
						or { content = pieces.of(in_file), anchor = 0, caret = 0, affinity = "down", done = {}, undone = {} }
					--: is(before, edits.Saved)
					out[one] = { path = one, on = edits.new({ multiline = true, now_ms = o.now_ms, saved = before }), field = nil, in_file = in_file, was_unsaved = was_unsaved }
				end
			end
			-- Its window was closed while the others were read.
			if is_missing then return next_(1) end
			told(out, nil)
		end
		--: is_function(next_, { Number }, {})
		next_(1)
	end
	--: is_function(take, { List(String), Function({ Optional(Map(String, One)), Optional(String) }, {}) }, {})

	-- The state of its view, with which it opens again. in_file: what its text was made from.
	local function close(path, in_file, is_unsaved)
		--: is(path, String); is(in_file, Optional(String)); is(is_unsaved, Boolean)
		local how = fields_of(o.written.before(path))
		local view = fields_of(how.view)
		if in_file then view.given = text_files.digest(in_file) end
		if is_unsaved and TABLES[(path:match("%.([^./]*)$") or ""):lower()] then view.as = "text" end
		how.at, how.view = how.at or o.at_of(path), object(view)
		o.written.closed(path, object(how), is_unsaved, true)
	end
	--: is_function(close, { String, Optional(String), Boolean }, {})
	local function put_back(one)
		--: is(one, One)
		local field = one.field
		if field then return field:touched() end
		local saved = one.on:out()
		if not saved then return end
		o.written.adopt(one.path, "text", { content = saved.content, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, done = saved.done, undone = saved.undone })
		-- If the file was changed by others since, it has to be asked about when it's opened, so what it was made from stays.
		local view = fields_of(fields_of(o.written.before(one.path)).view)
		local made_from = one.in_file --: is(made_from, Optional(String))
		if one.was_unsaved and view.given ~= nil then made_from = nil end
		close(one.path, made_from, not is_text_of(saved.content, one.in_file))
	end
	--: is_function(put_back, { One }, {})

	local function step(paths, texts, go, told)
		--: is(paths, Map(Number, String)); is(texts, List(edits.Text)); is(go, edit_set.Step); is(told, Told)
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
			told(function(told_back) step(paths, texts, done.back, told_back) end, nil)
		end)
	end
	--: is_function(step, { Map(Number, String), List(edits.Text), edit_set.Step, Told }, {})

	local function unsaved(folder)
		--: is(folder, String)
		local count, open = 0, o.windows()
		for path, one in pairs(open) do if is_below(path, folder) and one.is_unsaved() then count = count + 1 end end
		for _, path in ipairs(o.written.unsaved()) do if not open[path] and is_below(path, folder) then count = count + 1 end end
		return count
	end
	--: is_function(unsaved, { String }, { Number })
	local function save_closed(path, told)
		--: is(path, String); is(told, Function({ Optional(String) }, {}))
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
			local now = pieces.whole(saved.content)
			replace(text_files.write(now, form), function(result)
				if result.is ~= "done" then return told(results.why(result)) end
				-- Whoever opened it meanwhile has noticed that the file was changed.
				if not o.windows()[path] then close(path, now, false) end
				told(nil)
			end)
		end)
	end
	--: is_function(save_closed, { String, Function({ Optional(String) }, {}) }, {})

	return { changed = changed, unsaved = unsaved, apply = function(set, chosen, told)
		local paths, texts = {}, {} --: is(paths, Map(Number, String)); is(texts, List(edits.Text))
		-- Also those without an edit, as a List has no gaps.
		for i, text in ipairs(set.texts) do texts[i] = edits.new({ text = text.content, multiline = true, now_ms = o.now_ms }) end
		for i, entry in ipairs(set.entries) do
			if chosen[i] then for _, part in ipairs(entry.parts) do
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
			local path = all[i]
			if not path then return told(count, wrong) end
			save_closed(path, function(why)
				if why then wrong = wrong or "“" .. name_of(path) .. "”: " .. why else count = count + 1 end
				next_(i + 1)
			end)
		end
		--: is_function(next_, { Number }, {})
		next_(1)
	end }
end
--: is_function(M.new, { Options }, { Texts })

return M
