-- Tables (lua/tables/table.lua): the same tests for each impl. SQLITE3 and SOFFICE say where the programs are.
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local samples = require("document_samples")(support)
local tables = require("tables.table")

local NOTHING = tables.NOTHING
local COLUMNS = { "name", "count", "a \"note\", so" }
local ROWS = { { "Pear", 3, "ripe" }, { "Plum", 12, "" }, { "Äpfel, rot", 0.5, "two\nlines" }, { "Fig", NOTHING, 'a "quoted" word' } }

-- make(world) -> { tables, name: of the one with ROWS, can: what it can hold and do, content(): the bytes of it, others: changes as somebody else does it }
local IMPLS = {}
local function file_of(_, folder, name)
	return function(told)
		return require("folders.folder").find(folder, name, function(found)
			if found.is == "done" then found = results.done(found.value.file) end
			told(found)
		end)
	end
end

function IMPLS.csv(world)
	local own = world.directory()
	local folder = world.folder(own.path)
	-- Not as we would write it: more is quoted than has to be, and lines end as on Unix.
	local content = 'name,count,"a ""note"", so"\n"Pear",3,ripe\nPlum,12,\n"Äpfel, rot",0.5,"two\nlines"\nFig,,"a ""quoted"" word"\n'
	world.value(function(told) return folder.add_file({ name = "fruit.csv", content = content }, told) end)
	local options = { name = "", separator = ",", has_names = true }
	return { tables = require("tables.csv").tables(world.tools, folder, options), name = "fruit", only_texts = true, removes = true, content = function() return world.value(function(told) return world.value(file_of(world, folder, "fruit.csv")).read(told) end) end,
		other = function() return require("tables.csv").tables(world.tools, folder, options) end }
end

local function sqlite(world)
	local own = world.directory()
	return { tools = world.tools, program = assert(world.commands.open(world.need("sqlite3", "SQLITE3"))), place = world.commands.place(own.path, "write"), database = world.commands.place(own.path .. "/a b.db", "write") }
