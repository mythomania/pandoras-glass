-- Shows one row of the list of installed software (packages.installed_software_rows) as a page: what it is, what its package manager says of it, and links to where its files and
-- settings are, to its running processes and to the software that needs it. The row becomes Markdown, which the Way for documents displays, as a character card does.
--
--   installed_software(of) -> a Way. of: id: of the Way. shows: the type of the rows. kind: the list's (pdog.list_sorting), for the labels of its parts
--     document: pdog.viewers.document's Way. running_at: the address of the list of running programs
--     open(at, name): shows what is at an address. at_of_path(path) -> the address of a file or folder of this computer
--     read_icon(path, side, told): told(the picture of an icon's file, at most `side` pixels), or told(nil)
--
-- A link of the page is "?path=" and a path, or "?row=" and the address of a row of a list, both percent-encoded: neither is a file seen from the page.
local arranging = require("pdog.list_sorting")
local json = require("web.json")
local percent = require("web.percent_encoding")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local thing = require("pdog.resource")
local values = require("web.json_validation")
local way = require("pdog.viewer")

--: local Json = json.Json
--: Of = {
--:   id = String,
--:   shows = String,
--:   kind = arranging.Kind,
--:   document = way.Viewer,
--:   running_at = String,
--:   open = Function({ String, String }, {}),
--:   at_of_path = Function({ String }, { String }),
--:   read_icon = Function({ String, Number, Function({ Optional(pixel_images.PixelImage) }, {}) }, {}),
--: }
--: is_data_type(Of)

local PATH, ROW = "?path=", "?row="
local GONE = "no longer installed"
-- The parts of the first table, in this order; the others have sections of their own.
local FACTS = { "version", "source", "package", "size_bytes", "installed", "installed_as", "origin" } --: is(FACTS, List(String))
local AS = { requested = "Requested", dependency = "Dependency", unknown = "Not recorded" } --: is(AS, Map(String, String))
local RESTARTS = { program = "a restart of the app", session = "a new login", computer = "a restart of the computer" } --: is(RESTARTS, Map(String, String))

-- The values of a row's properties by name, texts as they are; a name that comes several times has its values joined by ", ", the last first (a row names its
-- first source last).
local function named_of(row)
	--: is(row, Json)
	--: returns(Map(String, OneOf(String, Number)), Set(String))
	local named, times = {}, {} --: is(named, Map(String, OneOf(String, Number))); is(times, Set(String))
	if type(row) ~= "table" or row.discriminator ~= "object" then return named, times end
	for _, one in ipairs(values.is_list(row.fields.properties) and values.expect_items(row.fields.properties) or {}) do
		local own = type(one) == "table" and one.discriminator == "object" and one.fields or nil
		local called = own and own.name
		if not own or type(called) ~= "string" then continue end
		local text, number, time, is_so = own.text, own.number, own.unix_seconds, own.is_true
		local before = named[called]
		if own.discriminator == "text" and type(text) == "string" then named[called] = type(before) == "string" and text .. ", " .. before or text
		elseif own.discriminator == "number" and type(number) == "number" then named[called] = number
		elseif own.discriminator == "time" and type(time) == "number" then named[called], times[called] = time, true
		elseif own.discriminator == "yes or no" and type(is_so) == "boolean" then named[called] = is_so and "yes" or "no" end
	end
	return named, times
end

