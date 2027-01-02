-- The data model of a board (also called a canvas or whiteboard): items on a plane, and lines between them. docs/boards.md has the
-- reasons for this design.
--
-- Boards, items and edits are plain data that can be converted to JSON. Don't modify a board: change() returns a new one that shares
-- items with the old one, and numbers() caches its result for each board.
--
-- Lengths are in pixels at 100 % zoom. x increases to the right and y downwards. Both can be negative.
local results = require("results")
local weak = require("web.weak_map")

local M = {}

-- x, y, width, height: The rectangle before it's rotated; x and y are its top left corner.
-- turned_radians: Clockwise rotation around its center.
--: RotatedRectangle = { x = Number, y = Number, width = Number, height = Number, turned_radians = Number }
--: Point = { x = Number, y = Number }
--: Dash = OneOf("dashed", "dotted")
--: Align = OneOf("left", "center", "right")
-- nil means unspecified, so the renderer uses its default. For fill that is no fill, and for dash a solid line.
-- color: Of lines and text. color and fill are "#rrggbb" or a name such as "red". Values from a file aren't validated.
-- opacity: From 0 to 1.
-- text_size: Font size.
--: ItemStyle = { color = Optional(String), fill = Optional(String), line_width = Optional(Number), opacity = Optional(Number), text_size = Optional(Number), dash = Optional(Dash), align = Optional(Align), is_rounded = Boolean }
-- groups: Ids of the groups that contain the item, innermost first. Items in the same group are selected and moved together.
-- frame: Id of the "group" item that contains this item. If the board doesn't support "frames", this is nil, and a "group" item
--   contains the items that lie completely inside its rectangle, except lines.
-- link: Address that is opened by double-clicking the item. Files and web pages open their own address instead.
--: ItemMetadata = { groups = List(String), frame = Optional(String), link = Optional(results.Content(String)), is_locked = Boolean }
--: ShapeKind = OneOf("rectangle", "ellipse", "diamond")
-- is_markdown: The text is Markdown instead of plain text.
-- is_wrapped: The width is fixed and lines are wrapped to fit.
--: Text = { discriminator = "text", text = results.Content(String), is_markdown = Boolean, is_wrapped = Boolean }
-- text: Text inside the shape, or nil if it has none.
--: Shape = { discriminator = "shape", shape = ShapeKind, text = Optional(results.Content(String)) }
-- A file that is shown on the board.
-- address: Path of the file as written in the board's file.
-- subpath: Heading or block within the file, in the notation of the app that wrote it, without the leading "#". nil: the whole file.
--: FileThere = { discriminator = "file", address = results.Content(String), subpath = Optional(results.Content(String)) }
-- A web page. address: Its URL.
--: Address = { discriminator = "address", address = results.Content(String) }
-- A frame around other items; see ItemMetadata.frame. text: Its name, or "" if it has none.
--: Group = { discriminator = "group", text = results.Content(String) }
-- The visible part of an image, in pixels of the image.
-- of_width, of_height: Size of the whole image.
--: Crop = { x = Number, y = Number, width = Number, height = Number, of_width = Number, of_height = Number }
-- address: The image as a data: URL, or nil if the board's file doesn't contain it.
-- crop: nil if the whole image is visible.
-- is_mirrored_across: Mirrored horizontally. is_mirrored_down: Mirrored vertically.
--: Picture = { discriminator = "picture", address = Optional(results.Content(String)), crop = Optional(Crop), is_mirrored_across = Boolean, is_mirrored_down = Boolean }
-- relative_points: Relative to the top left corner of the item's rectangle, which is the bounding box of the points.
-- is_free: Whether this is what Excalidraw calls "freedraw", which is drawn wider than ItemStyle.line_width, instead of "line".
--: Stroke = { discriminator = "stroke", relative_points = List(Point), is_free = Boolean }
-- connected_item_id: The item that this end is attached to. The end follows when that item moves (boards.dependent_edits).
--   nil if it isn't attached.
-- is_aimed: Whether this end is placed where the line between the centers of the two connected items crosses the edge of its item
--   (get_line_endpoints). This only applies to lines with two points.
--: LineEnd = { connected_item_id = Optional(String), has_arrow = Boolean, is_aimed = Boolean }
-- A line or arrow between two ends. Its rectangle is never rotated.
-- relative_points: As in Stroke, from the source to the target.
-- is_square: All segments are horizontal or vertical.
--: Line = { discriminator = "line", relative_points = List(Point), source_end = LineEnd, target_end = LineEnd, text = Optional(results.Content(String)), is_square = Boolean }
-- An item of a type that isn't supported. name: Its type in the board's file.
--: Unknown = { discriminator = "unknown", name = String }
--: ItemContent = OneOf(Text, Shape, FileThere, Address, Group, Picture, Stroke, Line, Unknown)
-- id: Unique on the board.
--: Item = { id = String, rectangle = RotatedRectangle, style = ItemStyle, metadata = ItemMetadata, content = ItemContent }
-- Edits. Each one contains the complete new value, not a difference. An edit changes only its own item: boards.dependent_edits
-- creates the edits for other items that have to change too, such as connected lines.

