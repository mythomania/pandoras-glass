-- What the commands share: showing where in a source something is, and the errors of the parser, of names.lua and of the
-- type checker, which all have the same form:
--
-- problem = { file, from, to, message, text?, places?, repeated_at? }
--   message: one line that says all that is important by itself. from, to: the bytes that it is about
--   text: more about that place, for those who see the code
--   places: others that explain why, { file?, from, to, text? } or { outside_line, from, to, text? }[]. Without a file it is that
--     of the problem. outside_line: text that is in no file, such as the parameters of a library function; from, to: bytes of it
--   repeated_at: where else the same mistake shows, { file?, from, to }[]
--: CodePlace = { file = Optional(String), outside_line = Optional(String), from = Number, to = Number, text = Optional(String) }
--: CodeProblem = { file = String, from = Number, to = Number, message = String, text = Optional(String), places = Optional(List(CodePlace)), repeated_at = Optional(List(CodePlace)) }
-- file_rank: when its file is shown. added_after: how many were added before it. The bytes are those of the line
--: ShownCode = { code_file = String, file_rank = Number, number_of_line = Number, line_code = String, first_byte = Number, last_byte = Number, said_there = Optional(String), added_after = Number }
--: SourceOf = Function({ String }, { String })
local source_file = {}

local TAB = "    "
-- What is shown of a longer line, and how much of that comes before the place.
local WIDTH, BEFORE = 160, 60

-- The first byte of each line of the source that was asked for last, with the line ends of LuaJIT.
local last_source, last_starts = nil, {} --: is(last_source, Optional(String)); is(last_starts, List(Number))

local function line_starts(source)
	--: is(source, String)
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
	local low, high, start = 1, #starts, 1
	while low < high do
		local middle = math.ceil((low + high) / 2)
		local later = starts[middle]
		if later and later <= position then
			low, start = middle, later
		else
			high = middle - 1
		end
	end
	return low, start
end
--: is_function(line_of, { String, Number }, { Number, Number })

function source_file.line(source, position)
	return (line_of(source, position))
end
--: is_function(source_file.line, { String, Number }, { Number })

-- The line and column of a byte, both counted from 1.
function source_file.place(source, position)
	local line, start = line_of(source, position)
	return line .. ":" .. position - start + 1
end
--: is_function(source_file.place, { String, Number }, { String })

-- How many columns a text takes, if each character takes one.
local function width(text)
	return #text:gsub("[\128-\191]", "")
end
--: is_function(width, { String }, { Number })

local function expand(text)
	return (text:gsub("\t", TAB))
end
--: is_function(expand, { String }, { String })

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
--: is_function(window, { String, Number }, { String, Number })

