-- The picture of a plane in tiles (picture.stepped): <img> elements in its <picture>, each of the tiles at its place, the coarser ones below. The browser decodes them, and forgets that again when it needs the room.
--
--   tiles.new(browser, large, share) -> a Shown. share: as picture.stepped has it
--     shown.of: that Large. shown.draw(node): shows in the figure what is seen of it. shown.stop()
local browsers = require("web.browser")
local changes = require("things.changes")
local steps = require("picture.steps")
local stepped = require("picture.stepped")

local M = {}

--: local Element = browsers.Element
--: local Tile = steps.Tile
--: Part = { x = Number, y = Number, width = Number, height = Number }
-- Exactly one of the two: tiles: it comes in these. address: the browser has it as one file. part: what is seen of the original; nil: all. changes: "" is written there for anything new to draw.
--: Large = { width = Number, height = Number, part = Optional(Part), changes = changes.Changes, tiles = Optional(stepped.Stepped(String)), address = Optional(String) }
--: Shown = { of = Large, draw = Function({ Element }, {}), stop = Function({}, {}) }
--: One = { img = Element, tile = Tile, is_decoded = Boolean }

-- For so long nobody has zoomed when it's fetched what is needed then (ms). What is in between would be paid for, too.
local RESTS_MS = 100
-- More pixels for one of a page aren't worth what they cost over a line.
local DENSEST = 2

local floor, max, min = math.floor, math.max, math.min

local function inside_of(node)
	--: is(node, Element)
	local on = node.firstElementChild
	local inside = on and on.firstElementChild
	return inside and inside.localName == "picture" and inside or nil
end
--: is_function(inside_of, { Element }, { Optional(Element) })

local function placed(x, y, w, h) return "margin-left: " .. x .. "px; margin-top: " .. y .. "px; width: " .. w .. "px; height: " .. h .. "px" end
--: is_function(placed, { Number, Number, Number, Number }, { String })

local function image(browser, address)
	--: is(browser, browsers.Window); is(address, String)
	local img = browser.document.createElement("img")
	img.setAttribute("alt", "")
	img.setAttribute("src", address)
	return img
end
--: is_function(image, { browsers.Window, String }, { Element })

local function of_file(browser, of, part, address)
	--: is(browser, browsers.Window); is(of, Large); is(part, Part); is(address, String)
	local img = image(browser, address)
	return { of = of, draw = function(node)
		local inside = inside_of(node)
		if not inside then return end
		if img.parentElement ~= inside then inside.append(img) end
		local by = inside.getBoundingClientRect().width / part.width
		inside.style.overflow = "clip"
		img.style.cssText = placed(-part.x * by, -part.y * by, of.width * by, of.height * by)
	end, stop = function() img.remove() end }
end
--: is_function(of_file, { browsers.Window, Large, Part, String }, { Shown })

