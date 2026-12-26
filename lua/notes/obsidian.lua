-- Vaults of Obsidian (https://obsidian.md): files of Markdown that link to each other by their names. What it says about its format is at https://obsidian.md/help.
--
--   obsidian.open({ tools, clock, name, folder, unfinished }, told): tells the notebook.Notebook. clock: day_names.clock. What is removed goes to ".trash", as one can choose in Obsidian
-- What it's made of:
--   obsidian.notation({ tools, clock, settings }) -> a Notation. settings: what is in files of the vault, by path: those of obsidian.settings_needed(what is known of them)
--   obsidian.settings_needed(settings) -> the paths of others that count, such as the template of daily notes, or {}
--   obsidian.is_note(path), obsidian.is_hidden(path)
--
-- Which note "[[Pears]]" is, if there are several: the one with that path, else the one in the same folder, else the one with the shortest path. Obsidian doesn't document that, and it wasn't tried, so this
-- can be wrong. A link that we write to a name that is there twice always has the whole path, and is clear.
-- Tasks: those of the community plugin Tasks, which is what most people have for dates: "📅 2026-12-26", "✅ 2026-12-26", "⏫". Without a date it's a usual box.
-- What Obsidian has and this doesn't know, and leaves: Dataview, Templater and what other plugins read, Bases, boxes with other signs than " " and "x".
local days = require("times.days")
local day_names = require("notes.day_names")
local documents = require("documents.document")
local folders = require("folders.folder")
local front = require("notes.front")
local hash = require("web.hash")
local json = require("web.json")
local keepings = require("notes.keeping")
local in_folder = require("notes.in_folder")
local kept = require("notes.kept")
local markdown = require("documents.markdown")
local notebooks = require("notes.notebook")
local noted = require("notes.markdown")
local paths = require("notes.paths")
local property = require("finding.property")
local results = require("results")
local schema = require("net.schema")
local tasks = require("tasks.task")

local M = {}

--: local Head = keepings.Head
--: local Index = keepings.Index
--: local Placed = keepings.Placed
--: HeadingThere = { level = Number, text = String, block = documents.Block }
--: Settings = Map(String, String)
--: Options = { tools = results.Tools, clock = day_names.Clock, settings = Settings }

local APP, DAILY = ".obsidian/app.json", ".obsidian/daily-notes.json"
local RULES = { lists = { tag = true, alias = true, cssclasses = true }, written = { tag = "tags", alias = "aliases" } } --: is(RULES, front.Rules)
local folded = keepings.folded

function M.is_note(path)
	--: is(path, String)
	return path:lower():find("%.md$") ~= nil
end
--: is_function(M.is_note, { String }, { Boolean })
function M.is_hidden(path)
	--: is(path, String)
	return ("/" .. path):find("/%.") ~= nil
end
--: is_function(M.is_hidden, { String }, { Boolean })

local function fields_of(settings, path)
	--: is(settings, Settings); is(path, String)
	local value = json.read(settings[path] or "")
	return value ~= nil and schema.fields(value) or {}
end
--: is_function(fields_of, { Settings, String }, { schema.Fields })
function M.settings_needed(settings)
	--: is(settings, Settings)
	if not settings[APP] and not settings[DAILY] then return { APP, DAILY } end
	local template = schema.text(fields_of(settings, DAILY).template)
	if not template or template == "" then return {} end
	return { M.is_note(template) and template or template .. ".md" }
end
--: is_function(M.settings_needed, { Settings }, { List(String) })

-- Letters, digits, "_", "-", "/" and all that isn't ASCII, but not only digits.
function M.take_tag(text, at)
	--: is(text, String); is(at, Number)
	local name = text:match("^[%w_%-/\128-\255]+", at)
	if not name then return nil, nil end
	-- Signs of General Punctuation and of CJK end one.
	local stop = name:find("\226[\128\129][\128-\191]") or name:find("\227\128[\128-\191]") or name:find("\239\188[\129-\143]")
	if stop then name = name:sub(1, stop - 1) end
	if not name:find("[^%d]") then return nil, nil end
	return name, at + #name
end
--: is_function(M.take_tag, { String, Number }, { Optional(String), Optional(Number) })

local OWN = { around = noted.around, guard = function(text)
	local said = (" " .. text):gsub("([%s(])#(%S)", "%1\\#%2"):gsub("==", "\\=\\="):gsub("%%%%", "\\%%\\%%"):gsub("%^([%w%-]+)$", "\\^%1"):gsub("%^([%w%-]+\n)", "\\^%1")
	return said:sub(2)
end } --: is(OWN, markdown.Own)
local PARTS = noted.parts({ noted.comment_block }, { noted.block_name, noted.wikilink, noted.highlight("=="), noted.comment, noted.tag(M.take_tag) }, OWN, true)

-- A heading as a link has it.
local function heading_name(text)
	--: is(text, String)
	return (text:gsub("[#|^%[%]\\:]", " "):gsub("%%%%", " "):gsub("%s+", " "):match("^ ?(.-) ?$"))
end
-- Obsidian's stripHeading: these signs make no difference.
local function compared(text)
	--: is(text, String)
	return (" " .. text .. " "):gsub("[!\"#$%%&()*+,.:;<=>?@^`{|}~/%[%]\\\r\n]", " "):gsub("%s+", " ")
end
local function same_heading(a, b)
	--: is(a, String); is(b, String)
	return folded(compared(a)) == folded(compared(b))
end

local DATES = { { "due", "📅" }, { "due", "📆" }, { "due", "🗓️" }, { "due", "🗓" }, { "done", "✅" }, { "scheduled", "⏳" }, { "starts", "🛫" }, { "made", "➕" }, { "given up", "❌" } }
local PRIORITIES = { { "high", "🔺" }, { "high", "⏫" }, { "normal", "🔼" }, { "low", "🔽" }, { "low", "⏬" } }
local AGAIN = "🔁"
local DATE = "%s*(%d%d%d%d)%-(%d%d)%-(%d%d)"

local function day_of(year, month, day)
	local own = { year = tonumber(year or "") or 0, month = tonumber(month or "") or 0, day = tonumber(day or "") or 0 } --: is(own, days.Day)
	return days.is_real(own) and own or nil
end
--: is_function(day_of, { Optional(String), Optional(String), Optional(String) }, { Optional(days.Day) })
local function date_written(day)
	--: is(day, days.Day)
	return ("%04d-%02d-%02d"):format(day.year, day.month, day.day)
end
-- The date behind such a sign, and the text without both.
local function take_date(text, name)
	--: is(text, String); is(name, String)
	local found = nil
	--: is(found, Optional(days.Day))
	for _, one in ipairs(DATES) do
		if one[1] == name then
			text = text:gsub("%s*" .. (one[2] or "") .. "\239?\184?\143?" .. DATE, function(year, month, day)
				found = found or day_of(tostring(year), tostring(month), tostring(day))
				return ""
			end)
		end
	end
	return found, text
end
--: is_function(take_date, { String, String }, { Optional(days.Day), String })

local function raw_task(box)
	--: is(box, noted.Box)
	local due, rest = take_date(box.text, "due")
	local done, again = nil, rest:find(AGAIN, 1, true) ~= nil
	--: is(done, Optional(days.Day))
	done, rest = take_date(rest, "done")
	for _, one in ipairs(DATES) do local _, without = take_date(rest, one[1] or "") rest = without end
	local priority = nil
	--: is(priority, Optional(tasks.Priority))
	for _, one in ipairs(PRIORITIES) do
		local from, to = rest:find("%s*" .. (one[2] or "") .. "\239?\184?\143?")
		if from and to then
			local name = one[1]
			priority = name == "high" and "high" or name == "normal" and "normal" or "low"
			rest = rest:sub(1, from - 1) .. rest:sub(to + 1)
		end
	end
	rest = rest:gsub("%s*" .. AGAIN .. "[^\128-\255]*", ""):gsub("%s+%^[%w%-]+%s*$", "")
	local labels = {}
	--: is(labels, List(String))
	rest = (" " .. rest):gsub("(%s)#(%S+)", function(gap, name)
		local taken, ends = M.take_tag(tostring(name), 1)
		if not taken or not ends then return nil end
		labels[#labels + 1] = taken
		return tostring(name):sub(ends) == "" and "" or gap .. tostring(name):sub(ends)
	end)
	return { block = box.block, title = noted.said(rest:gsub("%s+", " "):match("^ ?(.-) ?$") or "", PARTS), due = due and { is = "day", day = due } or nil, priority = priority, labels = labels, is_done = box.is_done,
		done_at_unix_seconds = done and days.number(done) * 86400 or nil, comes_back = again, can_finish = not again, from_source = box.from_source, to_source = box.to_source }
end
--: is_function(raw_task, { noted.Box }, { keepings.RawTask })

function M.notation(options)
	--: is(options, Options)
	local tools, clock, settings = options.tools, options.clock, options.settings
	local app, daily = fields_of(settings, APP), fields_of(settings, DAILY)
	local link_format, uses_markdown = schema.text(app.newLinkFormat) or "shortest", app.useMarkdownLinks == true
	local new_folder = schema.text(app.newFileLocation) == "folder" and schema.text(app.newFileFolderPath) or ""
	local day_format = schema.text(daily.format) or ""
	local daily_folder = (schema.text(daily.folder) or ""):gsub("^/+", ""):gsub("/+$", "")
	local names, no_days = day_names.moment(day_format ~= "" and day_format or "YYYY-MM-DD")

	local function day_at(key)
		--: is(key, String)
		local before = daily_folder == "" and "" or daily_folder .. "/"
		if not names or key:sub(1, #before) ~= before then return nil end
		return names.read((paths.split(key:sub(#before + 1))))
	end
	--: is_function(day_at, { String }, { Optional(days.Day) })

	local function read(key, content)
		--: is(key, String); is(content, String)
		local document, reading, why = noted.open(tools, content, PARTS)
		if not document or not reading then return nil, why end
		local properties = noted.with_tags(front.read(content), document)
		local folder, all = paths.folder(key), {}
		--: is(all, List(keepings.RawTask))
		if folder ~= "" then properties[#properties + 1] = { is = "text", name = "folder", text = folder } end
		for i, box in ipairs(noted.tasks(document, reading, content)) do all[i] = raw_task(box) end
		local links = noted.links(document, reading)
		for _, one in ipairs(front.links(content)) do
			links[#links + 1] = { block = nil, from_byte = 0, to_byte = 0, property_name = one.name, is_embedded = false, address = one.address, from_source = one.from_source, to_source = one.to_source }
		end
		return { title = (paths.split(paths.name(key))), properties = properties, day = day_at(key), document = document, reading = reading, links = links, sayings = {}, tasks = all }, nil
	end
	--: is_function(read, { String, String }, { Optional(keepings.Read), Optional(String) })

	-- The file that is meant by this from there, or nil. is_note: whether it's a note
	local function find(index, folder, written)
		--: is(index, Index); is(folder, String); is(written, String)
		if written:find("^%.%.?/") or written:sub(1, 1) == "/" then
			local path = paths.resolve(folder, written)
			if not path then return nil end
			local small = folded(path)
			for _, head in ipairs(index.called[small:gsub("%.md$", "")] or {}) do if folded(head.key) == small or folded(head.key) == small .. ".md" then return head.key, true end end
			for _, key in ipairs(index.files_called[paths.name(small)] or {}) do if folded(key) == small then return key, false end end
			return nil
		end
		local small = folded(written)
		local candidates, is_note = {}, true
		--: is(candidates, List(String))
		for _, head in ipairs(index.called[small] or index.called[small:gsub("%.md$", "")] or {}) do candidates[#candidates + 1] = head.key end
		if #candidates == 0 then
			is_note = false
			for _, key in ipairs(index.files_called[paths.name(small)] or {}) do
				if ("/" .. folded(key)):sub(-#small - 1) == "/" .. small then candidates[#candidates + 1] = key end
			end
		end
		-- One whose whole path that is.
		local best = nil
		--: is(best, Optional(String))
		for _, key in ipairs(candidates) do
			local whole = folded(key)
			if whole == small or whole == small .. ".md" then return key, is_note end
			if not best then best = key
			else
				local is_near, was_near = paths.folder(key) == folder, paths.folder(best) == folder
				if is_near and not was_near or is_near == was_near and (#key < #best or #key == #best and key < best) then best = key end
			end
		end
		return best, is_note
	end
	--: is_function(find, { Index, String, String }, { Optional(String), Optional(Boolean) })

	local function meaning(index, key, address)
		--: is(index, Index); is(key, String); is(address, String)
		local inner = address:match("^%[%[(.*)%]%]$")
		if not inner and (address:find("^%a[%w+.%-]*:") or address:find("^//")) then return { is = "address", address = address } end
		local written = (inner or noted.decoded(address)):gsub("\194\160", " ")
		local target, part = written:match("^([^#]*)#?(.*)$")
		target = (target or ""):match("^%s*(.-)%s*$") or ""
		local own_part = part and part ~= "" and part or nil
		if target == "" then return { is = "note", key = key, part = own_part } end
		local found, is_note = find(index, paths.folder(key), target)
		if not found then return { is = "nothing yet", title = paths.name(target:gsub("%.[mM][dD]$", "")) } end
		if is_note then return { is = "note", key = found, part = own_part } end
		return { is = "file", key = found }
	end
	--: is_function(meaning, { Index, String, String }, { keepings.Meaning })

	-- How the file is called in a link from there, without a doubt.
	local function called(index, from_key, key, is_relative)
		--: is(index, Index); is(from_key, String); is(key, String); is(is_relative, Boolean)
		local without = M.is_note(key) and key:sub(1, -4) or key
		if is_relative then
			local way = paths.relative(paths.folder(from_key), without)
			return way:find("^%.%./") and way or "./" .. way
		end
		if link_format ~= "absolute" then
			local short, small = paths.name(without), folded(paths.name(without))
			local count = 0
			for _, head in ipairs(index.called[small] or {}) do if folded(paths.name(head.key)) == small .. ".md" then count = count + 1 end end
			if not M.is_note(key) then count = #(index.files_called[small] or {}) end
			if count <= 1 then return short end
		end
		if link_format ~= "absolute" and not without:find("/", 1, true) then return "/" .. without end
		return without
	end
	--: is_function(called, { Index, String, String, Boolean }, { String })

	local function goal_of(index, key, meant, is_relative)
		--: is(index, Index); is(key, String); is(meant, keepings.Meaning); is(is_relative, Boolean)
		if meant.is == "note" then
			if meant.key == key and meant.part then return "", meant.part end
			return called(index, key, meant.key, is_relative), meant.part
		elseif meant.is == "file" then return called(index, key, meant.key, is_relative), nil
		elseif meant.is == "nothing yet" then return meant.title, nil
		else return nil, nil end
	end
	--: is_function(goal_of, { Index, String, keepings.Meaning, Boolean }, { Optional(String), Optional(String) })
	-- A path as Markdown has it: with its ending.
	local function in_markdown(target, meant)
		--: is(target, String); is(meant, keepings.Meaning)
		if target == "" then return "" end
		if meant.is == "file" then return noted.encoded(target) else return noted.encoded(target .. ".md") end
	end
	--: is_function(in_markdown, { String, keepings.Meaning }, { String })

	local function link(index, key, meant, text, is_embedded)
		--: is(index, Index); is(key, String); is(meant, keepings.Meaning); is(text, String); is(is_embedded, Boolean)
		if meant.is == "address" then return (is_embedded and "!" or "") .. "[" .. text:gsub("[%[%]\\*_`]", "\\%0") .. "](" .. noted.outside(meant.address) .. ")", nil end
		local target, part = goal_of(index, key, meant, link_format == "relative")
		if not target then return nil, "nothing can lead there" end
		if text:find("[%[%]\n]") then return nil, "this text can't be in a link in Obsidian" end
		local problem = nil
		--: is(problem, Optional(String))
		if meant.is == "nothing yet" then problem = paths.problem(target, "#^[]") else problem = nil end
		if problem then return nil, problem end
		if uses_markdown then return noted.written({ is_embedded = is_embedded, is_wiki = false, target = in_markdown(target, meant), part = part and noted.encoded(part), text = text, tail = "" }), nil end
		local whole = target .. (part and "#" .. part or "")
		return noted.written({ is_embedded = is_embedded, is_wiki = true, target = target, part = part, text = (text ~= whole and not (is_embedded and text == paths.name(target))) and text or nil, tail = "" }), nil
	end
	--: is_function(link, { Index, String, keepings.Meaning, String, Boolean }, { Optional(String), Optional(String) })

	local function relink(index, key, written, meant)
		--: is(index, Index); is(key, String); is(written, String); is(meant, keepings.Meaning)
		local form = noted.parse(written)
		if not form then return nil, "a link is written in a way that can't be changed here: " .. written:sub(1, 80) end
		local target, part = goal_of(index, key, meant, form.target:find("^%.%.?/") ~= nil)
		if not target then return nil, "nothing can lead there" end
		if form.is_wiki then
			form.target, form.part = target, part
			if form.target == "" and not part then form.target = called(index, key, key, false) end
		else form.target, form.part = in_markdown(target, meant), part and noted.encoded(part) end
		return noted.written(form), nil
	end
	--: is_function(relink, { Index, String, String, keepings.Meaning }, { Optional(String), Optional(String) })

	local function headings(read_)
		--: is(read_, keepings.Read)
		local all = {}
		--: is(all, List(HeadingThere))
		for _, block in ipairs(documents.texts(read_.document.blocks)) do
			if block.is == "heading" then all[#all + 1] = { level = block.level, text = block.text, block = block } else continue end
		end
		return all
	end
	local function find_part(read_, part)
		--: is(read_, keepings.Read); is(part, String)
		local name = part:match("^#?%^([%w%-]+)$")
		if name then return noted.block_names(read_.document.content, read_.document, read_.reading)[name] end
		-- "#One#Two" is the first Two below One.
		local at, level, found = 0, 0, nil
		--: is(found, Optional(documents.Block))
		local all = headings(read_)
		for one in part:gmatch("[^#]+") do
			local next_at = nil
			--: is(next_at, Optional(Number))
			for i = at + 1, #all do
				local own = all[i]
				if own and not next_at then
					if at > 0 and own.level <= level then break end
					if same_heading(own.text, one) then next_at = i end
				end
			end
			local own = next_at and all[next_at]
			if not next_at or not own then return nil end
			at, level, found = next_at, own.level, own.block
		end
		return found
	end
	--: is_function(find_part, { keepings.Read, String }, { Optional(documents.Block) })

	local function name_part(content, read_, block)
		--: is(content, String); is(read_, keepings.Read); is(block, documents.Block)
		if block.is == "heading" then
			local name = heading_name(block.text) or ""
			if name ~= "" and find_part(read_, name) == block then return name, content, nil end
			-- With those that it's below.
			local above = {}
			--: is(above, List(HeadingThere))
			for _, one in ipairs(headings(read_)) do
				while #above > 0 and (above[#above] or one).level >= one.level do table.remove(above) end
				above[#above + 1] = one
				if one.block == block then
					local texts = {}
					--: is(texts, List(String))
					for i, own in ipairs(above) do texts[i] = heading_name(own.text) or "" end
					local whole = table.concat(texts, "#")
					if find_part(read_, whole) == block then return whole, content, nil end
				end
			end
			return nil, nil, "there is another heading called the same before it"
		end
		local names_there = noted.block_names(content, read_.document, read_.reading)
		for name, one in pairs(names_there) do if one == block then return "^" .. name, content, nil end end
		local at = read_.reading.blocks_at[block]
		local own = documents.text_block(block)
		local place = own and read_.reading.texts[own]
		local last = place and place.pieces[#place.pieces]
		if not at then return nil, nil, "nothing can lead to this" end
		local name = hash.hex(hash.sha1(content .. at.from_source)):sub(1, 6)
		while names_there[name] do name = hash.hex(hash.sha1(name)):sub(1, 6) end
		if block.is == "paragraph" and last then
			local _, ends = noted.line(content, last.to_source)
			local stop = ends
			while stop > last.to_source and content:sub(stop, stop):find("[ \t]") do stop = stop - 1 end
			return "^" .. name, content:sub(1, stop) .. " ^" .. name .. content:sub(ends + 1), nil
		end
		local break_ = content:find("\r\n", 1, true) and "\r\n" or "\n"
		return "^" .. name, content:sub(1, at.to_source) .. break_ .. break_ .. at.before .. "^" .. name .. content:sub(at.to_source + 1), nil
	end
	--: is_function(name_part, { String, keepings.Read, documents.Block }, { Optional(String), Optional(String), Optional(String) })

	-- Whether another note or file has this path; those that differ only in small and capital letters are one on some computers.
	local function is_taken(index, path, but)
		--: is(index, Index); is(path, String); is(but, String)
		local small = folded(path)
		for _, head in ipairs(index.called[small:gsub("%.md$", "")] or {}) do if folded(head.key) == small and head.key ~= but then return true end end
		for _, key in ipairs(index.files_called[paths.name(small)] or {}) do if folded(key) == small and key ~= but then return true end end
		return false
	end
	--: is_function(is_taken, { Index, String, String }, { Boolean })

	local function set(index, head, taken, put)
		--: is(index, Index); is(head, Head); is(taken, List(property.Property)); is(put, List(property.Property))
		local folder, before, after = paths.folder(head.key), {}, {}
		--: is(before, List(property.Property)); is(after, List(property.Property))
		local in_front = {}
		--: is(in_front, Set(String))
		for _, one in ipairs(property.texts((front.read(head.content)), property.names.tag)) do in_front[one] = true end
		for _, one in ipairs(taken) do
			if one.name == "folder" then
				if one.is ~= "text" or one.text ~= folder then return nil, "it isn't in that folder" end
				folder = ""
			elseif one.name == property.names.tag and one.is == "text" and not in_front[one.text] then return nil, ("#%s is in the text, and only goes with it"):format(one.text)
			else before[#before + 1] = one end
		end
		for _, one in ipairs(put) do
			if one.name == "folder" then
				if one.is ~= "text" then return nil, "a folder is a text" end
				if folder ~= "" then return nil, "a note in Obsidian is in one folder" end
				for part in one.text:gmatch("[^/]+") do
					local problem = paths.problem(part, "")
					if problem then return nil, problem end
				end
				folder = one.text:gsub("^/+", ""):gsub("/+$", "")
			elseif one.name == property.names.tag then
				if one.is ~= "text" then return nil, "a tag is a text" end
				local name, ends = M.take_tag(one.text, 1)
				if not name or ends ~= #one.text + 1 then return nil, ("%q can't be a tag in Obsidian"):format(one.text) end
				after[#after + 1] = one
			else after[#after + 1] = one end
		end
		local content, why = front.change(head.content, before, after, RULES)
		if not content then return nil, why end
		local key = paths.join(folder, paths.name(head.key))
		if key ~= head.key and is_taken(index, key, head.key) then return nil, "there is a note with this name in " .. folder end
		return { key = key, content = content }, nil
	end
	--: is_function(set, { Index, Head, List(property.Property), List(property.Property) }, { Optional(Placed), Optional(String) })

	local function add(index, new)
		--: is(index, Index); is(new, keepings.NewText)
		local folder, title, others, text = new_folder, new.title, {}, new.text
		--: is(others, List(property.Property))
		for _, one in ipairs(new.properties) do if one.name == "folder" and one.is == "text" then folder = one.text else others[#others + 1] = one end end
		local day = new.day
		if day then
			if not names then return nil, no_days end
			local whole = paths.join(daily_folder, names.write(day))
			folder, title = paths.folder(whole), paths.name(whole)
			local template = schema.text(daily.template) or ""
			local own = settings[M.is_note(template) and template or template .. ".md"]
			if own then
				local _, hour, minute = clock.at(clock.now())
				local filled = own:gsub("{{%s*title%s*}}", function() return title or "" end):gsub("{{%s*date%s*}}", function() return date_written(day) end):gsub("{{%s*time%s*}}", function() return ("%02d:%02d"):format(hour, minute) end)
				text = filled:gsub("{{%s*date%s*:([^{}]*)}}", function(format)
					local other = day_names.moment(tostring(format))
					return other and other.write(day) or nil
				end) .. text
			end
		end
		local base, number = title or "Untitled", 0
		local problem = paths.problem(base, "#^[]")
		if problem then return nil, problem end
		local key = paths.join(folder, base .. ".md")
		while is_taken(index, key, "") do
			if title then return nil, "there is a note with this title" end
			number = number + 1
			key = paths.join(folder, base .. " " .. number .. ".md")
		end
		if text ~= "" and not text:find("\n$") then text = text .. "\n" end
		local content, why = front.change(text, {}, others, RULES)
		if not content then return nil, why end
		return { key = key, content = content }, nil
	end
	--: is_function(add, { Index, keepings.NewText }, { Optional(Placed), Optional(String) })

	local own = { read = read, names_of = function(key)
		-- "c", "b/c" and "a/b/c" for "a/b/c.md".
		local all, small = {}, folded(key):gsub("%.md$", "")
		--: is(all, List(String))
		local at = #small + 1
		while true do
			local slash = small:sub(1, at - 1):match("^.*()/")
			if not slash then break end
			all[#all + 1] = small:sub(slash + 1)
			at = slash
		end
		all[#all + 1] = small
		return all
	end, meaning = meaning, find_part = find_part, name_part = name_part, link = link, relink = relink, retitle = function(index, head, title)
		local problem = paths.problem(title, "#^[]")
		if problem then return nil, problem end
		local key = paths.join(paths.folder(head.key), title .. (head.key:match("%.%w+$") or ".md"))
		if is_taken(index, key, head.key) then return nil, "there is a note with this title" end
		return { key = key, content = head.content }, nil
	end, set = set, add = add, write_blocks = function(blocks, lose) return markdown.written(blocks, lose, 1, OWN) end, jot = function(index, text)
		local written = noted.typed(text, OWN)
		local today = (clock.at(clock.now()))
		if not names then return add(index, { title = nil, day = nil, text = written, properties = {} }) end
		for _, head in ipairs(index.heads) do
			local day = head.read.day
			if day and days.number(day) == days.number(today) then return { key = head.key, content = noted.appended(head.content, written) }, nil end
		end
		local placed, why = add(index, { title = nil, day = today, text = "", properties = {} })
		if not placed then return nil, why end
		return { key = placed.key, content = noted.appended(placed.content, written) }, nil
	end, has_days = names ~= nil, say = function() return nil, "nothing can be said about a part of a note in Obsidian" end, do_task = function(content, task, doing)
		local line = content:sub(task.from_source + 1, task.to_source)
		local before, text = line:match("^(.-%[)[ xX]%][ \t]+(.*)$")
		if not before or not text then return nil, "this isn't a task" end
		local box, uses_dates = task.is_done and "x" or " ", text:find("📅", 1, true) ~= nil or text:find("➕", 1, true) ~= nil or text:find("⏳", 1, true) ~= nil or text:find("🛫", 1, true) ~= nil
		local name = text:match("%s+%^[%w%-]+%s*$") or ""
		text = text:sub(1, #text - #name)
		local function finished(new) return content:sub(1, task.from_source) .. new .. content:sub(task.to_source + 1) end
		if doing.is == "remove" then
			local from, to = task.from_source, task.to_source + #(content:match("^\r?\n", task.to_source + 1) or "")
			return content:sub(1, from) .. content:sub(to + 1), nil
		elseif doing.is == "finish" then
			if not task.is_done then
				box = "x"
				if uses_dates then text = text .. " ✅ " .. date_written((clock.at(clock.now()))) end
			end
		elseif doing.is == "reopen" then
			box = " "
			local _, without = take_date(text, "done")
			text = without
		else
			local changes = doing.changes
			local title, notes, due, priority, labels = changes.title, changes.notes, changes.due, changes.priority, changes.labels
			if notes and notes ~= "" then return nil, "a task in Obsidian has no notes of its own" end
			if due and due.is == "time" then return nil, "a task in Obsidian is due on a day, not at a time" end
			-- What stands behind the text, in its order.
			local signs = {}
			--: is(signs, List(String))
			for _, one in ipairs(DATES) do signs[#signs + 1] = one[2] end
			for _, one in ipairs(PRIORITIES) do signs[#signs + 1] = one[2] end
			signs[#signs + 1] = AGAIN
			local at = #text + 1
			for _, sign in ipairs(signs) do at = math.min(at, text:find("%s*" .. sign) or at) end
			local head, tail = text:sub(1, at - 1), text:sub(at)
			if labels then
				for _, one in ipairs(labels) do
					local tag, ends = M.take_tag(one, 1)
					if not tag or ends ~= #one + 1 then return nil, ("%q can't be a tag in Obsidian"):format(one) end
				end
			end
			if title and (title:find("[\r\n]") or not title:find("%S")) then return nil, "a task is one line with a text" end
			if title or labels then
				head = title and noted.typed(title, OWN) or noted.typed(task.title, OWN)
				for _, one in ipairs(labels or task.labels) do head = head .. " #" .. one end
			end
			if priority or changes.is_without_priority then
				for _, one in ipairs(PRIORITIES) do tail = tail:gsub("%s*" .. (one[2] or "") .. "\239?\184?\143?", "") end
				if priority then tail = " " .. (priority == "high" and "⏫" or priority == "normal" and "🔼" or "🔽") .. tail end
			end
			if due or changes.is_without_due then
				local _, without = take_date(tail, "due")
				tail = without
				if due and due.is == "day" then tail = tail .. " 📅 " .. date_written(due.day) end
			end
			text = head .. tail
		end
		return finished(before .. box .. "] " .. text .. name), nil
	end } --: is(own, keepings.Notation)
	return own
end
--: is_function(M.notation, { Options }, { keepings.Notation })

-- What a vault needs to be opened. unfinished: as in notes.kept
--: Vault = { tools = results.Tools, clock = day_names.Clock, name = String, folder = folders.Folder, unfinished = Optional(kept.Unfinished) }
function M.open(vault, told)
	--: is(vault, Vault); is(told, results.Told(notebooks.Notebook))
	local steps, tools = results.steps(), vault.tools
	steps.now(in_folder.read(tools, vault.folder, M.settings_needed({}), function(first)
		if first.is ~= "done" then return told(first) end
		local settings = first.value
		steps.now(in_folder.read(tools, vault.folder, M.settings_needed(settings), function(more)
			if more.is ~= "done" then return told(more) end
			for path, content in pairs(more.value) do settings[path] = content end
			-- "./": beside the note that shows it; but here it's for all of them.
			local files_in = (schema.text(fields_of(settings, APP).attachmentFolderPath) or ""):gsub("^%./.*$", ""):gsub("^/+", ""):gsub("/+$", "")
			local keeping = in_folder.keeping({ tools = tools, unix_time = vault.clock.now, folder = vault.folder, is_note = M.is_note, is_hidden = M.is_hidden, trash = ".trash", files_in = files_in })
			told(results.done(kept({ tools = tools, name = vault.name, keeping = keeping, notation = M.notation({ tools = tools, clock = vault.clock, settings = settings }), unfinished = vault.unfinished })))
		end))
	end))
	return steps.running
end
--: is_function(M.open, { Vault, results.Told(notebooks.Notebook) }, { results.Running })

return M
