-- C's preprocessor: converts a header to tokens and macros, as seen by a compiler.
--
-- preprocess(options) -> headers, or nil and a Trouble. options:
--   read(path) -> the bytes of a file, or nil
--   directories: where `#include <...>` looks, in this order. Each ends in "/"
--   main: the paths of the headers to include, as in <...>
--   defines: macros of the compiler and the build: text by name, which may be empty
--   evaluate(tokens) -> the value of the expression of an #if as a Boolean, or nil and an error
--
-- A missing include, an #error or an unknown directive is trouble and never skipped, because later declarations could
-- otherwise be misinterpreted.
local tokens = require("bind.tokens")

--: local Token = tokens.Token
--: local Reader = tokens.Reader
--: Macro = { name = String, params = Optional(List(String)), variadic = Boolean, body = List(Token),
--:     file = Number, from = Number, is_busy = Boolean }
--   is_busy: it's being expanded, so its own name isn't expanded again
--: File = { path = String, text = String, directory = Number, reader = Optional(Reader), once = Boolean }
--   directory: the index of the one that contains it, or 0
--: Trouble = { file = String, at = Number, message = String }
--: Headers = { tokens = List(Token), macros = Map(String, Macro), files = List(File), packs = Map(Number, Number),
--:     expand = Function({ String }, { List(Token) }) }
--   packs: the alignment set by `#pragma pack` from the token with this index on; 0 for none
--   expand(name): the tokens of a macro without parameters after full expansion
--: Options = { read = Function({ String }, { Optional(String) }), directories = List(String), main = List(String),
--:     defines = Map(String, String), evaluate = Function({ List(Token) }, { Optional(Boolean), Optional(String) }) }
--: is_data_type(Options)
--: Frame = { items = List(Token), index = Number, macro = Optional(Macro) }
--: Condition = { is_active = Boolean, was_active = Boolean, was_else = Boolean }

-- Queries for compiler extensions. The answer is always no, so that headers use standard C.
local QUESTIONS = { __has_attribute = true, __has_builtin = true, __has_feature = true, __has_extension = true,
	__has_cpp_attribute = true, __has_c_attribute = true, __has_declspec_attribute = true, __has_warning = true }
local DEEPEST = 200
-- The maximum number of tokens from macro expansion, because a few lines can expand to more than fits in memory. HarfBuzz's need 16,000.
local MOST = 1000000

local Preprocessor = {}
Preprocessor.__index = Preprocessor

function Preprocessor:fail(token, message)
	--: is(token, Optional(Token)); is(message, String)
	--: returns()
	if not self.trouble then
		local file = token and self.files[token.file]
		self.trouble = { file = file and file.path or "", at = token and token.at or 1, message = message }
	end
end

local function copy(token)
	--: is(token, Token)
	--: returns(Token)
	return { kind = token.kind, text = token.text, file = token.file, at = token.at, starts_line = token.starts_line,
		after_space = token.after_space, is_final = token.is_final }
end

-- Files --------------------------------------------------------------------------------------------------------------

-- first: the index of the first directory to search
function Preprocessor:open(path, first)
	for index = first, #self.options.directories do
		local whole = (self.options.directories[index] or "") .. path
		local text = self.options.read(whole)
		if text then
			return self:enter(whole, text, index)
		end
	end
	return false
end

