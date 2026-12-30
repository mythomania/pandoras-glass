-- The types that the checker has inferred, as an annotation writes them: only with names that are declared already and can be written at that place.
--
-- inferred(types, scope, taken, is_own) -> { given, handed }: for the signature of one function, whose letters it chooses
--   types: of types.lua. taken: { [name] = true }: the letters that mean something there already
--   is_own(site) -> whether a test is in the function itself, and not in one that it hands the value on to
--   scope: { { name, type }[], parents = { [name] = name } }: the declared types that can be written at the place, each with how it is written there. parents: what this file says that they extend
--   handed(type, callers?, is_item?) -> what a parameter has to be. callers?: the types that calls hand to it, which decide where the function leaves it open
--     is_item: it is what is in a list or a map, where a test for nil only says that there may be none
--   by_calls(callers) -> the one type that all these calls hand over, as a text, or nil
--   given(type) -> what comes out as a result. A parameter that comes out again is what `handed` said of it
-- Both return a text, or nil and why there is none: { is, detail }. is:
--   "several"    more than one declared type fits; detail: their names. A type and one that it extends are two
--   "undeclared" it is a table that no declared type fits; detail: its fields
--   "one of"     it would need a OneOf that isn't declared; detail: the cases
--   "texts"      it is one of a few texts, so it is a String or a OneOf of them that isn't declared; detail: the texts
--   "elsewhere"  its type is declared where this file can't name it; detail: the name and the file
--   "open"       nothing says what it is, or only a test
--   "unknown"    there is an error in it, or it contains itself
-- It asks for nothing and changes no type, so what comes out doesn't depend on what was asked before.
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")

local function joined(list)
	return #list > 0 and "{ " .. table.concat(list, ", ") .. " }" or "{}"
end

