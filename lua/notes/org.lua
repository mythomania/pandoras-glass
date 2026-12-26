-- Notes in files of Org (https://orgmode.org), as Emacs and org-roam have them: each file is a note, and its headings can have ids, tags, properties and dates.
--
--   org.open({ tools, clock, name, folder, unfinished, habits }, told): tells the notebook.Notebook. clock: day_names.clock. What is removed goes to ".trash": Org has no place for that
--     habits: daily_folder: where the notes of days are, "daily" as org-roam has it. daily_name: how they're called, "YYYY-MM-DD" as in day_names.moment.
--       inbox: the file that text is written down in, unless there are notes for days. Nothing in the files says any of that, so nil means these: org.HABITS, with "inbox.org"
-- What it's made of:
--   org.notation({ tools, clock, habits }) -> a Notation
--
-- A note is called as "#+title:" says, or else as its file. One that says it keeps its file when it's renamed, as in org-roam. If notes there have ids, a new one gets one, too, and links lead to that.
-- Tags of a heading are told about the note as well, and only change with the heading. Finishing a task that comes back isn't for here: Org then moves its dates, by rules of its own.
-- What isn't known here, and stays: "attachment:", footnotes, clocks, columns, and the lines at "#+TODO:" that say which words make a task.
local day_names = require("notes.day_names")
local days = require("times.days")
local documents = require("documents.document")
local folders = require("folders.folder")
local hash = require("web.hash")
local in_folder = require("notes.in_folder")
local keepings = require("notes.keeping")
local kept = require("notes.kept")
local notebooks = require("notes.notebook")
local noted = require("notes.markdown")
local org = require("documents.org")
local paths = require("notes.paths")
local property = require("finding.property")
local results = require("results")
local source = require("documents.source")
local tasks = require("tasks.task")

local M = {}

--: local Head = keepings.Head
--: local Index = keepings.Index
--: local Placed = keepings.Placed
--: Habits = { daily_folder = String, daily_name = String, inbox = String }
--: Options = { tools = results.Tools, clock = day_names.Clock, habits = Optional(Habits) }
-- ":NAME: value" or "#+name: value". from_source, to_source: with its end. value_from: where the value begins
--: Line = { name = String, value = String, from_source = Number, to_source = Number, value_from = Number }
--: Drawer = { lines = List(Line), from_source = Number, to_source = Number, end_from = Number }
-- raw: as it's written, without its stars, word, priority and tags. text_to: the end of its line, and planned_to: that of the line with its dates, or the same. put_at: where a drawer would be
--: Headed = { block = documents.TextBlock, level = Number, raw = String, look = org.Headline, from_source = Number, raw_from = Number, text_to = Number, planned_to = Number, put_at = Number, drawer = Optional(Drawer) }
-- put_at: where a drawer would be. keywords_to: behind the last of them
--: Top = { drawer = Optional(Drawer), put_at = Number, keywords = List(Line), keywords_to = Number }

M.HABITS = { daily_folder = "daily", daily_name = "YYYY-MM-DD", inbox = "inbox.org" } --: is(M.HABITS, Habits)

local folded = keepings.folded
-- What Org says about a file in lines of their own; all else is in the drawer of the file.
local KEYWORDS = { author = true, date = true, description = true, subtitle = true, language = true, email = true, category = true } --: is(KEYWORDS, Set(String))
local PRIORITIES = { A = "high", B = "normal", C = "low" } --: is(PRIORITIES, Map(String, tasks.Priority))
local LETTERS = { high = "A", normal = "B", low = "C" } --: is(LETTERS, Map(String, String))
local WEEKDAYS = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local ALIASES = "roam_aliases"

local function break_of(content) return content:find("\r\n", 1, true) and "\r\n" or "\n" end
--: is_function(break_of, { String }, { String })
-- A name and a value of a line that begins there, whose name matches.
local function drawer_at(content, at)
	--: is(content, String); is(at, Number)
	local next_at = content:match("^[ \t]*:[pP][rR][oO][pP][eE][rR][tT][iI][eE][sS]:[ \t]*\r?\n()", at)
	local lines = {}
	--: is(lines, List(Line))
	while next_at do
		local ends = content:match("^[ \t]*:[eE][nN][dD]:[ \t]*()", next_at)
		if ends and content:find("^\r?\n", ends) or ends == #content + 1 then
			local last = content:match("^\r?\n()", ends or 1) or #content + 1
			return { lines = lines, from_source = at - 1, to_source = last - 1, end_from = next_at - 1 }
		end
		local name, value_from, value, after = content:match("^[ \t]*:([^%s:]+):[ \t]*()([^\r\n]*)\r?\n()", next_at)
		if not name or not value_from or not value or not after then return nil end
		lines[#lines + 1] = { name = name:lower(), value = value:match("^(.-)[ \t]*$") or "", from_source = next_at - 1, to_source = after - 1, value_from = value_from - 1 }
		next_at = after
	end
	return nil
end
--: is_function(drawer_at, { String, Number }, { Optional(Drawer) })

local function top_of(content)
	--: is(content, String)
	local at, top = 1, { drawer = nil, put_at = 0, keywords = {}, keywords_to = 0 }
	--: is(top, Top)
	-- Only empty lines and comments can be before the drawer.
	while at <= #content and not top.drawer do
		local next_at = content:match("^[ \t]*\r?\n()", at) or content:match("^[ \t]*#[ \t][^\n]*\n()", at)
		if not next_at then break end
		at = next_at
	end
	local drawer = drawer_at(content, at)
	if drawer then
		top.drawer, top.put_at, top.keywords_to = drawer, drawer.from_source, drawer.to_source
		at = drawer.to_source + 1
	end
	while at <= #content do
		local name, value_from, value, after = content:match("^[ \t]*#%+([%w_%-]+):[ \t]*()([^\r\n]*)\r?\n?()", at)
		if name and value_from and value and after then
			top.keywords[#top.keywords + 1] = { name = name:lower(), value = value:match("^(.-)[ \t]*$") or "", from_source = at - 1, to_source = after - 1, value_from = value_from - 1 }
			at, top.keywords_to = after, after - 1
		else
			local next_at = content:match("^[ \t]*\r?\n()", at) or content:match("^[ \t]*#[ \t][^\n]*\n()", at)
			if not next_at then break end
			at = next_at
		end
	end
	return top
end
--: is_function(top_of, { String }, { Top })

-- Where the first line of a block begins. What is told of its place has the empty lines before it.
local function begin_of(content, at)
	--: is(content, String); is(at, source.BlockPlace)
	return (content:match("^%s*\n()", at.from_source + 1) or at.from_source + 1) - 1
end
--: is_function(begin_of, { String, source.BlockPlace }, { Number })
local function outline_of(read_)
	--: is(read_, keepings.Read)
	local all, content = {}, read_.document.content
	--: is(all, List(Headed))
	for _, block in ipairs(documents.texts(read_.document.blocks)) do
		if block.is ~= "heading" then continue end
		local at = read_.reading.blocks_at[block]
		if not at then continue end
		local from, text_to = noted.line(content, begin_of(content, at))
		local line = content:sub(from + 1, text_to)
		local raw_at = line:match("^%*+[ \t]+()") or 1
		local look = org.look_at(line:sub(raw_at))
		local own = { block = block, level = block.level, raw = line:sub(raw_at + look.from_byte, raw_at + look.to_byte - 1), look = look, from_source = from, raw_from = from + raw_at - 1 + look.from_byte, text_to = text_to, planned_to = text_to, put_at = 0, drawer = nil } --: is(own, Headed)
		local next_at = content:match("^\r?\n()", text_to + 1)
		if next_at and content:find("^[ \t]*%u+:[ \t]*[<%[]", next_at) and (content:find("^[ \t]*DEADLINE:", next_at) or content:find("^[ \t]*SCHEDULED:", next_at) or content:find("^[ \t]*CLOSED:", next_at)) then
			local _, ends = noted.line(content, next_at - 1)
			own.planned_to = ends
			next_at = content:match("^\r?\n()", ends + 1)
		end
		own.put_at = own.planned_to
		if next_at then own.drawer = drawer_at(content, next_at) end
		all[#all + 1] = own
	end
	return all
end
--: is_function(outline_of, { keepings.Read }, { List(Headed) })
local function heading_at(read_, block)
	--: is(read_, keepings.Read); is(block, documents.Block)
	for _, own in ipairs(outline_of(read_)) do if own.block == block then return own end end
	return nil
end
--: is_function(heading_at, { keepings.Read, documents.Block }, { Optional(Headed) })

-- What a line of a drawer says: `"a b" c` are two other names.
local function names_in(value)
	--: is(value, String)
	local all, at = {}, 1
	--: is(all, List(String))
	while at <= #value do
		local quoted, after = value:match('^%s*"([^"]*)"()', at)
		if not quoted or not after then quoted, after = value:match("^%s*([^%s]+)()", at) end
		if not quoted or not after then break end
		all[#all + 1], at = quoted, after
	end
	return all
end
--: is_function(names_in, { String }, { List(String) })
local function properties_of(line)
	--: is(line, Line)
	local all = {}
	--: is(all, List(property.Property))
	if line.name == ALIASES then for _, one in ipairs(names_in(line.value)) do all[#all + 1] = { is = "text", name = notebooks.names.alias, text = one } end
	elseif line.name == "filetags" then for one in line.value:gmatch("[^:%s]+") do all[#all + 1] = property.tag(one) end
	elseif line.value:find("^%-?%d+$") or line.value:find("^%-?%d+%.%d+$") then all[1] = { is = "number", name = line.name, number = tonumber(line.value) or 0 }
	elseif line.value ~= "" then all[1] = { is = "text", name = line.name, text = line.value } end
	return all
end
--: is_function(properties_of, { Line }, { List(property.Property) })
local function said_by(lines)
	--: is(lines, List(Line))
	local all = {}
	--: is(all, List(property.Property))
	for _, line in ipairs(lines) do for _, one in ipairs(properties_of(line)) do all[#all + 1] = one end end
	return all
end
--: is_function(said_by, { List(Line) }, { List(property.Property) })
local function value_of(lines, name)
	--: is(lines, List(Line)); is(name, String)
	for _, line in ipairs(lines) do if line.name == name and line.value ~= "" then return line.value end end
	return nil
end
--: is_function(value_of, { List(Line), String }, { Optional(String) })

local function same(a, b)
	--: is(a, property.Property); is(b, property.Property)
	if a.is == "text" and b.is == "text" then return a.text == b.text elseif a.is == "number" and b.is == "number" then return a.number == b.number else return false end
end
--: is_function(same, { property.Property, property.Property }, { Boolean })
local function is_tag(text) return text:find("^[%w_@#%%\128-\255]+$") ~= nil end
--: is_function(is_tag, { String }, { Boolean })
-- The values that a name has then, in the order that they had; and how that is written, or nil and why.
local function changed(name, before, taken, put)
	--: is(name, String); is(before, List(property.Property)); is(taken, List(property.Property)); is(put, List(property.Property))
	local all, place = {}, nil
	--: is(all, List(property.Property)); is(place, Optional(Number))
	for _, one in ipairs(before) do if one.name == name then all[#all + 1] = one end end
	for _, one in ipairs(taken) do
		if one.name ~= name then continue end
		local found = nil
		--: is(found, Optional(Number))
		for i, own in ipairs(all) do if not found and same(own, one) then found = i end end
		if not found then return nil, "it has no such " .. name end
		table.remove(all, found)
		place = place or found
	end
	for _, one in ipairs(put) do
		if one.name ~= name then continue end
		if one.is == "yes or no" or one.is == "time" then return nil, "properties in Org have to be texts or numbers" end
		table.insert(all, place or #all + 1, one)
		if place then place = place + 1 end
	end
	local texts = {}
	--: is(texts, List(String))
	for i, one in ipairs(all) do
		local text = one.is == "number" and ("%.14g"):format(one.number) or one.is == "text" and one.text or ""
		if text == "" or text:find("[\r\n]") or text:find("^%s") or text:find("%s$") then return nil, "values in Org have to be a single line of text" end
		if name == property.names.tag and not is_tag(text) then return nil, ("%q can't be a tag in Org: tags can only contain letters, digits, _, @, # and %%"):format(text) end
		local is_words = one.is == "text"
		if name == notebooks.names.alias then
			if text:find('"', 1, true) then return nil, "aliases in Org can't contain quotation marks" end
			text = text:find("%s") and '"' .. text .. '"' or text
		elseif is_words and (text:find("^%-?%d+$") or text:find("^%-?%d+%.%d+$")) then return nil, ("Org would read %q as a number, not as text"):format(text) end
		texts[i] = text
	end
	if name == property.names.tag then return #texts > 0 and ":" .. table.concat(texts, ":") .. ":" or "", nil end
	if #texts > 1 and name ~= notebooks.names.alias then return nil, "it can only have one " .. name end
	return table.concat(texts, " "), nil
end
--: is_function(changed, { String, List(property.Property), List(property.Property), List(property.Property) }, { Optional(String), Optional(String) })

-- The content in which the drawer says that. value: "": it doesn't say it any more. indent: before a new one
local function in_drawer(content, drawer, put_at, is_heading, name, value)
	--: is(content, String); is(drawer, Optional(Drawer)); is(put_at, Number); is(is_heading, Boolean); is(name, String); is(value, String)
	local break_ = break_of(content)
	if name == notebooks.names.alias then name = ALIASES end
	if not name:find("^[^%s:]+$") or name ~= name:lower() or name:find("%+$") then return nil, ("%q can't be the name of a property in Org: names have to be a single lowercase word"):format(name) end
	if drawer then
		for _, line in ipairs(drawer.lines) do
			if line.name ~= name then continue end
			if value ~= "" then return content:sub(1, line.value_from) .. value .. content:sub(line.value_from + #line.value + 1), nil end
			-- An empty drawer goes with it.
			if #drawer.lines == 1 then return content:sub(1, drawer.from_source) .. content:sub(drawer.to_source + 1), nil end
			return content:sub(1, line.from_source) .. content:sub(line.to_source + 1), nil
		end
		if value == "" then return content, nil end
		local indent = content:match("^[ \t]*", drawer.end_from + 1) or ""
		return content:sub(1, drawer.end_from) .. indent .. ":" .. name:upper() .. ": " .. value .. break_ .. content:sub(drawer.end_from + 1), nil
	end
	if value == "" then return content, nil end
	local whole = ":PROPERTIES:" .. break_ .. ":" .. name:upper() .. ": " .. value .. break_ .. ":END:"
	if is_heading then return content:sub(1, put_at) .. break_ .. whole .. content:sub(put_at + 1), nil end
	return content:sub(1, put_at) .. whole .. break_ .. content:sub(put_at + 1), nil
end
--: is_function(in_drawer, { String, Optional(Drawer), Number, Boolean, String, String }, { Optional(String), Optional(String) })

local function names_among(taken, put)
	--: is(taken, List(property.Property)); is(put, List(property.Property))
	local names, known = {}, {}
	--: is(names, List(String)); is(known, Set(String))
	for _, list in ipairs({ taken, put }) do for _, one in ipairs(list) do if not known[one.name] then names[#names + 1], known[one.name] = one.name, true end end end
	return names
end
--: is_function(names_among, { List(property.Property), List(property.Property) }, { List(String) })

local function with_keyword(content, name, value)
	--: is(content, String); is(name, String); is(value, String)
	local top = top_of(content)
	for _, line in ipairs(top.keywords) do
		if line.name ~= name then continue end
		if value == "" then return content:sub(1, line.from_source) .. content:sub(line.to_source + 1) end
		return content:sub(1, line.value_from) .. value .. content:sub(line.value_from + #line.value + 1)
	end
	if value == "" then return content end
	local before, break_ = content:sub(1, top.keywords_to), break_of(content)
	return before .. ((before == "" or before:find("\n$")) and "" or break_) .. "#+" .. name .. ": " .. value .. break_ .. content:sub(top.keywords_to + 1)
end

-- The tags at the end of a heading; "" are none.
local function with_tags(content, own, tags)
	--: is(content, String); is(own, Headed); is(tags, String)
	local raw_to = own.raw_from + #own.raw
	return content:sub(1, raw_to) .. (tags == "" and "" or (own.raw == "" and "" or " ") .. tags) .. content:sub(own.text_to + 1)
end
--: is_function(with_tags, { String, Headed, String }, { String })

local function normal(raw)
	--: is(raw, String)
	-- "[1/3]" counts what is done, and isn't a part of the name.
	return folded((raw:gsub("%[%d*/%d*%]", ""):gsub("%[%d*%%%]", ""):gsub("%s+", " "):match("^ ?(.-) ?$") or ""))
end
--: is_function(normal, { String }, { String })

local function stamp(word, line)
	--: is(word, String); is(line, String)
	local _, before = line:find(word .. ":[ \t]*[<%[]")
	if not before then return nil, nil, nil, "" end
	local year, month, day, rest = line:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)([^>%]\n]*)[>%]]", before + 1)
	local own = { year = tonumber(year or "") or 0, month = tonumber(month or "") or 0, day = tonumber(day or "") or 0 } --: is(own, days.Day)
	if not rest or not days.is_real(own) then return nil, nil, nil, "" end
	local hour, minute = rest:match("(%d%d?):(%d%d)")
	return own, tonumber(hour or ""), tonumber(minute or ""), rest
end
--: is_function(stamp, { String, String }, { Optional(days.Day), Optional(Number), Optional(Number), String })
local function stamped(day, hour, minute)
	--: is(day, days.Day); is(hour, Optional(Number)); is(minute, Optional(Number))
	return ("%04d-%02d-%02d %s%s"):format(day.year, day.month, day.day, WEEKDAYS[days.weekday(days.number(day))] or "", hour and minute and (" %02d:%02d"):format(hour, minute) or "")
end
--: is_function(stamped, { days.Day, Optional(Number), Optional(Number) }, { String })
-- The line below a heading with one of these dates another; nil takes it away.
local function planned(content, own, word, said)
	--: is(content, String); is(own, Headed); is(word, String); is(said, Optional(String))
	local break_ = break_of(content)
	local line = own.planned_to > own.text_to and content:sub(own.text_to + 1, own.planned_to):gsub("^\r?\n", "") or ""
	line = line:gsub("[ \t]*" .. word .. ":[ \t]*[<%[][^>%]\n]*[>%]]", "")
	if said then line = (word == "CLOSED" and word .. ": " .. said .. " " .. line or line .. " " .. word .. ": " .. said):gsub("^%s+", ""):gsub("%s+$", "") end
	return content:sub(1, own.text_to) .. (line:find("%S") and break_ .. line or "") .. content:sub(own.planned_to + 1)
end
--: is_function(planned, { String, Headed, String, Optional(String) }, { String })

local function bad_target(path) return path:find("[%[%]\n]") ~= nil or path:find("::", 1, true) ~= nil end
--: is_function(bad_target, { String }, { Boolean })

function M.notation(options)
	--: is(options, Options)
	local tools, clock, habits = options.tools, options.clock, options.habits or M.HABITS
	local names, no_days = day_names.moment(habits.daily_name)

	local function day_at(key)
		--: is(key, String)
		if not names or paths.folder(key) ~= habits.daily_folder then return nil end
		return names.read((paths.split(paths.name(key))))
	end
	--: is_function(day_at, { String }, { Optional(days.Day) })

	local function read(key, content)
		--: is(key, String); is(content, String)
		local document, reading, why = org.open(tools, content)
		if not document or not reading then return nil, why end
		local top = top_of(content)
		local own = { title = value_of(top.keywords, "title") or (paths.split(paths.name(key))), properties = {}, day = day_at(key), document = document, reading = reading, links = noted.links(document, reading), sayings = {}, tasks = {} } --: is(own, keepings.Read)
		local function look_for_links(lines)
			--: is(lines, List(Line))
			for _, line in ipairs(lines) do
				for from, target, to in line.value:gmatch("()%[%[([^%[%]]+)%][^%[%]]*%[?[^%[%]]*%]()") do
					own.links[#own.links + 1] = { block = nil, from_byte = 0, to_byte = 0, property_name = line.name, is_embedded = false, address = target, from_source = line.value_from + from - 1, to_source = line.value_from + to - 1 }
				end
			end
		end
		--: is_function(look_for_links, { List(Line) }, {})
		local drawer, known = top.drawer, {}
		--: is(known, Set(String))
		if drawer then
			own.properties = said_by(drawer.lines)
			look_for_links(drawer.lines)
		end
		for _, line in ipairs(top.keywords) do if KEYWORDS[line.name] or line.name == "filetags" then for _, one in ipairs(properties_of(line)) do own.properties[#own.properties + 1] = one end end end
		for _, one in ipairs(property.texts(own.properties, property.names.tag)) do known[one] = true end
		local folder = paths.folder(key)
		if folder ~= "" then own.properties[#own.properties + 1] = { is = "text", name = notebooks.names.folder, text = folder } end
		for _, headed in ipairs(outline_of(own)) do
			local said, its = {}, headed.drawer
			--: is(said, List(property.Property))
			for _, one in ipairs(headed.look.tag_names) do
				said[#said + 1] = property.tag(one)
				if not known[one] then own.properties[#own.properties + 1], known[one] = property.tag(one), true end
			end
			if its then
				for _, one in ipairs(said_by(its.lines)) do said[#said + 1] = one end
				look_for_links(its.lines)
			end
			if #said > 0 then own.sayings[#own.sayings + 1] = { block = headed.block, properties = said } end
			if headed.look.word then
				local line = content:sub(headed.text_to + 1, headed.planned_to)
				local due_day, hour, minute, more = stamp("DEADLINE", line)
				local due = nil
				--: is(due, Optional(tasks.Due))
				if due_day and hour and minute then due = { is = "time", unix_seconds = clock.from(due_day, hour, minute), zone_name = nil } elseif due_day then due = { is = "day", day = due_day } end
				local _, _, _, other = stamp("SCHEDULED", line)
				local over, over_hour, over_minute = stamp("CLOSED", line)
				local comes_back = (more .. other):find("%+%d") ~= nil
				local letter = headed.look.priority
				own.tasks[#own.tasks + 1] = { block = headed.block, title = headed.block.text, due = due, priority = letter and PRIORITIES[letter], labels = headed.look.tag_names, is_done = headed.look.is_done, done_at_unix_seconds = over and clock.from(over, over_hour or 0, over_minute or 0) or nil, comes_back = comes_back, can_finish = not comes_back,
					from_source = headed.from_source, to_source = headed.planned_to }
			end
		end
		return own, nil
	end
	--: is_function(read, { String, String }, { Optional(keepings.Read), Optional(String) })

	local function id_of(read_)
		--: is(read_, keepings.Read)
		local drawer = top_of(read_.document.content).drawer
		return drawer and value_of(drawer.lines, "id")
	end
	--: is_function(id_of, { keepings.Read }, { Optional(String) })
	local function id_there(own)
		--: is(own, Headed)
		local drawer = own.drawer
		return drawer and value_of(drawer.lines, "id")
	end
	--: is_function(id_there, { Headed }, { Optional(String) })
	local function has_ids(index)
		--: is(index, Index)
		for _, head in ipairs(index.heads) do if id_of(head.read) then return true end end
		return false
	end
	--: is_function(has_ids, { Index }, { Boolean })
	local function new_id(seed)
		--: is(seed, String)
		local digits = hash.hex(hash.sha1(seed .. clock.now()))
		return digits:sub(1, 8) .. "-" .. digits:sub(9, 12) .. "-4" .. digits:sub(14, 16) .. "-8" .. digits:sub(18, 20) .. "-" .. digits:sub(21, 32)
	end
	--: is_function(new_id, { String }, { String })

	local function file_there(index, key, path, part)
		--: is(index, Index); is(key, String); is(path, String); is(part, Optional(String))
		if path:find("^[/~]") then return { is = "address", address = "file:" .. path .. (part and "::" .. part or "") } end
		local whole = paths.resolve(paths.folder(key), path)
		if whole and index.by_key[whole] then return { is = "note", key = whole, part = part } end
		if whole and index.files[whole] then return { is = "file", key = whole } end
		if whole and whole:find("%.org$") then return { is = "nothing yet", title = (paths.split(paths.name(whole))) } end
		return { is = "unknown", why = "there is no such file" }
	end
	--: is_function(file_there, { Index, String, String, Optional(String) }, { keepings.Meaning })
	local function called(index, title)
		--: is(index, Index); is(title, String)
		for _, head in ipairs(index.called[folded(title)] or {}) do if folded(head.read.title) == folded(title) then return head end end
		return (index.called[folded(title)] or {})[1]
	end
	--: is_function(called, { Index, String }, { Optional(Head) })
	local function meaning(index, key, address)
		--: is(index, Index); is(key, String); is(address, String)
		local id = address:match("^id:(.+)$")
		if id then
			local own, part = id:match("^(.-)::(.+)$")
			own = own or id
			local head = (index.called["id:" .. own:lower()] or {})[1]
			if not head then return { is = "unknown", why = "nothing has this ID" } end
			if part then return { is = "note", key = head.key, part = part } end
			local its = id_of(head.read)
			return { is = "note", key = head.key, part = (not its or its:lower() ~= own:lower()) and "id:" .. own or nil }
		end
		local title = address:match("^roam:(.+)$")
		if title then
			local head = called(index, title)
			if head then return { is = "note", key = head.key, part = nil } end
			return { is = "nothing yet", title = title }
		end
		if address:find("^attachment:") then return { is = "unknown", why = "Org's attachments aren't supported here" } end
		local path = address:match("^file:(.+)$") or address:match("^file%+%a+:(.+)$") or address:find("^%.%.?/") and address or address:find("^[/~]") and address or nil
		if path then
			local own, part = path:match("^(.-)::(.+)$")
			return file_there(index, key, own or path, part)
		end
		if address:find("^%l[%w+.%-]*:%S") then return { is = "address", address = address } end
		return { is = "note", key = key, part = address }
	end
	--: is_function(meaning, { Index, String, String }, { keepings.Meaning })

	local function target_of(index, key, meant)
		--: is(index, Index); is(key, String); is(meant, keepings.Meaning)
		if meant.is == "note" then
			local head, part = index.by_key[meant.key], meant.part
			if not head then return nil, "there is no such note" end
			if part and part:find("^id:") then return part, nil end
			if part and meant.key == key then return part, nil end
			local id = id_of(head.read)
			local way = id and "id:" .. id or "file:" .. paths.relative(paths.folder(key), meant.key)
			if bad_target(way) then return nil, "links in Org can't point to a file with this name" end
			return way .. (part and "::" .. part or ""), nil
		elseif meant.is == "file" then
			local way = paths.relative(paths.folder(key), meant.key)
			if bad_target(way) then return nil, "links in Org can't point to a file with this name" end
			return "file:" .. way, nil
		elseif meant.is == "address" then return (meant.address:gsub("[%[%]]", function(sign)
			--: is(sign, String)
			return ("%%%02X"):format(sign:byte() or 0)
		end)), nil
		elseif meant.is == "nothing yet" then
			local problem = paths.problem(meant.title, "[]")
			if problem or bad_target(meant.title) then return nil, problem or "this can't be in a link in Org" end
			return has_ids(index) and "roam:" .. meant.title or "file:" .. meant.title .. ".org", nil
		else return nil, "links can't point there" end
	end
	--: is_function(target_of, { Index, String, keepings.Meaning }, { Optional(String), Optional(String) })

	local function find_part(read_, part)
		--: is(read_, keepings.Read); is(part, String)
		local id, custom, all = part:match("^id:(.+)$"), part:match("^#(.+)$"), outline_of(read_)
		for _, own in ipairs(all) do
			local drawer = own.drawer
			if id and (id_there(own) or ""):lower() == id:lower() then return own.block end
			if custom and drawer and value_of(drawer.lines, "custom_id") == custom then return own.block end
		end
		if id or custom then return nil end
		if not part:find("^%*") then
			-- "<<name>>" and "#+name: name"
			local small, content = part:lower(), read_.document.content:lower()
			local _, at = content:find("<<" .. small .. ">>", 1, true)
			local _, named = ("\n" .. content):find("\n#+name: " .. small .. "\n", 1, true)
			local best, from = nil, -1
			--: is(best, Optional(documents.Block))
			local function look(blocks)
				--: is(blocks, List(documents.Block))
				for _, block in ipairs(blocks) do
					local own = read_.reading.blocks_at[block]
					if own and at and own.from_source < at and at <= own.to_source and own.from_source >= from then best, from = block, own.from_source end
					if own and not at and named and not best and begin_of(content, own) >= named - 1 then best = block end
					local go = look
					go(documents.inner(block))
				end
			end
			--: is_function(look, { List(documents.Block) }, {})
			look(read_.document.blocks)
			if best then return best end
		end
		local wanted = normal((part:gsub("^%*", "")))
		for _, own in ipairs(all) do if normal(own.raw) == wanted then return own.block end end
		return nil
	end
	--: is_function(find_part, { keepings.Read, String }, { Optional(documents.Block) })

	local function name_part(content, read_, block)
		--: is(content, String); is(read_, keepings.Read); is(block, documents.Block)
		local at = read_.reading.blocks_at[block]
		if not at then return nil, nil, "links can't point to this" end
		local name = hash.hex(hash.sha1(content .. at.from_source)):sub(1, 8)
		if block.is == "heading" then
			local own = heading_at(read_, block)
			if not own then return nil, nil, "links can't point to this" end
			local id, drawer = id_there(own), own.drawer
			if id then return "id:" .. id, content, nil end
			local custom = drawer and value_of(drawer.lines, "custom_id")
			if custom and not bad_target(custom) then return "#" .. custom, content, nil end
			if own.raw ~= "" and not bad_target(own.raw) and find_part(read_, "*" .. own.raw) == block then return "*" .. own.raw, content, nil end
			local said, why = in_drawer(content, drawer, own.put_at, true, "custom_id", "h" .. name)
			return said and "#h" .. name, said, why
		end
		local before = content:sub(begin_of(content, at) + 1, at.to_source):match("^[ \t]*<<([^<>\n]+)>>")
		if before then return before, content, nil end
		if block.is == "paragraph" then
			local text_at = read_.reading.texts[block]
			local first = text_at and text_at.pieces[1]
			local from, ends = noted.line(content, first and first.from_source or begin_of(content, at))
			local line = content:sub(from + 1, ends)
			local before = line:match("^[ \t]*[-+*][ \t]+()") or line:match("^[ \t]*%d+[.)][ \t]+()") or line:match("^[ \t]*()") or 1
			before = line:match("^%[[ X-]%][ \t]+()", before) or before
			from = from + before - 1
			return "p" .. name, content:sub(1, from) .. "<<p" .. name .. ">> " .. content:sub(from + 1), nil
		end
		local from = begin_of(content, at)
		return "p" .. name, content:sub(1, from) .. (content:sub(from + 1):match("^[ \t]*") or "") .. "#+name: p" .. name .. break_of(content) .. content:sub(from + 1), nil
	end
	--: is_function(name_part, { String, keepings.Read, documents.Block }, { Optional(String), Optional(String), Optional(String) })

	local function is_taken(index, title, but)
		--: is(index, Index); is(title, String); is(but, String)
		for _, head in ipairs(index.called[folded(title)] or {}) do if head.key ~= but and folded(head.read.title) == folded(title) then return true end end
		return false
	end
	--: is_function(is_taken, { Index, String, String }, { Boolean })
	local function has_file(index, key, but)
		--: is(index, Index); is(key, String); is(but, String)
		for _, head in ipairs(index.heads) do if folded(head.key) == folded(key) and head.key ~= but then return true end end
		return false
	end
	--: is_function(has_file, { Index, String, String }, { Boolean })
	local function problem_of_title(title)
		--: is(title, String)
		if not title:find("%S") or title:find("^%s") or title:find("%s$") or title:find("[\r\n]") then return "a title has to be a single line, without spaces at the start or end" end
		return nil
	end
	--: is_function(problem_of_title, { String }, { Optional(String) })

	local function set(index, head, taken, put)
		--: is(index, Index); is(head, Head); is(taken, List(property.Property)); is(put, List(property.Property))
		local content, folder = head.content, paths.folder(head.key)
		local top = top_of(content)
		local before = {}
		--: is(before, List(property.Property))
		local first = top.drawer
		if first then before = said_by(first.lines) end
		for _, line in ipairs(top.keywords) do for _, one in ipairs(properties_of(line)) do before[#before + 1] = one end end
		if folder ~= "" then before[#before + 1] = { is = "text", name = notebooks.names.folder, text = folder } end
		for _, name in ipairs(names_among(taken, put)) do
			if name == property.names.tag then
				local there = {}
				--: is(there, Set(String))
				for _, one in ipairs(property.texts(before, name)) do there[one] = true end
				for _, one in ipairs(property.texts(taken, name)) do if not there[one] and #property.texts(head.read.properties, name) > 0 then return nil, ("%s isn't a tag of the file; at a heading it only goes with that"):format(one) end end
			end
			local value, why = changed(name, before, taken, put)
			if not value then return nil, why end
			if name == notebooks.names.folder then
				for part in value:gmatch("[^/]+") do
					local problem = paths.problem(part, "")
					if problem then return nil, problem end
				end
				folder = value:gsub("^/+", ""):gsub("/+$", "")
			elseif name == property.names.tag then content = with_keyword(content, "filetags", value)
			elseif KEYWORDS[name] then content = with_keyword(content, name, value)
			else
				local now = top_of(content)
				local said, no = in_drawer(content, now.drawer, now.put_at, false, name, value)
				if not said then return nil, no end
				content = said
			end
		end
		local key = paths.join(folder, paths.name(head.key))
		if has_file(index, key, head.key) then return nil, "there is already a note with this name in " .. folder end
		return { key = key, content = content }, nil
	end
	--: is_function(set, { Index, Head, List(property.Property), List(property.Property) }, { Optional(Placed), Optional(String) })

	local function add(index, new)
		--: is(index, Index); is(new, keepings.NewText)
		local title, day, folder = new.title, new.day, ""
		if day then
			if not names then return nil, no_days end
			title, folder = names.write(day), habits.daily_folder
		end
		local number = 0
		while not title do
			local own = number == 0 and "Untitled" or "Untitled " .. number
			if not is_taken(index, own, "") then title = own end
			number = number + 1
		end
		local problem = problem_of_title(title)
		if problem then return nil, problem end
		if is_taken(index, title, "") then return nil, "there is already a note with this title" end
		local stem, with_id = title:gsub("[%z\1-\31/\\:*?\"<>|%[%]]", "_"):gsub("^%.", "_"):gsub("%.$", "_"):sub(1, 150), has_ids(index)
		if with_id and not day then
			local today, hour, minute = clock.at(clock.now())
			stem = ("%04d%02d%02d%02d%02d%02d-"):format(today.year, today.month, today.day, hour, minute, clock.now() % 60) .. folded(stem):gsub("[%s%p]+", "_")
		end
		local others = {}
		--: is(others, List(property.Property))
		for _, one in ipairs(new.properties) do if one.name == notebooks.names.folder and one.is == "text" then folder = one.text else others[#others + 1] = one end end
		local key, count = paths.join(folder, stem .. ".org"), 1
		while has_file(index, key, "") or index.files[key] do
			count = count + 1
			key = paths.join(folder, stem .. "-" .. count .. ".org")
		end
		local content = "#+title: " .. title .. "\n" .. (new.text ~= "" and "\n" .. new.text .. (new.text:find("\n$") and "" or "\n") or "")
		if with_id then content = ":PROPERTIES:\n:ID: " .. new_id(key .. content) .. "\n:END:\n" .. content end
		local made, why = read(key, content)
		if not made then return nil, why end
		return set(index, { key = key, content = content, read = made }, {}, others)
	end
	--: is_function(add, { Index, keepings.NewText }, { Optional(Placed), Optional(String) })

	local function subtree_to(read_, own)
		--: is(read_, keepings.Read); is(own, Headed)
		for _, other in ipairs(outline_of(read_)) do if other.from_source > own.from_source and other.level <= own.level then return other.from_source end end
		return #read_.document.content
	end
	--: is_function(subtree_to, { keepings.Read, Headed }, { Number })

	local own = { read = read, names_of = function(_, read_)
		local all = { folded(read_.title) }
		--: is(all, List(String))
		for _, one in ipairs(property.texts(read_.properties, notebooks.names.alias)) do all[#all + 1] = folded(one) end
		local id = id_of(read_)
		if id then all[#all + 1] = "id:" .. id:lower() end
		for _, one in ipairs(outline_of(read_)) do
			local its = id_there(one)
			if its then all[#all + 1] = "id:" .. its:lower() end
		end
		return all
	end, meaning = meaning, find_part = find_part, name_part = name_part, link = function(index, key, meant, text, is_embedded)
		if is_embedded and meant.is ~= "file" and meant.is ~= "address" then return nil, "notes can't be embedded in Org" end
		local target, why = target_of(index, key, meant)
		if not target then return nil, why end
		if is_embedded then return "[[" .. target .. "]]", nil end
		if text == "" or text:find("\n", 1, true) or text:find("]]", 1, true) or text:find("%]$") then return nil, "this text can't be in a link in Org" end
		return "[[" .. target .. "][" .. org.guarded(text) .. "]]", nil
	end, relink = function(index, key, written, meant)
		local target, why = target_of(index, key, meant)
		if not target then return nil, why end
		local rest = written:match("^%[%[[^%[%]]+(%].*)$")
		if not rest then return nil, "a link has a form that can't be changed here: " .. written:sub(1, 80) end
		return "[[" .. target .. rest, nil
	end, retitle = function(index, head, title)
		local problem = problem_of_title(title)
		if problem then return nil, problem end
		if head.read.day then return nil, "daily notes are named after their day" end
		if is_taken(index, title, head.key) then return nil, "there is already a note with this title" end
		if value_of(top_of(head.content).keywords, "title") then return { key = head.key, content = with_keyword(head.content, "title", title) }, nil end
		problem = paths.problem(title, "[]")
		if problem then return nil, problem end
		local key = paths.join(paths.folder(head.key), title .. ".org")
		if has_file(index, key, head.key) then return nil, "there is already a note with this name" end
		return { key = key, content = head.content }, nil
	end, set = set, add = add, write_blocks = org.written, jot = function(index, text)
		local blocks, today, hour, minute = noted.blocks_typed(text), clock.at(clock.now())
		local written = org.written(blocks, function() end)
		local key, has_daily = habits.inbox, false
		if names then
			for _, head in ipairs(index.heads) do if head.read.day then has_daily = true end end
			if has_daily then key = paths.join(habits.daily_folder, names.write(today) .. ".org") end
		end
		-- Under a heading of its own, so that it doesn't belong to the last one there.
		local entry = "* [" .. stamped(today, hour, minute) .. "]\n" .. written .. "\n"
		local head = index.by_key[key]
		if head then return { key = head.key, content = head.content .. ((head.content == "" or head.content:find("\n$")) and "" or "\n") .. entry }, nil end
		if has_daily then return add(index, { title = nil, day = today, text = entry, properties = {} }) end
		return { key = key, content = "#+title: " .. (paths.split(paths.name(key))) .. "\n\n" .. entry }, nil
	end, has_days = names ~= nil, say = function(content, read_, block, taken, put)
		local own = heading_at(read_, block)
		if not own then return nil, "only a heading can have properties in Org" end
		local before, there = {}, own.drawer
		--: is(before, List(property.Property))
		for _, one in ipairs(own.look.tag_names) do before[#before + 1] = property.tag(one) end
		if there then for _, one in ipairs(said_by(there.lines)) do before[#before + 1] = one end end
		local tags = nil
		--: is(tags, Optional(String))
		for _, name in ipairs(names_among(taken, put)) do
			local value, why = changed(name, before, taken, put)
			if not value then return nil, why end
			if name == property.names.tag then tags = value continue end
			-- The heading stays where it is, and only what is below its dates is another.
			local now = content:sub(own.put_at + 1):match("^\r?\n()")
			local said, no = in_drawer(content, now and drawer_at(content, own.put_at + now) or nil, own.put_at, true, name, value)
			if not said then return nil, no end
			content = said
		end
		if tags then content = with_tags(content, own, tags) end
		return content, nil
	end, do_task = function(content, task, doing)
		local made, why = read("", content)
		if not made then return nil, why end
		local own = nil
		--: is(own, Optional(Headed))
		for _, one in ipairs(outline_of(made)) do if one.from_source == task.from_source then own = one end end
		local word = own and own.look.word
		if not own or not word then return nil, "this isn't a task" end
		local word_at = content:find(word, own.from_source + 1, true) or own.from_source + 1
		local function with_word(text, new) return text:sub(1, word_at - 1) .. new .. text:sub(word_at + #word) end
		--: is_function(with_word, { String, String }, { String })
		if doing.is == "remove" then return content:sub(1, own.from_source) .. content:sub(subtree_to(made, own) + 1), nil
		elseif doing.is == "finish" then
			if task.is_done then return content, nil end
			local today, hour, minute = clock.at(clock.now())
			return with_word(planned(content, own, "CLOSED", "[" .. stamped(today, hour, minute) .. "]"), "DONE"), nil
		elseif doing.is == "reopen" then
			if not task.is_done then return content, nil end
			return with_word(planned(content, own, "CLOSED", nil), "TODO"), nil
		else
			local changes = doing.changes
			local title, notes, due, labels, priority = changes.title, changes.notes, changes.due, changes.labels, changes.priority
			if notes and notes ~= "" then return nil, "in Org, the text below a task serves as its notes" end
			if title and (title:find("[\r\n]") or not title:find("%S")) then return nil, "a task has to be a single line of text" end
			for _, one in ipairs(labels or {}) do if not is_tag(one) then return nil, ("%q can't be a tag in Org"):format(one) end end
			if due then
				local day, hour, minute = nil, nil, nil
				--: is(day, Optional(days.Day)); is(hour, Optional(Number)); is(minute, Optional(Number))
				if due.is == "day" then day = due.day else day, hour, minute = clock.at(due.unix_seconds) end
				if day then content = planned(content, own, "DEADLINE", "<" .. stamped(day, hour, minute) .. ">") end
			elseif changes.is_without_due then content = planned(content, own, "DEADLINE", nil) end
			local letter = own.look.priority
			if priority then letter = LETTERS[priority] elseif changes.is_without_priority then letter = nil end
			local line = (content:sub(own.from_source + 1, word_at - 1)) .. word .. " " .. (letter and "[#" .. letter .. "] " or "")
			line = line .. (title and org.written({ { is = "heading", level = 1, text = title, marks = {} } }, function() end):sub(3) or own.raw)
			local tags = labels or own.look.tag_names
			if #tags > 0 then line = line .. " :" .. table.concat(tags, ":") .. ":" end
			return content:sub(1, own.from_source) .. line .. content:sub(own.text_to + 1), nil
		end
	end } --: is(own, keepings.Notation)
	return own
end
--: is_function(M.notation, { Options }, { keepings.Notation })

-- unfinished: as in notes.kept
--: Files = { tools = results.Tools, clock = day_names.Clock, name = String, folder = folders.Folder, unfinished = Optional(kept.Unfinished), habits = Optional(Habits) }
function M.open(files, told)
	--: is(files, Files); is(told, results.Told(notebooks.Notebook))
	local tools = files.tools
	local keeping = in_folder.keeping({ tools = tools, unix_time = files.clock.now, folder = files.folder, is_note = function(path) return path:find("%.org$") ~= nil end, is_hidden = function(path) return ("/" .. path):find("/%.") ~= nil end, trash = ".trash", files_in = "files" })
	return results.later(tools, told, results.done(kept({ tools = tools, name = files.name, keeping = keeping, notation = M.notation({ tools = tools, clock = files.clock, habits = files.habits }), unfinished = files.unfinished })))
end
--: is_function(M.open, { Files, results.Told(notebooks.Notebook) }, { results.Running })

return M
