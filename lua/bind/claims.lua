-- Parses claims: facts about C functions that headers don't state, each with its source. docs/c.md, "Writing
-- claims" and "Claims", explains their meaning. This file knows nothing about C.
--
--   --: function c.readlink(path, buf, bufsize)         the parameter names that the claims use
--   --:   from("man-pages 6d4c5b67b948", "man2/readlink.2")   the source of the claims up to the next `from`
--   --:   is_length_of(bufsize, buf)
--   --:   keeps_nothing(buf)
--   --:     seen_in_code("linux 7.3.5", "fs/stat.c:580")  after a claim: the source of only that claim
--   --: end
--   --: is_flags(pollfd.events, POLLIN, POLLOUT)        outside of a function: about the field of a struct, or a type
--
-- Only lines that begin with "--:" are read. `c.open.O_CREAT` is a case of `open`, see docs/c.md, "Variadic functions".
--
-- claims.read(path, text) -> a list of Claims, or nil and a Trouble
local tokens = require("bind.tokens")

--: local Token = tokens.Token
--: Trouble = { file = String, at = Number, message = String }
--: Argument = { kind = String, text = String, number = Number }
--   kind: "name", a path such as `func.font` included; "number"; "string"; "call": the name of a function without
--     arguments
--: Evidence = { how = String, source = String, version = String, place = String }
--   how: "from", "documented", "seen_in_code", "concluded_for_every_kernel", "tested" or "overrules". source: its name in words, and
--     version: the last word
--: Claim = { name = String, arguments = List(Argument), subject = String, params = List(String),
--:     evidence = List(Evidence), file = String, from = Number, to = Number }
--   subject: the function, with ".CASE" for one of its cases, or "" for a claim outside of one. params: the parameter
--     names that it uses
--: Reading = { items = List(Token), at = Number, path = String, trouble = Optional(Trouble) }
local claims = {}

local EVIDENCE = { from = true, documented = true, seen_in_code = true, concluded_for_every_kernel = true,
	tested = true, overrules = true }

