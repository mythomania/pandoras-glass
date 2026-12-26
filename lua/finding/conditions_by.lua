-- Finds which of many sets of conditions match a thing, without checking all of them: for rules about appearance, sounds and notifications. See docs/finding.md, "Which conditions fit".
--
--   conditions_by.new() -> { add, of }
--     add(conditions, what) -> a function that removes them
--     of(properties, unread) -> all `what` whose conditions match this thing, in no order. unread: its UnreadTexts, or nil. They aren't read, so conditions that depend on them don't match, not even negated ones
--
-- Each set is indexed under one of its conditions, or under each part of an "any of". Sets that can't be indexed are checked for every thing: those with only "not" conditions or empty texts, and empty sets.
-- "text has" conditions are indexed under the substring that has the fewest sets so far, so adding a set never requires rebuilding the index.
local property = require("finding.property")
local ranges = require("finding.ranges")

local M = {}

-- places: where it's indexed. options: under how many of its conditions it could be indexed
--: function Set_(T) return { conditions = List(property.Condition), what = T, places = List(Place(T)), options = Number } end
--: function Place(T) return { sets = Map(Set_(T), Boolean), count = Number, next_look = Number, remove = Function({}, {}) } end
--: function Fitting(T) return { add = Function({ List(property.Condition), T }, { Function({}, {}) }), of = Function({ List(property.Property), Optional(List(property.UnreadText)) }, { List(T) }) } end
-- A place that may not exist yet. cost: how many sets are in it, plus a penalty for kinds of places that match many things
--: function Option(T) return { cost = Number, get = Function({}, { List(Place(T)) }) } end

-- The possible lengths of indexed substrings (bytes). The first one that the text is long enough for is used.
local LENGTHS = { 8, 4, 3, 2, 1 }
-- The length of the prefix that is indexed for "text is" (bytes).
local VALUE = 60
-- The penalty for "has" and "is so" conditions, which match many things.
local COMMON = 16
-- When a place has this many sets, and each time that number doubles, sets that can be indexed elsewhere are moved.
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
		-- Counts the sets at one end of the range, because there may be none in the middle.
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
	-- Where a condition can be indexed, or nil. Names get the prefix "=", to distinguish an empty name from none.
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
			-- Only if the other place is less than half as full, so that sets don't move back and forth.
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
