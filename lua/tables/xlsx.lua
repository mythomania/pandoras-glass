-- The tables of a spreadsheet of Excel (xlsx; ECMA-376, part 1), changed in place: only the cells that are others then.
--
--   xlsx.tables({ tools, look, has_names }) -> a table.Tables: one for each sheet. tools: those of files.formats.zip. look(told): tells the file, a file.File, as it is now
--     has_names: whether the first row of each has the names of the columns; else they are called "A", "B" and so on
--
-- Rows without any cell aren't told, and a row can't be removed: whatever speaks of the rows below it, such as formulas, would have to change with it. Nothing here calculates: once a cell changes, no formula of the file has a
-- result any more until a program has calculated all of them again, which Excel and LibreOffice do when they open it. A formula that others share, or that fills several cells, can't be changed.
-- A moment can only be written where a cell is one already or, in a new row, where the file has a look for moments.
local archives = require("documents.archive")
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")
local source = require("documents.source")
local tables = require("tables.table")
local tags = require("documents.tags")
local zip = require("files.formats.zip")

local M = {}

--: local Value = tables.Value
--: local Element = tags.Element
--: Options = { tools = zip.Tools, look = Function({ results.Told(files.File) }, { results.Running }), has_names = Boolean }
--: Named = { name = String, path = String }
-- looks: by the number that a cell has: whether it's one for moments. starts_1904: which day is 0
--: Book = { file = files.File, archive = archives.Archive, sheets = List(Named), shared = List(String), looks = Map(Number, Boolean), starts_1904 = Boolean, parts = Map(String, String) }
-- Where a row is in the text of a sheet, and its number.
--: Line = { from = Number, to = Number, number = Number }
--: Cell = { column = Number, element = Element, value = Value, is_shared = Boolean }

local KINDS = { "text", "number", "boolean", "nothing", "moment", "formula" } --: is(KINDS, List(tables.Kind))
local ROWS_AT_ONCE = 500
local DAY = 86400
-- 18.8.30: those that every program knows without the file saying so.
local function is_moment(id, code)
	--: is(id, Number); is(code, Optional(String))
	if code then return code:gsub('"[^"]*"', ""):gsub("\\.", ""):gsub("%[[^%]]*%]", ""):lower():find("[ymdhs]") ~= nil and code:lower() ~= "general" end
	return id >= 14 and id <= 22 or id >= 27 and id <= 36 or id >= 45 and id <= 47 or id >= 50 and id <= 58
end
--: is_function(is_moment, { Number, Optional(String) }, { Boolean })

local function letters_of(column)
	--: is(column, Number)
	local text = ""
	while column > 0 do
		text = string.char(65 + (column - 1) % 26) .. text
		column = math.floor((column - 1) / 26)
	end
	return text
end
--: is_function(letters_of, { Number }, { String })
local function column_of(reference)
	--: is(reference, String)
	local column = 0
	for letter in reference:gmatch("%u") do if type(letter) == "string" then column = column * 26 + (letter:byte() or 64) - 64 end end
	return column
end
--: is_function(column_of, { String }, { Number })

-- Days since 1970-01-01, and the way back (H. Hinnant, chrono-Compatible Low-Level Date Algorithms).
local function days_of(year, month, day)
	--: is(year, Number); is(month, Number); is(day, Number)
	if month <= 2 then year = year - 1 end
	local era = math.floor(year / 400)
	local of_era = year - era * 400
	local of_year = math.floor((153 * (month + (month > 2 and -3 or 9)) + 2) / 5) + day - 1
	return era * 146097 + of_era * 365 + math.floor(of_era / 4) - math.floor(of_era / 100) + of_year - 719468
end
--: is_function(days_of, { Number, Number, Number }, { Number })
local function date_of(days)
	--: is(days, Number)
	days = days + 719468
	local era = math.floor(days / 146097)
	local of_era = days - era * 146097
	local year = math.floor((of_era - math.floor(of_era / 1460) + math.floor(of_era / 36524) - math.floor(of_era / 146096)) / 365)
	local of_year = of_era - (365 * year + math.floor(year / 4) - math.floor(year / 100))
	local shifted = math.floor((5 * of_year + 2) / 153)
	local month = shifted < 10 and shifted + 3 or shifted - 9
	return ("%04d-%02d-%02d"):format(year + era * 400 + (month <= 2 and 1 or 0), month, of_year - math.floor((153 * shifted + 2) / 5) + 1)
