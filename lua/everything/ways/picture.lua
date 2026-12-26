-- A picture is only itself. What is seen of it can be a part, which is said here and not in the file: the picture stays whole.
--
--   picture({ look, open, read }) -> a Way. open, read: linux.system's open_picture and read_picture
local changes = require("things.changes")
local croppeds = require("picture.cropped")
local invoking = require("actions.invoking")
local json = require("web.json")
local larges = require("picture.large")
local looks = require("ui.looks")
local pictures = require("picture.picture")
local planes = require("ui.plane")
local results = require("results")
local shown = require("ui.shown")
local sources = require("film.source")
local values = require("web.values")
local way = require("everything.way")

--: local Json = json.Json
--: Options = { look = looks.Sheet, open = Function({ sources.From, pictures.Opened }, { pictures.Request }), read = Function({ sources.From, pictures.Wanted, pictures.Shown }, { pictures.Request }) }
--: extends(larges.Large, shown.Large)
--: extends(croppeds.Cropped, larges.Source)

-- How large it is shown at first at most, and how small so that it can still be had with the pointer (logical pixels). LEFT: so many of its pixels stay when it's cropped.
local MOST_W, MOST_H, LEAST, LEFT = 760, 600, 24, 8
local CURSORS = { top = "n_resize", right = "e_resize", bottom = "s_resize", left = "w_resize" } --: is(CURSORS, Map(String, String))

-- The part of a picture that is meant, as JSON and back.
local function part_json(part)
	--: is(part, pictures.Part)
	return { is = "object", fields = { x = part.x, y = part.y, width = part.width, height = part.height } }
end
--: is_function(part_json, { pictures.Part }, { Json })

