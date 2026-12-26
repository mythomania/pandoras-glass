-- A picture that is read as it is seen, so that also one much larger than the screen is as sharp as it can be, and takes no more room than what is seen of it: in the tiles
-- of its steps (picture.stepped). What is there already stands in its place until the rest comes. For what ui.shown calls `large`.
--
--   larges.new(picture, timers) -> large; picture: a picture.picture Picture, which its owner closes, or anything that is read like one, such as a part of one
--     (picture.cropped); timers: ui.timer's, for one that moves. All that show the same picture at a time share its tiles
--   large:draw(list, w, h, seen, scale): as ui.shown's Large, and asks for what is missing
--   large.why: what went wrong when it was read last, or nil. changes: "" when there is something else to see
--   large:stop(): nobody wants to see it any more
--   larges.say_first(picture, begin): begin(told) gets a small one of the whole, such as what is kept of it (picture.looks): told(image or nil), once. That is seen until something of the
--     picture itself is there. It's asked when somebody shows it
--   larges.say_part(source, picture, part): it's this part of that one, so it has the same tiles
local controls = require("ui.control")
local display = require("draw.list")
local pictures = require("picture.picture")
local steppeds = require("picture.stepped")
local steps = require("picture.steps")
local timers = require("ui.timer")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- For the tiles of all pictures (bytes).
local MOST = 2 ^ 28
-- The shortest time that one of several is seen (s).
local SHORTEST = 0.02

--: Source = { width = Number, height = Number, count = Number, has_alpha = Boolean, read = Method({ pictures.Wanted, pictures.Shown }, { pictures.Request }) }
--: extends(pictures.Picture, Source)
--: extends(controls.Box, steps.Box)
--: Begin = Function({ Function({ Optional(pictures.Image) }, {}) }, {})
--: Within = { of = Source, part = pictures.Part }

local room = steppeds.room(MOST)

local Large = {}
Large.__index = Large

-- shown: all that show it now. first: what is seen before anything else is there.
--: Shared = { of = steppeds.Stepped(pictures.Image), shown = List(Large), first = Optional(pictures.Image) }
local shares = weak_map() --: is(shares, Map(Source, Shared))
local within = weak_map() --: is(within, Map(Source, Within))
local firsts = weak_map() --: is(firsts, Map(Source, Begin))

function M.say_first(picture, begin)
	--: is(picture, Source)
	--: is(begin, Begin)
	firsts[picture] = begin
end

function M.say_part(source, picture, part)
	--: is(source, Source)
	--: is(picture, Source)
	--: is(part, pictures.Part)
	within[source] = { of = picture, part = part }
end

local function share_of(picture)
	--: is(picture, Source)
	local known = shares[picture]
	if known then return known end
	local shown = {} --: is(shown, List(Large))
	local source = { width = picture.width, height = picture.height, count = picture.count, has_alpha = picture.has_alpha, let_go = function() end,
		bytes = function(tile)
			local at = steps.place(picture.width, picture.height, tile)
			return at.across * at.down * 4
		end, get = function(tile, done)
			local at = steps.place(picture.width, picture.height, tile)
			local wanted = { number = tile.number, is_mean = true, size = { width = at.across, height = at.down },
				part = { x = at.x, y = at.y, width = min(at.w, picture.width - at.x), height = min(at.h, picture.height - at.y) } }
			--: is(wanted, pictures.Wanted)
			local request = picture:read(wanted, function(image, why)
				for _, large in ipairs(shown) do large.why = why end
				done(image, why)
			end)
			return function() request:cancel() end
		end }
	--: is(source, steppeds.Source(pictures.Image))
	local new = { of = steppeds.new({ source = source, room = room, at_once = 1 }), shown = shown, first = nil }
	--: is(new, Shared)
	shares[picture] = new
	local begin = firsts[picture]
	if begin then
		begin(function(image)
			if not image then return end
			-- Another program may have put something around it, or made it of another picture. Its sides are whole pixels, so they are off by up to one.
			if math.abs(image.w * picture.height - image.h * picture.width) > max(picture.width, picture.height) then return end
			new.first = image
			new.of.changes:wrote("")
		end)
	end
	return new
