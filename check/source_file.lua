-- What the commands share: showing where in a source something is, and the errors of the parser, of names.lua and of the
-- type checker, which all have the same form:
--
-- problem = { file, from, to, message, text?, places?, also?, core? }
--   message: one line that says all that is important by itself. from, to: the bytes that it is about
--   text: more about that place, for those who see the code
--   places: others that explain why, { file?, from, to, text? } or { line, from, to, text? }[]. Without a file it is that
--     of the problem. line: text that is in no file, such as the parameters of a library function; from, to: bytes of it
--   also: where else the same mistake shows, { file?, from, to }[]
--   core: see typecheck.lua
local source_file = {}

local TAB = "    "
-- What is shown of a longer line, and how much of that comes before the place.
local WIDTH, BEFORE = 160, 60

-- The first byte of each line of the source that was asked for last, with the line ends of LuaJIT.
local last_source, last_starts

local function line_starts(source)
	if source ~= last_source then
		local starts, start = { 1 }, 1
		while true do
			local at = source:find("[\r\n]", start)
			if not at then
				break
			end
			local pair = source:sub(at, at + 1)
			start = at + ((pair == "\r\n" or pair == "\n\r") and 2 or 1)
			starts[#starts + 1] = start
		end
		last_source, last_starts = source, starts
	end
	return last_starts
end

-- The number of the line of a byte, counted from 1, and its first byte.
local function line_of(source, position)
	local starts = line_starts(source)
	local low, high = 1, #starts
	while low < high do
		local middle = math.ceil((low + high) / 2)
		if starts[middle] <= position then
			low = middle
		else
			high = middle - 1
		end
	end
	return low, starts[low]
end

function source_file.line(source, position)
	return (line_of(source, position))
end

-- The line and column of a byte, both counted from 1.
function source_file.place(source, position)
	local line, start = line_of(source, position)
	return line .. ":" .. position - start + 1
end

-- How many columns a text takes, if each character takes one.
local function width(text)
	return #text:gsub("[\128-\191]", "")
end

local function expand(text)
	return (text:gsub("\t", TAB))
end

-- The part of a line to show, and how many of its bytes are before that.
local function window(text, from)
	if #text <= WIDTH then
		return text, 0
	end
	local first = math.max(1, math.min(from - BEFORE, #text - WIDTH + 1))
	while first > 1 and text:find("^[\128-\191]", first) do
		first = first - 1
	end
	local last = math.min(#text, first + WIDTH - 1)
	while last < #text and text:find("^[\128-\191]", last + 1) do
		last = last + 1
	end
	return text:sub(first, last), first - 1
end

-- "also in lines 3, 5 and 8", without the line of the problem itself, or nothing
local function also_text(problem, own_line, sources)
	local seen, texts, more = {}, {}, 0
	for _, place in ipairs(problem.also) do
		local file = place.file or problem.file
		local line = line_of(sources(file), place.from)
		local text = file == problem.file and tostring(line) or file .. ":" .. line
		if not seen[text] and text ~= tostring(own_line) then
			seen[text] = true
			if #texts < 5 then
				texts[#texts + 1] = text
			else
				more = more + 1
			end
		end
	end
	if #texts == 0 then
		return nil
	end
	local lines = texts[1]:find(":") and "" or texts[2] and not texts[2]:find(":") and "lines " or "line "
	local last = more > 0 and more .. " more" or #texts > 1 and table.remove(texts)
	return "also in " .. lines .. table.concat(texts, ", ") .. (last and " and " .. last or "")
end

-- A problem as text for a terminal: "file:line:col: error: message", and below it the code. sources(file) -> its bytes
function source_file.show(problem, sources)
	local source = sources(problem.file)
	local own_line = line_of(source, problem.from)
	local text = problem.text
	local also = problem.also and also_text(problem, own_line, sources)
	if also then
		text = text and text .. "; " .. also or also
	end

	-- What to show: { file, line?, number, code, from, to, text? }[]. The file of the problem comes first, then the others
	-- in the order in which they are needed, each from its start to its end.
	local shown, order = {}, { [problem.file] = 1 }
	local function add(file, place, place_text)
		if place.line then
			shown[#shown + 1] = { file = "", number = 0, code = place.line, from = place.from, to = place.to, text = place_text }
			return
		end
		local whole = sources(file)
		local number, start = line_of(whole, place.from)
		local code = whole:match("^[^\r\n]*", start)
		if not order[file] then
			order[file], order[#order + 1] = #order + 2, file
		end
		shown[#shown + 1] = { file = file, number = number, code = code, from = place.from - start + 1,
			to = math.min(place.to - start + 1, #code), text = place_text, index = #shown }
	end
	order[""] = 0
	add(problem.file, problem, text)
	for _, place in ipairs(problem.places or {}) do
		add(place.file or problem.file, place, place.text)
	end
	table.sort(shown, function(a, b)
		if a.file ~= b.file then
			return order[a.file] < order[b.file]
		elseif a.number ~= b.number then
			return a.number < b.number
		elseif a.from ~= b.from then
			return a.from < b.from
		end
		return (a.index or 0) < (b.index or 0)
	end)

	local digits = 2
	for _, one in ipairs(shown) do
		digits = math.max(digits, #tostring(one.number))
	end
	local blank = (" "):rep(digits + 1) .. " | "
	local lines = { problem.file .. ":" .. source_file.place(source, problem.from) .. ": error: " .. problem.message }
	local before, before_offset
	for _, one in ipairs(shown) do
		local code, offset = window(one.code, one.from)
		local is_other = not before or before.file ~= one.file
		if is_other and one.file ~= "" and one.file ~= problem.file then
			lines[#lines + 1] = "  in " .. one.file .. ":"
		elseif not is_other and one.number > before.number + 2 then
			lines[#lines + 1] = (" "):rep(digits + 1) .. " :"
		end
		if is_other or one.number ~= before.number or offset ~= before_offset or one.file == "" then
			lines[#lines + 1] = ((" "):rep(digits + 1 - #tostring(one.number)) .. (one.file == "" and " " or one.number) .. " | "
				.. expand(code)):gsub("%s+$", "")
		end
		local mark = expand(code:sub(one.from - offset, one.to - offset)):gsub("%s+$", "")
		lines[#lines + 1] = blank .. (" "):rep(width(expand(code:sub(1, one.from - offset - 1))))
			.. ("^"):rep(math.max(1, width(mark))) .. (one.text and " " .. one.text or "")
		before, before_offset = one, offset
	end
	return table.concat(lines, "\n")
end

-- The same for several, with an empty line between them.
function source_file.show_all(problems, sources)
	local texts = {}
	for index, problem in ipairs(problems) do
		texts[index] = source_file.show(problem, sources)
	end
	return table.concat(texts, "\n\n")
end

return source_file
