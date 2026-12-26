-- A picture is only itself. What is changed of it is kept as steps over the original, so each can still be changed later; so far there is one kind, the crop. The file stays as it is until the person
-- wants it written, and whoever is given the picture from here gets what is seen.
--
--   picture({ checkers, open, read, png }) -> a Way. checkers(one, other) -> a picture with two by two squares of these colors. open, read: linux.system's open_picture and read_picture. png: draw.png_file's write
local changes = require("things.changes")
local croppeds = require("picture.cropped")
local invoking = require("actions.invoking")
local json = require("web.json")
local larges = require("picture.large")
local paints = require("draw.paint")
local pictures = require("picture.picture")
local planes = require("ui.plane")
local raster = require("draw.raster")
local recognizing = require("media.recognizing")
local results = require("results")
local seens = require("everything.seen")
local shown = require("ui.shown")
local solids = require("picture.solid")
local sources = require("film.source")
local values = require("web.values")
local way = require("everything.way")

--: local Json = json.Json
--: Options = { checkers = Function({ Number, Number }, { paints.Image }), open = Function({ sources.From, pictures.Opened }, { pictures.Request }), read = Function({ sources.From, pictures.Wanted, pictures.Shown }, { pictures.Request }), png = Function({ raster.Image }, { String }) }
--: extends(pictures.Image, raster.Image)
--: extends(larges.Large, shown.Large)
--: extends(croppeds.Cropped, larges.Source)

-- How small a window of one can be, so that it can still be had with the pointer, and how large it is at most where nobody says how large the screen is (logical pixels). INSET: which part of each
-- side is off when somebody begins to crop, so that all edges can be had.
local LEAST, USUAL_W, USUAL_H, INSET = 24, 1200, 800, 1 / 8
-- How near to something in a picture a press is one on it (logical pixels).
local NEAR = 4

-- What a PNG file (PNG, third edition, 5) can have in it so that draw.png_file writes the same again; anything else would be lost.
local KEPT = { IHDR = true, PLTE = true, tRNS = true, IDAT = true, IEND = true, sRGB = true } --: is(KEPT, Set(String))
local function can_be_exact(bytes)
	--: is(bytes, String)
	if bytes:sub(1, 8) ~= "\137PNG\r\n\26\n" or (bytes:byte(25) or 16) > 8 then return false end
	local at = 9
	while at < #bytes do
		local a, b, c, d = bytes:byte(at, at + 3)
		if not a or not b or not c or not d or not KEPT[bytes:sub(at + 4, at + 7)] then return false end
		at = at + 12 + ((a * 256 + b) * 256 + c) * 256 + d
	end
	return true
end
--: is_function(can_be_exact, { String }, { Boolean })

-- The part of a picture that is meant, as JSON and back.
local function part_json(part)
	--: is(part, pictures.Part)
	return { is = "object", fields = { x = part.x, y = part.y, width = part.width, height = part.height } }
end
--: is_function(part_json, { pictures.Part }, { Json })

-- What is less opaque than this (of 255) is seen through; softened edges alone are no shape.
local CLEAR = 128
local function is_shaped(image)
	--: is(image, pictures.Image)
	local px = image.px
	for i = 0, image.w * image.h - 1 do if px:get(i) < CLEAR * 2 ^ 24 then return true end end
	return false
end
--: is_function(is_shaped, { pictures.Image }, { Boolean })

