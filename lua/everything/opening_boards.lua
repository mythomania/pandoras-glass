-- Opens boards for everything.ways.board in a window. in_page.opening_boards is the one for web pages, for which the computer does it (everything.board_views).
--
--   opening_boards.new({ tools, readers, read_picture, picture_of, font }) -> an Opener. readers: boards.reader's, by format. read_picture(bytes, side, done): done(image, why), at most so many pixels wide and high
--     picture_of(list, w, h) -> a picture of what is in the list. font: as boards.drawn has it
--     random(count) -> bytes. palette: the colors that the tools offer
--     kind(path) -> "file", "dir" or nil if nothing is there. read_file(path) -> its content, or nil: for what is pasted
--     things: everything.things_at's. With it, a thing of this program that is pasted and is no file, such as a row of a list or a web address, comes as a link to its
--       address (everything.links' to) under the name that it has; nil: such things are left out
--   opening_boards.changed(tools, reader, content, edits, told) -> a function that stops it: told(the content with these edits, those that don't fit it), or told(nil, {}, why)
--   opening_boards.readers(tools) -> all that there are
--   opening_boards.sliced(tools, work, told) -> a function that stops it: does work(pause), for at most SLICE_MS at a time, and then told()
--     Tools: collect_for(ms): computer.abilities', or nil. With it, garbage is collected for COLLECT_MS after each slice. Reading or writing a board of 10 MB leaves 150 to 300 MB of it,
--       and LuaJIT only begins to collect when the heap has doubled, and gives little of what it took back to the system
local clipboards = require("drawings.clipboard")
local board_way = require("everything.ways.board")
local boards = require("boards.board")
local display = require("draw.list")
local color_choosers = require("ui.color_chooser")
local drawn = require("boards.drawn")
local hash = require("web.hash")
local ids = require("boards.ids")
local layouts = require("text.layout")
local painting = require("boards.painting")
local paints = require("draw.paint")
local readers = require("boards.reader")
local results = require("results")
local taking = require("loose.taking")
local disk = require("everything.disk")
local handed = require("everything.handed")
local links = require("everything.links")
local thing = require("everything.thing")
local things_at = require("everything.things_at")
local way = require("everything.way")

local M = {}

-- So that a frame is still drawn in time.
local SLICE_MS = 4
local COLLECT_MS = 1
-- Device pixels: a picture in a board is decoded at most this large.
local MOST = 2048
-- Around the board in a preview, as a part of its side.
local BESIDE = 0.03
-- Bytes: a larger picture isn't embedded in a board, where it's a third larger and is kept with every step.
local MOST_EMBEDDED = 16 * 1000 * 1000
-- As everything.program waits for a program that offers something and then doesn't give it.
local ANSWER_MS = 1000

--: Tools = {
--:   now_ms = Function({}, { Number }),
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--:   collect_for = Optional(Function({ Number }, { Boolean })),
--: }
--: extends(Tools, results.Tools)
--: Embedded = { image = Optional(paints.Image), why = String }
--: Options = {
--:   palette = List(color_choosers.Named),
--:   random = Function({ Number }, { String }),
--:   tools = Tools,
--:   readers = Map(String, readers.Reader),
--:   read_picture = Function({ String, Number, Function({ Optional(paints.Image), Optional(String) }, {}) }, {}),
--:   picture_of = Function({ display.DisplayList, Number, Number }, { paints.Image }),
--:   font = Function({ Number }, { layouts.Wanted }),
--:   kind = Function({ String }, { Optional(String) }),
--:   read_file = Function({ String }, { Optional(String) }),
--:   things = Optional(things_at.ThingsAt),
--: }

function M.readers(tools)
	--: is(tools, readers.Tools)
	return { excalidraw = require("boards.excalidraw").reader(tools), canvas = require("boards.canvas").reader(tools) }
end
--: is_function(M.readers, { readers.Tools }, { Map(String, readers.Reader) })

function M.sliced(tools, work, told)
	--: is(tools, Tools); is(work, Function({ Function({}, {}) }, {})); is(told, Function({}, {}))
	local ends_ms, is_stopped, collect_for = 0, false, tools.collect_for
	local go_on = in_pieces(function(pause) work(function() if tools.now_ms() >= ends_ms then pause() end end) end)
	local function go()
		if is_stopped then return end
		ends_ms = tools.now_ms() + SLICE_MS
		if go_on() then return told() end
		if collect_for then collect_for(COLLECT_MS) end
		tools.wake(go, tools.now_ms())
	end
	--: is_function(go, {}, {})
	tools.wake(go, tools.now_ms())
	return function() is_stopped = true end
end
--: is_function(M.sliced, { Tools, Function({ Function({}, {}) }, {}), Function({}, {}) }, { Function({}, {}) })

function M.changed(tools, reader, content, edits, told)
	--: is(tools, Tools); is(reader, readers.Reader); is(content, String); is(edits, List(boards.Edit)); is(told, Function({ Optional(String), List(boards.Edit), Optional(String) }, {}))
	local written, unfit, why = nil, {}, nil --: is(written, Optional(String)); is(unfit, List(boards.Edit)); is(why, Optional(String))
	return M.sliced(tools, function(pause)
		local out, left, problem = reader.change(content, edits, pause)
		written, unfit, why = out and out.content, left, problem
	end, function() told(written, unfit, why) end)
end
--: is_function(M.changed, { Tools, readers.Reader, String, List(boards.Edit), Function({ Optional(String), List(boards.Edit), Optional(String) }, {}) }, { Function({}, {}) })

-- The bytes in a data: URL, or nil. Everything else would be loaded from somewhere.
local function bytes_in(address)
	--: is(address, String)
	local from = address:match("^data:image/[^,;]*[^,]*;base64,()")
	return from and hash.from_base64(address:sub(from)) or nil
end
--: is_function(bytes_in, { String }, { Optional(String) })

function M.new(o)
	--: is(o, Options)
	local function read(format, content, told)
		--: is(format, String); is(content, String); is(told, Function({ Optional(boards.Board), Optional(String) }, {}))
		local reader = o.readers[format]
		if not reader then return function() end end
		local file, why = nil, nil --: is(file, Optional(boards.File)); is(why, Optional(String))
		return M.sliced(o.tools, function(pause) file, why = reader.read(content, pause) end, function() told(file and file.board, why) end)
	end
	--: is_function(read, { String, String, Function({ Optional(boards.Board), Optional(String) }, {}) }, { Function({}, {}) })
	local opener = { palette = o.palette, new_id = function() return ids(o.random) end, change = function(around, format, edits, told)
		local reader = o.readers[format]
		if not reader then return told(nil, {}, nil) end
		around.read_again(function(content)
			--: is(content, results.Result(String))
			if content.is ~= "done" then return told(nil, {}, results.why(content)) end
			M.changed(o.tools, reader, content.value, edits, told)
		end)
	end, read = function(around, format, text, told)
		if text then return read(format, text, told) end
		local stop, is_stopped = function() end, false --: is(stop, Function({}, {}))
		around.read_again(function(content)
			--: is(content, results.Result(String))
			if is_stopped then return end
			if content.is ~= "done" then return told(nil, results.why(content)) end
			stop = read(format, content.value, told)
		end)
		return function()
			is_stopped = true
			stop()
		end
	end, pictures = function(told)
		--: is(told, Function({}, {}))
		local all, is_closed = {}, false --: is(all, Map(String, Embedded))
		return { picture = function(address)
			local known = all[address]
			if known then return known.image, known.why end
			local new = { image = nil, why = "" } --: is(new, Embedded)
			all[address] = new
			o.tools.wake(function()
				if is_closed then return end
				local function put(image, why)
					--: is(image, Optional(paints.Image)); is(why, Optional(String))
					if is_closed then return end
					new.image, new.why = image, image and "" or why or "This image can't be read."
					told()
				end
				local bytes = bytes_in(address)
				if bytes then o.read_picture(bytes, MOST, put) else put(nil, nil) end
			end, o.tools.now_ms())
			return nil, ""
		end, close = function() is_closed, all = true, {} end }
	end, take = function(given, embeds, told)
		-- first: what came already.
		local function take_rest(first)
			--: is(first, List(clipboards.Came))
			taking.take(given, { is_there = function(path) return o.kind(path) ~= nil end, later = function(fn) o.tools.wake(fn, o.tools.now_ms() + ANSWER_MS) end }, function(came, why)
				local out = first
				local function go(i)
					--: is(i, Number)
					local one = came[i]
					if not one then return told(out, why) end
					local path, bytes, kind = one.path, one.bytes, one.type
					local name = path and path:match("[^/]+$") or one.name or ""
					local function add(text, link, picture, wide, high)
						--: is(text, Optional(String)); is(link, Optional(String)); is(picture, Optional(String)); is(wide, Number); is(high, Number)
						out[#out + 1] = { text = text, link = link, picture = picture, wide = wide, high = high, path = path, name = name }
						go(i + 1)
					end
					--: is_function(add, { Optional(String), Optional(String), Optional(String), Number, Number }, {})
					if path and embeds and o.kind(path) == "file" then
						kind = clipboards.is_picture(name)
						bytes = kind and o.read_file(path) or nil
					end
					if not bytes or not kind or not kind:find("^image/") then return add(one.text, one.link, nil, 0, 0) end
					if #bytes > MOST_EMBEDDED then
						why = why or ("Can't paste “%s”: larger than %d MB."):format(name ~= "" and name or "image", MOST_EMBEDDED / 1000000)
						return add(nil, nil, nil, 0, 0)
					end
					local content, mime = bytes, kind:match("^[^;]+") or kind
					o.read_picture(content, MOST, function(image, trouble)
						if not image then
							why = why or "Can't paste the image: " .. (trouble or "unknown format") .. "."
							return add(nil, nil, nil, 0, 0)
						end
						add(nil, nil, "data:" .. mime .. ";base64," .. hash.base64(content), image.w, image.h)
					end)
				end
				--: is_function(go, { Number }, {})
				go(1)
			end)
		end
		--: is_function(take_rest, { List(clipboards.Came) }, {})
		local things = o.things
		if not things or not given.types[handed.OWN] then return take_rest({}) end
		given.read(handed.OWN, function(text)
			local _, addresses = handed.read(text or "")
			local loose, has_files, out = {}, false, {} --: is(loose, List(String)); is(out, List(clipboards.Came))
			for _, one in ipairs(addresses) do
				local at = thing.place(one)
				if disk.path_of(at) then has_files = true else loose[#loose + 1] = at end
			end
			local function name(i)
				--: is(i, Number)
				local at = loose[i]
				-- With nothing but such things, the other types say nothing more.
				if not at then
					if has_files or #loose == 0 then return take_rest(out) end
					return told(out, nil)
				end
				things.find(at, function(found)
					local called = found.name ~= "" and found.name or at
					out[#out + 1] = { text = called, link = links.to(at), picture = nil, wide = 0, high = 0, path = nil, name = called }
					name(i + 1)
				end)
			end
			--: is_function(name, { Number }, {})
			name(1)
		end)
	end, small = function(format, content, side, told)
		--: is(side, Number); is(told, Function({ Optional(way.Small) }, {}))
		read(format, content, function(board)
			local box = board and painting.around(board)
			if not board or not box then return told(nil) end
			local beside = math.max(box.w, box.h, 1) * BESIDE
			local x, y, w, h = box.x - beside, box.y - beside, box.w + 2 * beside, box.h + 2 * beside
			local scale = math.min(1, side / math.max(w, h))
			local wide, high, list = math.max(1, math.floor(w * scale + 0.5)), math.max(1, math.floor(h * scale + 0.5)), display.new()
			local colors = { ink = 0xff1d2127, pale = 0xff454c59, line = 0xffc3c9d4, raised = 0xfff1f3f6, is_dark = false } --: is(colors, painting.Colors)
			-- Without a background of its own on white, as nobody knows where it's shown. Files and pictures on it are only named.
			local look = { back = painting.color(board.background, colors), colors = colors, halo = nil, sources = { picture = function() return nil, "" end, file = function(path)
				--: is(path, String)
				return { name = path:match("[^/]+$") or path, image = nil, text = nil, why = nil }
			end } } --: is(look, drawn.Look)
			local painter = drawn.new(o.font, o.tools.now_ms)
			M.sliced(o.tools, function(pause)
				local function draw()
					list = display.new()
					list:shape({ x = 0, y = 0, w = wide, h = high }, 0xffffffff)
					return painter.draw(list, board, x, y, scale, { x = x, y = y, w = w, h = h }, look)
				end
				--: is_function(draw, {}, { Boolean })
				if draw() then return end
				repeat pause() until painter.go_on()
				draw()
			end, function() told({ picture = o.picture_of(list, wide, high) }) end)
		end)
	end } --: is(opener, board_way.Opener)
	return opener
end
--: is_function(M.new, { Options }, { board_way.Opener })

return M