end
--: is_function(date_of, { Number }, { String })
-- 18.17.4.1: Excel counts a 29th of February 1900, which there never was.
local function moment_of(serial, starts_1904)
	--: is(serial, Number); is(starts_1904, Boolean)
	local seconds = math.floor(serial * DAY + 0.5)
	local days, rest = math.floor(seconds / DAY), seconds % DAY
	local first = starts_1904 and days_of(1904, 1, 1) or days_of(1899, 12, 30) + (days < 60 and 1 or 0)
	return { is = "moment", text = ("%sT%02d:%02d:%02d"):format(date_of(first + days), math.floor(rest / 3600), math.floor(rest / 60) % 60, rest % 60) }
end
--: is_function(moment_of, { Number, Boolean }, { Value })
local function serial_of(text, starts_1904)
	--: is(text, String); is(starts_1904, Boolean)
	local year, month, day, hour, minute, second = text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)T(%d%d):(%d%d):(%d%d)$")
	if not year then return nil end
	local days = days_of(tonumber(year) or 0, tonumber(month) or 0, tonumber(day) or 0) - (starts_1904 and days_of(1904, 1, 1) or days_of(1899, 12, 30))
	if not starts_1904 and days <= 60 then days = days - 1 end
	if days < 0 then return nil end
	return days + ((tonumber(hour) or 0) * 3600 + (tonumber(minute) or 0) * 60 + (tonumber(second) or 0)) / DAY
end
--: is_function(serial_of, { String, Boolean }, { Optional(Number) })

local function top_of(text)
	--: is(text, String)
	local tree = tags.read(text, false, false)
	return tree and tags.children(tree, nil)[1]