return function(types, scope, taken, is_own)
	local NIL = types.NIL
	-- name_of[type or constructor]: how it is written here. text_of[variable]: what `handed` said of a parameter
	local name_of, text_of = {}, {}
	for _, one in ipairs(scope) do
		name_of[one.type] = name_of[one.type] or one.name
	end
	for name, type in in_order(types.provided) do
		name_of[type] = name
	end
	local with_fields = { { name = "String", type = types.string_library }, unpack(scope) }
	local find_like, other_of
	local letters, letter_count = {}, 0
	local function next_letter()
		local name
		repeat
			letter_count = letter_count + 1
			local round = math.floor((letter_count - 1) / 4)
			name = ("TUVW"):sub((letter_count - 1) % 4 + 1, (letter_count - 1) % 4 + 1) .. (round > 0 and round + 1 or "")
		until not taken[name]
		return name
	end
	local handed, given

	local function none(is, detail)
		return nil, { is = is, detail = detail }
	end

	-- All variables that lead to each other are one letter, as what arrives in one arrives in the other.
	local function letter(variable)
		if not letters[variable] then
			local name, left = next_letter(), { variable }
			while #left > 0 do
				local one = table.remove(left)
				if one.kind == "var" and not letters[one] then
					letters[one] = name
					for _, bounds in ipairs({ one.lower, one.upper }) do
						for _, bound in ipairs(bounds) do
							left[#left + 1] = (bound.kind == "var" or bound.kind == "split") and bound or nil
						end
					end
				elseif one.kind == "split" then
					left[#left + 1] = one.yes
					left[#left + 1] = one.no
				end
			end
		end
		return letters[variable]
	end

	-- What a type without variables at its top is written as. inner(type): for the types in it that go the same way, other: for those that go the other way
	local function written(type, inner, other)
		local kind = type.kind
		if type.is_wrong then
			return none("unknown")
		elseif kind == "prim" and not type.declared then
			return type.name
		elseif kind == "literal" then
			return type.base.name
		elseif kind == "param" then
			return type.name
		elseif kind == "union" and type.base then
			local text, why = written(type.base, inner, other)
			return text and "Optional(" .. text .. ")", why
		elseif type.args and not type.constructor.is_record then
			local name = name_of[type.constructor]
			if not name then
				return none("elsewhere", type.name .. " of " .. (type.file or "?"))
			end
			local list = {}
			for index, argument in ipairs(type.args) do
				local text, why = inner(argument)
				if not text then
					return nil, why
				end
				list[index] = text
			end
			return name .. "(" .. table.concat(list, ", ") .. ")"
		elseif kind == "table" and type.bound then
			return written(type.bound, inner, other)
		elseif kind == "function" and type.made_for then
			return written(type.made_for, inner, other)
		elseif name_of[type] then
			return name_of[type]
		elseif kind ~= "function" and type.name and type.name ~= "record" and (type.declared or type.class or kind == "union") then
			return none("elsewhere", type.name .. " of " .. (type.file or "?"))
		elseif kind == "union" then
			local list = {}
			for index, member in ipairs(type.members) do
				list[index] = member
			end
			return nil, { is = "cases", members = list }
		elseif kind == "function" then
			local parts = {}
			for index, pack in ipairs({ type.params, unpack(type.results.lines or { type.results }) }) do
				local list = {}
				for place, part in ipairs(pack) do
					local text, why = (index == 1 and other or inner)(part)
					if not text then
						return nil, why
					end
					list[place] = text
				end
				local rest = pack.rest
				if index > 1 and rest and rest.packs and #rest.packs == 0 then
					return none("unknown")
				elseif rest and rest.kind ~= "top" then
					local text, why = (index == 1 and other or inner)(rest)
					if not text then
						return nil, why
					end
					list[#list + 1] = "Rest(" .. text .. ")"
				end
				parts[index] = joined(list)
			end
			local text = "Function(" .. table.concat(parts, ", ") .. ")"
			-- One that is written there is of no declared type, but could be meant as one of those that say the same.
			local names = {}
			for _, one in ipairs(type.site and not type.declared and scope or {}) do
				local other = one.type
				if other.kind == "function" and other.declared then
					local lists = {}
					for index, pack in ipairs({ other.params, unpack(other.results.lines or { other.results }) }) do
						local list = {}
						for place, part in ipairs(pack) do
							list[place] = written(part, index == 1 and handed or given, index == 1 and given or handed) or "?"
						end
						lists[index] = joined(list)
					end
					names[#names + 1] = "Function(" .. table.concat(lists, ", ") .. ")" == text and one.name or nil
				end
			end
			if #names > 0 then
				return none("several", text .. ", " .. table.concat(names, ", "))
			end
			return text
		elseif kind == "table" and type.shape and not type.index and not next(type.fields) then
			return none("open")
		elseif kind == "table" and type.index and not next(type.fields) then
			local key, value = type.index.key, type.index.value
			local shape = type.shape or type.closed and type.is_map and "map"
			if not shape then
				local text = key.get and inner(key.get)
				shape = text == "Number" and "list" or text and "map"
			end
			if not shape then
				return none("open")
			end
			local value_text, why = inner(value.get or value.set)
			-- Nil can be written to any list or map, to remove an item.
			value_text = value_text and (value_text:match("^Optional(%b())$") or "(" .. value_text .. ")"):sub(2, -2)
			if shape == "list" then
				return value_text and "List(" .. value_text .. ")", why
			end
			local key_text, key_why = inner(key.get or key.set)
			if not key_text then
				return nil, key_why
			elseif shape == "set" then
				return "Set(" .. key_text .. ")"
			end
			return value_text and "Map(" .. key_text .. ", " .. value_text .. ")", why
		elseif kind == "table" then
			local keys = {}
			for key in in_order(type.fields) do
				keys[#keys + 1] = tostring(key)
			end
			local like = type.open and not type.class and not type.instances and find_like(type) or {}
			if #like == 1 then
				return like[1]
			end
			return none(#like == 0 and "undeclared" or "several", table.concat(#like == 0 and keys or like, ", "))
		end
		return none("open")
	end

	-- The OneOfs whose cases are being written, to compare them. What is in a case isn't that OneOf unless it has its name.
	local comparing = {}
	-- One text for several types that all can be there. has_nil: so can nil
	local function together(members, has_nil, inner, other)
		local texts, seen, whole = {}, {}, {}
		for _, member in ipairs(members) do
			local text, why = written(member, inner, other)
			if not text and why.is ~= "cases" then
				return nil, why
			elseif text then
				local bare = text:match("^Optional(%b())$")
				has_nil, text = has_nil or bare ~= nil, bare and bare:sub(2, -2) or text
				if not seen[text] then
					seen[text], texts[#texts + 1], whole[#whole + 1] = true, text, member
				end
			else
				for _, one in ipairs(why.members) do
					if one == NIL then
						has_nil = true
					else
						local part, reason = written(one, inner, other)
						if not part then
							return nil, reason.is == "cases" and { is = "unknown" } or reason
						elseif not seen[part] then
							seen[part], texts[#texts + 1], whole[#whole + 1] = true, part, one
						end
					end
				end
			end
		end
		if #texts == 0 then
			return none("open")
		elseif #texts == 1 and #members > 1 and members[1].kind == "literal" then
			local values, count, names = {}, 0, {}
			for _, one in ipairs(members) do
				if not values[one] then
					values[one], count = true, count + 1
				end
			end
			for _, one in ipairs(scope) do
				local union, is_same = one.type, one.type.kind == "union" and one.type.name and #one.type.members == count
				for _, member in ipairs(is_same and union.members or {}) do
					is_same = is_same and values[member]
				end
				names[#names + 1] = is_same and one.name or nil
			end
			if #names > 1 then
				return none("several", table.concat(names, ", "))
			end
			texts[1] = names[1] or texts[1]
		elseif #texts > 1 then
			-- A OneOf that is declared with just these cases, or a case beside the OneOf that has it
			local found = {}
			for _, one in ipairs(scope) do
				local union = one.type
				if union.kind == "union" and union.name and not union.args and not comparing[union] then
					comparing[union] = true
					local cases, count, is_same = {}, 0, true
					for _, member in ipairs(union.members) do
						local text = written(member, inner, other)
						is_same = is_same and text ~= nil
						if text and not cases[text] then
							cases[text], count = true, count + 1
						end
					end
					comparing[union] = nil
					local own = 0
					for _, text in ipairs(texts) do
						is_same = is_same and (cases[text] or text == one.name)
						own = own + (cases[text] and 1 or count)
					end
					if is_same and own >= count and count > 1 then
						found[#found + 1] = one.name
					end
				end
			end
			if #found > 1 then
				return none("several", table.concat(found, ", "))
			elseif #found == 0 then
				table.sort(texts)
				return none("one of", table.concat(texts, ", "))
			end
			texts = found
		end
		return has_nil and "Optional(" .. texts[1] .. ")" or texts[1]
	end

	-- arriving[variable] = { { source, has_no_nil } }: the parameters, and what is in them, whose value gets there. The checker notes a bound between two variables only at one of
	-- them. has_no_nil: a test on the way leaves nil out
	local arriving = {}
	local function follow(source)
		local seen, go = {}, nil
		go = deep(function(type, has_no_nil)
			if type.kind == "split" then
				local is_nil = type.test.kind == "nil"
				if is_nil or type.test.kind == "truthy" then
					go(is_nil and type.no or type.yes, true)
				end
			elseif type.kind == "var" and not seen[type] then
				seen[type] = true
				if type ~= source then
					arriving[type] = arriving[type] or {}
					table.insert(arriving[type], { source = source, has_no_nil = has_no_nil })
				end
				for _, upper in ipairs(type.upper) do
					go(upper, has_no_nil)
				end
			end
		end)
		go(source, false)
	end

	-- The declared types that a table without a type could be: they have all of its fields, and it has all that they need.
	function find_like(type)
		local names = {}
		for _, one in ipairs(scope) do
			local other = one.type
			if other.kind == "table" and other.declared and not other.args and other.order then
				local is_like = next(type.fields) ~= nil
				for key in pairs(type.fields) do
					is_like = is_like and other.fields[key] ~= nil and not other.fields[key].is_method
				end
				for key, entry in pairs(is_like and other.fields or {}) do
					is_like = is_like and (type.fields[key] ~= nil or entry.get.base ~= nil)
					local own = type.fields[key] and (type.fields[key].value or type.fields[key].get)
					-- A text that tells the cases of a OneOf apart
					if is_like and entry.tag and own then
						local has_tag = type.fields[key].tag == entry.tag
						for _, lower in ipairs(own.lower or { own }) do
							has_tag = has_tag or lower.kind == "literal" and lower.value == entry.tag
						end
						is_like = has_tag
					end
				end
				names[#names + 1] = is_like and one.name or nil
				names[#names + 1] = is_like and other_of(other) or nil
			end
		end
		return names
	end

	local reading = {}
	given = deep(function(type, is_any)
		if type.kind == "poly" then
			type = type.body
		end
		if type.kind ~= "var" then
			if type == NIL then
				return none("open")
			end
			return together({ type }, false, given, handed)
		elseif text_of[type] then
			return text_of[type]
		elseif type.is_wrong or reading[type] then
			return none("unknown")
		end
		reading[type] = true
		local members, has_nil, seen, variables, whys = {}, false, {}, {}, nil
		local look
		look = deep(function(one)
			if seen[one] then
				return
			end
			seen[one] = true
			if one.is_wrong then
				whys = { is = "unknown" }
			elseif one.kind == "var" and text_of[one] then
				members[#members + 1] = { kind = "prim", name = text_of[one] }
			elseif one.kind == "var" then
				for _, from in ipairs(arriving[one] or {}) do
					local text = text_of[from.source]
					local bare = text and text:match("^Optional(%b())$")
					has_nil = has_nil or bare ~= nil and not from.has_no_nil
					if text then
						members[#members + 1] = { kind = "prim", name = bare and bare:sub(2, -2) or text }
					end
				end
				if #one.lower == 0 and not arriving[one] then
					variables[#variables + 1] = one
				end
				for _, lower in ipairs(one.lower) do
					look(lower)
				end
			elseif one == NIL then
				has_nil = true
			elseif one.kind == "poly" then
				look(one.body)
			else
				members[#members + 1] = one
			end
		end)
		look(type)
		local text, why
		if whys then
			why = whys
		elseif #members == 0 and #variables > 0 then
			text = letter(variables[1])
			for _, one in ipairs(variables) do
				if letter(one) ~= text then
					text, why = nil, { is = "open" }
					break
				end
			end
			text = text and has_nil and "Optional(" .. text .. ")" or text
		elseif #members == 0 then
			-- Only ever nil: what else it is to be isn't known.
			why = { is = "open" }
		else
			text, why = together(members, has_nil, given, handed)
			local literals, first = 0, {}
			for _, one in ipairs(members) do
				local other = text and not is_any and one.kind ~= "literal" and other_of(one)
				if other and text ~= other and text ~= "Optional(" .. other .. ")" then
					text, why = nil, { is = "several", detail = text .. ", " .. other }
				end
				if one.kind == "literal" and one.base == types.STRING and not first[one.value] then
					literals, first[one.value], first[literals + 1] = literals + 1, true, ("%q"):format(one.value)
				end
			end
			if text and text:find("String", 1, true) and not is_any and literals > 1 and #members == literals then
				text, why = nil, { is = "texts", detail = table.concat(first, ", ") }
			end
		end
		reading[type] = nil
		return text, why
	end)

	-- Whether nil can be handed to all that a parameter is used for.
	local accepts_nil
	accepts_nil = deep(function(type, seen)
		local kind = type.kind
		if kind == "var" then
			if not seen[type] then
				seen[type] = true
				for _, upper in ipairs(type.upper) do
					if not accepts_nil(upper, seen) then
						return false
					end
				end
			end
			return true
		elseif kind == "split" then
			return accepts_nil(types.passes(NIL, type.test) and type.yes or type.no, seen)
		elseif kind == "union" then
			for _, member in ipairs(type.members) do
				if member == NIL or member.kind == "top" then
					return true
				end
			end
			return false
		end
		return kind == "top" or type == NIL
	end)

	-- Whether a value that has these fields or methods can be of that type: of a union, any case that is a table.
	local function has_fields(type, keys)
		for _, member in ipairs(type.kind == "union" and type.members or { type }) do
			local has_all = member.kind == "table" and member.fields ~= nil
			for _, key in ipairs(has_all and keys or {}) do
				has_all = has_all and (member.fields[key] or member.class and member.class.fields[key]) ~= nil
			end
			if has_all then
				return true
			end
		end
		return false
	end

	-- Whether another declared type that can be written here could be meant as well as this one: one that it extends, or a OneOf that it is a case of
	function other_of(type)
		if type.kind == "union" and type.base then
			type = type.base
		end
		type = type.bound or type
		-- What this file itself says of types of others isn't kept with them once it is checked.
		local own_parent = scope.parents and scope.parents[name_of[type] or ""]
		if own_parent then
			return own_parent
		end
		for _, one in ipairs(scope) do
			local other = one.type
			if other ~= type and other.kind ~= "constructor" and (type.kind == "table" or type.kind == "function" or type.kind == "literal") then
				if type.kind ~= "literal" and type.name and types.as_parent(type, other) then
					return one.name
				end
				for _, member in ipairs(other.kind == "union" and other.name and other.members or {}) do
					if member == type then
						return one.name
					end
				end
			end
		end
	end
	-- What a variable can be, without the variables. -> false if an error is in it or nothing is known of it
	local function each_in(type, visit, seen)
		if type.is_wrong then
			return false
		elseif type.kind == "var" then
			if #type.lower == 0 then
				return false
			end
			for _, lower in ipairs(seen[type] and {} or type.lower) do
				seen[type] = true
				if not each_in(lower, visit, seen) then
					return false
				end
			end
		else
			visit(type)
		end
		return true
	end
	-- -> the one type that all calls hand over, or nil; whether one of them hands over nil; whether it is known of all of them what they hand over
	local function handed_by(callers)
		local found, has_nil, is_known, is_one = nil, false, callers ~= nil and #callers > 0, true
		for _, one in ipairs(callers or {}) do
			if one == NIL then
				has_nil = true
			else
				is_known = each_in(one, function(type)
					if type == NIL then
						has_nil = true
					else
						is_one = is_one and not other_of(type)
					end
				end, {}) and is_known
				local own = given(one, true)
				local bare = own and own:match("^Optional(%b())$")
				has_nil, own = has_nil or bare ~= nil, bare and bare:sub(2, -2) or own
				is_one = is_one and own ~= nil and not own:find("%f[%w_.]%u%d?%f[^%w_]") and (not found or found == own)
				found = own
			end
		end
		return is_one and found or nil, has_nil, is_known
	end
	local asking = {}
	-- What a function has to be that is called so. One of the declared types of functions that take as many could be meant as well.
	local function called(demand)
		local params, results = {}, {}
		for index, type in ipairs(demand.params) do
			local text, why = given(type)
			if not text then
				return nil, why
			end
			params[index] = text
		end
		if demand.params.rest then
			return none("open")
		end
		-- How many results the call asks for. What it does with one isn't always known, and then it is a letter of its own.
		local count, wanted = 0, { unpack(demand.results) }
		for place, type in in_order(demand.results.rest and demand.results.rest.items or {}) do
			wanted[#demand.results + place] = type
		end
		for index = 1, table.maxn(wanted) do
			local type = wanted[index] or types.var(0)
			local text, why = handed(type)
			if not text then
				return nil, why
			end
			results[index] = text
			count = wanted[index] and index or count
		end
		local names = {}
		for _, one in ipairs(scope) do
			local func = one.type.kind == "constructor" and one.type.body or one.type
			if func and func.kind == "function" and #func.params == #params then
				local is_like = true
				for index, type in ipairs(func.params) do
					local text = written(type, given, handed)
					is_like = is_like and (type.kind ~= "prim" and type.kind ~= "table" or text == params[index] or params[index]:find("^%u%d?$") ~= nil)
				end
				names[#names + 1] = is_like and one.name .. (one.type.kind == "constructor" and "(...)" or "") or nil
			end
		end
		local text = "Function(" .. joined(params) .. ", " .. joined({ unpack(results, 1, count) }) .. ")"
		if #names > 0 then
			return none("several", text .. ", " .. table.concat(names, ", "))
		end
		return text
	end
	handed = deep(function(type, callers, is_item)
		if type.kind == "poly" then
			type = type.body
		end
		if type.kind ~= "var" then
			return together({ type }, false, handed, given)
		elseif text_of[type] then
			return text_of[type]
		elseif type.is_wrong or asking[type] then
			return none("unknown")
		end
		asking[type] = true
		-- demands: one list for each, of the types that would do. fields: the keys that are used of it, items: the demands of what is in it
		local demands, fields, has_field, items, calls = {}, {}, {}, {}, {}
		local seen, is_tested, takes_nil, has_order, is_list, has_split = {}, false, false, false, false, false
		-- One that an error was found for fits everything, which says nothing.
		local is_wrong = false
		local look
		look = deep(function(one, site)
			local kind = one.kind
			if seen[one] then
				return
			end
			seen[one] = true
			is_wrong = is_wrong or one.is_wrong
			if kind == "var" then
				for index, upper in ipairs(one.upper) do
					look(upper, one.upper_from[index])
				end
			elseif kind == "split" then
				if one.test.kind == "truthy" or one.test.kind == "nil" then
					-- Where a `for` ends, the function doesn't ask whether it is nil.
					if one.test.kind == "truthy" or one.yes ~= types.TOP then
						if site and is_own(site) then
							is_tested = true
						else
							takes_nil = true
						end
					end
					-- What only nil or false gets to says nothing of all others.
					look(one.test.kind == "truthy" and one.yes or one.no, site)
				else
					has_split = true
				end
			elseif kind == "ordered" then
				if one.base then
					demands[#demands + 1] = { one.base }
				else
					has_order = true
				end
			elseif kind == "union" and not one.name and not one.args and not (one.base and one.base.name) then
				local list = {}
				for _, member in ipairs(one.members) do
					if member == NIL then
						takes_nil = true
					else
						list[#list + 1] = member
					end
				end
				demands[#demands + 1] = list
			elseif kind == "union" and one.base then
				takes_nil = true
				demands[#demands + 1] = { one.base }
			elseif kind == "table" and not one.declared and not one.open then
				is_list = is_list or one.shape == "list"
				for key in in_order(one.fields) do
					if not has_field[key] then
						has_field[key], fields[#fields + 1] = true, key
					end
				end
				if one.index then
					items[#items + 1] = one
				end
			elseif kind == "function" and one.direct then
				calls[#calls + 1] = one
			elseif kind == "function" or kind == "prim" or kind == "literal" or kind == "table" or kind == "union" or kind == "param" then
				demands[#demands + 1] = { one }
			end
		end)
		look(type)
		if is_wrong then
			asking[type] = nil
			return none("unknown")
		end
		if has_split then
			-- It is told apart by `type`, so it can be more than one.
			local name = #demands == 1 and #demands[1] == 1 and demands[1][1].kind == "union" and name_of[demands[1][1]]
			asking[type] = nil
			if not name then
				return none("one of")
			end
		end
		local can_be_nil = accepts_nil(type, {})
		local text, why

		-- What fits every demand, of the types that are in them.
		local fitting, by_text = {}, {}
		for _, list in ipairs(demands) do
			for _, one in ipairs(list) do
				local own, reason = written(one, handed, given)
				if not own then
					why = why or reason.is ~= "cases" and reason or { is = "unknown" }
				elseif not by_text[own] then
					local fits_all = true
					for _, others in ipairs(demands) do
						local fits = false
						for _, other in ipairs(others) do
							fits = fits or other == one or written(other, handed, given) == own or types.is_a(one, other) == true
						end
						fits_all = fits_all and fits
					end
					by_text[own] = true
					fitting[#fitting + 1] = fits_all and own or nil
				end
			end
		end
		if #demands > 0 and not why then
			if #calls > 0 and fitting[1] and fitting[1]:find("^Function%(") then
				-- What it is handed on as says nothing of what it is called with here.
				why = { is = "open" }
			elseif #fitting == 1 then
				text = fitting[1]
			elseif #fitting > 1 then
				why = { is = "several", detail = table.concat(fitting, ", ") }
			else
				why = { is = "unknown" }
			end
		elseif #demands == 0 and #calls > 0 and #fields == 0 and #items == 0 then
			for _, one in ipairs(calls) do
				local own, reason = called(one)
				if not own or text and text ~= own then
					text, why = nil, reason or { is = "open" }
					break
				end
				text = own
			end
		elseif #demands == 0 and #items > 0 and #fields == 0 and #calls == 0 then
			local keys, values = {}, {}
			for _, one in ipairs(items) do
				local key, value = one.index.key, one.index.value
				keys[#keys + 1] = key.get and { key.get, handed } or key.set and { key.set, given } or nil
				if value.get then
					values[#values + 1] = { value.get, handed }
				end
				if value.set then
					values[#values + 1] = { value.set, given }
				end
			end
			-- What each of them says; one that says nothing counts only if all do.
			local function agreed(list)
				local found, reason
				for _, pair in ipairs(list) do
					local own, no = pair[2](pair[1], nil, true)
					own = own and (own:match("^Optional(%b())$") or "(" .. own .. ")"):sub(2, -2)
					local is_letter = own and own:find("^%u%d?$")
					if own and (not found or found:find("^%u%d?$") and not is_letter) then
						found = own
					elseif own and own ~= found and not is_letter then
						return nil, { is = "open" }
					elseif not own and no.is ~= "open" then
						return nil, no
					end
					reason = reason or no
				end
				return found, reason or { is = "open" }
			end
			local value, no = agreed(values)
			local key = agreed(keys)
			if not value then
				why = no
			elseif is_list then
				text = "List(" .. value .. ")"
			elseif key == "Number" then
				why = { is = "several", detail = "List(" .. value .. "), Map(Number, " .. value .. ")" }
			elseif key then
				text = "Map(" .. key .. ", " .. value .. ")"
			end
		elseif #demands == 0 and #fields > 0 then
			local names = {}
			for _, one in ipairs(with_fields) do
				if one.type.kind == "table" or one.type.kind == "union" and not one.type.base then
					names[#names + 1] = has_fields(one.type, fields) and one.name or nil
				elseif one.type.kind == "constructor" and one.type.body and has_fields(one.type.body, fields) then
					names[#names + 1] = one.name .. "(...)"
				end
			end
			for index, key in ipairs(fields) do
				fields[index] = tostring(key)
			end
			if #names == 1 and not names[1]:find("...", 1, true) then
				text = names[1]
			else
				why = #names == 0 and { is = "undeclared", detail = table.concat(fields, ", ") }
					or { is = "several", detail = table.concat(names, ", "), names = names }
			end
		end

		if not text and (not why or why.is == "several" or why.is == "open") then
			local from_calls, has_nil = handed_by(callers)
			local is_possible = from_calls ~= nil
			if is_possible and why and why.is == "several" then
				is_possible = (", " .. why.detail .. ", "):find(", " .. from_calls .. ", ", 1, true) ~= nil
			end
			if is_possible then
				text, why = has_nil and "Optional(" .. from_calls .. ")" or from_calls, nil
			elseif not why and (not is_tested and not takes_nil or is_item) and not has_order and not has_split then
				-- Anything fits, and nothing looks at it.
				text = letter(type)
			end
		end
		asking[type] = nil
		if not text then
			return nil, why or { is = "open" }
		end
		local is_letter = text:find("^%u%d?$")
		if can_be_nil and (is_tested or takes_nil) and not is_item and not is_letter and not text:find("^Optional%(") then
			-- Whether nil ever arrives: calls say so, if all of them are known. A function that asks for nil expects it, but a Boolean is asked for itself.
			local _, has_nil, is_known = handed_by(callers)
			if has_nil or is_tested and text ~= "Boolean" and not (is_known and callers.is_all) then
				text = "Optional(" .. text .. ")"
			elseif not (is_known and callers.is_all) then
				return none("several", text .. ", Optional(" .. text .. ")")
			end
		end
		text_of[type] = text
		follow(type)
		return text
	end)

	return { handed = handed, given = given, by_calls = function(callers)
		local text, has_nil = handed_by(callers)
		return text and has_nil and "Optional(" .. text .. ")" or text
	end }
end