-- above_item_id: The item is inserted directly in front of the item with this id. "": behind all items. nil, or an id that isn't on
--   the board: in front of all items.
--: Add = { discriminator = "add", item = Item, above_item_id = Optional(String) }
--: Remove = { discriminator = "remove", id = String }
--: RectangleEdit = { discriminator = "place", id = String, rectangle = RotatedRectangle }
--: ContentEdit = { discriminator = "what", id = String, content = ItemContent }
--: StyleEdit = { discriminator = "look", id = String, style = ItemStyle }
--: MetadataEdit = { discriminator = "belongs", id = String, metadata = ItemMetadata }
-- Moves an item in the stacking order. above_item_id: As in Add.
--: OrderEdit = { discriminator = "order", id = String, above_item_id = Optional(String) }
--: Edit = OneOf(Add, Remove, RectangleEdit, ContentEdit, StyleEdit, MetadataEdit, OrderEdit)
-- items: Ordered from back to front.
-- supported_features: What the board's file format can store:
--   each supported discriminator of ItemContent;
--   each supported field of ItemStyle;
--   "turned": rotated items;
--   "free ends": lines whose ends aren't attached to an item;
--   "shape text": text inside shapes;
--   "frames", "groups", "links", "locked": the fields frame, groups, link and is_locked of ItemMetadata;
--   "order": the stacking order.
-- background: Background color, in the same format as ItemStyle.color. nil if unspecified. No edit can change it yet.
--: Board = { items = List(Item), supported_features = List(String), background = Optional(String) }
-- The result of change().
-- inverse_edits: Edits that undo the change when they are applied to the new board in this order.
-- unfit: Edits that weren't applied, because their item doesn't exist, or, for "add", because the id is already used or empty.
--: Changed = { board = Board, inverse_edits = List(Edit), unfit = List(Edit) }
-- format: Name of the file format, such as "excalidraw".
-- content: The text of the file that the board was read from or will be saved as.
--: File = { format = String, content = results.Content(String), board = Board }

-- Returns the two points where the straight line between the centers of two rectangles crosses their edges, first the one on `from`.
-- Ignores their rotation. If a rectangle contains the center of the other one, its point is that center.
function M.get_line_endpoints(from, to)
	--: is(from, RotatedRectangle); is(to, RotatedRectangle)
	--: returns(Point, Point)
	local x, y, far_x, far_y = from.x + from.width / 2, from.y + from.height / 2, to.x + to.width / 2, to.y + to.height / 2
	local dx, dy = far_x - x, far_y - y
	local function out_of(place, sign)
		--: is(place, RotatedRectangle); is(sign, Number)
		--: returns(Point)
		local scale = 1
		if dx ~= 0 then scale = math.min(scale, place.width / 2 / math.abs(dx)) end
		if dy ~= 0 then scale = math.min(scale, place.height / 2 / math.abs(dy)) end
		return { x = place.x + place.width / 2 + sign * dx * scale, y = place.y + place.height / 2 + sign * dy * scale }
	end
	return out_of(from, 1), out_of(to, -1)
end

-- Returns whether the board's file format can store a feature. name: One of Board.supported_features.
function M.supports_feature(board, name)
	--: is(board, Board); is(name, String)
	--: returns(Boolean)
	for _, one in ipairs(board.supported_features) do if one == name then return true end end
	return false
end

local known = weak.create() --: is(known, weak.WeakTable(Board, Map(String, Number)))
-- Returns a map from the id of each item to its index in board.items. The map is cached for each board.
function M.numbers(board)
	--: is(board, Board)
	--: returns(Map(String, Number))
	local cached = known.get(board)
	if cached then return cached end
	local all = {} --: is(all, Map(String, Number))
	for i, one in ipairs(board.items) do all[one.id] = i end
	known.set(board, all)
	return all
