-- Valve's text form for data, as in Steam's appmanifest_*.acf: "key" "value" and "key" { ... }.
--
--   vdf(text) -> a Block, or nil if it isn't one. Keys are compared in small letters there, so all are small here
--   Block: texts: by key. blocks: by key. order: all keys as they stand
--: Block = { texts = Map(String, String), blocks = Map(String, Block), order = List(String) }

local ESCAPES = { n = "\n", t = "\t" }
--: is(ESCAPES, Map(String, String))
local DEEPEST = 50

local function vdf(text)
	--: is(text, String)
	local at = 1
	local function token()
		while true do
			at = text:match("^%s*()", at) or at
			if text:sub(at, at + 1) ~= "//" then break end
			at = text:match("^[^\n]*()", at) or at
		end
		local sign = text:sub(at, at)
		if sign == "{" or sign == "}" then
			at = at + 1
			return sign, nil
		elseif sign == '"' then
			local parts = {}
			--: is(parts, List(String))
			at = at + 1
			while true do
				local some, stop = text:match('^([^"\\]*)()', at)
				parts[#parts + 1] = some
				at = stop or at
				local mark = text:sub(at, at)
				if mark ~= "\\" then break end
				local escaped = text:sub(at + 1, at + 1)
				parts[#parts + 1] = ESCAPES[escaped] or escaped
				at = at + 2
			end
			if text:sub(at, at) ~= '"' then return nil, nil end
			at = at + 1
			return "text", table.concat(parts)
		end
		local word, stop = text:match('^([^%s"{}]+)()', at)
		if not word or not stop then return nil, nil end
		at = stop
		return "text", word
	end
	--: is_function(token, {}, { Optional(String), Optional(String) })
	local function block(depth)
		--: is(depth, Number)
		local own = { texts = {}, blocks = {}, order = {} } --: is(own, Block)
		while true do
			local kind, key = token()
			if kind == "}" then return depth > 0 and own or nil end
			if not kind then return depth == 0 and at > #text and own or nil end
			if not key then return nil end
			local small = key:lower()
			local next_kind, value = token()
			if next_kind == "{" and depth < DEEPEST then
				local inner = block(depth + 1)
				if not inner then return nil end
				own.blocks[small] = inner
			elseif value then own.texts[small] = value
			else return nil end
			own.order[#own.order + 1] = small
		end
	end
	--: is_function(block, { Number }, { Optional(Block) })
	return block(0)
end
--: is_function(vdf, { String }, { Optional(Block) })

return { read = vdf }
