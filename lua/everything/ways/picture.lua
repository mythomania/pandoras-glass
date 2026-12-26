-- Shows a picture. Edits are kept as steps over the original, so they can still be changed later. So far, the only kind is cropping. The file isn't changed until the user saves. Copying or dragging the picture to another program
-- provides the edited version.
--
--   picture({ checkers, opener }) -> a Way. checkers(one, other) -> a picture of 2 by 2 squares in these colors
--   Opener: first(around, told): the picture in the file, or nil if it isn't one. of_content(content, told): the picture for this file content, or nil. small: as in Way
--   Opened: content: of the file. is_png: whether it's a PNG without animation. can_save(part): whether that part can be saved in the format of the file without encoding it with loss. close(): the picture is no longer shown
--     grid: where the edges of an area can be so that it can be saved like this; nil: anywhere
--     show(part or nil, timers, told) -> Showing: that part, or the whole picture. told(): `solid` is available now
--     again(around, is_anew, hear): checks the file again. is_anew: reopens it even if it's unchanged
--     crop(part, is_png, give): give(new): the part as a file, or nil. is_png: it has to be a PNG; otherwise it's one unless can_save. new: bytes, is_png; lost: a message about what the file has and this one doesn't, or nil
--     without(part or nil, give): that part, or the whole picture, without metadata. give(content, is_png, said): as in picture.metadata.removing; nil: not supported
--   Again: opened: the new picture. gone: why the file can't be read. why: why it can be read but not shown. All nil: the picture is unchanged
--   Showing: solid: picture.solid, for an animated picture with transparency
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
--: New = { bytes = String, is_png = Boolean, lost = Optional(String) }
--: Opened = { width = Number, height = Number, count = Number, has_alpha = Boolean, content = String, is_png = Boolean, grid = Optional(planes.Grid), can_save = Function({ Part }, { Boolean }), show = Function({ Optional(Part), timers.Timers, Function({}, {}) }, { Showing }), again = Function({ way.Around, Boolean, Function({ Again }, {}) }, {}), crop = Function({ Part, Boolean, Function({ Optional(New) }, {}) }, {}), without = Optional(Function({ Optional(Part), Function({ Optional(String), Boolean, String }, {}) }, {})), close = Function({}, {}) }
--: Opener = { first = Function({ way.Around, Function({ Optional(Opened) }, {}) }, {}), of_content = Function({ String, Function({ Optional(Opened) }, {}) }, {}), small = Optional(Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(way.Small) }, {}) }, {})) }
--: Options = { checkers = Function({ Number, Number }, { paints.Image }), opener = Opener }

