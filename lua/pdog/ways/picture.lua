-- Shows an image. Edits are kept as steps over the original, so they can still be changed later. They are cropping, and what is drawn over it. The file isn't changed until the user saves. Copying or dragging the image to another app
-- provides the edited version.
--
--   picture({ checkers, opener, draw }) -> a Way. draw: what the tools for drawing over it need (drawings.on_picture): the colors that are offered, and boards.ids; nil: it can't be drawn on. checkers(one, other) -> an image of 2 by 2 squares in these colors
--   Opener: first(around, told): the image in the file, or nil if it isn't one. of_content(content, told): the image for this file content, or nil. small, keeps_small: as in Way. fill_behind: of pdog.on_plane
--   Opened: content: of the file. is_png: whether it's a PNG without animation. can_save(): whether an edited version can be saved in the format of the file. close(): the image is no longer shown
--     grid: where the edges of an area can be so that the file isn't encoded again when it's saved; nil: that makes no difference
--     show(part or nil, timers, told) -> Showing: that part, or the whole image. told(): `solid` is available now
--     fill(part or nil, shapes, mode, is_named_nine, timers) -> picture.filled's Filled: that part, or the whole image, with these shapes over it, for something that it fills
--     again(around, is_anew, hear): checks the file again. is_anew: reopens it even if it's unchanged
--     crop(part, as, shapes, give): give(new), or give(nil, why): the part as a file, with these items (drawings.drawing) over it. as: the format that it has to have, and its quality (pdog.picture_formats); nil: a JPEG stays one, and anything else becomes a PNG. new: content: of the file, or what writes it, if it's on another computer; read(told): then the content itself, or nil; is_png; lost: a message about what the file has and this one doesn't, or nil
--     without(part or nil, shapes, give): that part, or the whole image, without metadata. give(content, is_png, said), content: as in New: as in picture.metadata.removing; nil: not supported
--       replace: nil: the content is here. Otherwise it's on the computer of the file: puts it there, and what was there before into the trash. told(before, said): that back in its place, as another Replace, and what the user should know, or ""; told(nil, why)
--   Again: opened: the new image. gone: why the file can't be read. why: why it can be read but not shown. All nil: the image is unchanged
--   Showing: solid: picture.solid, for an animated image with transparency
local changes = require("things.changes")
local invoking = require("actions.invoking")
local picture_formats = require("pdog.picture_formats")
local places = require("actions.places")
local boards = require("boards.board")
local drawings = require("drawings.drawing")
local color_choosers = require("ui.color_chooser")
local drawn = require("boards.drawn")
local fillings = require("picture.filled")
local filling = require("ui.filling")
local json = require("web.json")
local layouts = require("text.layout")
local nine_patch = require("picture.nine_patch")
local paints = require("draw.paint")
local pictures = require("picture.picture")
local on_picture = require("drawings.on_picture")
local on_plane = require("pdog.on_plane")
local planes = require("ui.plane")
local popups = require("window.popup")
local results = require("results")
local seens = require("pdog.seen")
local shown = require("ui.shown")
local steps = require("picture.steps")
local timers = require("ui.timer")
local values = require("web.values")
local way = require("pdog.way")