end
--: is_function(share_of, { Source }, { Shared })

function M.new(picture, all)
	--: is(picture, Source)
	--: is(all, timers.Timers)
	local whole, part, inside = picture, { x = 0, y = 0, width = picture.width, height = picture.height }, within[picture]
	--: is(part, pictures.Part)
	if inside then whole, part = inside.of, inside.part end
	local shared = share_of(whole)
	local large = setmetatable({ part = part, whole = whole, timers = all, viewer = steppeds.viewer({ of = shared.of, share = function() return 1 end, is_far = false }),
		shared = shared, timer = nil, number = 0, why = nil, changes = shared.of.changes }, Large)
	--: is(large.timer, Optional(timers.Timer))
	--: is(large.why, Optional(String))
	shared.shown[#shared.shown + 1] = large
	return large
end

function Large:draw(list, w, h, seen, scale)
	--: is(list, display.DisplayList)
	--: is(w, Number)
	--: is(h, Number)
	--: is(seen, controls.Box)
	--: is(scale, Number)
	local part, whole = self.part, self.whole
	if w <= 0 or h <= 0 or seen.w <= 0 or seen.h <= 0 then return end
	-- How many of the picture's pixels there are for a logical one, and how many device pixels for one of its own.
	local across, down = part.width / w, part.height / h
	local x0, y0, x1, y1 = max(0, seen.x * across), max(0, seen.y * down), min(part.width, (seen.x + seen.w) * across), min(part.height, (seen.y + seen.h) * down)
	local box = { x = part.x + x0, y = part.y + y0, w = x1 - x0, h = y1 - y0 }
	--: is(box, controls.Box)
	local pieces, is_all = self.viewer.look(box, max(scale / across, scale / down), self.number, false)
	-- At whole device pixels, so that two beside each other leave no line between them.
	local function edge(v, by, most) return max(0, min(most, floor(v / by * scale + 0.5) / scale)) end
	--: is_function(edge, { Number, Number, Number }, { Number })
	-- Not below a piece, as what can be seen through would be there twice. Once there is one, there is always one for each place.
	local before = self.shared.first
	if pieces[1] then self.shared.first = nil
	elseif before then list:shape({ x = 0, y = 0, w = w, h = h }, { kind = "picture", image = before, x = -part.x / across, y = -part.y / down, w = whole.width / across, h = whole.height / down }) end
	for _, piece in ipairs(pieces) do
		local its, at = piece.box, piece.at
		local left, right = edge(its.x - part.x, across, w), edge(its.x + its.w - part.x, across, w)
		local top, bottom = edge(its.y - part.y, down, h), edge(its.y + its.h - part.y, down, h)
		if right > left and bottom > top then
			list:shape({ x = left, y = top, w = right - left, h = bottom - top },
				{ kind = "picture", image = piece.image, x = (at.x - part.x) / across, y = (at.y - part.y) / down, w = at.w / across, h = at.h / down })
		end
	end
	local first = pieces[1]
	local length = first and first.image.length
	if is_all and length and whole.count > 1 and not self.timer then
		self.timer = self.timers:after(max(SHORTEST, length) * 1000, function()
			self.timer, self.number = nil, (self.number + 1) % whole.count
			self.changes:wrote("")
		end)
	end
end

function Large:stop()
	local shared, timer = self.shared, self.timer
	if timer then self.timers:stop(timer) end
	self.timer = nil
	self.viewer.stop()
	for i = #shared.shown, 1, -1 do
		if shared.shown[i] == self then
			table.remove(shared.shown, i)
			if #shared.shown == 0 then
				shared.of.stop()
				-- It has the picture, so nothing else would ever let go of both.
				shares[self.whole] = nil
			end
		end
	end
end

M.Large = Large

return M
