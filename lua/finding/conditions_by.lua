-- Which sets of conditions fit a thing, without looking at the others: how something is shown, what makes a sound, what is told to the person. docs/finding.md, "Which conditions fit".
--
--   conditions_by.new() -> { add, of }
--     add(conditions, what) -> a function that takes them out again
--     of(properties, unread) -> all `what` whose conditions hold for this thing, in no order. unread: its UnreadTexts, or nil. Nothing is read, so what depends on one of them doesn't fit, whichever way
--
-- Each set is in one place: under one of its conditions, or under each part of an "any of". Those that nothing could lead to are looked at for each thing: only "not", an empty set, or a text that is empty.
-- A text that has to be contained is under a piece of it: that one that the fewest are under. So nothing has to be made anew when one is added.
local property = require("finding.property")
local ranges = require("finding.ranges")

local M = {}

-- places: what it's filed under. options: how many conditions it could be under
--: function Set_(T) return { conditions = List(property.Condition), what = T, places = List(Place(T)), options = Number } end
--: function Place(T) return { sets = Map(Set_(T), Boolean), count = Number, next_look = Number, remove = Function({}, {}) } end
--: function Fitting(T) return { add = Function({ List(property.Condition), T }, { Function({}, {}) }), of = Function({ List(property.Property), Optional(List(property.UnreadText)) }, { List(T) }) } end
-- A place that may not be there yet: how many are in it, and a cost for those kinds of places to which many things lead
--: function Option(T) return { cost = Number, get = Function({}, { List(Place(T)) }) } end

-- A piece of a text has the first of these lengths (bytes) that it isn't too short for.
local LENGTHS = { 8, 4, 3, 2, 1 }
-- So much of a text is compared before the whole set is.
local VALUE = 60
-- Many things have a property, or are or aren't something: as if so many were there already.
local COMMON = 16
-- When so many are in a place, and at twice as many each time, those that can go elsewhere do.
local CROWDED = 32

