-- A file with rows and columns is a table: a spreadsheet, a CSV file, or an SQLite database. A file can have several tables; one is seen at a time, or the list of them.
--
--   table({ tools, open_database, path_of, coloring, view_of }) -> a Way. coloring: as open_text.open has it. view_of("csv" or "tsv"): whether the person wants such files as a "table" or as "text"; nil: as a table. open_database(path): asks an SQLite database (linux.system); nil: databases aren't shown. path_of(at): everything.disk's
-- What is changed stays beside the file (tables.changed) until it's saved, for all tables of the file in one step.
-- A CSV file can be shown as its text, too (everything.open_text). What isn't saved goes along: changes in the table are typed into the text, and a changed text is what the table reads instead of the file (everything.drafted). What the person has said about how a table is to be read is kept with the window.
local changeds = require("tables.changed")
local changes = require("things.changes")
local controls = require("ui.control")
local csv = require("tables.csv")
local drafted = require("everything.drafted")
local encoded = require("everything.encoded")
local encoded_file = require("everything.encoded_file")
local file_at = require("everything.file_at")
local files = require("files.file")
local first_of = require("tables.first")
local grid_shown = require("ui.grid_shown")
local grids = require("ui.grid")
local invoking = require("actions.invoking")
local json = require("web.json")
local listed = require("tables.listed")
local open_text = require("everything.open_text")
local property = require("finding.property")
local results = require("results")
local shown = require("ui.shown")
local sqlite = require("tables.sqlite")
local tables = require("tables.table")
local text_files = require("everything.text_files")
local thing = require("everything.thing")
local things = require("ui.things")
local values = require("web.values")
local way = require("everything.way")
local xlsx = require("tables.xlsx")
local zips = require("files.formats.zip")

--: Options = { tools = zips.Tools, open_database = Optional(Function({ String }, { sqlite.Asking })), path_of = Function({ String }, { Optional(String) }), coloring = open_text.Coloring, view_of = Function({ String }, { Optional(String) }) }
--: One = { name = String, changed = changeds.Changed, grid = grids.Grid, shown = grid_shown.Shown }
-- How the person wants a table to be read, where the file doesn't say it. reads: "number" or "text", by column id
--: Choice = { has_names = Optional(Boolean), reads = Map(String, String) }
--: extends(grid_shown.Shown, shown.Shown)
--: extends(file_at.Look, csv.Look)

local WORKBOOKS = { xlsx = true, xlsm = true, xltx = true, xltm = true } --: is(WORKBOOKS, Set(String))
-- What is between the values, where the ending says it.
local SEPARATORS = { csv = "", tsv = "\t", tab = "\t" } --: is(SEPARATORS, Map(String, String))
-- Logical pixels. USUAL: at least, for a file with several tables. TOP: for what stands above the cells; TOP_ENCODING: for the choice of an encoding
local LEAST_WIDE, USUAL_WIDE, MOST_WIDE, LEAST_HIGH, USUAL_HIGH, MOST_HIGH, AROUND, TOP, TOP_ENCODING = 320, 720, 1000, 240, 480, 680, 14, 40, 60
local LETTERS = 14
-- A window waits so long for the first rows, and a small look is given up after so long (ms). RETRY_MS: how often it's looked again whether typing is over
-- LOG_MS: a database is read again at most so often when others write to it.
local WAIT_MS, SMALL_MS, RETRY_MS, LOG_MS = 1000, 4000, 300, 1000
-- For who can't show a small table.
local LINES = 6
local NOTHING = { is = "null" } --: is(NOTHING, json.Json)

-- What is in a record, or nothing if it isn't one.
local function fields_in(value)
	--: is(value, Optional(json.Json))
	if type(value) == "table" then if value.is == "object" then return value.fields else return {} end end
	return {}
end
--: is_function(fields_in, { Optional(json.Json) }, { Map(String, json.Json) })

local function ending_of(name) return (name:match("%.(%w+)$") or ""):lower() end
--: is_function(ending_of, { String }, { String })

local function kind_of(name, begins, language)
	--: is(name, String); is(begins, String); is(language, Optional(String))
	local ending = ending_of(name)
	if WORKBOOKS[ending] and begins:sub(1, 2) == "PK" then return "xlsx" end
	if SEPARATORS[ending] and text_files.recognized(begins, language, way.BEGINS) then return "csv" end
	if begins:sub(1, 16) == "SQLite format 3\0" then return "sqlite" end
	return nil
end
--: is_function(kind_of, { String, String, Optional(String) }, { Optional(String) })

-- The beginning of a file as if that were all of it.
local function first_part(tools, content)
	--: is(tools, results.Tools); is(content, String)
	local file = { is_same_as = function() return false end, size_bytes = #content, changed_at_unix_seconds = nil, version = nil, is_program = nil, unpacks_before_bytes = nil, loses_if_changed = {}, read = function(told) return results.later(tools, told, results.done(content)) end, read_part = function(range, told)
		return results.later(tools, told, results.done(content:sub(range.from_byte + 1, range.from_byte + range.count_bytes)))
	end, replace = nil } --: is(file, files.File)
	return function(told)
		--: is(told, results.Told(files.File))
		return results.later(tools, told, results.done(file))
	end
end
--: is_function(first_part, { results.Tools, String }, { file_at.Look })

