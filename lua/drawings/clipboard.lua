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
local board_copying = require("boards.copying")
local item_renderer = require("boards.item_renderer")
local percent_encoding = require("web.percent_encoding")
local data_exchange = require("window.data_exchange")
local text_operations = require("unicode.text_operations")

local M = {}

--: local Board = boards.Board
--: local Item = boards.Item
-- text beside a link: what the link is called, where the board can say that.
--: PastedItem = { text = Optional(String), link = Optional(String), picture = Optional(String), width_px = Number, height_px = Number, path = Optional(String), name = String }
--: ReadPastedItems = Function({ data_exchange.DataOffer, Boolean, Function({ List(PastedItem), Optional(String) }, {}) }, {})
--: DrawingClipboardOptions = {
--:   board = Function({}, { Optional(Board) }),
--:   get_visible_box = Function({}, { Optional(item_renderer.Box) }),
--:   copy_selected_items = Function({}, { Optional(Board) }),
--:   remove_selection = Function({ Optional(String) }, {}),
--:   paste = Function({ Board, Number, Number }, { Number }),
--:   text_item = Function({ String }, { Item }),
--:   measure = Function({ String, Number }, { Number, Number }),
--:   copy = Function({ data_exchange.DataSource }, {}),
--:   read_clipboard = Function({ data_exchange.DataOfferCallback }, {}),
--:   show_message = Function({ String }, {}),
--:   read_pasted_items = Optional(ReadPastedItems),
--:   find_board_address = Optional(Function({ String, Function({ Optional(String), Boolean }, {}) }, {})),
--: }
--: DrawingClipboard = { copy = Function({}, { Boolean }), cut_selection = Function({}, { Boolean }), paste = Function({}, {}) }

local NOTHING_TO_PASTE, NOT_SUPPORTED = "Nothing to paste.", "Can't paste: not supported here."
-- In units of the board: between items that are pasted together; around the name of a file in its box; a link's card; a picture of which nobody knows the size.
local ITEM_GAP, FILE_NAME_PADDING, LINK_CARD_WIDTH, LINK_CARD_HEIGHT, UNKNOWN_IMAGE_SIDE = 20, 16, 320, 80, 200
-- Of the visible part: a pasted picture is at most this large.
local MAX_VISIBLE_FRACTION = 0.6
-- The letters of a name in a box, as boards.item_renderer has them.
local FILE_NAME_TEXT_SIZE = 20
-- What Excalidraw takes as a picture.
local IMAGE_MIME_TYPES = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif", webp = "image/webp", svg = "image/svg+xml", avif = "image/avif", bmp = "image/bmp" } --: is(IMAGE_MIME_TYPES, Map(String, String))

function M.find_image_mime_type(name)
	--: is(name, String)
	--: returns(Optional(String))
	return IMAGE_MIME_TYPES[text_operations.fold(name:match("%.([^./]+)$") or "")]
end

local function is_link(text)
	--: is(text, String)
	--: returns(Boolean)
	return text:find("^https?://%S+$") ~= nil
end

-- A path as a link that leads to it from anywhere.
local function create_file_link(path)
	--: is(path, String)
	--: returns(String)
	local link = "" --: is(link, String)
	-- As pdog.board_files writes the names on the way to a file.
	for name in path:gmatch("[^/]+") do link = link .. "/" .. percent_encoding.encode_resource_address_part(name):gsub("%?", "%%3F") end
	return link
end

