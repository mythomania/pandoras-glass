-- A picture is only itself. What is changed of it is kept as steps over the original, so each can still be changed later; so far there is one kind, the crop. The file stays as it is until the person
-- wants it written, and whoever is given the picture from here gets what is seen.
--
--   picture({ checkers, opener }) -> a Way. checkers(one, other) -> a picture with two by two squares of these colors
--   Opener: first(around, told): the picture that is in the file, or nil if it isn't one. of_content(content, told): the one that this content of a file is, or nil. small: as a Way's
--   Opened: exact: the content of the file if a changed picture can be saved to it without losing anything else that is in it; nil: it can't be. close(): nobody shows it any more
--     show(part or nil, timers, told) -> Showing: that part of it, or all. told(): `solid` is known now
--     again(around, is_anew, hear): looks at the file again. is_anew: it's opened again even if the file is the same
--     png(part, give): give(png, lost): that part as a PNG file, or nil. lost: which metadata of the picture isn't in it, for the person, or nil
--     without(part or nil, give): that part, or all, without metadata: give(content, is_png, said), as picture.metadata.removing tells it; nil: not here
--   Again: opened: another picture is there now. gone: why the file can't be read. why: it can be read, but not shown. Nothing: the picture is the same
--   Showing: solid: for an animated picture with transparency, as picture.solid
local changes = require("things.changes")
local invoking = require("actions.invoking")
local json = require("web.json")
local paints = require("draw.paint")
local pictures = require("picture.picture")
local planes = require("ui.plane")
local popups = require("window.popup")
local results = require("results")
local seens = require("everything.seen")
local shown = require("ui.shown")
local timers = require("ui.timer")
local values = require("web.values")
local way = require("everything.way")

--: local Json = json.Json
--: local Part = pictures.Part
--: Solid = { is_known = Function({}, { Boolean }), rects = Function({ Number, Number, Number, Number, Number, Number }, { Optional(List(popups.Rect)) }) }
--: Showing = { large = shown.Large, solid = Optional(Solid), stop = Function({}, {}) }
--: Again = { opened = Optional(Opened), gone = Optional(String), why = Optional(String) }
--: Opened = { width = Number, height = Number, count = Number, has_alpha = Boolean, exact = Optional(String), show = Function({ Optional(Part), timers.Timers, Function({}, {}) }, { Showing }), again = Function({ way.Around, Boolean, Function({ Again }, {}) }, {}), png = Function({ Part, Function({ Optional(String), Optional(String) }, {}) }, {}), without = Optional(Function({ Optional(Part), Function({ Optional(String), Boolean, String }, {}) }, {})), close = Function({}, {}) }
--: Opener = { first = Function({ way.Around, Function({ Optional(Opened) }, {}) }, {}), of_content = Function({ String, Function({ Optional(Opened) }, {}) }, {}), small = Optional(Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}) }, {})) }
--: Options = { checkers = Function({ Number, Number }, { paints.Image }), opener = Opener }

-- How small a window of one can be, so that it can still be had with the pointer, and how large it is at most where nobody says how large the screen is (logical pixels). INSET: which part of each
-- side is off when somebody begins to crop, so that all edges can be had.
local LEAST, USUAL_W, USUAL_H, INSET = 24, 1200, 800, 1 / 8
-- How near to something in a picture a press is one on it (logical pixels).
local NEAR = 4

-- The part of a picture that is meant, as JSON and back.
local function part_json(part)
	--: is(part, pictures.Part)
	return { is = "object", fields = { x = part.x, y = part.y, width = part.width, height = part.height } }
