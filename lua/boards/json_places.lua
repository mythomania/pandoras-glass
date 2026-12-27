-- Where everything stands in a text of JSON, to change some of it while all other bytes stay: also the order of fields, spaces, and what nobody here knows.
--
--   json_places.read(text, pause) -> the Place of all of it, or nil and why. An empty text is an empty object, as some programs begin a file so. pause: nil, or called between values, as in_pieces has it
--     Place: from_byte to to_byte: the first and the last, counted from 1. value: as web.json has it
--       fields: the Place of the value of each field. items: of each item of a list
--   json_places.changes(text) -> Changes, all of them about places in that text:
--     set(object, name, value): also if there is no such field yet; nil: it goes. add(list, value): at its end. remove(list, number)
--     text() -> the new text
local json = require("web.json")

local M = {}

--: local Json = json.Json
--: Place = { from_byte = Number, to_byte = Number, value = Json, fields = Map(String, Place), items = List(Place), names = List(String), name_places = List(Place) }
--: Splice = { from_byte = Number, to_byte = Number, text = String, order = Number }
--: Changes = { set = Function({ Place, String, Optional(Json) }, {}), add = Function({ Place, Json }, {}), remove = Function({ Place, Number }, {}), text = Function({}, { String }) }

local DEEPEST = 64
-- Of all that is neither an object nor a list. Nothing is ever put in.
local NO_FIELDS, NO_PLACES, NO_NAMES = {}, {}, {} --: is(NO_FIELDS, Map(String, Place)); is(NO_PLACES, List(Place)); is(NO_NAMES, List(String))

