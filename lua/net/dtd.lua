-- XML as DTDs describe it, as types (net.service_types) with the names that net.xml_values needs. For the ones in RFCs, which have namespaces.
--
--   dtd.reader() -> a Reader. Several documents can be read into one, as they refer to each other
--   Reader: read(text, space): all its declarations; space: the namespace of names without one. In a list, "DAV:prop" is "prop" in the
--       namespace "DAV:". A declaration that comes again replaces the one before
--     finish(): only after it the types are complete
--     names: the Types, by M.name(space, name). properties: { space, name } of each that is marked with "<!-- property -->"
-- An element without anything in it is an empty record, one of several is a record in which each may be there, and an element that has both text
-- and attributes has its text in the field "".
local types = require("net.service_types")

local M = {}

--: local Type = types.Type
--: Property = { space = String, name = String }
--: Reader = { read = Function({ String, String }, {}), finish = Function({}, {}), names = types.Names, properties = List(Property) }

function M.name(space, name)
	--: is(space, String)
	--: is(name, String)
	--: returns(String)
	return space .. " " .. name
end

function M.reader()
	--: returns(Reader)
	local names, properties = {}, {}
	--: is(names, types.Names); is(properties, List(Property))
	local attributes, is_property = {}, {}
	--: is(attributes, Map(String, List(types.Field))); is(is_property, Set(String))
	--: Element = { space = String, name = String, content = String }
	local elements, order = {}, {}
	--: is(elements, Map(String, Element)); is(order, List(String))

	local function split(name, space)
		--: is(name, String)
		--: is(space, String)
		--: returns(String, String)
		local own, rest = name:match("^(.*:)([^:]*)$")
		if not own or not rest then return space, name end
		-- "urn:ietf:params:xml:ns:caldav:calendar": of these only "DAV:" itself ends with a colon.
		return own == "DAV:" and own or own:sub(1, -2), rest
	end

	local function read(text, around)
		--: is(text, String)
		--: is(around, String)
		--: returns()

		for what, called, rest, mark in text:gmatch("<!(%u+)%s+(%S+)%s+([^>]*)>([^\n]*)") do
			--: is(what, String); is(called, String); is(rest, String); is(mark, String)
			local space, name = split(called, around)
			local key = M.name(space, name)
			if what == "ELEMENT" then
				if not elements[key] then order[#order + 1] = key end
				elements[key] = { space = space, name = name, content = rest }
				if mark:find("property", 1, true) and not is_property[key] then
					is_property[key] = true
					properties[#properties + 1] = { space = space, name = name }
				end
			elseif what == "ATTLIST" then
				local list, at = {}, 1
				--: is(list, List(types.Field))
				while true do
					local called, kind, after = rest:match("^%s*([%w:-]+)%s+(%b())%s*()", at)
					if not called then called, kind, after = rest:match("^%s*([%w:-]+)%s+(%u+)%s*()", at) end
					if not called or not kind or not after then break end
					local choices = nil
					--: is(choices, Optional(List(String)))
					if kind:sub(1, 1) == "(" then
						local found = {}
						--: is(found, List(String))
						for one in kind:gmatch("[%w-]+") do found[#found + 1] = one end
						choices = found
					end
					local usual, stop = rest:match('^"([^"]*)"()', after)
					if not stop then stop = rest:match("^#%u+()", after) end
					list[#list + 1] = { name = called, data_type = { discriminator = "text", choices = choices }, is_required = rest:find("^#REQUIRED", after) ~= nil, default_value = usual,
						xml = { name = called, is_attribute = true, is_flat = false } }
					at = stop or after
				end
				attributes[key] = list
			end
		end
	end

	local function content(element)
		--: is(element, Element)
		--: returns(List(types.Field), Boolean, Boolean)
		local fields, by_name = {}, {}
		--: is(fields, List(types.Field)); is(by_name, Map(String, Number))
		local text, at, has_text = element.content, 1, false
		local function add(name, is_required, is_many)
			--: is(name, String)
			--: is(is_required, Boolean)
			--: is(is_many, Boolean)
			--: returns()
			local space, own = split(name, element.space)
			local place = by_name[own]
			local before = place and fields[place]
			local of = { discriminator = "named", name = M.name(space, own) }
			--: is(of, Type)
			if before and place then is_required, is_many = is_required and before.is_required, true end
			local listed = { discriminator = "list", element_type = of }
			--: is(listed, Type)
			local field = { name = own, data_type = is_many and listed or of, is_required = is_required, xml = { name = own, space = space, is_attribute = false, is_flat = is_many } }
			--: is(field, types.Field)
			if place then fields[place] = field else
				fields[#fields + 1] = field
				by_name[own] = #fields
			end
		end
		local function group(is_required, is_many)
			--: is(is_required, Boolean)
			--: is(is_many, Boolean)
			--: returns()
			-- Whether it's a choice, and how often the whole group comes, stands after what is in it.
			local depth, i, is_choice = 0, at, false
			while i <= #text do
				local c = text:sub(i, i)
				if c == "(" then depth = depth + 1 elseif c == ")" then
					if depth == 0 then break end
					depth = depth - 1
				elseif c == "|" and depth == 0 then is_choice = true end
				i = i + 1
			end
			local often = text:sub(i + 1, i + 1)
			local required, many = is_required and not is_choice and often ~= "?" and often ~= "*", is_many or often == "*" or often == "+"
			while at < i do
				local c = text:sub(at, at)
				if c == "(" then
					at = at + 1
					group(required, many)
				else
					local name, mark, stop = text:match("^([%w:-]+)([?*+]?)()", at)
					if name and stop then
						add(name, required and mark ~= "?" and mark ~= "*", many or mark == "*" or mark == "+")
						at = stop
					else
						local after = text:match("^#PCDATA()", at)
						if after then has_text = true end
						at = after or at + 1
					end
				end
			end
			at = i + 1
			if text:find("^[?*+]", at) then at = at + 1 end
		end
		if text:find("^%s*%(") then
			at = (text:find("(", 1, true) or 0) + 1
			group(true, false)
		end
		return fields, has_text or text:find("^#?P?CDATA") ~= nil, text:find("^%s*ANY") ~= nil
	end

	return { read = read, names = names, properties = properties, finish = function()
		for _, key in ipairs(order) do
			local element = elements[key]
			if element then
				local fields, has_text, is_any = content(element)
				for _, one in ipairs(attributes[key] or {}) do fields[#fields + 1] = one end
				local is_plain = #fields == 0
				if has_text and is_plain then names[key] = { discriminator = "text" }
				else
					if has_text then fields[#fields + 1] = { name = "", data_type = { discriminator = "text" }, is_required = false, xml = { name = "", is_attribute = false, is_flat = false } } end
					names[key] = { discriminator = "record", fields = fields, additional_fields_type = (is_any or not has_text) and types.anything("others can have more in it") or nil }
				end
			end
		end
	end }
end

return M
