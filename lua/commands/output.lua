-- Reads what programs write while they run. Nothing here knows any program.
--
--   output.pieces(mark, on) -> { push(bytes), finish() }: on(piece) for each piece that ends with `mark`, "\n" or "\0"; the last one
--     also without it
--   output.progress(on) -> { push(bytes), finish() }, for what a program writes for people while it works: on(Said)
--   output.fields(text) -> the pairs in "frame=10 fps=25" or "key=value", or nil if there's none
--   output.ways(command, added) -> which forms made for programs a command can write, as its options say. added: what they don't
--     say (`writes` in data/commands/known.lua), or nil
--   output.is_busy(text, busy) -> whether a program says that it could work later; busy: of data/commands/known.lua
local description = require("commands.description")

local M = {}

--: Reader = { push = Function({ String }, {}), finish = Function({}, {}) }

function M.pieces(mark, on)
	--: is(mark, String)
	--: is(on, Function({ String }, {}))
	local parts = {} --: is(parts, List(String))
	local function push(bytes)
		--: is(bytes, String)
		local from = 1
		while true do
			local at = bytes:find(mark, from, true)
			if not at then break end
			parts[#parts + 1] = bytes:sub(from, at - 1)
			local piece = table.concat(parts)
			parts = {}
			from = at + 1
			on(piece)
		end
		if from <= #bytes then parts[#parts + 1] = bytes:sub(from) end
	end
	local function finish()
		if #parts > 0 then on(table.concat(parts)) end
		parts = {}
	end
	return { push = push, finish = finish }
end
--: is_function(M.pieces, { String, Function({ String }, {}) }, { Reader })

function M.fields(text)
	--: is(text, String)
	local found = {} --: is(found, Map(String, String))
	local count = 0
	for name, value in text:gmatch("([%w_%.%-]+)=%s*([^%s=]+)") do
		found[name] = value
		count = count + 1
	end
	return count > 0 and found or nil
end
--: is_function(M.fields, { String }, { Optional(Map(String, String)) })

-- level: how the program itself calls it, or "" if it doesn't. is_passing: whether the program goes on to replace the line, so it
-- says how far it is. done, all: how much of how much; percent. fields: see above
--: Said = { text = String, level = String, is_passing = Boolean, done = Optional(Number), all = Optional(Number), percent = Optional(Number), fields = Optional(Map(String, String)) }

local LEVELS = { fatal = "error", error = "error", critical = "error", abort = "error", warning = "warning", warn = "warning", hint = "hint", note = "note", info = "note" }
--: is(LEVELS, Map(String, String))

function M.said(text, is_passing)
	--: is(text, String)
	--: is(is_passing, Boolean)
	text = text:gsub("\27%[[%d;:?]*[A-Za-z]", ""):gsub("%s+$", "")
	local low = text:lower()
	local word = low:match("^%s*%[?(%a+)%]?:") or low:match("^[%w%._/%-]+: (%a+):") or low:match("^%s*(%a+)%s")
	local level = word and LEVELS[word] or ""
	local done, all = text:match("%f[%d](%d+)%s?/%s?(%d+)%f[^%d]")
	local percent = text:match("(%d+%.?%d*)%s?%%")
	return { text = text, level = level, is_passing = is_passing, done = done and tonumber(done) or nil, all = all and tonumber(all) or nil, percent = percent and tonumber(percent) or nil,
		fields = M.fields(text) }
end
--: is_function(M.said, { String, Boolean }, { Said })

function M.progress(on)
	--: is(on, Function({ Said }, {}))
	local kept = ""
	local function push(bytes)
		--: is(bytes, String)
		kept = kept .. bytes
		while true do
			local at = kept:find("[\r\n]")
			-- After "\r", "\n" can still follow.
			if not at or at == #kept and kept:sub(at, at) == "\r" then return end
			local text, mark = kept:sub(1, at - 1), kept:sub(at, at + 1)
			local ends = mark == "\r\n" and 2 or 1
			kept = kept:sub(at + ends)
			if text:find("%S") then on(M.said(text, ends == 1 and mark:sub(1, 1) == "\r")) end
		end
	end
	local function finish()
		if kept:find("%S") then on(M.said((kept:gsub("\r$", "")), false)) end
		kept = ""
	end
	return { push = push, finish = finish }
end
--: is_function(M.progress, { Function({ Said }, {}) }, { Reader })

-- form: "json", "xml", "csv", "yaml", "toml", "tsv", "zero" (names or records that end with a zero byte), or "lines" for what a program calls
-- machine-readable. words: what asks for it; there may be a value missing, which `needs` names. from: the option that says so
--: Way = { form = String, words = List(String), needs = Optional(String), from = String }

local FORMS = { json = "json", jsonl = "json", ndjson = "json", json5 = "json", xml = "xml", csv = "csv", yaml = "yaml", toml = "toml", tsv = "tsv", porcelain = "lines", ["machine-readable"] = "lines", parsable = "lines",
	parseable = "lines", ["null"] = "zero", print0 = "zero", zero = "zero", nul = "zero", ["null-data"] = "zero", pairs = "lines", terse = "lines" }
--: is(FORMS, Map(String, String))

--: Added = { command = String, form = String, words = List(String), from = String }

function M.ways(command, added)
	--: is(command, description.Command)
	--: is(added, Optional(List(Added)))
	local found = {} --: is(found, List(Way))
	local below = table.concat(command.words, " ", 2)
	for _, one in ipairs(added or {}) do
		-- Only where it has that option.
		if (one.command == "" or one.command == below) and description.find(command, one.from) then found[#found + 1] = { form = one.form, words = one.words, needs = nil, from = one.from } end
	end
	local function add(form, words, needs, from)
		--: is(form, String)
		--: is(words, List(String))
		--: is(needs, Optional(String))
		--: is(from, String)
		for _, way in ipairs(found) do
			if way.form == form then return end
		end
		found[#found + 1] = { form = form, words = words, needs = needs, from = from }
	end
	for _, option in ipairs(command.options) do
		local low = option.text:lower()
		-- What reads such input isn't what writes it.
		local is_input = low:find("^read") or low:find("^input") or low:find("^parse") or low:find("^%a+ from") or low:find("input.-file") or low:find("expect")
		for _, name in ipairs(option.names) do
			local value = name.values[1]
			local form = FORMS[(name.text:gsub("^%-+", ""):lower())]
			if form == "zero" and not (low:find("null") or low:find("nul ") or low:find("nul%-") or low:find("\\0") or low:find("zero byte") or low:find("nuls")) then form = nil end
			if form and not is_input then
				add(form, { name.text }, value and not value.is_optional and value.name or nil, name.text)
			elseif value and not is_input then
				for _, choice in ipairs(value.choices) do
					local of = FORMS[choice:lower()]
					if of and of ~= "zero" then
						add(of, name.how == "next" and { name.text, choice } or { name.text .. (name.how == "equals" and "=" or "") .. choice }, nil, name.text)
					end
				end
				-- "Output format: json, yaml or table"
				local called = name.text:lower() .. " " .. value.name:lower()
				if #value.choices == 0 and (called:find("format") or called:find("output") or name.text == "-T" or name.text == "-o") then
					for word in low:gmatch("%f[%w]%a+%f[%W]") do
						local of = FORMS[word]
						if of and (of == "json" or of == "xml" or of == "csv" or of == "yaml") then
							add(of, name.how == "next" and { name.text, word } or { name.text .. (name.how == "equals" and "=" or "") .. word }, nil, name.text)
						end
					end
				end
			end
		end
		if low:find("nul[l]?[%- ]terminat") or low:find("terminat.-%f[%a]nul") or low:find("separat.-%f[%a]nul") or low:find("\\0") and low:find("separat") then
			local name = option.names[1]
			if name and #name.values == 0 and not is_input then add("zero", { name.text }, nil, name.text) end
		end
	end
	return found
end

function M.is_busy(text, busy)
	--: is(text, String)
	--: is(busy, List(String))
	for _, pattern in ipairs(busy) do
		if text:find(pattern) then return true end
	end
	return false
end

-- What a command writes for each letter of a format, asked for by what the letters mean. fields: which of command.directives; mark:
-- what the command writes for a zero byte in a format, as "%x00" for git and "\\0" for find.
--   text: the format. read(piece) -> the values by those names, for one record (output.pieces with "\0\n" doesn't fit: see last)
--: Format = { text = String, read = Function({ String }, { Optional(Map(String, String)) }) }
function M.format(fields, mark)
	--: is(fields, List(description.Named))
	--: is(mark, String)
	local parts = {}
	for index, field in ipairs(fields) do parts[index] = field.name end
	local text = table.concat(parts, mark)
	local function read(piece)
		--: is(piece, String)
		local values = {} --: is(values, Map(String, String))
		local at = 1
		for index, field in ipairs(fields) do
			local stop = index < #fields and piece:find("\0", at, true) or #piece + 1
			if not stop then return nil end
			values[field.name] = piece:sub(at, stop - 1)
			at = stop + 1
		end
		return values
	end
	return { text = text, read = read }
end
--: is_function(M.format, { List(description.Named), String }, { Format })

return M
