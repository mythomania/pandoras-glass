-- Shows a picture. Edits are kept as steps over the original, so they can still be changed later. They are cropping, and what is drawn over it. The file isn't changed until the user saves. Copying or dragging the picture to another program
-- provides the edited version.
--
--   picture({ checkers, opener, draw }) -> a Way. draw(wanted) -> the tools for drawing over it (drawings.tools); nil: it can't be drawn on. checkers(one, other) -> a picture of 2 by 2 squares in these colors
--   Opener: first(around, told): the picture in the file, or nil if it isn't one. of_content(content, told): the picture for this file content, or nil. small: as in Way
--   Opened: content: of the file. is_png: whether it's a PNG without animation. can_save(): whether an edited version can be saved in the format of the file. close(): the picture is no longer shown
--     grid: where the edges of an area can be so that the file isn't encoded again when it's saved; nil: that makes no difference
--     show(part or nil, timers, told) -> Showing: that part, or the whole picture. told(): `solid` is available now
--     again(around, is_anew, hear): checks the file again. is_anew: reopens it even if it's unchanged
--     crop(part, as, shapes, give): give(new): the part as a file, with these shapes (drawings.drawing) over it, or nil. as: "png" or "jpeg": it has to be one; nil: a JPEG stays one, and anything else becomes a PNG. new: content: of the file, or what writes it, if it's on another computer; read(told): then the content itself, or nil; is_png; lost: a message about what the file has and this one doesn't, or nil
--     without(part or nil, shapes, give): that part, or the whole picture, without metadata. give(content, is_png, said), content: as in New: as in picture.metadata.removing; nil: not supported
--       replace: nil: the content is here. Otherwise it's on the computer of the file: puts it there, and what was there before into the trash. told(before, said): that back in its place, as another Replace, and what the user should know, or ""; told(nil, why)
--   Again: opened: the new picture. gone: why the file can't be read. why: why it can be read but not shown. All nil: the picture is unchanged
--   Showing: solid: picture.solid, for an animated picture with transparency
local changes = require("things.changes")
local invoking = require("actions.invoking")
local drawings = require("drawings.drawing")
local json = require("web.json")
local paints = require("draw.paint")
local pictures = require("picture.picture")
local on_plane = require("everything.on_plane")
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
--: Replace = Function({ Function({ Optional(Replace), String }, {}) }, {})
--: New = { content = way.Content, read = Optional(Function({ Function({ Optional(String) }, {}) }, {})), is_png = Boolean, lost = Optional(String), replace = Optional(Replace) }
--: Opened = { width = Number, height = Number, count = Number, has_alpha = Boolean, content = String, is_png = Boolean, grid = Optional(planes.Grid), can_save = Function({}, { Boolean }), show = Function({ Optional(Part), timers.Timers, Function({}, {}) }, { Showing }), again = Function({ way.Around, Boolean, Function({ Again }, {}) }, {}), crop = Function({ Part, Optional(String), List(drawings.Shape), Function({ Optional(New) }, {}) }, {}), without = Optional(Function({ Optional(Part), List(drawings.Shape), Function({ Optional(way.Content), Boolean, String }, {}) }, {})), close = Function({}, {}) }
--: Opener = { first = Function({ way.Around, Function({ Optional(Opened) }, {}) }, {}), of_content = Function({ String, Function({ Optional(Opened) }, {}) }, {}), small = Optional(Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}) }, {})) }
--: extends(drawings.Tool, way.Tool)
--: Drawn = { plane = planes.Plane, origin = Function({}, { Number, Number }), shapes = Function({}, { List(drawings.Shape) }), edit = Function({ drawings.Edit, String }, {}), size = Number, say = Function({ String }, {}), ask = drawings.Ask, pick_color = Optional(Function({ Function({ Number }, {}) }, {})), saved = Optional(Json) }
--: Options = { checkers = Function({ Number, Number }, { paints.Image }), opener = Opener, draw = Optional(Function({ Drawn }, { drawings.Drawing })) }

-- How far from an edge a press still grabs it (logical pixels).
local NEAR = 4