end

-- Returns a copy of the item with one field replaced by the edit, and the edit that undoes this.
local function with(item, edit)
	--: is(item, Item); is(edit, OneOf(RectangleEdit, ContentEdit, StyleEdit, MetadataEdit))
	--: returns(Item, Edit)
	local new = { id = item.id, rectangle = item.rectangle, style = item.style, metadata = item.metadata, content = item.content } --: is(new, Item)
	if edit.discriminator == "place" then
		new.rectangle = edit.rectangle
		return new, { discriminator = "place", id = item.id, rectangle = item.rectangle }
	elseif edit.discriminator == "what" then
		new.content = edit.content
		return new, { discriminator = "what", id = item.id, content = item.content }
	elseif edit.discriminator == "look" then
		new.style = edit.style
		return new, { discriminator = "look", id = item.id, style = item.style }
	end
	new.metadata = edit.metadata
	return new, { discriminator = "belongs", id = item.id, metadata = item.metadata }
end

-- Applies edits in order and returns the new board. It shares all unchanged items with the old board.
function M.change(board, edits)
	--: is(board, Board); is(edits, List(Edit))
	--: returns(Changed)
	-- The stacking order as a doubly linked list of ids, so that items can be moved without shifting the others. above[id] is the
	-- next item in front, below[id] the next one behind. "" marks both ends: above[""] is the backmost item, below[""] the frontmost.
	local all, above, below, last = {}, {}, {}, ""
	--: is(all, Map(String, Item)); is(above, Map(String, String)); is(below, Map(String, String))
	for _, one in ipairs(board.items) do
		all[one.id], above[last], below[one.id], last = one, one.id, last, one.id
	end
	above[last], below[""] = "", last
	local function take_out(id)
		--: is(id, String)
		--: returns(String)
		local up, down = above[id] or "", below[id] or ""
		above[down], below[up] = up, down
		return down
	end
	local function put_in(id, down)
		--: is(id, String); is(down, Optional(String))
		--: returns()
		if not down or down ~= "" and not all[down] or down == id then down = below[""] or "" end
		local up = above[down] or ""
		above[down], below[id], above[id], below[up] = id, down, up, id
	end
	local undone, unfit = {}, {} --: is(undone, List(Edit)); is(unfit, List(Edit))
	for _, edit in ipairs(edits) do
		if edit.discriminator == "add" then
			local id = edit.item.id
			if id == "" or all[id] then unfit[#unfit + 1] = edit continue end
			put_in(id, edit.above_item_id)
			all[id] = edit.item
			undone[#undone + 1] = { discriminator = "remove", id = id }
			continue
		end
		local id = edit.id
		local item = all[id]
		if not item then unfit[#unfit + 1] = edit
		elseif edit.discriminator == "remove" then
			undone[#undone + 1] = { discriminator = "add", item = item, above_item_id = take_out(id) }
			all[id] = nil
		elseif edit.discriminator == "order" then
			undone[#undone + 1] = { discriminator = "order", id = id, above_item_id = take_out(id) }
			put_in(id, edit.above_item_id)
		else all[id], undone[#undone + 1] = with(item, edit) end
	end
	local items, back, id = {}, {}, above[""] or "" --: is(items, List(Item)); is(back, List(Edit))
	while id ~= "" do
		local one = all[id]
		if one then items[#items + 1] = one end
		id = above[id] or ""
	end
	for i = #undone, 1, -1 do
		local one = undone[i]
		if one then back[#back + 1] = one end
	end
	return { board = { items = items, supported_features = board.supported_features, background = board.background }, inverse_edits = back, unfit = unfit }
end

-- Returns a shorter list of edits with the same result. For each item, only the last "place", "what", "look" and "belongs" edit is
-- kept. All other edits are kept.
function M.merged(edits)
	--: is(edits, List(Edit))
	--: returns(List(Edit))
	local later, back, out = {}, {}, {} --: is(later, Set(String)); is(back, List(Edit)); is(out, List(Edit))
	for i = #edits, 1, -1 do
		local one = edits[i]
		if not one then break end
		if one.discriminator == "place" or one.discriminator == "what" or one.discriminator == "look" or one.discriminator == "belongs" then
			local key = one.discriminator .. " " .. one.id
			if later[key] then continue end
			later[key] = true
		else end
		back[#back + 1] = one
	end
	for i = #back, 1, -1 do
		local one = back[i]
		if one then out[#out + 1] = one end
	end
	return out
end

return M
