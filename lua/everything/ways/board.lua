-- Shows a board: a drawing of Excalidraw or a JSON Canvas (docs/boards.md). View only, for now. Its text can be shown and edited instead.
--
--   ways.new({ text, opener, view_of, above }) -> a Way. above: as everything.board_files has it. text: that of everything.ways.text. view_of("board"): "board" or "text", as set by the user; nil: as a board
--   Opener: everything.opening_boards in windows, in_page.opening_boards in pages
--     read(around, format, text, told) -> a function that stops it. told(board), or told(nil, why). text: what to read, or nil for the file. It never takes the window's turn for long
--     pictures(told) -> { picture, close }: the pictures that are in a board, as boards.painting's Sources have them. told(): there's a new one
--     small: as Way's, with the format; nil: there are no previews
--
-- The plane has no edge that anybody would reach: around what is on the board is as much space as that takes itself, and at least SPACE. What the plane fits into the window is only what is on it.
local boards = require("boards.board")
local board_files = require("everything.board_files")
local changes = require("things.changes")
local controls = require("ui.control")
local display = require("draw.list")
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
local way = require("everything.way")

local M = {}

--: local Item = boards.Item
--: Pictures = { picture = Function({ String }, { Optional(paints.Image), String }), close = Function({}, {}) }
--: Opener = { read = Function({ way.Around, String, Optional(String), Function({ Optional(boards.Board), Optional(String) }, {}) }, { Function({}, {}) }), pictures = Function({ Function({}, {}) }, { Pictures }),
--:     small = Optional(Function({ String, String, Number, Function({ Optional(way.Small) }, {}) }, {})) }
--: Options = { text = way.Way, opener = Opener, view_of = Function({ String }, { Optional(String) }), above = Function({ String }, { Optional(String) }) }
-- The plane: x, y: the point of the board at its left upper corner. w, h: its size. inner: where on it everything is.
--: Frame = { x = Number, y = Number, w = Number, h = Number, inner = planes.Area }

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
		local version = 0
		local function changed()
			version = version + 1
			noted:wrote("")
		end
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
		-- content: of its text, if that is what counts; nil: the file.
		local function read(content, done)
			--: is(content, Optional(String)); is(done, Function({ Optional(String) }, {}))
			stop()
			stop = o.opener.read(around, format, content, function(new, why)
				if is_closed then return end
				if new then put(new) end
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
			local now, shown_at, seen = board, frame, status.seen
			if not now or not shown_at or not seen then return end
			local scale = w / shown_at.w
			local is_whole = painter.draw(list, now, shown_at.x, shown_at.y, scale, { x = shown_at.x + seen.x / scale, y = shown_at.y + seen.y / scale, w = seen.w / scale, h = seen.h / scale }, look_now())
			if is_whole or is_going_on then return end
			is_going_on, goes_on_since_ms = true, around.now_ms()
			around.timers:after(0, go_on)
		end } --: is(over, planes.Over)

		-- What is seen in front at a point of the view.
		local function item_at(x, y)
			--: is(x, Number); is(y, Number)
			local now, shown_at, scale = board, frame, plane:shows()
			if not now or not shown_at then return nil end
			local at_x, at_y = shown_at.x + (x - plane.left) / scale, shown_at.y + (y - plane.top) / scale
			for i = #now.items, 1, -1 do
				local one = now.items[i]
				if not one then break end
				local place = one.place
				local dx, dy = at_x - place.x - place.width / 2, at_y - place.y - place.height / 2
				if place.turned_radians ~= 0 then
					local c, s = math.cos(place.turned_radians), math.sin(place.turned_radians)
					dx, dy = dx * c + dy * s, dy * c - dx * s
				end
				local kind = one.what.is
				if kind ~= "group" and kind ~= "line" and kind ~= "stroke" and math.abs(dx) <= place.width / 2 and math.abs(dy) <= place.height / 2 then return one end
			end
			return nil
		end
		--: is_function(item_at, { Number, Number }, { Optional(Item) })
		local function press(p)
			--: is(p, controls.Press)
			local item = item_at(p.x, p.y)
			local address, is_path = nil, false --: is(address, Optional(String)); is(is_path, Boolean)
			if item then address, is_path = painting.address(item) end
			local follow = around.follow_link
			if not address or not around.opens(p) then return around.click(p) end
			if is_path then there.open(address) elseif follow then follow(address) end
		end
		--: is_function(press, { controls.Press }, {})

		local show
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
				if there.look() then version = version + 1 end
				local document, now = around.seen("board", around.thing).document, frame
				look_now()
				over.version = version
				if now then plane:frames(now.inner) end
				return { title = around.thing.name, look = document.sheet, top = {}, main = { kind = "plane", key = "board", label = around.thing.name, w = now and now.w or 1, h = now and now.h or 1, plane = plane, over = over, press = press } }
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
				return is_unsaved ~= nil and is_unsaved()
			end, closing = function()
				local own = text
				local closing = own and own.closing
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
				return { is = "object", fields = fields }
			end, history = { can = function(is_back)
				local own = text
				local history = own and own.history
				return history ~= nil and history.can(is_back)
			end, step = function(is_back)
				local own = text
				local history = own and own.history
				return history ~= nil and history.step(is_back)
			end, text = "edit text" }, actions = function()
				noted:read("as")
				local out, own = {}, text --: is(out, List(invoking.Action))
				if is_text then out[1] = action("as_board", function() show("board") end) else out[1] = action("as_text", function() show("text") end) end
				if own then for _, one in ipairs(own.actions()) do out[#out + 1] = one end end
				return out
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
			end } --: is(view, way.View)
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
			if wanted == "text" then
				return open_text(function(is_there)
					local own = text
					local field = own and own.text
					local shown = field and field()
					if not is_there then return around.say("This file can't be shown as text.") end
					is_text = true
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
				is_text = false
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
