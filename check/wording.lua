-- How the messages of the type checker name things: what is in the program by its own text, and types as annotations
-- write them.
local core = require("core")

local wording = {}

-- Code that is longer isn't quoted, and nor are types.
local LONGEST_CODE, LONGEST_TYPE = 40, 80

local ORDINALS = { "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth" }

-- "a Song first": which of several something is.
function wording.ordinal(index)
	return ORDINALS[index] or "as number " .. index
end

function wording.counted(count, word)
	return count .. " " .. word .. (count == 1 and "" or "s")
end

-- "a, b and c", with `word` before the last, or "nothing". most?: how many are named
function wording.list(texts, word, most)
	if #texts == 0 then
		return "nothing"
	end
	local shown = { unpack(texts, 1, most) }
	if #shown < #texts then
		shown[#shown] = #texts - #shown + 1 .. " more"
	end
	return #shown < 2 and shown[1] or table.concat(shown, ", ", 1, #shown - 1) .. " " .. word .. " " .. shown[#shown]
end

local show

local function show_list(types)
	local texts = {}
	for index, item in ipairs(types) do
		texts[index] = show(item)
	end
	return #texts == 0 and "{}" or "{ " .. table.concat(texts, ", ") .. " }"
end

function show(found)
	local kind = found.kind
	if kind == "Optional" then
		return "Optional(" .. show(found.of) .. ")"
	elseif kind == "Map" and found.key.kind == "Number" then
		return "List(" .. show(found.value) .. ")"
	elseif kind == "Map" then
		return "Map(" .. show(found.key) .. ", " .. show(found.value) .. ")"
	elseif kind == "Function" then
		return "Function(" .. show_list(found.params) .. ", " .. show_list(found.results) .. ")"
	elseif kind == "OneOf" then
		return "OneOf(" .. show_list(found.cases):sub(3, -3) .. ")"
	end
	return core.show(found)
end
wording.show = show

local function article(name)
	local is_vowel = name:find("^[AEFHILMNORSXaefhilmnorsx]%d*$") or name:find("^[AEIOaeio]") and not name:find("^[Oo]ne")
	return is_vowel and "an " or "a "
end

-- A name with its article.
function wording.a(name)
	return article(name) .. name
end

-- "a 'volume'", or "[1]"
function wording.a_key(key)
	return type(key) == "number" and "[" .. key .. "]" or article(key) .. "'" .. key .. "'"
end

-- A type with its article. Of a long one, only what it is.
function wording.type(found)
	local text = show(found)
	if found.is_any then
		return "a value of any type"
	elseif found.kind == "Parameter" then
		return "a value of type '" .. text .. "'"
	elseif found.kind == "OneOf" and #found.cases <= 3 then
		local texts = {}
		for index, case in ipairs(found.cases) do
			texts[index] = wording.a(case.name)
		end
		return wording.list(texts, "or")
	elseif #text > LONGEST_TYPE then
		return found.kind == "Function" and "a function" or found.kind == "Map" and "a " .. text:match("^%w+")
			or found.kind == "OneOf" and "one of " .. #found.cases .. " types" or wording.a(text:sub(1, LONGEST_TYPE) .. "...")
	end
	return wording.a(text)
end

-- A type that a value isn't of, and the one that it is of. Where only one is a function, that is all there is to say.
function wording.both_types(wanted, found)
	local texts = {}
	for index, one in ipairs({ wanted, found }) do
		local other = index == 1 and found or wanted
		texts[index] = one.kind == "Function" and other.kind ~= "Function" and "a function" or wording.type(one)
	end
	return texts[1], texts[2]
end

function wording.no_class(code)
	return code .. " is no class: a class is 'local C = {}', directly followed by 'C.__index = C'"
end

local LITERALS = { Number = true, String = true, True = true, False = true, Nil = true }

-- What an expression is called: its text in quotes, or what it is if that is too long.
function wording.code(node, source)
	while node.type == "Paren" do
		node = node.expr
	end
	local text = source:sub(node.from, node.to)
	local fits = #text <= LONGEST_CODE and not text:find("[\r\n]")
	if node.type == "Function" then
		return "this function"
	elseif node.type == "Table" then
		return "this table"
	elseif LITERALS[node.type] then
		return fits and text or "this " .. node.type
	elseif fits then
		return "'" .. text .. "'"
	elseif node.type == "Call" or node.type == "MethodCall" then
		local callee = node.type == "Call" and source:sub(node.callee.from, node.callee.to)
			or source:sub(node.from, node.method.to)
		return #callee <= LONGEST_CODE and not callee:find("[\r\n]") and "'" .. callee .. "(...)'" or "what this call gives"
	end
	return "this"
end

return wording