function M.new(options)
	--: is(options, DrawingClipboardOptions)
	--: returns(DrawingClipboard)
	local function show_paste_result(count, total_count, error_message)
		--: is(count, Number); is(total_count, Number); is(error_message, Optional(String))
		--: returns()
		if count == 0 then options.show_message(error_message or total_count == 0 and NOTHING_TO_PASTE or NOT_SUPPORTED)
		elseif count < total_count then options.show_message(error_message or ("Pasted %d of %d items. The others aren't supported here."):format(count, total_count)) end
	end
	-- more: how many others there were that no item was made of.
	local function paste_board(source, skipped_count, error_message)
		--: is(source, Board); is(skipped_count, Number); is(error_message, Optional(String))
		--: returns()
		local visible_box = options.get_visible_box() or { x = 0, y = 0, w = 0, h = 0 } --: is(visible_box, item_renderer.Box)
		show_paste_result(options.paste(source, visible_box.x + visible_box.w / 2, visible_box.y + visible_box.h / 2), #source.items + skipped_count, error_message)
	end

	local function paste_items(pasted_items, error_message)
		--: is(pasted_items, List(PastedItem)); is(error_message, Optional(String))
		--: returns()
		local board, items, next_y, skipped_count = options.board(), {}, 0, 0 --: is(items, List(Item))
		if not board then return end
		local function supports(feature)
			--: is(feature, String)
			--: returns(Boolean)
			return boards.supports_feature(board, feature)
		end
		local function add_item(content, width, height, link)
			--: is(content, boards.ItemContent); is(width, Number); is(height, Number); is(link, Optional(String))
			--: returns()
			items[#items + 1] = { id = tostring(#items + 1), rectangle = { x = 0, y = next_y, width = width, height = height, turned_radians = 0 }, content = content, metadata = { groups = {}, frame = nil, link = link, is_locked = false },
				style = { color = nil, fill = nil, line_width = nil, opacity = nil, text_size = nil, dash = nil, align = nil, is_rounded = false } }
			next_y = next_y + height + ITEM_GAP
		end
		local function add_text(text, link)
			--: is(text, String); is(link, Optional(String))
			--: returns()
			local item = options.text_item(text)
			item.rectangle.y, item.metadata.link = next_y, link
			items[#items + 1], next_y = item, next_y + item.rectangle.height + ITEM_GAP
		end
		local function add_items_from(index)
			--: is(index, Number)
			--: returns()
			local pasted_item = pasted_items[index]
			if not pasted_item then
				if not items[1] then return show_paste_result(0, skipped_count, error_message) end
				return paste_board({ items = items, supported_features = board.supported_features, background = nil }, skipped_count, error_message)
			end
			local text, link, picture, path, path_on = pasted_item.text, pasted_item.link, pasted_item.picture, pasted_item.path, options.find_board_address
			if not link and text and is_link(text) then link = text end
			if picture and supports("picture") then
				local visible_box = options.get_visible_box()
				local width, height = pasted_item.width_px > 0 and pasted_item.width_px or UNKNOWN_IMAGE_SIDE, pasted_item.height_px > 0 and pasted_item.height_px or UNKNOWN_IMAGE_SIDE
				local scale = visible_box and visible_box.w > 0 and visible_box.h > 0 and math.min(1, MAX_VISIBLE_FRACTION * visible_box.w / width, MAX_VISIBLE_FRACTION * visible_box.h / height) or 1
				add_item({ discriminator = "picture", address = picture, crop = nil, is_mirrored_across = false, is_mirrored_down = false }, width * scale, height * scale, nil)
			elseif path and supports("file") and path_on then
				return path_on(path, function(address, is_vault)
					if address then add_item({ discriminator = "file", address = address, subpath = nil }, LINK_CARD_WIDTH, LINK_CARD_WIDTH, nil) else
						skipped_count = skipped_count + 1
						error_message = error_message or "Can't paste “" .. pasted_item.name .. "”: outside the " .. (is_vault and "vault" or "board's folder") .. "."
					end
					add_items_from(index + 1)
				end)
			elseif path and supports("shape") and supports("shape text") and supports("links") then
				local width, height = options.measure(pasted_item.name, FILE_NAME_TEXT_SIZE)
				add_item({ discriminator = "shape", shape = "rectangle", text = pasted_item.name }, width + 2 * FILE_NAME_PADDING, height + 2 * FILE_NAME_PADDING, create_file_link(path))
			elseif link and supports("links") then add_text(text and text ~= "" and text or link, link)
			elseif link and supports("address") then add_item({ discriminator = "address", address = link }, LINK_CARD_WIDTH, LINK_CARD_HEIGHT, nil)
			elseif text and text ~= "" then add_text(text, nil)
			else skipped_count = skipped_count + 1 end
			add_items_from(index + 1)
		end
		add_items_from(1)
	end

	local function copy_selection()
		--: returns(Boolean)
		local source = options.copy_selected_items()
		if not source then return false end
		local board_text, plain_text = board_copying.write(source), board_copying.text_from_board(source)
		local text_source = plain_text and data_exchange.create_text_source(plain_text) or nil
		local types = { board_copying.TYPE } --: is(types, List(String))
		for _, mime_type in ipairs(text_source and text_source.types or {}) do types[#types + 1] = mime_type end
		options.copy({ types = types, provide_data = function(mime_type, callback)
			if mime_type == board_copying.TYPE then callback(board_text) elseif text_source then text_source.provide_data(mime_type, callback) else callback(nil) end
		end })
		return true
	end
	local function describe_item_count(source)
		--: is(source, Optional(Board))
		--: returns(String)
		local count = source and #source.items or 0
		return count == 1 and "1 item" or ("%d items"):format(count)
	end

	return { copy = function()
		local was_copied = copy_selection()
		if was_copied then options.show_message("Copied: " .. describe_item_count(options.copy_selected_items())) end
		return was_copied
	end, cut_selection = function()
		local source = options.copy_selected_items()
		if not copy_selection() then return false end
		options.remove_selection("cut")
		options.show_message("Cut: " .. describe_item_count(source))
		return true
	end, paste = function()
		options.read_clipboard(function(data_offer)
			local board, read_pasted_items = options.board(), options.read_pasted_items
			if not data_offer or not board then return options.show_message(NOTHING_TO_PASTE) end
			if data_offer.types[board_copying.TYPE] then
				return data_offer.read(board_copying.TYPE, function(text)
					local source = text and board_copying.read(text)
					if source then paste_board(source, 0, nil) else options.show_message(NOTHING_TO_PASTE) end
				end)
			end
			if read_pasted_items then return read_pasted_items(data_offer, boards.supports_feature(board, "picture"), paste_items) end
			if not data_exchange.find_text_type(data_offer.types) then return options.show_message(NOT_SUPPORTED) end
			data_exchange.read_text(data_offer, function(text) paste_items({ { text = text, link = nil, picture = nil, width_px = 0, height_px = 0, path = nil, name = "" } }, nil) end)
		end)
	end }
end

return M