-- Markdown's own signs in a text that is none.
local function plain(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[\\`*_{}%[%]<>#|~]", "\\%0"):gsub("%s+", " "))
end
local function link(label, kind, to)
	--: is(label, String); is(kind, String); is(to, String)
	--: returns(String)
	return "[" .. plain(label) .. "](" .. kind .. to:gsub("[^%w/._~-]", function(one) return ("%%%02X"):format(one:byte() or 0) end) .. ")"
end

-- The texts of each record of a list field of a row.
local function records_of(row_fields, field_name)
	--: is(row_fields, Map(String, Json)); is(field_name, String)
	--: returns(List(Map(String, Json)))
	local records = {} --: is(records, List(Map(String, Json)))
	local list = row_fields[field_name]
	for _, one in ipairs(values.is_list(list) and values.expect_items(list) or {}) do
		if type(one) == "table" and one.discriminator == "object" then records[#records + 1] = one.fields else error("not a record of " .. field_name, 0) end
	end
	return records
end

local function describe_change(label, requirements, field_name)
	--: is(label, String); is(requirements, Map(String, Json)); is(field_name, String)
	--: returns(String)
	local requirement = requirements[field_name]
	if type(requirement) ~= "table" or requirement.discriminator ~= "object" then return "- " .. label .. ": not through this package manager" end
	local fields = requirement.fields
	local parts = {} --: is(parts, List(String))
	local declaration, restart = fields.edited_declaration_name, fields.needed_restart
	if fields.needs_administrator_rights == true then parts[#parts + 1] = "administrator rights" end
	if type(declaration) == "string" then parts[#parts + 1] = "an edit of " .. plain(declaration) end
	if type(restart) == "string" then parts[#parts + 1] = RESTARTS[restart] or restart end
	return "- " .. label .. ": " .. (#parts > 0 and "needs " .. table.concat(parts, ", ") or "needs nothing")
end

-- The page of a row, as Markdown.
local function write(of, written, name, row, list_at)
	--: is(of, Of); is(written, Optional(arranging.PropertyFormatter)); is(name, String); is(row, Json); is(list_at, String)
	--: returns(String)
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
		--: returns()
		if #lines == 0 then return end
		out[#out + 1], out[#out + 2], out[#out + 3] = "", "## " .. title, ""
		for _, line in ipairs(lines) do out[#out + 1] = line end
	end
	local row_fields = type(row) == "table" and row.discriminator == "object" and row.fields or {} --: is(row_fields, Map(String, Json))
	local function link_rows(field_name, key_name, name_name, at)
		--: is(field_name, String); is(key_name, String); is(name_name, String); is(at, String)
		--: returns(List(String))
		local lines = {} --: is(lines, List(String))
		for _, record in ipairs(records_of(row_fields, field_name)) do
			local key, called = record[key_name], record[name_name]
			if type(key) == "string" and type(called) == "string" then lines[#lines + 1] = "- " .. link(called, ROW, at .. "/list/" .. percent.encode_resource_address_part(key)) end
		end
		return lines
	end
	local files, settings = {}, {} --: is(files, List(String)); is(settings, List(String))
	local paths, kept = row_fields.installed_file_paths, named.settings
	for _, path in ipairs(values.is_list(paths) and values.expect_items(paths) or {}) do
		if type(path) == "string" then files[#files + 1] = "- " .. link(path, PATH, path) end
	end
	if type(kept) == "string" then settings[1] = "- " .. link(kept, PATH, kept) .. (named.settings_guessed == "yes" and " (found by name)" or "") end
	section("Files", files)
	section("Settings", settings)
	section("Running", link_rows("running_processes", "process_row_key", "running_process_name", of.running_at))
	section("Needed by", link_rows("dependent_software", "software_row_key", "software_name", list_at))
	section("Needs", link_rows("required_software", "software_row_key", "software_name", list_at))
	local changes = {} --: is(changes, List(String))
	local requirements = row_fields.software_change_requirements
	if type(requirements) == "table" and requirements.discriminator == "object" then
		changes = { describe_change("Install", requirements.fields, "installation_requirement"), describe_change("Update", requirements.fields, "update_requirement"),
			describe_change("Remove", requirements.fields, "removal_requirement") }
	else
		-- A row of a list, or a package manager that says nothing.
		changes = {}
	end
	section("Changes", changes)
	return table.concat(out, "\n") .. "\n"
end

return function(of)
	--: is(of, Of)
	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local reach, at = around.resource_client, around.get_address()
		local list_at = thing.split_entry_address(at)
		if not list_at then return told(nil) end
		local text, is_gone, is_closed = "", false, false --: is(text, String)
		-- The row as the list has it now.
		local function look(done)
			--: is(done, Function({}, {}))
			--: returns()
			reach.find_resource(at, function(found)
				if is_closed then return end
				local row = found.discriminator == "done" and found.value.value or nil
				local fields = type(row) == "table" and row.discriminator == "object" and row.fields or nil
				local name = fields and fields.name
				if row ~= nil and fields then text, is_gone = write(of, around.written, type(name) == "string" and name or around.resource.name, row, list_at), false
				else text, is_gone = "", true end
				done()
			end)
		end
		local function follow_link(address)
			--: is(address, String)
			--: returns()
			local path, row = address:match("^%?path=(.*)$"), address:match("^%?row=(.*)$")
			if path then
				local decoded = percent.decode(path)
				of.open(of.at_of_path(decoded), decoded:match("[^/]+$") or decoded)
			elseif row then
				local row_at = percent.decode(row)
				reach.find_resource(row_at, function(found)
					if is_closed then return end
					local value = found.discriminator == "done" and found.value.value or nil
					local fields = type(value) == "table" and value.discriminator == "object" and value.fields or nil
					local name = fields and fields.name
					if not fields then return around.show_message("No longer there.") end
					of.open(row_at, type(name) == "string" and name or row_at)
				end)
			else
				local follow = around.follow_link
				if follow then follow(address) end
			end
		end
		look(function()
			if is_gone then
				around.refuse("Can't open “" .. around.resource.name .. "”: " .. GONE .. ".")
				return told(nil)
			end
			local function part_of(one)
				--: is(one, thing.Resource)
				--: returns(thing.Resource)
				return { address = one.address, versioned_address = one.versioned_address, type_name = one.type_name, name = one.name .. ".md", value = {}, can = {} }
			end
			local function hear_text(hear)
				--: is(hear, results.ResultCallback(String))
				--: returns()
				hear(results.success(text))
			end
			local derived = { is_draft = false, is_derived = true, tried_background = around.tried_background, timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, resource = part_of(around.resource), viewed_part = part_of(around.viewed_part), saved_state = around.saved_state, resource_client = around.resource_client, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
				log = around.log, show_message = around.show_message, begins = function(hear) hear(results.success(text:sub(1, way.BEGINS))) end, read = hear_text, read_again = function(hear) look(function() hear_text(hear) end) end,
				replace = function(_, hear) hear(results.failed("Installed software can't be edited here.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, get_address = around.get_address, follow = around.follow, follow_link = follow_link, add = around.add, put_in_trash = around.put_in_trash, get_theme = around.get_theme, small = around.small, small_again = around.small_again,
				did = around.did, on_state_changed = around.on_state_changed, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.ViewerContext)
			of.document.open(derived, function(view)
				if not view then return told(nil) end
				local close = view.close
				view.get_status_message = function() return is_gone and "No longer installed" or nil end
				view.close = function(done)
					is_closed = true
					close(done)
				end
				told(view)
			end)
		end)
	end

	-- The icon that the row names, for the list.
	local function small(_, _, side, told, of_thing)
		--: is(side, Number); is(told, Function({ Optional(way.Thumbnail) }, {})); is(of_thing, way.ThumbnailRequest)
		--: returns()
		local icon = nil --: is(icon, Optional(String))
		local properties = of_thing.viewed_part.value.properties
		for _, one in ipairs(properties ~= nil and values.is_list(properties) and values.expect_items(properties) or {}) do
			local own = type(one) == "table" and one.discriminator == "object" and one.fields or nil
			local text = own and own.name == "icon" and own.text
			if type(text) == "string" then icon = text end
		end
		if not icon then return told(nil) end
		of.read_icon(icon, side, function(image)
			if not image then return told(nil) end
			told({ count = nil, table = nil, create_renderer = nil, picture = image, text = nil, is_shaped = true, way = nil })
		end)
	end
	local own = { keeps_small = nil, on_demand_options = nil, id = of.id, supported_type_name = of.shows, open = open, create_thumbnail = small } --: is(own, way.Viewer)
	return own
end
