-- Tables in files with commas or the like between the values (RFC 4180).
--
--   csv.open(tools, look, options, told): tells a table.Table. look(told): tells the file, a file.File, as it is now (folder.find). options: { name, separator, has_names }
--     separator: "," or whatever one sign is there instead. has_names: whether the first row has the names of the columns; nobody can tell that from the file
--   csv.tables(tools, folder, options) -> a table.Tables: each file of a folder whose name ends in ".csv" is one
--   csv.guess(content) -> options, of which has_names is only a guess
--
-- All values are texts, and nothing else can be written: what "007" or "1/2" means the file doesn't say. A change writes only the fields that are others then: all else stays byte by byte, and so does how it's quoted. The file
-- is in memory as a whole, and is replaced as a whole. Rows that were told are followed when others before them change through the same Table.
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")
local tables = require("tables.table")

local M = {}

--: Options = { name = String, separator = String, has_names = Boolean }
-- Where a row and its fields are in the content: the first byte, and that after the last.
--: Field = { from = Number, to = Number, is_quoted = Boolean }
--: Line = { is_gone = Optional(Boolean), from = Number, to = Number, next_at = Number, fields = List(Field) }
-- What was read together, and is kept up to date by its own changes.
--: Sheet = { file = files.File, content = String, lines = List(Line) }

local ROWS_AT_ONCE, BYTES_AT_ONCE = 1000, 2 ^ 20
local KINDS = { "text" } --: is(KINDS, List(tables.Kind))

