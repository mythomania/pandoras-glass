-- What a program reads on a picture, again and again, as parts of the thing that has the picture: lines of dialogue, faces, panels. It finds
-- its own parts again by where they are, so what a person said about one stays with it. docs/store.md, "Parts and large contents", has the rules.
--
--   reading.put(store, whole, field, kind, areas, say): only inside of a change
--     store: as the program was handed it, and whole: a thing of it. field: the one with the picture; kind: of the parts
--     areas: all that it sees there now (things.places); say(part, i): writes what it says about the i-th, all of it
local places = require("things.places")
local stores = require("things.store")

local M = {}

-- From so much on, two areas are taken to be the same.
local ENOUGH = 0.5
-- So many changes of a part are looked at for one by a person.
local MOST = 1000

--: Part = { thing = stores.Thing, areas = List(places.Area), is_taken = Boolean }
--: Pair = { part = Part, i = Number, overlap = Number }

-- Whether a person ever had to do with it, made it, or changed something, though it may be taken back.
local function is_touched(thing)
	--: is(thing, stores.Thing)
	for _, entry in ipairs(thing.log(nil, MOST)) do if entry.author.program == "" then return true end end
	return false
end

local function is_deleted_by_person(thing)
	--: is(thing, stores.Thing)
	for _, said in ipairs(thing.said("gone")) do if said.author.program == "" and said.value == true then return true end end
	return false
end

function M.put(store, whole, field, kind, areas, say)
	--: is(store, stores.Store)
	--: is(whole, stores.Thing)
	--: is(field, String); is(kind, String)
	--: is(areas, List(places.Area))
	--: is(say, Function({ stores.Thing, Number }, {}))
	local parts, pairs_, taken = {}, {}, {}
	--: is(parts, List(Part))
	--: is(pairs_, List(Pair))
	--: is(taken, Map(Number, stores.Thing))
	for _, thing in ipairs(whole.parts(true)) do
		local found = {}
		--: is(found, List(places.Area))
		-- A person may have moved it since, but this sees it where it was before.
		for _, said in ipairs(thing.said("where")) do
			local place = type(said.value) == "string" and places.read(said.value)
			local area = place and place.field == field and place.area
			if area then found[#found + 1] = area end
		end
		if found[1] and thing.text("kind") == kind then parts[#parts + 1] = { thing = thing, areas = found, is_taken = false } end
	end
	for _, part in ipairs(parts) do
		for i, area in ipairs(areas) do
			local most = 0
			for _, own in ipairs(part.areas) do most = math.max(most, places.overlap(own, area)) end
			if most >= ENOUGH then pairs_[#pairs_ + 1] = { part = part, i = i, overlap = most } end
		end
	end
	-- Those that fit best first, and always in the same order.
	table.sort(pairs_, function(a, b)
		--: is(a, Pair)
		--: is(b, Pair)
		if a.overlap ~= b.overlap then return a.overlap > b.overlap end
		if a.i ~= b.i then return a.i < b.i end
		return a.part.thing.id < b.part.thing.id
	end)
	for _, pair in ipairs(pairs_) do
		if not pair.part.is_taken and not taken[pair.i] then pair.part.is_taken, taken[pair.i] = true, pair.part.thing end
	end
	for i, area in ipairs(areas) do
		local known = taken[i]
		local thing = known or store.new()
		if not known then
			thing.set("kind", kind)
			thing.set_link("of", whole)
		elseif thing.is_gone() and not is_deleted_by_person(thing) then
			-- This program hadn't seen it for a while.
			thing.restore()
		end
		thing.set("where", places.area(field, area))
		thing.set_content("on", whole.content(field))
		say(thing, i)
	end
	for _, part in ipairs(parts) do
		if not part.is_taken and not part.thing.is_gone() and not is_touched(part.thing) then part.thing.delete() end
	end
end

return M
