-- Going from one place in a text to another, also in another file, and back: for "Go to definition" and "Find uses".
--
--   jumps.visit(field, around, spots, title): goes from this field to the only one, or lets the user choose one of several. title: of the list. around: the everything.way Around of its window
--   jumps.revisit(field, files, is_forth) -> what goes back to where one was before in the texts, or forth again; nil: there is nothing. files: around.files
--
-- Another file opens in a window of its own, or its window comes to the front. Back leads from there to where one came from, too, which opens again if it was closed. What a field remembers ends with it.
local field_help = require("ui.field_help")
local fields = require("ui.field")
local palettes = require("ui.palette")
local way = require("everything.way")

local M = {}

-- That many are remembered in each direction.
local MOST = 50

--: LeftPlace = { of_path = String, left_place = fields.Place }
--: Trail = { places_back = List(LeftPlace), places_forward = List(LeftPlace) }

local trails = weak_map() --: is(trails, Map(fields.Field, Trail))
local function trail_of(field)
	--: is(field, fields.Field)
	local known = trails[field]
	if known then return known end
	local new = { places_back = {}, places_forward = {} } --: is(new, Trail)
	trails[field] = new
	return new
end
--: is_function(trail_of, { fields.Field }, { Trail })
local function add(list, left)
	--: is(list, List(LeftPlace)); is(left, LeftPlace)
	list[#list + 1] = left
	if #list > MOST then table.remove(list, 1) end
end
--: is_function(add, { List(LeftPlace), LeftPlace }, {})

-- The word at the caret, by which the place is found again after the text has changed.
local function here(field, files)
	--: is(field, fields.Field); is(files, Optional(way.Files))
	local on, help = field.on, field.help
	local from, to = on.caret, on.caret
	if help then from, to = help:word_at(on.caret) end
	return { of_path = files and files.path or "", left_place = { from_byte = from, to_byte = to, text = on:between(from, to) } }
end
--: is_function(here, { fields.Field, Optional(way.Files) }, { LeftPlace })

local function go(field, files, spot)
	--: is(field, fields.Field); is(files, Optional(way.Files)); is(spot, field_help.TextSpot)
	local path, place, left = spot.spot_path, spot.spot_place, here(field, files)
	local function arrived(there)
		--: is(there, fields.Field)
		local own = trail_of(there)
		add(own.places_back, left)
		own.places_forward = {}
	end
	if not path then
		arrived(field)
		field:show_place({ from_byte = place.from_byte, to_byte = place.to_byte, text = field.on:between(place.from_byte, place.to_byte) })
	elseif files then
		local seen = place.seen_place
		local text = seen and seen.name_text or ""
		files.open(path, { from_byte = place.from_byte, to_byte = place.from_byte + #text, text = text }, arrived)
	end
end
--: is_function(go, { fields.Field, Optional(way.Files), field_help.TextSpot }, {})

function M.visit(field, around, spots, title)
	--: is(field, fields.Field); is(around, way.Around); is(spots, List(field_help.TextSpot)); is(title, String)
	local first, choose, files = spots[1], around.choose_among, around.files
	if not first then return end
	if #spots == 1 or not choose then return go(field, files, first) end
	local items = {} --: is(items, List(palettes.Item))
	for i, one in ipairs(spots) do
		local path, seen = one.spot_path or files and files.path or around.thing.name, one.spot_place.seen_place
		local name = path:match("[^/]*$") or path
		items[i] = { key = "place " .. i, label = seen and seen.line_text:match("^%s*(.-)%s*$") or name, note = seen and ("%s · Line %d"):format(name, seen.line_number) or nil, words = path, run = function() go(field, files, one) end }
	end
	choose(title, items)
end
--: is_function(M.visit, { fields.Field, way.Around, List(field_help.TextSpot), String }, {})

function M.revisit(field, files, is_forth)
	--: is(field, fields.Field); is(files, Optional(way.Files)); is(is_forth, Boolean)
	local own = trail_of(field)
	local list = is_forth and own.places_forward or own.places_back
	local to = list[#list]
	if not to then return nil end
	return function()
		if list[#list] ~= to then return end
		table.remove(list)
		local left = here(field, files)
		local function arrived(there)
			--: is(there, fields.Field)
			local trail = trail_of(there)
			add(is_forth and trail.places_back or trail.places_forward, left)
		end
		if not files or to.of_path == files.path then
			arrived(field)
			field:show_place(to.left_place)
		else files.open(to.of_path, to.left_place, arrived) end
	end
end
--: is_function(M.revisit, { fields.Field, Optional(way.Files), Boolean }, { Optional(Function({}, {})) })

return M
