-- Shows one row of the list of installed software (software.software_rows) as a page: what it is, what its source says of it, and links to where its files and
-- settings are, to its running processes and to the software that needs it. The row becomes Markdown, which the Way for documents displays, as a character card does.
--
--   software(of) -> a Way. of: id: of the Way. shows: the type of the rows. kind: the list's (everything.arranging), for the labels of its parts
--     document: everything.ways.document's Way. running_at: the address of the list of running programs
--     open(at, name): shows what is at an address. at_of_path(path) -> the address of a file or folder of this computer
--     read_icon(path, side, told): told(the picture of an icon's file, at most `side` pixels), or told(nil)
--
-- A link of the page is "?path=" and a path, or "?row=" and the address of a row of a list, both percent-encoded: neither is a file seen from the page.
local arranging = require("everything.arranging")
local json = require("web.json")
local paints = require("draw.paint")
local percent = require("web.percent")
local results = require("results")
local thing = require("everything.thing")
local values = require("web.values")
local way = require("everything.way")

--: local Json = json.Json
--: Of = {
--:   id = String,
--:   shows = String,
--:   kind = arranging.Kind,
--:   document = way.Way,
--:   running_at = String,
--:   open = Function({ String, String }, {}),
--:   at_of_path = Function({ String }, { String }),
--:   read_icon = Function({ String, Number, Function({ Optional(paints.Image) }, {}) }, {}),
--: }

local PATH, ROW = "?path=", "?row="
local GONE = "no longer installed"
-- The parts of the first table, in this order; the others have sections of their own.
local FACTS = { "version", "source", "package", "size_bytes", "installed", "installed_as", "origin" } --: is(FACTS, List(String))
local AS = { requested = "Requested", dependency = "Dependency" } --: is(AS, Map(String, String))
local RESTARTS = { program = "a restart of the app", session = "a new login", computer = "a restart of the computer" } --: is(RESTARTS, Map(String, String))

-- The values of a row's properties by name, texts as they are; a name that comes several times has its values joined by ", ", the last first (a row names its
-- first source last).
local function named_of(row)
	--: is(row, Json)
	local named, times = {}, {} --: is(named, Map(String, OneOf(String, Number))); is(times, Set(String))
	if type(row) ~= "table" or row.is ~= "object" then return named, times end
	for _, one in ipairs(values.is_list(row.fields.properties) and values.items(row.fields.properties) or {}) do
		local own = type(one) == "table" and one.is == "object" and one.fields or nil
		local called = own and own.name
		if not own or type(called) ~= "string" then continue end
		local text, number, time, is_so = own.text, own.number, own.unix_seconds, own.is_so
		local before = named[called]
		if own.is == "text" and type(text) == "string" then named[called] = type(before) == "string" and text .. ", " .. before or text
		elseif own.is == "number" and type(number) == "number" then named[called] = number
		elseif own.is == "time" and type(time) == "number" then named[called], times[called] = time, true
		elseif own.is == "yes or no" and type(is_so) == "boolean" then named[called] = is_so and "yes" or "no" end
	end
	return named, times
end
--: is_function(named_of, { Json }, { Map(String, OneOf(String, Number)), Set(String) })

-- Markdown's own signs in a text that is none.
local function plain(text)
	--: is(text, String)
	return (text:gsub("[\\`*_{}%[%]<>#|~]", "\\%0"):gsub("%s+", " "))
end
--: is_function(plain, { String }, { String })
local function link(label, kind, to)
	--: is(label, String); is(kind, String); is(to, String)
	return "[" .. plain(label) .. "](" .. kind .. to:gsub("[^%w/._~-]", function(one) return ("%%%02X"):format(one:byte() or 0) end) .. ")"
end
--: is_function(link, { String, String, String }, { String })