-- "also in lines 3, 5 and 8", without the line of the problem itself, or nothing
local function also_text(own_file, also, own_line, sources)
	local seen, texts, more = {}, {}, 0
	for _, place in ipairs(also) do
		local file = place.file or own_file
		local line = line_of(sources(file), place.from)
		local text = file == own_file and tostring(line) or file .. ":" .. line
		if not seen[text] and text ~= tostring(own_line) then
			seen[text] = true
			if #texts < 5 then
				texts[#texts + 1] = text
			else
				more = more + 1
			end
		end
	end
	local first, second = texts[1], texts[2]
	if not first then
		return nil
	end
	local lines = first:find(":") and "" or second and not second:find(":") and "lines " or "line "
	local last = more > 0 and more .. " more" or #texts > 1 and table.remove(texts)
	return "also in " .. lines .. table.concat(texts, ", ") .. (last and " and " .. last or "")
end
--: is_function(also_text, { String, List(CodePlace), Number, SourceOf }, { Optional(String) })

-- A problem as text for a terminal: "file:line:col: error: message", and below it the code. sources(file) -> its bytes
function source_file.show(problem, sources)
	local source = sources(problem.file)
	local own_line = line_of(source, problem.from)
	local text = problem.text
	local also = problem.repeated_at and also_text(problem.file, problem.repeated_at, own_line, sources)
	if also then
		text = text and text .. "; " .. also or also
	end

	-- What to show. The file of the problem comes first, then the others in the order in which they are needed, each from its start to its end.
	local shown, ranks, files = {}, { [problem.file] = 1 }, 1 --: is(shown, List(ShownCode)); is(ranks, Map(String, Number))
	local function add(file, place, place_text)
		if place.outside_line then
			shown[#shown + 1] = { code_file = "", file_rank = 0, number_of_line = 0, line_code = place.outside_line, first_byte = place.from, last_byte = place.to, said_there = place_text, added_after = 0 }
			return
		end
		local whole = sources(file)
		local number, start = line_of(whole, place.from)
		local code = whole:sub(start, (whole:find("[\r\n]", start) or #whole + 1) - 1)
		local rank = ranks[file]
		if not rank then
			files = files + 1
			rank, ranks[file] = files, files
		end
		shown[#shown + 1] = { code_file = file, file_rank = rank, number_of_line = number, line_code = code, first_byte = place.from - start + 1,
			last_byte = math.min(place.to - start + 1, #code), said_there = place_text, added_after = #shown }
	end
	--: is_function(add, { String, CodePlace, Optional(String) }, {})
	add(problem.file, { from = problem.from, to = problem.to }, text)
	for _, place in ipairs(problem.places or {}) do
		add(place.file or problem.file, place, place.text)
	end
	table.sort(shown, function(a, b)
		if a.file_rank ~= b.file_rank then
			return a.file_rank < b.file_rank
		elseif a.number_of_line ~= b.number_of_line then
			return a.number_of_line < b.number_of_line
		elseif a.first_byte ~= b.first_byte then
			return a.first_byte < b.first_byte
		end
		return a.added_after < b.added_after
	end)

	local digits = 2
	for _, one in ipairs(shown) do
		digits = math.max(digits, #tostring(one.number_of_line))
	end
	local blank = (" "):rep(digits + 1) .. " | "
	local lines = { problem.file .. ":" .. source_file.place(source, problem.from) .. ": error: " .. problem.message }
	local before_file, before_number, before_offset = nil, 0, 0 --: is(before_file, Optional(String))
	for _, one in ipairs(shown) do
		local code, offset = window(one.line_code, one.first_byte)
		local is_other = before_file ~= one.code_file
		if is_other and one.code_file ~= "" and one.code_file ~= problem.file then
			lines[#lines + 1] = "  in " .. one.code_file .. ":"
		elseif not is_other and one.number_of_line > before_number + 2 then
			lines[#lines + 1] = (" "):rep(digits + 1) .. " :"
		end
		if is_other or one.number_of_line ~= before_number or offset ~= before_offset or one.code_file == "" then
			lines[#lines + 1] = ((" "):rep(digits + 1 - #tostring(one.number_of_line)) .. (one.code_file == "" and " " or one.number_of_line) .. " | "
				.. expand(code)):gsub("%s+$", "")
		end
		local mark = expand(code:sub(one.first_byte - offset, one.last_byte - offset)):gsub("%s+$", "")
		lines[#lines + 1] = blank .. (" "):rep(width(expand(code:sub(1, one.first_byte - offset - 1))))
			.. ("^"):rep(math.max(1, width(mark))) .. (one.said_there and " " .. one.said_there or "")
		before_file, before_number, before_offset = one.code_file, one.number_of_line, offset
	end
	return table.concat(lines, "\n")
end
--: is_function(source_file.show, { CodeProblem, SourceOf }, { String })

-- The same for several, with an empty line between them.
function source_file.show_all(problems, sources)
	local texts = {}
	for index, problem in ipairs(problems) do
		texts[index] = source_file.show(problem, sources)
	end
	return table.concat(texts, "\n\n")
end
--: is_function(source_file.show_all, { List(CodeProblem), SourceOf }, { String })

return source_file