-- Reads on from where it stopped, and stops again after so many bytes. at: past the end if that was all
--: Reading = { at = Number, lines = List(Line) }
local function read_on(content, separator, reading, most_bytes)
	--: is(content, String); is(separator, String); is(reading, Reading); is(most_bytes, Number)
	local lines, at = reading.lines, reading.at
	local last = at + most_bytes
	-- The mark of the byte order that Excel begins with isn't a part of the first field.
	if at == 1 and content:sub(1, 3) == "\239\187\191" then at = 4 end
	local stop = "[\r\n%" .. separator .. "]"
	while at <= #content and at < last do
		local line = { from = at, to = at, next_at = at, fields = {} }
		--: is(line, Line)
		while true do
			local from, is_quoted = at, content:sub(at, at) == '"'
			if is_quoted then
				at = at + 1
				while true do
					local ends = content:find('"', at, true)
					if not ends then return ("the quotation mark at byte %d is never closed"):format(from - 1) end
					at = ends + 1
					if content:sub(at, at) ~= '"' then break end
					at = at + 1
				end
				if at <= #content and not content:find("^[\r\n]", at) and content:sub(at, at) ~= separator then return ("there is more after the quotation mark at byte %d"):format(at - 2) end
			else at = content:find(stop, at) or #content + 1 end
			line.fields[#line.fields + 1] = { from = from, to = at, is_quoted = is_quoted }
			if content:sub(at, at) ~= separator then break end
			at = at + 1
		end
		line.to = at
		if content:sub(at, at + 1) == "\r\n" then at = at + 2 elseif at <= #content then at = at + 1 end
		line.next_at = at
		-- An empty line has no values.
		if line.to > line.from then lines[#lines + 1] = line end
	end
	reading.at = at
	return nil
end
--: is_function(read_on, { String, String, Reading, Number }, { Optional(String) })
local function read(content, separator)
	--: is(content, String); is(separator, String)
	local reading = { at = 1, lines = {} } --: is(reading, Reading)
	local why = read_on(content, separator, reading, math.huge)
	if why then return nil, why end
	return reading.lines, nil
end
--: is_function(read, { String, String }, { Optional(List(Line)), Optional(String) })

local function value_of(content, field)
	--: is(content, String); is(field, Field)
	if field.is_quoted then return (content:sub(field.from + 1, field.to - 2):gsub('""', '"')) end
	return content:sub(field.from, field.to - 1)
end
--: is_function(value_of, { String, Field }, { String })

local function written(value, separator, is_quoted)
	--: is(value, tables.Value); is(separator, String); is(is_quoted, Boolean)
	local text = type(value) == "string" and value or ""
	if is_quoted or text:find('[\r\n"]') or text:find(separator, 1, true) or text:find("^%s") or text:find("%s$") then return '"' .. text:gsub('"', '""') .. '"' end
	return text
end
--: is_function(written, { tables.Value, String, Boolean }, { String })

local function line_of(values, separator)
	--: is(values, List(tables.Value)); is(separator, String)
	local out = {}
	--: is(out, List(String))
	for i, value in ipairs(values) do out[i] = written(value, separator, false) end
	-- One empty value alone would be an empty line, which is nothing.
	return #out == 1 and out[1] == "" and '""' or table.concat(out, separator)
end
--: is_function(line_of, { List(tables.Value), String }, { String })

local function make(tools, look, options, columns)
	--: is(tools, results.Tools); is(look, Function({ results.Told(files.File) }, { results.Running })); is(options, Options); is(columns, List(tables.Column))
	local separator, waiting, is_busy = options.separator, {}, false
	--: is(waiting, List(Function({}, {})))
	local function go_on()
		local following = table.remove(waiting, 1)
		is_busy = following ~= nil
		if following then following() end
	end
	--: is_function(go_on, {}, {})
	-- One after the other, as each has to know where things are after the one before.
	local function queued(told, start)
		--: is(told, results.Told(T)); is(start, Function({ results.Steps, results.Told(T) }, {}))
		local steps, is_over = results.steps(), false
		waiting[#waiting + 1] = function()
			if steps.is_stopped() and not is_over then
				is_over = true
				told({ is = "stopped" })
				return go_on()
			end
			start(steps, function(result)
				told(result)
				go_on()
			end)
		end
		if not is_busy then
			is_busy = true
			tools.wake(go_on, tools.now_ms())
		end
		return steps.running
	end
	--: is_function(queued, { results.Told(T), Function({ results.Steps, results.Told(T) }, {}) }, { results.Running })

	local function open(steps, fail, next_)
		--: is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Sheet }, {}))
		steps.now(look(function(found)
			if found.is ~= "done" then return fail(found) end
			local file = found.value
			steps.now(file.read(function(content)
				if content.is ~= "done" then return fail(content) end
				local reading = { at = 1, lines = {} } --: is(reading, Reading)
				-- A large file in pieces, so that nothing else has to wait for all of it.
				local function go()
					if steps.is_stopped() then return fail({ is = "stopped" }) end
					local why = read_on(content.value, separator, reading, BYTES_AT_ONCE)
					if why then return fail(results.failed(why)) end
					if reading.at <= #content.value then return tools.wake(go, tools.now_ms()) end
					next_({ file = file, content = content.value, lines = reading.lines })
				end
				--: is_function(go, {}, {})
				go()
			end))
		end))
	end
	--: is_function(open, { results.Steps, Function({ results.Trouble }, {}), Function({ Sheet }, {}) }, {})

	-- Replaces the bytes from `from` to before `to` in the file, and moves all that is after them.
	local function put(sheet, from, to, text, steps, fail, next_)
		--: is(sheet, Sheet); is(from, Number); is(to, Number); is(text, String); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({}, {}))
		local content = sheet.content:sub(1, from - 1) .. text .. sheet.content:sub(to)
		local replace = sheet.file.replace
		if not replace then return fail(results.failed("this file can't be replaced")) end
		steps.now(replace(content, function(replaced)
			if replaced.is ~= "done" then return fail(replaced) end
			local by = #text - (to - from)
			sheet.file, sheet.content = replaced.value, content
			for _, line in ipairs(sheet.lines) do
				if line.from >= to then
					line.from, line.to, line.next_at = line.from + by, line.to + by, line.next_at + by
					for _, field in ipairs(line.fields) do field.from, field.to = field.from + by, field.to + by end
				end
			end
			next_()
		end))
	end
	--: is_function(put, { Sheet, Number, Number, String, results.Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {})

	local function problem_of(values)
		--: is(values, List(tables.Value))
		if #values == 0 then return "a row without any values can't be written" end
		return tables.problem_of(options.name, KINDS, values)
	end
	--: is_function(problem_of, { List(tables.Value) }, { Optional(String) })

	local function row_of(sheet, line)
		--: is(sheet, Sheet); is(line, Line)
		local values, is_old = {}, false
		--: is(values, List(tables.Value))
		for i, field in ipairs(line.fields) do values[i] = value_of(sheet.content, field) end
		local OLD = "this row was changed or removed since"
		-- Also through another Row that was told of the same line.
		local function has_changed()
			if is_old or line.is_gone or #line.fields ~= #values then return true end
			for i, field in ipairs(line.fields) do if value_of(sheet.content, field) ~= values[i] then return true end end
			return false
		end
		--: is_function(has_changed, {}, { Boolean })
		return { values = values, change = function(new, told)
			--: is(new, List(tables.Value)); is(told, results.Told(tables.Row))
			return queued(told, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(tables.Row))
				local problem = has_changed() and OLD or problem_of(new)
				if problem then return done(results.failed(problem)) end
				-- As many as before: each stays as it's written if its value does.
				local out = {}
				--: is(out, List(String))
				for i, value in ipairs(new) do
					local field = line.fields[i]
					if field and values[i] == value then out[i] = sheet.content:sub(field.from, field.to - 1) else out[i] = written(value, separator, field ~= nil and field.is_quoted) end
				end
				local text = table.concat(out, separator)
				if text == "" then text = '""' end
				put(sheet, line.from, line.to, text, steps, done, function()
					is_old = true
					local again = read(text, separator) or {}
					local first, from = again[1], line.from
					local by = #text - (line.to - line.from)
					line.to, line.next_at, line.fields = line.to + by, line.next_at + by, {}
					for i, field in ipairs(first and first.fields or {}) do line.fields[i] = { from = field.from + from - 1, to = field.to + from - 1, is_quoted = field.is_quoted } end
					done(results.done(row_of(sheet, line)))
				end)
			end)
		end, remove = function(told)
			--: is(told, results.Told(results.Nothing))
			return queued(told, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(results.Nothing))
				if has_changed() then return done(results.failed(OLD)) end
				put(sheet, line.from, line.next_at, "", steps, done, function()
					is_old = true
					line.is_gone = true
					for i, other in ipairs(sheet.lines) do
						if other == line then
							table.remove(sheet.lines, i)
							break
						end
					end
					done(results.nothing)
				end)
			end)
		end }
	end
	--: is_function(row_of, { Sheet, Line }, { tables.Row })

	local latest = nil
	--: is(latest, Optional(Sheet))
	local result = { name = options.name, columns = columns, kinds = KINDS, list_rows = function(told)
		--: is(told, results.Told(results.Part(tables.Row)))
		return queued(told, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(results.Part(tables.Row)))
			open(steps, done, function(read_now)
				-- The same content is the same sheet, so that rows from both times are followed.
				local known = latest
				local sheet = known and known.content == read_now.content and known or read_now
				sheet.file, latest = read_now.file, sheet
				-- The lines as they are now, as some may be removed until the next part is asked for.
				local lines = {}
				--: is(lines, List(Line))
				for i = options.has_names and 2 or 1, #sheet.lines do lines[#lines + 1] = sheet.lines[i] end
				local function part_from(first)
					--: is(first, Number)
					local rows = {}
					--: is(rows, List(tables.Row))
					for i = first, math.min(#lines, first + ROWS_AT_ONCE - 1) do
						local line = lines[i]
						if line then rows[#rows + 1] = row_of(sheet, line) end
					end
					local following = first + ROWS_AT_ONCE
					return results.part(rows, following <= #lines and function(again) return results.later(tools, again, part_from(following)) end or nil)
				end
				--: is_function(part_from, { Number }, { results.Done(results.Part(tables.Row)) })
				done(part_from(1))
			end)
		end)
	end, find_rows = nil, add_rows = function(rows, told)
		--: is(rows, List(List(tables.Value))); is(told, results.Told(results.Nothing))
		return queued(told, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(results.Nothing))
			local out = {}
			--: is(out, List(String))
			for i, values in ipairs(rows) do
				local problem = problem_of(values)
				if problem then return done(results.failed(problem)) end
				out[i] = line_of(values, separator)
			end
			open(steps, done, function(read_now)
				local known = latest
				local sheet = known and known.content == read_now.content and known or read_now
				sheet.file, latest = read_now.file, sheet
				local ending = sheet.content:match("\r?\n") or "\r\n"
				local start = sheet.content ~= "" and not sheet.content:find("[\r\n]$") and ending or ""
				if #out == 0 then return done(results.nothing) end
				local text, at = start .. table.concat(out, ending) .. ending, #sheet.content + 1
				put(sheet, at, at, text, steps, done, function()
					for _, line in ipairs(read(sheet.content, separator) or {}) do if line.from >= at then sheet.lines[#sheet.lines + 1] = line end end
					done(results.nothing)
				end)
			end)
		end)
	end }
	--: is(result, tables.Table)
	return result
end
--: is_function(make, { results.Tools, Function({ results.Told(files.File) }, { results.Running }), Options, List(tables.Column) }, { tables.Table })

function M.open(tools, look, options, told)
	--: is(tools, results.Tools); is(look, Function({ results.Told(files.File) }, { results.Running })); is(options, Options); is(told, results.Told(tables.Table))
	if #options.separator ~= 1 or options.separator:find('[\r\n"]') then return results.later(tools, told, results.failed("this can't be between values")) end
	local steps = results.steps()
	steps.now(look(function(found)
		if found.is ~= "done" then return told(found) end
		steps.now(found.value.read(function(content)
			if content.is ~= "done" then return told(content) end
			local lines, why = read(content.value, options.separator)
			if not lines then return told(results.failed(why or "")) end
			local columns, count = {}, 0
			--: is(columns, List(tables.Column))
			for _, line in ipairs(lines) do count = math.max(count, #line.fields) end
			local first = options.has_names and lines[1]
			for i = 1, count do
				local field = first and first.fields[i]
				columns[i] = { name = field and value_of(content.value, field) or "" }
			end
			told(results.done(make(tools, look, options, columns)))
		end))
	end))
	return steps.running
end
--: is_function(M.open, { results.Tools, Function({ results.Told(files.File) }, { results.Running }), Options, results.Told(tables.Table) }, { results.Running })

function M.guess(content)
	--: is(content, String)
	local best, most = ",", 0
	for _, separator in ipairs({ ",", ";", "\t", "|" }) do
		local lines = read(content:sub(1, 65536):gsub("[^\r\n]*$", ""), separator) or read(content, separator)
		local first = lines and lines[1]
		local count = first and #first.fields or 0
		-- As many in the first rows, or it's only a sign in a text.
		for i = 2, math.min(10, lines and #lines or 0) do
			local line = lines and lines[i]
			if line and #line.fields ~= count then count = 0 end
		end
		if count > most then best, most = separator, count end
	end
	local lines = read(content, best)
	local first, has_names = lines and lines[1], false
	if first and lines and #lines > 1 then
		has_names = true
		for _, field in ipairs(first.fields) do
			local value = value_of(content, field)
			if value == "" or tonumber(value) then has_names = false end
		end
	end
	return { name = "", separator = best, has_names = has_names }
end
--: is_function(M.guess, { String }, { Options })

function M.tables(tools, folder, options)
	--: is(tools, results.Tools); is(folder, folders.Folder); is(options, Options)
	local function open(name, told)
		--: is(name, String); is(told, results.Told(tables.Table))
		return M.open(tools, function(heard)
			--: is(heard, results.Told(files.File))
			return folders.find(folder, name, function(found)
				if found.is ~= "done" then return heard(found) end
				local entry = found.value
				if entry.is == "file" then return heard(results.done(entry.file)) else return heard(results.failed(name .. " isn't a file")) end
			end)
		end, { name = name:gsub("%.[cC][sS][vV]$", ""), separator = options.separator, has_names = options.has_names }, told)
	end
	--: is_function(open, { String, results.Told(tables.Table) }, { results.Running })
	return { list = function(told)
		--: is(told, results.Told(List(tables.Table)))
		local steps = results.steps()
		steps.now(results.list_all(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local names, all = {}, {}
			--: is(names, List(String)); is(all, List(tables.Table))
			for _, entry in ipairs(listed.value) do if entry.is == "file" then if entry.name:lower():find("%.csv$") then names[#names + 1] = entry.name end else continue end end
			table.sort(names)
			local function go(i)
				--: is(i, Number)
				local name = names[i]
				if not name then return told(results.done(all)) end
				steps.now(open(name, function(opened)
					if opened.is ~= "done" then return told(opened) end
					all[i] = opened.value
					go(i + 1)
				end))
			end
			--: is_function(go, { Number }, {})
			go(1)
		end))
		return steps.running
	end, add_table = options.has_names and function(new, told)
		--: is(new, tables.NewTable); is(told, results.Told(tables.Table))
		if #new.column_names == 0 then return results.later(tools, told, results.failed("a table needs a column")) end
		local values = {}
		--: is(values, List(tables.Value))
		for i, name in ipairs(new.column_names) do values[i] = name end
		local add, file = folder.add_file, { name = new.name .. ".csv", content = line_of(values, options.separator) .. "\r\n" } --: is(file, folders.NewFile)
		if not add then return results.later(tools, told, results.failed("no file can be added to this folder")) end
		local steps = results.steps()
		steps.now(add(file, function(added)
			if added.is ~= "done" then return told(added) end
			steps.now(open(new.name .. ".csv", told))
		end))
		return steps.running
	end or nil }
end
--: is_function(M.tables, { results.Tools, folders.Folder, Options }, { tables.Tables })

return M