local function need(label, said)
	--: is(label, String); is(said, Optional(OneOf(String, Number)))
	if type(said) ~= "string" then return nil end
	if said == "no" then return "- " .. label .. ": not through this source" end
	local parts = {} --: is(parts, List(String))
	for word in said:gmatch("[^\t]+") do
		local declaration, restart = word:match("^declaration=(.+)$"), word:match("^restart=(.+)$")
		if word == "privileges" then parts[#parts + 1] = "administrator rights"
		elseif declaration then parts[#parts + 1] = "an edit of " .. plain(declaration)
		elseif restart then parts[#parts + 1] = RESTARTS[restart] or restart end
	end
	return "- " .. label .. ": " .. (#parts > 0 and "needs " .. table.concat(parts, ", ") or "needs nothing")
end
--: is_function(need, { String, Optional(OneOf(String, Number)) }, { Optional(String) })

-- The page of a row, as Markdown.
local function write(of, written, name, row, list_at)
	--: is(of, Of); is(written, Optional(arranging.Written)); is(name, String); is(row, Json); is(list_at, String)
	local named, times = named_of(row)
	local out = { "# " .. plain(name), "" } --: is(out, List(String))
	local note = named.note
	if type(note) == "string" then out[#out + 1], out[#out + 2] = plain(note), "" end
	local parts = {} --: is(parts, Map(String, arranging.Part))
	for _, part in ipairs(of.kind.parts) do parts[part.id] = part end
	out[#out + 1], out[#out + 2] = "| | |", "|---|---|"
	for _, id in ipairs(FACTS) do
		local part, value = parts[id], named[id]
		if not part or value == nil then continue end
		local said = id == "installed_as" and (AS[tostring(value)] or tostring(value)) .. (named.installed_as_guessed == "yes" and " (a guess)" or "") or written and written(times[id] and part.name or id, value) or tostring(value)
		out[#out + 1] = "| " .. part.label .. " | " .. plain(said) .. " |"
	end
	local function section(title, lines)
		--: is(title, String); is(lines, List(String))
		if #lines == 0 then return end
		out[#out + 1], out[#out + 2], out[#out + 3] = "", "## " .. title, ""
		for _, line in ipairs(lines) do out[#out + 1] = line end
	end
	--: is_function(section, { String, List(String) }, {})
	local function rows_of(said, at)
		--: is(said, Optional(OneOf(String, Number))); is(at, String)
		local lines = {} --: is(lines, List(String))
		for line in (type(said) == "string" and said or ""):gmatch("[^\n]+") do
			local key, called = line:match("^([^\t]*)\t(.*)$")
			if key and called then lines[#lines + 1] = "- " .. link(called, ROW, at .. "/list/" .. percent.key(key)) end
		end
		return lines
	end
	--: is_function(rows_of, { Optional(OneOf(String, Number)), String }, { List(String) })
	local files, settings = {}, {} --: is(files, List(String)); is(settings, List(String))
	local paths, kept = named.files, named.settings
	for path in (type(paths) == "string" and paths or ""):gmatch("[^\n]+") do files[#files + 1] = "- " .. link(path, PATH, path) end
	if type(kept) == "string" then settings[1] = "- " .. link(kept, PATH, kept) .. (named.settings_guessed == "yes" and " (found by name)" or "") end
	section("Files", files)
	section("Settings", settings)
	section("Running", rows_of(named.running, of.running_at))
	section("Needed by", rows_of(named.needed_by, list_at))
	section("Needs", rows_of(named.needs, list_at))
	local changes = {} --: is(changes, List(String))
	for _, one in ipairs({ { "Install", named.install }, { "Update", named.update }, { "Remove", named.remove } }) do
		local label, said = one[1], one[2]
		local line = type(label) == "string" and need(label, said) or nil
		if line then changes[#changes + 1] = line end
	end
	section("Changes", changes)
	return table.concat(out, "\n") .. "\n"
end
--: is_function(write, { Of, Optional(arranging.Written), String, Json, String }, { String })

return function(of)
	--: is(of, Of)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local reach, at = around.reach, around.at()
		local list_at = thing.place_of(at)
		if not list_at then return told(nil) end
		local text, is_gone, is_closed = "", false, false --: is(text, String)
		-- The row as the list has it now.
		local function look(done)
			--: is(done, Function({}, {}))
			reach.find(at, function(found)
				if is_closed then return end
				local row = found.is == "done" and found.value.value or nil
				local fields = type(row) == "table" and row.is == "object" and row.fields or nil
				local name = fields and fields.name
				if row ~= nil and fields then text, is_gone = write(of, around.written, type(name) == "string" and name or around.thing.name, row, list_at), false
				else text, is_gone = "", true end
				done()
			end)
		end
		--: is_function(look, { Function({}, {}) }, {})
		local function follow_link(address)
			--: is(address, String)
			local path, row = address:match("^%?path=(.*)$"), address:match("^%?row=(.*)$")
			if path then
				local decoded = percent.decoded(path)
				of.open(of.at_of_path(decoded), decoded:match("[^/]+$") or decoded)
			elseif row then
				local row_at = percent.decoded(row)
				reach.find(row_at, function(found)
					if is_closed then return end
					local value = found.is == "done" and found.value.value or nil
					local fields = type(value) == "table" and value.is == "object" and value.fields or nil
					local name = fields and fields.name
					if not fields then return around.say("No longer there.") end
					of.open(row_at, type(name) == "string" and name or row_at)
				end)
			else
				local follow = around.follow_link
				if follow then follow(address) end
			end
		end
		--: is_function(follow_link, { String }, {})
		look(function()
			if is_gone then
				around.refuse("Can't open “" .. around.thing.name .. "”: " .. GONE .. ".")
				return told(nil)
			end
			local function part_of(one)
				--: is(one, thing.Thing)
				return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".md", value = {}, can = {} }
			end
			--: is_function(part_of, { thing.Thing }, { thing.Thing })
			local function hear_text(hear)
				--: is(hear, results.Told(String))
				hear(results.done(text))
			end
			--: is_function(hear_text, { results.Told(String) }, {})
			local derived = { is_draft = false, is_derived = true, tried_background = around.tried_background, timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = around.saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
				log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = hear_text, read_again = function(hear) look(function() hear_text(hear) end) end,
				replace = function(_, hear) hear(results.failed("Installed software can't be edited here.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, at = around.at, follow = around.follow, follow_link = follow_link, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
				did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
			of.document.open(derived, function(view)
				if not view then return told(nil) end
				local close = view.close
				view.says = function() return is_gone and "No longer installed" or nil end
				view.close = function(done)
					is_closed = true
					close(done)
				end
				told(view)
			end)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})

	-- The icon that the row names, for the list.
	local function small(_, _, side, told, of_thing)
		--: is(side, Number); is(told, Function({ Optional(way.Small) }, {})); is(of_thing, way.SmallOf)
		local icon = nil --: is(icon, Optional(String))
		local properties = of_thing.part.value.properties
		for _, one in ipairs(properties ~= nil and values.is_list(properties) and values.items(properties) or {}) do
			local own = type(one) == "table" and one.is == "object" and one.fields or nil
			local text = own and own.name == "icon" and own.text
			if type(text) == "string" then icon = text end
		end
		if not icon then return told(nil) end
		of.read_icon(icon, side, function(image)
			if not image then return told(nil) end
			told({ count = nil, table = nil, drawn = nil, picture = image, text = nil, is_shaped = true, way = nil })
		end)
	end
	local own = { keeps_small = nil, asked = nil, id = of.id, shows = of.shows, open = open, small = small } --: is(own, way.Way)
	return own
end
