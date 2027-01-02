-- Copying, cutting and pasting on a board: that of a file (pdog.viewers.board), or what is drawn over an image (drawings.image_drawing).
-- Content from other programs becomes items.
local boards = require("boards.board")
local board_copying = require("boards.copying")
local item_renderer = require("boards.item_renderer")
local percent_encoding = require("web.percent_encoding")
local data_exchange = require("window.data_exchange")
local text_operations = require("unicode.text_operations")

local M = {}

--: local Board = boards.Board
--: local Item = boards.Item
-- What another program offers. The item is made from the first of these that is given and that the board supports: image_data_url, path,
-- link, text. With none of them, it's something that no board can have.
-- link: the address of a web page. Then text is what the link is called. path: of a file on this computer. name: of the file, or "".
-- width_px, height_px: of the image; 0: unknown.
--: PastedItem = {
--:   text = Optional(String), link = Optional(String), image_data_url = Optional(String), width_px = Number, height_px = Number,
--:   path = Optional(String), name = String,
--: }
-- (data_offer, embeds_images, callback): reads what another program offers. embeds_images: files that are images are read as images.
-- callback(pasted_items, error_message): error_message says why some are missing.
--: ReadPastedItems = Function({ data_exchange.DataOffer, Boolean, Function({ List(PastedItem), Optional(String) }, {}) }, {})
-- get_board(): nil: there is none now.
-- get_visible_box(): in units of the board. Pasted items are centered in it. nil: nothing was drawn yet.
-- copy_selected_items, remove_selection, paste_board, create_text_item: of drawings.drawing_tools.
-- remove_selection(edit_name): edit_name: what the user did, such as "cut"; nil: "delete".
-- read_clipboard(callback): calls back with the content of the clipboard, or nil.
-- read_pasted_items: nil: only the text that another program offers is pasted.
-- find_board_address(path, callback): calls back with the address under which this board has the file with this path, or nil if it can't
-- have it, and with whether its addresses begin at a vault instead of at its folder. nil: this board can't have files.
--: DrawingClipboardOptions = {
--:   get_board = Function({}, { Optional(Board) }),
--:   get_visible_box = Function({}, { Optional(item_renderer.Box) }),
--:   copy_selected_items = Function({}, { Optional(Board) }),
--:   remove_selection = Function({ Optional(String) }, {}),
--:   paste_board = Function({ Board, Number, Number }, { Number }),
--:   create_text_item = Function({ String }, { Item }),
--:   measure_text = Function({ String, Number }, { Number, Number }),
--:   write_clipboard = Function({ data_exchange.DataSource }, {}),
--:   read_clipboard = Function({ data_exchange.DataOfferCallback }, {}),
--:   show_message = Function({ String }, {}),
--:   read_pasted_items = Optional(ReadPastedItems),
--:   find_board_address = Optional(Function({ String, Function({ Optional(String), Boolean }, {}) }, {})),
--: }
--: is_data_type(DrawingClipboardOptions)
-- copy_selection() and cut_selection() return whether something was selected.
-- paste_offered_board_data(offer, on_read_finished): adds what is offered, such as by a drop, as paste() adds what is on the clipboard. on_read_finished(): the offer isn't needed any more
--: DrawingClipboard = { copy_selection = Function({}, { Boolean }), cut_selection = Function({}, { Boolean }), paste = Function({}, {}), paste_offered_board_data = Function({ data_exchange.DataOffer, Function({}, {}) }, {}) }

local NOTHING_TO_PASTE, NOT_SUPPORTED = "Nothing to paste.", "Can't paste: not supported here."
-- In units of the board: the distance between items that are pasted together, the padding around a file name in its box, the size of a
-- link's card, and the sides of an image whose size is unknown.
local ITEM_GAP, FILE_NAME_PADDING, LINK_CARD_WIDTH, LINK_CARD_HEIGHT, UNKNOWN_IMAGE_SIDE = 20, 16, 320, 80, 200
-- A pasted image takes at most this fraction of the visible width and height.
local MAX_VISIBLE_FRACTION = 0.6
-- As boards.item_renderer draws the text in a box.
local FILE_NAME_TEXT_SIZE = 20
-- The image types that Excalidraw can embed.
local IMAGE_MIME_TYPES = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif", webp = "image/webp", svg = "image/svg+xml", avif = "image/avif", bmp = "image/bmp" } --: is(IMAGE_MIME_TYPES, Map(String, String))