function M.read(text, pause)
	--: is(text, String); is(pause, Optional(Function({}, {})))
	if not text:find("%S") then text = "{}" end
	local value = json.read(text, DEEPEST, pause)
	if value == nil then return nil, "it isn't valid JSON" end
	-- From here on it's known to be right.
	local at = 1
	local function space() at = text:match("^[ \t\r\n]*()", at) or at end
	--: is_function(space, {}, {})
	local function take(own)
		--: is(own, Json)
		space()
		if pause then pause() end
		local is_object, is_list = false, false
		if type(own) == "table" then is_object, is_list = own.is == "object", own.is == "list" end
		-- Most values have nothing in them, and share the empty ones.
		local place = { from_byte = at, to_byte = at, value = own, fields = is_object and {} or NO_FIELDS, items = is_list and {} or NO_PLACES, names = is_object and {} or NO_NAMES, name_places = is_object and {} or NO_PLACES } --: is(place, Place)
		local first = text:sub(at, at)
		if first == '"' then
			at = at + 1
			while text:sub(at, at) ~= '"' do at = at + (text:sub(at, at) == "\\" and 2 or 1) end
			at = at + 1
		elseif is_object and type(own) == "table" and own.is == "object" then
			at = at + 1
			space()
			while text:sub(at, at) ~= "}" do
				if text:sub(at, at) == "," then at = at + 1 space() end
				local name_place = take("")
				local name = json.read(text:sub(name_place.from_byte, name_place.to_byte))
				space()
				at = at + 1
				if type(name) == "string" then
					local inner = own.fields[name]
					if inner == nil then inner = false end
					place.fields[name] = take(inner)
					place.names[#place.names + 1], place.name_places[#place.name_places + 1] = name, name_place
				end
				space()
			end
			at = at + 1
		elseif is_list and type(own) == "table" and own.is == "list" then
			at = at + 1
			space()
			while text:sub(at, at) ~= "]" do
				if text:sub(at, at) == "," then at = at + 1 end
				local inner = own.items[#place.items + 1]
				if inner == nil then inner = false end
				place.items[#place.items + 1] = take(inner)
				space()
			end
			at = at + 1
		else at = text:match("^[^%s,%]}]+()", at) or at + 1 end
		place.to_byte = at - 1
		return place
	end
	--: is_function(take, { Json }, { Place })
	return take(value), nil
end
--: is_function(M.read, { String, Optional(Function({}, {})) }, { Optional(Place), Optional(String) })

function M.changes(text)
	--: is(text, String)
	if not text:find("%S") then text = "{}" end
	--: Pending = { place = Place, values = Map(String, Json), gone = Set(String), new = List(String), removed = Map(Number, Boolean), added = List(Json) }
	local all, by_place = {}, {}
	--: is(all, List(Pending)); is(by_place, Map(Number, Pending))
	local function of(place)
		--: is(place, Place)
		local own = by_place[place.from_byte]
		if own then return own end
		local new = { place = place, values = {}, gone = {}, new = {}, removed = {}, added = {} } --: is(new, Pending)
		all[#all + 1], by_place[place.from_byte] = new, new
		return new
	end
	--: is_function(of, { Place }, { Pending })
	local function between(from_byte, to_byte) return (text:sub(from_byte, to_byte):gsub("[^ \t\r\n]", "")) end
	--: is_function(between, { Number, Number }, { String })

	return { set = function(object, name, value)
		local own = of(object)
		if value == nil then own.gone[name], own.values[name] = true, nil return end
		if own.values[name] == nil and not object.fields[name] then own.new[#own.new + 1] = name end
		own.gone[name], own.values[name] = nil, value
	end, add = function(list, value)
		local own = of(list)
		own.added[#own.added + 1] = value
	end, remove = function(list, number) of(list).removed[number] = true end, text = function()
		local splices = {}
		--: is(splices, List(Splice))
		local function put(from_byte, to_byte, new) splices[#splices + 1] = { from_byte = from_byte, to_byte = to_byte, text = new, order = #splices } end
		--: is_function(put, { Number, Number, String }, {})
		-- starts, ends: of each part of a list or an object. Each that goes takes the comma before it, or the one after it if nothing before it stays.
		local function write(place, starts, ends, is_gone, new)
			--: is(place, Place); is(starts, List(Number)); is(ends, List(Number)); is(is_gone, Function({ Number }, { Boolean })); is(new, List(String))
			local has_before = false
			for i, from_byte in ipairs(starts) do
				local to_byte, before, after = ends[i] or 0, ends[i - 1], starts[i + 1]
				if not is_gone(i) then has_before = true
				elseif has_before and before then put(before + 1, to_byte, "")
				else put(from_byte, after and after - 1 or to_byte, "") end
			end
			local count = #starts
			local first, last = starts[1], ends[count]
			local gap, second, one = "", starts[2], ends[1]
			if first and last then gap = second and one and between(one + 1, second - 1) or between(place.from_byte + 1, first - 1) end
			for i, value in ipairs(new) do put((last or place.from_byte) + 1, last or place.from_byte, ((has_before or i > 1) and "," .. gap or "") .. value) end
		end
		--: is_function(write, { Place, List(Number), List(Number), Function({ Number }, { Boolean }), List(String) }, {})
		for _, own in ipairs(all) do
			local place, starts, ends, new = own.place, {}, {}, {}
			--: is(starts, List(Number)); is(ends, List(Number)); is(new, List(String))
			if #place.items > 0 or #own.added > 0 then
				for i, one in ipairs(place.items) do starts[i], ends[i] = one.from_byte, one.to_byte end
				for i, one in ipairs(own.added) do new[i] = json.write(one) end
				write(place, starts, ends, function(number) return own.removed[number] or false end, new)
			else
				for i, name in ipairs(place.names) do
					local name_place, there, value = place.name_places[i], place.fields[name], own.values[name]
					if name_place and there then starts[i], ends[i] = name_place.from_byte, there.to_byte end
					if there and value ~= nil then put(there.from_byte, there.to_byte, json.write(value)) end
				end
				local colon = place.name_places[1] and place.fields[place.names[1] or ""]
				local after_name = place.name_places[1]
				local space = colon and after_name and between(after_name.to_byte + 1, colon.from_byte - 1) or ""
				for _, name in ipairs(own.new) do
					local value = own.values[name]
					if value ~= nil then new[#new + 1] = json.write(name) .. ":" .. space .. json.write(value) end
				end
				write(place, starts, ends, function(number) return own.gone[place.names[number] or ""] or false end, new)
			end
		end
		table.sort(splices, function(a, b) if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end return a.order < b.order end)
		local out, at = {}, 1
		--: is(out, List(String))
		for _, one in ipairs(splices) do
			out[#out + 1] = text:sub(at, one.from_byte - 1) .. one.text
			at = math.max(at, one.to_byte + 1)
		end
		return table.concat(out) .. text:sub(at)
	end }
end
--: is_function(M.changes, { String }, { Changes })

return M
