-- Types as an annotation would write them, for people who ask for the type of a place. In errors, errors.lua shows them shorter.
--
-- describe(type) -> a text. "T1", "T2": what each use of a function decides. "?": nothing is known. "...": something is left out. What isn't a type that annotations can write, such as
--   what may be compared, is said in words
-- DEEP: so many levels of types without a name are written out. MOST: so many fields and cases of one
local in_order = require("annotated_lua.in_order")
local messages = require("annotated_lua.messages")

local DEEP, MOST = 4, 12

return function(whole)
	-- generic: the variables that each use of what is described decides anew. letters[type]: how one is called of which nothing else is known
	local generic, letters, count = {}, {}, 0
	local show

	-- Those that lead to each other get the same: what arrives in one arrives in the other.
	local function letter(type)
		if not letters[type] then
			count = count + 1
			local left = { type }
			while #left > 0 do
				local one = table.remove(left)
				if one.kind == "var" and not letters[one] then
					letters[one] = "T" .. count
					for _, bounds in ipairs({ one.lower, one.upper }) do
						for _, bound in ipairs(bounds) do
							left[#left + 1] = bound
						end
					end
				end
			end
		end
		return letters[type]
	end

	local function joined(list)
		return "{ " .. table.concat(list, ", ") .. " }"
	end
	local function pack(types, depth, is_read)
		local list = {}
		for index = 1, #types do
			list[index] = show(types[index], depth, is_read)
		end
		local rest = types.rest
		if rest and rest.kind ~= "nil" and not (rest.kind == "top") and not (rest.packs and #rest.packs == 0 and #rest.lower == 0) then
			list[#list + 1] = "Rest(" .. show(rest, depth, is_read) .. ")"
		end
		return #list > 0 and joined(list) or "{}"
	end

	-- parts: texts of the cases. has_nil: whether nil is one
	local function cases(parts, has_nil)
		local list, seen = {}, {}
		for _, part in ipairs(parts) do
			if not seen[part] then
				seen[part], list[#list + 1] = true, part
			end
		end
		if #list > MOST then
			list[MOST] = "..."
			for index = #list, MOST + 1, -1 do
				list[index] = nil
			end
		end
		local text = #list > 1 and "OneOf(" .. table.concat(list, ", ") .. ")" or list[1]
		if not text then
			return has_nil and "nil" or "?"
		end
		return has_nil and "Optional(" .. text .. ")" or text
	end

	-- What a variable is: of what can be read, all that arrives in it, and of what is only handed in, what it has to be. seen: those above
	local function variable(type, depth, is_read, seen)
		local parts, has_nil = {}, false
		local visited = {}
		local function visit(one, bounds)
			if visited[one] then
				return
			end
			visited[one] = true
			if one.kind == "var" then
				for _, bound in ipairs(one[bounds]) do
					visit(bound, bounds)
				end
			elseif one.kind == "nil" then
				has_nil = true
			elseif one.kind == "union" and not one.name and not (one.base and one.base.name) then
				for _, member in ipairs(one.members) do
					visit(member, bounds)
				end
			elseif one.kind == "split" then
				-- Only a test for nil says the same of all values that pass.
				if one.test.kind == "truthy" or one.test.kind == "nil" then
					visit(one.yes, bounds)
					visit(one.no, bounds)
				end
			elseif one.kind ~= "some" and one.kind ~= "nothing" and one.kind ~= "handled" and one.kind ~= "top" then
				parts[#parts + 1] = one
			end
		end
		visit(type, is_read and "lower" or "upper")
		if #parts == 0 and not has_nil then
			visited = {}
			visit(type, is_read and "upper" or "lower")
		end
		local texts = {}
		for index, one in ipairs(parts) do
			texts[index] = show(one, depth, is_read, seen)
		end
		return texts, has_nil
	end

	local function fields(type, depth, is_read)
		local list, keys = {}, {}
		local all = type.fields
		for _, key in ipairs(type.declared and type.order or {}) do
			keys[#keys + 1] = key
		end
		if #keys == 0 then
			for key in in_order(all) do
				keys[#keys + 1] = key
			end
		end
		for index, key in ipairs(keys) do
			if index > MOST then
				list[index] = "..."
				break
			end
			local entry = all[key]
			local own = entry.stated or entry.definition and entry.definition.scheme or entry.value or entry.get or entry.set
			local is_method = entry.is_method and own and own.kind == "function"
			local shown = entry.tag and messages.literal(entry.tag)
				or is_method and "Method(" .. pack({ unpack(own.params, 2) }, depth, not is_read) .. ", " .. pack(own.results, depth, is_read) .. ")"
				or own and show(own, depth, is_read) or "?"
			list[index] = messages.entry(key, shown)
		end
		return #list > 0 and joined(list) or "{}"
	end

	-- seen: the types above this one that have no name, as one can contain itself
	function show(type, depth, is_read, seen)
		local kind = type.kind
		seen = seen or {}
		if kind == "stored" then
			return type.of.name
		elseif kind == "prim" then
			return type.name
		elseif kind == "param" then
			return type.name
		elseif kind == "nil" then
			return "nil"
		elseif kind == "literal" then
			return type.base.name == "String" and messages.literal(type.value) or type.base.name
		elseif kind == "ordered" then
			return type.base and type.base.name or "Number or String"
		elseif kind == "constructor" then
			return type.name
		elseif kind == "union" and type.base then
			return "Optional(" .. show(type.base, depth, is_read, seen) .. ")"
		elseif type.args and not type.constructor.is_record then
			if depth <= 0 then
				return type.name .. "(...)"
			end
			local args = {}
			for index, one in ipairs(type.args) do
				args[index] = show(one, depth - 1, is_read, seen)
			end
			return type.name .. "(" .. table.concat(args, ", ") .. ")"
		elseif (kind == "union" or kind == "table" and (type.declared or type.class) or kind == "function" and type.declared) and type.name and type.name ~= "record" then
			return type.name
		elseif seen[type] or depth <= 0 then
			return "..."
		end
		seen[type] = true
		local text
		if kind == "var" then
			text = cases(variable(type, depth, is_read, seen))
			text = text == "?" and generic[type] and letter(type) or text
		elseif kind == "poly" then
			for one in pairs(type.generic) do
				generic[one] = true
			end
			text = show(type.body, depth, is_read, seen)
		elseif kind == "union" then
			local parts, has_nil = {}, false
			for _, member in ipairs(type.members) do
				if member.kind == "nil" then
					has_nil = true
				else
					parts[#parts + 1] = show(member, depth, is_read, seen)
				end
			end
			text = cases(parts, has_nil)
		elseif kind == "function" then
			local ways = {}
			for index, line in ipairs(type.results.lines or { type.results }) do
				ways[index] = pack(line, depth - 1, is_read)
			end
			text = "Function(" .. pack(type.params, depth - 1, not is_read) .. ", " .. table.concat(ways, ", ") .. ")"
		elseif kind == "table" and type.bound then
			text = show(type.bound, depth, is_read, seen)
		elseif kind == "table" and type.index and not next(type.fields) then
			local key = type.index.key.get or type.index.key.set
			local value = type.index.value.get or type.index.value.set
			local key_text = key and show(key, depth - 1, is_read, seen) or "?"
			-- Nil can be written to any list or map, to remove an item (types.map), so that it is one of the values says nothing.
			local value_text = value and (value.kind == "var" and cases((variable(value, depth - 1, is_read, seen)), false)
				or show(value, depth - 1, is_read, seen)) or "?"
			if type.shape == "set" then
				text = "Set(" .. key_text .. ")"
			elseif type.shape == "list" or not type.shape and key_text == "Number" then
				text = "List(" .. value_text .. ")"
			else
				text = "Map(" .. key_text .. ", " .. value_text .. ")"
			end
		elseif kind == "table" then
			text = fields(type, depth - 1, is_read)
		else
			text = "?"
		end
		seen[type] = nil
		return text
	end

	return show(whole, DEEP, true)
end
