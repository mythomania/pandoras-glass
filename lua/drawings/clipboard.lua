-- Copying, cutting and pasting on a board: a file's (everything.ways.board), or what is drawn over a picture. What another program gives becomes items.
--
--   clipboards.new(options) -> Clipboard. Options:
--     board(): the one that there is now, or nil. seen(): the part of it that is visible, in its units, or nil: what is pasted has its middle in the middle of that
--     lift, remove, paste, text_item: of drawings.tools and its hands. measure(text, size of the letters) -> width, height
--     copy, copied, say: of everything.way's Around
--     take: reads what another program gave; nil: only its text counts. take(given, embeds, told): told(what came, why something didn't). embeds: files that are pictures come as pictures
--     path_on(path, told): told(the address under which this board has the file with this path, or nil if it can't have it; and whether its addresses begin at a vault, instead of at its folder); nil: none can
--   Came: one of text; link: the address of a page of the web; picture: a data: URL, wide and high pixels; path: a file on this computer. name: of a file. With none of them: something that no board can have
--   Clipboard: copy() and cut() -> whether something was selected. paste()
--   clipboards.is_picture(name) -> the type of a picture that a board can have embedded, by its name; or nil
local boards = require("boards.board")
local copying = require("boards.copying")
local painting = require("boards.painting")
local percent = require("web.percent")
local selections = require("window.selections")
local texts = require("unicode.texts")

local M = {}

--: local Board = boards.Board
--: local Item = boards.Item
-- text beside a link: what the link is called, where the board can say that.
--: Came = { text = Optional(String), link = Optional(String), picture = Optional(String), wide = Number, high = Number, path = Optional(String), name = String }
--: Take = Function({ selections.Given, Boolean, Function({ List(Came), Optional(String) }, {}) }, {})
--: Options = {
--:   board = Function({}, { Optional(Board) }),
--:   seen = Function({}, { Optional(painting.Box) }),
--:   lift = Function({}, { Optional(Board) }),
--:   remove = Function({ Optional(String) }, {}),
--:   paste = Function({ Board, Number, Number }, { Number }),
--:   text_item = Function({ String }, { Item }),
--:   measure = Function({ String, Number }, { Number, Number }),
--:   copy = Function({ selections.Offered }, {}),
--:   copied = Function({ selections.Hear }, {}),
--:   say = Function({ String }, {}),
--:   take = Optional(Take),
--:   path_on = Optional(Function({ String, Function({ Optional(String), Boolean }, {}) }, {})),
--: }
--: Clipboard = { copy = Function({}, { Boolean }), cut = Function({}, { Boolean }), paste = Function({}, {}) }

local NOTHING, NOT_HERE = "Nothing to paste.", "Can't paste: not supported here."
-- In units of the board: between items that are pasted together; around the name of a file in its box; a link's card; a picture of which nobody knows the size.
local APART, EDGE, LINK_WIDE, LINK_HIGH, UNKNOWN = 20, 16, 320, 80, 200
-- Of the visible part: a pasted picture is at most this large.
local MOST = 0.6
-- The letters of a name in a box, as boards.painting has them.
local LETTERS = 20
-- What Excalidraw takes as a picture.
local PICTURES = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif", webp = "image/webp", svg = "image/svg+xml", avif = "image/avif", bmp = "image/bmp" } --: is(PICTURES, Map(String, String))

function M.is_picture(name)
	--: is(name, String)
	return PICTURES[texts.fold(name:match("%.([^./]+)$") or "")]
end
--: is_function(M.is_picture, { String }, { Optional(String) })

local function is_link(text)
	--: is(text, String)
	return text:find("^https?://%S+$") ~= nil
end
--: is_function(is_link, { String }, { Boolean })

-- A path as a link that leads to it from anywhere.
local function link_to(path)
	--: is(path, String)
	local out = "" --: is(out, String)
	-- As everything.board_files writes the names on the way to a file.
	for name in path:gmatch("[^/]+") do out = out .. "/" .. percent.key(name):gsub("%?", "%%3F") end
	return out
end
--: is_function(link_to, { String }, { String })

function M.new(o)
	--: is(o, Options)
	local function report(count, all, why)
		--: is(count, Number); is(all, Number); is(why, Optional(String))
		if count == 0 then o.say(why or all == 0 and NOTHING or NOT_HERE)
		elseif count < all then o.say(why or ("Pasted %d of %d items. The others aren't supported here."):format(count, all)) end
	end
	--: is_function(report, { Number, Number, Optional(String) }, {})
	-- more: how many others there were that no item was made of.
	local function put(source, more, why)
		--: is(source, Board); is(more, Number); is(why, Optional(String))
		local box = o.seen() or { x = 0, y = 0, w = 0, h = 0 } --: is(box, painting.Box)
		report(o.paste(source, box.x + box.w / 2, box.y + box.h / 2), #source.items + more, why)
	end
	--: is_function(put, { Board, Number, Optional(String) }, {})

	local function put_came(all, why)
		--: is(all, List(Came)); is(why, Optional(String))
		local board, items, top, left_out = o.board(), {}, 0, 0 --: is(items, List(Item))
		if not board then return end
		local function can(name)
			--: is(name, String)
			return boards.can_have(board, name)
		end
		--: is_function(can, { String }, { Boolean })
		local function add(what, w, h, link)
			--: is(what, boards.What); is(w, Number); is(h, Number); is(link, Optional(String))
			items[#items + 1] = { id = tostring(#items + 1), place = { x = 0, y = top, width = w, height = h, turned_radians = 0 }, what = what, belongs = { groups = {}, frame = nil, link = link, is_locked = false },
				look = { color = nil, fill = nil, line_width = nil, opacity = nil, text_size = nil, dash = nil, align = nil, is_rounded = false } }
			top = top + h + APART
		end
		--: is_function(add, { boards.What, Number, Number, Optional(String) }, {})
		local function add_text(text, link)
			--: is(text, String); is(link, Optional(String))
			local item = o.text_item(text)
			item.place.y, item.belongs.link = top, link
			items[#items + 1], top = item, top + item.place.height + APART
		end
		--: is_function(add_text, { String, Optional(String) }, {})
		local function go(i)
			--: is(i, Number)
			local one = all[i]
			if not one then
				if not items[1] then return report(0, left_out, why) end
				return put({ items = items, holds = board.holds, background = nil }, left_out, why)
			end
			local text, link, picture, path, path_on = one.text, one.link, one.picture, one.path, o.path_on
			if not link and text and is_link(text) then link = text end
			if picture and can("picture") then
				local seen = o.seen()
				local w, h = one.wide > 0 and one.wide or UNKNOWN, one.high > 0 and one.high or UNKNOWN
				local by = seen and seen.w > 0 and seen.h > 0 and math.min(1, MOST * seen.w / w, MOST * seen.h / h) or 1
				add({ is = "picture", address = picture, crop = nil, is_mirrored_across = false, is_mirrored_down = false }, w * by, h * by, nil)
			elseif path and can("file") and path_on then
				return path_on(path, function(address, is_vault)
					if address then add({ is = "file", address = address, part = nil }, LINK_WIDE, LINK_WIDE, nil) else
						left_out = left_out + 1
						why = why or "Can't paste “" .. one.name .. "”: outside the " .. (is_vault and "vault" or "board's folder") .. "."
					end
					go(i + 1)
				end)
			elseif path and can("shape") and can("shape text") and can("links") then
				local w, h = o.measure(one.name, LETTERS)
				add({ is = "shape", shape = "rectangle", text = one.name }, w + 2 * EDGE, h + 2 * EDGE, link_to(path))
			elseif link and can("links") then add_text(text and text ~= "" and text or link, link)
			elseif link and can("address") then add({ is = "address", address = link }, LINK_WIDE, LINK_HIGH, nil)
			elseif text and text ~= "" then add_text(text, nil)
			else left_out = left_out + 1 end
			go(i + 1)
		end
		--: is_function(go, { Number }, {})
		go(1)
	end
	--: is_function(put_came, { List(Came), Optional(String) }, {})

	local function copy()
		local source = o.lift()
		if not source then return false end
		local own, plain = copying.write(source), copying.text_of(source)
		local as_text = plain and selections.text(plain) or nil
		local types = { copying.TYPE } --: is(types, List(String))
		for _, one in ipairs(as_text and as_text.types or {}) do types[#types + 1] = one end
		o.copy({ types = types, write = function(mime, give)
			if mime == copying.TYPE then give(own) elseif as_text then as_text.write(mime, give) else give(nil) end
		end })
		return true
	end
	--: is_function(copy, {}, { Boolean })
	local function count_of(source)
		--: is(source, Optional(Board))
		local count = source and #source.items or 0
		return count == 1 and "1 item" or ("%d items"):format(count)
	end
	--: is_function(count_of, { Optional(Board) }, { String })

	return { copy = function()
		local is_any = copy()
		if is_any then o.say("Copied: " .. count_of(o.lift())) end
		return is_any
	end, cut = function()
		local source = o.lift()
		if not copy() then return false end
		o.remove("cut")
		o.say("Cut: " .. count_of(source))
		return true
	end, paste = function()
		o.copied(function(given)
			local board, take = o.board(), o.take
			if not given or not board then return o.say(NOTHING) end
			if given.types[copying.TYPE] then
				return given.read(copying.TYPE, function(text)
					local source = text and copying.read(text)
					if source then put(source, 0, nil) else o.say(NOTHING) end
				end)
			end
			if take then return take(given, boards.can_have(board, "picture"), put_came) end
			if not selections.text_type(given.types) then return o.say(NOT_HERE) end
			selections.read_text(given, function(text) put_came({ { text = text, link = nil, picture = nil, wide = 0, high = 0, path = nil, name = "" } }, nil) end)
		end)
	end }
end
--: is_function(M.new, { Options }, { Clipboard })

return M
