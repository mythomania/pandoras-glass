-- Shows a board: a drawing of Excalidraw or a JSON Canvas (docs/boards.md), and lets people change it (drawings.tools). Its text can be shown and edited instead.
--
--   ways.new({ text, opener, view_of, above }) -> a Way. above: as everything.board_files has it. text: that of everything.ways.text. view_of("board"): "board" or "text", as set by the user; nil: as a board
--   Opener: everything.opening_boards in windows, in_page.opening_boards in pages
--     read(around, format, text, told) -> a function that stops it. told(board), or told(nil, why). text: what to read, or nil for the file. It never takes the window's turn for long
--     pictures(told) -> { picture, close }: the pictures that are in a board, as boards.painting's Sources have them. told(): there's a new one
--     change(around, format, edits, told): told(the content of the file with these edits, those that don't fit), or told(nil, {}, why). It isn't written yet
--     new_id: boards.ids. palette: the colors that the tools offer
--     small: as Way's, with the format; nil: there are no previews
--     take: as drawings.clipboard has it
--
-- What isn't saved yet is kept as edits. They are applied to whatever is in the file, also if another program has changed it, and only what is in the file by then is written over.
-- A step of more than WRITTEN_AT_ONCE edits is written down a moment later, in slices: until then, what is kept (out()) is without it, unless the window closes.
--
-- The plane has no edge that anybody would reach: around what is on the board is as much space as that takes itself, and at least SPACE. What the plane fits into the window is only what is on it.
local boards = require("boards.board")
local board_carried = require("boards.board_carried")
local clipboards = require("drawings.clipboard")
local board_files = require("everything.board_files")
local carried = require("web.carried")
local changes = require("things.changes")
local display = require("draw.list")
local drawings = require("drawings.drawing")
local drawing_tools = require("drawings.tools")
local color_choosers = require("ui.color_chooser")
local drawn = require("boards.drawn")
local invoking = require("actions.invoking")
local json = require("web.json")
local painting = require("boards.painting")
local paints = require("draw.paint")
local planes = require("ui.plane")
local results = require("results")
local declared_settings = require("everything.declared_settings")
local seens = require("everything.seen")
local texts = require("unicode.texts")
local values = require("web.values")
local way = require("everything.way")
local weak = require("web.weak")

local M = {}

--: local Item = boards.Item
--: local Edit = boards.Edit
--: extends(drawings.Tool, way.Tool)
--: Pictures = { picture = Function({ String }, { Optional(paints.Image), String }), close = Function({}, {}) }
--: Opener = { read = Function({ way.Around, String, Optional(String), Function({ Optional(boards.Board), Optional(String) }, {}) }, { Function({}, {}) }), pictures = Function({ Function({}, {}) }, { Pictures }),
--:     change = Function({ way.Around, String, List(Edit), Function({ Optional(String), List(Edit), Optional(String) }, {}) }, {}), new_id = Function({}, { String }), palette = List(color_choosers.Named), small = Optional(Function({ String, String, Number, Function({ Optional(way.Small) }, {}) }, {})), take = Optional(clipboards.Take) }
--: Options = { text = way.Way, opener = Opener, view_of = Function({ String }, { Optional(String) }), above = Function({ String }, { Optional(String) }) }
-- The plane: x, y: the point of the board at its left upper corner. w, h: its size. inner: where on it everything is.
--: Frame = { x = Number, y = Number, w = Number, h = Number, inner = planes.Area }

local DRAGS = { "select area", "pan view" } --: is(DRAGS, List(String))
-- What is larger can't be undone after a restart, as it's written down at each step.
local MOST_KEPT = 2000
-- A step with more edits is written down in slices of SLICE_MS.
local WRITTEN_AT_ONCE, SLICE_MS = 500, 4
-- A JSON Canvas has neither shapes nor strokes. nil: all tools.
local TOOLS = { canvas = { "draw_select", "draw_arrow", "draw_text", "draw_erase" } } --: is(TOOLS, Map(String, List(String)))
-- Of Excalidraw: its black, its usual width of a line, and letters of 20 for that.
local INK, LINE, LETTERS = 0xff1e1e1e, 2, 10
local FORMATS = { excalidraw = "excalidraw", canvas = "canvas" } --: is(FORMATS, Map(String, String))
-- In units of the board: around everything, and beyond that.
local EDGE, SPACE = 40, 4000
-- While a large board is drawn for the first time.
local SHOWN_EACH_MS = 250
-- Logical pixels.
local LEAST_WIDE, LEAST_HIGH, WIDE, HIGH = 320, 240, 1200, 800

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local function format_of(name)
	--: is(name, String)
	return FORMATS[texts.fold(name:match("%.([^.]+)$") or "")]
end
--: is_function(format_of, { String }, { Optional(String) })

local kind = board_carried.Edit(carried.DATA)
-- Each edit as JSON, once: a step stays the same, and making 20,000 of them takes 180 ms.
local written = weak.create() --: is(written, weak.Weak(Edit, json.Json))
local function json_of_one(edit)
	--: is(edit, Edit)
	local known = written.get(edit)
	if known == nil then
		known = json.read(kind.write(edit, "")) or error("an edit can be read", 0)
		written.set(edit, known)
	end
	return known
end
--: is_function(json_of_one, { Edit }, { json.Json })
local function json_of(edits)
	--: is(edits, List(Edit))
	local out = {} --: is(out, List(json.Json))
	for i, one in ipairs(edits) do out[i] = json_of_one(one) end
	return { is = "list", items = out }
end
--: is_function(json_of, { List(Edit) }, { json.Json })
local function edits_of(value)
	--: is(value, Optional(json.Json))
	local out = {} --: is(out, List(Edit))
	for i, one in ipairs(values.items(value)) do out[i] = kind.read(one) end
	return out
end
--: is_function(edits_of, { Optional(json.Json) }, { List(Edit) })

local function frame_of(board)
	--: is(board, boards.Board)
	local box = painting.around(board) or { x = 0, y = 0, w = WIDE, h = HIGH } --: is(box, painting.Box)
	local left, top = floor(box.x) - EDGE, floor(box.y) - EDGE
	local w, h = ceil(box.x + box.w) + EDGE - left, ceil(box.y + box.h) + EDGE - top
	local space = max(SPACE, w, h)
	return { x = left - space, y = top - space, w = w + 2 * space, h = h + 2 * space, inner = { x = space, y = space, w = w, h = h } }
end
--: is_function(frame_of, { boards.Board }, { Frame })

local function is_dark(document)
	--: is(document, seens.Document)
	local ink = document.ink
	-- Letters that are lighter than the middle are on something dark.
	return 0.299 * (floor(ink / 2 ^ 16) % 256) + 0.587 * (floor(ink / 2 ^ 8) % 256) + 0.114 * (ink % 256) > 128
end
--: is_function(is_dark, { seens.Document }, { Boolean })

function M.new(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local found = format_of(around.thing.name)
		if not found then return told(nil) end
		local format = found
		local saved = around.saved
		local before = type(saved) == "table" and saved.is == "object" and saved.fields or {} --: is(before, Map(String, json.Json))
		local as, noted = before.as, changes.new()
		if as ~= "text" and as ~= "board" then as = o.view_of("board") end

		-- text: the view of its text, once somebody wanted it. gone: why what is shown isn't what is in the file.
		local is_text, text, gone, is_closed, stop = false, nil, nil, false, way.nothing --: is(is_text, Boolean); is(text, Optional(way.View)); is(gone, Optional(String)); is(stop, Function({}, {}))
		local board, frame = nil, nil --: is(board, Optional(boards.Board)); is(frame, Optional(Frame))
		-- pending: what isn't in the file yet, one list for each step. base: what is in the file. kept: them as JSON, nil if they have changed since.
		local pending, base, is_saving, kept = {}, nil, false, nil --: is(pending, List(List(Edit))); is(base, Optional(boards.Board)); is(is_saving, Boolean); is(kept, Optional(json.Json))
		-- late: the edits that are being written down in slices, from late_at on; nil: none. kept_before: what out() gives meanwhile. is_closing: nothing may be late any more.
		local late, late_at, kept_before, is_closing = nil, 1, nil, false --: is(late, Optional(List(Edit))); is(kept_before, Optional(json.Json)); is(is_closing, Boolean)
		local from_before = attempt(function() return edits_of(before.edits) end)
		if before.edits and from_before then pending[#pending + 1] = from_before end
		local function unsaved()
			local out = {} --: is(out, List(Edit))
			for _, step in ipairs(pending) do for _, one in ipairs(step) do out[#out + 1] = one end end
			return boards.merged(out)
		end
		--: is_function(unsaved, {}, { List(Edit) })
		local version = 0
		local function changed()
			version = version + 1
			noted:wrote("")
		end
		-- What undoes each step.
		local undoes = weak.create() --: is(undoes, weak.Weak(List(Edit), List(Edit)))
		local plane, painter = around.kept:plane("board"), drawn.new(function(size) return around.person.style(size) end, around.now_ms)
		local pictures, there = o.opener.pictures(changed), board_files.new(around, o.above, changed)
		-- worn, on: what `look` was made for: the look of the window, and the background of the board.
		local look, worn, on = nil, nil, nil --: is(look, Optional(drawn.Look)); is(worn, Optional(seens.Document)); is(on, Optional(String))
		local function look_now()
			local document, known = around.seen("board", around.thing).document, look
			local halo = document.halo and { color = document.halo.color, wide = document.halo.wide } or nil --: is(halo, Optional(display.Halo))
			local background = board and board.background
			if known and worn == document and on == background then return known end
			local colors = { ink = document.ink, pale = document.pale, line = document.line, raised = document.raised, is_dark = is_dark(document) } --: is(colors, painting.Colors)
			local back = painting.color(background, colors)
			if back then
				local alpha = floor(floor(back / 2 ^ 24) * document.own_paper + 0.5)
				back = alpha * 2 ^ 24 + back % 2 ^ 24
				-- Nothing behind it shines through that letters would have to stand out from.
				if alpha >= declared_settings.READABLE * 255 then halo = nil end
			end
			local new = { back = back, colors = colors, halo = halo, sources = { picture = pictures.picture, file = there.file } } --: is(new, drawn.Look)
			look, worn, on, version = new, document, background, version + 1
			return new
		end
		--: is_function(look_now, {}, { drawn.Look })
		local function put(new)
			--: is(new, boards.Board)
			local last, wanted = frame, frame_of(new)
			board = new
			if last then
				-- What is seen stays where it is.
				local scale = plane:shows()
				if wanted.x ~= last.x or wanted.y ~= last.y then plane:move((last.x - wanted.x) * scale, (last.y - wanted.y) * scale) end
			end
			frame = wanted
			changed()
		end
		--: is_function(put, { boards.Board }, {})
		-- What is in the file, with what isn't saved yet.
		local function put_base(new)
			--: is(new, boards.Board)
			base = new
			if #pending == 0 then return put(new) end
			local out = boards.change(new, unsaved())
			if #out.unfit > 0 then
				local gone_now, left = {}, {} --: is(gone_now, Set(Edit)); is(left, List(Edit))
				for _, one in ipairs(out.unfit) do gone_now[one] = true end
				for _, one in ipairs(unsaved()) do if not gone_now[one] then left[#left + 1] = one end end
				pending, kept = #left > 0 and { left } or {}, nil
				around.say(("The file changed on disk. Unsaved changes that no longer apply: %d."):format(#out.unfit))
			end
			put(out.board)
		end
		--: is_function(put_base, { boards.Board }, {})
		-- Makes these edits, and gives those that undo them; nil: none of them fits.
		local function write_late()
			local all, until_ms = late, around.now_ms() + SLICE_MS
			if not all or is_closed then return end
			while late_at <= #all and around.now_ms() < until_ms do
				local one = all[late_at]
				if one then json_of_one(one) end
				late_at = late_at + 1
			end
			if late_at <= #all then return around.timers:after(0, write_late) end
			late, kept_before = nil, nil
			around.keep()
		end
		--: is_function(write_late, {}, {})
		local function apply(edits)
			--: is(edits, List(Edit))
			local now = board
			if not now then return nil end
			local out, last = boards.change(now, edits), pending[#pending]
			if #out.unfit == #edits then return nil end
			-- Undoing the last step leaves nothing to save of it.
			if last and undoes.get(last) == edits and not is_saving then
				pending[#pending] = nil
			else
				if #edits > WRITTEN_AT_ONCE and not late then
					kept_before = #pending > 0 and (kept or json_of(unsaved())) or nil
					late, late_at = edits, 1
					around.timers:after(0, write_late)
				end
				pending[#pending + 1] = edits
			end
			undoes.set(edits, out.back)
			kept = nil
			put(out.board)
			noted:wrote("as")
			return out.back
		end
		--: is_function(apply, { List(Edit) }, { Optional(List(Edit)) })
		local function change_of(text_of, forth, back)
			--: is(text_of, String); is(forth, List(Edit)); is(back, List(Edit))
			local function run(edits, done)
				--: is(edits, List(Edit)); is(done, Function({ Optional(String) }, {}))
				local other = apply(edits)
				if not other then done("The items are no longer on the board.") end
				return other
			end
			--: is_function(run, { List(Edit), Function({ Optional(String) }, {}) }, { Optional(List(Edit)) })
			return { text = text_of, kept = #forth <= MOST_KEPT and function() return { is = "object", fields = { text = text_of, forth = json_of(forth), back = json_of(back) } } end or nil, back = function(done)
				local other = run(back, done)
				if not other then return end
				forth = other
				done(nil)
			end, forth = function(done)
				local other = run(forth, done)
				if not other then return end
				back = other
				done(nil)
			end }
		end
		--: is_function(change_of, { String, List(Edit), List(Edit) }, { way.Change })
		local function edit(edits, says)
			--: is(edits, List(Edit)); is(says, String)
			local own = text
			local is_unsaved = own and own.unsaved
			if is_unsaved and is_unsaved() then return around.say("Save or discard the changes in the text first.") end
			-- It isn't fitted into the window again while somebody works on it.
			if plane.fits then plane:by(1) end
			local back = apply(edits)
			if back then around.did(change_of(says, edits, back)) end
			around.keep()
		end
		--: is_function(edit, { List(Edit), String }, {})

		local function open_address(item)
			--: is(item, Item)
			local address, is_path = painting.address(item)
			local follow = around.follow_link
			if not address then return end
			-- Into a file that is live on the board; one that isn't opens in a window of its own.
			if is_path then
				-- The press that led here asked for the focus, which the board has already.
				plane:yield()
				if there.enter(item.id) then return end
			end
			if is_path then there.open(address) elseif follow then follow(address) end
		end
		--: is_function(open_address, { Item }, {})
		-- As everything that opens, a board is only viewed until it's edited.
		local function refused()
			local key = around.key("edit")
			around.say("View only. " .. (key and "Press " .. key .. " to edit." or "Choose “" .. around.label("edit") .. "” to edit."))
		end
		--: is_function(refused, {}, {})
		local viewing = { refused = refused, open = function(item)
			--: is(item, Optional(Item))
			if item and painting.address(item) then
				open_address(item)
				return true
			end
			local press = around.press
			if not press or not press("text:double") then refused() end
			return false
		end } --: is(viewing, drawing_tools.Viewing)
		local all = drawing_tools.new({ viewing = viewing, plane = plane, new_id = o.opener.new_id, board = function() return board end, origin = function()
			local now = frame
			if not now then return 0, 0 end
			return now.x, now.y
		end, edit = edit, changed = changed, drag_of = function(input) return around.drag_of(input, DRAGS) end, open = open_address, only = TOOLS[format], is_always = true,
			measure = function(words, size) return painter.measure(words, size) end, color = INK, size = LINE, letters = LETTERS, is_free = true, palette = o.opener.palette, say = around.say, color_dialog = around.color_dialog, pick_color = around.pick_color, saved = before.drawing, ask = function(label, words, area, got)
				local ask, scale = around.ask_text, plane:shows()
				if ask then ask(label, words, area and { x = plane.left + area.x * scale, y = plane.top + area.y * scale, w = max(120, area.w * scale), h = max(24, area.h * scale) } or nil, got) end
			end })
		local hands, tools = all.hands, {} --: is(tools, List(way.Tool))
		-- The part of the board that was drawn last.
		local seen_last = nil --: is(seen_last, Optional(painting.Box))
		local clipboard = clipboards.new({ board = function() return board end, seen = function() return seen_last end, lift = hands.lift, remove = hands.remove, paste = all.paste, text_item = all.text_item,
			measure = function(words, size) return painter.measure(words, size) end, copy = around.copy, copied = around.copied, say = around.say, take = o.opener.take, path_on = there.path_on })
		for _, one in ipairs(all.tools) do
			local press = one.press
			-- A key that a file on the board has no use for isn't the tool's either: it would delete, move or unselect the file's item. Escape leaves the file, as it does while no tool is in use (cancel).
			tools[#tools + 1] = { id = one.id, stays = one.stays, yields_escape = one.yields_escape, says = one.says, begin = one.begin, finish = one.finish, give_up = function()
				if not there.is_entered() then return one.give_up() end
				plane:ask()
				return true
			end, press = press and function(name) return not there.is_entered() and press(name) end or nil }
		end

		-- content: of its text, if that is what counts; nil: the file.
		local function read(content, done)
			--: is(content, Optional(String)); is(done, Function({ Optional(String) }, {}))
			stop()
			stop = o.opener.read(around, format, content, function(new, why)
				if is_closed then return end
				if new then put_base(new) end
				gone = not new and (why or "it can't be read") or nil
				noted:wrote("says")
				done(gone)
			end)
		end
		--: is_function(read, { Optional(String), Function({ Optional(String) }, {}) }, {})
		local is_going_on, goes_on_since_ms = false, 0
		-- Makes the rest between frames: drawing all that is there already each time would take longer than making it.
		local function go_on()
			if is_closed then return end
			local is_whole = painter.go_on()
			if not is_whole and around.now_ms() - goes_on_since_ms < SHOWN_EACH_MS then return around.timers:after(0, go_on) end
			is_going_on = false
			changed()
		end
		--: is_function(go_on, {}, {})
		local over = { version = 0, parted = true, draw = function(list, w, _, _, status)
			local now, moved = all.shown()
			local shown_at, seen = frame, status.seen
			if not now or not shown_at or not seen then return end
			local scale = w / shown_at.w
			local part = { x = shown_at.x + seen.x / scale, y = shown_at.y + seen.y / scale, w = seen.w / scale, h = seen.h / scale } --: is(part, painting.Box)
			seen_last = part
			local is_whole = painter.draw(list, now, shown_at.x, shown_at.y, scale, part, look_now(), moved)
			local document = around.seen("board", around.thing).document
			all.draw(list, scale, document.accent, is_dark(document) and 0xff121212 or 0xffffffff)
			if is_whole or is_going_on then return end
			is_going_on, goes_on_since_ms = true, around.now_ms()
			around.timers:after(0, go_on)
		end } --: is(over, planes.Over)

		-- The items with files that can be live: turned ones can't, as nothing nested is drawn turned.
		local function files_on(shown_at)
			--: is(shown_at, Frame)
			local out, now, moved = {}, all.shown() --: is(out, List(board_files.Wanted))
			local seen = seen_last
			if not now or not around.nest then return out end
			for _, item in ipairs(now.items) do
				local what, place = item.what, item.place
				if what.is ~= "file" or place.turned_radians ~= 0 then else
					local is_moved = moved ~= nil and moved.ids[item.id] == true
					local x, y = place.x + (is_moved and moved and moved.dx or 0), place.y + (is_moved and moved and moved.dy or 0)
					out[#out + 1] = { id = item.id, path = what.address, x = x - shown_at.x, y = y - shown_at.y, w = place.width, h = place.height,
						is_seen = seen ~= nil and x < seen.x + seen.w and y < seen.y + seen.h and x + place.width > seen.x and y + place.height > seen.y }
				end
			end
			return out
		end
		--: is_function(files_on, { Frame }, { List(board_files.Wanted) })

		local function save()
			if is_saving then return end
			local count, all = #pending, unsaved()
			is_saving = true
			around.say("Saving…")
			local function failed(why)
				--: is(why, Optional(String))
				is_saving = false
				local reason = (why or "this board can't be written"):gsub("%.$", "")
				around.say("Not saved: " .. reason .. ".")
			end
			--: is_function(failed, { Optional(String) }, {})
			o.opener.change(around, format, all, function(content, unfit, why)
				if not content then return failed(why) end
				around.replace(content, function(result)
					is_saving = false
					if result.is ~= "done" then return failed(results.why(result)) end
					if is_closed then return end
					-- What was changed since then isn't in it.
					local left, from = {}, base --: is(left, List(List(Edit)))
					for i, step in ipairs(pending) do if i > count then left[#left + 1] = step end end
					pending, kept = left, nil
					if from then base = boards.change(from, all).board end
					around.note()
					noted:wrote("as")
					around.say(#unfit == 0 and "Saved." or ("Saved. Changes dropped because their items are no longer in the file: %d."):format(#unfit))
					local own = text
					if own then own.looked() end
					read(nil, way.nothing)
				end)
			end)
		end
		--: is_function(save, {}, {})

		local show
		local shown_view = nil --: is(shown_view, Optional(way.View))
		local function tools_now()
			if is_text then return text and text.tools end
			return tools
		end
		--: is_function(tools_now, {}, { Optional(List(way.Tool)) })
		local function switch(to_text)
			--: is(to_text, Boolean)
			around.edited(false)
			is_text = to_text
			if shown_view then shown_view.tools = tools_now() end
		end
		--: is_function(switch, { Boolean }, {})
		local function made()
			local function other()
				noted:read("as")
				return is_text and text or nil
			end
			--: is_function(other, {}, { Optional(way.View) })
			local function action(id, run)
				--: is(id, String); is(run, Function({}, {}))
				return { id = id, needs = {}, run = function(_, context)
					run()
					context.finish()
				end }
			end
			--: is_function(action, { String, Function({}, {}) }, { invoking.Action })
			local view = { page = function()
				local own = other()
				if own then return own.page() end
				noted:read("")
				local document, now = around.seen("board", around.thing).document, frame
				local held = now and there.held(files_on(now), plane:shows()) or nil
				if there.look() then version = version + 1 end
				look_now()
				over.version = version
				if now then plane:frames(now.inner) end
				return { title = around.thing.name, look = document.sheet, top = {}, main = { kind = "plane", key = "board", label = around.thing.name, w = now and now.w or 1, h = now and now.h or 1, plane = plane, over = over, held = held } }
			end, size = function(w, h)
				local own, now = other(), frame
				if own then return own.size(w, h) end
				local inner = now and now.inner or { x = 0, y = 0, w = WIDE, h = HIGH } --: is(inner, planes.Area)
				return max(LEAST_WIDE, min(w or WIDE, WIDE, inner.w)), max(LEAST_HIGH, min(h or HIGH, HIGH, inner.h))
			end, zoom = function(by)
				local own = other()
				local zoom = own and own.zoom
				if own then
					if zoom then zoom(by) end
				elseif by then plane:by(by) else plane:be_original() end
			end, text = function()
				local own = other()
				local of = own and own.text
				return of and of() or nil
			end, says = function()
				noted:read("says")
				local own = other()
				local says = own and own.says
				if own then return says and says() or nil end
				return gone and "Can't show this file as a board: " .. gone or nil
			end, unsaved = function()
				noted:read("as")
				local own = text
				local is_unsaved = own and own.unsaved
				return #pending > 0 or is_unsaved ~= nil and is_unsaved()
			end, closing = function()
				local own = text
				local closing = own and own.closing
				is_closing = true
				if closing then closing() end
			end, close = function(done)
				local own = text
				is_closed = true
				stop()
				pictures.close()
				there.close()
				if own then own.close(done) else done() end
			end, out = function()
				local own, fields = text, {} --: is(fields, Map(String, json.Json))
				local out = own and own.out() or around.saved
				if type(out) == "table" and out.is == "object" then for name, one in pairs(out.fields) do fields[name] = one end else end
				fields.as = is_text and "text" or "board"
				local is_late = late ~= nil and not is_closing and #pending > 0
				if #pending == 0 then kept = nil elseif not is_late then kept = kept or json_of(unsaved()) end
				fields.edits = is_late and kept_before or kept
				fields.drawing = all.out()
				return { is = "object", fields = fields }
			end, tools = tools_now(), begins_editing = around.is_draft, choosers = function()
				noted:read("as")
				local own = other()
				local of = own and own.choosers
				if own then return of and of() or {} end
				return all.choosers()
			end, history = { can = function(is_back)
				local own = text
				local history = own and own.history
				return is_text and history ~= nil and history.can(is_back)
			end, step = function(is_back)
				local own = text
				local history = own and own.history
				return history ~= nil and history.step(is_back)
			end, text = "edit text" }, actions = function()
				noted:read("as")
				local out, own = {}, text --: is(out, List(invoking.Action))
				if is_text then out[1] = action("as_board", function() show("board") end) else out[1] = action("as_text", function() show("text") end) end
				local is_unsaved = own and own.unsaved
				if own and (is_text or is_unsaved and is_unsaved()) then for _, one in ipairs(own.actions()) do out[#out + 1] = one end end
				if is_text then return out end
				if #pending > 0 then
					out[#out + 1] = action("save", save)
					out[#out + 1] = action("discard", function()
						local now, from = unsaved(), base
						if not from then return end
						local back = boards.change(from, now).back
						if apply(back) then around.did(change_of("discard changes", back, now)) end
						-- That is what is in the file.
						pending, kept = {}, nil
						put(from)
						noted:wrote("as")
						around.keep()
					end)
				end
				-- Not from within a file on the board: a key that it has no use for doesn't change the board around it.
				local function outside(run)
					--: is(run, Function({}, {}))
					return function() if not there.is_entered() then run() end end
				end
				--: is_function(outside, { Function({}, {}) }, { Function({}, {}) })
				local only, is_edited = hands.chosen(), all.in_use() ~= nil
				local function changing(id, run)
					--: is(id, String); is(run, Function({}, {}))
					-- While it's edited, also with nothing selected, so that their keys don't mean the file then.
					if is_edited or only[1] then out[#out + 1] = action(id, outside(function() if all.in_use() then run() else refused() end end)) end
				end
				--: is_function(changing, { String, Function({}, {}) }, {})
				changing("delete_items", function() hands.remove(nil) end)
				changing("duplicate_items", hands.duplicate)
				out[#out + 1] = action("select_all_items", outside(hands.choose_all))
				-- With nothing selected, their keys mean the file, as in any window.
				if only[1] then
					out[#out + 1] = action("copy_items", outside(function() clipboard.copy() end))
				end
				if only[1] then changing("cut_items", function() clipboard.cut() end) end
				changing("paste_items", clipboard.paste)
				local now, id = board, only[1]
				local item = now and id and not only[2] and now.items[boards.numbers(now)[id] or 0] or nil
				-- Whatever a double click on it opens (painting.address): a link that the item has, or the address that the item is.
				local address, is_path = nil, false --: is(address, Optional(String)); is(is_path, Boolean)
				if item then address, is_path = painting.address(item) end
				if item and address and not is_path then out[#out + 1] = action("open_item_link", function() open_address(item) end) end
				local path = item and item.what.is == "file" and item.what.address or nil
				if path then out[#out + 1] = action("open_item_file", function() there.open(path) end) end
				return out
			end, cancel = function()
				if is_text then return false end
				-- Out of a file on the board: the keys and the wheel are the board's again.
				if there.is_entered() then
					plane:ask()
					return true
				end
				return hands.key("escape")
			end, hold = function(id, is_down, input) return not (is_down and is_text) and hands.hold(id, is_down, input) end, again = function(data)
				local f = values.fields(data)
				return change_of(values.text(f.text), edits_of(f.forth), edits_of(f.back))
			end, places = function()
				local out, now, shown_at = {}, board, frame --: is(out, List(way.Place))
				if is_text or not now or not shown_at then return out end
				for _, one in ipairs(now.items) do
					local name = one.what.is == "group" and one.what.text or ""
					if name ~= "" then
						local place = one.place
						out[#out + 1] = { key = "group " .. one.id, label = name, note = "Group", go = function()
							plane:bring({ x = place.x - shown_at.x, y = place.y - shown_at.y, w = place.width, h = place.height })
						end }
					end
				end
				return out
			end, about = function()
				noted:read("")
				local now = board
				if not now or is_text then return nil end
				return ("%d item%s"):format(#now.items, #now.items == 1 and "" or "s")
			end, is_paper = true, looked = function()
				local own = text
				if own then own.looked() end
				-- What is written in the text counts, until it's saved or discarded.
				if not own or not is_text then read(nil, way.nothing) end
			end, reload = function(done)
				local own = text
				local reload = own and own.reload
				if own and is_text then
					if reload then reload(done) else done(nil) end
				else read(nil, done) end
			end, shows_as = function() return is_text and "as_text" or "as_board" end, default_of = function(id)
				local value, setting_of = id == "as_board" and "board" or id == "as_text" and "text" or nil, around.view_setting
				local setting = setting_of and setting_of("board")
				if not value or not setting then return nil end
				local out = { label = "board", is_now = (setting.value or "board") == value, set = function() setting.set(value ~= "board" and value or nil) end } --: is(out, way.Default)
				return out
			end } --: is(view, way.View)
			shown_view = view
			return view
		end
		--: is_function(made, {}, { way.View })

		local function open_text(done)
			--: is(done, Function({ Boolean }, {}))
			if text then return done(true) end
			o.text.open(around, function(view)
				if is_closed then
					if view then view.close(way.nothing) end
					return
				end
				text = view
				done(view ~= nil)
			end)
		end
		--: is_function(open_text, { Function({ Boolean }, {}) }, {})
		show = function(wanted)
			--: is(wanted, String)
			if wanted == "text" and #pending > 0 then return around.say("Save or discard the changes first to show the file as text.") end
			if wanted == "text" then
				return open_text(function(is_there)
					local own = text
					local field = own and own.text
					local shown = field and field()
					if not is_there then return around.say("This file can't be shown as text.") end
					switch(true)
					if shown then shown:ask() end
					noted:wrote("as")
					around.keep()
				end)
			end
			local own = text
			local field = own and own.text
			local shown = field and field()
			read(shown and shown:text() or nil, function(why)
				if why then return around.say("Can't show this text as a board: " .. why .. ".") end
				switch(false)
				plane:ask()
				noted:wrote("as")
				around.keep()
			end)
		end
		--: is_function(show, { String }, {})
		if as == "text" then
			return open_text(function(is_there)
				if not is_there then return told(nil) end
				is_text = true
				told(made())
			end)
		end
		read(nil, function(why)
			if not why then
				plane:ask()
				return told(made())
			end
			is_closed = true
			pictures.close()
			there.close()
			around.refuse("Can't show this file as a board: " .. why .. ".")
			told(nil)
		end)
	end
	local opener_small = o.opener.small
	local small = opener_small and function(_, read, side, told, of)
		--: is(read, Function({ results.Told(String) }, {})); is(side, Number); is(told, Function({ Optional(way.Small) }, {})); is(of, way.SmallOf)
		local format = format_of(of.name)
		if not format then return told(nil) end
		read(function(content)
			if content.is ~= "done" then return told(nil) end
			opener_small(format, content.value, side, told)
		end)
	end or nil
	local own = { id = "board", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
--: is_function(M.new, { Options }, { way.Way })

return M
