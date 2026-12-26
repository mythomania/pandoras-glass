-- The types of D-Bus ("D-Bus Specification", "Type System"), read from signatures.
--
--   types.parse(signature) -> its complete types, in order, or nil and why it isn't a signature
--   types.one(signature) -> the only one, or nil and why
local M = {}

-- code: the letter; "a" for an array, "(" for a struct, "{" for an entry of a dictionary, which only an array has.
-- of: what is inside. text: its own signature.
--: Type = { code = String, text = String, of = List(Type) }

-- "Signature strings"
local LONGEST, DEEPEST = 255, 32

local BASIC = {}
for code in ("ybnqiuxtdsogh"):gmatch(".") do BASIC[code] = true end
--: is(BASIC, Set(String))

local function read(text, at, arrays, structs)
	--: is(text, String)
	--: is(at, Number)
	--: is(arrays, Number)
	--: is(structs, Number)
	local code, of = text:sub(at, at), {}
	--: is(of, List(Type))
	if BASIC[code] or code == "v" then return { code = code, text = code, of = of }, at + 1 end
	if code == "a" then
		if arrays == DEEPEST then error("too many arrays in each other", 0) end
		if text:sub(at + 1, at + 1) ~= "{" then
			local item, after = read(text, at + 1, arrays + 1, structs)
			of[1] = item
			return { code = code, text = text:sub(at, after - 1), of = of }, after
		end
		if structs == DEEPEST then error("too many structs in each other", 0) end
		local key, middle = read(text, at + 2, arrays + 1, structs + 1)
		if not BASIC[key.code] then error("the key of a dictionary isn't a basic type", 0) end
		local held, last = read(text, middle, arrays + 1, structs + 1)
		if text:sub(last, last) ~= "}" then error("an entry of a dictionary isn't a key and a value", 0) end
		local inside = { key, held } --: is(inside, List(Type))
		of[1] = { code = "{", text = text:sub(at + 1, last), of = inside }
		return { code = code, text = text:sub(at, last), of = of }, last + 1
	elseif code == "(" then
		if structs == DEEPEST then error("too many structs in each other", 0) end
		local next_at = at + 1
		while text:sub(next_at, next_at) ~= ")" do
			local field, after = read(text, next_at, arrays, structs + 1)
			of[#of + 1] = field
			next_at = after
		end
		if #of == 0 then error("a struct with nothing in it", 0) end
		return { code = code, text = text:sub(at, next_at), of = of }, next_at + 1
	end
	error(code == "" and "it ends too early" or "no type is written " .. code, 0)
end
--: is_function(read, { String, Number, Number, Number }, { Type, Number })

local known = {}
--: is(known, Map(String, List(Type)))
local count = 0
-- Others choose what is read here, so it isn't kept without an end.
local MOST_KNOWN = 4096

function M.parse(signature)
	--: is(signature, String)
	local found = known[signature]
	if found then return found end
	if #signature > LONGEST then return nil, "a signature is longer than 255 bytes" end
	local list, why = attempt(function()
		local all, at = {}, 1
		--: is(all, List(Type))
		while at <= #signature do
			local one, after = read(signature, at, 0, 0)
			all[#all + 1] = one
			at = after
		end
		return all
	end)
	if not list then return nil, ("%q isn't a signature: %s"):format(signature, why or "?") end
	if count == MOST_KNOWN then known, count = {}, 0 end
	known[signature] = list
	count = count + 1
	return list
end
--: is_function(M.parse, { String }, { Optional(List(Type)), Optional(String) })

function M.one(signature)
	--: is(signature, String)
	local list, why = M.parse(signature)
	if not list then return nil, why end
	if #list ~= 1 then return nil, ("%q isn't one type"):format(signature) end
	return list[1]
end
--: is_function(M.one, { String }, { Optional(Type), Optional(String) })

return M