end
--: is_function(top_of, { String }, { Optional(Element) })
-- The letters of a text with several looks, without how it's spoken.
local function said(text, element)
	--: is(text, String); is(element, Element)
	local out = {}
	--: is(out, List(String))
	for _, one in ipairs(tags.children(element, nil)) do
		if one.name == "t" then out[#out + 1] = tags.plain(text, one, false) elseif one.name == "r" then out[#out + 1] = said(text, one) end
	end
	return table.concat(out)
end
--: is_function(said, { String, Element }, { String })

local function path_from(folder, target)
	--: is(folder, String); is(target, String)
	if target:sub(1, 1) == "/" then return target:sub(2) end
	return folder .. target
end

local function open(options, steps, fail, next_)
	--: is(options, Options); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Book }, {}))
	steps.now(options.look(function(found)
		if found.is ~= "done" then return fail(found) end
		local file = found.value
		steps.now(file.read(function(content)
			if content.is ~= "done" then return fail(content) end
			steps.now(archives.open(options.tools, content.value, function(opened)
				if opened.is ~= "done" then return fail(opened) end
				local archive = opened.value
				local book = { file = file, archive = archive, sheets = {}, shared = {}, looks = {}, starts_1904 = false, parts = {} }
				--: is(book, Book)
				local function read(path, go_on)
					--: is(path, String); is(go_on, Function({ Optional(Element), String }, {}))
					if not archive.files[path] then return go_on(nil, "") end
					steps.now(archive.read(path, function(text)
						if text.is ~= "done" then return fail(text) end
						book.parts[path] = text.value
						go_on(top_of(text.value), text.value)
					end))
				end
				--: is_function(read, { String, Function({ Optional(Element), String }, {}) }, {})
				read("_rels/.rels", function(links)
					local main = nil
					--: is(main, Optional(String))
					for _, one in ipairs(links and tags.children(links, nil) or {}) do if (tags.attribute(one, "Type") or ""):find("/officeDocument$") then main = path_from("", tags.attribute(one, "Target") or "") end end
					local path = main
					if not path then return fail(results.failed("this isn't a spreadsheet of Excel")) end
					local folder = path:match("^(.*/)") or ""
					read(folder .. "_rels/" .. (path:match("[^/]*$") or "") .. ".rels", function(own_links)
						local targets, styles, strings = {}, "", ""
						--: is(targets, Map(String, String))
						for _, one in ipairs(own_links and tags.children(own_links, nil) or {}) do
							local target, kind = path_from(folder, tags.attribute(one, "Target") or ""), tags.attribute(one, "Type") or ""
							targets[tags.attribute(one, "Id") or ""] = target
							if kind:find("/styles$") then styles = target elseif kind:find("/sharedStrings$") then strings = target end
						end
						read(path, function(workbook)
							local sheets = workbook and tags.child(workbook, "sheets")
							if not workbook or not sheets then return fail(results.failed("this isn't a spreadsheet of Excel")) end
							book.parts.main = path
							local about = tags.child(workbook, "workbookPr")
							local since = about and tags.attribute(about, "date1904")
							book.starts_1904 = since == "1" or since == "true"
							for _, one in ipairs(tags.children(sheets, "sheet")) do
								local target = targets[tags.attribute(one, "id") or ""]
								-- One with only a chart has no rows.
								if target and not target:find("chartsheets/", 1, true) then book.sheets[#book.sheets + 1] = { name = tags.attribute(one, "name") or "", path = target } end
							end
							read(strings, function(shared, text)
								for i, one in ipairs(shared and tags.children(shared, "si") or {}) do book.shared[i] = said(text, one) end
								read(styles, function(looks)
									local codes, all = {}, looks and tags.child(looks, "numFmts")
									--: is(codes, Map(String, String))
									for _, one in ipairs(all and tags.children(all, "numFmt") or {}) do codes[tags.attribute(one, "numFmtId") or ""] = tags.attribute(one, "formatCode") end
									local cells = looks and tags.child(looks, "cellXfs")
									for i, one in ipairs(cells and tags.children(cells, "xf") or {}) do
										local id = tags.attribute(one, "numFmtId") or "0"
										book.looks[i - 1] = is_moment(tonumber(id) or 0, codes[id])
									end
									next_(book)
								end)
							end)
						end)
					end)
				end)
			end))
		end))
	end))
end
--: is_function(open, { Options, results.Steps, Function({ results.Trouble }, {}), Function({ Book }, {}) }, {})

-- Only where the rows are: they are read when they are asked for, as a tree of all of them would be many times as large as the file.
local function lines_of(text)
	--: is(text, String)
	local lines, at, last = {}, 1, 0
	--: is(lines, List(Line))
	while true do
		local from, tag_end, name, inner = text:find("<([%w_]*:?row)([%s/>][^>]*)", at)
		if not from or not tag_end or type(name) ~= "string" or type(inner) ~= "string" then break end
		local to = tag_end + 1
		if inner:sub(-1) ~= "/" and inner ~= "/" then
			local _, ends = text:find("</" .. name .. "%s*>", tag_end)
			to = ends or #text
		end
		last = tonumber(inner:match('%sr%s*=%s*["\'](%d+)') or "") or last + 1
		lines[#lines + 1] = { from = from, to = to, number = last }
		at = to + 1
	end
	return lines
end
--: is_function(lines_of, { String }, { List(Line) })

local function cells_of(book, text, line)
	--: is(book, Book); is(text, String); is(line, Line)
	local cells, own, last = {}, text:sub(line.from, line.to), 0
	--: is(cells, List(Cell))
	local row = top_of(own)
	for _, one in ipairs(row and tags.children(row, "c") or {}) do
		local reference = tags.attribute(one, "r")
		local column = reference and column_of(reference) or last + 1
		last = column
		local kind, inner, formula = tags.attribute(one, "t") or "n", tags.child(one, "v"), tags.child(one, "f")
		local raw, value = inner and tags.plain(own, inner, false), tables.NOTHING
		if kind == "inlineStr" then
			local inline = tags.child(one, "is")
			value = inline and said(own, inline) or ""
		elseif raw then
			if kind == "s" then value = book.shared[(tonumber(raw) or -1) + 1] or ""
			elseif kind == "b" then value = raw == "1"
			elseif kind == "d" then
				local moment = { is = "moment", text = raw } --: is(moment, Value)
				value = moment
			elseif kind == "n" then
				local number = tonumber(raw) or 0
				value = book.looks[tonumber(tags.attribute(one, "s") or "") or 0] and number >= 0 and moment_of(number, book.starts_1904) or number
			else value = raw end
		end
		local is_shared = false
		if formula then
			local how = tags.attribute(formula, "t")
			local text_of = tags.plain(own, formula, false)
			is_shared = how == "shared" or how == "array" or how == "dataTable"
			local result = raw and value or nil
			local made = { is = "formula", source = text_of ~= "" and text_of or "the same as in another cell", result = result } --: is(made, Value)
			value = made
		end
		cells[#cells + 1] = { column = column, element = one, value = value, is_shared = is_shared }
	end
	return cells
end
--: is_function(cells_of, { Book, String, Line }, { List(Cell) })

local function values_of(cells, count)
	--: is(cells, List(Cell)); is(count, Number)
	local values, last = {}, count
	--: is(values, List(Value))
	for _, one in ipairs(cells) do last = math.max(last, one.column) end
	for i = 1, last do values[i] = tables.NOTHING end
	for _, one in ipairs(cells) do values[one.column] = one.value end
	return values
end
--: is_function(values_of, { List(Cell), Number }, { List(Value) })

local function same(a, b)
	--: is(a, Optional(Value)); is(b, Optional(Value))
	local first, second = a == nil and tables.NOTHING or a, b == nil and tables.NOTHING or b
	if type(first) == "table" and type(second) == "table" then
		if first.is == "formula" and second.is == "formula" then return first.source == second.source end
	end
	return first ~= nil and second ~= nil and tables.kind(first) == tables.kind(second) and tables.compare(first, second) == 0
end
--: is_function(same, { Optional(Value), Optional(Value) }, { Boolean })

-- look: the number of the cell's look, "" for none
local function cell_written(book, column, number, look, value)
	--: is(book, Book); is(column, Number); is(number, Number); is(look, String); is(value, Value)
	local start = '<c r="' .. letters_of(column) .. number .. '"' .. (look ~= "" and ' s="' .. look .. '"' or "")
	if type(value) == "string" then return start .. ' t="inlineStr"><is><t xml:space="preserve">' .. tags.escaped((value:gsub("[%z\1-\8\11\12\14-\31]", ""))) .. "</t></is></c>", nil
	elseif type(value) == "number" then return start .. "><v>" .. ("%.17g"):format(value) .. "</v></c>", nil
	elseif type(value) == "boolean" then return start .. ' t="b"><v>' .. (value and 1 or 0) .. "</v></c>", nil
	elseif value.is == "nothing" then return start .. "/>", nil
	elseif value.is == "formula" then
		if value.source == "the same as in another cell" then return nil, "it isn't known how this formula is written" end
		return start .. "><f>" .. tags.escaped(value.source) .. "</f></c>", nil
	elseif value.is == "moment" then
		local serial = serial_of(value.text, book.starts_1904)
		if not serial then return nil, "this isn't a moment that Excel can hold" end
		if not book.looks[tonumber(look) or 0] then
			local found = nil
			--: is(found, Optional(Number))
			for i, is_one in pairs(book.looks) do if is_one and (not found or i < found) then found = i end end
			if not found then return nil, "this file has no look for a moment, so it would be shown as a number" end
			return '<c r="' .. letters_of(column) .. number .. '" s="' .. ("%d"):format(found) .. '"><v>' .. ("%.17g"):format(serial) .. "</v></c>", nil
		end
		return start .. "><v>" .. ("%.17g"):format(serial) .. "</v></c>", nil
	else return nil, "a cell can't hold this" end
end
--: is_function(cell_written, { Book, Number, Number, String, Value }, { Optional(String), Optional(String) })

-- Takes away the results of all formulas, and lets the next program calculate them. gone: cells of this sheet that are no formula any more, as "B2"
local function forget_results(book, options, texts, sheet_index, gone, steps, fail, next_)
	--: is(book, Book); is(options, Options); is(texts, Map(String, String)); is(sheet_index, Number); is(gone, Set(String)); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({}, {}))
	local has_formula = false
	local function finish()
		if not has_formula and not next(gone) then return next_() end
		local path = book.parts.main or ""
		local text = book.parts[path] or ""
		local tag = text:match("<[%w_]*:?calcPr[^>]*>")
		if not tag then text = text:gsub("(</[%w_]*:?sheets>)", '%1<calcPr fullCalcOnLoad="1"/>', 1)
		elseif not tag:find("fullCalcOnLoad", 1, true) then text = text:gsub("(<[%w_]*:?calcPr)", '%1 fullCalcOnLoad="1"', 1) end
		texts[path] = text
		-- The order in which Excel calculated: a cell in it without a formula is an error to it.
		local chain = (path:match("^(.*/)") or "") .. "calcChain.xml"
		if not next(gone) or not book.archive.files[chain] then return next_() end
		steps.now(book.archive.read(chain, function(read)
			if read.is ~= "done" then return fail(read) end
			local sheet = nil
			--: is(sheet, Optional(String))
			-- Those without a number of the sheet have that of the one before.
			texts[chain] = read.value:gsub("<c%s[^>]*>", function(one)
				sheet = one:match('%si="(%d+)"') or sheet
				local is_gone = gone[one:match('%sr="(%u+%d+)"') or ""] and sheet == tostring(sheet_index)
				return is_gone and "" or one
			end)
			next_()
		end))
	end
	--: is_function(finish, {}, {})
	local function go(i)
		--: is(i, Number)
		local sheet = book.sheets[i]
		if not sheet then return finish() end
		local function strip(text)
			--: is(text, String)
			-- A result stands right after its formula.
			local new = text:gsub("(</[%w_]*:?f>%s*)<[%w_]*:?v>[^<]*</[%w_]*:?v>", "%1"):gsub("(<[%w_]*:?f%s[^>]*/>%s*)<[%w_]*:?v>[^<]*</[%w_]*:?v>", "%1")
			has_formula = has_formula or text:find("<[%w_]*:?f[%s/>]") ~= nil
			if new ~= text then texts[sheet.path] = new end
			go(i + 1)
		end
		--: is_function(strip, { String }, {})
		local known = texts[sheet.path]
		if known then return strip(known) end
		steps.now(book.archive.read(sheet.path, function(read)
			if read.is ~= "done" then return fail(read) end
			strip(read.value)
		end))
	end
	--: is_function(go, { Number }, {})
	go(1)
end
--: is_function(forget_results, { Book, Options, Map(String, String), Number, Set(String), results.Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {})

function M.tables(options)
	--: is(options, Options)
	local tools, waiting, is_busy = options.tools, {}, false
	--: is(waiting, List(Function({}, {})))
	local function go_on()
		local following = table.remove(waiting, 1)
		is_busy = following ~= nil
		if following then following() end
	end
	--: is_function(go_on, {}, {})
	local function queued(told, start)
		--: is(told, results.Told(T)); is(start, Function({ results.Steps, results.Told(T) }, {}))
		local steps = results.steps()
		waiting[#waiting + 1] = function()
			local function done(result)
				--: is(result, results.Result(T))
				told(result)
				go_on()
			end
			--: is(done, results.Told(T))
			if steps.is_stopped() then return done({ is = "stopped" }) end
			start(steps, done)
		end
		if not is_busy then
			is_busy = true
			tools.wake(go_on, tools.now_ms())
		end
		return steps.running
	end
	--: is_function(queued, { results.Told(T), Function({ results.Steps, results.Told(T) }, {}) }, { results.Running })

	-- The text of a sheet as it is now, by its name.
	local function sheet_named(book, name, steps, fail, next_)
		--: is(book, Book); is(name, String); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Named, String, Number }, {}))
		for i, one in ipairs(book.sheets) do
			if one.name == name then
				return steps.now(book.archive.read(one.path, function(text)
					if text.is ~= "done" then return fail(text) end
					next_(one, text.value, i)
				end))
			end
		end
		fail(results.failed("there is no table " .. name .. " any more"))
	end
	--: is_function(sheet_named, { Book, String, results.Steps, Function({ results.Trouble }, {}), Function({ Named, String, Number }, {}) }, {})

	local function save(book, sheet, index, text, gone, steps, fail, next_)
		--: is(book, Book); is(sheet, Named); is(index, Number); is(text, String); is(gone, Set(String)); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ String }, {}))
		local texts = {}
		--: is(texts, Map(String, String))
		-- With another name for its elements, what is written here would be something else.
		if not text:find("<worksheet[%s>]") then return fail(results.failed("this sheet is written in a way that isn't known here")) end
		texts[sheet.path] = text
		forget_results(book, options, texts, index, gone, steps, fail, function()
			steps.now(book.archive.write(texts, function(content)
				if content.is ~= "done" then return fail(content) end
				local replace = book.file.replace
				if not replace then return fail(results.failed("this file can't be replaced")) end
				steps.now(replace(content.value, function(replaced)
					if replaced.is ~= "done" then return fail(replaced) end
					next_(texts[sheet.path] or text)
				end))
			end))
		end)
	end
	--: is_function(save, { Book, Named, Number, String, Set(String), results.Steps, Function({ results.Trouble }, {}), Function({ String }, {}) }, {})

	local function table_of(name, columns)
		--: is(name, String); is(columns, List(tables.Column))
		local row_of = nil
		--: is(row_of, Optional(Function({ Number, List(Value) }, { tables.Row })))
		local function change(number, old, new, told)
			--: is(number, Number); is(old, List(Value)); is(new, List(Value)); is(told, results.Told(tables.Row))
			local problem = tables.problem_of(name, KINDS, new)
			if problem then return results.later(tools, told, results.failed(problem)) end
			return queued(told, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(tables.Row))
				open(options, steps, done, function(book)
					sheet_named(book, name, steps, done, function(sheet, text, index)
						local line = nil
						--: is(line, Optional(Line))
						for _, one in ipairs(lines_of(text)) do if one.number == number then line = one end end
						local own = line
						if not own then return done(results.failed("this row was removed since")) end
						local cells, by_column, edits, gone = cells_of(book, text, own), {}, {}, {}
						--: is(by_column, Map(Number, Cell)); is(edits, List(source.Edit)); is(gone, Set(String))
						local now = values_of(cells, #columns)
						for i = 1, math.max(#now, #old) do if not same(now[i], old[i]) then return done(results.failed("this row was changed since")) end end
						for _, one in ipairs(cells) do by_column[one.column] = one end
						local whole = text:sub(own.from, own.to)
						local row = top_of(whole)
						if not row then return done(results.failed("this row can't be read")) end
						for i = 1, math.max(#new, #old) do
							local cell, value = by_column[i], new[i]
							if value == nil then value = tables.NOTHING end
							if not same(old[i], value) then
								if cell and cell.is_shared then return done(results.failed("other cells have the formula of " .. letters_of(i) .. number .. ", too")) end
								local written, why = cell_written(book, i, number, cell and tags.attribute(cell.element, "s") or "", value)
								if not written then return done(results.failed(why or "")) end
								local from, to = row.inner_to, row.inner_to
								if cell then
									from, to = cell.element.from, cell.element.to
									if type(cell.value) == "table" and tables.kind(cell.value) == "formula" and tables.kind(value) ~= "formula" then gone[letters_of(i) .. number] = true end
								else
									-- Cells have to be in the order of their columns.
									for _, one in ipairs(cells) do
										if one.column > i then
											from, to = one.element.from, one.element.from
											break
										end
									end
								end
								edits[#edits + 1] = { part = 1, from_source = from, to_source = to, text = written }
							end
						end
						local function tell(all)
							--: is(all, String)
							local make = row_of
							for _, one in ipairs(lines_of(all)) do if one.number == number and make then return done(results.done(make(number, values_of(cells_of(book, all, one), #columns)))) end end
							done({ is = "unclear", why = "the row isn't there any more" })
						end
						--: is_function(tell, { String }, {})
						if #edits == 0 then return tell(text) end
						if row.is_single then
							-- "<row/>" has no inside yet.
							local out = {}
							--: is(out, List(String))
							for i, one in ipairs(edits) do out[i] = one.text end
							local opening = whole:gsub("%s*/>$", ">")
							edits = { { part = 1, from_source = 0, to_source = #whole, text = opening .. table.concat(out) .. "</" .. (whole:match("^<([%w_:]+)") or "row") .. ">" } }
						end
						local parts, why = source.apply({ whole }, edits)
						local made = parts and parts[1]
						if not made then return done(results.failed(why or "")) end
						save(book, sheet, index, text:sub(1, own.from - 1) .. made .. text:sub(own.to + 1), gone, steps, done, tell)
					end)
				end)
			end)
		end
		--: is_function(change, { Number, List(Value), List(Value), results.Told(tables.Row) }, { results.Running })
		row_of = function(number, values)
			--: is(number, Number); is(values, List(Value))
			return { values = values, change = function(new, told) return change(number, values, new, told) end, remove = nil }
		end
		local result = { name = name, columns = columns, kinds = KINDS, list_rows = function(told)
			--: is(told, results.Told(results.Part(tables.Row)))
			return queued(told, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(results.Part(tables.Row)))
				open(options, steps, done, function(book)
					sheet_named(book, name, steps, done, function(_, text)
						local lines = lines_of(text)
						if options.has_names then table.remove(lines, 1) end
						local function part_from(first)
							--: is(first, Number)
							local rows, make = {}, row_of
							--: is(rows, List(tables.Row))
							for i = first, math.min(#lines, first + ROWS_AT_ONCE - 1) do
								local line = lines[i]
								if line and make then
									local cells = cells_of(book, text, line)
									if #cells > 0 then rows[#rows + 1] = make(line.number, values_of(cells, #columns)) end
								end
							end
							local following = first + ROWS_AT_ONCE
							return results.part(rows, following <= #lines and function(again) return results.later(tools, again, part_from(following)) end or nil)
						end
						--: is_function(part_from, { Number }, { results.Done(results.Part(tables.Row)) })
						done(part_from(1))
					end)
				end)
			end)
		end, find_rows = nil, add_rows = function(rows, told)
			--: is(rows, List(List(Value))); is(told, results.Told(results.Nothing))
			return queued(told, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(results.Nothing))
				open(options, steps, done, function(book)
					sheet_named(book, name, steps, done, function(sheet, text, index)
						local lines, out = lines_of(text), {}
						--: is(out, List(String))
						local last = lines[#lines]
						local number = last and last.number or 0
						for _, values in ipairs(rows) do
							number = number + 1
							local problem = tables.problem_of(name, KINDS, values)
							if problem then return done(results.failed(problem)) end
							out[#out + 1] = '<row r="' .. number .. '">'
							for i, value in ipairs(values) do
								local written, why = cell_written(book, i, number, "", value)
								if not written then return done(results.failed(why or "")) end
								if tables.kind(value) ~= "nothing" then out[#out + 1] = written end
							end
							out[#out + 1] = "</row>"
						end
						if #out == 0 then return done(results.nothing) end
						local new, made = table.concat(out), nil
						--: is(made, Optional(String))
						if last then made = text:sub(1, last.to) .. new .. text:sub(last.to + 1)
						else
							local from, to = text:find("<[%w_]*:?sheetData%s*/>")
							if from and to then made = text:sub(1, from - 1) .. "<sheetData>" .. new .. "</sheetData>" .. text:sub(to + 1)
							else
								local at = text:find("</[%w_]*:?sheetData>")
								if at then made = text:sub(1, at - 1) .. new .. text:sub(at) end
							end
						end
						local whole, none = made, {}
						--: is(none, Set(String))
						if not whole then return done(results.failed("there is no place for rows in " .. name)) end
						save(book, sheet, index, whole, none, steps, done, function() done(results.nothing) end)
					end)
				end)
			end)
		end }
		--: is(result, tables.Table)
		return result
	end
	--: is_function(table_of, { String, List(tables.Column) }, { tables.Table })

	return { list = function(told)
		--: is(told, results.Told(List(tables.Table)))
		return queued(told, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(List(tables.Table)))
			open(options, steps, done, function(book)
				local all = {}
				--: is(all, List(tables.Table))
				local function go(i)
					--: is(i, Number)
					local sheet = book.sheets[i]
					if not sheet then return done(results.done(all)) end
					sheet_named(book, sheet.name, steps, done, function(_, text)
						local columns, first = {}, lines_of(text)[1]
						--: is(columns, List(tables.Column))
						local values = first and values_of(cells_of(book, text, first), 0) or {}
						-- What the file says of its size is only a hint, but all that's known without reading every row.
						local count = math.max(#values, column_of(text:match('<[%w_]*:?dimension%s+ref="[^":]*:?(%u*)%d*"') or ""))
						for k = 1, count do
							local value = values[k]
							columns[k] = { name = options.has_names and value ~= nil and tables.text(value) or not options.has_names and letters_of(k) or "" }
						end
						all[i] = table_of(sheet.name, columns)
						go(i + 1)
					end)
				end
				--: is_function(go, { Number }, {})
				go(1)
			end)
		end)
	end, add_table = nil }
end
--: is_function(M.tables, { Options }, { tables.Tables })

return M