-- The minimum size of a window, so that it can still be grabbed, and the maximum size if the screen size is unknown (logical pixels). INSET: the part of each side that is outside of the initial crop area, so that all
-- of its edges can be grabbed.
local LEAST, USUAL_W, USUAL_H, INSET = 24, 1200, 800, 1 / 8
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
				--: is(part, pictures.Part); is(showing, Optional(Showing)); is(is_cropping, Boolean)
				local solid_number, is_closed = 0, false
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
				-- A change that isn't saved to the file.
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
						look_at((was_cropped or is_cropping) and is_as_large and part or whole)
						before.close()
						done(nil)
					end)
				end
				local function cropped_name(is_png)
					--: is(is_png, Boolean)
					local stem, ending = around.thing.name:match("^(.+)%.([^.]+)$")
					return (stem or around.thing.name) .. " cropped" .. (is_png and ".png" or ending and "." .. ending or "")
				end
				--: is_function(cropped_name, { Boolean }, { String })
				-- Writes new content to the file, and updates the visible part and the undo steps.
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
				local function replace(old, new, old_part)
					--: is(old, String); is(new, String); is(old_part, pictures.Part)
					local new_part = { x = 0, y = 0, width = old_part.width, height = old_part.height } --: is(new_part, pictures.Part)
					-- Move the original to the trash first, so that it can always be restored.
					around.put_in_trash(old, function(why)
						if why then return around.say("Not saved, because the original can't be moved to the trash: " .. why) end
						write(new, new_part, function(trouble)
							if trouble then return around.say("Not saved: " .. trouble) end
							around.say("Saved. The original is in the trash.")
							around.did({ text = "save", back = function(done) write(old, old_part, done) end, forth = function(done) write(new, new_part, done) end })
						end)
					end)
				end
				--: is_function(replace, { String, String, pictures.Part }, {})
				local function save()
					local old, old_part, its = picture.content, part, picture
					picture.crop(part, false, function(new)
						if not new then return around.say("Can't read the picture.") end
						if new.is_png ~= its.is_png then return around.say("Not saved, because the file is damaged. You can save a copy instead.") end
						local lost, confirm = new.lost, around.confirm
						if not lost then return replace(old, new.bytes, old_part) end
						if not confirm then return around.say("Not saved, because some data would be lost. " .. lost) end
						confirm({ question = "Replace “" .. around.thing.name .. "”?", about = lost:gsub(",\n", ", ") .. "\nThe original will be moved to the trash.", yes = "Replace", run = function()
							-- It may have been closed or changed while the question was open.
							if is_closed or picture ~= its or part ~= old_part then return around.say("Not saved, because the picture has changed. Try again.") end
							replace(old, new.bytes, old_part)
						end })
					end)
				end
				local function whole_or_inset()
					if is_cropped() then return { x = part.x, y = part.y, w = part.width, h = part.height } end
					local x, y, grid = math.floor(whole.width * INSET), math.floor(whole.height * INSET), picture.grid
					local area = { x = x, y = y, w = whole.width - 2 * x, h = whole.height - 2 * y } --: is(area, planes.Area)
					return grid and planes.on_grid(area, grid, whole.width, whole.height) or area
				end
				--: is_function(whole_or_inset, {}, { planes.Area })
				-- moved: whether the area has changed since cropping began. before: the part before cropping.
				local begun, before_crop = nil, part --: is(begun, Optional(planes.Area)); is(before_crop, pictures.Part)
				local function is_moved()
					local area, first = plane:area(), begun
					return is_cropping and area ~= nil and first ~= nil and (area.x ~= first.x or area.y ~= first.y or area.w ~= first.w or area.h ~= first.h)
				end
				--: is_function(is_moved, {}, { Boolean })
				local function ask_area()
					local area = whole_or_inset()
					begun = area
					plane:give(function() end, area, picture.grid)
				end
				local function behind()
					local wanted = around.seen("picture", around.thing).behind
					-- The edges of the crop area have to be visible.
					return is_cropping and picture.has_alpha and wanted == "nothing" and "checkerboard" or wanted
				end
				--: is_function(behind, {}, { String })
				local crops = { id = "crop", says = picture.grid and "Drag the edges to crop. Hold Ctrl for exact edges, saved as PNG" or "Drag the edges to crop", begin = function()
					before_crop = part
					ask_area()
					is_cropping = true
					-- Show the whole picture, including parts that were cropped off earlier.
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
					if first then plane:give(function() end, first, picture.grid) end
					return true
				end } --: is(crops, way.Tool)
				look_at(part)
				told({ page = function()
						noted:read("")
						return { title = around.thing.name, look = around.seen("picture", around.thing).picture(behind()), top = {}, main = { kind = "plane", key = "picture", label = around.thing.name, w = part.width, h = part.height, picture = "picture", plane = plane } }
					end, size = function(w, h)
						noted:read("")
						-- Keep the scale that it had within the whole picture.
						local scale = math.min(1, (w or USUAL_W) / whole.width, (h or USUAL_H) / whole.height)
						return math.max(LEAST, math.floor(part.width * scale + 0.5)), math.max(LEAST, math.floor(part.height * scale + 0.5))
					end, zoom = function(by) if by then plane:by(by) else plane:be_original() end end, close = function(done)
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
						return is_cropping and (before_crop.width ~= whole.width or before_crop.height ~= whole.height) or not is_cropping and is_cropped()
					end, shape = function()
						noted:read("")
						-- If only a part of it is visible, the window can have any aspect ratio.
						if plane:is_part() then return nil end
						return part.width / part.height
					end, given = function()
						if not is_cropped() then return nil end
						-- Few programs can paste anything but PNG.
						return { name = cropped_name(true), type = "image/png", write = function(give) picture.crop(part, true, function(new) give(new and new.bytes) end) end }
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
						-- While cropping, the whole picture has to be visible, including the corners.
						if is_cropping then return true end
						if not picture.has_alpha or behind() ~= "nothing" then return false end
						-- Many files declare alpha but are completely opaque.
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
							picture.crop(part, false, function(new)
								if new then around.add(cropped_name(new.is_png), new.bytes, new.lost) else around.say("Can't read the picture.") end
								context.finish()
							end)
						end } } --: is(out, List(invoking.Action))
						for _, one in ipairs(rest) do out[#out + 1] = one end
						if picture.can_save(part) then out[#out + 1] = { id = "save", needs = {}, run = function(_, context)
							save()
							context.finish()
						end } end
						return out
					end, tools = { crops }, again = again, looked = function() look_again(false, way.nothing) end, reload = function(done) look_again(true, done) end })
		end)
	end
	local own = { id = "picture", shows = "files.file.File", open = open, small = o.opener.small } --: is(own, way.Way)
	return own
end