-- The same tables, read as the person has chosen.
local function with_choices(tools, inner, choices)
	--: is(tools, results.Tools); is(inner, tables.Tables); is(choices, Map(String, Choice))
	return { list = inner.list, change = inner.change, what_is_lost = inner.what_is_lost, add_table = inner.add_table, open = function(name, told)
		--: is(name, String); is(told, results.Told(tables.Table))
		local steps, choice = results.steps(), choices[name]
		steps.now(inner.open(name, function(opened)
			if opened.is ~= "done" or not choice then return told(opened) end
			local ids = {}
			--: is(ids, List(String))
			for id in pairs(choice.reads) do ids[#ids + 1] = id end
			table.sort(ids)
			local function read(table_, i)
				--: is(table_, tables.Table); is(i, Number)
				local id, read_as, is_there = ids[i], table_.read_column_as, false
				if not id or not read_as then return told(results.done(table_)) end
				for _, column in ipairs(table_.columns) do is_there = is_there or column.id == id end
				if not is_there then return read(table_, i + 1) end
				steps.now(read_as(id, choice.reads[id] == "number" and "number" or nil, function(again)
					if again.is ~= "done" then return told(again) end
					read(again.value, i + 1)
				end))
			end
			--: is_function(read, { tables.Table, Number }, {})
			local has_names, name_it = choice.has_names, opened.value.first_row_as_names
			if has_names == nil or not name_it or has_names == opened.value.is_first_row_names then return read(opened.value, 1) end
			steps.now(name_it(has_names, function(again)
				if again.is ~= "done" then return told(again) end
				read(again.value, 1)
			end))
		end))
		return steps.running
	end }
end
--: is_function(with_choices, { results.Tools, tables.Tables, Map(String, Choice) }, { tables.Tables })

local function choices_from(saved)
	--: is(saved, Optional(json.Json))
	local out = {}
	--: is(out, Map(String, Choice))
	if saved == nil then return out end
	attempt(function()
		for name, one in pairs(values.fields(saved)) do
			local f = values.fields(one)
			local has_names, choice = f.has_names, { has_names = nil, reads = {} }
			--: is(choice, Choice)
			if type(has_names) == "boolean" then choice.has_names = has_names end
			for id, as in pairs(values.fields(f.reads)) do choice.reads[id] = values.text(as) end
			out[name] = choice
		end
		return true
	end)
	return out
end
--: is_function(choices_from, { Optional(json.Json) }, { Map(String, Choice) })
local function choices_to(choices)
	--: is(choices, Map(String, Choice))
	local out = {}
	--: is(out, Map(String, json.Json))
	for name, one in pairs(choices) do
		local reads, fields = {}, {}
		--: is(reads, Map(String, json.Json)); is(fields, Map(String, json.Json))
		for id, as in pairs(one.reads) do reads[id] = as end
		fields.reads = { is = "object", fields = reads }
		local has_names = one.has_names
		if has_names ~= nil then fields.has_names = has_names end
		out[name] = { is = "object", fields = fields }
	end
	return { is = "object", fields = out }
end
--: is_function(choices_to, { Map(String, Choice) }, { json.Json })

return function(o)
	--: is(o, Options)
	local tools = o.tools

	-- at(): where the file is now. nil: nobody can read that kind here
	local function tables_of(kind, name, look, at)
		--: is(kind, String); is(name, String); is(look, file_at.Look); is(at, Function({}, { String }))
		if kind == "xlsx" then return xlsx.tables({ tools = tools, look = look }) end
		if kind == "csv" then
			local separator = SEPARATORS[ending_of(name)]
			return csv.file(tools, look, { name = name:match("^(.+)%.[^.]*$") or name, separator = separator ~= "" and separator or nil, has_names = nil })
		end
		local begin, path = o.open_database, o.path_of(at())
		if not begin or not path then return nil end
		local asking = begin(path)
		return sqlite.tables({ tools = tools, asking = { ask = function(lane, statements, steps, fail, next_)
			-- It can have been moved or renamed meanwhile.
			local now = o.path_of(at())
			if now and now ~= path then path, asking = now, begin(now) end
			asking.ask(lane, statements, steps, fail, next_)
		end } })
	end
	--: is_function(tables_of, { String, String, file_at.Look, Function({}, { String }) }, { Optional(tables.Tables) })

	local function small(begins, _, _, told, of)
		--: is(begins, String); is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
		local kind = kind_of(of.name, begins, o.coloring.language)
		if not kind then return told(nil) end
		local function at() return of.at end
		--: is_function(at, {}, { String })
		local file = file_at.new({ reach = of.reach, types = of.types, shows = "files.file.File", at = at })
		local look = file.look
		if kind == "csv" then
			local id = text_files.recognized(begins, o.coloring.language, way.BEGINS)
			if id and id ~= "utf-8" then look = first_part(tools, text_files.decoded(begins, id)) end
		end
		local all = tables_of(kind, of.name, look, at)
		if not all then return told(nil) end
		local is_over = false
		local running = first_of.read(tools, all, function(read)
			if is_over then return end
			is_over = true
			if read.is ~= "done" then return told(nil) end
			local first = read.value
			first.read_rows({ conditions = {}, order = {}, place = { is = "first" }, count = LINES }, function(rows)
				local lines = {}
				--: is(lines, List(String))
				if rows.is == "done" then
					for i, row in ipairs(rows.value.rows) do
						local cells = {}
						--: is(cells, List(String))
						for k, value in ipairs(row.values) do cells[k] = tables.text(value):gsub("%s+", " ") end
						lines[i] = table.concat(cells, "  ")
					end
				else lines = {} end
				told({ table = first, picture = nil, text = table.concat(lines, "\n") })
			end)
		end)
		tools.wake(function()
			if is_over then return end
			is_over = true
			running.stop()
			told(nil)
		end, tools.now_ms() + SMALL_MS)
	end

	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		around.begins(function(begins)
			local kind = begins.is == "done" and kind_of(around.thing.name, begins.value, o.coloring.language) or nil
			if not kind then return told(nil) end
			local file = file_at.new({ reach = around.reach, types = around.types, shows = "files.file.File", at = around.at })
			local own = fields_in(around.saved)
			local encoding = encoded.new({ around = around, language = o.coloring.language, saved = own })
			local in_utf8 = encoded_file.new({ tools = tools, look = file.look, encoding = encoding, begins = begins.is == "done" and begins.value or "" })
			if kind == "csv" then file.look = in_utf8.look end
			local drafts = drafted.new({ tools = tools, look = file.look })
			local look = kind == "csv" and drafts.look or file.look
			local inner = tables_of(kind, around.thing.name, look, around.at)
			if not inner then return told(nil) end
			local choices, scale, noted = choices_from(own.choices), 1, changes.new()
			if type(own.scale) == "number" then scale = own.scale end
			local all = with_choices(tools, inner, choices)
			-- by_name: the tables that were opened. kept: what was saved of those that weren't opened yet. current: nil: the list is seen
			local by_name, kept, listing, current, list_shown, list_grid = {}, {}, { tables = {}, at_first = nil }, nil, nil, nil
			--: is(by_name, Map(String, One)); is(kept, Map(String, json.Json)); is(listing, tables.Listing); is(current, Optional(One)); is(list_shown, Optional(grid_shown.Shown)); is(list_grid, Optional(grids.Grid))
			for name, one in pairs(fields_in(own.tables)) do kept[name] = one end
			-- sign: of the content that is seen here. trouble: why something isn't saved or read
			local sign, trouble, can_write, is_editing, is_saving, looks_again, token, is_closed = "", nil, true, false, false, false, 0, false
			--: is(sign, String); is(trouble, Optional(String)); is(looks_again, Boolean); is(token, Number)
			local told_closed = nil --: is(told_closed, Optional(Function({}, {})))
			drafts.back(own.draft)
			-- is_behind: somebody else has changed the file since the draft was made. text: once it was wanted. is_text: that is what is seen
			-- resumes: what the text and the file had when the table was left; if they still do, the table goes on with its own changes and steps
			local is_behind, text, is_text, is_switching, resumes = false, nil, false, false, nil
			--: is(is_behind, Boolean); is(text, Optional(open_text.Text)); is(is_text, Boolean); is(is_switching, Boolean); is(resumes, Optional({ text = String, file = String }))
			local view = nil --: is(view, Optional(way.View))
			-- "table" or "text", if the person has chosen it for this window
			local chosen = nil --: is(chosen, Optional(String))
			for _, one in ipairs({ "text", "table" }) do if own.as == one then chosen = one end end
			local last_said, wide, high = "", 0, 0 --: is(last_said, String)

			local function each(run)
				--: is(run, Function({ One }, {}))
				local names = {}
				--: is(names, List(String))
				for name in pairs(by_name) do names[#names + 1] = name end
				table.sort(names)
				for _, name in ipairs(names) do
					local one = by_name[name]
					if one then run(one) end
				end
			end
			--: is_function(each, { Function({ One }, {}) }, {})
			local function opened_ones()
				local out = {}
				--: is(out, List(changeds.Changed))
				each(function(one) out[#out + 1] = one.changed end)
				return out
			end
			--: is_function(opened_ones, {}, { List(changeds.Changed) })
			-- In how many rows something isn't saved, and in how many of these somebody else has changed something, too.
			local function count()
				local unsaved, others = 0, 0
				for _, one in ipairs(opened_ones()) do unsaved, others = unsaved + one:count(), others + one.others end
				return unsaved, others
			end
			--: is_function(count, {}, { Number, Number })
			local function wrong(why)
				--: is(why, Optional(String))
				trouble = why
				noted:wrote("page")
			end
			--: is_function(wrong, { Optional(String) }, {})
			local function heard(one, what)
				--: is(one, One); is(what, changeds.What)
				one.grid:heard(what)
				noted:wrote("unsaved")
				around.keep()
				local unsaved, others = count()
				local now = ("%d %d %d"):format(unsaved > 0 and 1 or 0, others, #one.changed.lost)
				if now ~= last_said then
					last_said = now
					noted:wrote("page")
				end
			end
			--: is_function(heard, { One, changeds.What }, {})

			local function draw(grid, name)
				--: is(grid, grids.Grid); is(name, String)
				return grid_shown.new(grid, { person = around.person, kept = around.kept, name = name, size = LETTERS * scale, colors = function() return around.seen("table", around.thing).cells end })
			end
			--: is_function(draw, { grids.Grid, String }, { grid_shown.Shown })
			-- next_ once the first rows are there, or after WAIT_MS.
			local function when_there(grid, next_)
				--: is(grid, grids.Grid); is(next_, Function({}, {}))
				local is_told = false
				local function go()
					if is_told then return end
					is_told = true
					next_()
				end
				--: is_function(go, {}, {})
				grid:room(MOST_HIGH / 20, MOST_WIDE / 8)
				grid:when_ready(function()
					grid:start()
					go()
				end)
				tools.wake(go, tools.now_ms() + WAIT_MS)
			end
			--: is_function(when_there, { grids.Grid, Function({}, {}) }, {})

			local function open_table(name, next_)
				--: is(name, String); is(next_, Function({ Optional(One), String }, {}))
				local known = by_name[name]
				if known then return next_(known, "") end
				all.open(name, function(opened)
					if is_closed then return end
					if opened.is ~= "done" then return next_(nil, results.why(opened)) end
					local already = by_name[name]
					if already then return next_(already, "") end
					local was = fields_in(kept[name])
					local one = nil --: is(one, Optional(One))
					local changed = changeds.new({ tools = tools, tables = all, table = opened.value, saved = was.changes, is_seen = function(what)
						local now = one
						if now then heard(now, what) end
					end })
					local key = around.key("edit")
					local grid = grids.new({ tools = tools, table = changed.table, writes = can_write and changed:writes() or nil, saved = was.grid, say = around.say,
						view_only = "View only. " .. (key and "Press " .. key .. " to edit." or "Choose “" .. around.label("edit") .. "” to edit.") })
					local new = { name = name, changed = changed, grid = grid, shown = draw(grid, name) } --: is(new, One)
					one, by_name[name], kept[name] = new, new, nil
					grid:let_change(is_editing)
					local function ready() when_there(grid, function() next_(new, "") end) end
					--: is_function(ready, {}, {})
					if changed:count() == 0 then return ready() end
					-- The file can be another one than when these changes were made.
					changed:check(function() ready() end)
				end)
			end
			--: is_function(open_table, { String, Function({ Optional(One), String }, {}) }, {})

			local go_to
			local function show_list(next_)
				--: is(next_, Function({}, {}))
				local grid = grids.new({ tools = tools, table = listed.table(tools, listing, around.thing.name), open = function(key) go_to(key) end })
				grid.asks = true
				list_grid, list_shown = grid, draw(grid, around.thing.name)
				when_there(grid, function()
					current = nil
					noted:wrote("page")
					around.keep()
					next_()
				end)
			end
			--: is_function(show_list, { Function({}, {}) }, {})
			go_to = function(name)
				--: is(name, String)
				token = token + 1
				local mine, before = token, current
				if before and not before.shown:end_typing() then return end
				open_table(name, function(one, why)
					if mine ~= token or is_closed then return end
					if not one then return wrong("“" .. name .. "” can't be opened: " .. why) end
					current, one.grid.asks = one, true
					one.grid.changes:wrote("")
					noted:wrote("page")
					noted:wrote("unsaved")
					around.keep()
				end)
			end
			--: is_function(go_to, { String }, {})
			-- The names that can be gone through, and where the current one is among them.
			local function names_now()
				local out, at = {}, 0
				--: is(out, List(String))
				local now = current
				for _, one in ipairs(listing.tables) do
					local is_it = now ~= nil and now.name == one.name
					if not one.is_hidden or is_it then out[#out + 1] = one.name end
					if is_it then at = #out end
				end
				return out, at
			end
			--: is_function(names_now, {}, { List(String), Number })

			-- Looking again --------------------------------------------------------------------------------

			local function is_typing()
				local is_so = false
				each(function(one) is_so = is_so or one.grid.typed ~= nil or one.grid.changing > 0 end)
				return is_so
			end
			--: is_function(is_typing, {}, { Boolean })
			local function read_again(next_)
				--: is(next_, Function({ Optional(String) }, {}))
				all.list(function(found)
					if is_closed then return end
					if found.is ~= "done" then return next_(results.why(found)) end
					listing = found.value
					local names = {}
					--: is(names, List(String))
					each(function(one) names[#names + 1] = one.name end)
					local function go(i)
						--: is(i, Number)
						local name = names[i]
						local one = name and by_name[name]
						if not name or not one then
							noted:wrote("page")
							return next_(nil)
						end
						one.changed:check(function(checked)
							if checked.is == "done" or checked.is == "stopped" then return go(i + 1) end
							if one.changed:count() > 0 then return next_("The changes in “" .. name .. "” no longer fit the file: " .. results.why(checked)) end
							-- It has other columns now, or isn't there anymore.
							local fields = { grid = one.grid:out() } --: is(fields, Map(String, json.Json))
							by_name[name], kept[name] = nil, { is = "object", fields = fields }
							if current ~= one then return go(i + 1) end
							for _, each_ in ipairs(listing.tables) do
								if each_.name == name then
									go_to(name)
									return go(i + 1)
								end
							end
							show_list(function() go(i + 1) end)
						end)
					end
					--: is_function(go, { Number }, {})
					go(1)
				end)
			end
			--: is_function(read_again, { Function({ Optional(String) }, {}) }, {})
			-- What is open is read anew, without its changes: they are in the draft now, or not wanted any more.
			local function forget()
				each(function(one) kept[one.name] = { is = "object", fields = { grid = one.grid:out() } } end)
				by_name = {}
			end
			-- The file is another one, and there is a draft.
			local function compare()
				drafts.compare(function(now)
					if is_closed then return end
					if now.is ~= "done" then return wrong("Can't read the file: " .. results.why(now)) end
					if now.value == "base" then return end
					if now.value == "draft" then
						drafts.clear()
						is_behind = false
						return read_again(wrong)
					end
					is_behind = true
					noted:wrote("page")
				end)
			end
			local function looked()
				local own_text = text
				if is_text and own_text then return own_text.looked() end
				if is_closed then return end
				if is_saving then
					looks_again = true
					return
				end
				-- The table would be another one under what is being typed.
				if is_typing() then return tools.wake(looked, tools.now_ms() + RETRY_MS) end
				file.sign(function(now)
					if is_closed then return end
					if now.is ~= "done" then return wrong("The file can't be read anymore: " .. results.why(now)) end
					if now.value == sign then return end
					sign = now.value
					if drafts.text() then return compare() end
					read_again(wrong)
				end)
			end
			--: is_function(looked, {}, {})
			-- The rows are others now, under the same names. is_other_already: that came out before they were seen.
			local is_other_already = false
			encoding.on(function()
				in_utf8.again()
				local own_text, one = text, current
				if not one and not own_text then is_other_already = true end
				if own_text then own_text.recoded() end
				if is_text then return end
				forget()
				if one then go_to(one.name) end
			end, function()
				local own_text = text
				if is_text and own_text then return own_text.unsaved() end
				return count() > 0 or drafts.text() ~= nil
			end)
			-- What other programs have saved can be only in the log beside a database for a while (sqlite.org/wal.html). One of them may write there all the time.
			local is_logged, is_logged_again = false, false
			local function logged()
				if is_closed then return end
				if is_logged then
					is_logged_again = true
					return
				end
				if is_typing() or is_saving then return tools.wake(logged, tools.now_ms() + RETRY_MS) end
				is_logged = true
				read_again(function(why)
					wrong(why)
					tools.wake(function()
						is_logged = false
						if not is_logged_again then return end
						is_logged_again = false
						logged()
					end, tools.now_ms() + LOG_MS)
				end)
			end
			--: is_function(logged, {}, {})
			if kind == "sqlite" then
				local folder_at, name = thing.place_of(around.at())
				if folder_at and name then around.follow(folder_at, name .. "-wal", logged) end
			end

			-- Saving ----------------------------------------------------------------------------------------

			local function settled()
				local tell = told_closed
				if tell and not is_saving then
					told_closed = nil
					tell()
				end
			end
			-- is_all: the whole file is written again, also if nothing was changed in it.
			local function save(is_all)
				--: is(is_all, Optional(Boolean))
				if is_saving then return end
				local is_ready = true
				each(function(one) is_ready = one.shown:end_typing() and is_ready end)
				if not is_ready then return end
				is_saving = true
				local function write()
					-- What is pasted comes into the table after its rows were read.
					if is_typing() then return tools.wake(write, tools.now_ms() + 10) end
					around.note()
					-- With a draft alone there is nothing that the tables would write.
					local function put(next_)
						--: is(next_, Function({ results.Result(Boolean) }, {}))
						local draft = drafts.text()
						if count() > 0 or not draft and not is_all then return changeds.save(opened_ones(), function(result) if result.is == "done" then next_(results.done(true)) else next_(result) end end) end
						drafts.look(function(found)
							if found.is ~= "done" then return next_(found) end
							local replace = found.value.replace
							if not replace then return next_(results.failed("this file is read-only")) end
							local function put_there(whole)
								--: is(whole, results.Result(String))
								if whole.is ~= "done" then return next_(whole) end
								replace(whole.value, function(replaced) if replaced.is == "done" then next_(results.done(true)) else next_(replaced) end end)
							end
							--: is(put_there, results.Told(String))
							if draft then put_there(results.done(draft)) else found.value.read(put_there) end
						end)
					end
					--: is_function(put, { Function({ results.Result(Boolean) }, {}) }, {})
					put(function(result)
						local function finish()
							is_saving = false
							around.note()
							noted:wrote("unsaved")
							if looks_again then
								looks_again = false
								looked()
							end
							settled()
						end
						--: is_function(finish, {}, {})
						if result.is ~= "done" then
							wrong("Not saved: " .. results.why(result))
							if drafts.text() then compare() end
							return finish()
						end
						wrong(nil)
						around.say("Saved")
						file.sign(function(now)
							if now.is == "done" then sign = now.value else sign = "" end
							finish()
						end)
					end)
				end
				--: is_function(write, {}, {})
				write()
			end
			--: is_function(save, { Optional(Boolean) }, {})
			-- As the file would be if this were saved: its content is caught where it would be written.
			local function content(told_content)
				--: is(told_content, results.Told(String))
				local coming = {}
				--: is(coming, List(tables.Changes))
				for _, one in ipairs(opened_ones()) do if one:count() > 0 then coming[#coming + 1] = one:changes() end end
				if #coming == 0 then
					look(function(found) if found.is == "done" then found.value.read(told_content) else told_content(found) end end)
					return
				end
				local caught = nil --: is(caught, Optional(String))
				local copy = tables_of(kind, around.thing.name, function(hear)
					return look(function(found)
						if found.is ~= "done" then return hear(found) end
						local other = found.value
						other.replace = function(bytes, done)
							caught = bytes
							return results.later(tools, done, results.done(other))
						end
						hear(results.done(other))
					end)
				end, around.at)
				local change = copy and copy.change
				if not change then return end
				change(coming, function(result)
					local bytes = caught
					if result.is ~= "done" then return told_content(result) end
					told_content(bytes and results.done(bytes) or results.failed("nothing was written"))
				end)
			end
			--: is_function(content, { results.Told(String) }, {})
			local function save_copy()
				content(function(made)
					if made.is == "done" then encoding.add(around.thing.name, made.value) else wrong("The copy can't be made: " .. results.why(made)) end
				end)
			end
			--: is_function(save_copy, {}, {})
			-- Back to what is in the file.
			local function drop()
				local one = current
				drafts.clear()
				is_behind = false
				forget()
				wrong(nil)
				if one then go_to(one.name) end
				around.keep()
			end
			local tool = { id = "cells", stays = true, says = "Enter: edit cell · Insert: add row · Delete: clear", begin = function()
				is_editing = true
				each(function(one) one.grid:let_change(true) end)
			end, finish = function()
				is_editing = false
				each(function(one)
					one.shown:end_typing()
					one.grid:let_change(false)
				end)
			end, give_up = function()
				local one = current
				if not one or not one.grid.typed then return false end
				one.grid:give_up()
				return true
			end } --: is(tool, way.Tool)
			local function settle(is_ours)
				--: is(is_ours, Boolean)
				if not is_behind then
					for _, one in ipairs(opened_ones()) do if one.others > 0 then one:settle(nil, is_ours) end end
					wrong(nil)
					if is_ours then save() end
					return
				end
				if is_ours then
					drafts.rebase(function(made)
						if made.is ~= "done" then return wrong("Can't read the file: " .. results.why(made)) end
						is_behind = false
						wrong(nil)
						save()
					end)
					return
				end
				drop()
			end
			--: is_function(settle, { Boolean }, {})

			-- As text ------------------------------------------------------------------------------------------

			local function is_blocked()
				local _, others = count()
				return others > 0 or is_behind
			end
			--: is_function(is_blocked, {}, { Boolean })
			local function turned(so)
				--: is(so, Boolean)
				local now, own_text = view, text
				is_text, is_switching, chosen = so, false, so and "text" or "table"
				if now then now.tools = not so and can_write and { tool } or nil end
				if so and own_text then own_text.field:ask() end
				local one = current
				if not so and one then
					one.grid.asks = true
					one.grid.changes:wrote("")
				end
				noted:wrote("page")
				noted:wrote("unsaved")
				around.keep()
			end
			--: is_function(turned, { Boolean }, {})
			-- next_(whether there is a text)
			local function with_text(next_)
				--: is(next_, Function({ Boolean }, {}))
				if text then return next_(true) end
				open_text.open(around, o.coloring, nil, function(opened)
					text = opened
					next_(opened ~= nil)
				end, encoding)
			end
			--: is_function(with_text, { Function({ Boolean }, {}) }, {})
			local function to_text()
				if is_switching or is_saving then return end
				local is_ready = true
				each(function(one) is_ready = one.shown:end_typing() and is_ready end)
				if not is_ready then return end
				if is_typing() then return around.say("Wait until the cells are pasted.") end
				if is_blocked() then return around.say("Choose “Keep mine” or “Keep theirs” first.") end
				is_switching = true
				local function failed(why)
					--: is(why, String)
					is_switching = false
					around.say("Can't show as text: " .. why)
				end
				--: is_function(failed, { String }, {})
				file.look(function(found)
					if found.is ~= "done" then return failed(results.why(found)) end
					local size = found.value.size_bytes
					if size and size > open_text.MOST_BYTES then return failed("the file is too large") end
					found.value.read(function(real)
						if real.is ~= "done" then return failed(results.why(real)) end
						content(function(made)
							if made.is ~= "done" then return failed(results.why(made)) end
							with_text(function(is_there)
								local own_text = text
								if is_closed then return end
								if not is_there or not own_text then return failed("it isn't UTF-8 text") end
								own_text.now(real.value, made.value)
								resumes = { text = own_text.bytes(), file = real.value }
								around.edited(false)
								turned(true)
							end)
						end)
					end)
				end)
			end
			local function to_table()
				local own_text, before = text, resumes
				if is_switching or not own_text then return end
				if not own_text.is_settled() then return around.say("Save, or choose which version to keep, first.") end
				local mine, real = own_text.bytes(), own_text.file_bytes()
				if before and before.text == mine and before.file == real and current then
					turned(false)
					return looked()
				end
				is_switching = true
				local was = drafts.out()
				drafts.set(mine, real)
				local function failed(why)
					--: is(why, String)
					drafts.clear()
					drafts.back(was)
					is_switching = false
					around.say("Can't show as table: " .. why)
				end
				--: is_function(failed, { String }, {})
				-- Tried on its own first, as a text in the middle of being typed often isn't one.
				all.list(function(found)
					if found.is ~= "done" then return failed(results.why(found)) end
					local first = first_of.of(found.value)
					if not first then return failed("it's empty") end
					all.open(first, function(opened)
						if is_closed then return end
						if opened.is ~= "done" then return failed(results.why(opened)) end
						if #opened.value.columns == 0 then return failed("it's empty") end
						forget()
						listing = found.value
						open_table(first, function(one, why)
							if not one then return failed(why) end
							current = one
							wrong(nil)
							file.sign(function(now)
								if now.is == "done" then sign = now.value else sign = "" end
								turned(false)
							end)
						end)
					end)
				end)
			end

			-- What is seen ------------------------------------------------------------------------------------

			local function label(id)
				--: is(id, String)
				if id == "keep_mine" then return "Keep mine" elseif id == "take_theirs" then return "Keep theirs" end
				local one = current
				if not one then return nil end
				local active, about, table_ = one.grid.active, one.grid:about(), one.changed.table
				local name = "“" .. about.column .. "”"
				if id == "first_row_names" and table_.is_first_row_names then return "Use first row as data" end
				if not active then return nil end
				if id == "sort_up" then return "Sort ascending by " .. name elseif id == "sort_down" then return "Sort descending by " .. name
				elseif id == "filter_by" then return "Filter by " .. name .. "…"
				elseif id == "column_number" then return "Treat " .. name .. " as numbers" elseif id == "column_text" then return "Treat " .. name .. " as text" end
				return nil
			end
			--: is_function(label, { String }, { Optional(String) })
			local function top_of()
				local sheet, out, one = around.seen("table", around.thing).table(scale), {}, current
				--: is(out, List(things.Thing))
				local names, at = names_now()
				if one and #names > 1 then
					local source = { count = function() return #names end, key_at = function(i) return names[i] end, index_of = function(key)
						for i, name in ipairs(names) do if name == key then return i, true end end
						return 1, false
					end, name = function(key) return key end } --: is(source, controls.Source)
					out[1] = { kind = "one_of", key = "table", label = "Table", source = source, value = names[at], set = go_to }
				end
				if kind == "csv" then for _, each_ in ipairs(encoding.top(sheet.note)) do out[#out + 1] = each_ end end
				local unsaved, others = count()
				local why = others > 0 and (others == 1 and "Another program has changed one of the rows that you have changed." or "Another program has changed " .. others .. " of the rows that you have changed.") or is_behind and "Another program changed this file. Your changes aren't saved." or trouble
				if why then out[#out + 1] = { kind = "text", key = "trouble", look = sheet.trouble, text = why, live = "alert" } end
				if others > 0 or is_behind then
					local choices_ = {}
					--: is(choices_, List(things.Thing))
					for _, id in ipairs({ "keep_mine", "take_theirs" }) do choices_[#choices_ + 1] = { kind = "button", key = id, look = sheet.choice, text = label(id) or id, press = function() around.run(id, { around.thing }) end } end
					out[#out + 1] = { kind = "group", key = "choices", look = sheet.both, children = choices_ }
				end
				if trouble and encoding.is_other() and unsaved > 0 then
					out[#out + 1] = { kind = "group", key = "utf8", look = sheet.both, children = { { kind = "button", key = "save_as_utf8", look = sheet.choice, text = around.label("save_as_utf8"), press = function() around.run("save_as_utf8", { around.thing }) end } } }
				end
				local lost = {}
				--: is(lost, List(String))
				if unsaved > 0 and not trouble then
					for _, each_ in ipairs(one and one.changed.lost or {}) do lost[#lost + 1] = each_.what end
				end
				if #lost > 0 then out[#out + 1] = { kind = "text", key = "lost", look = sheet.note, text = "Saving removes " .. table.concat(lost, ", ") .. "." } end
				local left_out = one and one.grid:about().left_out or {}
				if #left_out > 0 then out[#out + 1] = { kind = "text", key = "left_out", look = sheet.note, text = "Not shown: " .. table.concat(left_out, ", ") } end
				return out, sheet
			end
			local function page()
				noted:read("page")
				local own_text = text
				if is_text and own_text then return own_text.page(around.seen("text", around.thing).text(scale), {}) end
				local one = current
				if one then one.grid.changes:read("about") end
				local top, sheet = top_of()
				return { title = around.thing.name, look = sheet, top = top, main = { kind = "document", key = "cells", document = one and "table " .. one.name or "list", label = one and one.name or around.thing.name } }
			end
			--: is_function(page, {}, { things.Page })

			-- What can be done ----------------------------------------------------------------------------------

			local function actions()
				local own_text = text
				if is_text and own_text then
					local all_ = own_text.actions()
					all_[#all_ + 1] = { id = "as_table", needs = {}, run = function(_, context)
						to_table()
						context.finish()
					end }
					return all_
				end
				local out, one = {}, current
				--: is(out, List(invoking.Action))
				local function add(id, run)
					--: is(id, String); is(run, Function({}, {}))
					out[#out + 1] = { id = id, needs = {}, run = function(_, context)
						run()
						context.finish()
					end }
				end
				--: is_function(add, { String, Function({}, {}) }, {})
				local unsaved, others = count()
				if kind == "csv" then add("as_text", to_text) end
				if drafts.text() then unsaved = unsaved + 1 end
				if others > 0 or is_behind then
					add("keep_mine", function() settle(true) end)
					add("take_theirs", function() settle(false) end)
				elseif unsaved > 0 and not is_saving then add("save", function() save() end) end
				if kind == "csv" then
					encoding.actions(add)
					if can_write and encoding.is_other() and not is_saving and others == 0 and not is_behind then add("save_as_utf8", function()
						encoding.to_utf8()
						save(true)
					end) end
				end
				if unsaved > 0 and not is_saving then
					if others == 0 and not is_behind then add("discard", function()
						if drafts.text() then return drop() end
						each(function(each_) if each_.changed:count() > 0 then each_.changed:discard("discarding the changes") end end)
						wrong(nil)
					end) end
					if kind ~= "sqlite" then add("save_copy", save_copy) end
				end
				local names, at = names_now()
				if one and #names > 1 then
					add("next_table", function() go_to(names[at % #names + 1] or "") end)
					add("previous_table", function() go_to(names[(at - 2) % #names + 1] or "") end)
					add("show_tables", function() if one.shown:end_typing() then show_list(way.nothing) end end)
				end
				if not one then return out end
				local grid, table_ = one.grid, one.changed.table
				local active = grid.active
				local column = active and table_.columns[active.column]
				if #grid.order > 0 then add("sort_none", function()
					local order = {}
					--: is(order, List(String))
					for _, each_ in ipairs(grid.order) do order[#order + 1] = each_.column end
					for _, id in ipairs(order) do for i, each_ in ipairs(table_.columns) do if each_.id == id then grid:sort(i, nil) end end end
				end) end
				if #grid.conditions > 0 then add("filter_none", function() grid:only({}) end) end
				-- The table with another choice about it.
				local function choose(set)
					--: is(set, Function({ Choice }, {}))
					local choice = choices[one.name] or { has_names = nil, reads = {} } --: is(choice, Choice)
					choices[one.name] = choice
					set(choice)
					one.changed:check(function(checked) if checked.is == "done" then return wrong(nil) end wrong("The table can't be read: " .. results.why(checked)) end)
				end
				--: is_function(choose, { Function({ Choice }, {}) }, {})
				if table_.first_row_as_names then add("first_row_names", function()
					-- Other names are other columns.
					choose(function(choice) choice.has_names, choice.reads = not table_.is_first_row_names, {} end)
				end) end
				if not active or not column then return out end
				local index = active.column
				local function only_also(condition)
					--: is(condition, property.Condition)
					local conditions = {}
					--: is(conditions, List(property.Condition))
					for i, each_ in ipairs(grid.conditions) do conditions[i] = each_ end
					conditions[#conditions + 1] = condition
					grid:only(conditions)
				end
				--: is_function(only_also, { property.Condition }, {})
				add("sort_up", function() grid:sort(index, "up") end)
				add("sort_down", function() grid:sort(index, "down") end)
				local same = grid:same()
				if same then add("filter_same", function() only_also(same) end) end
				out[#out + 1] = { id = "filter_by", needs = { { name = "text", wants = "text" } }, run = function(given, context)
					local text = given.text
					if type(text) == "string" and text ~= "" then
						local number, has = tonumber(text), { is = "text has", name = column.id, text = text }
						--: is(has, property.Condition)
						if number then only_also({ is = "any of", conditions = { has, { is = "number from to", name = column.id, from = number, to = number } } }) else only_also(has) end
					end
					context.finish()
				end }
				add("fit_width", function() grid:wide(index, nil) end)
				if table_.read_column_as then
					local is_number = column.reads == "number"
					add(is_number and "column_text" or "column_number", function() choose(function(choice) choice.reads[column.id] = is_number and "text" or "number" end) end)
				end
				add("copy_cells", function()
					local offered = one.shown:offered(false)
					if offered then
						around.copy(offered)
						around.say("Copied")
					end
				end)
				if not grid.can_change then return out end
				add("paste_cells", function()
					around.copied(function(given) if given then one.shown:take(given) else around.say("The clipboard is empty.") end end)
				end)
				add("edit_cell", function() grid:begin(nil) end)
				if table_.adds then add("add_row", function() grid:add_row() end) end
				if table_.removes then add("remove_rows", function() grid:remove_rows() end) end
				return out
			end
			--: is_function(actions, {}, { List(invoking.Action) })

			local history = { text = "", can = function() return false end, step = function() end } --: is(history, way.History)
			history.can = function(is_forth)
				noted:read("unsaved")
				noted:read("page")
				local own_text = text
				if is_text and own_text then
					history.text = own_text.history.text
					return own_text.history.can(is_forth)
				end
				local one = current
				if not one or not one.changed:can(is_forth) then return false end
				history.text = one.changed:last(is_forth) or ""
				return true
			end
			history.step = function(is_forth)
				local one, own_text = current, text
				if is_text and own_text then return own_text.history.step(is_forth) end
				if not one then return end
				one.grid:give_up()
				local key, column = one.changed:step(is_forth)
				if key then one.grid:go_to(key, column or 1) end
			end
			local function out()
				local tables_out, fields, now = {}, { scale = scale, choices = choices_to(choices) }, current
				--: is(tables_out, Map(String, json.Json)); is(fields, Map(String, json.Json))
				for name, one in pairs(kept) do tables_out[name] = one end
				each(function(one)
					local changed = one.changed:out()
					-- The text has them already.
					tables_out[one.name] = { is = "object", fields = { grid = one.grid:out(), changes = not is_text and changed or NOTHING } }
				end)
				fields.tables, fields.current = { is = "object", fields = tables_out }, now and now.name or false
				local own_text = text
				if is_text and own_text then
					-- What is typed there has to be found again, even if nobody has chosen it.
					fields.as = own_text.unsaved() and "text" or chosen
					return own_text.out(fields)
				end
				local draft = drafts.out()
				if draft then fields.draft = draft end
				fields.as = chosen
				encoding.out(fields)
				return { is = "object", fields = fields }
			end
			--: is_function(out, {}, { json.Json })
			local function begin()
				local made = { page = page, size = function()
					-- By what is seen first: another table is no reason for another window.
					if wide == 0 then
						local now, has_more = current and current.shown or list_shown, #listing.tables > 1
						local w, h = 0, 0
						if now then w, h = now:natural() end
						wide = math.floor(math.max(has_more and USUAL_WIDE or LEAST_WIDE, math.min(MOST_WIDE, w + 2 * AROUND)))
						high = math.floor(math.max(has_more and USUAL_HIGH or LEAST_HIGH, math.min(MOST_HIGH, h + 2 * AROUND + (#top_of() > 0 and TOP or 0) + (#encoding.top(nil) > 0 and TOP_ENCODING or 0))))
					end
					return wide, high
				end, documents = function(name)
					local wanted, now = name:match("^table (.*)$"), list_shown
					local one = wanted and by_name[wanted] or current
					if wanted and one then return one.shown end
					if not now then error("there is no list of tables", 0) end
					return now
				end, point = function(box_of, x, y)
					local now, box = current and current.shown or list_shown, box_of(function(path) return path:find("/grid$") ~= nil end)
					if not now or not box or x < box.x or y < box.y or x >= box.x + box.w or y >= box.y + box.h then return end
					now:end_typing()
					now:point_at(x - box.x, y - box.y)
				end, close = function(tell)
					local own_text = text
					is_closed = true
					if own_text then
						own_text.closing()
						return own_text.close(function()
							told_closed = tell
							settled()
						end)
					end
					told_closed = tell
					settled()
				end, unsaved = function()
					noted:read("unsaved")
					noted:read("page")
					local own_text = text
					if is_text and own_text then return own_text.unsaved() end
					return count() > 0 or drafts.text() ~= nil
				end, says = function()
					noted:read("unsaved")
					noted:read("page")
					local unsaved = count()
					if is_text or drafts.text() then return nil end
					return unsaved > 0 and (unsaved == 1 and "Unsaved changes in 1 row" or "Unsaved changes in " .. unsaved .. " rows") or nil
				end, out = out, actions = actions, label = label, tools = can_write and not is_text and { tool } or nil, history = history, zoom = function(by)
					scale = by and math.max(0.5, math.min(4, scale * by)) or 1
					each(function(one) one.shown:resize(LETTERS * scale) end)
					if list_shown then list_shown:resize(LETTERS * scale) end
					noted:wrote("page")
					around.keep()
				end, places = function()
					local out, now = {}, current
					--: is(out, List(way.Place))
					if is_text or #listing.tables < 2 then return out end
					for _, one in ipairs(listing.tables) do
						if one.is_hidden or now and now.name == one.name then continue end
						out[#out + 1] = { key = one.name, label = one.name, words = kind == "xlsx" and "sheet" or "table", note = kind == "xlsx" and "Sheet" or "Table", go = function() go_to(one.name) end }
					end
					return out
				end, is_paper = true, looked = looked, reload = function(done)
					local own_text = text
					if is_text and own_text then return own_text.reload(done) end
					if drafts.text() then
						compare()
						return done(nil)
					end
					if is_saving or is_typing() then return done("Finish typing first.") end
					read_again(function(why)
						wrong(why)
						done(why)
					end)
				end } --: is(made, way.View)
				view = made
				told(made)
			end
			--: is_function(begin, {}, {})
			-- What can't be read as a table is shown as text, from where one can try again.
			local function begin_as_text(why)
				--: is(why, Optional(String))
				if why then around.log(around.thing.name .. ": " .. why) end
				if kind ~= "csv" then return told(nil) end
				with_text(function(is_there)
					local own_text = text
					if not is_there or not own_text then return told(nil) end
					is_text = true
					own_text.field:ask()
					begin()
				end)
			end
			--: is_function(begin_as_text, { Optional(String) }, {})

			-- The first tables --------------------------------------------------------------------------------------

			local function first_table()
				local wanted, names = own.current, {}
				--: is(names, List(String))
				for _, one in ipairs(listing.tables) do
					if one.name == wanted then return one.name end
					if not one.is_hidden then names[#names + 1] = one.name end
				end
				if #names == 1 then return names[1] end
				if wanted == false or kind == "sqlite" then return nil end
				return first_of.of(listing)
			end
			--: is_function(first_table, {}, { Optional(String) })
			local show_first
			show_first = function()
				local name = first_table()
				if not name then return show_list(begin) end
				open_table(name, function(one, why)
					if is_other_already then
						is_other_already = false
						forget()
						return show_first()
					end
					if not one then
						return begin_as_text(why)
					end
					-- There is no cell to type into.
					if kind == "csv" and #one.grid.table.columns == 0 then return begin_as_text(nil) end
					current, one.grid.asks = one, true
					begin()
					if drafts.text() then compare() end
				end)
			end
			-- All that wasn't saved has to be there before anything is saved again.
			local function open_unsaved(names, i)
				--: is(names, List(String)); is(i, Number)
				local name = names[i]
				if not name then return show_first() end
				open_table(name, function(one, why)
					if not one then wrong("The unsaved changes in “" .. name .. "” can't be shown: " .. why) end
					open_unsaved(names, i + 1)
				end)
			end
			--: is_function(open_unsaved, { List(String), Number }, {})
			file.look(function(found)
				if found.is ~= "done" then return told(nil) end
				if kind == "csv" and (chosen or drafts.text() == nil and o.view_of(SEPARATORS[ending_of(around.thing.name)] == "\t" and "tsv" or "csv")) == "text" then
					can_write = found.value.replace ~= nil
					return begin_as_text(nil)
				end
				can_write = found.value.replace ~= nil
				file.sign(function(now)
					if now.is == "done" then sign = now.value else sign = "" end
					all.list(function(names)
						if names.is ~= "done" then
							return begin_as_text(results.why(names))
						end
						listing = names.value
						local unsaved = {}
						--: is(unsaved, List(String))
						for name, one in pairs(kept) do
							if next(fields_in(fields_in(one).changes)) ~= nil then unsaved[#unsaved + 1] = name end
						end
						table.sort(unsaved)
						open_unsaved(unsaved, 1)
					end)
				end)
			end)
		end)
	end
	local own = { id = "table", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