return function(o)
	--: is(o, Options)
	local function small(_, read, side, told)
		--: is(read, Function({ results.Told(String) }, {}))
		--: is(side, Number)
		--: is(told, Function({ Optional(way.Small) }, {}))
		read(function(content)
			if content.is ~= "done" or content.value == "" then return told(nil) end
			o.read({ bytes = content.value }, { fit = { width = side, height = side } }, function(image) told(image and { picture = image } or nil) end)
		end)
	end
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		around.read(function(content)
			if content.is ~= "done" or content.value == "" then return told(nil) end
			o.open({ bytes = content.value }, function(opened)
				if not opened then return told(nil) end
				local picture, kept, noted = opened, around.kept, changes.new()
				--: is(picture, pictures.Picture)
				local whole = { x = 0, y = 0, width = picture.width, height = picture.height } --: is(whole, pictures.Part)
				local function part_of(value)
					--: is(value, Optional(Json))
					local part = attempt(function()
						local f = values.fields(value)
						local x, y, w, h = math.floor(values.number(f.x)), math.floor(values.number(f.y)), math.floor(values.number(f.width)), math.floor(values.number(f.height))
						if x < 0 or y < 0 or w < 1 or h < 1 or x + w > whole.width or y + h > whole.height then return whole end
						local out = { x = x, y = y, width = w, height = h } --: is(out, pictures.Part)
						return out
					end)
					return part or whole
				end
				--: is_function(part_of, { Optional(Json) }, { pictures.Part })
				local part, large, cut = part_of(around.saved), nil, nil
				--: is(part, pictures.Part); is(large, Optional(larges.Large)); is(cut, Optional({ x = Number, y = Number, w = Number, h = Number }))
				local plane = kept:plane("picture")
				local function look_at(new)
					--: is(new, pictures.Part)
					local before = large
					part = new
					local is_all = part.width == whole.width and part.height == whole.height
					large = is_all and larges.new(picture, kept:timers()) or larges.new(croppeds.new(picture, part), kept:timers())
					if before then before:stop() end
					plane:fit("whole")
					noted:wrote("")
					around.keep()
				end
				local function crop(new)
					--: is(new, pictures.Part)
					local before = part
					if new.x == before.x and new.y == before.y and new.width == before.width and new.height == before.height then return end
					look_at(new)
					around.did({ text = "crop", back = function(done)
						look_at(before)
						done(nil)
					end, forth = function(done)
						look_at(new)
						done(nil)
					end })
				end
				-- A side that was moved so many of the picture's pixels to the right or down.
				local function moved(side, dx, dy)
					--: is(side, String); is(dx, Number); is(dy, Number)
					local x0, y0, x1, y1 = part.x, part.y, part.x + part.width, part.y + part.height
					local function near(v, least, most)
						--: is(v, Number); is(least, Number); is(most, Number)
						return math.max(least, math.min(most, math.floor(v + 0.5)))
					end
					if side == "left" then x0 = near(x0 + dx, 0, x1 - math.min(LEFT, part.width))
					elseif side == "right" then x1 = near(x1 + dx, x0 + math.min(LEFT, part.width), whole.width)
					elseif side == "top" then y0 = near(y0 + dy, 0, y1 - math.min(LEFT, part.height))
					else y1 = near(y1 + dy, y0 + math.min(LEFT, part.height), whole.height) end
					return { x = x0, y = y0, width = x1 - x0, height = y1 - y0 }
				end
				--: is_function(moved, { String, Number, Number }, { pictures.Part })
				local parts = {} --: is(parts, List(way.Part))
				for i, side in ipairs({ "top", "right", "bottom", "left" }) do
					parts[i] = { key = side, name = side .. " edge", side = side, cursor = CURSORS[side] or "", action = "crop", param = "part", value = function(dx, dy)
						local scale = plane:shows()
						return part_json(moved(side, dx / scale, dy / scale))
					end, moved = function(dx, dy)
						cut = nil
						if dx then
							-- What goes: outside of the picture nothing can be drawn yet that would come back.
							local scale = plane:shows()
							local new = moved(side, dx / scale, dy / scale)
							if side == "left" and new.x > part.x then cut = { x = 0, y = 0, w = new.x - part.x, h = part.height }
							elseif side == "right" and new.width < part.width then cut = { x = new.width, y = 0, w = part.width - new.width, h = part.height }
							elseif side == "top" and new.y > part.y then cut = { x = 0, y = 0, w = part.width, h = new.y - part.y }
							elseif side == "bottom" and new.height < part.height then cut = { x = 0, y = new.height, w = part.width, h = part.height - new.height } end
						end
						noted:wrote("cut")
					end }
				end
				look_at(part)
				told({ page = function()
						noted:read("")
						noted:read("cut")
						local marks = {} --: is(marks, List(planes.Mark))
						if cut then marks[1] = { key = "cut", x = cut.x, y = cut.y, w = cut.w, h = cut.h } end
						return { title = around.thing.name, look = o.look, top = {}, main = { kind = "plane", key = "picture", label = around.thing.name, w = part.width, h = part.height, picture = "picture", plane = plane, marks = marks } }
					end, size = function()
						noted:read("")
						-- A part is as large as it was in the whole.
						local scale = math.min(1, MOST_W / whole.width, MOST_H / whole.height)
						return math.max(LEAST, math.floor(part.width * scale + 0.5)), math.max(LEAST, math.floor(part.height * scale + 0.5))
					end, close = function()
						local last = large
						if last then last:stop() end
						picture:close()
					end, out = function() return part_json(part) end, large = function() return large end,
					actions = function()
						local crops = { id = "crop", needs = { { name = "part", wants = "an area" } }, run = function(args, context)
							crop(part_of(args.part))
							context.finish()
						end } --: is(crops, invoking.Action)
						local shows = { id = "show_all", needs = {}, run = function(_, context)
							crop(whole)
							context.finish()
						end } --: is(shows, invoking.Action)
						return part.width == whole.width and part.height == whole.height and { crops } or { crops, shows }
					end,
					ask = function(param, asking, got)
						if param.wants ~= "an area" then return false end
						around.say("Draw over the part that stays. Esc: leave it")
						plane:give(function(area)
							if not area then return got(nil) end
							got(part_json({ x = part.x + area.x, y = part.y + area.y, width = area.w, height = area.h }))
						end)
						asking.work.when_stopped(function() plane:leave() end)
						return true
					end, parts = function() return parts end, looked = way.nothing })
			end)
		end)
	end
	local own = { id = "picture", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
