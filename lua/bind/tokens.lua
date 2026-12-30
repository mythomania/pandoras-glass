-- Splits C into tokens with their positions in the file.
--
-- tokens.reader(text, file) -> reader; file: a number that is stored in the tokens
-- reader:next(in_line) -> the next token, or nil at the end. in_line: only from the same line
-- reader.comments: the comments that begin with "/**" up to the current position, for comments.lua
--
--: Token = { kind = String, text = String, file = Number, at = Number, starts_line = Boolean, after_space = Boolean,
--:     is_final = Optional(Boolean) }
--   kind: "name", "number", "string", "character" or "mark". text: as written. at: its first byte.
--   is_final: a name that must not be expanded any more, see preprocess.lua
--: Comment = { file = Number, from = Number, to = Number }
local tokens = {}

local find, sub, byte = string.find, string.sub, string.byte

local MARKS = {}
for mark in ("... <<= >>= -> ++ -- << >> <= >= == != && || += -= *= /= %= &= ^= |= ##"):gmatch("%S+") do
	MARKS[mark] = true
end

local Reader = {}
Reader.__index = Reader

function tokens.reader(text, file)
	--: is(text, String); is(file, Number)
	--: returns(Reader)
	return setmetatable({ text = text, file = file, at = 1, starts_line = true, comments = {} }, Reader)
end

-- The end and the kind of the token that starts at `at`.
local function token_end(text, at)
	local _, last = find(text, "^[%a_][%w_]*", at)
	if last then
		-- The prefix of L"..." and u8'x' is part of the token.
		local quote = sub(text, last + 1, last + 1)
		if (quote == '"' or quote == "'") and last - at < 2 and find(text, "^[LuU]8?['\"]", at) then
			at = last + 1
		else
			return last, "name"
		end
	end
	_, last = find(text, "^%.?%d[%w_%.]*", at)
	if last then
		-- 1e+5, 0x1p-3
		while find(text, "^[eEpP][+-]", last) and not (find(text, "^0[xX]", at) and find(text, "^[eE]", last)) do
			_, last = find(text, "^[+-][%w_%.]*", last + 1)
			last = last or at
		end
		return last, "number"
	end
	local first = sub(text, at, at)
	if first == '"' or first == "'" then
		local position = at + 1
		while true do
			local stop = find(text, "[\\\n" .. first .. "]", position)
			if not stop then
				return #text, "mark"
			end
			local found = sub(text, stop, stop)
			if found == first then
				return stop, first == '"' and "string" or "character"
			elseif found == "\n" then
				-- An apostrophe in the text of an #error.
				return at, "mark"
			end
			position = stop + 2
		end
	end
	if MARKS[sub(text, at, at + 2)] then
		return at + 2, "mark"
	elseif MARKS[sub(text, at, at + 1)] then
		return at + 1, "mark"
	end
	return at, "mark"
end

function Reader:next(in_line)
	--: is(in_line, Boolean)
	--: returns(Optional(Token))
	local text, at = self.text, self.at
	local after_space = false
	while true do
		local start = find(text, "[^ \t\r\f\v]", at)
		if not start then
			self.at = #text + 1
			return nil
		end
		after_space = after_space or start > at
		at = start
		local code = byte(text, at)
		if code == 10 then
			if in_line then
				self.at = at
				return nil
			end
			self.starts_line = true
			at = at + 1
		elseif code == 47 and byte(text, at + 1) == 42 then
			local _, stop = find(text, "*/", at + 2, true)
			local last = stop or #text
			if byte(text, at + 2) == 42 and last > at + 4 then
				self.comments[#self.comments + 1] = { file = self.file, from = at, to = last }
			end
			at, after_space = last + 1, true
		elseif code == 47 and byte(text, at + 1) == 47 then
			at = find(text, "\n", at, true) or #text + 1
		elseif code == 92 and find(text, "^\\\r?\n", at) then
			at = (find(text, "\n", at, true) or at) + 1
		else
			break
		end
	end
	local last, kind = token_end(text, at)
	local token = { kind = kind, text = sub(text, at, last), file = self.file, at = at, starts_line = self.starts_line,
		after_space = after_space }
	--: is(token, Token)
	self.at, self.starts_line = last + 1, false
	return token
end

-- Goes to the end of the line.
function Reader:skip_line()
	while self:next(true) do
	end
end

-- Skips lines until the next that begins with "#", and stops before it. Returns whether there is one.
function Reader:skip_to_directive()
	local text, at = self.text, self.at
	while true do
		local line = find(text, "\n", at, true)
		if not line then
			self.at = #text + 1
			return false
		end
		local comment, slashes = find(text, "/*", at, true), find(text, "//", at, true)
		if comment and comment < line and not (slashes and slashes < comment) then
			local _, stop = find(text, "*/", comment + 2, true)
			at = (stop or #text) + 1
		else
			at = line + 1
			if find(text, "^[ \t]*#", at) then
				self.at, self.starts_line = at, true
				return true
			end
		end
	end
end

return tokens