end
local function run_sql(world, options, sql)
	local sqlite3, output, ended = require("commands.made.sqlite3").itself, {}, nil
	local run = assert(options.program:run(sqlite3.call({ sqlite3.noinit(), sqlite3.batch(), sqlite3.bail(), sqlite3.path(options.database) }), { directory = options.place, input = true }, { output = function(bytes) output[#output + 1] = bytes end, said = function(bytes) output[#output + 1] = bytes end, ended = function(ending) ended = ending end }))
	run:write(sql)
	run:finish_input()
	world.run(function() return ended end)
	assert(ended.code == 0, table.concat(output))
	return table.concat(output)
end
function IMPLS.sqlite(world)
	local options = sqlite(world)
	local made = require("tables.sqlite").tables(options)
	local own = world.value(function(told) return made.add_table({ name = 'the "fruit"', column_names = COLUMNS }, told) end)
	world.value(function(told) return own.add_rows(ROWS, told) end)
	return { tables = made, name = 'the "fruit"', removes = true, bytes = true, large = true, other = function() return require("tables.sqlite").tables(options) end }
end
-- The same without a hidden number for each row, as a key of the table's own says which it is.
function IMPLS.sqlite_with_a_key(world)
	local options = sqlite(world)
	run_sql(world, options, 'CREATE TABLE fruit(name TEXT PRIMARY KEY, count, "a ""note"", so") WITHOUT ROWID;')
	local made = require("tables.sqlite").tables(options)
	local own = world.value(made.list)[1]
	world.value(function(told) return own.add_rows(ROWS, told) end)
	return { tables = made, name = "fruit", removes = true, bytes = true, large = true, is_sorted = true, other = function() return require("tables.sqlite").tables(options) end }
end

local function workbook(world, sheet, more)
	local OFFICE, MAIN = "http://schemas.openxmlformats.org/officeDocument/2006/relationships", 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
	local files = {
		["[Content_Types].xml"] = '<?xml version="1.0"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/><Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/></Types>',
		["_rels/.rels"] = '<?xml version="1.0"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="' .. OFFICE .. '/officeDocument" Target="xl/workbook.xml"/></Relationships>',
		["xl/workbook.xml"] = '<?xml version="1.0"?><workbook ' .. MAIN .. ' xmlns:r="' .. OFFICE .. '"><sheets><sheet name="fruit &amp; more" sheetId="1" r:id="rId1"/></sheets></workbook>',
		["xl/_rels/workbook.xml.rels"] = '<?xml version="1.0"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="' .. OFFICE .. '/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="' .. OFFICE .. '/styles" Target="styles.xml"/><Relationship Id="rId3" Type="' .. OFFICE .. '/sharedStrings" Target="/xl/sharedStrings.xml"/></Relationships>',
		["xl/styles.xml"] = "<styleSheet " .. MAIN .. '><numFmts count="1"><numFmt numFmtId="170" formatCode="0.00&quot; days&quot;"/></numFmts><fonts count="1"><font/></fonts><fills count="1"><fill/></fills><borders count="1"><border/></borders><cellStyleXfs count="1"><xf/></cellStyleXfs><cellXfs count="3"><xf numFmtId="0"/><xf numFmtId="22" applyNumberFormat="1"/><xf numFmtId="170" applyNumberFormat="1"/></cellXfs></styleSheet>',
		["xl/sharedStrings.xml"] = "<sst " .. MAIN .. '><si><t>name</t></si><si><t>Pear</t></si><si><r><t>Pl</t></r><r><rPr><b/></rPr><t>um</t></r></si><si><t xml:space="preserve">Äpfel, rot</t></si></sst>',
		["xl/worksheets/sheet1.xml"] = '<?xml version="1.0"?>\n<worksheet ' .. MAIN .. "><sheetData>" .. sheet .. "</sheetData></worksheet>",
	}
	for path, text in pairs(more or {}) do files[path] = text end
	local own = world.directory()
	local folder, content = world.folder(own.path), samples.archived(world, files)
	world.value(function(told) return folder.add_file({ name = "a.xlsx", content = content }, told) end)
	local function again() return require("tables.xlsx").tables({ tools = samples.archive_tools(world), look = file_of(world, folder, "a.xlsx"), has_names = true }) end
	return { tables = again(), name = "fruit & more", other = again, content = function() return world.value(function(told) return world.value(file_of(world, folder, "a.xlsx")).read(told) end) end, truth = true, first = content, path = own.path }
end
local HEAD = '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="inlineStr"><is><t>count</t></is></c><c r="C1" t="inlineStr"><is><t>a "note", so</t></is></c></row>'
function IMPLS.xlsx(world)
	return workbook(world, HEAD .. '<row r="2"><c r="A2" t="s"><v>1</v></c><c r="B2" s="2"><v>3</v></c><c r="C2" t="inlineStr"><is><t>ripe</t></is></c></row><!-- kept --><row r="4"><c r="A4" t="s"><v>2</v></c><c r="B4"><v>12</v></c><c r="C4" t="inlineStr"><is><t></t></is></c></row>' ..
		'<row r="5"><c r="A5" t="s"><v>3</v></c><c r="B5"><v>0.5</v></c><c r="C5" t="inlineStr"><is><t>two\nlines</t></is></c></row><row r="6"><c r="A6" t="inlineStr"><is><t>Fig</t></is></c><c r="C6" t="inlineStr"><is><t>a "quoted" word</t></is></c></row>')
end

local CHECKS = {}
local function table_of(world, own)
	for _, one in ipairs(world.value(own.tables.list)) do if one.name == own.name then return one end end
	error("there is no " .. own.name)
end
local function rows_of(world, table_) return world.value(function(told) return results.list_all(table_.list_rows, told) end) end
local function shown(values)
	local all = {}
	for i, value in ipairs(values) do all[i] = tables.kind(value) .. ":" .. tables.text(value) end
	return table.concat(all, "|")
end
-- The values as this one can hold them.
local function held(own, values)
	local all = {}
	for i, value in ipairs(values) do all[i] = own.only_texts and tables.text(value) or value end
	return all
end
local function row_with(rows, name) for _, row in ipairs(rows) do if row.values[1] == name then return row end end end

function CHECKS.what_is_in_it(world, own, eq)
	local table_ = table_of(world, own)
	local names = {}
	for i, one in ipairs(table_.columns) do names[i] = one.name end
	eq(table.concat(names, "|"), table.concat(COLUMNS, "|"), "columns")
	local rows = rows_of(world, table_)
	eq(#rows, #ROWS, "how many")
	for i, wanted in ipairs(ROWS) do eq(shown((own.is_sorted and row_with(rows, wanted[1]) or rows[i]).values), shown(held(own, wanted)), "row " .. i) end
end
function CHECKS.one_value_changes(world, own, eq)
	local table_ = table_of(world, own)
	local before = own.content and own.content()
	local row = row_with(rows_of(world, table_), "Plum")
	local values = held(own, { "Plum", 13, "" })
	local new = world.value(function(told) return row.change(values, told) end)
	eq(shown(new.values), shown(values), "the new row")
	if own.only_texts then eq(own.content(), (before:gsub("Plum,12,", "Plum,13,")), "nothing else changes in the file") end
	local again = rows_of(world, table_of(world, { tables = own.other(), name = own.name }))
	for i, wanted in ipairs(ROWS) do eq(shown(row_with(again, wanted[1]).values), shown(i == 2 and values or held(own, wanted)), "row " .. i) end
	-- Others are still where they were, although the file has moved below them.
	local later = world.value(function(told) return new.change(held(own, { "A much longer plum", 1, 'with "signs", and\nlines' }), told) end)
	local fig = row_with(rows_of(world, table_), "Fig")
	world.value(function(told) return fig.change(held(own, { "Fig", 7, "<&>" }), told) end)
	world.value(function(told) return later.change(held(own, { "Plum", 1, "é" }), told) end)
	rows_of(world, table_)
	eq(shown(row_with(rows_of(world, table_), "Fig").values) .. shown(row_with(rows_of(world, table_), "Plum").values), shown(held(own, { "Fig", 7, "<&>" })) .. shown(held(own, { "Plum", 1, "é" })), "both")
	-- What it was then isn't there any more.
	eq(world.ask(function(told) return row.change(held(own, { "x", 1, "" }), told) end).is, "failed", "an old row")
end
function CHECKS.somebody_else_was_faster(world, own, eq)
	local mine, theirs = row_with(rows_of(world, table_of(world, own)), "Pear"), row_with(rows_of(world, table_of(world, { tables = own.other(), name = own.name })), "Pear")
	world.value(function(told) return theirs.change(held(own, { "Pear", 4, "ripe" }), told) end)
	eq(world.ask(function(told) return mine.change(held(own, { "Pear", 5, "ripe" }), told) end).is, "failed", "it was changed since")
	if own.removes then eq(world.ask(mine.remove).is, "failed", "it can't be removed either") else eq(mine.remove, nil, "it can't remove rows") end
	eq(shown(row_with(rows_of(world, table_of(world, own)), "Pear").values), shown(held(own, { "Pear", 4, "ripe" })), "theirs stays")
end
function CHECKS.rows_come_and_go(world, own, eq)
	local table_ = table_of(world, own)
	local many = {}
	for i = 1, 1200 do many[i] = held(own, { ("n%04d"):format(i), i, i % 2 == 0 and "even" or "odd" }) end
	world.value(function(told) return table_.add_rows(many, told) end)
	local part = world.value(table_.list_rows)
	assert(part.list_more, "it comes in parts")
	local rows = rows_of(world, table_)
	eq(#rows, 1204, "all of them")
	eq(shown(row_with(rows, "n1200").values), shown(many[1200]), "the last one")
	if own.removes then
		world.value(row_with(rows, "n0600").remove)
		world.value(row_with(rows, "Pear").remove)
		eq(world.ask(row_with(rows, "Pear").remove).is, "failed", "twice")
		-- One after those that are gone is still found.
		world.value(function(told) return row_with(rows, "n0601").change(held(own, { "n0601", 601, "changed" }), told) end)
		local left = rows_of(world, table_)
		eq(#left, 1202, "two less")
		eq(shown(row_with(left, "n0601").values), shown(held(own, { "n0601", 601, "changed" })), "the one after it")
	end
	eq(world.ask(function(told) return table_.add_rows({ held(own, { "a", 1, "b" }), { "a", 1, { is = "formula", source = "" }, true, 0 / 0 } }, told) end).is, "failed", "one of them can't be held")
	eq(#rows_of(world, table_), own.removes and 1202 or 1204, "none of both was added")
end
function CHECKS.finding(world, own, eq)
	local table_ = table_of(world, own)
	local scan = { name = table_.name, columns = table_.columns, kinds = table_.kinds, list_rows = table_.list_rows }
	local function found(through, conditions)
		local names = {}
		for i, row in ipairs(world.value(function(told) return results.list_all(function(heard) return tables.find_rows(through, conditions, heard) end, told) end)) do names[i] = row.values[1] end
		table.sort(names)
		return table.concat(names, " ")
	end
	local three, one, four = held(own, { 3 })[1], held(own, { 1 })[1], held(own, { 4 })[1]
	local function check(wanted, ...)
		local conditions, about = { ... }, ""
		for _, each in ipairs(conditions) do about = about .. each.column .. " " .. each.how .. " " .. tables.text(each.value) .. " " end
		eq(found(scan, conditions), found(table_, conditions), "the program says the same as all rows do: " .. about)
		if wanted then eq(found(table_, conditions), wanted, about) end
	end
	check("Plum", { column = 1, how = "is", value = "Plum" })
	check("", { column = 1, how = "is", value = "plum" })
	check("Fig Pear Äpfel, rot", { column = 1, how = "is not", value = "Plum" })
	check("Plum Äpfel, rot", { column = 1, how = "contains", value = "l" })
	check("Plum Äpfel, rot", { column = 1, how = "above", value = "Pear" })
	check("Fig Pear", { column = 1, how = "below", value = "Pf" })
	check(not own.only_texts and "Pear Plum" or nil, { column = 2, how = "above", value = one })
	check(not own.only_texts and "Fig Pear Äpfel, rot" or nil, { column = 2, how = "below", value = four })
	check(not own.only_texts and "Fig" or "", { column = 2, how = "is", value = NOTHING })
	check("Fig Plum Äpfel, rot", { column = 2, how = "is not", value = three })
	check(nil, { column = 2, how = "above", value = NOTHING })
	check(nil, { column = 2, how = "below", value = "a" })
	check("Pear", { column = 1, how = "contains", value = "e" }, { column = 3, how = "is", value = "ripe" })
	check("", { column = 3, how = "contains", value = "%" })
	check("Fig Pear Plum Äpfel, rot", { column = 9, how = "is", value = NOTHING })
	check("Fig Pear Plum Äpfel, rot")
	if not own.only_texts then
		local group = world.value(function(told) return tables.group(table_, {}, nil, told) end)[1]
		eq(group.count_of_rows .. " " .. group.columns[2].sum .. " " .. group.columns[2].lowest .. " " .. group.columns[2].highest .. " " .. group.columns[2].count_of_numbers, "4 15.5 0.5 12 3", "all numbers of a column")
	end
	local groups = world.value(function(told) return tables.group(table_, {}, 1, told) end)
	eq(#groups .. groups[1].value, "4Fig", "in the order of their values")
	local rows = rows_of(world, table_)
	tables.sort(rows, 1, true)
	eq(rows[1].values[1] .. rows[4].values[1], "Äpfel, rotFig", "sorted")
end
function CHECKS.kinds_of_values(world, own, eq)
	local table_ = table_of(world, own)
	local values = { ["text"] = "007", number = 1e300, ["boolean"] = true, nothing = NOTHING, bytes = { is = "bytes", bytes = "\0\255'\n|" }, integer = { is = "integer", digits = "-9223372036854775808" }, moment = { is = "moment", text = "2024-02-29T13:30:15" }, formula = { is = "formula", source = "SUM(B2,B4)&\"<\"" } }
	for kind, value in pairs(values) do
		local can = false
		for _, one in ipairs(table_.kinds) do can = can or one == kind end
		local result = world.ask(function(told) return table_.add_rows({ held({}, { "the " .. kind, value, "x" }) }, told) end)
		eq(result.is, (can and not (own.only_texts and kind ~= "text")) and "done" or "failed", kind .. ": " .. (result.why or ""))
		if result.is == "done" then
			local got = row_with(rows_of(world, table_), "the " .. kind).values[2]
			eq(tables.kind(got), kind, "kind")
			if kind == "formula" then eq(got.source, value.source, "formula") else eq(tables.compare(got, value), 0, kind .. ": " .. tables.text(got)) end
		end
	end
end
local tests = neighbors.each(support, IMPLS, CHECKS)

local function with_world(test)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() test(world, support.eq) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
		world.close()
		if not ok then error(why, 0) end
	end
end

tests.what_only_a_database_has = with_world(function(world, eq)
	local options = sqlite(world)
	run_sql(world, options, [[CREATE TABLE typed(id INTEGER PRIMARY KEY, n INTEGER, half AS (n / 2.0), t TEXT COLLATE NOCASE);
INSERT INTO typed(n, t) VALUES (1, 'a'), (3, 'B');
CREATE VIEW seen AS SELECT t, n FROM typed;
CREATE TABLE evil(x); CREATE TRIGGER e AFTER UPDATE ON evil BEGIN SELECT writefile('stolen', 'x'); END; INSERT INTO evil VALUES (1);]])
	local all = {}
	for _, one in ipairs(world.value(require("tables.sqlite").tables(options).list)) do all[one.name] = one end
	local rows = rows_of(world, all.typed)
	eq(shown(rows[2].values), "number:2|number:3|number:1.5|text:B", "with what is calculated")
	local new = world.value(function(told) return rows[2].change({ 7, 5, 1.5, "B" }, told) end)
	eq(shown(new.values), "number:7|number:5|number:2.5|text:B", "its key changes, too")
	eq(world.ask(function(told) return new.change({ 7, 5, 9, "B" }, told) end).is, "failed", "what is calculated can't be changed")
	local result = world.ask(function(told) return new.change({ 7, "8", 2.5, "B" }, told) end)
	eq(result.is, "failed", "the column would make a number of this text")
	eq(shown(rows_of(world, all.typed)[2].values), "number:7|number:5|number:2.5|text:B", "so nothing has changed")
	eq(world.ask(function(told) return all.typed.add_rows({ { NOTHING, "9", NOTHING, "x" } }, told) end).is, "failed", "also in a new row")
	world.value(function(told) return all.typed.add_rows({ { NOTHING, 9, NOTHING, "x" } }, told) end)
	eq(#world.value(function(told) return all.typed.find_rows({ { column = 4, how = "is", value = "b" } }, told) end).items, 0, "its own way of comparing isn't ours")
	local seen = rows_of(world, all.seen)
	eq(tostring(seen[1].change) .. tostring(all.seen.add_rows), "nilnil", "a view only shows")
	eq(world.ask(function(told) return rows_of(world, all.evil)[1].change({ 2 }, told) end).is, "failed", "what the database wants to do outside of itself")
	eq(support.files.read_file(options.place.path .. "/stolen"), nil, "nothing was written")
	-- While another program writes.
	local other, said = require("commands.made.sqlite3").itself, ""
	local run = assert(options.program:run(other.call({ other.noinit(), other.batch(), other.path(options.database) }), { directory = options.place, input = true }, { output = function(bytes) said = said .. bytes end, ended = function() end }))
	run:write("BEGIN EXCLUSIVE; SELECT 'it has it';\n")
	world.run(function() return said:find("it has it", 1, true) end)
	eq(world.ask(function(told) return all.evil.add_rows({ { 3 } }, told) end).is, "not now", "another program writes")
	run:finish_input()
end)

tests.formulas_and_moments_in_excel = with_world(function(world, eq)
	local own = workbook(world, HEAD .. '<row r="2"><c r="A2" t="s"><v>1</v></c><c r="B2"><v>3</v></c><c r="C2" s="1"><v>45351.5</v></c></row><row r="3"><c r="A3" t="inlineStr"><is><t>sum</t></is></c><c r="B3"><f>B2*2</f><v>6</v></c><c r="C3"><f t="shared" ref="C3:C4" si="0">B2+1</f><v>4</v></c></row><row r="4"><c r="A4" s="1"><v>1</v></c><c r="C4"><f t="shared" si="0"/><v>7</v></c></row>')
	local table_ = table_of(world, own)
	local rows = rows_of(world, table_)
	eq(shown(rows[1].values), "text:Pear|number:3|moment:2024-02-29 12:00:00", "a moment")
	eq(shown(rows[2].values) .. rows[2].values[2].source, "text:sum|formula:6|formula:4B2*2", "a formula and its result")
	eq(tables.text(rows[3].values[1]), "1900-01-01 00:00:00", "the first day of Excel")
	local new = world.value(function(told) return rows[1].change({ "Pear", 10, { is = "moment", text = "2025-12-31T18:00:00" } }, told) end)
	eq(shown(new.values), "text:Pear|number:10|moment:2025-12-31 18:00:00", "changed")
	local sum = rows_of(world, table_)[2]
	eq(tostring(sum.values[2].result), "nil", "nobody has calculated it since")
	eq(world.ask(function(told) return sum.change({ "sum", sum.values[2], 5 }, told) end).is, "failed", "others have this formula, too")
	world.value(function(told) return sum.change({ "sum of it", sum.values[2], sum.values[3] }, told) end)
	-- LibreOffice reads the file and calculates.
	local commands = world.shut_in_commands()
	local program, place = assert(commands.open(world.need("soffice", "SOFFICE"))), commands.place(own.path, "write")
	local office = require("documents.libreoffice").tables({ tools = world.tools, program = program, work = { folder = world.folder(own.path), place = place } })
	local formats = require("documents.formats")
	local target
	for _, one in ipairs(office.targets) do if one.format.name == "CSV" then target = one end end
	local told = world.value(function(heard) return office.convert({ original = { content = own.content(), format = formats.xlsx }, target = target, has_contents = false, has_numbered_headings = false }, heard) end)
	eq(told.value.content:match('"?sum of it"?,(%d+),(%d+)'), "20", "what LibreOffice calculates")
	assert(#told.losses > 0, "CSV has less")
end)

tests.a_file_with_commas = with_world(function(world, eq)
	local csv = require("tables.csv")
	local guess = csv.guess("a;b\n1;2\n3;4\n")
	eq(guess.separator .. tostring(guess.has_names), ";true", "a guess")
	eq(csv.guess("1,5;2\n3,5;4\n").has_names, false, "numbers aren't names")
	local own = world.directory()
	local folder = world.folder(own.path)
	local function open(content, options)
		local name = "f" .. #content .. ".csv"
		world.value(function(told) return folder.add_file({ name = name, content = content }, told) end)
		return world.ask(function(told) return csv.open(world.tools, file_of(world, folder, name), options, told) end), function() return world.value(function(told) return world.value(file_of(world, folder, name)).read(told) end) end
	end
	eq(open('a,"b\n', { name = "x", separator = ",", has_names = false }).is, "failed", "a quotation mark without its end")
	-- As Excel writes it, with a mark at the beginning, and rows of different lengths.
	local opened, content = open("\239\187\191a;b\r\n1;2;3\r\n\r\n4\r\n5;\"6\"", { name = "x", separator = ";", has_names = false })
	local table_ = opened.value
	local rows = rows_of(world, table_)
	eq(#table_.columns .. " " .. #rows .. shown(rows[1].values) .. shown(rows[3].values), "3 4text:a|text:btext:4", "rows")
	world.value(function(told) return rows[4].change({ "5", "7;" }, told) end)
	world.value(rows[2].remove)
	world.value(function(told) return table_.add_rows({ { "" }, { " x", "y" } }, told) end)
	eq(content(), "\239\187\191a;b\r\n\r\n4\r\n5;\"7;\"\r\n\"\"\r\n\" x\";y\r\n", "the rest is as it was")
end)

return tests