--: local Json = json.Json
--: local Part = pictures.Part
--: Solid = { is_known = Function({}, { Boolean }), rects = Function({ Number, Number, Number, Number, Number, Number }, { Optional(List(popups.Rect)) }), rects_of = Function({ Function({ Number }, { Number }), Function({ Number }, { Number }), Number, Number, List(popups.Rect) }, { Optional(List(popups.Rect)) }) }
-- why(): why it can't be shown, or nil
--: Showing = { large = shown.Large, solid = Optional(Solid), why = Optional(Function({}, { Optional(String) })), stop = Function({}, {}) }
--: FilledWith = { picture = Opened, part = Part, shapes = List(boards.Item), is_mirrored = Boolean }
--: Again = { opened = Optional(Opened), gone = Optional(String), why = Optional(String) }
--: Replace = Function({ Function({ Optional(Replace), String }, {}) }, {})
--: New = { content = way.Content, read = Optional(Function({ Function({ Optional(String) }, {}) }, {})), is_png = Boolean, format = Optional(String), lost = Optional(String), replace = Optional(Replace) }
-- problem: what of the file isn't shown as it is meant, a sentence, or nil. shows_preview: it's only a small preview of the image, so `problem` stays in sight
--: Opened = { shows_preview = Optional(Boolean), problem = Optional(String), width = Number, height = Number, count = Number, has_alpha = Boolean, finest = Number, content = String, is_png = Boolean, grid = Optional(planes.Grid), can_save = Function({}, { Boolean }), formats = Function({}, { List(String) }), show = Function({ Optional(Part), timers.Timers, Function({}, {}) }, { Showing }), fill = Function({ Optional(Part), List(boards.Item), String, Boolean, timers.Timers }, { fillings.Filled }), again = Function({ way.Around, Boolean, Function({ Again }, {}) }, {}), crop = Function({ Part, Optional(picture_formats.How), List(boards.Item), Number, Function({ Optional(New), Optional(String) }, {}) }, {}), without = Optional(Function({ Optional(Part), List(boards.Item), Function({ Optional(way.Content), Boolean, String }, {}) }, {})), close = Function({}, {}) }
--: Opener = { keeps_small = Optional(Function({ String, String }, { Boolean })), fill_behind = on_plane.FillBehind, first = Function({ way.Around, Function({ Optional(Opened) }, {}) }, {}), of_content = Function({ String, Function({ Optional(Opened) }, {}) }, {}), small = Optional(Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}), way.SmallOf }, {})) }
--: extends(drawings.Tool, way.Tool)
--: extends(pictures.Part, steps.Part)
--: Draw = { palette = List(color_choosers.Named), new_id = Function({}, { String }) }
--: Options = { checkers = Function({ Number, Number }, { paints.Image }), opener = Opener, draw = Optional(Draw) }

local DRAGS = { "select area", "pan view" } --: is(DRAGS, List(String))
-- How far from an edge a press still grabs it (logical pixels).
local NEAR = 4

-- Converts the visible part of a picture to JSON and back.
local function part_json(part)
	--: is(part, pictures.Part)
	--: returns(Json)
	return { is = "object", fields = { x = part.x, y = part.y, width = part.width, height = part.height } }
