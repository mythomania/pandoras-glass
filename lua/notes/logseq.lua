-- Graphs of Logseq that are files of Markdown (https://logseq.com): every note is an outline of blocks, and links lead to pages, and to single blocks by an id that they carry.
--
--   logseq.open({ tools, clock, name, folder, unfinished }, told): tells the notebook.Notebook. clock: day_names.clock. What is removed goes to "logseq/.recycle", as in Logseq
-- What it's made of:
--   logseq.notation({ tools, clock, settings }) -> a Notation. settings: the text of logseq/config.edn, or ""
--   logseq.settings(text) -> what counts of it. logseq.file_name(title, settings), logseq.title(file name): a page "a/b" is the file "a___b.md"
--
-- The Document has the outline as one list. What Logseq hides isn't in it: properties of blocks, which are what is said about them, dates of tasks, and the word that makes a block a task. In a link a tag is a page,
-- too: "#fruit" leads to the page "fruit", if there is one.
-- What isn't known here, and stays: whiteboards, queries and other "{{…}}", flash cards other than as text, pages in Org, and links in Logseq's own database, which is another format.
local day_names = require("notes.day_names")
local days = require("times.days")
local documents = require("documents.document")
local folders = require("folders.folder")
local hash = require("web.hash")
local html = require("documents.html")
local in_folder = require("notes.in_folder")
local keepings = require("notes.keeping")
local kept = require("notes.kept")
local markdown = require("documents.markdown")
local notebooks = require("notes.notebook")
local noted = require("notes.markdown")
local paths = require("notes.paths")
local property = require("finding.property")
local results = require("results")
local source = require("documents.source")
local tasks = require("tasks.task")

local M = {}

--: local Head = keepings.Head
--: local Index = keepings.Index
--: local Placed = keepings.Placed
--: Settings = { title_format = String, file_format = String, pages = String, journals = String, has_low_bars = Boolean, is_now = Boolean }
--: Options = { tools = results.Tools, clock = day_names.Clock, settings = String }
-- A line "name:: value". from_source, to_source: with its end. value_from: where the value begins
--: Line = { name = String, value = String, from_source = Number, to_source = Number, value_from = Number }
-- A block of the outline. from_source: of its line. text_to: where the line with its text ends. to_source: after that and all that is hidden below it, without the last line's end. indent: of the lines below
--: Outlined = { block = documents.Block, from_source = Number, text_to = Number, to_source = Number, indent = String, lines = List(Line) }

local CONFIG = "logseq/config.edn"
local folded = keepings.folded
local OPEN = { TODO = true, LATER = true, NOW = true, DOING = true, WAITING = true, WAIT = true, ["IN-PROGRESS"] = true } --: is(OPEN, Set(String))
local OVER = { DONE = true, CANCELED = true, CANCELLED = true } --: is(OVER, Set(String))
-- Those for whom others have another name.
local TOLD = { tags = property.names.tag } --: is(TOLD, Map(String, String))
local WRITTEN = { tag = "tags" } --: is(WRITTEN, Map(String, String))
-- These have several values in one line.
local SEVERAL = { tags = true, alias = true } --: is(SEVERAL, Set(String))

function M.settings(text)
	--: is(text, String)
	-- Without comments, of which there are many.
	text = ("\n" .. text):gsub("\n%s*;[^\n]*", "\n")
	local function said(name)
		--: is(name, String)
		local _, ends = text:find(":" .. name, 1, true)
		return ends and text:match('^%s+"([^"]*)"', ends + 1)
	end
	return { title_format = said("journal/page-title-format") or "MMM do, yyyy", file_format = said("journal/file-name-format") or "yyyy_MM_dd", pages = said("pages-directory") or "pages", journals = said("journals-directory") or "journals",
		has_low_bars = text:find(":file/name%-format%s+:triple%-lowbar") ~= nil, is_now = text:find(":preferred%-workflow%s+:now") ~= nil }
end
--: is_function(M.settings, { String }, { Settings })

function M.file_name(title, settings)
	--: is(title, String); is(settings, Settings)
	local name = title:gsub("[%%<>:\"\\|?*#%c]", function(sign)
		--: is(sign, String)
		return ("%%%02X"):format(sign:byte() or 0)
	end)
	return (settings.has_low_bars and name:gsub("/", "___") or name:gsub("/", "%%2F")) .. ".md"
end
--: is_function(M.file_name, { String, Settings }, { String })
function M.title(name)
	--: is(name, String)
	return noted.decoded((name:gsub("%.md$", ""):gsub("___", "/")))
end
--: is_function(M.title, { String }, { String })

--: ValueThere = { value = String, from_byte = Number, to_byte = Number }
-- "a, [[b c]], #d"
local function values_of(text)
	--: is(text, String)
	local all = {}
	--: is(all, List(ValueThere))
	local at = 1
	while at <= #text do
		local from, inner, to = text:match("^[%s,]*()#?%[%[(.-)%]%]()", at)
		if not inner then
			from, inner, to = text:match("^[%s,]*()#?([^,]-)%s*()%f[,%z]", at)
		end
		if not from or not to or not inner then return all end
		if inner:find("%S") then all[#all + 1] = { value = inner, from_byte = from, to_byte = to } end
		at = math.max(to, at + 1)
	end
	return all
end
--: is_function(values_of, { String }, { List(ValueThere) })

-- What stands at `at`, the first byte of a line, if nobody is to see it: a property, or nil and where it ends, or nil.
local function hidden_line(content, at)
	--: is(content, String); is(at, Number)
	local from, name, value_from, value, to = content:match("^[ \t]*()([%w_][%w_./%-]*)::[ \t]?()([^\n]*)()", at)
	if from and name and value_from and value and to then
		return { name = name:lower(), value = value:match("^(.-)%s*$") or "", from_source = at - 1, to_source = to - 1, value_from = value_from - 1 }, to - 1
	end
	local ends = content:match("^[ \t]*DEADLINE: *<[^>\n]*>[ \t]*\r?()", at) or content:match("^[ \t]*SCHEDULED: *<[^>\n]*>[ \t]*\r?()", at)
	if ends then return nil, ends - 1 end
	if content:find("^[ \t]*:LOGBOOK:", at) then
		ends = content:match(":END:[ \t]*\r?()", at)
		if ends then return nil, ends - 1 end
	end
	return nil, nil
end
--: is_function(hidden_line, { String, Number }, { Optional(Line), Optional(Number) })

-- The properties of the page: the first lines, or those of the first block if it has nothing else. next_at: the byte before what follows, with an empty line
local function page_lines(content)
	--: is(content, String)
	local at, lines, is_block = 1, {}, false
	--: is(lines, List(Line))
	local after = content:match("^%-[ \t]+()[%w_][%w_./%-]*::")
	if after then at, is_block = after, true end
	while at <= #content do
		local line, ends = hidden_line(content, at)
		if not line or not ends or is_block and #lines > 0 and not content:find("^[ \t]", at) then break end
		if at == after then line.from_source = 0 end
		at = ends + 1
		if content:sub(at, at) == "\n" then at = at + 1 end
		line.to_source = at - 1
		lines[#lines + 1] = line
	end
	return lines, at - 1, is_block
end
--: is_function(page_lines, { String }, { List(Line), Number, Boolean })

local function property_of(line)
	--: is(line, Line)
	local all, name = {}, TOLD[line.name] or line.name
	--: is(all, List(property.Property))
	if SEVERAL[line.name] then for _, one in ipairs(values_of(line.value)) do all[#all + 1] = { is = "text", name = name, text = one.value } end
	elseif line.value == "true" or line.value == "false" then all[1] = { is = "yes or no", name = name, is_so = line.value == "true" }
	elseif line.value:find("^%-?%d+$") or line.value:find("^%-?%d+%.%d+$") then all[1] = { is = "number", name = name, number = tonumber(line.value) or 0 }
	else all[1] = { is = "text", name = name, text = line.value } end
	return all
end
--: is_function(property_of, { Line }, { List(property.Property) })
local function properties_of(lines)
	--: is(lines, List(Line))
	local all = {}
	--: is(all, List(property.Property))
	for _, line in ipairs(lines) do for _, one in ipairs(property_of(line)) do all[#all + 1] = one end end
	return all
end
--: is_function(properties_of, { List(Line) }, { List(property.Property) })

-- How it's written; nil and why if it would be another one.
local function value_written(one)
	--: is(one, property.Property)
	if one.is == "number" then return ("%.14g"):format(one.number), nil
	elseif one.is == "yes or no" then return one.is_so and "true" or "false", nil
	elseif one.is == "time" then return nil, "it has days and times without a zone, as texts" end
	local text, name = one.text, WRITTEN[one.name] or one.name
	if text:find("[\r\n]") or text:find("^%s") or text:find("%s$") or text == "" then return nil, "a value in Logseq is a text in one line" end
	if SEVERAL[name] then
		if text:find("%]%]") or text:find("%[%[") then return nil, ("%q can't be a page in Logseq"):format(text) end
		return text:find("[,#]") and "[[" .. text .. "]]" or text, nil
	end
	local again = property_of({ name = name, value = text, from_source = 0, to_source = 0, value_from = 0 })[1]
	if not again or again.is ~= "text" then return nil, ("%q isn't a text in Logseq, but a number, or a yes or no"):format(text) end
	return text, nil
end
--: is_function(value_written, { property.Property }, { Optional(String), Optional(String) })

local function same(a, b)
	--: is(a, property.Property); is(b, property.Property)
	if a.is == "text" and b.is == "text" then return a.text == b.text elseif a.is == "number" and b.is == "number" then return a.number == b.number
	elseif a.is == "yes or no" and b.is == "yes or no" then return a.is_so == b.is_so else return false end
end
--: is_function(same, { property.Property, property.Property }, { Boolean })

-- These lines with other properties: each without what is before it and without its end. A line that stays says exactly what it said.
local function changed_lines(content, lines, taken, put)
	--: is(content, String); is(lines, List(Line)); is(taken, List(property.Property)); is(put, List(property.Property))
	local out, of = {}, {}
	--: is(out, List({ name = String, text = String, values = Optional(List(property.Property)) })); is(of, Map(String, Number))
	for i, line in ipairs(lines) do
		local text = content:sub(line.from_source + 1, line.to_source):gsub("^%-?[ \t]*", ""):gsub("\r?\n$", "")
		out[i], of[line.name] = { name = line.name, text = text, values = nil }, i
	end
	local function values_at(name)
		--: is(name, String)
		local number, line = of[name], nil
		--: is(line, Optional(Line))
		if not number then
			number = #out + 1
			out[number], of[name] = { name = name, text = "", values = {} }, number
		end
		line = lines[number]
		local own = out[number]
		if not own then return {} end
		local values = own.values or line and property_of(line) or {}
		own.values = values
		return values
	end
	--: is_function(values_at, { String }, { List(property.Property) })
	for _, one in ipairs(taken) do
		local values, found = values_at(WRITTEN[one.name] or one.name), nil
		--: is(found, Optional(Number))
		for i, own in ipairs(values) do if not found and same(own, one) then found = i end end
		if not found then return nil, "it has no such " .. one.name end
		table.remove(values, found)
	end
	for _, one in ipairs(put) do
		local name = WRITTEN[one.name] or one.name
		if not name:find("^[%w_][%w_./%-]*$") or name ~= name:lower() then return nil, ("%q can't be the name of a property in Logseq: it's one word in small letters"):format(name) end
		local values = values_at(name)
		if #values > 0 and not SEVERAL[name] then return nil, "it can have only one " .. name end
		values[#values + 1] = one
	end
	local texts = {}
	--: is(texts, List(String))
	for _, own in ipairs(out) do
		local values = own.values
		if not values then texts[#texts + 1] = own.text
		elseif #values > 0 then
			local all = {}
			--: is(all, List(String))
			for i, one in ipairs(values) do
				local value, why = value_written(one)
				if not value then return nil, why end
				all[i] = value
			end
			texts[#texts + 1] = own.name .. ":: " .. table.concat(all, ", ")
		end
	end
	return texts, nil
end
--: is_function(changed_lines, { String, List(Line), List(property.Property), List(property.Property) }, { Optional(List(String)), Optional(String) })

-- How Markdown is read there.
local LETTERS = "\n:"
for i = 1, 255 do if string.char(i):find("[%w_ \t]") then LETTERS = LETTERS .. string.char(i) end end
local function marker_of(text)
	--: is(text, String)
	local word = text:match("^([%u%-]+)%f[%s%z]")
	return word and (OPEN[word] or OVER[word]) and word or nil
end
--: is_function(marker_of, { String }, { Optional(String) })
local function hide(run, from, to)
	--: is(run, markdown.Run); is(from, Number); is(to, Number)
	run.mark(function() return nil end, from, to, to, to)
	return to
end
--: is_function(hide, { markdown.Run, Number, Number }, { Number })
local hidden = { first = LETTERS, read = function(text, at, run)
	local is_first = at == 1
	if not is_first and text:sub(at, at) ~= "\n" then return nil end
	local from, last = is_first and 1 or at + 1, nil
	--: is(last, Optional(Number))
	while from <= #text do
		local _, ends = hidden_line(text, from)
		if not ends then break end
		last, from = ends + 1, ends + 2
	end
	if last then return hide(run, at, is_first and math.min(last + 1, #text + 1) or last) end
	if not is_first then return nil end
	local word = marker_of(text)
	if not word then return nil end
	return hide(run, 1, text:match("^[%u%-]+%s+%[#[ABC]%]%s*()") or text:match("^[%u%-]+%s*()") or 1)
end } --: is(hidden, markdown.SpanRule)

local function link_mark(address, is_embedded)
	--: is(address, String); is(is_embedded, Boolean)
	return function(from_byte, to_byte)
		if is_embedded then return { is = "embedded", from_byte = from_byte, to_byte = to_byte, address = address } end
		return { is = "link", from_byte = from_byte, to_byte = to_byte, address = address, title = nil }
	end
end
--: is_function(link_mark, { String, Boolean }, { markdown.Make })
local references = { first = "[({", read = function(text, at, run)
	-- [text]([[Page]]) and [text](((id)))
	local inner, to, target, after = text:match("^%[([^%[%]\n]*)()%]%(%s*(%[%[[^%[%]\n]+%]%])%s*%)()", at)
	if not target then inner, to, target, after = text:match("^%[([^%[%]\n]*)()%]%(%s*(%(%([%x%-]+%)%))%s*%)()", at) end
	if inner and to and target and after then
		run.mark(link_mark(target, false), at, at + 1, to, after)
		run.say(inner, at + 1, to, true, "wiki")
		return after
	end
	target, after = text:match("^%(%(([%x%-]+)%)%)()", at)
	if target and after and #target == 36 then
		run.mark(link_mark("((" .. target:lower() .. "))", false), at, at + 2, after - 2, after)
		run.say(target, at + 2, after - 2, true, "wiki")
		return after
	end
	target, after = text:match("^{{%s*embed%s+(%[%[[^%[%]\n]+%]%])%s*}}()", at)
	if not target then target, after = text:match("^{{%s*embed%s+(%(%([%x%-]+%)%))%s*}}()", at) end
	if not target or not after then return nil end
	run.mark(link_mark(target, true), at, at, after, after)
	run.say(target:sub(3, -3), at, after, false, "wiki")
	return after
end } --: is(references, markdown.SpanRule)

local function take_tag(text, at)
	--: is(text, String); is(at, Number)
	local name, after = text:match("^%[%[([^%[%]\n]+)%]%]()", at)
	if name and after then return name, after end
	name = text:match("^[^%s#,.!?;'\"()%[%]{}:|`*~]+[^%s#,!?;'\"()%[%]{}|`*~]*", at)
	if not name then return nil, nil end
	name = name:gsub("[.:]+$", "")
	return name ~= "" and name or nil, at + #name
end
--: is_function(take_tag, { String, Number }, { Optional(String), Optional(Number) })

-- The first lines of the page say something about it.
local first_lines = { read = function(lines, number)
	local line = lines[number]
	if number ~= 1 or not line or line.from ~= 0 then return nil end
	while line and line.text:find("^[%w_][%w_./%-]*::") do
		number = number + 1
		line = lines[number]
	end
	return number > 1 and number or nil
end, ends_paragraph = function() return false end } --: is(first_lines, markdown.BlockRule)

local OWN = { around = function(mark, under, text, lose)
	if mark.is == "tag" then return { opening = "", closing = "", instead = under } end
	local target = nil
	--: is(target, Optional(String))
	if mark.is == "link" then target = mark.address elseif mark.is == "embedded" then target = mark.address else target = nil end
	if target then
		if target:find("^%[%[.*%]%]$") or target:find("^%(%(.*%)%)$") then
			if mark.is == "embedded" then return { opening = "{{embed " .. target .. "}}", closing = "", instead = "" } end
			if under == target:sub(3, -3) then return { opening = target, closing = "", instead = "" } end
			return { opening = "[", closing = "](" .. target .. ")", instead = nil }
		end
	end
	return noted.around(mark, under, text, lose)
end, guard = function(text)
	-- "\[ … \]" would be a formula, so only the opening one is guarded.
	local said = text:gsub("\\%]", "]"):gsub("%f[^%s%z(]#(%S)", "\\#%1"):gsub("%(%(", "\\(("):gsub("{{", "\\{{"):gsub("==", "\\=\\="):gsub("%^%^", "\\^^")
	said = ("\n" .. said):gsub("(\n[%w_][%w_./%-]*)::", "%1\\::")
	return (said:sub(2))
end } --: is(OWN, markdown.Own)
local PARTS = noted.parts({ first_lines }, { hidden, references, noted.wikilink, noted.highlight("=="), noted.highlight("^^"), noted.tag(take_tag) }, OWN, false)

-- All blocks of the outline, from the first to the last. A block that is no item of a list is none.
local function outline_of(document, reading, content)
	--: is(document, documents.Document); is(reading, source.Reading); is(content, String)
	local all = {}
	--: is(all, List(Outlined))
	local function look(blocks)
		--: is(blocks, List(documents.Block))
		for _, block in ipairs(blocks) do
			if block.is == "list" then
				for _, item in ipairs(block.items) do
					local first = item.blocks[1]
					local at = first and reading.blocks_at[first]
					if first and at then
						local from, text_to = noted.line(content, at.from_source)
						local line = content:sub(from + 1, text_to)
						local before = line:match("^([ \t]*)[-*+]")
						if before then
							local own = { block = first, from_source = from, text_to = text_to, to_source = text_to, indent = before .. "  ", lines = {} } --: is(own, Outlined)
							local next_at = text_to
							-- One that says only what it is, such as "- id:: x".
							local own_line = hidden_line(content, from + 1 + #(line:match("^[ \t]*[-*+][ \t]*") or ""))
							if own_line then own.lines[1] = own_line end
							while true do
								local start = content:match("^\r?\n()", next_at + 1)
								if not start then break end
								local more, ends = hidden_line(content, start)
								if not ends then break end
								if more then own.lines[#own.lines + 1] = more end
								next_at = ends
								if content:sub(ends, ends) == "\r" then next_at = ends - 1 end
							end
							own.to_source = next_at
							all[#all + 1] = own
							local word = marker_of(line:match("^[ \t]*[-*+][ \t]+(.*)$") or "")
							if word then item.is_checked = OVER[word] == true end
						end
					end
					local go = look
					go(item.blocks)
				end
			else continue end
		end
	end
	--: is_function(look, { List(documents.Block) }, {})
	look(document.blocks)
	return all
end
--: is_function(outline_of, { documents.Document, source.Reading, String }, { List(Outlined) })

local function timestamp(content, word)
	--: is(content, String); is(word, String)
	local _, before = content:find(word .. ": *<")
	if not before then return nil, nil, nil end
	local year, month, day, rest = content:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)([^>\n]*)>", before + 1)
	local own = { year = tonumber(year or "") or 0, month = tonumber(month or "") or 0, day = tonumber(day or "") or 0 } --: is(own, days.Day)
	if not rest or not days.is_real(own) then return nil, nil, nil end
	local hour, minute = rest:match("(%d%d?):(%d%d)")
	return own, hour and minute and { hour = tonumber(hour) or 0, minute = tonumber(minute) or 0 } or nil, rest
end
--: is_function(timestamp, { String, String }, { Optional(days.Day), Optional({ hour = Number, minute = Number }), Optional(String) })
local WEEKDAYS = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local PRIORITIES = { A = "high", B = "normal", C = "low" } --: is(PRIORITIES, Map(String, tasks.Priority))

local function outlined(blocks, lose)
	--: is(blocks, List(documents.Block)); is(lose, html.Lose)
	local out = {}
	--: is(out, List(String))
	local function put(block, marker, depth, more)
		--: is(block, documents.Block); is(marker, String); is(depth, Number); is(more, String)
		local tabs, is_first = ("\t"):rep(depth), true
		for line in (markdown.written({ block }, lose, 1, OWN):gsub("\n+$", "") .. "\n"):gmatch("([^\n]*)\n") do
			-- What would be a task without being meant as one.
			if is_first and marker == "" and marker_of(line) then line = line:gsub("^(%S+) ", "%1\194\160") end
			out[#out + 1] = tabs .. (is_first and "- " .. marker or "  ") .. line
			if is_first and more ~= "" then out[#out + 1] = tabs .. "  " .. more end
			is_first = false
		end
	end
	--: is_function(put, { documents.Block, String, Number, String }, {})
	local function items(list, depth)
		--: is(list, documents.ListBlock); is(depth, Number)
		for _, item in ipairs(list.items) do
			local marker = item.is_checked == true and "DONE " or item.is_checked == false and "TODO " or ""
			local is_first = true
			for _, block in ipairs(item.blocks) do
				if block.is == "list" then
					if is_first then out[#out + 1] = ("\t"):rep(depth) .. "- " .. marker end
					local go = items
					go(block, depth + 1)
				else
					if not is_first then lose("that something belongs to the same item", "in Logseq it's a block of its own, below it") end
					put(block, is_first and marker or "", is_first and depth or depth + 1, is_first and list.is_numbered and "logseq.order-list-type:: number" or "")
				end
				is_first = false
			end
			if is_first then out[#out + 1] = ("\t"):rep(depth) .. "- " .. marker end
		end
	end
	--: is_function(items, { documents.ListBlock, Number }, {})
	for _, block in ipairs(blocks) do if block.is == "list" then items(block, 0) else put(block, "", 0, "") end end
	return #out > 0 and table.concat(out, "\n") or "-"
end
--: is_function(outlined, { List(documents.Block), html.Lose }, { String })

local function typed(text)
	--: is(text, String)
	local blocks = {}
	--: is(blocks, List(documents.Block))
	for part in (text:gsub("\r\n?", "\n"):gsub("\n[ \t]*\n%s*", "\0") .. "\0"):gmatch("(.-)%z") do
		local own = part:match("^%s*(.-)%s*$") or ""
		if own ~= "" then blocks[#blocks + 1] = { is = "paragraph", text = own:gsub("[ \t]*\n[ \t]*", "\n"), marks = {} } end
	end
	return outlined(blocks, function() end)
end
--: is_function(typed, { String }, { String })
local function appended(content, text)
	--: is(content, String); is(text, String)
	-- An empty page is one block without anything.
	if not content:find("[^%s%-]") then return text .. "\n" end
	return content .. (content:find("\n$") and "" or "\n") .. text .. "\n"
end

function M.notation(options)
	--: is(options, Options)
	local tools, clock, settings = options.tools, options.clock, M.settings(options.settings)
	local titles, no_titles = day_names.java(settings.title_format)
	local files, no_files = day_names.java(settings.file_format)
	local has_days = titles ~= nil and files ~= nil

	local function day_at(key)
		--: is(key, String)
		if paths.folder(key) ~= settings.journals or not files then return nil end
		return files.read((paths.split(paths.name(key))))
	end
	--: is_function(day_at, { String }, { Optional(days.Day) })

	local function read(key, content)
		--: is(key, String); is(content, String)
		local document, reading, why = noted.open(tools, content, PARTS)
		if not document or not reading then return nil, why end
		local lines, _, is_block = page_lines(content)
		local day, title = day_at(key), nil
		--: is(title, Optional(String))
		for _, line in ipairs(lines) do if line.name == "title" and line.value ~= "" then title = line.value end end
		if not title then title = day and titles and titles.write(day) or M.title(paths.name(key)) end
		local links, sayings, all = noted.links(document, reading), {}, {}
		--: is(sayings, List(notebooks.Saying)); is(all, List(keepings.RawTask))
		for _, block in ipairs(documents.texts(document.blocks)) do
			for _, mark in ipairs(block.marks) do
				if mark.is ~= "tag" then continue end
				local at = reading.marks[mark]
				if at then
					links[#links + 1] = { block = block, from_byte = mark.from_byte, to_byte = mark.to_byte, property_name = nil, is_embedded = false, address = "#" .. mark.name, from_source = at.from_source, to_source = at.to_source }
				end
			end
		end
		local function link_lines(its)
			--: is(its, List(Line))
			for _, line in ipairs(its) do
				local function add(address, from, to)
					--: is(address, String); is(from, Number); is(to, Number)
					links[#links + 1] = { block = nil, from_byte = 0, to_byte = 0, property_name = TOLD[line.name] or line.name, is_embedded = false, address = address, from_source = line.value_from + from - 1, to_source = line.value_from + to - 1 }
				end
				if line.name == "tags" then for _, one in ipairs(values_of(line.value)) do add("[[" .. one.value .. "]]", one.from_byte, one.to_byte) end
				-- An alias is another name of this one, and leads nowhere.
				elseif line.name ~= "alias" then for from, target, to in line.value:gmatch("()%[%[([^%[%]]+)%]%]()") do add("[[" .. target .. "]]", from, to) end end
			end
		end
		link_lines(lines)
		for i, own in ipairs(outline_of(document, reading, content)) do
			local is_page = i == 1 and is_block
			if #own.lines > 0 and not is_page then
				sayings[#sayings + 1] = { block = own.block, properties = properties_of(own.lines) }
				link_lines(own.lines)
			end
			local text = content:sub(own.from_source + 1, own.text_to):match("^[ \t]*[-*+][ \t]+(.*)$") or ""
			local word = marker_of(text)
			if word then
				local all_of_it = content:sub(own.from_source + 1, own.to_source)
				local rest, labels = text:sub(#word + 1):gsub("^%s+", ""), {}
				--: is(labels, List(String))
				local letter = rest:match("^%[#([ABC])%]")
				if letter then rest = rest:sub(5):gsub("^%s+", "") end
				rest = (" " .. rest):gsub("(%s)#(%S.*)", "%1#%2")
				local kept_text, at = {}, 1
				--: is(kept_text, List(String))
				while at <= #rest do
					local name, ends = nil, nil
					--: is(name, Optional(String)); is(ends, Optional(Number))
					if rest:find("^%s#", at) then name, ends = take_tag(rest, at + 2) end
					if name and ends then labels[#labels + 1], at = name, ends else kept_text[#kept_text + 1], at = rest:sub(at, at), at + 1 end
				end
				local day_due, time, repeats = timestamp(all_of_it, "DEADLINE")
				local due = nil
				--: is(due, Optional(tasks.Due))
				if day_due and time then due = { is = "time", unix_seconds = clock.from(day_due, time.hour, time.minute), zone_name = nil } elseif day_due then due = { is = "day", day = day_due } end
				local _, _, more = timestamp(all_of_it, "SCHEDULED")
				local again = ((repeats or "") .. (more or "")):find("%+%d") ~= nil
				all[#all + 1] = { block = own.block, title = noted.said(table.concat(kept_text):gsub("%s+", " "):match("^ ?(.-) ?$") or "", PARTS), due = due, priority = letter and PRIORITIES[letter] or nil, labels = labels, is_done = OVER[word] == true,
					done_at_unix_seconds = nil, comes_back = again, can_finish = not again, from_source = own.from_source, to_source = own.to_source }
			end
		end
		return { title = title, properties = noted.with_tags(properties_of(lines), document), day = day, document = document, reading = reading, links = links, sayings = sayings, tasks = all }, nil
	end
	--: is_function(read, { String, String }, { Optional(keepings.Read), Optional(String) })

	local function page(index, key, title)
		--: is(index, Index); is(key, String); is(title, String)
		local name = folded(title:match("^%s*(.-)%s*$") or "")
		for _, head in ipairs(index.called[name] or {}) do if folded(head.read.title) == name then return { is = "note", key = head.key, part = nil } end end
		local other = (index.called[name] or {})[1]
		if other then return { is = "note", key = other.key, part = nil } end
		return { is = "nothing yet", title = title }
	end
	--: is_function(page, { Index, String, String }, { keepings.Meaning })
	local function meaning(index, key, address)
		--: is(index, Index); is(key, String); is(address, String)
		local title = address:match("^%[%[(.*)%]%]$") or address:match("^#(.*)$")
		if title then return page(index, key, title) end
		local id = address:match("^%(%((.*)%)%)$")
		if id then
			local head = (index.called["((" .. id:lower() .. "))"] or {})[1]
			if not head then return { is = "unknown", why = "no block has this id" } end
			return { is = "note", key = head.key, part = id:lower() }
		end
		if address:find("^%a[%w+.%-]*:") or address:find("^//") then return { is = "address", address = address } end
		local path = paths.resolve(paths.folder(key), noted.decoded(address))
		if path and index.by_key[path] then return { is = "note", key = path, part = nil } end
		if path and index.files[path] then return { is = "file", key = path } end
		return { is = "unknown", why = "there is no such file" }
	end
	--: is_function(meaning, { Index, String, String }, { keepings.Meaning })

	local function target_of(index, meant)
		--: is(index, Index); is(meant, keepings.Meaning)
		if meant.is == "note" then
			if meant.part then return "((" .. meant.part .. "))" end
			local head = index.by_key[meant.key]
			return head and "[[" .. head.read.title .. "]]"
		elseif meant.is == "nothing yet" then return "[[" .. meant.title .. "]]"
		else return nil end
	end
	--: is_function(target_of, { Index, keepings.Meaning }, { Optional(String) })
	local function problem_of_title(title)
		--: is(title, String)
		if not title:find("%S") or title:find("^%s") or title:find("%s$") then return "a page needs a name, without spaces around it" end
		if title:find("[%[%]\r\n]") then return "brackets can't be in the name of a page in Logseq" end
		if title:find("^/") or title:find("/$") or title:find("___", 1, true) then return "this can't be the name of a page in Logseq" end
		if #title > 180 then return "this is too long for a name of a file" end
		return nil
	end
	--: is_function(problem_of_title, { String }, { Optional(String) })

	local function link(index, key, meant, text, is_embedded)
		--: is(index, Index); is(key, String); is(meant, keepings.Meaning); is(text, String); is(is_embedded, Boolean)
		if text:find("[%[%]\n]") then return nil, "this text can't be in a link in Logseq" end
		if meant.is == "file" then return (is_embedded and "!" or "") .. "[" .. text .. "](" .. noted.encoded(paths.relative(paths.folder(key), meant.key)) .. ")", nil end
		if meant.is == "address" then return (is_embedded and "!" or "") .. "[" .. text .. "](" .. noted.outside(meant.address) .. ")", nil end
		local problem = nil
		--: is(problem, Optional(String))
		if meant.is == "nothing yet" then problem = problem_of_title(meant.title) else problem = nil end
		local target = target_of(index, meant)
		if problem or not target then return nil, problem or "nothing can lead there" end
		if is_embedded then return "{{embed " .. target .. "}}", nil end
		if text == target:sub(3, -3) then return target, nil end
		return "[" .. text .. "](" .. target .. ")", nil
	end
	--: is_function(link, { Index, String, keepings.Meaning, String, Boolean }, { Optional(String), Optional(String) })

	local function relink(index, key, written, meant)
		--: is(index, Index); is(key, String); is(written, String); is(meant, keepings.Meaning)
		if meant.is == "file" then
			local before = written:match("^(!?%[.*%]%()")
			return before and before .. noted.encoded(paths.relative(paths.folder(key), meant.key)) .. ")", "a link to a file can't be changed here"
		end
		local target = target_of(index, meant)
		if not target then return nil, "nothing can lead there" end
		-- "%" means something in what is put in.
		local own = target:gsub("%%", "%%%%")
		if written:find("^#") then return "#" .. (take_tag(target:sub(3, -3), 1) == target:sub(3, -3) and target:sub(3, -3) or target), nil end
		if written:find("%[%[.-%]%]") then return (written:gsub("%[%[[^%[%]]*%]%]", own, 1)), nil end
		if written:find("%(%(.-%)%)") then return (written:gsub("%(%([^()]*%)%)", own, 1)), nil end
		if written:find("%]%(") then return (written:gsub("%]%([^()]*%)$", "](" .. own .. ")")), nil end
		-- One of several in a property.
		return target:sub(3, -3):find("[,#]") and target or target:sub(3, -3), nil
	end
	--: is_function(relink, { Index, String, String, keepings.Meaning }, { Optional(String), Optional(String) })

	local function id_of(properties)
		--: is(properties, List(property.Property))
		for _, one in ipairs(properties) do if one.name == "id" and one.is == "text" then return one.text:lower() end end
		return nil
	end
	--: is_function(id_of, { List(property.Property) }, { Optional(String) })
	-- The block of the outline that this is in.
	local function around(content, read_, block)
		--: is(content, String); is(read_, keepings.Read); is(block, documents.Block)
		local at = read_.reading.blocks_at[block]
		local found = nil
		--: is(found, Optional(Outlined))
		for _, own in ipairs(outline_of(read_.document, read_.reading, content)) do
			if own.block == block or not found and at and own.from_source <= at.from_source and at.to_source <= own.text_to then found = own end
		end
		return found
	end
	--: is_function(around, { String, keepings.Read, documents.Block }, { Optional(Outlined) })
	local function break_of(content) return content:find("\r\n", 1, true) and "\r\n" or "\n" end
	--: is_function(break_of, { String }, { String })
	-- Properties are before the dates, right below the text.
	local function say(content, read_, block, taken, put)
		--: is(content, String); is(read_, keepings.Read); is(block, documents.Block); is(taken, List(property.Property)); is(put, List(property.Property))
		local own = around(content, read_, block)
		if not own then return nil, "only a block of the outline can have properties in Logseq" end
		local texts, why = changed_lines(content, own.lines, taken, put)
		if not texts then return nil, why end
		local others, at = {}, own.text_to
		--: is(others, List(String))
		if own.lines[1] and own.lines[1].from_source <= own.text_to then return nil, "this block has no text" end
		while at < own.to_source do
			local start = content:match("^\r?\n()", at + 1)
			if not start then break end
			local line, ends = hidden_line(content, start)
			if not ends then break end
			if not line then others[#others + 1] = content:sub(start, ends):gsub("\r$", "") end
			at = ends
		end
		local break_, out = break_of(content), content:sub(1, own.text_to)
		for _, text in ipairs(texts) do out = out .. break_ .. own.indent .. text end
		for _, text in ipairs(others) do out = out .. break_ .. text end
		return out .. content:sub(own.to_source + 1), nil
	end
	--: is_function(say, { String, keepings.Read, documents.Block, List(property.Property), List(property.Property) }, { Optional(String), Optional(String) })

	local function is_taken(index, title, but)
		--: is(index, Index); is(title, String); is(but, String)
		for _, head in ipairs(index.called[folded(title)] or {}) do if head.key ~= but then return true end end
		return false
	end
	--: is_function(is_taken, { Index, String, String }, { Boolean })

	local function set(content, taken, put)
		--: is(content, String); is(taken, List(property.Property)); is(put, List(property.Property))
		local lines, next_at, is_block = page_lines(content)
		local texts, why = changed_lines(content, lines, taken, put)
		if not texts then return nil, why end
		local break_, before = break_of(content), ""
		for i, text in ipairs(texts) do before = before .. (is_block and (i == 1 and "- " or "  ") or "") .. text .. break_ end
		local rest = content:sub(next_at + 1)
		if #texts == 0 then return (rest:gsub("^\r?\n", "")), nil end
		if #lines == 0 then rest = break_ .. rest end
		return before .. rest, nil
	end
	--: is_function(set, { String, List(property.Property), List(property.Property) }, { Optional(String), Optional(String) })

	local function add(index, new)
		--: is(index, Index); is(new, keepings.NewText)
		local title, day, key = new.title, new.day, nil
		--: is(key, Optional(String))
		if day then
			if not titles or not files then return nil, no_titles or no_files end
			title, key = titles.write(day), settings.journals .. "/" .. files.write(day) .. ".md"
		end
		local number = 0
		while not title do
			local own = number == 0 and "Untitled" or "Untitled " .. number
			if not is_taken(index, own, "") then title = own end
			number = number + 1
		end
		local problem = problem_of_title(title)
		if problem then return nil, problem end
		if is_taken(index, title, "") then return nil, "there is a page with this title" end
		local content, why = set((new.text == "" and "-" or new.text) .. "\n", {}, new.properties)
		if not content then return nil, why end
		return { key = key or settings.pages .. "/" .. M.file_name(title, settings), content = content }, nil
	end
	--: is_function(add, { Index, keepings.NewText }, { Optional(Placed), Optional(String) })

	local own = { read = read, names_of = function(_, read_)
		local all = { folded(read_.title) }
		--: is(all, List(String))
		for _, one in ipairs(property.texts(read_.properties, notebooks.names.alias)) do all[#all + 1] = folded(one) end
		for _, one in ipairs(read_.sayings) do
			local id = id_of(one.properties)
			if id then all[#all + 1] = "((" .. id .. "))" end
		end
		return all
	end, meaning = meaning, find_part = function(read_, part)
		for _, one in ipairs(read_.sayings) do if id_of(one.properties) == part then return one.block end end
		return nil
	end, name_part = function(content, read_, block)
		local own = around(content, read_, block)
		if not own then return nil, nil, "links in Logseq lead to a block of the outline, and this is none" end
		for _, one in ipairs(read_.sayings) do
			local id = one.block == own.block and id_of(one.properties)
			if id then return id, content, nil end
		end
		local digits = hash.hex(hash.sha1(content .. own.from_source .. clock.now()))
		local id = digits:sub(1, 8) .. "-" .. digits:sub(9, 12) .. "-4" .. digits:sub(14, 16) .. "-8" .. digits:sub(18, 20) .. "-" .. digits:sub(21, 32)
		local said, why = say(content, read_, own.block, {}, { { is = "text", name = "id", text = id } })
		if not said then return nil, nil, why end
		return id, said, nil
	end, link = link, relink = relink, retitle = function(index, head, title)
		local problem = problem_of_title(title)
		if problem then return nil, problem end
		if head.read.day then return nil, "the page of a day has the name of the day" end
		if is_taken(index, title, head.key) then return nil, "there is a page with this title" end
		local content = head.content
		for _, line in ipairs((page_lines(content))) do
			if line.name == "title" then content = content:sub(1, line.value_from) .. title .. content:sub(line.value_from + #line.value + 1) end
		end
		return { key = paths.join(paths.folder(head.key), M.file_name(title, settings)), content = content }, nil
	end, set = function(_, head, taken, put)
		local content, why = set(head.content, taken, put)
		if not content then return nil, why end
		return { key = head.key, content = content }, nil
	end, add = add, write_blocks = outlined, jot = function(index, text)
		local written = typed(text)
		if not has_days then return add(index, { title = nil, day = nil, text = written, properties = {} }) end
		local today = (clock.at(clock.now()))
		for _, head in ipairs(index.heads) do
			local day = head.read.day
			if day and days.number(day) == days.number(today) then return { key = head.key, content = appended(head.content, written) }, nil end
		end
		return add(index, { title = nil, day = today, text = written, properties = {} })
	end, has_days = has_days, say = say, do_task = function(content, task, doing)
		local break_ = break_of(content)
		local whole = content:sub(task.from_source + 1, task.to_source)
		local text, below = whole:match("^([^\r\n]*)(.*)$")
		local bullet, word, rest = (text or ""):match("^([ \t]*[-*+][ \t]+)([%u%-]+)(.*)$")
		if not text or not below or not bullet or not word or not rest then return nil, "this isn't a task" end
		rest = rest:gsub("^%s+", "")
		local indent = (bullet:match("^[ \t]*") or "") .. "  "
		if doing.is == "remove" then
			-- With what is below it.
			local at, last = task.to_source, task.to_source
			while true do
				local start = content:match("^\r?\n()", at + 1)
				if not start then break end
				local _, ends = noted.line(content, start - 1)
				local line = content:sub(start, ends)
				if line:find("%S") and #(line:match("^[ \t]*") or "") <= #(bullet:match("^[ \t]*") or "") then break end
				at = ends
				if line:find("%S") then last = ends end
			end
			local after = content:match("^\r?\n()", last + 1)
			return content:sub(1, task.from_source) .. content:sub(after or last + 1), nil
		elseif doing.is == "finish" then
			if not task.is_done then word = "DONE" end
		elseif doing.is == "reopen" then
			if task.is_done then word = settings.is_now and "LATER" or "TODO" end
		else
			local changes = doing.changes
			local title, notes, due, labels, priority = changes.title, changes.notes, changes.due, changes.labels, changes.priority
			if notes and notes ~= "" then return nil, "a task in Logseq has no notes of its own" end
			local letter = rest:match("^(%[#[ABC]%])%s*")
			if letter then rest = rest:sub(#letter + 1):gsub("^%s+", "") end
			if priority then letter = priority == "high" and "[#A]" or priority == "normal" and "[#B]" or "[#C]" elseif changes.is_without_priority then letter = nil end
			if title or labels then
				if title and (title:find("[\r\n]") or not title:find("%S")) then return nil, "a task is one line with a text" end
				rest = noted.typed(title or task.title, OWN)
				for _, one in ipairs(labels or task.labels) do
					if one:find("[%[%]\r\n]") or one == "" then return nil, ("%q can't be a tag in Logseq"):format(one) end
					rest = rest .. " #" .. (take_tag(one, 1) == one and one or "[[" .. one .. "]]")
				end
			end
			if letter then rest = letter .. " " .. rest end
			if due or changes.is_without_due then
				below = below:gsub("\r?\n[ \t]*DEADLINE: *<[^>\n]*>", "")
				if due then
					local day, hour, minute = nil, nil, nil
					--: is(day, Optional(days.Day)); is(hour, Optional(Number)); is(minute, Optional(Number))
					if due.is == "day" then day = due.day else day, hour, minute = clock.at(due.unix_seconds) end
					if day then
						below = below .. break_ .. indent .. ("DEADLINE: <%04d-%02d-%02d %s%s>"):format(day.year, day.month, day.day, WEEKDAYS[days.weekday(days.number(day))] or "", hour and minute and (" %02d:%02d"):format(hour, minute) or "")
					end
				end
			end
		end
		return content:sub(1, task.from_source) .. bullet .. word .. (rest ~= "" and " " or "") .. rest .. below .. content:sub(task.to_source + 1), nil
	end } --: is(own, keepings.Notation)
	return own
end
--: is_function(M.notation, { Options }, { keepings.Notation })

-- unfinished: as in notes.kept
--: Graph = { tools = results.Tools, clock = day_names.Clock, name = String, folder = folders.Folder, unfinished = Optional(kept.Unfinished) }
function M.open(graph, told)
	--: is(graph, Graph); is(told, results.Told(notebooks.Notebook))
	local tools = graph.tools
	return in_folder.read(tools, graph.folder, { CONFIG }, function(found)
		if found.is ~= "done" then return told(found) end
		local text = found.value[CONFIG] or ""
		local settings = M.settings(text)
		local keeping = in_folder.keeping({ tools = tools, unix_time = graph.clock.now, folder = graph.folder, is_note = function(path)
			local folder = paths.folder(path)
			return (folder == settings.pages or folder == settings.journals) and path:find("%.md$") ~= nil
		end, is_hidden = function(path) return ("/" .. path):find("/%.") ~= nil or path == "logseq" or path:sub(1, 7) == "logseq/" end, trash = "logseq/.recycle", files_in = "assets" })
		told(results.done(kept({ tools = tools, name = graph.name, keeping = keeping, notation = M.notation({ tools = tools, clock = graph.clock, settings = text }), unfinished = graph.unfinished })))
	end)
end
--: is_function(M.open, { Graph, results.Told(notebooks.Notebook) }, { results.Running })

return M
