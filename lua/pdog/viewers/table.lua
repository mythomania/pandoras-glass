-- Shows files with rows and columns: spreadsheets, CSV files and SQLite databases. A file can have several tables. The view shows one of them, or the list.
--
--   table({ tools, open_database, path_of, coloring, view_of }) -> a Way
--     open_database(path): linux.system's, for SQLite; nil: databases aren't supported. path_of(at): pdog.disk's. coloring: as for open_text.open
--     view_of("csv" or "tsv"): "table" or "text", as set by the user; nil: as a table
-- Changes are kept separately (tables.table_edits) until they're saved, for all tables of the file in one step.
-- A CSV file can also be shown as text (pdog.open_text). Unsaved changes are transferred: those in the table are applied to the text, and the table reads a changed text instead of the file (pdog.draft_file). How the user wants a table to be read is stored with the window.
local changeds = require("tables.table_edits")
local changes = require("object_store.change_tracking")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local csv = require("tables.csv")
local drafted = require("pdog.draft_file")
local encoded = require("pdog.transcoded_text_file")
local encoded_file = require("pdog.encoded_file")
local file_at = require("pdog.resource_file")
local files = require("files.file")
local first_of = require("tables.table_preview")
local grid_actions = require("pdog.grid_actions")
local grid_choosers = require("pdog.grid_choosers")
local grid_shown = require("ui.grid_view")
local grids = require("ui.grid")
local invoking = require("actions.action")
local places = require("actions.new_item_location")
local json = require("web.json")
local listed = require("tables.table_names")
local open_text = require("pdog.open_text")
local property = require("search.property")
local results = require("results")
local shown = require("ui.window_renderer")
local sqlite = require("tables.sqlite")
local tables = require("tables.table")
local text_files = require("pdog.text_files")
local thing = require("pdog.resource")
local things = require("ui.page_description")
local values = require("web.json_validation")
local way = require("pdog.viewer")
local xlsx = require("tables.xlsx")
local zips = require("files.formats.zip")
local json_codec_types = require("web.json_codec_types")

--: Options = { tools = zips.ZipFormatDependencies, open_database = Optional(Function({ String }, { sqlite.DatabaseClient })), create_database_copy_with_edits = Optional(CreateDatabaseCopyWithEdits), path_of = Function({ String }, { Optional(String) }), coloring = open_text.Coloring, view_of = Function({ String }, { Optional(String) }) }
--: is_data_type(Options)
-- create_database_copy_with_edits(database_path, table_edits, on_copy_read): the bytes of a database file with what the database
-- holds now and these changes. The file itself isn't changed.
--: CreateDatabaseCopyWithEdits = Function({ String, List(tables.TableChanges), results.ResultCallback(String) }, {})
--: DatabaseCopyWithEditsDependency = { create_database_copy_with_edits = Optional(CreateDatabaseCopyWithEdits) }
--: is_data_type(DatabaseCopyWithEditsDependency); extends(Options, DatabaseCopyWithEditsDependency)
--: One = { name = String, changed = changeds.Changed, grid = grids.Grid, shown = grid_shown.GridView, choosers = Function({}, { List(choosers.Chooser) }) }
-- How the user wants a table to be read, where the file doesn't specify it. reads: "number" or "text", by column id
--: Choice = { has_names = Optional(Boolean), reads = Map(String, String) }
--: extends(grid_shown.GridView, shown.DocumentView)
--: extends(file_at.Look, csv.GetCurrentFile)

local WORKBOOKS = { xlsx = true, xlsm = true, xltx = true, xltm = true } --: is(WORKBOOKS, Set(String))
-- The separators for file extensions that determine them.
local SEPARATORS = { csv = "", tsv = "\t", tab = "\t" } --: is(SEPARATORS, Map(String, String))
-- Logical pixels. USUAL: the minimum for a file with several tables. TOP: the space above the cells. TOP_ENCODING: the space for choosing an encoding
local LEAST_WIDE, USUAL_WIDE, MOST_WIDE, LEAST_HIGH, USUAL_HIGH, MOST_HIGH, AROUND, TOP, TOP_ENCODING = 320, 720, 1000, 240, 480, 680, 14, 40, 60
local LETTERS = 14
-- WAIT_MS: how long a window waits for the first rows. SMALL_MS: the time limit for a preview. RETRY_MS: how often to check whether the user has stopped typing.
-- LOG_MS: the minimum interval for reading a database again while others write to it.
local WAIT_MS, SMALL_MS, RETRY_MS, LOG_MS = 1000, 4000, 300, 1000
-- The number of lines of a text preview, where small tables can't be drawn.
local LINES = 6
local NOTHING = { discriminator = "null" } --: is(NOTHING, json.Json)

-- The fields of an object, or nothing for other values.
local function fields_in(value)
	--: is(value, Optional(json.Json))
	--: returns(Map(String, json.Json))
	if type(value) == "table" then if value.discriminator == "object" then return value.fields else return {} end end
	return {}
end

local function ending_of(name)
	--: is(name, String)
	--: returns(String)
	return (name:match("%.(%w+)$") or ""):lower()
end

local function kind_of(name, begins, language)
	--: is(name, String); is(begins, String); is(language, Optional(String))
	--: returns(Optional(String))
	local ending = ending_of(name)
	if WORKBOOKS[ending] and begins:sub(1, 2) == "PK" then return "xlsx" end
	if SEPARATORS[ending] and text_files.recognized(begins, language, way.BEGINS) then return "csv" end
	if begins:sub(1, 16) == "SQLite format 3\0" then return "sqlite" end
	return nil
end