-- Converts the visible part of a picture to JSON and back.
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
						-- The file has a different picture now.
						if values.number(f.of_width) ~= whole.width or values.number(f.of_height) ~= whole.height then return nil end
						return values.items(f.steps)[1]
					end)
					-- Earlier versions of the program stored the part directly.
					return step == nil and value or step
				end
				--: is_function(step_of, { Optional(Json) }, { Optional(Json) })
				local part, showing, is_cropping = part_of(step_of(around.saved)), nil, false
				local shapes = attempt(function() return drawings.list_of(values.fields(around.saved).shapes) end) or {} --: is(shapes, List(drawings.Shape))
				local crop_to = nil --: is(crop_to, Optional(Function({ planes.Area }, {})))
				--: is(part, pictures.Part); is(showing, Optional(Showing)); is(is_cropping, Boolean)
				local solid_number, is_closed = 0, false
				local placed = on_plane.new(around, "picture")
				local plane = placed.plane
				local function is_cropped() return part.width ~= whole.width or part.height ~= whole.height end
				--: is_function(is_cropped, {}, { Boolean })
				local function is_changed() return is_cropped() or #shapes > 0 end
				--: is_function(is_changed, {}, { Boolean })
				-- While cropping, the whole picture is visible, and `part` is what will be left.
				local function visible() return is_cropping and whole or part end
				--: is_function(visible, {}, { pictures.Part })
				local function ask_area()
					plane:give(function() end, { x = part.x, y = part.y, w = part.width, h = part.height }, picture.grid, function(area) if crop_to then crop_to(area) end end)
				end
				local function look_at(new)
					--: is(new, pictures.Part)
					local before = showing
					part, solid_number = new, solid_number + 1
					showing = picture.show(not is_cropping and is_cropped() and part or nil, kept:timers(), function() noted:wrote("") end)
					if before then before.stop() end
					if is_cropping then ask_area() end
					noted:wrote("")
				end
				local function show(one)
					--: is(one, pictures.Part)
					if is_cropping then
						part = part_of(part_json(one))
						plane:put_area({ x = part.x, y = part.y, w = part.width, h = part.height })
						noted:wrote("")
					else
						look_at(part_of(part_json(one)))
						plane:fit("all")
					end
					around.note()
				end
				local function put(edit)
					--: is(edit, drawings.Edit)
					shapes = drawings.edited(shapes, edit)
					noted:wrote("")
					around.note()
				end
				-- A change that isn't saved to the file: of the visible part, of the drawing, or of both.
				local function change_of(text, before, new, edit)
					--: is(text, String); is(before, pictures.Part); is(new, pictures.Part); is(edit, Optional(drawings.Edit))
					local function go(to, change, done)
						--: is(to, pictures.Part); is(change, Optional(drawings.Edit)); is(done, Function({ Optional(String) }, {}))
						if change then put(change) end
						if to.x ~= part.x or to.y ~= part.y or to.width ~= part.width or to.height ~= part.height then show(to) end
						done(nil)
					end
					return { text = text, kept = function()
						local fields = { text = text, before = part_json(before), after = part_json(new) } --: is(fields, Map(String, Json))
						if edit then fields.edit = drawings.edit_json(edit) end
						return { is = "object", fields = fields }
					end, back = function(done) go(before, edit and drawings.reversed(edit) or nil, done) end, forth = function(done) go(new, edit, done) end }
				end
				--: is_function(change_of, { String, pictures.Part, pictures.Part, Optional(drawings.Edit) }, { way.Change })
				local function crop(new)
					--: is(new, pictures.Part)
					local before = part
					if new.x == before.x and new.y == before.y and new.width == before.width and new.height == before.height then return end
					show(new)
					around.did(change_of(is_cropped() and "crop" or "remove crop", before, new, nil))
				end
				-- The file as it is.
				local function discard()
					local before, from = part, {} --: is(from, List(drawings.Place))
					for i, one in ipairs(shapes) do from[i] = { index = i, shape = one } end
					local edit = #from > 0 and { from = from, to = {} } or nil --: is(edit, Optional(drawings.Edit))
					if edit then put(edit) end
					if is_cropped() then show(whole) end
					around.did(change_of(#from == 0 and "remove crop" or "discard changes", before, whole, edit))
				end
				crop_to = function(area) crop({ x = area.x, y = area.y, width = area.w, height = area.h }) end
				local function again(data)
					local f = values.fields(data)
					local edit = f.edit
					return change_of(values.text(f.text), part_of(f.before), part_of(f.after), edit and drawings.edit_of(edit) or nil)
				end
				--: is_function(again, { Json }, { way.Change })
				-- The part that is to be left of the file's next content.
				local next_part = nil --: is(next_part, Optional(pictures.Part))
				local function look_again(is_anew, done)
					--: is(is_anew, Boolean); is(done, Function({ Optional(String) }, {}))
					token = token + 1
					local mine = token
					picture.again(around, is_anew, function(now)
						local new = now.opened
						-- The window was closed, or a newer check has started.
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
						local wanted = next_part
						next_part = nil
						look_at(wanted and part_of(part_json(wanted)) or was_cropped and is_as_large and part or whole)
						before.close()
						done(nil)
					end)
				end
				-- The name of a copy: that of the file, what was done to it, and the ending of what it became. If it's taken, the folder adds a number.
				local function new_name(is_png, is_other)
					--: is(is_png, Boolean); is(is_other, Boolean)
					local stem, ending = around.thing.name:match("^(.+)%.([^.]+)$")
					local done = #shapes > 0 and " edited" or is_cropped() and " cropped" or ""
					return (stem or around.thing.name) .. done .. (is_png and ".png" or is_other and ".jpg" or ending and "." .. ending or "")
				end
				--: is_function(new_name, { Boolean, Boolean }, { String })
				-- Writes new content to the file, and updates the visible part and the undo steps.
				local function write(to, new_part, new_shapes, done)
					--: is(to, String); is(new_part, pictures.Part); is(new_shapes, List(drawings.Shape))
					--: is(done, Function({ Optional(String) }, {}))
					around.replace(to, function(result)
						if result.is ~= "done" then return done(results.why(result)) end
						o.opener.of_content(to, function(new)
							if not new then return done("Can't read the picture.") end
							local before = picture
							picture, whole = new, { x = 0, y = 0, width = new.width, height = new.height }
							shapes = new_shapes
							look_at(new_part)
							before.close()
							around.note()
							done(nil)
						end)
					end)
				end
				--: is_function(write, { String, pictures.Part, List(drawings.Shape), Function({ Optional(String) }, {}) }, {})
				local function replace(old, new, old_part, old_shapes)
					--: is(old, String); is(new, String); is(old_part, pictures.Part); is(old_shapes, List(drawings.Shape))
					local new_part = { x = 0, y = 0, width = old_part.width, height = old_part.height } --: is(new_part, pictures.Part)
					-- Move the original to the trash first, so that it can always be restored.
					around.put_in_trash(old, function(why)
						if why then return around.say("Not saved, because the original can't be moved to the trash: " .. why) end
						write(new, new_part, {}, function(trouble)
							if trouble then return around.say("Not saved: " .. trouble) end
							around.say("Saved. The original is in the trash.")
							around.did({ text = "save", back = function(done) write(old, old_part, old_shapes, done) end, forth = function(done) write(new, new_part, {}, done) end })
						end)
					end)
				end
				--: is_function(replace, { String, String, pictures.Part, List(drawings.Shape) }, {})
				-- The same if the new content is on the computer of the file.
				local function replace_there(put, old_part, old_shapes)
					--: is(put, Replace); is(old_part, pictures.Part); is(old_shapes, List(drawings.Shape))
					local new_part = { x = 0, y = 0, width = old_part.width, height = old_part.height } --: is(new_part, pictures.Part)
					local before, after, said = nil, nil, "" --: is(before, Optional(Replace)); is(after, Optional(Replace))
					local function run(one, new, new_shapes, done)
						--: is(one, Optional(Replace)); is(new, pictures.Part); is(new_shapes, List(drawings.Shape)); is(done, Function({ Optional(Replace), Optional(String) }, {}))
						if not one then return done(nil, "The other version isn't there anymore.") end
						next_part = new
						one(function(other, why)
							if not other then
								next_part = nil
								return done(nil, why)
							end
							shapes = new_shapes
							look_again(true, function(trouble)
								around.note()
								said = why
								done(other, trouble)
							end)
						end)
					end
					--: is_function(run, { Optional(Replace), pictures.Part, List(drawings.Shape), Function({ Optional(Replace), Optional(String) }, {}) }, {})
					run(put, new_part, {}, function(other, why)
						if not other then return around.say("Not saved: " .. (why or "")) end
						before = other
						around.say(why or said ~= "" and "Saved. " .. said or "Saved.")
						around.did({ text = "save", back = function(done) run(before, old_part, old_shapes, function(again_, trouble)
							after = again_
							done(trouble)
						end) end, forth = function(done) run(after, new_part, {}, function(again_, trouble)
							before = again_
							done(trouble)
						end) end })
					end)
				end
				--: is_function(replace_there, { Replace, pictures.Part, List(drawings.Shape) }, {})
				local function save()
					local old, old_part, old_shapes, its = picture.content, part, shapes, picture
					around.say("Saving…")
					picture.crop(part, nil, shapes, function(new)
						if not new then return around.say("Can't read the picture.") end
						local lost, confirm, content, there = new.lost, around.confirm, new.content, new.replace
						-- It may have been closed or changed meanwhile, or while the question was open.
						local function has_changed()
							if not is_closed and picture == its and part == old_part and shapes == old_shapes then return false end
							around.say("Not saved, because the picture has changed. Try again.")
							return true
						end
						--: is_function(has_changed, {}, { Boolean })
						local function go()
							if has_changed() then return end
							if there then replace_there(there, old_part, old_shapes) elseif type(content) == "string" then replace(old, content, old_part, old_shapes) end
						end
						if not lost then return go() end
						if not confirm then return around.say("Not saved, because some data would be lost. " .. lost) end
						confirm({ question = "Replace “" .. around.thing.name .. "”?", about = lost:gsub(",\n", ", ") .. "\nThe original will be moved to the trash.", yes = "Replace", run = function()
							go()
						end })
					end)
				end
				-- What is left out, as marks over the picture.
				local function left_out()
					local area, out = plane:area(), {} --: is(out, List(planes.Mark))
					if not is_cropping or not area then return out end
					local function add(key, x, y, w, h)
						--: is(key, String); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
						if w > 0 and h > 0 then out[#out + 1] = { key = key, x = x, y = y, w = w, h = h } end
					end
					local right, bottom = area.x + area.w, area.y + area.h
					add("above", 0, 0, whole.width, area.y)
					add("left", 0, area.y, area.x, area.h)
					add("right", right, area.y, whole.width - right, area.h)
					add("below", 0, bottom, whole.width, whole.height - bottom)
					return out
				end
				--: is_function(left_out, {}, { List(planes.Mark) })
				local function behind() return around.seen("picture", around.thing).behind end
				--: is_function(behind, {}, { String })
				local crops = { id = "crop", stays = true, says = "", begin = function() end, finish = function()
					is_cropping = false
					plane:leave()
					look_at(part)
					plane:fit("all")
				end, give_up = function() return false end } --: is(crops, way.Tool)
				crops.begin = function()
					-- On another computer, the grid is only known some time after the picture was opened.
					crops.says = "Drag over the part to keep" .. (picture.grid and ". Hold Ctrl to avoid encoding it again" or "")
					is_cropping = true
					look_at(part)
					plane:fit("all")
				end
				local tools, ask, draw = { crops }, around.ask_text, o.draw --: is(tools, List(way.Tool))
				local drawing = draw and draw({ plane = plane, origin = function()
					local now = visible()
					return now.x, now.y
				end, shapes = function() return shapes end, edit = function(edit, text)
					put(edit)
					around.did(change_of(text, part, part, edit))
				end, size = drawings.size_for(whole.width, whole.height), say = around.say, ask = function(label, text, area, got)
					local scale = plane:shows()
					if ask then ask(label, text, area and { x = plane.left + area.x * scale, y = plane.top + area.y * scale, w = area.w * scale, h = area.h * scale } or nil, got) end
				end, pick_color = around.pick_color, saved = attempt(function() return values.fields(around.saved).drawing end) }) or nil --: is(drawing, Optional(drawings.Drawing))
				for _, one in ipairs(drawing and drawing.tools or {}) do tools[#tools + 1] = one end
				local function is_drawing() return drawing ~= nil and drawing.is_drawing() end
				--: is_function(is_drawing, {}, { Boolean })
				look_at(part)
				told({ about = function()
						noted:read("")
						return ("%d × %d"):format(part.width, part.height)
					end, page = function()
						noted:read("")
						local now = visible()
						return placed.page(now.width, now.height, behind(), left_out(), drawing and (#shapes > 0 or is_drawing()) and drawing.over(now.width, now.height) or nil)
					end, size = function(w, h)
						noted:read("")
						local now = visible()
						return placed.size(now.width, now.height, whole.width, whole.height, w, h)
					end, zoom = placed.zoom, close = function(done)
						token, is_closed = token + 1, true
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
						return is_changed()
					end, choosers = drawing and drawing.choosers or nil, shape = function()
						noted:read("")
						local now = visible()
						return placed.shape(now.width, now.height)
					end, given = function()
						if not is_changed() then return nil end
						-- Few programs can paste anything but PNG.
						return { name = new_name(true, false), type = "image/png", write = function(give)
							picture.crop(part, "png", shapes, function(new)
								if new and new.read then return new.read(give) end
								local content = new and new.content
								give(type(content) == "string" and content or nil)
							end)
						end }
					end, out = function()
						local kept_part, steps = part, {}
						--: is(steps, List(Json))
						if kept_part.width ~= whole.width or kept_part.height ~= whole.height then steps[1] = part_json(kept_part) end
						local fields = { steps = { is = "list", items = steps }, of_width = whole.width, of_height = whole.height } --: is(fields, Map(String, Json))
						if #shapes > 0 then fields.shapes = drawings.list_json(shapes) end
						if drawing then fields.drawing = drawing.out() end
						return { is = "object", fields = fields }
					end, large = function()
						noted:read("")
						return showing and showing.large
					end, pictures = function(name)
						local colors = around.seen("picture", around.thing).checkers
						return name == seens.CHECKERS and o.checkers(colors.one, colors.other) or nil
					end, behind = behind, is_shaped = function()
						noted:read("")
						-- While cropping, the whole picture has to be visible, including the corners.
						if is_cropping or is_drawing() then return true end
						if not picture.has_alpha or behind() ~= "nothing" then return false end
						-- Many files declare alpha but are completely opaque.
						local small = around.small(around.thing)
						return not small or small.is_shaped ~= false
					end, takes = function(w, h)
						noted:read("")
						local all = showing and showing.solid
						if is_cropping or is_drawing() or not picture.has_alpha or behind() ~= "nothing" then return nil end
						-- Animated pictures use the union of all frames.
						if not all then return {} end
						local x, y, scale = plane.left, plane.top, plane:shows()
						local boxes, says = drawing and drawing.boxes() or {}, solid_number
						for _, one in ipairs(boxes) do says = says .. " " .. one.x .. " " .. one.y .. " " .. one.w .. " " .. one.h end
						return { says = says .. (all.is_known() and " known " or " ") .. x .. " " .. y .. " " .. scale .. " " .. w .. " " .. h, rects = function()
							local out = all.rects(x, y, scale, NEAR, w, h)
							if not out or #boxes == 0 then return out end
							local with = {} --: is(with, List(popups.Rect))
							for i, one in ipairs(out) do with[i] = one end
							for _, one in ipairs(boxes) do with[#with + 1] = { x = x + one.x * scale - NEAR, y = y + one.y * scale - NEAR, w = one.w * scale + 2 * NEAR, h = one.h * scale + 2 * NEAR } end
							return with
						end }
					end,
					actions = function()
						local without, rest = picture.without, {} --: is(rest, List(invoking.Action))
						-- The file's own format comes last, as a copy in another one is what is asked for more often.
						local png = { value = "png", label = "PNG", note = "Exact" } --: is(png, invoking.Choice)
						local jpeg = { value = "jpeg", label = "JPEG", note = picture.has_alpha and "Smaller, not exact. Transparent areas become white" or "Smaller, not exact" } --: is(jpeg, invoking.Choice)
						local formats = picture.is_png and { jpeg, png } or { png, jpeg } --: is(formats, List(invoking.Choice))
						rest[1] = { id = "save_copy_as", needs = { { name = "format", wants = "picture format", choices = formats } }, run = function(given, context)
							local format = given.format == "png" and "png" or given.format == "jpeg" and "jpeg" or nil
							if not format then
								around.say("Not saved: a copy can be a PNG or a JPEG.")
								return context.finish()
							end
							-- Encoding a large picture takes a few seconds.
							around.say("Saving a copy…")
							picture.crop(part, format, shapes, function(new)
								if new then around.add(new_name(new.is_png, true), new.content, new.lost) else around.say("Can't read the picture.") end
								context.finish()
							end)
						end }
						if without then rest[#rest + 1] = { id = "save_without_metadata", needs = {}, run = function(_, context)
							without(is_cropped() and part or nil, shapes, function(new, is_png, said)
								local stem, ending = around.thing.name:match("^(.+)%.([^.]+)$")
								if new then around.add((stem or around.thing.name) .. " without metadata" .. (is_png and ".png" or ending and "." .. ending or ""), new, said) else around.say(said) end
								context.finish()
							end)
						end } end
						if not is_changed() then return rest end
						local out = { { id = "discard", needs = {}, run = function(_, context)
							discard()
							context.finish()
						end }, { id = "save_copy", needs = {}, run = function(_, context)
							-- Encoding a large picture takes a few seconds.
							around.say("Saving a copy…")
							picture.crop(part, nil, shapes, function(new)
								if new then around.add(new_name(new.is_png, false), new.content, new.lost) else around.say("Can't read the picture.") end
								context.finish()
							end)
						end } } --: is(out, List(invoking.Action))
						for _, one in ipairs(rest) do out[#out + 1] = one end
						if picture.can_save() then out[#out + 1] = { id = "save", needs = {}, run = function(_, context)
							save()
							context.finish()
						end } end
						return out
					end, tools = tools, again = again, looked = function() look_again(false, way.nothing) end, reload = function(done) look_again(true, done) end })
		end)
	end
	local own = { id = "picture", shows = "files.file.File", open = open, small = o.opener.small } --: is(own, way.Way)
	return own
end