function M.new()
	local by_value, by_piece, by_has, by_yes, by_range, always, lengths = {}, {}, {}, {}, {}, nil, {}
	--: is(by_value, Map(String, Place(T))); is(by_piece, Map(String, Place(T))); is(by_has, Map(String, Place(T))); is(by_yes, Map(String, Place(T)))
	--: is(by_range, Map(String, ranges.Ranges(Place(T)))); is(always, Optional(Place(T))); is(lengths, Map(Number, Number))

	local function empty(remove)
		--: is(remove, Function({}, {}))
		return { sets = {}, count = 0, next_look = CROWDED, remove = remove }
	end
	--: is_function(empty, { Function({}, {}) }, { Place(T) })
	local function option(map, key, extra)
		--: is(map, Map(String, Place(T))); is(key, String); is(extra, Number)
		local known = map[key]
		return { cost = (known and known.count or 0) + extra, get = function()
			local own = map[key]
			if own then return { own } end
			local new = empty(function() map[key] = nil end)
			map[key] = new
			return { new }
		end }
	end
	--: is_function(option, { Map(String, Place(T)), String, Number }, { Option(T) })
	local function range(name, from, to)
		--: is(name, String); is(from, Number); is(to, Number)
		local count, known = 0, by_range[name]
		-- Where one of its ends is, as in the middle nobody may be.
		if known then known.around(from > -math.huge and from or to, function(place) count = count + place.count end) end
		return { cost = count + 1, get = function()
			local own = by_range[name]
			if not own then
				local new = ranges.new(function() return empty(function() end) end) --: is(new, ranges.Ranges(Place(T)))
				own = new
				by_range[name] = new
			end
			local place, there = own.get(from, to), own
			place.remove = function() there.remove(from, to) end
			return { place }
		end }
	end
	--: is_function(range, { String, Number, Number }, { Option(T) })

	local best
	-- Where a condition could be, or nil. Names begin with "=", so that none is as if there were no name.
	local function option_of(one)
		--: is(one, property.Condition)
		if one.is == "not" then return nil end
		if one.is == "any of" then
			local parts, cost = {}, 0
			--: is(parts, List(Option(T)))
			for i, inner in ipairs(one.conditions) do
				local own = best({ inner })
				if not own then return nil end
				parts[i], cost = own, cost + own.cost
			end
			return { cost = cost, get = function()
				local all = {}
				--: is(all, List(Place(T)))
				for _, part in ipairs(parts) do for _, place in ipairs(part.get()) do all[#all + 1] = place end end
				return all
			end }
		end
		local name = one.name and "=" .. one.name or ""
		if one.is == "has" then return option(by_has, name, COMMON) end
		if one.is == "is so" then return option(by_yes, name .. (one.is_so and "\0yes" or "\0no"), COMMON) end
		if one.is == "number from to" then return range("number " .. name, one.from or -math.huge, one.to or math.huge) end
		if one.is == "time from before" then return range("time " .. name, one.from_unix_seconds or -math.huge, one.before_unix_seconds or math.huge) end
		if one.is == "text is" then return option(by_value, name .. "\0" .. one.text:sub(1, VALUE), 0) end
		if one.is ~= "text has" then return nil end
		local text, length = one.text, 0
		for _, own in ipairs(LENGTHS) do if #text >= own then length = own break end end
		if length == 0 then return nil end
		local least = nil
		--: is(least, Optional(Option(T)))
		for at = 1, #text - length + 1 do
			local own = option(by_piece, text:sub(at, at + length - 1), 1)
			if not least or own.cost < least.cost then least = own end
		end
		local found = least
		if not found then return nil end
		return { cost = found.cost + (length < 3 and COMMON or 0), get = function()
			local place = found.get()
			local first = place[1]
			if first and first.count == 0 then
				local remove = first.remove
				lengths[length] = (lengths[length] or 0) + 1
				first.remove = function()
					lengths[length] = (lengths[length] or 0) - 1
					if lengths[length] == 0 then lengths[length] = nil end
					remove()
				end
			end
			return place
		end }
	end
	--: is_function(option_of, { property.Condition }, { Optional(Option(T)) })
	best = function(conditions)
		--: is(conditions, List(property.Condition))
		local least, count = nil, 0
		--: is(least, Optional(Option(T)))
		for _, one in ipairs(conditions) do
			local own = option_of(one)
			if own then
				count = count + 1
				if not least or own.cost < least.cost then least = own end
			end
		end
		return least, count
	end
	--: is_function(best, { List(property.Condition) }, { Optional(Option(T)), Number })

	local function take_out(set)
		--: is(set, Set_(T))
		for _, place in ipairs(set.places) do
			if place.sets[set] then
				place.sets[set], place.count = nil, place.count - 1
				if place.count == 0 then place.remove() end
			end
		end
		set.places = {}
	end
	--: is_function(take_out, { Set_(T) }, {})
	local function put_in(set, own)
		--: is(set, Set_(T)); is(own, Option(T))
		set.places = own.get()
		for _, place in ipairs(set.places) do
			if not place.sets[set] then place.sets[set], place.count = true, place.count + 1 end
		end
	end
	--: is_function(put_in, { Set_(T), Option(T) }, {})

	local function spread(place)
		--: is(place, Place(T))
		if place.count < place.next_look then return end
		place.next_look = place.count * 2
		local others = {}
		--: is(others, List(Set_(T)))
		for set in pairs(place.sets) do if set.options > 1 then others[#others + 1] = set end end
		for _, set in ipairs(others) do
			local own = best(set.conditions)
			-- Only where it's worth it, so that none goes back and forth.
			if own and own.cost * 2 < place.count then
				take_out(set)
				put_in(set, own)
			end
		end
	end
	--: is_function(spread, { Place(T) }, {})

	return { add = function(conditions, what)
		--: is(conditions, List(property.Condition))
		local folded = property.folded_conditions(conditions)
		local own, count = best(folded)
		local set = { conditions = folded, what = what, places = {}, options = count } --: is(set, Set_(T))
		if own then put_in(set, own)
		else
			local place = always or empty(function() always = nil end)
			always = place
			put_in(set, { cost = 0, get = function() return { place } end })
		end
		for _, place in ipairs(set.places) do spread(place) end
		return function() take_out(set) end
	end, of = function(properties, unread)
		--: is(properties, List(property.Property)); is(unread, Optional(List(property.UnreadText)))
		local known, found, seen, looked = property.folded(properties), {}, {}, {}
		--: is(found, List(T)); is(seen, Map(Set_(T), Boolean)); is(looked, Map(Place(T), Boolean))
		local function look(place)
			--: is(place, Optional(Place(T)))
			if not place or looked[place] then return end
			looked[place] = true
			for set in pairs(place.sets) do
				if not seen[set] then
					seen[set] = true
					if property.fits_folded(known, set.conditions, unread) then found[#found + 1] = set.what end
				end
			end
		end
		--: is_function(look, { Optional(Place(T)) }, {})
		local function look_around(kind, name, number)
			--: is(kind, String); is(name, String); is(number, Number)
			for _, own_name in ipairs({ kind .. "=" .. name, kind }) do
				local own = by_range[own_name]
				if own then own.around(number, look) end
			end
		end
		look(always)
		for _, one in ipairs(known) do
			local name = "=" .. one.name
			look(by_has[name])
			if one.is == "text" then
				local text = one.text
				local value = "\0" .. text:sub(1, VALUE)
				look(by_value[name .. value])
				look(by_value[value])
				for length in pairs(lengths) do
					for at = 1, #text - length + 1 do
						local place = by_piece[text:sub(at, at + length - 1)]
						if place then look(place) end
					end
				end
			elseif one.is == "number" then look_around("number ", one.name, one.number)
			elseif one.is == "time" then look_around("time ", one.name, one.unix_seconds)
			else
				local value = one.is_so and "\0yes" or "\0no"
				look(by_yes[name .. value])
				look(by_yes[value])
			end
		end
		return found
	end }
end
--: is_function(M.new, {}, { Fitting(T) })

return M
