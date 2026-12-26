-- The small pictures of a list: each is read when it's first seen, and only so many are kept.
--
--   smalls(options) -> small, stop. small(item) -> its picture, or nil until it's there: who asked while being drawn is told. stop(): nobody
--     asks any more; options: read: linux.system's read_picture; side() -> how large they are at most, in device pixels
local changes = require("things.changes")
local holding = require("loose.holding")
local paints = require("draw.paint")
local pictures = require("picture.picture")
local sources = require("film.source")

--: extends(pictures.Image, paints.Image)
--: Options = { read = Function({ sources.From, pictures.Wanted, pictures.Shown }, { pictures.Request }), side = Function({}, { Number }), log = Function({ String }, {}) }
--: Small = { request = Optional(pictures.Request), image = Optional(paints.Image), number = Number }

-- More than are seen at once.
local KEPT = 400

return function(o)
	--: is(o, Options)
	local known, count, last, noted = {}, 0, 0, changes.new()
	--: is(known, Map(String, Small))
	local function drop_oldest()
		local oldest, number = nil, math.huge
		--: is(oldest, Optional(String))
		for key, one in pairs(known) do if one.number < number then oldest, number = key, one.number end end
		local one = oldest and known[oldest]
		if not oldest or not one then return end
		if one.request then one.request:cancel() end
		known[oldest], count = nil, count - 1
	end
	local function small(item)
		--: is(item, holding.Item)
		local crop, side, path = item.crop, o.side(), item.path
		if not path then return nil end
		local key = path .. (crop and (" %d %d %d %d"):format(crop.x, crop.y, crop.width, crop.height) or "")
		noted:read(key)
		local one = known[key]
		if one then return one.image end
		last, count = last + 1, count + 1
		local new = { request = nil, image = nil, number = last }
		--: is(new, Small)
		known[key] = new
		local wanted = { part = crop, fit = { width = side, height = side } }
		--: is(wanted, pictures.Wanted)
		new.request = o.read({ path = path, bytes = nil }, wanted, function(image, why)
			new.request, new.image = nil, image
			if why then o.log(why) end
			noted:wrote(key)
		end)
		while count > KEPT do drop_oldest() end
		return nil
	end
	--: is_function(small, { holding.Item }, { Optional(paints.Image) })
	return small, function() while count > 0 do drop_oldest() end end
end
