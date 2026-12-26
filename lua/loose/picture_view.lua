-- A picture, or a part of one, and cropping it: the picture stays whole, and only says which part of it is meant.
--
--   picture_view(options) -> view (loose.view); options:
--     open(done): gives the picture (picture.picture), which the view closes
--     width, height: its pixels, as long as it isn't open yet
--     part() -> which part is meant, in its pixels, or nil for all; it's asked again when something that it read has changed
--     crop(part or nil): the person wants this one
--     label: what it is called
local changes = require("things.changes")
local croppeds = require("picture.cropped")
local larges = require("picture.large")
local look = require("loose.look")
local pictures = require("picture.picture")
local planes = require("ui.plane")
local shown = require("ui.shown")
local things = require("ui.things")
local views = require("loose.view")

--: Options = { around = views.Around, open = Function({ pictures.Opened }, { pictures.Request }), width = Number, height = Number, part = Function({}, { Optional(pictures.Part) }), crop = Function({ Optional(pictures.Part) }, {}), label = String }

--: extends(larges.Large, shown.Large)
--: extends(croppeds.Cropped, larges.Source)

-- How large one is shown at first at most, and how small so that it can still be had with the pointer (logical pixels).
local MOST_W, MOST_H, LEAST = 720, 560, 24

local function picture_view(o)
	--: is(o, Options)
	local kept, noted, picture, why, large, of = o.around.kept, changes.new(), nil, nil, nil, nil
	--: is(picture, Optional(pictures.Picture))
	--: is(why, Optional(String))
	--: is(large, Optional(larges.Large))
	--: is(of, Optional(String))
	local request = o.open(function(opened, problem)
		picture, why = opened, not opened and (problem or "it can't be read") or nil
		noted:wrote("")
	end)
	local plane = kept:plane("picture")
	local function part_now() return o.part() or { x = 0, y = 0, width = o.width, height = o.height } end
	--: is_function(part_now, {}, { pictures.Part })
	-- The one that is meant now; another one is read anew.
	local function large_of(part)
		--: is(part, pictures.Part)
		local from, name = picture, ("%d %d %d %d"):format(part.x, part.y, part.width, part.height)
		if not from then return nil end
		if large and of == name then return large end
		if large then large:stop() end
		local is_all = part.width == from.width and part.height == from.height
		local new = is_all and larges.new(from, kept:timers()) or larges.new(croppeds.new(from, part), kept:timers())
		large, of = new, name
		return new
	end
	--: is_function(large_of, { pictures.Part }, { Optional(larges.Large) })
	local function crop()
		local part = part_now()
		plane:fit("whole")
		plane:give(function(area)
			--: is(area, Optional(planes.Area))
			if area then o.crop({ x = part.x + area.x, y = part.y + area.y, width = area.w, height = area.h }) end
		end)
	end
	local function page()
		noted:read("")
		local part = part_now()
		local main = { kind = "text", key = "trouble", look = look.picture.trouble, text = why or "", live = "status" }
		--: is(main, things.Thing)
		if not why then
			local there = large_of(part)
			main = { kind = "plane", key = "picture", label = o.label, w = part.width, h = part.height, picture = there and "picture" or nil, plane = plane }
		end
		return { title = o.label, look = look.picture, top = {}, main = main }
	end
	--: is_function(page, {}, { things.Page })
	return { page = page, size = function()
			local part = part_now()
			-- A part is as large as it was in the whole.
			local scale = math.min(1, MOST_W / o.width, MOST_H / o.height)
			return math.max(LEAST, math.floor(part.width * scale + 0.5)), math.max(LEAST, math.floor(part.height * scale + 0.5))
		end, items = function()
			return { { key = "crop", text = "Crop", press = crop, keys = { "c" }, off = why ~= nil },
				{ key = "whole", text = "Show the whole picture", press = function() o.crop(nil) end, off = o.part() == nil } }
		end, over = views.nothing, large = function() return large end, close = function()
			request:cancel()
			if large then large:stop() end
			if picture then picture:close() end
		end }
end
--: is_function(picture_view, { Options }, { views.View })

return picture_view