-- Returns the type of an image that a board can embed, by its file name.
function M.find_image_mime_type(name)
	--: is(name, String)
	--: returns(Optional(String))
	return IMAGE_MIME_TYPES[text_operations.lowercase_ascii(name:match("%.([^./]+)$") or "")]
end

local function is_link(text)
	--: is(text, String)
	--: returns(Boolean)
	return text:find("^https?://%S+$") ~= nil
end

-- Returns a link that leads to the file from anywhere.
local function create_file_link(path)
	--: is(path, String)
	--: returns(String)
	local link = "" --: is(link, String)
	-- pdog.board_files encodes the names of a path in the same way.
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
	-- skipped_count: how many pasted items became no item of the board.
	local function paste_board(source, skipped_count, error_message)
		--: is(source, Board); is(skipped_count, Number); is(error_message, Optional(String))
		--: returns()
		local visible_box = options.get_visible_box() or { x = 0, y = 0, w = 0, h = 0 } --: is(visible_box, item_renderer.Box)
		show_paste_result(options.paste_board(source, visible_box.x + visible_box.w / 2, visible_box.y + visible_box.h / 2), #source.items + skipped_count, error_message)
	end

	local function paste_items(pasted_items, error_message)
		--: is(pasted_items, List(PastedItem)); is(error_message, Optional(String))
		--: returns()
		local board, items, next_y, skipped_count = options.get_board(), {}, 0, 0 --: is(items, List(Item))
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
			local item = options.create_text_item(text)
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
			local text, link, picture, path, path_on = pasted_item.text, pasted_item.link, pasted_item.image_data_url, pasted_item.path, options.find_board_address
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
				local width, height = options.measure_text(pasted_item.name, FILE_NAME_TEXT_SIZE)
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
		for _, mime_type in ipairs(text_source and text_source.media_types or {}) do types[#types + 1] = mime_type end
		options.write_clipboard({ media_types = types, provide_data = function(mime_type, callback)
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

	local function paste_offered_board_data(data_offer, on_read_finished)
		--: is(data_offer, Optional(data_exchange.DataOffer)); is(on_read_finished, Function({}, {}))
		--: returns()
		local board, read_pasted_items = options.get_board(), options.read_pasted_items
		if not data_offer or not board then
			on_read_finished()
			return options.show_message(NOTHING_TO_PASTE)
		end
		if data_offer.media_types[board_copying.TYPE] then
			return data_offer.read(board_copying.TYPE, function(text)
				on_read_finished()
				local source = text and board_copying.read(text)
				if source then paste_board(source, 0, nil) else options.show_message(NOTHING_TO_PASTE) end
			end)
		end
		if read_pasted_items then
			return read_pasted_items(data_offer, boards.supports_feature(board, "picture"), function(pasted_items, error_message)
				on_read_finished()
				paste_items(pasted_items, error_message)
			end)
		end
		if not data_exchange.find_text_type(data_offer.media_types) then
			on_read_finished()
			return options.show_message(NOT_SUPPORTED)
		end
		data_exchange.read_text(data_offer, function(text)
			on_read_finished()
			paste_items({ { text = text, link = nil, image_data_url = nil, width_px = 0, height_px = 0, path = nil, name = "" } }, nil)
		end)
	end

	return { paste_offered_board_data = paste_offered_board_data, copy_selection = function()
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
		options.read_clipboard(function(data_offer) paste_offered_board_data(data_offer, function() end) end)
	end }
end

return M
