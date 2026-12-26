-- Reads how a source writes an option: "-n, --lines=[+]NUM", "--color[=WHEN]", "-resize <geometry>", "-c[:stream] codec".
--
--   heads.option(text, fonts, is_sure) -> its names and the rest that isn't part of them, or nil if that's no option. fonts: as commands.blocks has them, or "".
--     is_sure: whether text is known to have nothing else in it, as in "-v be verbose"
--   heads.value(text, is_optional) -> Value: "<file>", "{always,never}", "FILE"
--   heads.values(text, fonts, is_optional) -> several of them after each other
local description = require("commands.description")

--: local Name = description.Name
--: local Value = description.Value
--: local How = description.How

local M = {}

local CLOSING = { ["["] = "]", ["<"] = ">", ["("] = ")", ["{"] = "}" } --: is(CLOSING, Map(String, String))

-- Where the bracket at `at` is closed, or nil.
local function closed(text, at)
	--: is(text, String)
	--: is(at, Number)
	local opening = text:sub(at, at)
	local closing = CLOSING[opening]
	if not closing then return nil end
	local depth = 0
	for index = at, #text do
		local character = text:sub(index, index)
		if character == opening then depth = depth + 1
		elseif character == closing then
			depth = depth - 1
			if depth == 0 then return index end
		end
	end
	return nil
end
M.closed = closed

