-- A piece of OpenStreetMap as a file, for places and ways without anybody else (https://wiki.openstreetmap.org/wiki/OSM_XML). For a town, not for a country: all of it is in
-- memory.
--
--   map.read(text) -> a Map, or nil and why not
--   map.places({ tools, map }) -> Places. map.ways({ tools, map, by }) -> Ways
-- Which way goes where, it takes from "highway", "oneway", "maxspeed", "access", "foot", "bicycle" and "junction". What signs at a crossing forbid, it doesn't know.
-- Whoever shows any of it has to say that it's from "OpenStreetMap contributors" (ODbL).
local folding = require("unicode.folding")
local by_pieces = require("finding.by_pieces")
local nearest_of = require("places.nearest")
local places = require("places.place")
local results = require("results")
local xml = require("net.xml")

local M = {}

--: local Position = places.Position
--: Road = { nodes = List(String), tags = Map(String, String) }
--: Map_ = { nodes = Map(String, Position), roads = List(Road), named = List(places.Place) }
--: Edge = { to = String, meters = Number, seconds = Number, road = String }
--: Reached = { seconds = Number, from = Optional(String), edge = Optional(Edge), is_done = Boolean }

-- Kilometers an hour. For cars https://wiki.openstreetmap.org/wiki/OSM_tags_for_routing/Maxspeed, as what is usual, and less in towns.
local SPEEDS = { motorway = 110, trunk = 90, primary = 65, secondary = 55, tertiary = 45, unclassified = 40, residential = 30, living_street = 10, service = 15, motorway_link = 60, trunk_link = 50, primary_link = 45, secondary_link = 40, tertiary_link = 35 }
--: is(SPEEDS, Map(String, Number))
local FOR_WALKING = { footway = true, path = true, pedestrian = true, steps = true, track = true, cycleway = true, corridor = true }
--: is(FOR_WALKING, Set(String))
local FOR_CYCLING = { cycleway = true, path = true, track = true }
--: is(FOR_CYCLING, Set(String))
local FAST = { motorway = true, motorway_link = true, trunk = true, trunk_link = true }
--: is(FAST, Set(String))
local FORBIDDEN = { no = true, private = true }
--: is(FORBIDDEN, Set(String))
-- What of its tags says what a place is.
local KINDS = { "amenity", "shop", "tourism", "leisure", "historic", "place", "railway", "building", "highway" }

function M.read(text)
	--: is(text, String)
	local root, why = xml.read(text)
	if not root then return nil, why end
	if root.name ~= "osm" then return nil, "it isn't a map of OpenStreetMap" end
	local own = { nodes = {}, roads = {}, named = {} } --: is(own, Map_)
	local function add_place(element, tags, position)
		--: is(element, xml.Element)
		--: is(tags, Map(String, String))
		--: is(position, Position)
		local street, number, town = tags["addr:street"], tags["addr:housenumber"], tags["addr:city"]
		if not tags.name and not number then return end
		local kinds, lines = {}, {}
		--: is(kinds, List(String)); is(lines, List(String))
		for _, key in ipairs(KINDS) do if tags[key] and tags[key] ~= "yes" then kinds[#kinds + 1] = tags[key] end end
		if street then lines[1] = street .. (number and " " .. number or "") end
		if town then lines[#lines + 1] = (tags["addr:postcode"] and tags["addr:postcode"] .. " " or "") .. town end
		own.named[#own.named + 1] = { name = tags.name or "", address = table.concat(lines, ", "), position = position, tags = kinds }
	end
	--: is_function(add_place, { xml.Element, Map(String, String), Position }, {})
	for _, one in ipairs(xml.children(root, nil, nil)) do
		local tags, id = {}, one.attributes.id or ""
		--: is(tags, Map(String, String))
		for _, tag in ipairs(xml.children(one, "tag", nil)) do tags[tag.attributes.k or ""] = tag.attributes.v end
		if one.name == "node" then
			local position = { latitude = tonumber(one.attributes.lat or "") or 0, longitude = tonumber(one.attributes.lon or "") or 0 } --: is(position, Position)
			own.nodes[id] = position
			add_place(one, tags, position)
		elseif one.name == "way" then
			local nodes, north, east, count = {}, 0, 0, 0
			--: is(nodes, List(String))
			for _, reference in ipairs(xml.children(one, "nd", nil)) do
				local position = own.nodes[reference.attributes.ref or ""]
				if position then
					nodes[#nodes + 1], count = reference.attributes.ref or "", count + 1
					north, east = north + position.latitude, east + position.longitude
				end
			end
			if tags.highway and count > 1 then own.roads[#own.roads + 1] = { nodes = nodes, tags = tags } end
			if count > 0 then add_place(one, tags, { latitude = north / count, longitude = east / count }) end
		end
	end
	return own, nil
end
--: is_function(M.read, { String }, { Optional(Map_), Optional(String) })

--: PlacesOptions = { tools = results.Tools, map = Map_ }
function M.places(options)
	--: is(options, PlacesOptions)
	local tools, map, positions = options.tools, options.map, {}
	--: is(positions, List(Position))
	local pieces = by_pieces.new() --: is(pieces, by_pieces.Pieces(Number))
	for i, one in ipairs(map.named) do
		local texts = { one.name, one.address } --: is(texts, List(String))
		for _, tag in ipairs(one.tags) do texts[#texts + 1] = tag end
		pieces.add(i, texts)
		positions[i] = one.position
	end
	local nearest = nearest_of(positions)
	return { find = function(search, told)
		local text, near = search.words, search.near
		local all, order = {}, {}
		--: is(all, List(places.Place)); is(order, Map(places.Place, Number))
		local whole, wanted = folding(text), {}
		--: is(wanted, List(String))
		for word in text:gmatch("%S+") do wanted[#wanted + 1] = word end
		for _, i in ipairs(#wanted > 0 and pieces.find(wanted) or {}) do
			local one = map.named[i]
			if one then
				all[#all + 1] = one
				-- The name itself first, then by the way there.
				order[one] = (folding(one.name) == whole and 0 or 1e9) + (near and places.meters(near, one.position) or i)
			end
		end
		table.sort(all, function(a, b) return (order[a] or 0) < (order[b] or 0) end)
		return results.later(tools, told, results.part(all, nil))
	end, find_at = function(position, told)
		local best = map.named[nearest(position) or 0]
		-- What is further away isn't there.
		if not best or places.meters(position, best.position) > 100 then return results.later(tools, told, results.failed("nothing is known there")) end
		return results.later(tools, told, results.done(best))
	end }
end
--: is_function(M.places, { PlacesOptions }, { places.Places })

--: WaysOptions = { tools = results.Tools, map = Map_, by = OneOf("foot", "bicycle", "car") }
local function speed_of(tags, by)
	--: is(tags, Map(String, String))
	--: is(by, OneOf("foot", "bicycle", "car"))
	local kind = tags.highway or ""
	local access = tags[by == "car" and "motor_vehicle" or by] or tags.access or ""
	if FORBIDDEN[access] then return nil end
	local usual = SPEEDS[kind]
	if by == "car" then
		if not usual then return nil end
		local limit = tags.maxspeed or ""
		local most = tonumber(limit:match("^(%d+)$") or "") or (tonumber(limit:match("^(%d+) mph$") or "") or 0) * 1.609344
		return most > 0 and math.min(most, 130) or usual
	end
	local is_open = access == "yes" or access == "designated" or usual ~= nil and not FAST[kind]
	if by == "foot" then return (is_open or FOR_WALKING[kind]) and (kind == "steps" and 2 or 5) or nil end
	return (is_open or FOR_CYCLING[kind]) and 15 or nil
end
--: is_function(speed_of, { Map(String, String), OneOf("foot", "bicycle", "car") }, { Optional(Number) })

function M.ways(options)
	--: is(options, WaysOptions)
	local map, by, edges = options.map, options.by, {}
	--: is(edges, Map(String, List(Edge)))
	for _, road in ipairs(map.roads) do
		local speed, tags = speed_of(road.tags, by), road.tags
		if not speed then continue end
		local one_way = tags.oneway or (tags.junction == "roundabout" or tags.highway == "motorway") and "yes" or "no"
		if by == "foot" or by == "bicycle" and tags["oneway:bicycle"] == "no" then one_way = "no" end
		for i = 1, #road.nodes - 1 do
			local a, b = road.nodes[i] or "", road.nodes[i + 1] or ""
			local from, to = map.nodes[a], map.nodes[b]
			if not from or not to then continue end
			local meters = places.meters(from, to)
			local seconds = meters / (speed / 3.6)
			edges[a], edges[b] = edges[a] or {}, edges[b] or {}
			local at_a, at_b = edges[a] or {}, edges[b] or {}
			if one_way ~= "-1" then at_a[#at_a + 1] = { to = b, meters = meters, seconds = seconds, road = tags.name or tags.ref or "" } end
			if one_way == "no" or one_way == "-1" then at_b[#at_b + 1] = { to = a, meters = meters, seconds = seconds, road = tags.name or tags.ref or "" } end
		end
	end
	local ids, positions = {}, {}
	--: is(ids, List(String)); is(positions, List(Position))
	for id in pairs(edges) do ids[#ids + 1] = id end
	table.sort(ids)
	for i, id in ipairs(ids) do positions[i] = map.nodes[id] end
	local number_nearest = nearest_of(positions)
	local function nearest(position) return ids[number_nearest(position) or 0] end
	--: is_function(nearest, { Position }, { Optional(String) })
	-- Dijkstra, with a heap of { seconds, id }.
	local function find(from, to)
		--: is(from, String)
		--: is(to, String)
		local reached, heap = { [from] = { seconds = 0, from = nil, edge = nil, is_done = false } }, { { seconds = 0, id = from } }
		--: is(reached, Map(String, Reached)); is(heap, List({ seconds = Number, id = String }))
		local function less(i, k)
			--: is(i, Number)
			--: is(k, Number)
			local a, b = heap[i], heap[k]
			return a ~= nil and b ~= nil and a.seconds < b.seconds
		end
		--: is_function(less, { Number, Number }, { Boolean })
		local function push(seconds, id)
			--: is(seconds, Number)
			--: is(id, String)
			heap[#heap + 1] = { seconds = seconds, id = id }
			local i = #heap
			while i > 1 and less(i, math.floor(i / 2)) do
				local up = math.floor(i / 2)
				heap[i], heap[up], i = heap[up], heap[i], up
			end
		end
		--: is_function(push, { Number, String }, {})
		while #heap > 0 do
			local first = heap[1]
			local last = table.remove(heap)
			if #heap > 0 and last then
				heap[1] = last
				local i = 1
				while true do
					local least = i
					if less(2 * i, least) then least = 2 * i end
					if less(2 * i + 1, least) then least = 2 * i + 1 end
					if least == i then break end
					heap[i], heap[least], i = heap[least], heap[i], least
				end
			end
			local own = first and reached[first.id]
			if not first or not own or own.is_done then continue end
			own.is_done = true
			if first.id == to then return reached end
			for _, edge in ipairs(edges[first.id] or {}) do
				local seconds, known = own.seconds + edge.seconds, reached[edge.to]
				if not known or seconds < known.seconds then
					reached[edge.to] = { seconds = seconds, from = first.id, edge = edge, is_done = false }
					push(seconds, edge.to)
				end
			end
		end
		return nil
	end
	--: is_function(find, { String, String }, { Optional(Map(String, Reached)) })
	return { by = by, find_ways = function(trip, told)
		local from, to = nearest(trip.from), nearest(trip.to)
		local reached = from and to and find(from, to)
		if not from or not to or not reached then return results.later(options.tools, told, results.failed("no way leads there")) end
		local path, at = {}, to
		--: is(path, List({ edge = Edge, from = String }))
		while at ~= from do
			local own = reached[at]
			local edge, before = own and own.edge, own and own.from
			if not edge or not before then break end
			table.insert(path, 1, { edge = edge, from = before })
			at = before
		end
		local start = map.nodes[from]
		local way = { meters = 0, seconds = 0, line = { start }, steps = {} } --: is(way, places.Way)
		for _, one in ipairs(path) do
			local edge, last, begins = one.edge, way.steps[#way.steps], map.nodes[one.from]
			way.meters, way.seconds, way.line[#way.line + 1] = way.meters + edge.meters, way.seconds + edge.seconds, map.nodes[edge.to]
			if last and last.road == edge.road then last.meters, last.seconds = last.meters + edge.meters, last.seconds + edge.seconds
			elseif begins then way.steps[#way.steps + 1] = { road = edge.road, meters = edge.meters, seconds = edge.seconds, from = begins } end
		end
		return results.later(options.tools, told, results.done({ way }))
	end }
end
--: is_function(M.ways, { WaysOptions }, { places.Ways })

return M