function Preprocessor:enter(path, text, directory)
	--: is(path, String); is(text, String); is(directory, Number)
	--: returns(Boolean)
	if self.once[path] then
		return true
	end
	local index = #self.files + 1
	local reader = tokens.reader(text, index)
	local file = { path = path, text = text, directory = directory, reader = reader, once = false }
	--: is(file, File)
	self.files[index] = file
	self.open_files[#self.open_files + 1] = index
	return true
end

function Preprocessor:current()
	local index = self.open_files[#self.open_files]
	return index and self.files[index]
end

-- The next token without expansion, across lines and included files.
function Preprocessor:raw()
	while true do
		local frame = self.frames[#self.frames]
		if frame then
			local token = frame.items[frame.index]
			if token then
				frame.index = frame.index + 1
				return token
			end
			local macro = frame.macro
			if macro then
				macro.is_busy = false
			end
			table.remove(self.frames)
		elseif self.is_isolated or self.trouble then
			return nil
		else
			local file = self:current()
			local reader = file and file.reader
			if not reader then
				return nil
			end
			local token = reader:next(false)
			if not token then
				if #self.conditions > (self.depths[#self.open_files] or 0) then
					self:fail({ kind = "mark", text = "", file = reader.file, at = 1, starts_line = true, after_space = false },
						"an #if of this file has no #endif")
				end
				table.remove(self.open_files)
			elseif token.starts_line and token.text == "#" then
				self:directive(reader, token)
			else
				return token
			end
		end
	end
end

function Preprocessor:push(items, macro)
	--: is(items, List(Token)); is(macro, Optional(Macro))
	--: returns()
	self.frames[#self.frames + 1] = { items = items, index = 1, macro = macro }
end

-- Macros -------------------------------------------------------------------------------------------------------------

-- The arguments of a macro call, whose "(" has been read: a list of tokens for each, or nil if the ")" is missing.
function Preprocessor:arguments()
	local list, one, depth = {}, {}, 0
	--: is(one, List(Token))
	while true do
		local token = self:raw()
		if not token then
			return nil
		end
		local text = token.kind == "mark" and token.text or ""
		if text == "(" then
			depth = depth + 1
		elseif text == ")" then
			if depth == 0 then
				list[#list + 1] = one
				return list
			end
			depth = depth - 1
		end
		if text == "," and depth == 0 then
			list[#list + 1] = one
			one = {}
		else
			one[#one + 1] = token
		end
	end
end

-- Fully expands the tokens of an argument.
function Preprocessor:expand_alone(items)
	--: is(items, List(Token))
	--: returns(List(Token))
	local frames, was_isolated = self.frames, self.is_isolated
	self.frames, self.is_isolated = {}, true
	self:push(items, nil)
	local result = {}
	while true do
		local token = self:next()
		if not token then
			break
		end
		result[#result + 1] = token
	end
	self.frames, self.is_isolated = frames, was_isolated
	return result
end

local function as_text(items)
	--: is(items, List(Token))
	--: returns(String)
	local texts = {}
	for index, token in ipairs(items) do
		texts[#texts + 1] = (index > 1 and token.after_space and " " or "") .. token.text
	end
	return table.concat(texts)
end

local function paste(left, right)
	--: is(left, Token); is(right, Token)
	--: returns(Optional(Token))
	local reader = tokens.reader(left.text .. right.text, left.file)
	local token = reader:next(false)
	if not token or reader:next(false) then
		return nil
	end
	token.at, token.after_space, token.starts_line = left.at, left.after_space, false
	return token
end

-- The body of a macro with its arguments substituted. call: the name token of the call
function Preprocessor:substitute(macro, given, call)
	--: is(macro, Macro); is(given, List(List(Token))); is(call, Token)
	--: returns(List(Token))
	local places = {}
	for index, param in ipairs(macro.params or {}) do
		places[param] = index
	end
	local result, expanded = {}, {}
	--: is(result, List(Token)); is(expanded, Map(Number, List(Token)))
	local body = macro.body
	self.spent = self.spent + #body
	if self.spent > MOST then
		self:fail(call, "its macros expand to too much text")
		return result
	end
	local index = 1
	while true do
		local token = body[index]
		if not token then
			break
		end
		local following = body[index + 1]
		local place = token.kind == "name" ? places[token.text] : nil
		local pastes = following and following.text == "##" and following.kind == "mark"
		local before = body[index - 1]
		local pasted = before and before.text == "##" and before.kind == "mark"
		if token.text == "#" and macro.params and following and places[following.text] then
			local argument = given[places[following.text] or 0] or {}
			local text = as_text(argument):gsub('[\\"]', "\\%0")
			result[#result + 1] = { kind = "string", text = '"' .. text .. '"', file = call.file, at = call.at,
				starts_line = false, after_space = token.after_space }
			index = index + 2
		elseif token.text == "##" and token.kind == "mark" then
			local after = body[index + 1]
			local items = {}
			--: is(items, List(Token))
			if after then
				local at = after.kind == "name" ? places[after.text] : nil
				items = at and (given[at] or {}) or { after }
			end
			local left, right = result[#result], items[1]
			-- `, ## __VA_ARGS__` drops the comma if there are no arguments.
			if left and left.text == "," and after and after.text == "__VA_ARGS__" then
				if not right then
					table.remove(result)
				end
				for _, item in ipairs(items) do
					result[#result + 1] = item
				end
			elseif left and right and self.is_left_empty ~= #result then
				local both = paste(left, right)
				if not both then
					self:fail(call, "'##' in " .. macro.name .. " can't join " .. left.text .. " and " .. right.text .. " into a token")
					return result
				end
				result[#result] = both
				for number = 2, #items do
					result[#result + 1] = items[number]
				end
			else
				for _, item in ipairs(items) do
					result[#result + 1] = item
				end
			end
			index = index + 2
		elseif place then
			local items = given[place] or {}
			if not pastes and not pasted then
				if not expanded[place] then
					expanded[place] = self:expand_alone(items)
				end
				items = expanded[place] or {}
			end
			for number, item in ipairs(items) do
				local one = copy(item)
				if number == 1 then
					one.after_space = token.after_space
				end
				result[#result + 1] = one
			end
			-- After an empty argument, the token before it isn't the left operand of a "##".
			self.is_left_empty = #items == 0 and pastes and #result or -1
			index = index + 1
		else
			local one = copy(token)
			one.file, one.at = call.file, call.at
			result[#result + 1] = one
			self.is_left_empty = -1
			index = index + 1
		end
	end
	return result
end

-- The next token after full expansion, or nil at the end.
function Preprocessor:next()
	while true do
		local token = self:raw()
		if not token then
			return nil
		end
		local macro = token.kind == "name" ? self.macros[token.text] : nil
		if token.kind ~= "name" or token.is_final then
			return token
		elseif macro and macro.is_busy then
			token = copy(token)
			token.is_final = true
			return token
		elseif not macro and not QUESTIONS[token.text] then
			return token
		end
		local given = {}
		--: is(given, List(List(Token)))
		local params = macro and macro.params
		if not macro or params then
			local open = self:raw()
			if not open or open.text ~= "(" then
				if open then
					self:push({ open }, nil)
				end
				return token
			end
			local found = self:arguments()
			if not found then
				self:fail(token, "the arguments of " .. token.text .. " don't end")
				return nil
			end
			given = found
		end
		if not macro then
			local no = { kind = "number", text = "0", file = token.file, at = token.at, starts_line = false, after_space = true }
			--: is(no, Token)
			return no
		end
		if params then
			local count = #params
			if count == 0 and #given == 1 and #(given[1] or {}) == 0 then
				given = {}
			end
			if macro.variadic then
				-- The variadic parameter receives the remaining arguments, including commas.
				local rest = {}
				--: is(rest, List(Token))
				for index = count, #given do
					if index > count then
						rest[#rest + 1] = { kind = "mark", text = ",", file = token.file, at = token.at, starts_line = false,
							after_space = false }
					end
					for _, item in ipairs(given[index] or {}) do
						rest[#rest + 1] = item
					end
				end
				for index = #given, count, -1 do
					given[index] = nil
				end
				if #given == count - 1 then
					given[count] = rest
				end
			end
			if #given ~= count then
				self:fail(token, macro.name .. " takes " .. count .. " arguments, not " .. #given)
				return nil
			end
		end
		if #self.frames > DEEPEST then
			self:fail(token, "macros are nested too deeply")
			return nil
		end
		local result = self:substitute(macro, given, token)
		macro.is_busy = true
		self:push(result, macro)
	end
end

-- Directives ---------------------------------------------------------------------------------------------------------

local function line_of(reader)
	--: is(reader, Reader)
	--: returns(List(Token))
	local items = {}
	while true do
		local token = reader:next(true)
		if not token then
			break
		end
		items[#items + 1] = token
	end
	return items
end

function Preprocessor:define(name, items)
	--: is(name, Token); is(items, List(Token))
	--: returns()
	local params, variadic = nil, false
	local first = 1
	local open = items[1]
	if open and open.text == "(" and not open.after_space then
		local names = {}
		local index = 2
		while true do
			local token = items[index]
			if not token then
				self:fail(name, "the parameters of the macro " .. name.text .. " don't end")
				return
			end
			index = index + 1
			if token.text == ")" then
				break
			elseif token.text == "..." then
				variadic = true
				names[#names + 1] = "__VA_ARGS__"
			elseif token.kind == "name" then
				local dots = items[index]
				if dots and dots.text == "..." then
					variadic = true
					index = index + 1
				end
				names[#names + 1] = token.text
			end
		end
		params, first = names, index
	end
	local body = {}
	for index = first, #items do
		body[#body + 1] = items[index]
	end
	local macro = { name = name.text, params = params, variadic = variadic, body = body, file = name.file,
		from = name.at, is_busy = false }
	--: is(macro, Macro)
	self.macros[name.text] = macro
end

-- Evaluates an #if. `defined` and __has_include are replaced before expansion.
function Preprocessor:condition(items, directive)
	--: is(items, List(Token)); is(directive, Token)
	--: returns(Boolean)
	local plain = {}
	--: is(plain, List(Token))
	local index = 1
	while true do
		local token = items[index]
		if not token then
			break
		end
		index = index + 1
		if token.text == "defined" or token.text == "__has_include" or token.text == "__has_include_next" then
			local inner = {}
			--: is(inner, List(Token))
			local one = items[index]
			index = index + 1
			if one and one.text == "(" then
				while true do
					local part = items[index]
					index = index + 1
					if not part or part.text == ")" then
						break
					end
					inner[#inner + 1] = part
				end
			elseif one then
				inner[1] = one
			end
			local name = inner[1]
			local yes = false
			if name and token.text == "defined" then
				yes = self.macros[name.text] ~= nil or QUESTIONS[name.text] or name.text == "__has_include"
			elseif name then
				local path = as_text(inner)
				for _, directory in ipairs(self.options.directories) do
					yes = yes or self.options.read(directory .. path:sub(2, -2)) ~= nil
				end
			end
			plain[#plain + 1] = { kind = "number", text = yes and "1" or "0", file = token.file, at = token.at,
				starts_line = false, after_space = true }
		else
			plain[#plain + 1] = token
		end
	end
	local value, problem = self.options.evaluate(self:expand_alone(plain))
	if value == nil then
		self:fail(directive, "the condition of this #if can't be computed: " .. (problem or ""))
	end
	return value or false
end

-- Skips what an #if excludes, up to the directive that ends it.
function Preprocessor:skip(reader)
	--: is(reader, Reader)
	--: returns()
	local depth = 0
	while reader:skip_to_directive() do
		reader:next(true)
		local name = reader:next(true)
		local text = name and name.text or ""
		local condition = self.conditions[#self.conditions]
		if text == "if" or text == "ifdef" or text == "ifndef" then
			depth = depth + 1
		elseif text == "endif" and depth > 0 then
			depth = depth - 1
		elseif depth == 0 and name and condition and (text == "endif" or text == "else" or text == "elif"
			or text == "elifdef" or text == "elifndef") then
			if text == "endif" then
				table.remove(self.conditions)
				reader:skip_line()
				return
			elseif condition.was_else then
				self:fail(name, "#" .. text .. " after #else")
				return
			end
			local yes = not condition.was_active
			if text == "else" then
				condition.was_else = true
				reader:skip_line()
			else
				local items = line_of(reader)
				local first = items[1]
				if yes and text == "elif" then
					yes = self:condition(items, name)
				elseif yes and first then
					yes = (self.macros[first.text] ~= nil) == (text == "elifdef")
				end
			end
			if yes then
				condition.was_active = true
				return
			end
		end
	end
	self:fail(nil, "an #if has no #endif")
end

function Preprocessor:include(items, directive, is_next)
	--: is(items, List(Token)); is(directive, Token); is(is_next, Boolean)
	--: returns()
	local first = items[1]
	if first and first.kind == "name" then
		items = self:expand_alone(items)
		first = items[1]
	end
	local file = self:current()
	if not first or not file then
		self:fail(directive, "nothing to include")
		return
	end
	if #self.open_files > DEEPEST then
		self:fail(directive, "files include each other")
		return
	end
	local path = first.kind == "string" and first.text:sub(2, -2) or as_text(items):match("^<(.*)>$")
	if not path then
		self:fail(directive, "nothing to include")
		return
	end
	self.depths[#self.open_files + 1] = #self.conditions
	if first.kind == "string" then
		local near = (file.path:match("^.*/") or "") .. path
		local text = self.options.read(near)
		if text then
			self:enter(near, text, file.directory)
			return
		end
	end
	if not self:open(path, is_next and file.directory + 1 or 1) then
		self:fail(directive, "there's no file " .. path .. " to include")
	end
end

function Preprocessor:pragma(items)
	--: is(items, List(Token))
	--: returns()
	local name, second = items[1], items[2]
	if name and name.text == "once" then
		local file = self:current()
		if file then
			self.once[file.path] = true
		end
	elseif name and name.text == "pack" and second and second.text == "(" then
		for index = 3, #items do
			local item = items[index]
			local text = item and item.text or ""
			if text == "push" then
				self.pack_stack[#self.pack_stack + 1] = self.pack
			elseif text == "pop" then
				self.pack = table.remove(self.pack_stack) or 0
			elseif tonumber(text) then
				self.pack = tonumber(text) or 0
			end
		end
		local third = items[3]
		if third and third.text == ")" then
			self.pack = 0
		end
	end
end

function Preprocessor:directive(reader, mark)
	--: is(reader, Reader); is(mark, Token)
	--: returns()
	local name = reader:next(true)
	if not name then
		return
	end
	local text = name.text
	if text == "define" or text == "undef" then
		local macro = reader:next(true)
		local items = line_of(reader)
		if not macro or macro.kind ~= "name" then
			self:fail(name, "#" .. text .. " needs a name")
		elseif text == "define" then
			self:define(macro, items)
		else
			self.macros[macro.text] = nil
		end
	elseif text == "if" or text == "ifdef" or text == "ifndef" then
		local items = line_of(reader)
		local first = items[1]
		local yes = false
		if text == "if" then
			yes = self:condition(items, name)
		elseif first then
			yes = (self.macros[first.text] ~= nil or QUESTIONS[first.text] or first.text == "__has_include") == (text == "ifdef")
		end
		self.conditions[#self.conditions + 1] = { is_active = yes, was_active = yes, was_else = false }
		if not yes then
			self:skip(reader)
		end
	elseif text == "else" or text == "elif" or text == "elifdef" or text == "elifndef" then
		reader:skip_line()
		if #self.conditions == 0 then
			self:fail(name, "#" .. text .. " without #if")
		else
			self:skip(reader)
		end
	elseif text == "endif" then
		reader:skip_line()
		if #self.conditions == 0 then
			self:fail(name, "#endif without #if")
		end
		table.remove(self.conditions)
	elseif text == "include" or text == "include_next" or text == "import" then
		self:include(line_of(reader), name, text == "include_next")
	elseif text == "error" then
		self:fail(name, "#error in the header: " .. as_text(line_of(reader)))
	elseif text == "pragma" then
		self:pragma(line_of(reader))
	elseif text == "warning" or text == "line" or text == "ident" or name.kind == "number" then
		reader:skip_line()
	else
		self:fail(name, "#" .. text .. " isn't known")
	end
end

return function(options)
	--: is(options, Options)
	local self = setmetatable({ options = options, files = {}, open_files = {}, frames = {}, conditions = {}, depths = {},
		macros = {}, once = {}, pack = 0, pack_stack = {}, is_isolated = false, is_left_empty = -1, spent = 0 }, Preprocessor)
	local names = {}
	for name in pairs(options.defines) do
		names[#names + 1] = name
	end
	table.sort(names)
	local lines = {}
	for index, name in ipairs(names) do
		lines[index] = "#define " .. name .. " " .. (options.defines[name] or "") .. "\n"
	end
	for _, path in ipairs(options.main) do
		lines[#lines + 1] = "#include <" .. path .. ">\n"
	end
	self:enter("(what the library's entry says)", table.concat(lines), 0)
	local result, packs, pack = {}, {}, 0
	--: is(result, List(Token)); is(packs, Map(Number, Number))
	while true do
		local token = self:next()
		if not token then
			break
		end
		if self.pack ~= pack then
			pack = self.pack
			packs[#result + 1] = pack
		end
		result[#result + 1] = token
	end
	if self.trouble then
		return nil, self.trouble
	end
	local headers = { tokens = result, macros = self.macros, files = self.files, packs = packs, expand = function(name)
		local list = self:expand_alone({ { kind = "name", text = name, file = 1, at = 1, starts_line = false, after_space = false } })
		-- Expansion was aborted at the limit, so the result would be incomplete.
		return self.trouble and {} or list
	end }
	--: is(headers, Headers)
	return headers, nil
end