-- The parts between the places where `mark` stands outside of brackets.
function M.split(text, mark)
	--: is(text, String)
	--: is(mark, String)
	local parts, from, at = {}, 1, 1
	while at <= #text do
		local close = closed(text, at)
		if close then at = close + 1
		elseif text:sub(at, at + #mark - 1) == mark then
			parts[#parts + 1] = text:sub(from, at - 1)
			at = at + #mark
			from = at
		else
			at = at + 1
		end
	end
	parts[#parts + 1] = text:sub(from)
	return parts
end
--: is_function(M.split, { String, String }, { List(String) })

local function choices(text)
	--: is(text, String)
	local mark = text:find("|", 1, true) and "|" or ","
	local parts = M.split(text, mark)
	if #parts < 2 then return nil end
	local found = {}
	for _, part in ipairs(parts) do
		part = part:match("^%s*(.-)%s*$") or ""
		part = part:match("^\"(.*)\"$") or part:match("^'(.*)'$") or part
		-- A choice that has something to fill in isn't one of a few.
		if not part:find("^[%w%-%+_%.:]+$") or part:find("%.%.%.") then return nil end
		found[#found + 1] = part
	end
	return found
end
--: is_function(choices, { String }, { Optional(List(String)) })

function M.value(text, is_optional)
	--: is(text, String)
	--: is(is_optional, Boolean)
	local is_many = false
	local first, repeated = text:match("^(.-)%s*(%.%.%.)$")
	if first and repeated and first ~= "" then text, is_many = first, true end
	if text:find("%[%+%]>?$") then text, is_many = text:gsub("%[%+%]", ""), true end
	local whole = closed(text, 1) == #text
	local opening = text:sub(1, 1)
	local inside = whole and text:sub(2, -2) or text
	if whole and opening == "[" then
		is_optional = true
		if closed(inside, 1) == #inside then opening, inside = inside:sub(1, 1), inside:sub(2, -2) else opening = "" end
	end
	local several = inside:find("[|,]") and (opening == "(" or opening == "{" or inside:find("|", 1, true)) and choices(inside) or nil
	local value = description.value(inside, is_optional)
	value.is_many = is_many
	if several then
		-- "<a|b>" and "FILE|DIR" are names of values, "(a|b)" the values.
		local all_upper = not inside:find("%l")
		if opening ~= "<" and not all_upper then
			value.choices, value.is_closed, value.kind = several, true, "text"
		end
	end
	return value
end
--: is_function(M.value, { String, Boolean }, { Value })

-- Whether a word stands for something to be filled in, as far as it can be seen without fonts.
local function is_marked(word)
	--: is(word, String)
	return word:find("^[<{%[%(]") ~= nil or word:find("^%u[%u%d_%-=:/%.,|%[%]<>%+]*%.*$") ~= nil or word:find("%.%.%.$") ~= nil or word == "|"
end
M.is_marked = is_marked

function M.values(text, fonts, is_optional)
	--: is(text, String)
	--: is(fonts, String)
	--: is(is_optional, Boolean)
	local found = {} --: is(found, List(Value))
	if closed(text, 1) == #text and text:sub(1, 1) == "[" and not text:sub(2, -2):find("^[<%[]?[^%s]*$") then
		return M.values(text:sub(2, -2), fonts:sub(2, -2), true)
	end
	-- "a | b | c" is one value.
	if #M.split(text, " | ") > 1 then
		found[1] = M.value((text:gsub("%s*|%s*", "|")), is_optional)
		return found
	end
	for _, word in ipairs(M.split(text, " ")) do
		word = word:gsub("[,:;]$", "")
		local last = found[#found]
		if word == "..." and last then last.is_many = true
		elseif word ~= "" then found[#found + 1] = M.value(word, is_optional) end
	end
	return found
end
--: is_function(M.values, { String, String, Boolean }, { List(Value) })

--: Place = { from = Number, to = Number }
-- "-a, --all", "-a | --all", "-a or --all", "-a/--all", "-a --all": where each of the names begins and ends.
local function alternatives(text)
	--: is(text, String)
	local found, from, at = {}, 1, 1
	--: is(found, List(Place))
	while at <= #text do
		local close = at > 1 and closed(text, at)
		if close then at = close + 1
		else
			local rest = text:sub(at, at + 5)
			local width = at > from and (rest:match("^%s*[,|/]%s*()[%-%+][^%s,|]") or rest:match("^%s+or%s+()%-") or rest:match("^%s+()%-[%-%w%?#@]"))
			-- The "/" and "," of a value, as in "a/-b", stand after it; these after a name.
			if width and type(width) == "number" then
				found[#found + 1] = { from = from, to = at - 1 }
				at = at + width - 1
				from = at
			end
			at = at + 1
		end
	end
	found[#found + 1] = { from = from, to = #text }
	return found
end
--: is_function(alternatives, { String }, { List(Place) })

local function copied(values)
	--: is(values, List(Value))
	local copy = {} --: is(copy, List(Value))
	for index, value in ipairs(values) do
		copy[index] = { name = value.name, kind = value.kind, choices = value.choices, is_closed = value.is_closed, is_optional = value.is_optional, is_many = value.is_many }
	end
	return copy
end

-- One name with what follows it. Returns nil if that isn't one.
local function one(text, fonts, is_sure)
	--: is(text, String)
	--: is(fonts, String)
	--: is(is_sure, Boolean)
	local dashes = text:match("^%-%-?") or text:match("^%+") or ""
	if dashes == "" then return nil end
	local at = #dashes + 1
	-- "-<number>": the name is only the dash.
	if dashes == "-" and text:find("^<[^>]*>$", 2) then return { { text = "-", how = "joined", values = { M.value(text:sub(2), false) }, suffix = nil } } end
	local optional_part = ""
	if text:find("^%[no%-?%]", at) then
		optional_part = text:match("^%[(no%-?)%]", at) or ""
		at = at + #optional_part + 2
	end
	local from = at
	local begins = fonts:sub(at, at)
	while at <= #text do
		local character = text:sub(at, at)
		if character:find("[%s=%[<{%(\"'`|]") and at > from then break end
		if character == "," and at > from then break end
		-- "-nNUM" with the number in italics.
		if fonts ~= "" and at > from and begins == "B" and fonts:sub(at, at) == "I" then break end
		if dashes == "-" and at == from + 1 and character:find("%u") and text:sub(from, from):find("%l") and text:sub(at):find("^%u%u+$") then break end
		at = at + 1
	end
	local base = text:sub(from, at - 1)
	if not base:find("^[%w%?#@%%!%$:%^&%*%.,%-]") or base:find("[^%w%?#@%%%*!:%.%+_%-%$%^&/~,]") then return nil end
	base = base:gsub("[:,%.]$", "")
	if base == "" or base:find("%.%.") or dashes == "+" and not base:find("^%l[%w%-]*$") then return nil end
	local rest, fonts_rest = text:sub(at), fonts:sub(at)
	local suffix = nil --: is(suffix, Optional(String))
	local stop = rest:sub(1, 2) == "[:" and closed(rest, 1)
	if stop then
		suffix = rest:sub(3, stop - 1)
		rest, fonts_rest = rest:sub(stop + 1), fonts_rest:sub(stop + 1)
	end
	local note = rest:match("%s+%([^|]*%)$")
	if note then rest = rest:sub(1, -#note - 1) end
	local how, values = "next", {} --: is(how, How); is(values, List(Value))
	local left = ""
	if rest:find("^=") then
		local parts = M.split(rest:sub(2), " ")
		-- A sentence that begins with an option.
		if fonts ~= "" and #parts > 3 then return nil end
		how, values = "equals", { M.value(#parts > 2 and parts[1] or rest:sub(2), false) }
	elseif rest:find("^%[=") then
		local close = closed(rest, 1) or #rest + 1
		how, values = "equals", { M.value(rest:sub(3, close - 1), true) }
	elseif rest:find("^%[%s") or rest:find("^%s+%[") then
		local inner = rest:match("^%s*(.*)$") or ""
		values = M.values(inner, fonts_rest:sub(-#inner), closed(inner, 1) == #inner)
	elseif rest:find("^%[") then
		how, values = "joined", { M.value(rest:sub(2, (closed(rest, 1) or #rest + 1) - 1), true) }
	elseif rest:find("^%s") then
		local inner = rest:match("^%s*(.*)$") or ""
		local inner_fonts = fonts_rest:sub(-#inner)
		if inner ~= "" then
			local count, marked = 0, 0
			for word in inner:gmatch("%S+") do
				count = count + 1
				if is_marked(word) then marked = marked + 1 end
			end
			-- Prose after an option: it's what the option does, and no value.
			local is_prose = not is_sure and marked == 0 and not inner_fonts:find("I", 1, true) and count > 1 or count > 3 and marked == 0 and not inner_fonts:find("^I+$")
			if not is_sure and not is_prose and marked > 0 and marked < count and is_marked(inner:match("^%S+") or "") then
				-- "-o FILE write to FILE"
				local kept = {}
				for word in inner:gmatch("%S+") do
					if not is_marked(word) then break end
					kept[#kept + 1] = word
				end
				local value = table.concat(kept, " ")
				left = inner:sub(#value + 2)
				inner = value
			elseif is_prose then
				left = inner
			end
			if not is_prose then values = M.values(inner, inner_fonts, false) end
		end
	elseif rest ~= "" then
		how, values = "joined", { M.value(rest, false) }
	end
	local found = { { text = dashes .. base, how = how, values = values, suffix = suffix } } --: is(found, List(Name))
	if optional_part ~= "" then
		found[2] = { text = dashes .. optional_part .. base, how = "next", values = {}, suffix = nil }
	end
	return found, left
end
--: is_function(one, { String, String, Boolean }, { Optional(List(Name)), Optional(String) })

function M.option(text, fonts, is_sure)
	--: is(text, String)
	--: is(fonts, String)
	--: is(is_sure, Boolean)
	text = text:gsub("[:;,]$", "")
	-- "-q [--quiet]", as svn writes it, and "PATTERN [+]" for what may come several times.
	if fonts == "" then
		text = text:gsub("^(%-%S) %[(%-%-[^%]]+)%]", "%1, %2"):gsub(" %[%+%]", "...")
	else
		fonts = fonts:sub(1, #text)
	end
	-- A line of an example, or a sentence.
	if text:find("\\$") or text:find("%l%.$") and text:find("%s%l+%s%l+%s%l+") then return nil end
	if not text:find("^[%-%+][%w%?#@%%%-!%$%^&%*:%.%[<]") or text:find("^%-%-%-") or text:find("^%-%d+%s%w") or text == "--" or text:find("^%-%-%s") then return nil end
	local names = {} --: is(names, List(Name))
	local prose = ""
	local only_spaces, valued = not text:find("[,|/]%s*%-") and not text:find("%sor%s"), 0
	for _, place in ipairs(alternatives(text)) do
		local part, part_fonts = text:sub(place.from, place.to), fonts:sub(place.from, place.to)
		part = part:gsub("%s+$", "")
		local found, left = one(part, part_fonts, is_sure)
		if not found then
			if #names == 0 then return nil end
			break
		end
		for _, name in ipairs(found) do names[#names + 1] = name end
		local name = found[1]
		if name and #name.values > 0 then valued = valued + 1 end
		if left and left ~= "" then prose = left end
	end
	-- "-map 0:0 -c:a opus" is how something is called.
	if only_spaces and valued > 1 then return nil end
	-- No option takes so many values: that's what is said of it.
	for _, name in ipairs(names) do
		if #name.values > 4 then name.values, name.how = {}, "next" end
	end
	-- GNU's way: "-f, --file=FILE" says it once for both, and Nix's "--attr, -A attrPath".
	for index, name in ipairs(names) do
		local is_short = #name.text == 2
		if #name.values == 0 and not name.text:find("^%-%-?no%-") then
			for other = index + 1, #names do
				local later = names[other]
				if later and #later.values > 0 and (is_short or not name.text:find("^%-%-") or #later.text == 2 and later.how == "next" and #names == 2) then
					name.values = copied(later.values)
					local value = later.values[1]
					name.how = is_short and value and value.is_optional and "joined" or "next"
					break
				end
			end
			-- systemd's: "--unit=, -u"
			for other = 1, index - 1 do
				local earlier = names[other]
				local value = earlier and earlier.values[1]
				if is_short and earlier and value and not value.is_optional and #name.values == 0 and #earlier.text > 2 and earlier.how == "equals" then
					name.values, name.how = copied(earlier.values), "next"
				end
			end
		end
	end
	return names, prose
end
--: is_function(M.option, { String, String, Boolean }, { Optional(List(Name)), Optional(String) })

return M
