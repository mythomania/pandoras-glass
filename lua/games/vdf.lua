-- Parses VDF, Valve's text format of nested key-value pairs, which Steam uses for appmanifest_*.acf files, for example.

-- Keys are case-insensitive in VDF, so all are lowercase here. keys_in_order: the keys of both maps, in the order of the text. If a key is
-- repeated, the maps have its last value, and keys_in_order has it each time.
--: VdfBlock = { strings_by_key = Map(String, String), blocks_by_key = Map(String, VdfBlock), keys_in_order = List(String) }

local ESCAPES = { n = "\n", t = "\t" }
--: is(ESCAPES, Map(String, String))
local MAX_DEPTH = 50

-- Returns nil if the text isn't valid or is nested deeper than MAX_DEPTH.
local function parse_vdf(text)
	--: is(text, String)
	--: returns(Optional(VdfBlock))
	local position = 1
	-- Returns "{", "}" or "text" with the text. Returns nil at the end, or if a quote isn't closed.
	local function read_next_token()
		--: returns(Optional(String), Optional(String))
		while true do
			position = text:match("^%s*()", position) or position
			if text:sub(position, position + 1) ~= "//" then break end
			position = text:match("^[^\n]*()", position) or position
		end
		local character = text:sub(position, position)
		if character == "{" or character == "}" then
			position = position + 1
			return character, nil
		elseif character == '"' then
			local parts = {}
			--: is(parts, List(String))
			position = position + 1
			while true do
				local unescaped_text, next_position = text:match('^([^"\\]*)()', position)
				parts[#parts + 1] = unescaped_text
				position = next_position or position
				local next_character = text:sub(position, position)
				if next_character ~= "\\" then break end
				local escaped_character = text:sub(position + 1, position + 1)
				parts[#parts + 1] = ESCAPES[escaped_character] or escaped_character
				position = position + 2
			end
			if text:sub(position, position) ~= '"' then return nil, nil end
			position = position + 1
			return "text", table.concat(parts)
		end
		local unquoted_text, next_position = text:match('^([^%s"{}]+)()', position)
		if not unquoted_text or not next_position then return nil, nil end
		position = next_position
		return "text", unquoted_text
	end
	local function parse_block(depth)
		--: is(depth, Number)
		--: returns(Optional(VdfBlock))
		local parsed_block = { strings_by_key = {}, blocks_by_key = {}, keys_in_order = {} } --: is(parsed_block, VdfBlock)
		while true do
			local token_type, key = read_next_token()
			if token_type == "}" then return depth > 0 and parsed_block or nil end
			if not token_type then return depth == 0 and position > #text and parsed_block or nil end
			if not key then return nil end
			local lowercase_key = key:lower()
			local value_token_type, value = read_next_token()
			if value_token_type == "{" and depth < MAX_DEPTH then
				local child_block = parse_block(depth + 1)
				if not child_block then return nil end
				parsed_block.blocks_by_key[lowercase_key] = child_block
			elseif value then parsed_block.strings_by_key[lowercase_key] = value
			else return nil end
			parsed_block.keys_in_order[#parsed_block.keys_in_order + 1] = lowercase_key
		end
	end
	return parse_block(0)
end

return { parse = parse_vdf }