return function(o)
	--: is(o, Options)
	local function small(begins, read, side, told)
		--: is(begins, String)
		--: is(read, Function({ results.Told(String) }, {}))
		--: is(side, Number)
		--: is(told, Function({ Optional(way.Small) }, {}))
		-- FFmpeg finds a picture in many a file that isn't one, such as a texture in a model. A film's first one, or what is on a record, does say which it is.
		if not recognizing.picture(begins) and not recognizing.film(begins) then return told(nil) end
		read(function(content)
			if content.is ~= "done" or content.value == "" then return told(nil) end
			o.read({ bytes = content.value }, { fit = { width = side, height = side } }, function(image) told(image and { picture = image, is_shaped = is_shaped(image) } or nil) end)
		end)
	end
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		around.begins(function(begins) if begins.is ~= "done" or not recognizing.picture(begins.value) then return told(nil) end around.read(function(content)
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
				local function step_of(value)
					--: is(value, Optional(Json))
					local step = attempt(function()
						local f = values.fields(value)
						-- Another picture has come to that place since.
						if values.number(f.of_width) ~= whole.width or values.number(f.of_height) ~= whole.height then return nil end
						return values.items(f.steps)[1]
					end)
					-- Earlier versions kept the part itself.
					return step == nil and value or step
				end
				--: is_function(step_of, { Optional(Json) }, { Optional(Json) })
				local part, large, is_cropping = part_of(step_of(around.saved)), nil, false
				--: is(part, pictures.Part); is(large, Optional(larges.Large)); is(is_cropping, Boolean)
				local solid, solid_number = nil, 0 --: is(solid, Optional(solids.Solid))
				local plane = kept:plane("picture")
				if plane.fits == "whole" then plane:fit("all") end
				local function is_cropped() return part.width ~= whole.width or part.height ~= whole.height end
				--: is_function(is_cropped, {}, { Boolean })
				local function look_at(new)
					--: is(new, pictures.Part)
					local before = large
					part = new
					local source = is_cropped() and croppeds.new(picture, part) or picture --: is(source, larges.Source)
					large = larges.new(source, kept:timers())
					local old = solid
					if old then old:stop() end
					solid, solid_number = nil, solid_number + 1
					if picture.has_alpha and picture.count > 1 then solid = solids.new(source, function() noted:wrote("") end) end
					if before then before:stop() end
					noted:wrote("")
				end
				local function show(one)
					--: is(one, pictures.Part)
					look_at(part_of(part_json(one)))
					plane:fit("all")
					around.note()
				end
				-- One that isn't in the file anywhere.
				local function change_of(text, before, new)
					--: is(text, String); is(before, pictures.Part); is(new, pictures.Part)
					return { text = text, kept = function()
						return { is = "object", fields = { text = text, before = part_json(before), after = part_json(new) } }
					end, back = function(done)
						show(before)
						done(nil)
					end, forth = function(done)
						show(new)
						done(nil)
					end }
				end
				--: is_function(change_of, { String, pictures.Part, pictures.Part }, { way.Change })
				local function crop(new)
					--: is(new, pictures.Part)
					local before = part
					if new.x == before.x and new.y == before.y and new.width == before.width and new.height == before.height then return end
					show(new)
					around.did(change_of(is_cropped() and "crop" or "remove crop", before, new))
				end
				local function again(data)
					local f = values.fields(data)
					return change_of(values.text(f.text), part_of(f.before), part_of(f.after))
				end
				--: is_function(again, { Json }, { way.Change })
				-- is_anew: it's made into a picture again even if the file is the same.
				local function look_again(is_anew, done)
					--: is(is_anew, Boolean); is(done, Function({ Optional(String) }, {}))
					around.read_again(function(now)
						local why = now.is ~= "done" and results.why(now) or nil
						if why ~= gone then
							gone = why
							noted:wrote("says")
						end
						if now.is ~= "done" then return done(why) end
						if now.value == bytes and not is_anew then return done(nil) end
						local read = now.value
						token = token + 1
						local mine = token
						o.open({ bytes = read }, function(new)
							-- One that is still being written can't be opened yet, and is told of again.
							if not new then return done("Can't read the picture.") end
							if mine ~= token then
								new:close()
								return done(nil)
							end
							local before, was_cropped = picture, is_cropped()
							picture, bytes = new, read
							local is_as_large = new.width == whole.width and new.height == whole.height
							whole = { x = 0, y = 0, width = new.width, height = new.height }
							look_at((was_cropped or is_cropping) and is_as_large and part or whole)
							before:close()
							done(nil)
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
				-- Other bytes in the file, for what is seen now and for what was before.
				local function write(to, new_part, done)
					--: is(to, String); is(new_part, pictures.Part)
					--: is(done, Function({ Optional(String) }, {}))
					around.replace(to, function(result)
						if result.is ~= "done" then return done(results.why(result)) end
						o.open({ bytes = to }, function(new)
							if not new then return done("Can't read the picture.") end
							local before = picture
							picture, bytes, whole = new, to, { x = 0, y = 0, width = new.width, height = new.height }
							look_at(new_part)
							before:close()
							around.note()
							done(nil)
						end)
					end)
				end
				--: is_function(write, { String, pictures.Part, Function({ Optional(String) }, {}) }, {})
				local function save()
					cropped_png(function(png)
						if not png then return around.say("Can't read the picture.") end
						local old, old_part = bytes, part
						local new_part = { x = 0, y = 0, width = part.width, height = part.height } --: is(new_part, pictures.Part)
						-- However this window ends, what was there before can be had back.
						around.put_in_trash(old, function(why)
							if why then return around.say("Not saved, because the original can't be moved to the trash: " .. why) end
							write(png, new_part, function(trouble)
								if trouble then return around.say("Not saved: " .. trouble) end
								around.say("Saved. The original is in the trash.")
								around.did({ text = "save", back = function(done) write(old, old_part, done) end, forth = function(done) write(png, new_part, done) end })
							end)
						end)
					end)
				end
				local function whole_or_inset()
					if is_cropped() then return { x = part.x, y = part.y, w = part.width, h = part.height } end
					local x, y = math.floor(whole.width * INSET), math.floor(whole.height * INSET)
					return { x = x, y = y, w = whole.width - 2 * x, h = whole.height - 2 * y }
				end
				--: is_function(whole_or_inset, {}, { planes.Area })
				-- moved: whether the area is another one than at the beginning. before: the part until then.
				local begun, before_crop = nil, part --: is(begun, Optional(planes.Area)); is(before_crop, pictures.Part)
				local function is_moved()
					local area, first = plane:area(), begun
					return is_cropping and area ~= nil and first ~= nil and (area.x ~= first.x or area.y ~= first.y or area.w ~= first.w or area.h ~= first.h)
				end
				--: is_function(is_moved, {}, { Boolean })
				local function ask_area()
					local area = whole_or_inset()
					begun = area
					plane:give(function() end, area)
				end
				local function behind()
					local wanted = around.seen("picture", around.thing).behind
					-- The edges of what is cropped have to be seen.
					return is_cropping and picture.has_alpha and wanted == "nothing" and "checkerboard" or wanted
				end
				--: is_function(behind, {}, { String })
				local crops = { id = "crop", says = "Drag the edges to crop", begin = function()
					before_crop = part
					ask_area()
					is_cropping = true
					-- All of it is there to choose from, also what was cropped off before.
					look_at(whole)
					plane:fit("all")
				end, finish = function()
					local area, is_new = plane:area(), is_moved()
					is_cropping = false
					plane:leave()
					look_at(before_crop)
					if is_new and area then crop(part_of(part_json({ x = area.x, y = area.y, width = area.w, height = area.h }))) end
				end, give_up = function()
					if not is_moved() then return false end
					local first = begun
					if first then plane:give(function() end, first) end
					return true
				end } --: is(crops, way.Tool)
				look_at(part)
				told({ page = function()
						noted:read("")
						return { title = around.thing.name, look = around.seen("picture", around.thing).picture(behind()), top = {}, main = { kind = "plane", key = "picture", label = around.thing.name, w = part.width, h = part.height, picture = "picture", plane = plane } }
					end, size = function(w, h)
						noted:read("")
						-- A part is as large as it was in the whole.
						local scale = math.min(1, (w or USUAL_W) / whole.width, (h or USUAL_H) / whole.height)
						return math.max(LEAST, math.floor(part.width * scale + 0.5)), math.max(LEAST, math.floor(part.height * scale + 0.5))
					end, close = function(done)
						token = token + 1
						local last = large
						if last then last:stop() end
						if solid then solid:stop() end
						picture:close()
						done()
					end, says = function()
						noted:read("")
						noted:read("says")
						return gone
					end, unsaved = function()
						noted:read("")
						return is_cropping and (before_crop.width ~= whole.width or before_crop.height ~= whole.height) or not is_cropping and is_cropped()
					end, shape = function()
						noted:read("")
						return part.width / part.height
					end, given = function()
						if not is_cropped() then return nil end
						return { name = cropped_name(), type = "image/png", write = cropped_png }
					end, out = function()
						local kept_part, steps = is_cropping and before_crop or part, {}
						--: is(steps, List(Json))
						if kept_part.width ~= whole.width or kept_part.height ~= whole.height then steps[1] = part_json(kept_part) end
						return { is = "object", fields = { steps = { is = "list", items = steps }, of_width = whole.width, of_height = whole.height } }
					end, large = function() return large end, pictures = function(name)
						local colors = around.seen("picture", around.thing).checkers
						return name == seens.CHECKERS and o.checkers(colors.one, colors.other) or nil
					end, behind = behind, is_shaped = function()
						noted:read("")
						-- What is chosen from has to be there up to its corners.
						if is_cropping then return true end
						if not picture.has_alpha or behind() ~= "nothing" then return false end
						-- Many have it said that they could, and are seen everywhere all the same.
						local small = around.small(around.thing)
						return not small or small.is_shaped ~= false
					end, takes = function(w, h)
						noted:read("")
						local all = solid
						if is_cropping or not picture.has_alpha or behind() ~= "nothing" then return nil end
						-- Animated pictures use the union of all frames.
						if not all then return {} end
						local x, y, scale = plane.left, plane.top, plane:shows()
						return { says = ("%d %s %g %g %g %g %g"):format(solid_number, tostring(all.is_known), x, y, scale, w, h), rects = function() return all:rects(x, y, scale, NEAR, w, h) end }
					end,
					actions = function()
						if not is_cropped() then return {} end
						local out = { { id = "discard", needs = {}, run = function(_, context)
							crop(whole)
							context.finish()
						end }, { id = "save_copy", needs = {}, run = function(_, context)
							cropped_png(function(png)
								if png then around.add(cropped_name(), png) else around.say("Can't read the picture.") end
								context.finish()
							end)
						end } } --: is(out, List(invoking.Action))
						if can_be_exact(bytes) then out[#out + 1] = { id = "save", needs = {}, run = function(_, context)
							save()
							context.finish()
						end } end
						return out
					end, tools = { crops }, again = again, looked = function() look_again(false, way.nothing) end, reload = function(done) look_again(true, done) end })
			end)
		end) end)
	end
	local own = { id = "picture", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