end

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
					--: returns(pictures.Part)
					local part = attempt(function()
						local f = values.fields(value)
						local x, y, w, h = math.floor(values.number(f.x)), math.floor(values.number(f.y)), math.floor(values.number(f.width)), math.floor(values.number(f.height))
						if x < 0 or y < 0 or w < 1 or h < 1 or x + w > whole.width or y + h > whole.height then return whole end
						local out = { x = x, y = y, width = w, height = h } --: is(out, pictures.Part)
						return out
					end)
					return part or whole
				end
				local function step_of(value)
					--: is(value, Optional(Json))
					--: returns(Optional(Json))
					local step = attempt(function()
						local f = values.fields(value)
						-- The file has a different picture now.
						if values.number(f.of_width) ~= whole.width or values.number(f.of_height) ~= whole.height then return nil end
						return values.items(f.steps)[1]
					end)
					-- Earlier versions of the program stored the part directly.
					return step == nil and value or step
				end
				local part, showing, is_cropping = part_of(step_of(around.saved)), nil, false
				-- Without the size of the interface: a picture has its own.
				local function style(size)
					--: is(size, Number)
					--: returns(layouts.Wanted)
					return { fonts = around.person.style(16).fonts, size = size }
				end
				local painter = drawn.new(style, around.now_ms)
				local function measure(text, size) return painter.measure(text, size) end
				--: is(measure, drawings.Measure)
				-- What is drawn over it (drawings.drawing).
				local shapes = attempt(function()
					local f = values.fields(around.saved)
					return f.items and drawings.items_of(f.items) or drawings.of_shapes(f.shapes, measure)
				end) or {} --: is(shapes, List(boards.Item))
				local crop_to = nil --: is(crop_to, Optional(Function({ planes.Area }, {})))
				--: is(part, pictures.Part); is(showing, Optional(Showing)); is(is_cropping, Boolean)
				local solid_number, is_closed = 0, false
				local placed = on_plane.new(around, "picture", o.opener.fill_behind)
				local plane = placed.plane
				local function is_cropped()
					--: returns(Boolean)
					return part.width ~= whole.width or part.height ~= whole.height
				end
				local function is_changed()
					--: returns(Boolean)
					return is_cropped() or #shapes > 0
				end
				-- While cropping, the whole picture is visible, and `part` is what will be left.
				local function visible()
					--: returns(pictures.Part)
					return is_cropping and whole or part
				end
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
				-- Gives the edits that undo these.
				local function put(edits)
					--: is(edits, List(boards.Edit))
					--: returns(List(boards.Edit))
					local out = boards.change(drawings.board(shapes), edits)
					shapes = out.board.items
					noted:wrote("")
					around.note()
					return out.back
				end
				-- A change that isn't saved to the file: of the visible part, of the drawing, or of both.
				local function change_of(text, before, new, edit)
					--: is(text, String); is(before, pictures.Part); is(new, pictures.Part); is(edit, Optional(drawings.Change))
					--: returns(way.Change)
					local function go(to, change, done)
						--: is(to, pictures.Part); is(change, Optional(List(boards.Edit))); is(done, Function({ Optional(String) }, {}))
						if change then put(change) end
						if to.x ~= part.x or to.y ~= part.y or to.width ~= part.width or to.height ~= part.height then show(to) end
						done(nil)
					end
					return { text = text, kept = function()
						local fields = { text = text, before = part_json(before), after = part_json(new) } --: is(fields, Map(String, Json))
						if edit then fields.edits = { is = "object", fields = { forth = drawings.edits_json(edit.forth), back = drawings.edits_json(edit.back) } } end
						return { is = "object", fields = fields }
					end, back = function(done) go(before, edit and edit.back, done) end, forth = function(done) go(new, edit and edit.forth, done) end }
				end
				local function crop(new)
					--: is(new, pictures.Part)
					local before = part
					if new.x == before.x and new.y == before.y and new.width == before.width and new.height == before.height then return end
					show(new)
					around.did(change_of(is_cropped() and "crop" or "remove crop", before, new, nil))
				end
				-- The file as it is.
				-- The window goes on with another file, which has all that was drawn and cropped here.
				local is_taken = false
				local function discard()
					local before, gone = part, {} --: is(gone, List(boards.Edit))
					for _, one in ipairs(shapes) do gone[#gone + 1] = { is = "remove", id = one.id } end
					local edit = nil --: is(edit, Optional(drawings.Change))
					if #gone > 0 then edit = { forth = gone, back = put(gone) } end
					if is_cropped() then show(whole) end
					around.did(change_of(#gone == 0 and "remove crop" or "discard changes", before, whole, edit))
				end
				crop_to = function(area) crop({ x = area.x, y = area.y, width = area.w, height = area.h }) end
				local function again(data)
					--: is(data, Json)
					--: returns(way.Change)
					local f = values.fields(data)
					local edit, own = f.edit, nil --: is(own, Optional(drawings.Change))
					if f.edits then
						local both = values.fields(f.edits)
						own = { forth = drawings.edits_of(both.forth), back = drawings.edits_of(both.back) }
					elseif edit then own = drawings.of_change(edit, measure) end
					return change_of(values.text(f.text), part_of(f.before), part_of(f.after), own)
				end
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
				-- A copy of a picture without pixels, such as an SVG, is as large as it's shown.
				local function enlargement()
					--: returns(Number)
					return steps.enlargement(picture.finest, plane:shows(), part, whole.width, whole.height)
				end
				local function copy_size()
					--: returns(Optional(String))
					if picture.finest >= 0 then return nil end
					local by = enlargement()
					return ("%d × %d"):format(math.floor(part.width * by + 0.5), math.floor(part.height * by + 0.5))
				end
				-- The name of a copy: that of the file, what was done to it, and the ending of what it became. If it's taken, the folder adds a number.
				local function new_name(new_ending)
					--: is(new_ending, Optional(String))
					--: returns(String)
					local stem, ending = around.thing.name:match("^(.+)%.([^.]+)$")
					local done = #shapes > 0 and " edited" or is_cropped() and " cropped" or ""
					new_ending = new_ending or ending
					return (stem or around.thing.name) .. done .. (new_ending and "." .. new_ending or "")
				end
				-- Writes new content to the file, and updates the visible part and the undo steps.
				local function write(to, new_part, new_shapes, done)
					--: is(to, String); is(new_part, pictures.Part); is(new_shapes, List(boards.Item))
					--: is(done, Function({ Optional(String) }, {}))
					--: returns()
					around.replace(to, function(result)
						if result.is ~= "done" then return done(results.why(result)) end
						o.opener.of_content(to, function(new)
							if not new then return done("Can't read the image.") end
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
				local function replace(old, new, old_part, old_shapes)
					--: is(old, String); is(new, String); is(old_part, pictures.Part); is(old_shapes, List(boards.Item))
					--: returns()
					local new_part = { x = 0, y = 0, width = old_part.width, height = old_part.height } --: is(new_part, pictures.Part)
					-- Move the original to the trash first, so that it can always be restored.
					around.put_in_trash(old, function(why)
						if why then return around.say("Not saved. Can't move the original to the trash: " .. why) end
						write(new, new_part, {}, function(trouble)
							if trouble then return around.say("Not saved: " .. trouble) end
							around.say("Saved. The original is in the trash.")
							around.did({ text = "save", back = function(done) write(old, old_part, old_shapes, done) end, forth = function(done) write(new, new_part, {}, done) end })
						end)
					end)
				end
				-- The same if the new content is on the computer of the file.
				local function replace_there(put, old_part, old_shapes)
					--: is(put, Replace); is(old_part, pictures.Part); is(old_shapes, List(boards.Item))
					--: returns()
					local new_part = { x = 0, y = 0, width = old_part.width, height = old_part.height } --: is(new_part, pictures.Part)
					local before, after, said = nil, nil, "" --: is(before, Optional(Replace)); is(after, Optional(Replace))
					local function run(one, new, new_shapes, done)
						--: is(one, Optional(Replace)); is(new, pictures.Part); is(new_shapes, List(boards.Item)); is(done, Function({ Optional(Replace), Optional(String) }, {}))
						--: returns()
						if not one then return done(nil, "The other version no longer exists.") end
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
				local function save()
					local old, old_part, old_shapes, its = picture.content, part, shapes, picture
					around.say("Saving…")
					picture.crop(part, nil, shapes, enlargement(), function(new)
						if not new then return around.say("Can't read the image.") end
						local lost, confirm, content, there = new.lost, around.confirm, new.content, new.replace
						-- It may have been closed or changed meanwhile, or while the question was open.
						local function has_changed()
							--: returns(Boolean)
							if not is_closed and picture == its and part == old_part and shapes == old_shapes then return false end
							around.say("Not saved: the image changed. Try again.")
							return true
						end
						local function go()
							if has_changed() then return end
							if there then replace_there(there, old_part, old_shapes) elseif type(content) == "string" then replace(old, content, old_part, old_shapes) end
						end
						if not lost then return go() end
						if not confirm then return around.say("Not saved: some data would be lost. " .. lost) end
						confirm({ question = "Replace “" .. around.thing.name .. "”?", about = lost:gsub(",\n", ", ") .. "\nThe original will be moved to the trash.", yes = "Replace", run = function()
							go()
						end })
					end)
				end
				-- What is left out, as marks over the picture.
				local function left_out()
					--: returns(List(planes.Mark))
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
				local function behind()
					--: returns(String)
					return around.tried_background() and "color" or around.seen("picture", around.thing).behind
				end
				local crops = { id = "crop", stays = true, says = "", begin = function() end, finish = function()
					is_cropping = false
					plane:leave()
					look_at(part)
					plane:fit("all")
				end, give_up = function() return false end } --: is(crops, way.Tool)
				crops.begin = function()
					-- On another computer, the grid is only known some time after the picture was opened.
					crops.says = "Drag to select the area to keep" .. (picture.grid and ". Hold Ctrl to crop without re-encoding" or "")
					is_cropping = true
					look_at(part)
					plane:fit("all")
				end
				local tools, ask, draw = { crops }, around.ask_text, o.draw --: is(tools, List(way.Tool))
				local drawing = draw and on_picture.new({ palette = draw.palette, new_id = draw.new_id, style = style, plane = plane, origin = function()
					local now = visible()
					return now.x, now.y
				end, items = function() return shapes end, edit = function(edits, text)
					around.did(change_of(text, part, part, { forth = edits, back = put(edits) }))
				end, drag_of = function(input) return around.drag_of(input, DRAGS) end, now_ms = around.now_ms, size = drawings.size_for(whole.width, whole.height), say = around.say, ask = function(label, text, area, got)
					local scale = plane:shows()
					if ask then ask(label, text, area and { x = plane.left + area.x * scale, y = plane.top + area.y * scale, w = area.w * scale, h = area.h * scale } or nil, got) end
				end, color_dialog = around.color_dialog, pick_color = around.pick_color, copy = around.copy, copied = around.copied, saved = attempt(function() return values.fields(around.saved).drawing end) }) or nil --: is(drawing, Optional(drawings.Drawing))
				for _, one in ipairs(drawing and drawing.tools or {}) do tools[#tools + 1] = one end
				local function is_drawing()
					--: returns(Boolean)
					return drawing ~= nil and drawing.is_drawing()
				end
				look_at(part)
				-- How it fills its window. While it's edited, all of it is seen as it is.
				local function mode()
					--: returns(String)
					noted:read("")
					return (is_cropping or is_drawing()) and "fit" or around.seen("picture", around.thing).picture_mode
				end
				local last_mode, is_settled = "fit", false
				local function settle(now)
					--: is(now, String)
					--: returns()
					if now == last_mode then return end
					last_mode = now
					local rest = now == "cover" and "cover" or now == "center" and "original" or "whole"
					plane:grows_with(now == "fit" and around.frame or nil)
					plane:rests(rest)
					-- The scale is kept that it had when the window was open last.
					if now == "fit" then
						plane:fit("all")
						local seen_now = visible()
						-- While it's edited, that's only for now.
						if not is_cropping and not is_drawing() then placed.hug(seen_now.width, seen_now.height) end
					elseif is_settled or plane.fits and plane.fits ~= rest then plane:fit(rest) end
				end
				-- filled: what is seen. coming: what takes its place once it's there.
				local filled, coming, filled_with = nil, nil, nil --: is(filled, Optional(fillings.Filled)); is(coming, Optional(fillings.Filled)); is(filled_with, Optional(FilledWith))
				local function empty()
					local last, next_one = filled, coming
					if last then last.stop() end
					if next_one then next_one.stop() end
					filled, coming, filled_with = nil, nil, nil
				end
				local function fill(now)
					--: is(now, String)
					--: returns(Optional(fillings.Filled))
					local is_mirrored, last = now == "mirrored_tile", filled_with
					-- The file of the one before is closed, so its animation can't go on. It's seen until the new one is there.
					if last and last.picture ~= picture and filled then filled.stop() end
					if not last or last.picture ~= picture or last.part ~= part or last.shapes ~= shapes or last.is_mirrored ~= is_mirrored then
						filled_with = { picture = picture, part = part, shapes = shapes, is_mirrored = is_mirrored }
						local new = picture.fill(is_cropped() and part or nil, shapes, now, not is_changed() and nine_patch.is_named(around.thing.name), kept:timers())
						if coming then coming.stop() end
						coming = new
					end
					local new = coming
					if new and (new.image() or not filled) then
						if filled then filled.stop() end
						filled, coming = new, nil
					end
					return filled
				end
				told({ about = function()
						noted:read("")
						return ("%d × %d"):format(part.width, part.height)
					end, page = function()
						noted:read("")
						local now, how = visible(), mode()
						settle(how)
						is_settled = true
						if how ~= "fit" and how ~= "cover" and how ~= "center" then
							local of = fill(how)
							if of then return placed.page(now.width, now.height, behind(), nil, nil, { of = of, mode = how, insets = around.seen("picture", around.thing).insets }) end
						else empty() end
						return placed.page(now.width, now.height, behind(), left_out(), drawing and (#shapes > 0 or is_drawing()) and drawing.over(now.width, now.height) or nil)
					end, size = function(w, h)
						noted:read("")
						local now = visible()
						return placed.size(now.width, now.height, whole.width, whole.height, w, h)
					end, zoom = placed.zoom, close = function(done)
						token, is_closed = token + 1, true
						local last = showing
						if last then last.stop() end
						empty()
						placed.close()
						picture.close()
						done()
					end, says = function()
						noted:read("")
						noted:read("says")
						local large = showing and showing.large
						if large then large.changes:read("") end
						local why = showing and showing.why and showing.why() or nil
						return gone or why and "Can't show the image: " .. why .. "." or nil
					end, notes = function()
						noted:read("")
						return picture.problem, picture.shows_preview == true
					end, unsaved = function()
						noted:read("")
						return is_changed() or around.is_draft
					end, choosers = drawing and drawing.choosers or nil, hold = drawing and drawing.hold or nil, shape = function()
						noted:read("")
						local now = visible()
						if mode() ~= "fit" then return nil end
						return placed.shape(now.width, now.height)
					end, begins_editing = around.is_draft, given = function()
						-- A draft isn't a file that another program could be pointed to.
						if not is_changed() and not around.is_draft then return nil end
						-- Few programs can paste anything but PNG.
						return { name = new_name("png"), type = "image/png", write = function(give)
							picture.crop(part, { format = "png" }, shapes, enlargement(), function(new)
								if new and new.read then return new.read(give) end
								local content = new and new.content
								give(type(content) == "string" and content or nil)
							end)
						end }
					end, out = function()
						local kept_part, steps = part, {}
						--: is(steps, List(Json))
						if not is_taken and (kept_part.width ~= whole.width or kept_part.height ~= whole.height) then steps[1] = part_json(kept_part) end
						local fields = { steps = { is = "list", items = steps }, of_width = whole.width, of_height = whole.height } --: is(fields, Map(String, Json))
						if #shapes > 0 and not is_taken then fields.items = drawings.items_json(shapes) end
						if drawing then fields.drawing = drawing.out() end
						return { is = "object", fields = fields }
					end, large = function()
						noted:read("")
						return showing and showing.large
					end, pictures = function(name)
						local colors = around.seen("picture", around.thing).checkers
						if name == seens.CHECKERS then return o.checkers(colors.one, colors.other) end
						return placed.pictures(name)
					end, behind = behind, mode = function()
						if is_cropping or is_drawing() then return nil end
						return mode()
					end, is_shaped = function()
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
						local boxes, says = {}, solid_number --: is(boxes, List(popups.Rect))
						for i, one in ipairs(drawing and drawing.boxes() or {}) do boxes[i] = { x = one.x, y = one.y, w = one.w, h = one.h } end
						for _, one in ipairs(boxes) do says = says .. " " .. one.x .. " " .. one.y .. " " .. one.w .. " " .. one.h end
						local how, of = mode(), filled
						if how == "stretch" or filling.is_tiled(how) or filling.is_nine(how) then
							if not of then return nil end
							local edges = filling.is_nine(how) and filling.insets(around.seen("picture", around.thing).insets or of.insets, of.width, of.height) or { 0, 0, 0, 0 }
							local top, right, bottom, left = edges[1] or 0, edges[2] or 0, edges[3] or 0, edges[4] or 0
							says = ("%s%s %s %s %d %d %d %d %d %d"):format(says, all.is_known() and " known" or "", how, tostring(scale), w, h, top, right, bottom, left)
							return { says = says, rects = function()
								return all.rects_of(filling.along(how, of.width, w, scale, left, right, top + bottom > 0 and scale or 1), filling.along(how, of.height, h, scale, top, bottom, left + right > 0 and scale or 1), w, h, boxes)
							end }
						end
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
						-- Into a place that somebody chose: the name says the format, unless one was asked for before. moves: it's a draft that is this file from now on.
						-- While something is drawn, how wide its lines are: for the wheel, as in other programs that draw.
						local function with_sizes(list)
							--: is(list, List(invoking.Action))
							--: returns(List(invoking.Action))
							local now = drawing
							if not now or not now.is_drawing() then return list end
							list[#list + 1] = { id = "thicker", needs = {}, run = function(_, context)
								now.resize(1)
								context.finish()
							end }
							list[#list + 1] = { id = "thinner", needs = {}, run = function(_, context)
								now.resize(-1)
								context.finish()
							end }
							if now.is_selecting() then
								list[#list + 1] = { id = "duplicate_items", needs = {}, run = function(_, context)
									now.duplicate()
									context.finish()
								end }
								list[#list + 1] = { id = "select_all_items", needs = {}, run = function(_, context)
									now.select_all()
									context.finish()
								end }
								-- With nothing selected, their keys mean the picture.
								if now.is_selected() then
									list[#list + 1] = { id = "copy_items", needs = {}, run = function(_, context)
										now.clipboard.copy()
										context.finish()
									end }
									list[#list + 1] = { id = "cut_items", needs = {}, run = function(_, context)
										now.clipboard.cut()
										context.finish()
									end }
								end
								list[#list + 1] = { id = "paste_items", needs = {}, run = function(_, context)
									now.clipboard.paste()
									context.finish()
								end }
							end
							return list
						end
						local add_to, save_as = around.add_to, around.save_as
						local place = places.param(function(given)
							local how, name = picture_formats.read(given.format), around.thing.name
							local ending = how and picture_formats.ending(false, how.format)
							return ending and (name:match("^(.+)%.[^.]+$") or name) .. "." .. ending or name
						end)
						-- As steps.enlarged makes the part that is encoded.
						local function ask_how(how, hear)
							--: is(how, picture_formats.How); is(hear, Function({ picture_formats.How }, {}))
							--: returns()
							local ask, by = around.choose_dimensions, enlargement()
							if ask then ask(how, math.floor(part.width * by + 0.5), math.floor(part.height * by + 0.5), hear) end
						end
						local function save_to(given, finished, moves, resized)
							--: is(given, invoking.Args); is(finished, Function({}, {})); is(moves, Boolean); is(resized, Optional(picture_formats.How))
							--: returns()
							local folder, written = places.read(given.to)
							if not folder or not written then return finished() end
							local name = written
							local how = resized or picture_formats.read(given.format) or picture_formats.by_name(name, picture.formats())
							if not how then name, how = name .. ".png", picture_formats.read("png") end
							-- Encoding a large picture takes a few seconds.
							around.say("Saving…")
							picture.crop(part, how, shapes, enlargement(), function(new, why)
								if not new then
									around.say("Not saved: " .. (why or "the image can't be read") .. ".")
									return finished()
								end
								if moves and save_as then return save_as(name, new.content, folder, function(now) is_taken = now end, finished) end
								if add_to then add_to(name, new.content, folder, false, function() finished() end) else finished() end
							end)
						end
						-- A draft has no folder that a copy could go beside, and no file to save into: saving it asks for a place.
						if around.is_draft then
							local only = {} --: is(only, List(invoking.Action))
							if is_changed() then only[1] = { id = "discard", needs = {}, run = function(_, context)
								discard()
								context.finish()
							end } end
							if add_to and save_as then
								only[#only + 1] = { id = "save", needs = { place }, run = function(given, context) save_to(given, context.finish, true, nil) end }
								local needs = { picture_formats.need(picture.is_png, picture.has_alpha, picture.formats(), copy_size()), place } --: is(needs, List(invoking.Param))
								only[#only + 1] = { id = "convert", needs = needs, run = function(given, context) save_to(given, context.finish, false, nil) end }
								if around.choose_dimensions then only[#only + 1] = { id = "convert_resized", needs = needs, run = function(given, context)
									local how = picture_formats.read(given.format)
									if how then ask_how(how, function(resized) save_to(given, way.nothing, false, resized) end) else around.say("Not saved: unknown format.") end
									context.finish()
								end } end
							end
							return with_sizes(only)
						end
						local without, rest = picture.without, {} --: is(rest, List(invoking.Action))
						local function save_copy(how, finished)
							--: is(how, picture_formats.How); is(finished, Function({}, {}))
							--: returns()
							-- Encoding a large picture takes a few seconds, and more of them for a size.
							around.say("Saving a copy…")
							picture.crop(part, how, shapes, enlargement(), function(new, why)
								if new then around.add(new_name(picture_formats.ending(new.is_png, new.format or "jpeg")), new.content, new.lost) else around.say("Not saved: " .. (why or "the image can't be read") .. ".") end
								finished()
							end)
						end
						rest[1] = { id = "convert", needs = { picture_formats.need(picture.is_png, picture.has_alpha, picture.formats(), copy_size()) }, run = function(given, context)
							local how = picture_formats.read(given.format)
							if not how then
								around.say("Not saved: unknown format.")
								return context.finish()
							end
							save_copy(how, context.finish)
						end }
						if around.choose_dimensions then rest[#rest + 1] = { id = "convert_resized", needs = rest[1].needs, run = function(given, context)
							local how = picture_formats.read(given.format)
							if how then ask_how(how, function(resized) save_copy(resized, way.nothing) end) else around.say("Not saved: unknown format.") end
							context.finish()
						end } end
						if without then rest[#rest + 1] = { id = "save_without_metadata", needs = {}, run = function(_, context)
							without(is_cropped() and part or nil, shapes, function(new, is_png, said)
								local stem, ending = around.thing.name:match("^(.+)%.([^.]+)$")
								if new then around.add((stem or around.thing.name) .. " without metadata" .. (is_png and ".png" or ending and "." .. ending or ""), new, said) else around.say(said) end
								context.finish()
							end)
						end } end
						if save_as then rest[#rest + 1] = { id = "save_as", needs = { place }, run = function(given, context) save_to(given, context.finish, true, nil) end } end
						if not is_changed() then return with_sizes(rest) end
						local out = { { id = "discard", needs = {}, run = function(_, context)
							discard()
							context.finish()
						end } } --: is(out, List(invoking.Action))
						for _, one in ipairs(rest) do out[#out + 1] = one end
						if picture.can_save() then out[#out + 1] = { id = "save", needs = {}, run = function(_, context)
							save()
							context.finish()
						end } end
						return with_sizes(out)
					end, tools = tools, again = again, looked = function() look_again(false, way.nothing) end, reload = function(done) look_again(true, done) end })
		end)
	end
	local own = { id = "picture", shows = "files.file.File", open = open, small = o.opener.small, keeps_small = o.opener.keeps_small } --: is(own, way.Way)
	return own
end