local function in_tiles(browser, of, part, source, share)
	--: is(browser, browsers.Window); is(of, Large); is(part, Part); is(source, stepped.Stepped(String)); is(share, Function({}, { Number }))
	local viewer = stepped.viewer({ of = source, share = share, is_far = true }) --: is(viewer, stepped.Viewer(String))
	local all, scale, rests = {}, 0, nil --: is(all, Map(String, One)); is(rests, Optional(browsers.Timer))
	local draw = function(_) end --: is(draw, Function({ Element }, {}))

	-- Once all of these can be seen, the others go.
	local function clear(names)
		--: is(names, Set(String))
		for name in pairs(names) do
			local one = all[name]
			if not one or not one.is_decoded then return end
		end
		local gone = {} --: is(gone, List(String))
		for name in pairs(all) do if not names[name] then gone[#gone + 1] = name end end
		for _, name in ipairs(gone) do
			local one = all[name]
			if one then one.img.remove() end
			all[name] = nil
		end
	end
	--: is_function(clear, { Set(String) }, {})
	local function add(inside, tile, address, decoded)
		--: is(inside, Element); is(tile, Tile); is(address, String); is(decoded, Function({}, {}))
		local name = steps.name(tile)
		if all[name] then return end
		local img = image(browser, address)
		-- The first of those that are finer lies above it.
		local above = inside.firstElementChild
		while above do
			local is_finer = false
			for _, other in pairs(all) do is_finer = is_finer or other.img == above and other.tile.step < tile.step end
			if is_finer then break end
			above = above.nextElementSibling
		end
		local one = { img = img, tile = tile, is_decoded = false } --: is(one, One)
		all[name] = one
		inside.insertBefore(img, above)
		local function done()
			one.is_decoded = true
			decoded()
		end
		local decoding = browser.HTMLImageElement.of(img)
		if decoding then decoding.decode()["then"](done, done) end
	end

	draw = function(node)
		local inside = inside_of(node)
		if not inside then return end
		local box, around = inside.getBoundingClientRect(), node.getBoundingClientRect()
		if box.width == 0 or node.clientWidth == 0 then return end
		local by, left, top = box.width / part.width, around.left + node.clientLeft - box.left, around.top + node.clientTop - box.top
		local x, y = max(0, left), max(0, top)
		local seen = { x = part.x + x / by, y = part.y + y / by, w = (min(box.width, left + node.clientWidth) - x) / by, h = (min(box.height, top + node.clientHeight) - y) / by } --: is(seen, steps.Box)
		if seen.w <= 0 or seen.h <= 0 then return end
		local density = browser.devicePixelRatio
		local now = by * min(DENSEST, density)
		if scale ~= 0 and math.abs(now / scale - 1) > 0.001 then
			browser.clearTimeout(rests)
			rests = browser.setTimeout(function()
				rests = nil
				if node.isConnected then draw(node) end
			end, RESTS_MS)
		end
		scale = now
		local pieces, is_all = viewer.look(seen, now, 0, rests ~= nil)
		-- Two that can be seen through can't lie on each other, so all of them come together.
		local waits, names, has_names = source.has_alpha and not is_all, {}, false --: is(names, Set(String))
		if not waits or next(all) == nil then
			for _, piece in ipairs(pieces) do
				if not waits or piece.tile.step == source.last then names[steps.name(piece.tile)], has_names = true, true end
			end
			for _, piece in ipairs(pieces) do if names[steps.name(piece.tile)] then add(inside, piece.tile, piece.image, function() clear(names) end) end end
		end
		-- At whole pixels of the screen, so that two beside each other leave no line between them.
		local function edge(from, v)
			--: is(from, Number); is(v, Number)
			return floor((from + v * by) * density + 0.5) / density - from
		end
		--: is_function(edge, { Number, Number }, { Number })
		for _, one in pairs(all) do
			local at = steps.place(of.width, of.height, one.tile)
			local x0, y0 = edge(box.left, at.x - part.x), edge(box.top, at.y - part.y)
			one.img.style.cssText = placed(x0, y0, edge(box.left, at.x - part.x + at.w) - x0, edge(box.top, at.y - part.y + at.h) - y0)
		end
		if has_names then clear(names) end
		inside.style.overflow = (part.width < of.width or part.height < of.height) and "clip" or ""
	end
	return { of = of, draw = draw, stop = function()
		browser.clearTimeout(rests)
		viewer.stop()
		for _, one in pairs(all) do one.img.remove() end
		all = {}
	end }
end
--: is_function(in_tiles, { browsers.Window, Large, Part, stepped.Stepped(String), Function({}, { Number }) }, { Shown })

function M.new(browser, of, share)
	--: is(browser, browsers.Window); is(of, Large); is(share, Function({}, { Number }))
	local part, source = of.part or { x = 0, y = 0, width = of.width, height = of.height }, of.tiles --: is(part, Part)
	if source then return in_tiles(browser, of, part, source, share) end
	return of_file(browser, of, part, of.address or "")
end
--: is_function(M.new, { browsers.Window, Large, Function({}, { Number }) }, { Shown })

return M