-- The beginning of a file as if that were all of it.
local function first_part(tools, content)
	--: is(tools, results.EventLoop); is(content, String)
	--: returns(file_at.Look)
	local file = { is_same_as = function() return false end, size_bytes = #content, changed_at_unix_seconds = nil, version = nil, is_program = nil, unpacked_bytes_before_start = nil, data_losses_on_change = {}, read = function(told) return results.deliver_later(tools, told, results.success(content)) end, read_part = function(range, told)
		return results.deliver_later(tools, told, results.success(content:sub(range.from_byte + 1, range.from_byte + range.byte_count)))
	end, replace = nil } --: is(file, files.File)
	return function(told)
		--: is(told, results.ResultCallback(files.File))
		return results.deliver_later(tools, told, results.success(file))
	end
end

-- The same tables, read with the user's choices.
local function with_choices(tools, inner, choices)
	--: is(tools, results.EventLoop); is(inner, tables.Tables); is(choices, Map(String, Choice))
	--: returns(tables.Tables)
	return { list = inner.list, change = inner.change, preview_data_losses = inner.preview_data_losses, add_table = inner.add_table, open = function(name, told)
		--: is(name, String); is(told, results.ResultCallback(tables.Table))
		local steps, choice = results.create_operation_sequence(), choices[name]
		steps.set_current_operation(inner.open(name, function(opened)
			if opened.discriminator ~= "done" or not choice then return told(opened) end
			local ids = {}
			--: is(ids, List(String))
			for id in pairs(choice.reads) do ids[#ids + 1] = id end
			table.sort(ids)
			local function read(table_, i)
				--: is(table_, tables.Table); is(i, Number)
				--: returns()
				local id, read_as, is_there = ids[i], table_.read_column_as, false
				if not id or not read_as then return told(results.success(table_)) end
				for _, column in ipairs(table_.columns) do is_there = is_there or column.id == id end
				if not is_there then return read(table_, i + 1) end
				steps.set_current_operation(read_as(id, choice.reads[id] == "number" and "number" or nil, function(again)
					if again.discriminator ~= "done" then return told(again) end
					read(again.value, i + 1)
				end))
			end
			local has_names, name_it = choice.has_names, opened.value.first_row_as_names
			if has_names == nil or not name_it or has_names == opened.value.is_first_row_names then return read(opened.value, 1) end
			steps.set_current_operation(name_it(has_names, function(again)
				if again.discriminator ~= "done" then return told(again) end
				read(again.value, 1)
			end))
		end))
		return steps.operation
	end }
end

local function choices_from(saved)
	--: is(saved, Optional(json.Json))
	--: returns(Map(String, Choice))
	local out = {}
	--: is(out, Map(String, Choice))
	if saved == nil then return out end
	pcall(function()
		for name, one in pairs(values.expect_fields(saved)) do
			local f = values.expect_fields(one)
			local has_names, choice = f.has_names, { has_names = nil, reads = {} }
			--: is(choice, Choice)
			if type(has_names) == "boolean" then choice.has_names = has_names end
			for id, as in pairs(values.expect_fields(f.reads)) do choice.reads[id] = values.expect_text(as) end
			out[name] = choice
		end
	end)
	return out
end
local function choices_to(choices)
	--: is(choices, Map(String, Choice))
	--: returns(json.Json)
	local out = {}
	--: is(out, Map(String, json.Json))
	for name, one in pairs(choices) do
		local reads, fields = {}, {}
		--: is(reads, Map(String, json.Json)); is(fields, Map(String, json.Json))
		for id, as in pairs(one.reads) do reads[id] = as end
		fields.reads = { discriminator = "object", fields = reads }
		local has_names = one.has_names
		if has_names ~= nil then fields.has_names = has_names end
		out[name] = { discriminator = "object", fields = fields }
	end
	return { discriminator = "object", fields = out }
end

return function(data_loss_json_codec, file_byte_range_codec, o)
	--: is(data_loss_json_codec, json_codec_types.DataLossJsonCodec)
	--: is(file_byte_range_codec, json_codec_types.FileByteRangeCodec); is(o, Options)
	local tools = o.tools

	-- at(): the current address of the file. nil: this kind isn't supported here
	local function tables_of(kind, name, look, at)
		--: is(kind, String); is(name, String); is(look, file_at.Look); is(at, Function({}, { String }))
		--: returns(Optional(tables.Tables))
		if kind == "xlsx" then return xlsx.tables({ dependencies = tools, get_current_file = look }) end
		if kind == "csv" then
			local separator = SEPARATORS[ending_of(name)]
			return csv.file(tools, look, { name = name:match("^(.+)%.[^.]*$") or name, separator = separator ~= "" and separator or nil, has_names = nil })
		end
		local begin, path = o.open_database, o.path_of(at())
		if not begin or not path then return nil end
		local asking = begin(path)
		return sqlite.tables({ event_loop = tools, database_client = { ask = function(lane, statements, steps, fail, next_)
			-- The file may have been moved or renamed meanwhile.
			local now = o.path_of(at())
			if now and now ~= path then path, asking = now, begin(now) end
			asking.ask(lane, statements, steps, fail, next_)
		end } })
	end

	local function small(begins, _, _, told, of)
		--: is(begins, String); is(told, Function({ Optional(way.Thumbnail) }, {})); is(of, way.ThumbnailRequest)
		--: returns()
		local kind = kind_of(of.name, begins, o.coloring.language)
		if not kind then return told(nil) end
		local function at()
			--: returns(String)
			return of.at
		end
		local file = file_at.new(data_loss_json_codec, file_byte_range_codec, { reach = of.reach, types = of.types, shows = "files.file.File", at = at })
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
			if read.discriminator ~= "done" then return told(nil) end
			local first = read.value
			first.read_rows({ conditions = {}, order = {}, row_position = { discriminator = "first" }, count = LINES }, function(rows)
				local lines = {}
				--: is(lines, List(String))
				if rows.discriminator == "done" then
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
		tools.schedule(function()
			if is_over then return end
			is_over = true
			running.cancel()
			told(nil)
		end, tools.now_ms() + SMALL_MS)
	end

	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		around.begins(function(begins)
			local kind = begins.discriminator == "done" and kind_of(around.resource.name, begins.value, o.coloring.language) or nil
			if not kind then return told(nil) end
			local file = file_at.new(data_loss_json_codec, file_byte_range_codec, { reach = around.resource_client, types = around.types, shows = "files.file.File", at = around.get_address })
			local own = fields_in(around.saved_state)
			local encoding = encoded.new({ around = around, language = o.coloring.language, saved = own })
			local in_utf8 = encoded_file.new({ tools = tools, look = file.look, encoding = encoding, begins = begins.discriminator == "done" and begins.value or "" })
			if kind == "csv" then file.look = in_utf8.look end
			local drafts = drafted.new({ tools = tools, look = file.look, field = around.kept:get_text_field("draft", { text = "", is_multiline = true, is_editable = false, now_ms = tools.now_ms }) })
			local look = kind == "csv" and drafts.look or file.look
			local inner = tables_of(kind, around.resource.name, look, around.get_address)
			if not inner then return told(nil) end
			local choices, scale, noted = choices_from(own.choices), 1, changes.create_change_log()
			if type(own.scale) == "number" then scale = own.scale end
			local all = with_choices(tools, inner, choices)
			-- by_name: the open tables. kept: saved state of tables that haven't been opened yet. current: the visible table; nil: the list is visible
			local by_name, kept, listing, current, list_shown, list_grid = {}, {}, { tables = {}, active_table_name = nil }, nil, nil, nil
			--: is(by_name, Map(String, One)); is(kept, Map(String, json.Json)); is(listing, tables.Listing); is(current, Optional(One)); is(list_shown, Optional(grid_shown.GridView)); is(list_grid, Optional(grids.Grid))
			for name, one in pairs(fields_in(own.tables)) do kept[name] = one end
			-- sign: identifies the displayed version of the file. trouble: why saving or reading failed
			local sign, trouble, can_write, is_editing, is_saving, looks_again, token, is_closed = "", nil, true, false, false, false, 0, false
			--: is(sign, String); is(trouble, Optional(String)); is(looks_again, Boolean); is(token, Number)
			local told_closed = nil --: is(told_closed, Optional(Function({}, {})))
			drafts.back(own.draft)
			-- is_behind: another program has changed the file since the draft was made. text: created when first needed. is_text: the text is visible
			-- resumes: the text and the file when the table was left. If they're unchanged on return, the table keeps its own changes and undo steps
			local is_behind, text, is_text, is_switching, resumes = false, nil, false, false, nil
			--: is(is_behind, Boolean); is(text, Optional(open_text.Text)); is(is_text, Boolean); is(is_switching, Boolean); is(resumes, Optional({ text = String, file = String }))
			local view = nil --: is(view, Optional(way.View))
			-- "table" or "text", if the user has selected it for this window
			local chosen = nil --: is(chosen, Optional(String))
			for _, one in ipairs({ "text", "table" }) do if own.as == one then chosen = one end end
			local last_said, wide, high = "", 0, 0 --: is(last_said, String)

			local function each(run)
				--: is(run, Function({ One }, {}))
				--: returns()
				local names = {}
				--: is(names, List(String))
				for name in pairs(by_name) do names[#names + 1] = name end
				table.sort(names)
				for _, name in ipairs(names) do
					local one = by_name[name]
					if one then run(one) end
				end
			end
			local function opened_ones()
				--: returns(List(changeds.Changed))
				local out = {}
				--: is(out, List(changeds.Changed))
				each(function(one) out[#out + 1] = one.changed end)
				return out
			end
			-- The number of rows with unsaved changes, and how many of these were also changed by others.
			local function count()
				--: returns(Number, Number)
				local unsaved, others = 0, 0
				for _, one in ipairs(opened_ones()) do unsaved, others = unsaved + one:count(), others + one.conflict_count end
				return unsaved, others
			end
			local function wrong(why)
				--: is(why, Optional(String))
				--: returns()
				trouble = why
				noted:record_change("page")
			end
			local function heard(one, what)
				--: is(one, One); is(what, changeds.TableEditsChange)
				--: returns()
				one.grid:handle_table_change(what)
				noted:record_change("unsaved")
				around.on_state_changed()
				local unsaved, others = count()
				local now = ("%d %d %d"):format(unsaved > 0 and 1 or 0, others, #one.changed.data_losses)
				if now ~= last_said then
					last_said = now
					noted:record_change("page")
				end
			end

			local function draw(grid, name)
				--: is(grid, grids.Grid); is(name, String)
				--: returns(grid_shown.GridView)
				return grid_shown.new(grid, { user_preferences = around.person, ui_state = around.kept, accessible_name = name, text_size_px = LETTERS * scale, get_colors = function() return around.get_theme("table", around.resource).cells end })
			end
			-- Calls next_ when the first rows are loaded, or after WAIT_MS.
			local function when_there(grid, next_)
				--: is(grid, grids.Grid); is(next_, Function({}, {}))
				--: returns()
				local is_told = false
				local function go()
					--: returns()
					if is_told then return end
					is_told = true
					next_()
				end
				grid:set_view_size(MOST_HIGH / 20, MOST_WIDE / 8)
				grid:run_when_ready(function()
					grid:activate_first_visible_cell()
					go()
				end)
				tools.schedule(go, tools.now_ms() + WAIT_MS)
			end

			local function open_table(name, next_)
				--: is(name, String); is(next_, Function({ Optional(One), String }, {}))
				--: returns()
				local known = by_name[name]
				if known then return next_(known, "") end
				all.open(name, function(opened)
					if is_closed then return end
					if opened.discriminator ~= "done" then return next_(nil, results.error_message_from_result(opened)) end
					local already = by_name[name]
					if already then return next_(already, "") end
					local was = fields_in(kept[name])
					local one = nil --: is(one, Optional(One))
					local changed = changeds.new({ event_loop = tools, tables = all, table = opened.value, saved_state = was.changes, on_table_edits_changed = function(what)
						local now = one
						if now then heard(now, what) end
					end })
					local key = around.key("edit")
					local grid = grids.new({ event_loop = tools, table = changed.table, table_writer = can_write and changed:create_table_editor() or nil, saved_state = was.grid, show_message = around.show_message,
						read_only_message = "View only. " .. (key and "Press " .. key .. " to edit." or "Choose “" .. around.label("edit") .. "” to edit.") })
					local new = { name = name, changed = changed, grid = grid, shown = draw(grid, name), choosers = grid_choosers.new(grid, around) } --: is(new, One)
					one, by_name[name], kept[name] = new, new, nil
					grid:set_editable(is_editing)
					local function ready()
						--: returns()
						when_there(grid, function() next_(new, "") end)
					end
					if changed:count() == 0 then return ready() end
					-- The file may have changed since these changes were made.
					changed:check_for_conflicts(function() ready() end)
				end)
			end

			local go_to
			local function show_list(next_)
				--: is(next_, Function({}, {}))
				--: returns()
				local grid = grids.new({ event_loop = tools, table = listed.table(tools, listing, around.resource.name), open_cell = function(key) go_to(key) end })
				grid.is_focus_requested = true
				list_grid, list_shown = grid, draw(grid, around.resource.name)
				when_there(grid, function()
					current = nil
					noted:record_change("page")
					around.on_state_changed()
					next_()
				end)
			end
			go_to = function(name)
				--: is(name, String)
				--: returns()
				token = token + 1
				local mine, before = token, current
				if before and not before.shown:finish_cell_edit() then return end
				open_table(name, function(one, why)
					if mine ~= token or is_closed then return end
					if not one then return wrong("Can't open “" .. name .. "”: " .. why) end
					current, one.grid.is_focus_requested = one, true
					one.grid.changes:record_change("")
					noted:record_change("page")
					noted:record_change("unsaved")
					around.on_state_changed()
				end)
			end
			-- The tables to step through, and the position of the current one.
			local function names_now()
				--: returns(List(String), Number)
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

			-- Changes by others --------------------------------------------------------------------------------

			local function is_typing()
				--: returns(Boolean)
				local is_so = false
				each(function(one) is_so = is_so or one.grid.edited_cell ~= nil or one.grid.pending_change_count > 0 end)
				return is_so
			end
			local function read_again(next_)
				--: is(next_, Function({ Optional(String) }, {}))
				--: returns()
				all.list(function(found)
					if is_closed then return end
					if found.discriminator ~= "done" then return next_(results.error_message_from_result(found)) end
					listing = found.value
					local names = {}
					--: is(names, List(String))
					each(function(one) names[#names + 1] = one.name end)
					local function go(i)
						--: is(i, Number)
						--: returns()
						local name = names[i]
						local one = name and by_name[name]
						if not name or not one then
							noted:record_change("page")
							return next_(nil)
						end
						one.changed:check_for_conflicts(function(checked)
							if checked.discriminator == "done" or checked.discriminator == "stopped" then return go(i + 1) end
							if one.changed:count() > 0 then return next_("The changes in “" .. name .. "” no longer apply: " .. results.error_message_from_result(checked)) end
							-- Its columns have changed, or it no longer exists.
							local fields = { grid = one.grid:serialize_state() } --: is(fields, Map(String, json.Json))
							by_name[name], kept[name] = nil, { discriminator = "object", fields = fields }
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
					go(1)
				end)
			end
			-- Reads the open tables again without their changes, because these are in the draft now, or were discarded.
			local function forget()
				each(function(one) kept[one.name] = { discriminator = "object", fields = { grid = one.grid:serialize_state() } } end)
				by_name = {}
			end
			-- The file has changed, and there is a draft.
			local function compare()
				drafts.compare(function(now)
					if is_closed then return end
					if now.discriminator ~= "done" then return wrong("Can't read the file: " .. results.error_message_from_result(now)) end
					if now.value == "base" then return end
					if now.value == "draft" then
						drafts.clear()
						is_behind = false
						return read_again(wrong)
					end
					is_behind = true
					noted:record_change("page")
				end)
			end
			local function looked()
				--: returns()
				local own_text = text
				if is_text and own_text then return own_text.looked() end
				if is_closed then return end
				if is_saving then
					looks_again = true
					return
				end
				-- Don't replace the table while the user is typing in it.
				if is_typing() then return tools.schedule(looked, tools.now_ms() + RETRY_MS) end
				file.sign(function(now)
					if is_closed then return end
					if now.discriminator ~= "done" then return wrong("Can't read the file: " .. results.error_message_from_result(now)) end
					if now.value == sign then return end
					sign = now.value
					if drafts.text() then return compare() end
					read_again(wrong)
				end)
			end
			-- Another encoding means other rows under the same names. is_other_already: this was found out before any were shown.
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
			-- Changes by other programs can stay in the log file next to a database for a while (sqlite.org/wal.html). A program may write there continuously.
			local is_logged, is_logged_again = false, false
			local function logged()
				--: returns()
				if is_closed then return end
				if is_logged then
					is_logged_again = true
					return
				end
				if is_typing() or is_saving then return tools.schedule(logged, tools.now_ms() + RETRY_MS) end
				is_logged = true
				read_again(function(why)
					wrong(why)
					tools.schedule(function()
						is_logged = false
						if not is_logged_again then return end
						is_logged_again = false
						logged()
					end, tools.now_ms() + LOG_MS)
				end)
			end
			if kind == "sqlite" then
				local folder_at, name = thing.split_entry_address(around.get_address())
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
				--: returns()
				if is_saving then return end
				local is_ready = true
				each(function(one) is_ready = one.shown:finish_cell_edit() and is_ready end)
				if not is_ready then return end
				is_saving = true
				local function write()
					--: returns()
					-- Pasted cells are only added after the table's rows were read.
					if is_typing() then return tools.schedule(write, tools.now_ms() + 10) end
					around.note()
					-- If there's only a draft, the tables have nothing to write.
					local function put(next_)
						--: is(next_, Function({ results.Result(Boolean) }, {}))
						--: returns()
						local draft = drafts.text()
						if count() > 0 or not draft and not is_all then
							changeds.save(opened_ones(), function(result) if result.discriminator == "done" then next_(results.success(true)) else next_(result) end end)
							return
						end
						drafts.look(function(found)
							if found.discriminator ~= "done" then return next_(found) end
							local replace = found.value.replace
							if not replace then return next_(results.failed("this file is read-only")) end
							local function put_there(whole)
								--: is(whole, results.Result(String))
								if whole.discriminator ~= "done" then return next_(whole) end
								replace(whole.value, function(replaced) if replaced.discriminator == "done" then next_(results.success(true)) else next_(replaced) end end)
							end
							--: is(put_there, results.ResultCallback(String))
							if draft then put_there(results.success(draft)) else found.value.read(put_there) end
						end)
					end
					put(function(result)
						local function finish()
							--: returns()
							is_saving = false
							around.note()
							noted:record_change("unsaved")
							if looks_again then
								looks_again = false
								looked()
							end
							settled()
						end
						if result.discriminator ~= "done" then
							wrong("Not saved: " .. results.error_message_from_result(result))
							if drafts.text() then compare() end
							return finish()
						end
						wrong(nil)
						around.show_message("Saved")
						file.sign(function(now)
							if now.discriminator == "done" then sign = now.value else sign = "" end
							finish()
						end)
					end)
				end
				write()
			end
			-- The content that saving would write: it's captured instead of being written.
			local function content(told_content)
				--: is(told_content, results.ResultCallback(String))
				--: returns()
				local coming = {}
				--: is(coming, List(tables.TableChanges))
				for _, one in ipairs(opened_ones()) do if one:count() > 0 then coming[#coming + 1] = one:changes() end end
				if #coming == 0 then
					look(function(found) if found.discriminator == "done" then found.value.read(told_content) else told_content(found) end end)
					return
				end
				local caught = nil --: is(caught, Optional(String))
				if kind == "sqlite" then
					local create_copy, database_path = o.create_database_copy_with_edits, o.path_of(around.get_address())
					if not create_copy or not database_path then return told_content(results.failed("databases can't be copied with unsaved changes here")) end
					return create_copy(database_path, coming, told_content)
				end
				local copy = tables_of(kind, around.resource.name, function(hear)
					return look(function(found)
						if found.discriminator ~= "done" then return hear(found) end
						local other = found.value
						other.replace = function(bytes, done)
							caught = bytes
							return results.deliver_later(tools, done, results.success(other))
						end
						hear(results.success(other))
					end)
				end, around.get_address)
				local change = copy and copy.change
				if not change then return told_content(results.failed("this file is read-only")) end
				change(coming, function(result)
					local bytes = caught
					if result.discriminator ~= "done" then return told_content(result) end
					told_content(bytes and results.success(bytes) or results.failed("nothing was written"))
				end)
			end
			-- The window goes on with another file, which has all changes.
			local is_taken = false
			local location_parameter = places.create_parameter(function() return around.resource.name end)
			local function save_as(given, context)
				--: is(given, invoking.ActionArguments); is(context, invoking.ActionContext)
				--: returns()
				local location, invalid_location_reason = places.location_from_json(given.to)
				local go_on = around.save_as
				if not location or not go_on then
					wrong("Not saved: " .. (invalid_location_reason or "this window can't save a copy."))
					return context.finish()
				end
				go_on({ location_parameter = location_parameter, action_arguments = given, chosen_location = location, create_new_item_content = function(_, on_created)
					content(function(made)
						if made.discriminator == "done" then return on_created(encoding.bytes(made.value), "") end
						on_created(nil, results.error_message_from_result(made))
					end)
				end }, function(now) is_taken = now end, context.finish)
			end
			-- Discards all changes.
			local function drop()
				local one = current
				drafts.clear()
				is_behind = false
				forget()
				wrong(nil)
				if one then go_to(one.name) end
				around.on_state_changed()
			end
			local tool = { id = "cells", is_active_after_undo = true, usage_hint = "Enter: edit cell · Insert: add row · Delete: clear", activate = function()
				is_editing = true
				each(function(one) one.grid:set_editable(true) end)
			end, finish = function()
				is_editing = false
				each(function(one)
					one.shown:finish_cell_edit()
					one.grid:set_editable(false)
				end)
			end, cancel_current_operation = function()
				local one = current
				if not one or not one.grid.edited_cell then return false end
				one.grid:cancel_cell_edit()
				return true
			end } --: is(tool, way.Tool)
			local function settle(is_ours)
				--: is(is_ours, Boolean)
				--: returns()
				if not is_behind then
					for _, one in ipairs(opened_ones()) do if one.conflict_count > 0 then one:resolve_conflicts(nil, is_ours) end end
					wrong(nil)
					if is_ours then save() end
					return
				end
				if is_ours then
					drafts.rebase(function(made)
						if made.discriminator ~= "done" then return wrong("Can't read the file: " .. results.error_message_from_result(made)) end
						is_behind = false
						wrong(nil)
						save()
					end)
					return
				end
				drop()
			end

			-- As text ------------------------------------------------------------------------------------------

			local function is_blocked()
				--: returns(Boolean)
				local _, others = count()
				return others > 0 or is_behind
			end
			local function turned(so)
				--: is(so, Boolean)
				--: returns()
				if not so then around.edited(false) end
				local now, own_text = view, text
				is_text, is_switching, chosen = so, false, so and "text" or "table"
				if now then if so then now.tools = own_text and own_text.tools else now.tools = can_write and { tool } or nil end end
				if so and own_text then own_text.field:request_focus() end
				local one = current
				if not so and one then
					one.grid.is_focus_requested = true
					one.grid.changes:record_change("")
				end
				noted:record_change("page")
				noted:record_change("unsaved")
				around.on_state_changed()
			end
			-- next_(whether the text is available)
			local function with_text(next_)
				--: is(next_, Function({ Boolean }, {}))
				--: returns()
				if text then return next_(true) end
				open_text.open(around, o.coloring, nil, function(opened)
					text = opened
					next_(opened ~= nil)
				end, encoding)
			end
			local function to_text()
				if is_switching or is_saving then return end
				local is_ready = true
				each(function(one) is_ready = one.shown:finish_cell_edit() and is_ready end)
				if not is_ready then return end
				if is_typing() then return around.show_message("Wait until the cells are pasted.") end
				if is_blocked() then return around.show_message("Choose “Keep my version” or “Load the version on disk” first.") end
				is_switching = true
				local function failed(why)
					--: is(why, String)
					--: returns()
					is_switching = false
					around.show_message("Can't show as text: " .. why)
				end
				file.look(function(found)
					if found.discriminator ~= "done" then return failed(results.error_message_from_result(found)) end
					local size = found.value.size_bytes
					if size and size > open_text.MOST_BYTES then return failed("the file is too large") end
					found.value.read(function(real)
						if real.discriminator ~= "done" then return failed(results.error_message_from_result(real)) end
						content(function(made)
							if made.discriminator ~= "done" then return failed(results.error_message_from_result(made)) end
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
				if not own_text.is_settled() then return around.show_message("Save or choose a version first.") end
				local mine, real = own_text.bytes(), own_text.file_bytes()
				if before and before.text == mine and before.file == real and current then
					turned(false)
					return looked()
				end
				is_switching = true
				local back = drafts.set(mine, real)
				local function failed(why)
					--: is(why, String)
					--: returns()
					back()
					is_switching = false
					around.show_message("Can't show as table: " .. why)
				end
				-- Test it separately first, because a text is often invalid while it's being edited.
				all.list(function(found)
					if found.discriminator ~= "done" then return failed(results.error_message_from_result(found)) end
					local first = first_of.find_default_table_name(found.value)
					if not first then return failed("it's empty") end
					all.open(first, function(opened)
						if is_closed then return end
						if opened.discriminator ~= "done" then return failed(results.error_message_from_result(opened)) end
						if #opened.value.columns == 0 then return failed("it's empty") end
						forget()
						listing = found.value
						open_table(first, function(one, why)
							if not one then return failed(why) end
							current = one
							wrong(nil)
							file.sign(function(now)
								if now.discriminator == "done" then sign = now.value else sign = "" end
								turned(false)
							end)
						end)
					end)
				end)
			end

			-- The page ------------------------------------------------------------------------------------

			local function label(id)
				--: is(id, String)
				--: returns(Optional(String))
				if id == "keep_mine" then return "Keep my version" elseif id == "take_theirs" then return "Load the version on disk" end
				local one = current
				if not one then return nil end
				local about, table_ = one.grid:get_status(), one.changed.table
				local name = "“" .. about.column_label .. "”"
				if id == "first_row_names" and table_.is_first_row_names then return "Use first row as data" end
				if one.grid.active_cell then if id == "column_number" then return "Treat " .. name .. " as numbers" elseif id == "column_text" then return "Treat " .. name .. " as text" end end
				return grid_actions.label(id, one.grid)
			end
			local function top_of()
				local sheet, out, one = around.get_theme("table", around.resource).table(scale), {}, current
				--: is(out, List(things.PageElement))
				local names, at = names_now()
				if one and #names > 1 then
					local source = { count_items = function() return #names end, find_key_at = function(i) return names[i] end, find_index_of = function(key)
						for i, name in ipairs(names) do if name == key then return i, true end end
						return 1, false
					end, get_name = function(key) return key end } --: is(source, controls.ItemSource)
					out[1] = { discriminator = "one_of", key = "table", accessible_name = "Table", item_source = source, selected_key = names[at], set_selected_key = go_to }
				end
				if kind == "csv" then for _, each_ in ipairs(encoding.top(sheet.note)) do out[#out + 1] = each_ end end
				local unsaved, others = count()
				local why = others > 0 and (others == 1 and "Another app changed 1 of the rows you changed." or "Another app changed " .. others .. " of the rows you changed.") or is_behind and "Another app changed this file. Your changes aren't saved." or trouble
				if why then out[#out + 1] = { discriminator = "text", key = "trouble", style_rule = sheet.trouble, text = why, live_region_politeness = "alert" } end
				if others > 0 or is_behind then
					local choices_ = {}
					--: is(choices_, List(things.PageElement))
					for _, id in ipairs({ "keep_mine", "take_theirs" }) do choices_[#choices_ + 1] = { discriminator = "button", key = id, style_rule = sheet.choice, text = label(id) or id, press = function() around.run(id, { around.resource }) end } end
					out[#out + 1] = { discriminator = "group", key = "choices", style_rule = sheet.both, children = choices_ }
				end
				if trouble and encoding.is_other() and unsaved > 0 then
					out[#out + 1] = { discriminator = "group", key = "utf8", style_rule = sheet.both, children = { { discriminator = "button", key = "save_as_utf8", style_rule = sheet.choice, text = around.label("save_as_utf8"), press = function() around.run("save_as_utf8", { around.resource }) end } } }
				end
				local lost = {}
				--: is(lost, List(String))
				if unsaved > 0 and not trouble then
					for _, each_ in ipairs(one and one.changed.data_losses or {}) do lost[#lost + 1] = each_.lost_item_description end
				end
				if #lost > 0 then out[#out + 1] = { discriminator = "text", key = "lost", style_rule = sheet.note, text = "Saving removes " .. table.concat(lost, ", ") .. "." } end
				local left_out = one and one.grid:get_status().omitted_content_labels or {}
				if #left_out > 0 then out[#out + 1] = { discriminator = "text", key = "left_out", style_rule = sheet.note, text = "Not shown: " .. table.concat(left_out, ", ") } end
				return out, sheet
			end
			local function page()
				--: returns(things.Page)
				noted:record_read("page")
				local own_text = text
				if is_text and own_text then return own_text.page(around.get_theme("text", around.resource).text(scale), {}) end
				local one = current
				if one then one.grid.changes:record_read("about") end
				local top, sheet = top_of()
				return { title = around.resource.name, style_sheet = sheet, header_elements = top, main_element = { discriminator = "document", key = "cells", document_name = one and "table " .. one.name or "list", accessible_name = one and one.name or around.resource.name } }
			end

			-- Actions ----------------------------------------------------------------------------------

			local function actions()
				--: returns(List(invoking.Action))
				local own_text = text
				if is_text and own_text then
					local all_ = own_text.actions()
					all_[#all_ + 1] = { id = "as_table", required_parameters = {}, run = function(_, context)
						to_table()
						context.finish()
					end }
					return all_
				end
				local out, one = {}, current
				--: is(out, List(invoking.Action))
				local function add(id, run)
					--: is(id, String); is(run, Function({}, {}))
					--: returns()
					out[#out + 1] = { id = id, required_parameters = {}, run = function(_, context)
						run()
						context.finish()
					end }
				end
				local unsaved, others = count()
				if kind == "csv" then add("as_text", to_text) end
				if drafts.text() then unsaved = unsaved + 1 end
				if others > 0 or is_behind then
					add("keep_mine", function() settle(true) end)
					add("take_theirs", function() settle(false) end)
				elseif unsaved > 0 and not is_saving then add("save", function() save() end) end
				if kind ~= "sqlite" and around.save_as and not is_saving then
					out[#out + 1] = { id = "save_as", required_parameters = { location_parameter }, run = save_as }
				end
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
				end
				local names, at = names_now()
				if #names > 1 then
					-- Also from the list of tables (at = 0), to the first and the last one: the same keys are the window's next and previous tab, which would get them
					-- there, and then one key would do two different things within one file.
					add("next_table", function() go_to(names[at % #names + 1] or "") end)
					add("previous_table", function() go_to(names[(math.max(at, 1) - 2) % #names + 1] or "") end)
					if one then add("show_tables", function() if one.shown:finish_cell_edit() then show_list(way.do_nothing) end end) end
				end
				if not one then return out end
				local grid, table_ = one.grid, one.changed.table
				local active = grid.active_cell
				local column = active and table_.columns[active.column]
				grid_actions.add_grid_actions(out, grid, one.shown, around)
				-- Reads the table again with a different choice.
				local function choose(set)
					--: is(set, Function({ Choice }, {}))
					--: returns()
					local choice = choices[one.name] or { has_names = nil, reads = {} } --: is(choice, Choice)
					choices[one.name] = choice
					set(choice)
					one.changed:check_for_conflicts(function(checked) if checked.discriminator == "done" then return wrong(nil) end wrong("Can't read the table: " .. results.error_message_from_result(checked)) end)
				end
				if table_.first_row_as_names then add("first_row_names", function()
					-- The column ids change with the names.
					choose(function(choice) choice.has_names, choice.reads = not table_.is_first_row_names, {} end)
				end) end
				if not active or not column then return out end
				if table_.read_column_as then
					local is_number = column.interpreted_type == "number"
					add(is_number and "column_text" or "column_number", function() choose(function(choice) choice.reads[column.id] = is_number and "text" or "number" end) end)
				end
				return out
			end

			local history = { text = "", can = function() return false end, step = function() return false end } --: is(history, way.History)
			history.can = function(is_forth)
				noted:record_read("unsaved")
				noted:record_read("page")
				local own_text = text
				if is_text and own_text then
					history.text = own_text.history.text
					return own_text.history.can(is_forth)
				end
				local one = current
				if not one or not one.changed:can(is_forth) then return false end
				history.text = one.changed:find_step_name(is_forth) or ""
				return true
			end
			history.step = function(is_forth)
				local one, own_text = current, text
				if is_text and own_text then return own_text.history.step(is_forth) end
				if not one then return false end
				one.grid:cancel_cell_edit()
				local key, column = one.changed:undo_or_redo(is_forth)
				if key then one.grid:activate_cell(key, column or 1) end
				return true
			end
			local function out()
				--: returns(json.Json)
				local tables_out, fields, now = {}, { scale = scale, choices = choices_to(choices) }, current
				--: is(tables_out, Map(String, json.Json)); is(fields, Map(String, json.Json))
				for name, one in pairs(kept) do tables_out[name] = one end
				each(function(one)
					local changed = one.changed:serialize_state()
					-- The text already includes the changes.
					tables_out[one.name] = { discriminator = "object", fields = { grid = one.grid:serialize_state(), changes = not is_text and not is_taken and changed or NOTHING } }
				end)
				fields.tables, fields.current = { discriminator = "object", fields = tables_out }, now and now.name or false
				local own_text = text
				if is_text and own_text then
					-- Unsaved text has to be restored as text, even if the user hasn't selected that view.
					fields.as = own_text.unsaved() and "text" or chosen
					return own_text.out(fields)
				end
				local draft = drafts.out()
				if draft and not is_taken then fields.draft = draft end
				fields.as = chosen
				encoding.out(fields)
				return { discriminator = "object", fields = fields }
			end
			local function begin()
				--: returns()
				local made = { page = page, size = function()
					-- Based on what is shown first. The window isn't resized when switching tables.
					if wide == 0 then
						local now, has_more = current and current.shown or list_shown, #listing.tables > 1
						local w, h = 0, 0
						if now then w, h = now:compute_content_size() end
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
					if not now or not box or x < box.x or y < box.y or x >= box.x + box.width or y >= box.y + box.height then return end
					now:finish_cell_edit()
					now:select_cell_at_point(x - box.x, y - box.y)
				end, close = function(tell)
					local own_text = text
					is_closed = true
					each(function(one) one.grid:end_cut(nil) end)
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
					noted:record_read("unsaved")
					noted:record_read("page")
					local own_text = text
					if is_text and own_text then return own_text.unsaved() end
					return count() > 0 or drafts.text() ~= nil
				end, given = function()
					local own_text = text
					if is_text and own_text then return own_text.tell_unsaved_text_content() end
					each(function(one) one.shown:finish_cell_edit() end)
					local draft_text = drafts.text()
					if count() == 0 and not draft_text then return nil end
					local edits_by_table = {} --: is(edits_by_table, Map(String, json.Json))
					each(function(one) if one.changed:count() > 0 then edits_by_table[one.name] = one.changed:serialize_state() end end)
					local unsaved_content = { discriminator = "object", fields = { text = draft_text and text_files.digest(draft_text) or "", edits = { discriminator = "object", fields = edits_by_table } } } --: is(unsaved_content, json.Json)
					local media_type = kind == "sqlite" and "application/vnd.sqlite3" or kind == "xlsx" and "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" or "text/csv"
					local told = { name = around.resource.name, type = media_type, unsaved_content_identifier = "table " .. json.serialize_surrogateescape(unsaved_content), write = function(give)
						content(function(made)
							if made.discriminator == "done" then return give(kind == "csv" and encoding.bytes(made.value) or made.value) end
							wrong("Can't copy the unsaved changes: " .. results.error_message_from_result(made))
							give(nil)
						end)
					end } --: is(told, way.Given)
					return told
				end, get_status_message = function()
					noted:record_read("unsaved")
					noted:record_read("page")
					local unsaved = count()
					if is_text or drafts.text() then return nil end
					return unsaved > 0 and (unsaved == 1 and "Unsaved changes in 1 row" or "Unsaved changes in " .. unsaved .. " rows") or nil
				end, serialize_state = out, actions = actions, choosers = function()
					noted:record_read("page")
					local one = current
					return one and not is_text and one.choosers() or {}
				end, text = function()
					local own_text = text
					return is_text and own_text and own_text.field or nil
				end, label = label, tools = is_text and text and text.tools or not is_text and can_write and { tool } or nil, history = history, zoom = function(by)
					scale = by and math.max(0.5, math.min(4, scale * by)) or 1
					each(function(one) one.shown:set_text_size(LETTERS * scale) end)
					if list_shown then list_shown:set_text_size(LETTERS * scale) end
					noted:record_change("page")
					around.on_state_changed()
				end, places = function()
					local out, now = {}, current
					--: is(out, List(way.Place))
					if is_text or #listing.tables < 2 then return out end
					for _, one in ipairs(listing.tables) do
						if one.is_hidden or now and now.name == one.name then continue end
						out[#out + 1] = { key = one.name, label = one.name, words = kind == "xlsx" and "sheet" or "table", note = kind == "xlsx" and "Sheet" or "Table", go = function() go_to(one.name) end }
					end
					return out
				end, is_paper = true, check_for_changes = looked, reload = function(done)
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
				end, shows_as = function() return is_text and "as_text" or "as_table" end, default_of = function(id)
					local value, setting_of = id == "as_table" and "table" or id == "as_text" and "text" or nil, around.view_setting
					local key = SEPARATORS[ending_of(around.resource.name)] == "\t" and "tsv" or "csv"
					local setting = kind == "csv" and setting_of and setting_of(key) or nil
					if not value or not setting then return nil end
					local out = { label = key:upper(), is_now = (setting.value or "table") == value, set = function() setting.set(value ~= "table" and value or nil) end } --: is(out, way.Default)
					return out
				end } --: is(made, way.View)
				view = made
				told(made)
			end
			-- Files that can't be read as a table are shown as text, with an action to try again.
			local function begin_as_text(why)
				--: is(why, Optional(String))
				--: returns()
				if why then around.log(around.resource.name .. ": " .. why) end
				if kind ~= "csv" then return told(nil) end
				with_text(function(is_there)
					local own_text = text
					if not is_there or not own_text then return told(nil) end
					is_text = true
					own_text.field:request_focus()
					begin()
				end)
			end

			-- The first tables --------------------------------------------------------------------------------------

			local function first_table()
				--: returns(Optional(String))
				local wanted, names = own.current, {}
				--: is(names, List(String))
				for _, one in ipairs(listing.tables) do
					if one.name == wanted then return one.name end
					if not one.is_hidden then names[#names + 1] = one.name end
				end
				if #names == 1 then return names[1] end
				if wanted == false or kind == "sqlite" then return nil end
				return first_of.find_default_table_name(listing)
			end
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
					current, one.grid.is_focus_requested = one, true
					begin()
					if drafts.text() then compare() end
				end)
			end
			-- Tables with unsaved changes have to be opened before saving is possible.
			local function open_unsaved(names, i)
				--: is(names, List(String)); is(i, Number)
				--: returns()
				local name = names[i]
				if not name then return show_first() end
				open_table(name, function(one, why)
					if not one then wrong("Can't show the unsaved changes in “" .. name .. "”: " .. why) end
					open_unsaved(names, i + 1)
				end)
			end
			file.look(function(found)
				if found.discriminator ~= "done" then return told(nil) end
				if kind == "csv" and (chosen or drafts.text() == nil and o.view_of(SEPARATORS[ending_of(around.resource.name)] == "\t" and "tsv" or "csv")) == "text" then
					can_write = found.value.replace ~= nil
					return begin_as_text(nil)
				end
				can_write = found.value.replace ~= nil
				file.sign(function(now)
					if now.discriminator == "done" then sign = now.value else sign = "" end
					all.list(function(names)
						if names.discriminator ~= "done" then
							return begin_as_text(results.error_message_from_result(names))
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
	local own = { id = "table", supported_type_name = "files.file.File", open = open, create_thumbnail = small } --: is(own, way.Viewer)
	return own
end
