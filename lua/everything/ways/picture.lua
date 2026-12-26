-- A picture is only itself. What is seen of it can be a part. That is so in this window and not in the file, as in programs that keep what was changed beside the picture: the file stays whole,
-- "Show all of it" always brings it back, and the part can be kept as a picture of its own. Whoever is given the picture from here gets what is seen.
--
--   picture({ look, open, read, png }) -> a Way. open, read: linux.system's open_picture and read_picture. png: draw.png_file's write
local changes = require("things.changes")
local croppeds = require("picture.cropped")
local invoking = require("actions.invoking")
local json = require("web.json")
local larges = require("picture.large")
local looks = require("ui.looks")
local pictures = require("picture.picture")
local planes = require("ui.plane")
local raster = require("draw.raster")
local results = require("results")
local shown = require("ui.shown")
local sources = require("film.source")
local values = require("web.values")
local way = require("everything.way")

--: local Json = json.Json
--: Options = { look = looks.Sheet, open = Function({ sources.From, pictures.Opened }, { pictures.Request }), read = Function({ sources.From, pictures.Wanted, pictures.Shown }, { pictures.Request }), png = Function({ raster.Image }, { String }) }
--: extends(pictures.Image, raster.Image)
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
				local whole, bytes, gone, token = { x = 0, y = 0, width = picture.width, height = picture.height }, content.value, nil, 0
				--: is(whole, pictures.Part); is(bytes, String); is(gone, Optional(String)); is(token, Number)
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
				local function is_cropped() return part.width ~= whole.width or part.height ~= whole.height end
				--: is_function(is_cropped, {}, { Boolean })
				local function look_at(new)
					--: is(new, pictures.Part)
					local before = large
					part = new
					large = is_cropped() and larges.new(croppeds.new(picture, part), kept:timers()) or larges.new(picture, kept:timers())
					if before then before:stop() end
					noted:wrote("")
				end
				local function crop(new)
					--: is(new, pictures.Part)
					local before = part
					if new.x == before.x and new.y == before.y and new.width == before.width and new.height == before.height then return end
					local function show(one)
						--: is(one, pictures.Part)
						look_at(part_of(part_json(one)))
						plane:fit("whole")
						around.keep()
					end
					show(new)
					around.did({ text = is_cropped() and "crop" or "show all of it", back = function(done)
						show(before)
						done(nil)
					end, forth = function(done)
						show(new)
						done(nil)
					end })
					if is_cropped() then around.say("Cropped here. The file stays whole.") end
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
				local function look_again()
					around.read_again(function(now)
						local why = now.is ~= "done" and results.why(now) or nil
						if why ~= gone then
							gone = why
							noted:wrote("says")
						end
						if now.is ~= "done" or now.value == bytes then return end
						local read = now.value
						token = token + 1
						local mine = token
						o.open({ bytes = read }, function(new)
							-- One that is still being written can't be opened yet, and is told of again.
							if not new then return end
							if mine ~= token then return new:close() end
							local before, was_cropped = picture, is_cropped()
							picture, bytes = new, read
							local is_as_large = new.width == whole.width and new.height == whole.height
							whole = { x = 0, y = 0, width = new.width, height = new.height }
							look_at(was_cropped and is_as_large and part or whole)
							before:close()
						end)
					end)
				end
				local function cropped_name() return (around.thing.name:match("^(.+)%.[^.]+$") or around.thing.name) .. " cropped.png" end
				--: is_function(cropped_name, {}, { String })
				local function cropped_png(give)
					--: is(give, Function({ Optional(String) }, {}))
					local wanted = { part = part, size = { width = part.width, height = part.height } } --: is(wanted, pictures.Wanted)
					picture:read(wanted, function(image) give(image and o.png(image) or nil) end)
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
					end, close = function(done)
						token = token + 1
						local last = large
						if last then last:stop() end
						picture:close()
						done(nil)
					end, says = function()
						noted:read("")
						noted:read("says")
						return gone or is_cropped() and "Cropped here. The file is whole." or nil
					end, given = function()
						if not is_cropped() then return nil end
						return { name = cropped_name(), type = "image/png", write = cropped_png }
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
						local keeps = { id = "keep_crop", needs = {}, run = function(_, context)
							cropped_png(function(png)
								if png then around.add(cropped_name(), png) else around.say("It can't be read.") end
								context.finish()
							end)
						end } --: is(keeps, invoking.Action)
						return is_cropped() and { crops, shows, keeps } or { crops }
					end,
					ask = function(param, asking, got)
						if param.wants ~= "an area" then return false end
						around.say("Draw over the part that stays")
						plane:give(function(area)
							if not area then return got(nil) end
							got(part_json({ x = part.x + area.x, y = part.y + area.y, width = area.w, height = area.h }))
						end)
						asking.work.when_stopped(function() plane:leave() end)
						return true
					end, parts = function() return parts end, looked = look_again })
			end)
		end)
	end
	local own = { id = "picture", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