end
--: is_function(part_json, { pictures.Part }, { Json })

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		o.opener.first(around, function(opened)
				if not opened then return told(nil) end
				local picture, kept, noted = opened, around.kept, changes.new()
				--: is(picture, Opened)
				local whole, gone, token = { x = 0, y = 0, width = picture.width, height = picture.height }, nil, 0
				--: is(whole, pictures.Part); is(gone, Optional(String)); is(token, Number)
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
				local part, showing, is_cropping = part_of(step_of(around.saved)), nil, false
				--: is(part, pictures.Part); is(showing, Optional(Showing)); is(is_cropping, Boolean)
				local solid_number = 0
				local plane = kept:plane("picture")
				if plane.fits == "whole" then plane:fit("all") end
				plane:grows_with(around.frame)
				local function is_cropped() return part.width ~= whole.width or part.height ~= whole.height end
				--: is_function(is_cropped, {}, { Boolean })
				local function look_at(new)
					--: is(new, pictures.Part)
					local before = showing
					part, solid_number = new, solid_number + 1
					showing = picture.show(is_cropped() and part or nil, kept:timers(), function() noted:wrote("") end)
					if before then before.stop() end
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
				local function look_again(is_anew, done)
					--: is(is_anew, Boolean); is(done, Function({ Optional(String) }, {}))
					token = token + 1
					local mine = token
					picture.again(around, is_anew, function(now)
						local new = now.opened
						-- It was closed, or a later look tells more.
						if mine ~= token then
							if new then new.close() end
							return done(nil)
						end
						if now.gone ~= gone then
							gone = now.gone
							noted:wrote("says")
						end
						if not new then return done(now.gone or now.why) end
						local before, was_cropped = picture, is_cropped()
						picture = new
						local is_as_large = new.width == whole.width and new.height == whole.height
						whole = { x = 0, y = 0, width = new.width, height = new.height }
						look_at((was_cropped or is_cropping) and is_as_large and part or whole)
						before.close()
						done(nil)
					end)
				end
				local function cropped_name() return (around.thing.name:match("^(.+)%.[^.]+$") or around.thing.name) .. " cropped.png" end
				--: is_function(cropped_name, {}, { String })
				local function cropped_png(give)
					--: is(give, Function({ Optional(String), Optional(String) }, {}))
					picture.png(part, give)
				end
				--: is_function(cropped_png, { Function({ Optional(String), Optional(String) }, {}) }, {})
				-- Writes other content to the file, for what is seen now and for what was before.
				local function write(to, new_part, done)
					--: is(to, String); is(new_part, pictures.Part)
					--: is(done, Function({ Optional(String) }, {}))
					around.replace(to, function(result)
						if result.is ~= "done" then return done(results.why(result)) end
						o.opener.of_content(to, function(new)
							if not new then return done("Can't read the picture.") end
							local before = picture
							picture, whole = new, { x = 0, y = 0, width = new.width, height = new.height }
							look_at(new_part)
							before.close()
							around.note()
							done(nil)
						end)
					end)
				end
				--: is_function(write, { String, pictures.Part, Function({ Optional(String) }, {}) }, {})
				local function save(old)
					--: is(old, String)
					cropped_png(function(png, lost)
						if not png then return around.say("Can't read the picture.") end
						local old_part = part
						local new_part = { x = 0, y = 0, width = part.width, height = part.height } --: is(new_part, pictures.Part)
						-- However this window ends, what was there before can be had back.
						around.put_in_trash(old, function(why)
							if why then return around.say("Not saved, because the original can't be moved to the trash: " .. why) end
							write(png, new_part, function(trouble)
								if trouble then return around.say("Not saved: " .. trouble) end
								around.say("Saved. The original is in the trash." .. (lost and " " .. lost or ""))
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
					end, zoom = function(by) if by then plane:by(by) else plane:be_original() end end, close = function(done)
						token = token + 1
						local last = showing
						if last then last.stop() end
						picture.close()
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
						-- With only a part of it in view, the window can have any shape.
						if plane:is_part() then return nil end
						return part.width / part.height
					end, given = function()
						if not is_cropped() then return nil end
						return { name = cropped_name(), type = "image/png", write = function(give) cropped_png(function(png) give(png) end) end }
					end, out = function()
						local kept_part, steps = is_cropping and before_crop or part, {}
						--: is(steps, List(Json))
						if kept_part.width ~= whole.width or kept_part.height ~= whole.height then steps[1] = part_json(kept_part) end
						return { is = "object", fields = { steps = { is = "list", items = steps }, of_width = whole.width, of_height = whole.height } }
					end, large = function()
						noted:read("")
						return showing and showing.large
					end, pictures = function(name)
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
						local all = showing and showing.solid
						if is_cropping or not picture.has_alpha or behind() ~= "nothing" then return nil end
						-- Animated pictures use the union of all frames.
						if not all then return {} end
						local x, y, scale = plane.left, plane.top, plane:shows()
						return { says = solid_number .. (all.is_known() and " known " or " ") .. x .. " " .. y .. " " .. scale .. " " .. w .. " " .. h, rects = function() return all.rects(x, y, scale, NEAR, w, h) end }
					end,
					actions = function()
						local without, rest = picture.without, {} --: is(rest, List(invoking.Action))
						if without then rest[1] = { id = "save_without_metadata", needs = {}, run = function(_, context)
							without(is_cropped() and part or nil, function(new, is_png, said)
								local stem, ending = around.thing.name:match("^(.+)%.([^.]+)$")
								if new then around.add((stem or around.thing.name) .. " without metadata" .. (is_png and ".png" or ending and "." .. ending or ""), new, said) else around.say(said) end
								context.finish()
							end)
						end } end
						if not is_cropped() then return rest end
						local out = { { id = "discard", needs = {}, run = function(_, context)
							crop(whole)
							context.finish()
						end }, { id = "save_copy", needs = {}, run = function(_, context)
							cropped_png(function(png, lost)
								if png then around.add(cropped_name(), png, lost) else around.say("Can't read the picture.") end
								context.finish()
							end)
						end } } --: is(out, List(invoking.Action))
						for _, one in ipairs(rest) do out[#out + 1] = one end
						local exact = picture.exact
						if exact then out[#out + 1] = { id = "save", needs = {}, run = function(_, context)
							save(exact)
							context.finish()
						end } end
						return out
					end, tools = { crops }, again = again, looked = function() look_again(false, way.nothing) end, reload = function(done) look_again(true, done) end })
		end)
	end
	local own = { id = "picture", shows = "files.file.File", open = open, small = o.opener.small } --: is(own, way.Way)
	return own
end
