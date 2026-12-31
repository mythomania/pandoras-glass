-- Copying, cutting and pasting on a board: a file's (pdog.viewers.board), or what is drawn over a picture. What another program gives becomes items.
--
--   clipboards.new(options) -> Clipboard. Options:
--     board(): the one that there is now, or nil. seen(): the part of it that is visible, in its units, or nil: what is pasted has its middle in the middle of that
--     lift, remove, paste, text_item: of drawings.drawing_tools and its hands. measure(text, size of the letters) -> width, height
--     copy, copied, say: of pdog.viewer's Around
--     take: reads what another program gave; nil: only its text counts. take(given, embeds, told): told(what came, why something didn't). embeds: files that are pictures come as pictures
--     path_on(path, told): told(the address under which this board has the file with this path, or nil if it can't have it; and whether its addresses begin at a vault, instead of at its folder); nil: none can
--   Came: one of text; link: the address of a page of the web; picture: a data: URL, wide and high pixels; path: a file on this computer. name: of a file. With none of them: something that no board can have
--   Clipboard: copy() and cut() -> whether something was selected. paste()
--   clipboards.is_picture(name) -> the type of a picture that a board can have embedded, by its name; or nil
local boards = require("boards.board")
local copying = require("boards.copying")
local painting = require("boards.item_renderer")
local percent = require("web.percent_encoding")
local selections = require("window.data_exchange")
local texts = require("unicode.text_operations")

local M = {}

--: local Board = boards.Board
--: local Item = boards.Item
-- text beside a link: what the link is called, where the board can say that.
--: PastedItem = { text = Optional(String), link = Optional(String), picture = Optional(String), width_px = Number, height_px = Number, path = Optional(String), name = String }
--: ReadPastedItems = Function({ selections.DataOffer, Boolean, Function({ List(PastedItem), Optional(String) }, {}) }, {})
--: DrawingClipboardOptions = {
--:   board = Function({}, { Optional(Board) }),
--:   get_visible_box = Function({}, { Optional(painting.Box) }),
--:   copy_selected_items = Function({}, { Optional(Board) }),
--:   remove_selection = Function({ Optional(String) }, {}),
--:   paste = Function({ Board, Number, Number }, { Number }),
--:   text_item = Function({ String }, { Item }),
--:   measure = Function({ String, Number }, { Number, Number }),
--:   copy = Function({ selections.DataSource }, {}),
--:   read_clipboard = Function({ selections.DataOfferCallback }, {}),
--:   show_message = Function({ String }, {}),
--:   read_pasted_items = Optional(ReadPastedItems),
--:   find_board_address = Optional(Function({ String, Function({ Optional(String), Boolean }, {}) }, {})),
--: }
--: DrawingClipboard = { copy = Function({}, { Boolean }), cut_selection = Function({}, { Boolean }), paste = Function({}, {}) }

local NOTHING, NOT_HERE = "Nothing to paste.", "Can't paste: not supported here."
-- In units of the board: between items that are pasted together; around the name of a file in its box; a link's card; a picture of which nobody knows the size.
local APART, EDGE, LINK_WIDE, LINK_HIGH, UNKNOWN = 20, 16, 320, 80, 200
-- Of the visible part: a pasted picture is at most this large.
local MOST = 0.6
-- The letters of a name in a box, as boards.item_renderer has them.
local LETTERS = 20
-- What Excalidraw takes as a picture.
local PICTURES = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif", webp = "image/webp", svg = "image/svg+xml", avif = "image/avif", bmp = "image/bmp" } --: is(PICTURES, Map(String, String))

function M.find_image_mime_type(name)
	--: is(name, String)
	--: returns(Optional(String))
	return PICTURES[texts.fold(name:match("%.([^./]+)$") or "")]
end

local function is_link(text)
	--: is(text, String)
	--: returns(Boolean)
	return text:find("^https?://%S+$") ~= nil
end

-- A path as a link that leads to it from anywhere.
local function link_to(path)
	--: is(path, String)
	--: returns(String)
	local out = "" --: is(out, String)
	-- As pdog.board_files writes the names on the way to a file.
	for name in path:gmatch("[^/]+") do out = out .. "/" .. percent.encode_resource_address_part(name):gsub("%?", "%%3F") end
	return out
end

function M.new(o)
	--: is(o, DrawingClipboardOptions)
	--: returns(DrawingClipboard)
	local function report(count, all, error_message)
		--: is(count, Number); is(all, Number); is(error_message, Optional(String))
		--: returns()
		if count == 0 then o.show_message(error_message or all == 0 and NOTHING or NOT_HERE)
		elseif count < all then o.show_message(error_message or ("Pasted %d of %d items. The others aren't supported here."):format(count, all)) end
	end
	-- more: how many others there were that no item was made of.
	local function put(source, more, error_message)
		--: is(source, Board); is(more, Number); is(error_message, Optional(String))
		--: returns()
		local box = o.get_visible_box() or { x = 0, y = 0, w = 0, h = 0 } --: is(box, painting.Box)
		report(o.paste(source, box.x + box.w / 2, box.y + box.h / 2), #source.items + more, error_message)
	end

	local function put_came(all, error_message)
		--: is(all, List(PastedItem)); is(error_message, Optional(String))
		--: returns()
		local board, items, top, left_out = o.board(), {}, 0, 0 --: is(items, List(Item))
		if not board then return end
		local function can(name)
			--: is(name, String)
			--: returns(Boolean)
			return boards.supports_feature(board, name)
		end
		local function add(what, w, h, link)
			--: is(what, boards.ItemContent); is(w, Number); is(h, Number); is(link, Optional(String))
			--: returns()
			items[#items + 1] = { id = tostring(#items + 1), rectangle = { x = 0, y = top, width = w, height = h, turned_radians = 0 }, content = what, metadata = { groups = {}, frame = nil, link = link, is_locked = false },
				style = { color = nil, fill = nil, line_width = nil, opacity = nil, text_size = nil, dash = nil, align = nil, is_rounded = false } }
			top = top + h + APART
		end
		local function add_text(text, link)
			--: is(text, String); is(link, Optional(String))
			--: returns()
			local item = o.text_item(text)
			item.rectangle.y, item.metadata.link = top, link
			items[#items + 1], top = item, top + item.rectangle.height + APART
		end
		local function go(i)
			--: is(i, Number)
			--: returns()
			local pasted_item = all[i]
			if not pasted_item then
				if not items[1] then return report(0, left_out, error_message) end
				return put({ items = items, supported_features = board.supported_features, background = nil }, left_out, error_message)
			end
			local text, link, picture, path, path_on = pasted_item.text, pasted_item.link, pasted_item.picture, pasted_item.path, o.find_board_address
			if not link and text and is_link(text) then link = text end
			if picture and can("picture") then
				local box = o.get_visible_box()
				local w, h = pasted_item.width_px > 0 and pasted_item.width_px or UNKNOWN, pasted_item.height_px > 0 and pasted_item.height_px or UNKNOWN
				local by = box and box.w > 0 and box.h > 0 and math.min(1, MOST * box.w / w, MOST * box.h / h) or 1
				add({ discriminator = "picture", address = picture, crop = nil, is_mirrored_across = false, is_mirrored_down = false }, w * by, h * by, nil)
			elseif path and can("file") and path_on then
				return path_on(path, function(address, is_vault)
					if address then add({ discriminator = "file", address = address, subpath = nil }, LINK_WIDE, LINK_WIDE, nil) else
						left_out = left_out + 1
						error_message = error_message or "Can't paste “" .. pasted_item.name .. "”: outside the " .. (is_vault and "vault" or "board's folder") .. "."
					end
					go(i + 1)
				end)
			elseif path and can("shape") and can("shape text") and can("links") then
				local w, h = o.measure(pasted_item.name, LETTERS)
				add({ discriminator = "shape", shape = "rectangle", text = pasted_item.name }, w + 2 * EDGE, h + 2 * EDGE, link_to(path))
			elseif link and can("links") then add_text(text and text ~= "" and text or link, link)
			elseif link and can("address") then add({ discriminator = "address", address = link }, LINK_WIDE, LINK_HIGH, nil)
			elseif text and text ~= "" then add_text(text, nil)
			else left_out = left_out + 1 end
			go(i + 1)
		end
		go(1)
	end

	local function copy()
		--: returns(Boolean)
		local source = o.copy_selected_items()
		if not source then return false end
		local own, plain = copying.write(source), copying.text_from_board(source)
		local as_text = plain and selections.create_text_source(plain) or nil
		local types = { copying.TYPE } --: is(types, List(String))
		for _, one in ipairs(as_text and as_text.types or {}) do types[#types + 1] = one end
		o.copy({ types = types, provide_data = function(mime, give)
			if mime == copying.TYPE then give(own) elseif as_text then as_text.provide_data(mime, give) else give(nil) end
		end })
		return true
	end
	local function count_of(source)
		--: is(source, Optional(Board))
		--: returns(String)
		local count = source and #source.items or 0
		return count == 1 and "1 item" or ("%d items"):format(count)
	end

	return { copy = function()
		local is_any = copy()
		if is_any then o.show_message("Copied: " .. count_of(o.copy_selected_items())) end
		return is_any
	end, cut_selection = function()
		local source = o.copy_selected_items()
		if not copy() then return false end
		o.remove_selection("cut")
		o.show_message("Cut: " .. count_of(source))
		return true
	end, paste = function()
		o.read_clipboard(function(given)
			local board, take = o.board(), o.read_pasted_items
			if not given or not board then return o.show_message(NOTHING) end
			if given.types[copying.TYPE] then
				return given.read(copying.TYPE, function(text)
					local source = text and copying.read(text)
					if source then put(source, 0, nil) else o.show_message(NOTHING) end
				end)
			end
			if take then return take(given, boards.supports_feature(board, "picture"), put_came) end
			if not selections.find_text_type(given.types) then return o.show_message(NOT_HERE) end
			selections.read_text(given, function(text) put_came({ { text = text, link = nil, picture = nil, width_px = 0, height_px = 0, path = nil, name = "" } }, nil) end)
		end)
	end }
end

return M
