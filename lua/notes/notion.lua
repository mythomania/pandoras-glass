-- The pages of one data source of Notion (https://developers.notion.com, data/net/notion.json), as notes: Notion has no smaller whole of which a list can be had. It's on Notion's servers, so without a network everything is "not now".
--
--   notion.open({ tools, clock, name, connection, data_source_id, poll_ms, unfinished }, told): tells the notebook.Notebook
--     connection: with notion.sign(secret) as net.routes' sign, and notion.HEADERS. unfinished: as in notes.kept
--
-- A page has exactly the properties that the data source has columns for, by their names; a column "Tags" with several values is "tag". Texts, numbers, boxes, dates, choices and addresses can be read and changed. What people, files,
-- relations, formulas and the like say isn't told, and stays. The text is what Notion gives as Markdown (its "v2"); tags of its own in it, such as <callout>, stay as they stand there.
-- A change of the text replaces the text that was read, which Notion itself looks for: if somebody changed something in it meanwhile, nothing happens, and what they added before or after it stays. Of the properties only those are sent that change, but nothing keeps somebody else from changing the same one between looking and writing.
-- Links lead to pages. Notion's Markdown doesn't say which heading is which, so a link to one is told as lost, and can't be made. Not built: files, comments, more than one data source.
-- Nothing of this was tried with Notion itself, only with a stand-in made from its description.
local by_id = require("notes.by_id")
local dates = require("documents.dates")
local day_names = require("notes.day_names")
local days = require("times.days")
local documents = require("documents.document")
local header = require("notes.header")
local http = require("net.http")
local json = require("web.json")
local keepings = require("notes.keeping")
local kept = require("notes.kept")
local markdown = require("documents.markdown")
local notebooks = require("notes.notebook")
local noted = require("notes.markdown")
local outcomes = require("services.outcomes")
local property = require("finding.property")
local results = require("results")
local schema = require("net.schema")
local service = require("services.notion")
local services = require("net.service")
local times = require("services.times")

local M = {}

--: local Running = results.Running
--: local Json = json.Json
--: local Write = keepings.Write
--: Options = { tools = results.Tools, clock = day_names.Clock, name = String, connection = services.Connection, data_source_id = String, poll_ms = Number, unfinished = Optional(kept.Unfinished) }
-- By name: what kind of column it is.
--: Columns = Map(String, String)

M.HEADERS = { { "Notion-Version", "2026-12-01" } } --: is(M.HEADERS, List(http.Header))

local MOST = 100
-- Notion rounds the time of a change to the minute.
local ROUNDED_SECONDS = 120
-- It takes about three requests in a second, and says when it takes the next.
local TRIES = 6
-- The most bytes in one piece of a text; Notion counts 2000 characters.
local PIECE = 1900
local CHANGED, GONE = "it has changed since it was loaded", "it no longer exists"
-- What a page says that Notion told only a part of.
local PARTIAL = "only a part"
local TAG = property.names.tag
local KINDS = { rich_text = "text", select = "text", status = "text", multi_select = "text", url = "text", email = "text", phone_number = "text", number = "number", checkbox = "yes or no", date = "text or time" } --: is(KINDS, Map(String, String))

function M.sign(secret)
	--: is(secret, String)
	return function(request)
		local headers = {}
		--: is(headers, List(http.Header))
		for i, one in ipairs(request.headers) do headers[i] = one end
		headers[#headers + 1] = { "Authorization", "Bearer " .. secret }
		return { method = request.method, target = request.target, headers = headers, body = request.body, silent_ms = request.silent_ms }, nil
	end
end
--: is_function(M.sign, { String }, { Function({ http.Request, List(List(String)) }, { Optional(http.Request), Optional(String) }) })

local function object(fields)
	--: is(fields, schema.Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { schema.Fields }, { Json })
local NOTHING = { is = "null" } --: is(NOTHING, Json)

local function is_day(text)
	--: is(text, String)
	local year, month, day = text:match("^(%d%d%d%d)-(%d%d)-(%d%d)$")
	return year ~= nil and days.is_real({ year = tonumber(year) or 0, month = tonumber(month or "") or 0, day = tonumber(day or "") or 0 })
end
--: is_function(is_day, { String }, { Boolean })
local function called(column)
	--: is(column, String)
	local small = column:lower()
	return (small == "tags" or small == "tag") and TAG or column
end
--: is_function(called, { String }, { String })

local function field(value, name)
	--: is(value, Optional(Json)); is(name, String)
	local fields = schema.fields(value)
	return fields and fields[name]
end
--: is_function(field, { Optional(Json), String }, { Optional(Json) })
local function plain(value)
	--: is(value, Optional(Json))
	local out = {}
	--: is(out, List(String))
	for i, one in ipairs(schema.items(value) or {}) do out[i] = schema.text(field(one, "plain_text")) or "" end
	return table.concat(out)
end
--: is_function(plain, { Optional(Json) }, { String })

-- What one value of a page says, or nothing.
local function said_by(column, value)
	--: is(column, String); is(value, Json)
	local all, name = {}, called(column)
	--: is(all, List(property.Property))
	local kind = schema.text(field(value, "type")) or ""
	local own, text = field(value, kind), nil
	--: is(text, Optional(String))
	if kind == "rich_text" then text = plain(own)
	elseif kind == "select" or kind == "status" then text = schema.text(field(own, "name"))
	elseif kind == "url" or kind == "email" or kind == "phone_number" then text = schema.text(own)
	elseif kind == "multi_select" then
		for _, one in ipairs(schema.items(own) or {}) do all[#all + 1] = { is = "text", name = name, text = schema.text(field(one, "name")) or "" } end
	elseif kind == "number" then
		local number = schema.number(own)
		if number then all[1] = { is = "number", name = name, number = number } end
	elseif kind == "checkbox" then all[1] = { is = "yes or no", name = name, is_so = own == true }
	elseif kind == "date" then
		local start = schema.text(field(own, "start"))
		-- One with an end is a span, which no property is.
		if start and not schema.text(field(own, "end")) then
			local seconds = times.seconds(start)
			if seconds then all[1] = { is = "time", name = name, unix_seconds = seconds } else text = start end
		end
	end
	if text and text ~= "" then all[1] = { is = "text", name = name, text = text } end
	return all
end
--: is_function(said_by, { String, Json }, { List(property.Property) })

local function title_of(page)
	--: is(page, service.Page)
	for _, value in pairs(page.properties) do
		if field(value, "type") == "title" then return (plain(field(value, "title")):gsub("%s*[\r\n]+%s*", " ")) end
	end
	return ""
end
--: is_function(title_of, { service.Page }, { String })
local function content_of(page, text, is_partial)
	--: is(page, service.Page); is(text, String); is(is_partial, Boolean)
	local all = { property.title(title_of(page)) }
	--: is(all, List(property.Property))
	for column, value in pairs(page.properties) do for _, one in ipairs(said_by(column, value)) do all[#all + 1] = one end end
	if is_partial then all[#all + 1] = { is = "yes or no", name = PARTIAL, is_so = true } end
	return header.written(all, text)
end
--: is_function(content_of, { service.Page, String, Boolean }, { String })

-- As Notion wants a text: in pieces that aren't too long, and not in the middle of a letter.
local function rich(text)
	--: is(text, String)
	local items = {}
	--: is(items, List(Json))
	while text ~= "" do
		local stop = math.min(PIECE, #text)
		while stop < #text and (text:byte(stop + 1) or 0) >= 128 and (text:byte(stop + 1) or 0) < 192 do stop = stop - 1 end
		items[#items + 1] = object({ type = "text", text = object({ content = text:sub(1, stop) }) })
		text = text:sub(stop + 1)
	end
	return { is = "list", items = items }
end
--: is_function(rich, { String }, { Json })
-- What a column has to be sent for these; none: it's emptied.
local function value_for(kind, all)
	--: is(kind, String); is(all, List(property.Property))
	local first, value = all[1], NOTHING
	--: is(value, Json)
	if kind == "multi_select" then
		local items = {}
		--: is(items, List(Json))
		for _, one in ipairs(all) do if one.is == "text" then items[#items + 1] = object({ name = one.text }) else return object({ [kind] = NOTHING }) end end
		value = { is = "list", items = items }
	elseif kind == "rich_text" then value = rich(first and first.is == "text" and first.text or "")
	elseif kind == "checkbox" then value = first ~= nil and first.is == "yes or no" and first.is_so
	elseif not first then value = NOTHING
	elseif first.is == "number" then value = first.number
	elseif first.is == "time" then value = object({ start = dates.write(first.unix_seconds) })
	elseif first.is == "yes or no" then value = first.is_so
	elseif kind == "select" or kind == "status" then value = object({ name = first.text })
	elseif kind == "date" then value = object({ start = first.text })
	else value = first.text end
	return object({ [kind] = value })
end
--: is_function(value_for, { String, List(property.Property) }, { Json })

local function key_in(address)
	--: is(address, String)
	if not address:find("^https://[%w%-.]*notion%.%a+/") and not address:find("^/%x+$") then return nil end
	local digits = (address:gsub("%?.*$", "")):match("(%x+)$") or address:gsub("%-", ""):match("(%x+)$")
	return digits and #digits >= 32 and digits:sub(-32):lower() or nil
end
--: is_function(key_in, { String }, { Optional(String) })
local function key_of(id) return (id:gsub("%-", ""):lower()) end
--: is_function(key_of, { String }, { String })

-- <mention url="…">Name</mention>, and what else leads somewhere in one line.
local LEADS = { mention = true, page = true, database = true, folder = true } --: is(LEADS, Set(String))
local tag = { first = "<", read = function(text, at, run)
	local name, more = text:match("^<(%l+)( [^<>]*)>", at)
	local after = at + (name and more and #name + #more + 2 or 0)
	local address = more and (" " .. more):match(' url="([^"]*)"')
	if not name or not LEADS[name] or not more or not address or not run.can_link then return nil end
	local function make(from_byte, to_byte) return { is = "link", from_byte = from_byte, to_byte = to_byte, address = address, title = nil } end
	--: is(make, markdown.Make)
	if more:find("/%s*$") then
		run.mark(make, at, at, after, after)
		run.say(address, at, after, false, "tag")
		return after
	end
	local called_so, closing = text:match("^([^<]*)(</%l+>)", after)
	if not called_so or not closing then return nil end
	local ends = after + #called_so
	run.mark(make, at, after, ends, ends + #closing)
	return ends + #closing
end } --: is(tag, markdown.SpanRule)
local usual_paragraph = markdown.rules.paragraph
-- A page inside of this one stands alone in a line, and isn't HTML that nobody reads.
local page_inside = { read = function(lines, number, inside)
	local line = lines[number]
	local name = line and line.text:match("^<(%l+) [^<>]*url=")
	if not name or not LEADS[name] or not usual_paragraph then return nil end
	return usual_paragraph.read(lines, number, inside)
end, ends_paragraph = function() return false end } --: is(page_inside, markdown.BlockRule)

local OWN = { around = noted.around, guard = function(text)
	return (text:gsub("%[%^", "\\[^"))
end } --: is(OWN, markdown.Own)
local PARTS = noted.parts({ page_inside }, { tag }, OWN, true)

function M.open(options, told)
	--: is(options, Options); is(told, results.Told(notebooks.Notebook))
	local tools, connection = options.tools, options.connection

	-- start(done): asks once. What isn't possible now is tried again some times, as nothing was done then.
	local function ask(steps, is_change, fail, start, next_)
		--: is(steps, results.Steps); is(is_change, Boolean); is(fail, Function({ results.Trouble }, {})); is(start, Function({ Function({ Optional(T), services.Outcome }, {}) }, { Running })); is(next_, Function({ T }, {}))
		local count = 0
		local function try()
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			count = count + 1
			steps.now(start(function(answer, outcome)
				if answer ~= nil then return next_(answer) end
				local after_ms = outcome.is == "not now" and outcome.after_ms or nil
				if after_ms and count < TRIES then return tools.wake(try, tools.now_ms() + math.max(after_ms, 1)) end
				fail(outcomes.trouble(outcome, is_change))
			end))
		end
		--: is_function(try, {}, {})
		try()
	end
	--: is_function(ask, { results.Steps, Boolean, Function({ results.Trouble }, {}), Function({ Function({ Optional(T), services.Outcome }, {}) }, { Running }), Function({ T }, {}) }, {})

	-- As it is now: nil if there is none. text: what Notion gave of it
	local function look_at(steps, key, fail, next_)
		--: is(steps, results.Steps); is(key, String); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Optional(service.Page), String, String }, {}))
		steps.now(service.get_page(connection, { page_id = key }, function(first, outcome)
			if not first and outcome.is == "refused" then return next_(nil, "", "") end
			local function go_on(page)
				--: is(page, service.Page)
				ask(steps, false, fail, function(done) return service.get_markdown(connection, { page_id = key, markdown_version = "v2" }, done) end, function(got) next_(page, content_of(page, got.markdown, got.truncated), got.markdown) end)
			end
			--: is_function(go_on, { service.Page }, {})
			if first then return go_on(first) end
			if outcome.is ~= "not now" then return fail(outcomes.trouble(outcome, false)) end
			ask(steps, false, fail, function(done) return service.get_page(connection, { page_id = key }, done) end, go_on)
		end))
	end
	--: is_function(look_at, { results.Steps, String, Function({ results.Trouble }, {}), Function({ Optional(service.Page), String, String }, {}) }, {})

	local function list(heard)
		--: is(heard, results.Told(List(keepings.Listed)))
		local steps, all = results.steps(), {}
		--: is(all, List(keepings.Listed))
		local function go_on(cursor)
			--: is(cursor, Optional(String))
			ask(steps, false, heard, function(done) return service.list_pages(connection, { data_source_id = options.data_source_id, body = { page_size = MOST, start_cursor = cursor, result_type = "page" } }, done) end, function(answer)
				for _, page in ipairs(answer.results) do
					if page.in_trash then continue end
					local key, edited = key_of(page.id), page.last_edited_time or ""
					local changed_at = times.seconds(edited)
					local version = changed_at and options.clock.now() - changed_at > ROUNDED_SECONDS and edited .. content_of(page, "", false) or ""
					all[#all + 1] = { key = key, is_note = true, version = version, name = nil, read = function(told_)
						local own = results.steps()
						look_at(own, key, told_, function(found, content) if found and not found.in_trash then told_(results.done(content)) else told_(results.failed(GONE)) end end)
						return own.running
					end }
				end
				if answer.has_more and answer.next_cursor then go_on(answer.next_cursor) else heard(results.done(all)) end
			end)
		end
		--: is_function(go_on, { Optional(String) }, {})
		go_on(nil)
		return steps.running
	end
	--: is_function(list, { results.Told(List(keepings.Listed)) }, { Running })

	local steps = results.steps()
	ask(steps, false, told, function(done) return service.get_data_source(connection, { data_source_id = options.data_source_id }, done) end, function(source)
		local columns, title_column = {}, ""
		--: is(columns, Columns)
		-- How the column is called that has a property with this name.
		local column_of = {}
		--: is(column_of, Map(String, String))
		for name, column in pairs(source.properties) do
			columns[name] = column.type
			if column.type == "title" then title_column = name elseif KINDS[column.type] then column_of[called(name)] = name end
		end
		-- What has to be sent so that a page that says `was` says `said`.
		local function changes(was, said)
			--: is(was, List(property.Property)); is(said, List(property.Property))
			local out, of, had = {}, {}, {}
			--: is(out, Map(String, Json)); is(of, Map(String, List(property.Property))); is(had, Map(String, List(property.Property)))
			local function sort(all, into)
				--: is(all, List(property.Property)); is(into, Map(String, List(property.Property)))
				for _, one in ipairs(all) do
					local own = into[one.name] or {}
					own[#own + 1] = one
					into[one.name] = own
				end
			end
			sort(was, had)
			sort(said, of)
			for name, column in pairs(column_of) do
				local before, now = had[name] or {}, of[name] or {}
				if header.written(before, "") ~= header.written(now, "") then out[column] = value_for(columns[column] or "", now) end
			end
			if header.title(was) ~= header.title(said) then out[title_column] = object({ title = rich(header.title(said)) }) end
			return out
		end
		--: is_function(changes, { List(property.Property), List(property.Property) }, { Map(String, Json) })

		local function write(change, heard)
			--: is(change, Write); is(heard, results.Told(keepings.Wrote))
			local own, before, after = results.steps(), change.before, change.after
			-- Told with what Notion made of it.
			local function finish(key)
				--: is(key, String)
				look_at(own, key, function(trouble) heard({ is = "unclear", why = "it was written, but then an error occurred: " .. results.why(trouble) }) end, function(_, content) 					local wrote = { key = key, content = content } --: is(wrote, keepings.Wrote)
					heard(results.done(wrote))
				end)
			end
			--: is_function(finish, { String }, {})
			local said, body_from = header.read(after or "")
			local text = (after or ""):sub(body_from + 1)
			local none = {}
			--: is(none, List(property.Property))
			local key = change.key
			if not key then
				ask(own, true, heard, function(done) return service.add_page(connection, { body = { parent = { type = "data_source_id", data_source_id = options.data_source_id }, properties = changes(none, said), markdown = text, markdown_version = "v2" } }, done) end, function(page) finish(key_of(page.id)) end)
				return own.running
			end
			look_at(own, key, heard, function(page, content, text_there)
				if not page then return heard(results.failed(GONE)) end
				if before and page.in_trash then return heard(results.failed(GONE)) end
				if before and before ~= content then return heard(results.failed(CHANGED)) end
				if not before and not page.in_trash then return heard(results.failed("it already exists")) end
				if not after then return ask(own, true, heard, function(done) return service.change_page(connection, { page_id = key, body = { in_trash = true } }, done) end, function() heard(results.done(keepings.wrote(""))) end) end
				local was = header.read(content)
				for _, one in ipairs(was) do if one.name == PARTIAL then return heard(results.failed("Notion only returned a part of this page, so it can't be changed here")) end end
				local function unclear(trouble)
					--: is(trouble, results.Trouble)
					heard({ is = "unclear", why = "a part of it was written, but then an error occurred: " .. results.why(trouble) })
				end
				local function put_properties(fail)
					--: is(fail, Function({ results.Trouble }, {}))
					local wanted = changes(was, said)
					if next(wanted) == nil then return finish(key) end
					ask(own, true, fail, function(done) return service.change_page(connection, { page_id = key, body = { properties = wanted } }, done) end, function() finish(key) end)
				end
				--: is_function(put_properties, { Function({ results.Trouble }, {}) }, {})
				local function put_text(fail)
					--: is(fail, Function({ results.Trouble }, {}))
					if text == text_there then return put_properties(fail) end
					ask(own, true, fail, function(done)
						-- Where there is nothing yet, there is nothing to look for. If somebody writes there first, both are in it.
						if text_there == "" then return service.change_markdown(connection, { page_id = key, body = { type = "insert_content", markdown_version = "v2", insert_content = { content = text, position = { type = "end" } } } }, done) end
						return service.change_markdown(connection, { page_id = key, body = { type = "update_content", markdown_version = "v2", update_content = { content_updates = { { old_str = text_there, new_str = text } } } } }, done)
					end, function() put_properties(unclear) end)
				end
				--: is_function(put_text, { Function({ results.Trouble }, {}) }, {})
				if page.in_trash then ask(own, true, heard, function(done) return service.change_page(connection, { page_id = key, body = { in_trash = false } }, done) end, function() put_text(unclear) end) else put_text(heard) end
			end)
			return own.running
		end
		--: is_function(write, { Write, results.Told(keepings.Wrote) }, { Running })

		local only_one = { [PARTIAL] = true }
		--: is(only_one, Set(String))
		for name, column in pairs(column_of) do if columns[column] ~= "multi_select" then only_one[name] = true end end
		local keeping = { list = list, write = write, write_all = nil, add_file = nil, is_heard_late = true, follow = function(tell)
			--: is(tell, Function({ Optional(String) }, {}))
			local is_over = false
			local function look()
				if is_over then return end
				tell()
				tools.wake(look, tools.now_ms() + options.poll_ms)
			end
			--: is_function(look, {}, {})
			tools.wake(look, tools.now_ms() + options.poll_ms)
			return { stop = function() is_over = true end }
		end } --: is(keeping, keepings.Keeping)
		local scheme = { written = function(key) return "https://www.notion.so/" .. key end, read = key_in, nothing = nil, title_in = nil } --: is(scheme, by_id.Scheme)
		told(results.done(kept({ tools = tools, name = options.name, keeping = keeping, unfinished = options.unfinished, notation = by_id.notation({ tools = tools, clock = options.clock, scheme = scheme, parts = PARTS, own = OWN, take_tag = nil, headings = nil, has_parts = false, can_have = function(one)
			local column = column_of[one.name]
			local kind = column and KINDS[columns[column] or ""]
			if not column or not kind then return "these pages don't have the column " .. one.name end
			if kind == "text or time" then
				if one.is == "time" then return nil end
				if one.is ~= "text" or not is_day(one.text) then return one.name .. " is a day there, such as \"2026-12-26\", or a time" end
				return nil
			end
			if one.is ~= kind then return ("%s is a %s there"):format(one.name, kind) end
			if one.is == "text" and one.text == "" then return one.name .. " can't be empty there" end
			if one.is == "text" and (columns[column] == "select" or columns[column] == "multi_select" or columns[column] == "status") and one.text:find(",", 1, true) then return "a choice in Notion can't have a comma" end
			return nil
		end, only_one = only_one, always = {}, shows_notes = false, has_days = false, to_dos = false }) })))
	end)
	return steps.running
end
--: is_function(M.open, { Options, results.Told(notebooks.Notebook) }, { results.Running })

return M