local function fail(reading, message)
	--: is(reading, Reading); is(message, String)
	--: returns()
	if not reading.trouble then
		local token = reading.items[reading.at] ?? reading.items[#reading.items]
		reading.trouble = { file = reading.path, at = token and token.at or 1, message = message }
	end
end

local function text_of(reading)
	--: is(reading, Reading)
	--: returns(String)
	local token = reading.items[reading.at]
	return token and token.text or ""
end

local function accept(reading, text)
	--: is(reading, Reading); is(text, String)
	--: returns(Boolean)
	if text_of(reading) == text then
		reading.at = reading.at + 1
		return true
	end
	return false
end

local function expect(reading, text)
	--: is(reading, Reading); is(text, String)
	--: returns()
	if not accept(reading, text) then
		fail(reading, "'" .. text .. "' expected near '" .. text_of(reading) .. "'")
	end
end

-- A name, including parts after dots.
local function read_path(reading)
	--: is(reading, Reading)
	--: returns(String)
	local token = reading.items[reading.at]
	if not token or token.kind ~= "name" then
		fail(reading, "a name expected near '" .. text_of(reading) .. "'")
		return ""
	end
	reading.at = reading.at + 1
	local path = token.text
	while true do
		local text = text_of(reading)
		-- C's tokenizer reads the ".0" of `data.0` as a number, and in `data.0.x` everything but the x.
		if text:match("^%.%d[%d.]*$") then
			path = path .. (text:gsub("%.$", ""))
			reading.at = reading.at + 1
			if text:sub(-1) == "." then
				path = path .. "." .. text_of(reading)
				reading.at = reading.at + 1
			end
		elseif accept(reading, ".") then
			path = path .. "." .. text_of(reading)
			reading.at = reading.at + 1
		else
			return path
		end
	end
end

local function read_argument(reading)
	--: is(reading, Reading)
	--: returns(Argument)
	local token = reading.items[reading.at]
	local kind = token and token.kind or ""
	local negative = accept(reading, "-")
	local text = text_of(reading)
	if negative or kind == "number" then
		local number = tonumber(text)
		reading.at = reading.at + 1
		if not number then
			fail(reading, "'" .. text .. "' isn't a number")
			number = 0
		end
		number = negative and -number or number
		return { kind = "number", text = tostring(number), number = number }
	elseif kind == "string" then
		reading.at = reading.at + 1
		return { kind = "string", text = text:sub(2, -2), number = 0 }
	end
	local path = read_path(reading)
	if accept(reading, "(") then
		expect(reading, ")")
		return { kind = "call", text = path, number = 0 }
	end
	return { kind = "name", text = path, number = 0 }
end

-- The arguments in parentheses after a name.
local function read_arguments(reading)
	--: is(reading, Reading)
	--: returns(List(Argument))
	local list = {}
	--: is(list, List(Argument))
	expect(reading, "(")
	while not reading.trouble and text_of(reading) ~= ")" do
		list[#list + 1] = read_argument(reading)
		if not accept(reading, ",") then
			break
		end
	end
	expect(reading, ")")
	return list
end

-- Only the annotation lines. All others become blank, so that positions stay the same.
local function only_annotations(text)
	--: is(text, String)
	--: returns(String)
	local lines = {}
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local prefix, rest = line:match("^(%s*%-%-:)(.*)$")
		if prefix and rest then
			lines[#lines + 1] = (" "):rep(#prefix) .. rest:gsub("%-%- .*$", "")
		else
			lines[#lines + 1] = (" "):rep(#line)
		end
	end
	return table.concat(lines, "\n")
end

local function evidence_of(reading, how, arguments)
	--: is(reading, Reading); is(how, String); is(arguments, List(Argument))
	--: returns(Evidence)
	local source, place = arguments[1], arguments[2]
	if not source or not place or source.kind ~= "string" or place.kind ~= "string" then
		fail(reading, how .. " takes a source with its version, and a place, both in quotes")
		return { how = how, source = "", version = "", place = "" }
	end
	local name, version = source.text:match("^(.*) (%S+)$")
	return { how = how, source = name or source.text, version = version or "", place = place.text }
end

function claims.read(path, text)
	--: is(path, String); is(text, String)
	local items = {}
	--: is(items, List(Token))
	local reader = tokens.reader(only_annotations(text), 1)
	while true do
		local token = reader:next(false)
		if not token then
			break
		end
		items[#items + 1] = token
	end
	local reading = { items = items, at = 1, path = path }
	--: is(reading, Reading)
	local list, params = {}, {}
	--: is(list, List(Claim)); is(params, List(String))
	local subject, common, last = "", nil, nil
	--: is(common, Optional(Evidence)); is(last, Optional(Claim))
	while not reading.trouble do
		local token = reading.items[reading.at]
		if not token then
			break
		end
		local start = token.at
		if accept(reading, "function") then
			if subject ~= "" then
				fail(reading, "the function " .. subject .. " has no 'end'")
			end
			local name = read_path(reading):match("^c%.(.+)$")
			if not name then
				fail(reading, "a function is written as c.name")
			end
			subject = name or ""
			params = {}
			for index, argument in ipairs(read_arguments(reading)) do
				params[index] = argument.text
			end
			common, last = nil, nil
		elseif accept(reading, "end") then
			if subject == "" then
				fail(reading, "'end' without a function")
			end
			subject, params, common, last = "", {}, nil, nil
		else
			local name = read_path(reading)
			local arguments = read_arguments(reading)
			if EVIDENCE[name] then
				local evidence = evidence_of(reading, name, arguments)
				if name == "from" then
					common, last = evidence, nil
				elseif last then
					last.evidence[#last.evidence + 1] = evidence
				else
					fail(reading, name .. " doesn't follow a claim")
				end
			else
				local stop = reading.items[reading.at - 1]
				local new = { name = name, arguments = arguments, subject = subject, params = params, evidence = {}, file = path, from = start,
					to = stop and stop.at or start }
				--: is(new, Claim)
				if common then
					new.evidence[1] = common
				end
				local place = #list + 1
				list[place] = new
				last = list[place]
			end
		end
	end
	for _, claim in ipairs(list) do
		if #claim.evidence == 0 and not reading.trouble then
			reading.trouble = { file = path, at = claim.from, message = "this claim has no source, such as from(...)" }
		end
	end
	if reading.trouble then
		return nil, reading.trouble
	end
	return list, nil
end

-- Formats a claim as it's written.
function claims.serialize(claim)
	--: is(claim, Claim)
	--: returns(String)
	local texts = {}
	for index, argument in ipairs(claim.arguments) do
		texts[index] = argument.kind == "string" and '"' .. argument.text .. '"'
			or argument.text .. (argument.kind == "call" and "()" or "")
	end
	return claim.name .. "(" .. table.concat(texts, ", ") .. ")"
end

return claims
