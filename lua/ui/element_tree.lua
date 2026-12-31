-- Keeps the state behind a UI description between updates: identities, sizes, drawings, and which parts have to
-- be rebuilt. It also draws. input.lua dispatches events to the elements.
--
--   tree.new(options) -> ui
--   ui:update(now): rebuilds what has changed. ui:draw(surface) -> the device rectangles that were drawn; the surface has to contain
--     the result of the previous call
--   ui:resize(w, h, scale); ui:set_active(active): whether the window has the keyboard focus
--   ui:set_focus(path, by_key); ui:point(hovered, pressed): the paths of the hovered and the pressed element
--   ui:scroll(path, dy, dx) -> whether that view has moved, down and to the right
--   ui:show(path) -> whether this element or item exists; scrolls it into view
--   tree.step(key), tree.key_of(step): convert between a key and a component of a path
--   ui:take_errors() -> the errors since the last call, as text: a part that failed (it still shows its previous
--     content), or two elements with the same name
--   ui:close(): it isn't used any more. Without this, whatever its parts have read would keep telling them, and keep all that they hold
--   ui:missed() -> what a part or a view should show but doesn't, because something was read or written without reporting
--     it. It rebuilds everything, so it's for tests; ui/test_window.lua calls it each time.
local changes = require("object_store.change_tracking")
local display = require("draw.display_list")
local editor = require("text.editor")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local elements = require("ui.elements")
local harfbuzz = require("text.harfbuzz")
local keeping = require("ui.persistent_state")
local looks = require("ui.style_sheets")
local layouts = require("text.layout")
local percent = require("web.percent_encoding")
local pieces = require("text.piece_tree")
local place = require("ui.scroll_position")
local heights = require("ui.item_height_estimates")
local states = require("ui.interaction_state")
local texts = require("unicode.text_operations")
local region = require("draw.region")
local shapes = require("draw.shape")

--: extends(layouts.Layout, display.RecordableTextLayout)

local M = {}

local floor, ceil, max, min, abs, huge = math.floor, math.ceil, math.max, math.min, math.abs, math.huge

local Node = {}
Node.__index = Node

-- kept: where focus and scroll positions are stored; each window has its own. w, h: logical pixels; scale: device
-- pixels per logical pixel.
-- opens: the window has just been opened, so an element in it gets the focus, and shows it, as if the user had pressed Tab.
-- clear: the window is transparent where nothing is drawn.
--: Options = {
--:   opens = Optional(Boolean), person = elements.UserPreferences, kept = keeping.UiState, root = Function({ String }, { elements.Element }),
--:   w = Number, h = Number, scale = Number,
--: }

--: Twins = { one = Node, other = Node }
-- State shared by all nodes of a UI.
--   waiting: parts to rebuild; unfilled: views to fill again. by_path: the newest node of each path.
--   damage: what has to be drawn again, device pixels; spoiled: the number of these rectangles. stale: whether anything may look
--   different. came_from: which element had the focus before the current one. twins: elements that may have the same path.
--   wants: which element has requested the focus; show: which one has got it by keyboard and has to be scrolled into view. child(node): the node as seen by arrangements.
--   tops: the groups above the others, oldest first. opened: a modal one that is new.
--   wholes: the number of groups that are drawn as one picture.
--   guests: the parts with a ui.persistent_state of their own, by path.
--   is_anew: the root or the page was rebuilt since the last update. sized: the number of resizes.
--   page: the path of the part that has the page: how much room that has is what a look's `below` and `above` mean.
--: Hub = {
--:   page = Optional(String), guests = Map(String, elements.NestedUiContext), opens = Boolean, is_anew = Boolean, sized = Number,
--:   wholes = Number, tops = List(Node), opened = Optional(Node), person = elements.UserPreferences, kept = keeping.UiState, waiting = List(Node),
--:   unfilled = List(Node), by_path = Map(String, Node), damage = List(region.PixelBounds), spoiled = Number, stale = Boolean,
--:   scale = Number, focus = Optional(String), by_key = Boolean, active = Boolean, hovered = Optional(String), pressed = Optional(String),
--:   came_from = Map(String, String), errors = List(String), twins = List(Twins), wants = Optional(String), show = Optional(String),
--:   made = Number, longs = Set(Node), child = Function({ Node }, { elements.LayoutChild }), state = states.InteractionState,
--: }

-- State of views.
--   items: the existing item nodes, by key. at: the scroll position; place: the same, shared with others. version: the last processed version of the place's
--     changes. first, last: the indexes of the visible items; was_first: the first one that began in the visible area when `reveal` was set.
--   pass: the number of times it was filled. due: it has to be filled again; filling: that is in progress. reveal: the key of an item to scroll into view.
--   sheet, sized: elements.View's holds, and hub.sized, at the time when it got its height. over, under: as in elements.Room. is_moved: it's being placed so that its content stays in place, even beyond its beginning or end. has_gone: it's being filled because it was scrolled.
--   past_end: somebody scrolled a text further than its estimated end; it stays at the end while the lines there turn out higher.
--: Seen = {
--:   framed = Optional(Framed), high = heights.ItemHeightEstimates, wide = Number, past_end = Boolean, sheet = Optional(looks.StyleSheet), sized = Number,
--:   over = Number, under = Number, is_moved = Boolean, has_gone = Boolean, items = Map(String, Node), at = place.ScrollAnchor,
--:   place = place.ScrollPosition, version = Number, first = Number, last = Number, was_first = Optional(Number), count = Number, pass = Number,
--:   due = Boolean, filling = Boolean, reveal = Optional(String),
--: }

-- Paths and names --------------------------------------------------------------

-- An element without a name isn't part of the paths below it, so adding or removing one around other elements doesn't change their
-- identity. Its key is its position among its siblings.
local UNNAMED = "\1"
-- The key of a placeholder for an item that isn't loaded, before its index.
local ABSENT = "\2"

local function step(key)
	--: is(key, String)
	--: returns(String)
	return (key:gsub("[%%/#%c]", function(c) return ("%%%02X"):format(c:byte() or 0) end))
end

local key_of = percent.decode

local function is_in(path, outer)
	--: is(path, String)
	--: is(outer, String)
	--: returns(Boolean)
	return path:sub(1, #outer + 1) == outer .. "/"
end

-- Nodes --------------------------------------------------------------------------

-- The position where something was last drawn.
-- What is drawn over a view while items are chosen with a frame: at: relative to the view.
--: Framed = { at = Drawn, list = display.DisplayList }
--: Drawn = { x = Number, y = Number, w = Number, h = Number }
-- State of editable texts. slide: how far the text is scrolled to the left to show the caret, or less than 0 for line numbers; top, bottom: which part of a multiline
-- text is in the node's list. stamp: of the field when the caret was last scrolled into view.
-- aside: the column of the base, if it's shown beside this text (text.comparison): where its text begins, where it ends, and where the column of this text begins.
--: Aside = { left = Number, finish = Number, other = Number }
-- across: how far a text whose lines aren't wrapped is scrolled sideways; nil: they are.
-- drop: where in the text something that is held over it would be inserted.
--: Typing = {
--:   drop = Optional(Number), slide = Number, across = Optional(Number), aside = Optional(Aside), top = Number, bottom = Number,
--:   stamp = Optional(Number),
--: }

local function typing_of(node)
	--: is(node, Node)
	--: returns(Typing)
	local typing = node.typing
	if not typing then
		typing = { drop = nil, slide = 0, across = nil, aside = nil, top = 0, bottom = 0, stamp = nil }
		--: is(typing, Typing)
		node.typing = typing
	end
	return typing
end

local function above_of(el)
	--: is(el, elements.Element)
	--: returns(Optional(elements.OverlayPlacement))
	if el.discriminator == "group" then return el.overlay end
	return nil
end

-- Whether an arrangement can ignore this node.
local function is_above(node)
	--: is(node, Node)
	--: returns(Boolean)
	local child = node.nodes[1]
	return above_of(node.el) ~= nil or node.el.discriminator == "part" and child ~= nil and is_above(child)
end

-- The outermost element with an `is`.
local function speaker(node)
	--: is(node, Node)
	--: returns(Optional(Node))
	if node.el.control then return node end
	for _, child in ipairs(node.nodes) do
		local found = speaker(child)
		if found then return found end
	end
	return nil
end

local function is_one(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "group" and el.is_merged_with_inner_control == true
end

local function is_felt(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "group" and el.is_hover_tracked == true
end

local function lies_inside(node, outer)
	--: is(node, Optional(Node))
	--: is(outer, Node)
	--: returns(Boolean)
	while node do
		if node == outer then return true end
		node = node.parent
	end
	return false
end

local function rect_of(at, scale)
	--: is(at, Drawn)
	--: is(scale, Number)
	--: returns(region.PixelBounds)
	-- Drawings can extend one pixel beyond their box if it isn't aligned to pixels.
	return { floor(at.x * scale) - 2, floor(at.y * scale) - 2, ceil((at.x + at.w) * scale) + 2, ceil((at.y + at.h) * scale) + 2 }
end

-- The maximum number of separate rectangles to draw again; more are combined into one.
local APART = 64

-- Marks this area to be drawn again.
local function spoil(hub, at)
	--: is(hub, Hub)
	--: is(at, Drawn)
	--: returns()
	local damage, r = hub.damage, rect_of(at, hub.scale)
	hub.spoiled, hub.stale = hub.spoiled + 1, true
	local all = damage[1]
	if hub.spoiled < APART or not all then return region.add_rect(damage, r) end
	for i = #damage, 1, -1 do
		local d = damage[i]
		if d then all = { min(all[1], d[1]), min(all[2], d[2]), max(all[3], d[3]), max(all[4], d[4]) } end
		damage[i] = nil
	end
	damage[1] = { min(all[1], r[1]), min(all[2], r[2]), max(all[3], r[3]), max(all[4], r[4]) }
end

local function no_nodes()
	local nodes = {}
	--: is(nodes, List(Node))
	return nodes
end

-- path: its identity. name: that of the nearest named element, including itself.
local function new_node(hub, parent, key, el)
	--: is(hub, Hub)
	--: is(parent, Optional(Node))
	--: is(key, String)
	--: is(el, elements.Element)
	--: returns(Node)
	local above, path, name = parent and parent.name or "", "", ""
	if key:sub(1, 1) == UNNAMED then
		path, name = (parent and parent.path or "") .. "/#" .. key:sub(2), above
	elseif parent then
		path = above .. "/" .. step(key)
		name = path
	end
	-- x, y: relative to the parent; y is -huge for an item that exists but isn't visible. given_w, given_h: the available space for
	-- which w and h were computed, -1 for unlimited; fits: whether they're still valid. narrow, wide: -1 if unknown. sx, sy: the last
	-- position on the screen. back: what had the focus when a group above the others was opened. part: which part of a drawing was visible.
	-- Scrolling creates thousands of these, and a table with more than 32 fields takes twice as much memory.
	local node = setmetatable({ hub = hub, parent = parent, key = key, path = path, name = name, el = el, nodes = no_nodes(),
		x = 0, y = 0, w = 0, h = 0, given_w = -1, given_h = -1, fits = false, narrow = -1, wide = -1, layout = nil, list = nil,
		reader = nil, seen = nil, typing = nil, drawn = nil, whole = nil, cuts = nil, pass = 0, back = nil, sx = -huge, sy = 0, part = nil }, Node)
	--: is(node.part, Optional(controls.Box))
	local before = hub.by_path[path]
	-- Usually the old node is removed right after this; update() checks that.
	if before then hub.twins[#hub.twins + 1] = { one = before, other = node } end
	hub.by_path[path] = node
	hub.made = hub.made + 1
	return node
end

local function as_of(el)
	--: is(el, elements.Element)
	--: returns(Optional(elements.GroupEffects))
	if el.discriminator == "group" then return el.effects end
	return nil
end

local function clip_of(el)
	--: is(el, elements.Element)
	--: returns(Optional(elements.ClipBorder))
	if el.discriminator == "group" then return el.clip_border end
	return nil
end

local function grows(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "view" and el.should_fit_content == true
end

-- Whether the height of its items affects the layout around it.
local function tells(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "view" and (el.should_fit_content or el.reports_content_height) == true
end

-- Marks the view to be filled again. Repeated calls have no further effect.
local function refill(node)
	--: is(node, Node)
	--: returns()
	local seen = node.seen
	if not seen or seen.due then return end
	seen.due = true
	node.hub.unfilled[#node.hub.unfilled + 1] = node
end

-- Its size may have changed, and with it those of its ancestors, up to the next view whose size doesn't depend on its
-- content.
local function unfit(node)
	--: is(node, Node)
	--: returns()
	node.narrow, node.fits = -1, false
	if above_of(node.el) then return end
	-- Don't stop at an ancestor that is already marked: a view may have stopped this below its own ancestors earlier.
	local above = node.parent
	while above do
		local seen = above.seen
		-- Changes while a view is being filled are included in the current measurement, so its ancestors stay valid.
		if seen and seen.filling then return end
		if seen then
			refill(above)
			if not tells(above.el) then return end
		end
		above.fits, above.narrow = false, -1
		if above_of(above.el) then return end
		above = above.parent
	end
end

-- The innermost guest that the element at path is in, the path of its part, and the path from there on.
local function guest_at(hub, path)
	--: is(hub, Hub)
	--: is(path, String)
	--: returns(Optional(elements.NestedUiContext), String, String)
	local found, at = nil, "" --: is(found, Optional(elements.NestedUiContext))
	for of, guest in pairs(hub.guests) do
		if (not found or #of > #at) and texts.starts(path, of .. "/") then found, at = guest, of end
	end
	return found, at, path:sub(#at + 1)
end

-- Whether an element at path may get the focus because it asks for it.
local function may_ask(hub, path)
	--: is(hub, Hub)
	--: is(path, String)
	--: returns(Boolean)
	local guest, at = guest_at(hub, path)
	return not guest or not guest.is_quiet or hub.focus ~= nil and texts.starts(hub.focus, at .. "/")
end

-- The node is now above the others, or no longer is.
local function raise(node, up)
	--: is(node, Node)
	--: is(up, Boolean)
	--: returns()
	local hub, tops = node.hub, {}
	--: is(tops, List(Node))
	for _, top in ipairs(hub.tops) do
		if top ~= node then tops[#tops + 1] = top end
	end
	if up then tops[#tops + 1] = node end
	hub.tops = tops
	local focus, is = hub.focus, node.el.control
	if up then
		node.back = focus
		if is and is.is_modal then hub.opened = node end
	-- If a submenu closes together with its parent menu, the parent has already restored the focus.
	elseif focus and node.back and hub.by_path[node.back] and lies_inside(hub.by_path[focus], node) then
		hub.came_from[focus] = node.back
	end
end

local function drop(node)
	--: is(node, Node)
	--: returns()
	local hub, seen = node.hub, node.seen
	if above_of(node.el) then raise(node, false) end
	if as_of(node.el) then hub.wholes = hub.wholes - 1 end
	if node.reader then changes.forget(node.reader) end
	if node.drawn then spoil(hub, node.drawn) end
	local is_last = hub.by_path[node.path] == node
	if is_last then
		hub.by_path[node.path] = nil
		local guest, _, name = guest_at(hub, node.path)
		if seen then
			if guest then guest.discard_state(name) else hub.kept:release_scroll_position(node.path) end
		end
	end
	hub.made = hub.made - 1
	node.parent = nil
	if seen then
		for _, child in pairs(seen.items) do drop(child) end
	else
		for _, child in ipairs(node.nodes) do drop(child) end
	end
	if is_last and node.el.discriminator == "part" then hub.guests[node.path] = nil end
end

local function guest_of(el)
	--: is(el, elements.Element)
	--: returns(Optional(elements.NestedUiContext))
	if el.discriminator == "part" then return el.nested_ui_context end
	return nil
end

local function same_args(a, b)
	--: is(a, List(Number))
	--: is(b, List(Number))
	--: returns(Boolean)
	if #a ~= #b then return false end
	for i, v in ipairs(a) do
		if b[i] ~= v then return false end
	end
	return true
end

local settle

-- The node for el at this position: the previous one if it has the same kind and name.
local function node_for(hub, parent, old, key, el)
	--: is(hub, Hub)
	--: is(parent, Optional(Node))
	--: is(old, Optional(Node))
	--: is(key, String)
	--: is(el, elements.Element)
	--: returns(Node)
	if old and old.el.discriminator == el.discriminator and old.key == key and guest_of(old.el) == guest_of(el) then
		local before = old.el
		if before ~= el then
			old.el = el
			settle(old, before)
		end
		return old
	end
	if old then drop(old) end
	local node = new_node(hub, parent, key, el)
	settle(node, nil)
	return node
end

local function set_children(node, children)
	--: is(node, Node)
	--: is(children, List(elements.Element))
	--: returns()
	local old, nodes, changed = node.nodes, no_nodes(), #children ~= #node.nodes
	local by_key = nil
	--: is(by_key, Optional(Map(String, Node)))
	for i, el in ipairs(children) do
		local key, before = el.key or UNNAMED .. i, old[i]
		if not before or before.key ~= key then
			changed = true
			if not by_key then
				by_key = {}
				for _, n in ipairs(old) do by_key[n.key] = n end
			end
			before = by_key[key]
		end
		if before and before.el.discriminator ~= el.discriminator then changed = true end
		nodes[i] = node_for(node.hub, node, before, key, el)
	end
	if not changed then return end
	node.nodes = nodes
	local stays = {}
	--: is(stays, Map(Node, Boolean))
	for _, n in ipairs(nodes) do stays[n] = true end
	for _, n in ipairs(old) do
		if not stays[n] and n.parent then drop(n) end
	end
	unfit(node)
end

local function nothing() end
--: is(nothing, elements.DrawFunction)

-- Rebuilds a part.
local function make(node)
	--: is(node, Node)
	--: returns()
	local el, hub, reader = node.el, node.hub, node.reader
	if el.discriminator ~= "part" then return end
	hub.stale = true
	if not reader then
		reader = changes.reader(function() hub.waiting[#hub.waiting + 1] = node end)
		node.reader = reader
	end
	local result, error_message = changes.track_reads(reader, function() return el.create_element(el.argument) end)
	-- A window puts a frame around its page, so that isn't always the root.
	local is_page = false --: is(is_page, Boolean)
	if result and result.discriminator == "part" then is_page = result.is_page_root == true and not guest_at(hub, node.path .. "/") else end
	if is_page then hub.page = node.path end
	if not node.parent or is_page then hub.is_anew = true end
	if not result then
		hub.errors[#hub.errors + 1] = node.path .. ": " .. (error_message or "")
		if node.nodes[1] then return end
		result = { discriminator = "drawing", draw = nothing, draw_arguments = {}, width = 0, height = 0 }
		--: is(result, elements.Element)
	end
	set_children(node, { result })
end

-- before: the state of the view when it used a different place.
local function new_seen(node, at, before)
	--: is(node, Node)
	--: is(at, place.ScrollPosition)
	--: is(before, Optional(Seen))
	--: returns()
	local items = before and before.items or {}
	--: is(items, Map(String, Node))
	local seen = { high = heights.new(), wide = -1, past_end = false, sheet = nil, sized = 0, over = 0, under = 0, is_moved = false, has_gone = false, items = items, at = at:get_scroll_anchor(), place = at, version = at.changes.version, first = 1, last = 0, was_first = nil,
		count = 0, pass = before and before.pass or 0, due = before ~= nil and before.due, filling = false, reveal = nil }
	--: is(seen, Seen)
	node.seen = seen
	node.reader = node.reader or changes.reader(function()
		refill(node)
		if tells(node.el) then unfit(node) end
	end)
end

-- Whether its drawing depends on the status of the element that it belongs to: drawings receive it, and fields show a caret.
local function shows_state(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	return el.discriminator == "drawing" or el.discriminator == "text" and el.editor ~= nil
end

-- Draws the parts again that show the status of the element at path.
-- active: only those of the view's item with this key.
local function restate(hub, path, active)
	--: is(hub, Hub)
	--: is(path, Optional(String))
	--: is(active, Optional(String))
	--: returns()
	local node = path and hub.by_path[path]
	if not node then return end
	hub.stale = true
	local function again(one)
		--: is(one, Node)
		--: returns()
		if shows_state(one.el) then one.list = nil end
		for _, child in ipairs(one.nodes) do
			if not child.el.control then again(child) end
		end
	end
	local items, is = node.seen and node.seen.items, node.el.control
	local key = active or is and is.active_item_key
	local item = items and key and items[key]
	if item then
		local owner = item
		while not owner.el.control and #owner.nodes == 1 do owner = owner.nodes[1] or owner end
		again(owner)
	end
	if active then return end
	again(node)
	local around = node.parent
	while around and not around.el.control do
		if is_one(around.el) then again(around) end
		around = around.parent
	end
end

local function settle_text(node, el, old)
	--: is(node, Node)
	--: is(el, elements.TextElement)
	--: is(old, Optional(elements.Element))
	--: returns()
	if not old or old.discriminator ~= "text" then return end
	local other = el.text ~= old.text or el.style ~= old.style or el.editor ~= old.editor or el.highlighted_ranges ~= old.highlighted_ranges
	if other or el.color ~= old.color or el.highlight_revision ~= old.highlight_revision or el.highlight_colors ~= old.highlight_colors or el.text_halo ~= old.text_halo then node.list = nil end
	if other or el.line_number_color ~= old.line_number_color or el.display_options ~= old.display_options or el.editor_revision ~= old.editor_revision or el.caret_color ~= old.caret_color or el.selection_color ~= old.selection_color or el.selection_outline_color ~= old.selection_outline_color then
		node.list = nil
		if el.editor and el.editor.edited_text.multiline then unfit(node) end
	end
	if not other then return end
	node.layout = nil
	-- The size of a single-line field doesn't depend on its text.
	if not el.editor or el.editor ~= old.editor or el.style ~= old.style then unfit(node) end
end

local function settle_drawing(node, el, old)
	--: is(node, Node)
	--: is(el, elements.DrawingElement)
	--: is(old, Optional(elements.Element))
	--: returns()
	if not old or old.discriminator ~= "drawing" then return end
	if el.width ~= old.width or el.height ~= old.height then unfit(node) end
	if el.draw ~= old.draw or not same_args(el.draw_arguments, old.draw_arguments) then node.list = nil end
end

-- Whether a group places its children as before, a part is made as before, or a view shows the same.
local function same_way(el, old)
	--: is(el, elements.Element)
	--: is(old, Optional(elements.Element))
	--: returns(Boolean)
	if not old then return false end
	if el.discriminator == "group" and old.discriminator == "group" then return el.layout_manager == old.layout_manager and el.min_width_px == old.min_width_px and el.empty_width_px == old.empty_width_px end
	if el.discriminator == "part" and old.discriminator == "part" then return el.create_element == old.create_element and el.argument == old.argument end
	if el.discriminator == "view" and old.discriminator == "view" then
		return el.create_item_element == old.create_item_element and el.item_source == old.item_source and el.scrolling_layout == old.scrolling_layout and el.should_fit_content == old.should_fit_content and el.reports_content_height == old.reports_content_height
	end
	return false
end

local function settle_view(node, el, old)
	--: is(node, Node)
	--: is(el, elements.ViewElement)
	--: is(old, Optional(elements.Element))
	--: returns()
	local is, seen, was = el.control, node.seen, old and old.control
	local guest, _, name = guest_at(node.hub, node.path)
	local spot = el.scroll_position or guest and guest.get_scroll_position(name) or node.hub.kept:get_scroll_position(node.path)
	if old and (tells(el) or tells(old)) and not same_way(el, old) then unfit(node) end
	local item = seen and seen.items.all
	if el.single_element and seen and item then
		local child = node_for(node.hub, node, item, "all", el.single_element)
		if child ~= item then seen.items.all, child.y, child.pass = child, huge, seen.pass end
	end
	if not seen or seen.place ~= spot then new_seen(node, spot, seen) end
	seen = node.seen
	if seen and is and was and was.active_item_key ~= is.active_item_key then
		-- The active item is drawn like a focused one, so both items have to be drawn again.
		restate(node.hub, node.path, was.active_item_key)
		restate(node.hub, node.path, is.active_item_key)
	end
	if seen and is and is.active_item_key and was and (was.active_item_key ~= is.active_item_key or was.scroll_request_id ~= is.scroll_request_id) then
		-- Remember the first item now, because the view may be filled again before the item is revealed.
		seen.reveal, seen.was_first = is.active_item_key, seen.first
		for n, child in ipairs(node.nodes) do
			if child.y > -1 then
				seen.was_first = seen.first + n - 1
				break
			end
		end
	end
	-- A view that was only moved keeps the user's scroll position. A new one scrolls to its active item.
	if seen and is and is.active_item_key and not was and (is.is_focus_requested or is.should_reveal_active_item) then seen.reveal = is.active_item_key end
	refill(node)
end

local function same_under(a, b)
	--: is(a, Optional(elements.GroupBackdrop))
	--: is(b, Optional(elements.GroupBackdrop))
	--: returns(Boolean)
	if not a or not b then return a == b end
	if a.draw ~= b.draw or #a.draw_arguments ~= #b.draw_arguments then return false end
	for i, arg in ipairs(a.draw_arguments) do
		if arg ~= b.draw_arguments[i] then return false end
	end
	return true
end

local function same_as(a, b)
	--: is(a, Optional(elements.GroupEffects))
	--: is(b, Optional(elements.GroupEffects))
	--: returns(Boolean)
	if not a or not b then return a == b end
	return same_under(a.backdrop, b.backdrop) and a.opacity == b.opacity and a.rotation_radians == b.rotation_radians and a.scale == b.scale and a.blend_mode == b.blend_mode and a.clip_shape == b.clip_shape
end



-- Processes the change from the element `old` to node.el, which has the same kind; nil: the node is new.
function settle(node, old)
	--: is(node, Node)
	--: is(old, Optional(elements.Element))
	--: returns()
	local el, hub = node.el, node.hub
	local is = el.control
	if el.discriminator == "text" then
		settle_text(node, el, old)
	elseif el.discriminator == "drawing" then
		settle_drawing(node, el, old)
	elseif el.discriminator == "group" then
		if old and not same_way(el, old) then unfit(node) end
		if old and clip_of(old) ~= el.clip_border then hub.stale = true end
		if (el.overlay ~= nil) ~= (old ~= nil and above_of(old) ~= nil) then raise(node, el.overlay ~= nil) end
		local before = old and as_of(old)
		if not same_as(el.effects, before) then
			hub.wholes, hub.stale = hub.wholes + (el.effects and 1 or 0) - (before and 1 or 0), true
			if node.drawn then spoil(hub, node.drawn) end
			-- It isn't drawn as one picture any more, or in a different way.
			node.drawn, node.list = nil, nil
		end
		set_children(node, el.children)
	elseif el.discriminator == "view" then
		settle_view(node, el, old)
	else
		local guest = el.nested_ui_context
		if guest then hub.guests[node.path], guest.part_path = guest, node.path end
		if not same_way(el, old) then make(node) end
	end
	if is and is.is_focus_requested and hub.focus ~= node.path and may_ask(hub, node.path) then hub.wants = node.path end
end

-- The editor of a text element, only if it has several lines.
local function editor_of(el)
	--: is(el, elements.Element)
	--: returns(Optional(editor.Editor))
	if el.discriminator == "text" then return el.editor end
	return nil
end
local function long_editor(el)
	--: is(el, elements.Element)
	--: returns(Optional(editor.Editor))
	local on = editor_of(el)
	if on and on.edited_text.multiline then return on end
	return nil
end

-- The width of a caret.
local CARET = 2

-- The layouts of line numbers, by style; cleared when there are too many.
local numbered = weak_map()
--: Numbered = { count = Number, layouts = Map(Number, layouts.Layout) }
--: is(numbered, Map(layouts.TextStyle, Numbered))
local function number_layout(style, number)
	--: is(style, layouts.TextStyle)
	--: is(number, Number)
	--: returns(layouts.Layout)
	local known = numbered[style]
	if not known or known.count > 2000 then
		known = { count = 0, layouts = {} }
		--: is(known, Numbered)
	end
	local layout = known.layouts[number]
	if not layout then
		layout = layouts.new(("%d"):format(number), { fonts = style.fonts, size = style.size })
		known.layouts[number], known.count = layout, known.count + 1
		numbered[style] = known
	end
	return layout
end

-- The gap between the line numbers and the text.
local function gap_of(style)
	--: is(style, layouts.TextStyle)
	--: returns(Number)
	return ceil(style.size)
end

-- The width of the line numbers beside a text, including the gap.
local function gutter_of(el, on)
	--: is(el, elements.TextElement)
	--: is(on, editor.Editor)
	--: returns(Number)
	local comparison = on.comparison
	if not el.line_number_color then return (comparison or on.folding) and gap_of(el.style) or 0 end
	local lines = (pieces.measured(on.edited_text.content, pieces.lines)[1] or 0) + 1
	if comparison then lines = max(lines, (pieces.measured(comparison.base, pieces.lines)[1] or 0) + 1) end
	-- 8 is one of the widest digits in fonts where the widths differ. At least three digits, so that a short text doesn't move with every tenth line.
	return ceil(number_layout(el.style, tonumber(("8"):rep(max(3, #("%d"):format(lines)))) or 0).width) + gap_of(el.style)
end

-- A text and its base are shown side by side if each has space for lines of this many letters.
local BESIDE = 80

-- Arranges a long text in the width w: next to its line numbers, and next to its base if there is enough space.
local function place_long(node, el, on, w)
	--: is(node, Node); is(el, elements.TextElement); is(on, editor.Editor); is(w, Number)
	--: returns()
	local gutter, gap, typing, parts = gutter_of(el, on), gap_of(el.style), typing_of(node), on.virtualized_layout
	local half = floor((w - CARET - gap) / 2)
	local is_beside = on.comparison ~= nil and parts ~= nil and half - gutter >= BESIDE * parts.letter
	on:set_beside(is_beside, half + gap, gutter)
	local aside = { left = gutter, finish = half, other = half + gap } --: is(aside, Aside)
	typing.aside = is_beside and aside or nil
	typing.slide = is_beside and -(half + gap + gutter) or -gutter
	if el.display_options and not el.display_options.should_wrap_lines and not on.comparison then
		typing.across = typing.across or 0
		typing.slide = typing.across - gutter
		return on:set_width(nil)
	end
	typing.across = nil
	on:set_width(max(1, is_beside and half - gutter or w - CARET - gutter))
end

-- Sizes ---------------------------------------------------------------------------

-- How much less than its preferred width a text can get before it wraps, because sums of lengths aren't exact.
local NEARLY = 0.01

local function text_layout(node, el)
	--: is(node, Node)
	--: is(el, elements.TextElement)
	--: returns(layouts.Layout)
	if el.editor then return el.editor.layout end
	local layout, marks = node.layout, el.highlighted_ranges
	if not layout then
		local emphasis = marks and {} or nil --: is(emphasis, Optional(List(layouts.Emphasis)))
		for _, highlighted_range in ipairs(marks or {}) do
			local kind = editor.named(code_colors.emphasis, highlighted_range.name)
			if kind and emphasis then emphasis[#emphasis + 1] = { start_byte = highlighted_range.from_byte, end_byte = highlighted_range.to_byte, font_style = kind } end
		end
		layout = layouts.new(el.text, el.style, emphasis)
	end
	node.layout = layout
	return layout
end

-- The children of a node, as an arrangement gets them.
local function items_of(node)
	--: is(node, Node)
	--: returns(elements.LayoutChildren)
	local nodes, child = node.nodes, node.hub.child
	for _, one in ipairs(nodes) do
		if is_above(one) then
			local rest = no_nodes()
			for _, n in ipairs(nodes) do
				if not is_above(n) then rest[#rest + 1] = n end
			end
			nodes = rest
			break
		end
	end
	local items = { count = #nodes, get_child = function(i) return child(nodes[i] or error("no child " .. i, 0)) end }
	--: is(items, elements.LayoutChildren)
	return items
end

-- The first item of a view, created if it doesn't exist.
local function first_item(node)
	--: is(node, Node)
	--: returns(Optional(Node))
	local el, seen = node.el, node.seen
	if el.discriminator ~= "view" or not seen then return nil end
	local key = el.item_source.find_key_at(1)
	if not key then return nil end
	local filling = seen.filling
	seen.filling = true
	local child = node_for(node.hub, node, seen.items[key], key, el.single_element or elements.create_part(key, el.create_item_element, key))
	seen.filling = filling
	if not seen.items[key] then
		-- Until it's placed.
		seen.items[key], child.y, child.pass = child, huge, seen.pass
	end
	return child
end

-- The minimum width, and the preferred width with unlimited space.
function Node:measure_intrinsic_widths()
	--: returns(Number, Number)
	if self.narrow >= 0 then return self.narrow, self.wide end
	local el, narrow, width = self.el, 0, 0
	if el.discriminator == "text" then
		if el.editor then
			narrow, width = el.style.size * 3, el.style.size * 12
		else
			local layout = text_layout(self, el)
			narrow, width = layout:min_width(), layout:intrinsic_width()
			if not el.should_fill_width then narrow, width = ceil(narrow), ceil(width) end
		end
	elseif el.discriminator == "drawing" then
		narrow, width = el.width, el.width
	elseif el.discriminator == "group" then
		narrow, width = el.layout_manager.measure_intrinsic_widths(items_of(self))
	elseif el.discriminator == "part" then
		local child = self.nodes[1]
		if child and not above_of(child.el) then narrow, width = child:measure_intrinsic_widths() end
	else
		local first = grows(el) and first_item(self) or nil
		if first then narrow, width = first:measure_intrinsic_widths() end
	end
	self.narrow, self.wide = narrow, width
	return narrow, width
end

function Node:get_min_and_empty_width()
	--: returns(Optional(Number), Number)
	local el = self.el
	if el.discriminator == "part" then
		local child = self.nodes[1]
		if child then return child:get_min_and_empty_width() end
	elseif el.discriminator == "group" then return el.min_width_px, el.empty_width_px or 0
	else return nil, 0 end
	return nil, 0
end

-- The key of the item that has the focus, or contains the focused element.
local function focused_item(node)
	--: is(node, Node)
	--: returns(Optional(String))
	local focus = node.hub.focus
	if not focus or not is_in(focus, node.path) then return nil end
	return key_of(focus:sub(#node.path + 2):match("^[^/]*") or "")
end

-- Whether only a menu of that item, or something else above the others, has the focus. This item can be different from the active one.
local function in_a_menu(node)
	--: is(node, Node)
	--: returns(Boolean)
	local at = node.hub.by_path[node.hub.focus or ""]
	while at and at ~= node do
		if above_of(at.el) then return true end
		at = at.parent
	end
	return false
end

-- The visible part of the whole, from 0 to 1, by height: that of the items that have been in view is known (ui.item_height_estimates), and the others count as high as those on average, so a
-- few high items among many low ones don't change how large the part is while it moves. Items at the same height form a row, and each of them counts as an equal part of it, so
-- this works for any arrangement that scrolls vertically.
local function extent(known, nodes, first, count, h)
	--: is(known, heights.ItemHeightEstimates)
	--: is(nodes, List(Node))
	--: is(first, Number)
	--: is(count, Number)
	--: is(h, Number)
	--: returns(Number, Number)
	local top, bottom = nodes[1], nodes[#nodes]
	if not top or not bottom then return 0, 1 end
	-- Each row is as high as the next one is further down; the last one as its highest item.
	local from, y, height = 1, top.y, 0
	for n, child in ipairs(nodes) do
		if child.y ~= y then
			for i = from, n - 1 do known:set_item_height(count, first + i - 1, (child.y - y) / (n - from)) end
			from, y, height = n, child.y, 0
		end
		height = max(height, child.h)
	end
	for i = from, #nodes do known:set_item_height(count, first + i - 1, height / (#nodes - from + 1)) end
	local above, whole = known:estimate_height_before(first), known:estimate_total_height()
	local is_start, is_end = first == 1 and top.y >= 0, first + #nodes - 1 == count and bottom.y + bottom.h <= h + 1e-6
	if above and whole and whole > 0 then
		if is_start and is_end then return 0, 1 end
		local part = min(1, h / max(whole, h))
		if is_end then return 1 - part, 1 end
		-- Not at the end, so it doesn't say that it is.
		local start = is_start and 0 or min(max(0, (above - top.y) / whole), 1 - part - 1e-6)
		return max(0, start), max(0, start) + part
	end
	-- Nothing in it has a height.
	return 0, 1
end

-- Places the visible items, and removes those that are no longer visible, except for one with the focus, which has to
-- keep receiving keys.
local function fill_items(node, seen, el)
	--: is(node, Node)
	--: is(seen, Seen)
	--: is(el, elements.ViewElement)
	--: returns()
	local hub, source, item, spot = node.hub, el.item_source, el.create_item_element, seen.place
	spot.changes:read("")
	if seen.version ~= spot.changes.version then seen.at, seen.version = spot:get_scroll_anchor(), spot.changes.version end
	seen.pass = seen.pass + 1
	local nodes, pass, count, at = {}, seen.pass, source.count_items(), seen.at
	--: is(nodes, Map(Number, Node))
	local function node_of(key)
		--: is(key, String)
		--: returns(Node)
		local child = node_for(hub, node, seen.items[key], key, el.single_element or elements.create_part(key, item, key))
		-- It's only visible if it gets placed below.
		seen.items[key], child.y = child, huge
		return child
	end
	local function at_index(i)
		--: is(i, Number)
		--: returns(Node)
		local child = nodes[i]
		if child then return child end
		local key, waiting = source.find_key_at(i), el.create_placeholder
		if key then child = node_of(key)
		elseif waiting then
			local name = ABSENT .. i
			child = node_for(hub, node, seen.items[name], name, elements.create_part(name, waiting, tostring(i)))
			seen.items[name], child.y = child, huge
		else error("item " .. i .. " isn't here, and the view has no `waiting`", 0) end
		nodes[i] = child
		return child
	end
	local items = { count = count, get_child = function(i) return hub.child(at_index(i)) end }
	--: is(items, elements.LayoutChildren)
	local room = { width = node.w, height = node.h, is_right_to_left = hub.person.is_right_to_left, horizontal_scroll_position = at.horizontal_offset_px, max_overscroll_before = seen.is_moved and huge or seen.over, max_overscroll_after = seen.is_moved and huge or seen.under }
	--: is(room, elements.AvailableSpace)
	-- If the item at the scroll position no longer exists, the one that replaced it goes to the same position.
	local index, stays = at.item_index, source.find_scroll_anchor
	if stays then
		local other, is_start = stays(at.item_key or "")
		local there = other and seen.items[other]
		if is_start then at = { item_key = nil, item_index = 1, item_offset_px = huge, horizontal_offset_px = at.horizontal_offset_px }
		elseif other then at = { item_key = other, item_index = index, item_offset_px = there and there.y > -huge and there.y < huge and there.y or at.item_offset_px, horizontal_offset_px = at.horizontal_offset_px } end
		index = at.item_index
	end
	-- Until its new index is known, use the old one.
	if at.item_key then index = source.find_index_of(at.item_key) or index end
	local first, offset = el.scrolling_layout.place_visible_items(items, room, max(1, min(index, count)), at.item_offset_px)
	local shown, i = no_nodes(), first
	while true do
		local child = nodes[i]
		if not child then break end
		if child.y < node.h then
			shown[#shown + 1], child.pass = child, pass
			seen.last = i
		end
		i = i + 1
	end
	if #shown == 0 then seen.last = first - 1 end
	node.nodes, seen.first, seen.count = shown, first, count
	if el.anchored_style_sheet then
		-- Once the user has scrolled past this extra space, it's removed. If content only grows temporarily, such as a line whose title is being
		-- edited, the space stays, otherwise the lines would move at the end of that.
		local bottom, over = 0, first == 1 and offset - (el.scrolling_layout.leading_space_px or 0) or -huge
		for _, child in ipairs(shown) do bottom = max(bottom, child.y + child.h) end
		local under = over < 0 and seen.last == count and max(0, node.h - bottom - (el.scrolling_layout.trailing_space_px or 0)) or 0
		seen.over, seen.under = max(0, over), (seen.has_gone or seen.is_moved) and under or max(seen.under, under)
	end
	seen.has_gone = false
	local focused, is = focused_item(node), el.control
	local on_it = not in_a_menu(node) and focused or nil
	-- The item that keeps its position when others change: the active one if it's visible, or the focused one, or else the first whose start
	-- is visible. One that begins above may still grow, which must not move what is below it. Fractions of a pixel, which a page
	-- can't scroll by, are ignored.
	local hold, is_active = 1, false
	for n, child in ipairs(shown) do
		if child.y > -1 then
			hold = n
			break
		end
	end
	local line = shown[hold]
	for n, child in ipairs(shown) do
		-- If several are side by side, prefer the previous one, so that switching to fewer columns and back restores the position.
		local is_whole = child.y > -1 and child.y + child.h < node.h + 1
		if is_whole and is and is.active_item_key == child.key then hold, is_active = n, true
		elseif not is_active and (is_whole and on_it == child.key or line and child.key == at.item_key and child.y == line.y) then hold = n end
	end
	local held = shown[hold]
	-- Without a key, the index is used.
	seen.at = { item_key = held and held.key:sub(1, 1) ~= ABSENT and held.key or nil, item_index = first + hold - 1, item_offset_px = held and held.y or offset, horizontal_offset_px = room.horizontal_scroll_position }
	spot:set_scroll_anchor(seen.at)
	if focused then
		local other_node = seen.items[focused]
		if not other_node or other_node.pass ~= pass then
			local _, there = source.find_index_of(focused)
			if there then
				other_node = node_of(focused)
				other_node.y, other_node.pass = -huge, pass
			end
		end
	end
	local bar = el.scroll_bar_state
	if bar then
		bar.changes:read("wanted")
		-- Another width wraps the items anew.
		if seen.wide ~= node.w then seen.high, seen.wide = heights.new(), node.w end
		bar:set_visible_range(node.path, extent(seen.high, shown, first, count, node.h))
	end
	for key, child in pairs(seen.items) do
		if child.pass ~= pass then
			seen.items[key] = nil
			drop(child)
		end
	end
end

local function fill(node)
	--: is(node, Node)
	--: returns()
	local el, seen, reader, hub = node.el, node.seen, node.reader, node.hub
	if el.discriminator ~= "view" or not seen or not reader then return end
	-- Nodes that are created below don't need to be marked again.
	seen.due, seen.filling, hub.stale = true, true, true
	local filled, error_message = changes.track_reads(reader, function()
		fill_items(node, seen, el)
		return true
	end)
	if not filled then hub.errors[#hub.errors + 1] = node.path .. ": " .. (error_message or "") end
	seen.due, seen.filling = false, false
end

-- Scrolls so that the item with this key begins at offset, and notifies others that share the place. x: nil: unchanged.
local function go_to(node, seen, key, index, offset, x)
	--: is(node, Node)
	--: is(seen, Seen)
	--: is(key, Optional(String))
	--: is(index, Number)
	--: is(offset, Number)
	--: is(x, Optional(Number))
	--: returns()
	local at = { item_key = key, item_index = index, item_offset_px = offset, horizontal_offset_px = x or seen.at.horizontal_offset_px }
	--: is(at, place.ScrollAnchor)
	local spot = seen.place
	-- It's filled right here, so its own notification can be skipped.
	seen.at, seen.due, seen.has_gone, seen.past_end = at, true, true, false
	spot:set_scroll_anchor(at)
	spot.changes:record_change("")
	seen.version = spot.changes.version
	fill(node)
end

-- Scrolls as little as necessary to show the item with this key.
local function reveal(node, key)
	--: is(node, Node)
	--: is(key, String)
	--: returns()
	local el, seen = node.el, node.seen
	if el.discriminator ~= "view" or not seen then return end
	local index, there = el.item_source.find_index_of(key)
	if not index or not there then return end
	local child = seen.items[key]
	if child and child.y >= 0 and child.y + child.h <= node.h then return end
	local first = seen.was_first or seen.first
	seen.was_first = nil
	if index <= first or child and child.y > -huge and child.y < 0 then
		-- If it's the first item, include the space above it.
		return go_to(node, seen, key, index, index == 1 and huge or 0)
	end
	-- Its height is only known once it exists. Assume that of another item, and correct it afterwards if necessary.
	local other_node = node.nodes[#node.nodes]
	go_to(node, seen, key, index, node.h - (other_node and other_node.h or 1))
	local found = seen.items[key]
	if found and found.y + found.h ~= node.h then
		-- If it's higher than the view, show its start.
		go_to(node, seen, key, index, max(0, node.h - found.h))
	end
end

-- Scrolls to this fraction of the whole (extent). The heights there are only known once the view is filled.
local function begin_at(node, from)
	--: is(node, Node)
	--: is(from, Number)
	--: returns()
	local el, seen = node.el, node.seen
	if el.discriminator ~= "view" or not seen or seen.count == 0 then return end
	local whole = seen.high:estimate_total_height()
	local at, inside = seen.high:find_item_at_height(from * (whole or 0))
	if from > 0 and whole and at and inside then
		-- As extent measures it. Whether this is the end shows when it's filled.
		return go_to(node, seen, el.item_source.find_key_at(at), at, -inside)
	end
	local index = min(seen.count, floor(from * seen.count) + 1)
	go_to(node, seen, el.item_source.find_key_at(index), index, from == 0 and huge or 0)
	if from == 0 then return end
	local top = node.nodes[1]
	-- If it didn't get that far, this is the end.
	if not top or top.y ~= 0 then return end
	local row, high = 0, top.h
	for _, child in ipairs(node.nodes) do
		if child.y ~= 0 then
			high = child.y
			break
		end
		row = row + 1
	end
	local hidden = (from * seen.count - (seen.first - 1)) / row
	if hidden > 0 then go_to(node, seen, top.key, seen.first, -hidden * high) end
end

-- Whether the caret is in this node and visible there. In the last line it is right at the edge, and sums of heights aren't exact.
local function has_caret(self)
	--: is(self, Node)
	--: returns(Boolean)
	local hub = self.hub
	local node = hub.focus and hub.by_path[hub.focus]
	local on = node and editor_of(node.el)
	if not node or not on or not lies_inside(node, self) then return false end
	local _, y, h = on:caret_rect()
	if not y or not h then return false end
	local one = node --: is(one, Optional(Node))
	while one and one ~= self do
		if one.y == -huge or one.y == huge then return false end
		y, one = y + one.y, one.parent
	end
	return y > -1 and y + h < self.h + 1
end

function Node:measure(w, h)
	--: is(w, Number)
	--: is(h, Optional(Number))
	--: returns(Number, Number)
	local el, old_w, old_h, seen = self.el, self.w, self.h, self.seen
	local holds = seen and el.discriminator == "view" and el.anchored_style_sheet or nil
	if self.fits and self.given_w == w and self.given_h == (h or -1) then
		if seen then seen.sized = self.hub.sized end
		return self.w, self.h
	end
	self.given_w, self.given_h, self.fits = w, h or -1, true
	if el.discriminator == "text" then
		local long = long_editor(el)
		if long then
			place_long(self, el, long, w)
		end
		local layout = text_layout(self, el)
		if el.editor then
			self.w, self.h = w, long and max(long:height(), h or 0) or layout.height
			if long then self.hub.longs[self] = true end
		elseif el.should_fill_width then
			local _, width = self:measure_intrinsic_widths()
			layout:set_width(not el.is_single_line and w < width - NEARLY and w or nil, w)
			self.w, self.h = w, layout.height
		else
			local _, width = self:measure_intrinsic_widths()
			layout:set_width(w < width and w or nil)
			self.w, self.h = min(w, ceil(layout.width)), layout.height
		end
	elseif el.discriminator == "drawing" then
		self.w, self.h = el.width > 0 and min(w, el.width) or w, el.height > 0 and el.height or h or 0
	elseif el.discriminator == "group" then
		local room = { width = w, height = h, is_right_to_left = self.hub.person.is_right_to_left }
		--: is(room, elements.AvailableSpace)
		self.w, self.h = el.layout_manager.place_children(items_of(self), room)
	elseif el.discriminator == "view" then
		local new_h = h or grows(el) and huge or 0
		if seen and holds then
			local by, top = old_h - new_h, self.nodes[1]
			-- A text whose beginning is visible keeps showing it: nothing would tell that its first lines are hidden.
			-- Neither do rows keep their place for the pointer while a field beside them, such as the one of a search, gets what is typed.
			local focused = self.hub.focus and self.hub.by_path[self.hub.focus]
			local is_led = focused ~= nil and editor_of(focused.el) ~= nil and not lies_inside(focused, self)
			local is_start = (el.single_element ~= nil or is_led and seen.first == 1) and top ~= nil and top.y >= 0
			if by ~= 0 and not is_start and self.hub.is_anew and seen.sheet == holds and seen.sized == self.hub.sized then
				-- First apply the changes in its content with the previous height.
				fill(self)
				if has_caret(self) then self.hub.show = self.hub.focus end
				self.h, seen.is_moved = new_h, true
				local at = seen.at
				go_to(self, seen, at.item_key, at.item_index, at.item_offset_px - by)
				seen.is_moved = false
			elseif seen.sheet ~= holds or seen.sized ~= self.hub.sized then seen.over, seen.under = 0, 0 end
			seen.sheet, seen.sized = holds, self.hub.sized
		end
		self.w, self.h = w, new_h
		fill(self)
		if grows(el) then self.h = self:get_content_height() or self.h end
	else
		local child = self.nodes[1]
		if child and above_of(child.el) then self.w, self.h = 0, 0 elseif child then
			self.w, self.h = child:measure(w, h)
			child:set_position(0, 0)
		end
	end
	if self.w ~= old_w or self.h ~= old_h then self.list = nil end
	return self.w, self.h
end

function Node:get_content_height()
	--: returns(Optional(Number))
	local el, seen, last = self.el, self.seen, self.nodes[#self.nodes]
	if el.discriminator == "part" then return last and last:get_content_height() end
	if el.discriminator ~= "view" or not seen or seen.first > 1 or seen.last < seen.count then return nil end
	local tail = el.scrolling_layout.trailing_space_px or 0
	local high = last and last.y + last.h + tail or tail
	return high < self.h and high or nil
end

function Node:set_position(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self.x, self.y = x, y
end
--: extends(Node, elements.LayoutChild)
local function as_child(node)
	--: is(node, Node)
	--: returns(elements.LayoutChild)
	return node
end

-- UI ------------------------------------------------------------------------------

-- A drawing, and its visible area in device pixels.
-- Rounded corners that clip the content of an element. around: the next enclosing ones.
--: Corners = { x = Number, y = Number, w = Number, h = Number, round = Number, around = Optional(Corners) }
-- list: `of` after clipping. x, y: where that is drawn.
--: CutOut = { of = display.DisplayList, x = Number, y = Number, w = Number, h = Number, round = Number, list = display.DisplayList }
--: Leaf = { x = Number, y = Number, list = display.DisplayList, x0 = Number, y0 = Number, x1 = Number, y1 = Number }

local UI = {}
UI.__index = UI

function M.new(o)
	--: is(o, Options)
	--: returns(UI)
	local kept = o.kept
	local focus = kept:get_focus()
	local guests = {} --: is(guests, Map(String, elements.NestedUiContext))
	local hub = { guests = guests, opens = o.opens == true, is_anew = false, sized = 0, wholes = 0, tops = {}, opened = nil, person = o.person, kept = kept, waiting = {}, unfilled = {}, by_path = {}, damage = {}, spoiled = 0, stale = true,
		scale = o.scale, focus = focus and focus.path, by_key = focus ~= nil and focus.is_focused_by_keyboard, active = true, hovered = nil, pressed = nil, came_from = {},
		errors = {}, twins = {}, wants = nil, show = nil, made = 0, longs = {}, child = as_child, state = kept:get_interaction_state() }
	--: is(hub, Hub)
	hub.state:set_width(o.w)
	local root = node_for(hub, nil, nil, "", elements.create_part("", o.root))
	return setmetatable({ hub = hub, root = root, w = o.w, h = o.h }, UI)
end

function UI:close() drop(self.root) end

function UI:resize(w, h, scale)
	--: is(scale, Number)
	--: returns()
	local hub = self.hub
	-- One to the same size doesn't reach the views inside, as nothing is measured again.
	if w ~= self.w or h ~= self.h then hub.sized = hub.sized + 1 end
	local by_w = w - self.w
	self.w, self.h, hub.scale, hub.stale = w, h, scale, true
	-- What is beside the page keeps its width until it has been arranged again.
	hub.state:set_width(hub.state.width + by_w)
	hub.damage = { { 0, 0, ceil(w * scale), ceil(h * scale) } }
end

function UI:take_errors()
	local errors, none = self.hub.errors, {}
	--: is(none, List(String))
	self.hub.errors = none
	return errors
end

-- Whether its content is never drawn outside of it.
local function clips(el)
	--: is(el, elements.Element)
	--: returns(Boolean)
	if el.discriminator == "text" then return el.editor ~= nil or el.is_single_line == true end
	return el.discriminator == "view" or el.discriminator == "group" and el.clip_border ~= nil
end

function UI:set_active(active)
	--: is(active, Boolean)
	--: returns()
	self.hub.active = active
	restate(self.hub, self.hub.focus)
end

-- The names of all enclosing elements of path, including itself, up to a group above the others.
local function around(hub, path)
	--: is(hub, Hub)
	--: is(path, Optional(String))
	--: returns(states.PathSet)
	local names, node = {}, path and hub.by_path[path]
	--: is(names, states.PathSet)
	while node do
		names[node.name] = true
		if above_of(node.el) then break end
		node = node.parent
	end
	return names
end

-- Those of the names that are in the part at this path, from there on.
local function names_in(names, at)
	--: is(names, states.PathSet)
	--: is(at, String)
	--: returns(states.PathSet)
	local out = {} --: is(out, states.PathSet)
	for name in pairs(names) do if texts.starts(name, at .. "/") then out[name:sub(#at + 1)] = true end end
	return out
end

-- over, held: the innermost hovered and pressed elements, whether or not they react to it.
function UI:point(hovered, pressed, over, held)
	--: is(hovered, Optional(String))
	--: is(pressed, Optional(String))
	--: is(over, Optional(String))
	--: is(held, Optional(String))
	--: returns()
	local hub = self.hub
	local names_over, names_held = around(hub, over), around(hub, held)
	hub.state:set_hovered_and_pressed(names_over, names_held)
	for at, guest in pairs(hub.guests) do guest.interaction_state:set_hovered_and_pressed(names_in(names_over, at), names_in(names_held, at)) end
	if hub.hovered ~= hovered then
		restate(hub, hub.hovered)
		restate(hub, hovered)
		hub.hovered = hovered
	end
	if hub.pressed ~= pressed then
		restate(hub, hub.pressed)
		restate(hub, pressed)
		hub.pressed = pressed
	end
end

-- The nearest element at or around path that can have the focus.
local function focusable_above(hub, path)
	--: is(hub, Hub)
	--: is(path, String)
	--: returns(Optional(String))
	local above = path:match("^(.*)/[^/]*$")
	while above do
		local node = hub.by_path[above]
		local is = node and node.el.control
		if is and is.is_focusable and not is.is_disabled then return above end
		above = above:match("^(.*)/[^/]*$")
	end
	return nil
end

-- Tells ui.interaction_state which element has the focus.
local function tell_focus(hub)
	--: is(hub, Hub)
	--: returns()
	local node = hub.focus and hub.by_path[hub.focus]
	local is = node and node.el.control
	local name = node and node.name
	if name and node and node.seen and is and is.active_item_key then name = name .. "/" .. step(is.active_item_key) end
	hub.state:set_focused_path(name, hub.by_key)
	for at, guest in pairs(hub.guests) do
		guest.interaction_state:set_focused_path(name and texts.starts(name, at .. "/") and name:sub(#at + 1) or nil, hub.by_key)
	end
end

-- Views keep the focused item in place, so the view that had the focus has to choose another item.
local function let_go_of(hub, old)
	--: is(hub, Hub)
	--: is(old, String)
	--: returns()
	for position in old:gmatch("()/") do
		local around = hub.by_path[old:sub(1, position - 1)]
		if around and around.seen then refill(around) end
	end
end

function UI:set_focus(path, by_key)
	--: is(path, Optional(String))
	--: is(by_key, Boolean)
	--: returns()
	local hub = self.hub
	local old = hub.focus
	if path == old and hub.by_key == by_key then return end
	hub.by_key = by_key
	hub.kept:set_focus(path, by_key)
	if path == old then return restate(hub, path) end
	local before, node = old and hub.by_path[old], path and hub.by_path[path]
	hub.focus = path
	if by_key then hub.show = path end
	restate(hub, old)
	restate(hub, path)
	if old then
		hub.came_from[old] = nil
		let_go_of(hub, old)
	end
	if path and old then hub.came_from[path] = old end
	local lost = before and before.el.control and before.el.control.on_focus_change
	if lost then lost(false, by_key) end
	local got = node and node.el.control and node.el.control.on_focus_change
	if got then got(true, by_key) end
end

local function find_twins(hub)
	--: is(hub, Hub)
	--: returns()
	if #hub.twins == 0 then return end
	local twins = hub.twins
	hub.twins = {}
	for _, two in ipairs(twins) do
		if two.one.parent and two.other.parent then
			hub.errors[#hub.errors + 1] = "two elements are called " .. two.one.path
		end
	end
end

-- Scrolls the enclosing views as little as necessary to show the part of node that begins at y and is h high.
local function show(node, y, h)
	--: is(node, Node)
	--: is(y, Number)
	--: is(h, Number)
	--: returns()
	while true do
		local above = node.parent
		if not above then return end
		local seen = above.seen
		if seen and node.y == -huge then reveal(above, node.key) end
		if node.y == -huge or node.y == huge or above_of(node.el) then return end
		y = y + node.y
		if seen then
			local by = 0
			if y + h > above.h then by = above.h - y - h end
			if y + by < 0 then by = -y end
			-- After a jump into another part, what is around it is seen, too.
			if abs(by) > above.h / 2 and h < above.h then by = (above.h - h) / 2 - y end
			if by ~= 0 then
				go_to(above, seen, seen.at.item_key, seen.at.item_index, seen.at.item_offset_px + by)
				y = y + by
			end
		end
		node = above
	end
end

-- How wide the lines of a text are that are laid out, and the room for them.
local function wide_of(node, on)
	--: is(node, Node); is(on, editor.Editor)
	--: returns(Number, Number)
	local typing, widest = typing_of(node), 0 --: is(widest, Number)
	for _, line in ipairs(on.layout.lines) do widest = max(widest, line.x + line.width) end
	return widest + CARET, max(1, node.w - ((typing.across or 0) - typing.slide))
end

-- Scrolls a text whose lines aren't wrapped sideways. How far is known from the lines that are laid out. Returns whether it moved.
local function slide_to(node, on, across)
	--: is(node, Node); is(on, editor.Editor); is(across, Number)
	--: returns(Boolean)
	local typing = typing_of(node)
	local before = typing.across
	if not before then return false end
	local gutter, width, room = before - typing.slide, wide_of(node, on)
	across = max(0, min(across, width - room))
	if across == before then return false end
	typing.across, typing.slide, node.list = across, across - gutter, nil
	node.hub.stale = true
	return true
end
-- Does what the bar for scrolling sideways asks for, and tells it which part is visible.
local function follow_across(node, on)
	--: is(node, Node); is(on, editor.Editor)
	--: returns()
	local bar = node.el.discriminator == "text" and node.el.horizontal_scroll_bar
	if not bar then return end
	local width, room = wide_of(node, on)
	local wanted, across = bar.requested_visible_start, typing_of(node).across
	bar.requested_visible_start = nil
	if not across then return bar:set_visible_range(node.path, 0, 1) end
	-- Lines that were wider can be gone.
	width = max(width, across + room)
	if wanted then
		slide_to(node, on, wanted * width)
		across = typing_of(node).across or 0
	end
	bar:set_visible_range(node.path, across / width, (across + room) / width)
end

-- So that the caret is visible, with some letters beside it.
local function show_across(node, on)
	--: is(node, Node); is(on, editor.Editor)
	--: returns()
	local typing, x = typing_of(node), (on:caret_rect())
	local across = typing.across
	if not across or not x then return end
	local room = node.w - (across - typing.slide) - CARET
	local beside = min(room / 4, 4 * (on.virtualized_layout and on.virtualized_layout.letter or 0))
	slide_to(node, on, max(x + beside - room, min(across, max(0, x - beside))))
end

local function on_stamp(el)
	--: is(el, elements.Element)
	--: returns(Optional(Number))
	if el.discriminator == "text" then return el.editor_revision end
	return nil
end

-- Scrolls to the caret after it has moved, and to an element that got the focus by keyboard.
local function show_focus(hub)
	--: is(hub, Hub)
	--: returns()
	local node = hub.focus and hub.by_path[hub.focus]
	local wanted = hub.show
	hub.show = nil
	for long in pairs(hub.longs) do
		local on = hub.by_path[long.path] == long and long.parent and editor_of(long.el)
		if on and on.wants_sight then
			on.wants_sight = false
			local _, y, h = on:caret_rect()
			-- With some of what is around it.
			if y and h then
				show(long, y - 3 * h, 7 * h)
				show_across(long, on)
			end
		end
	end
	if not node then return end
	local on = editor_of(node.el)
	if on then
		local stamp, typing = on_stamp(node.el), typing_of(node)
		local moved = typing.stamp and typing.stamp ~= stamp
		typing.stamp = stamp
		if not moved and wanted ~= node.path then return end
		local _, y, h = on:caret_rect()
		if y and h then
			show(node, y, h)
			if on.edited_text.multiline then show_across(node, on) end
		end
	elseif wanted == node.path then
		show(node, 0, node.h)
	end
end

-- The visible part of a node, from top to bottom; nil if none is.
local function visible_part(node)
	--: is(node, Node)
	--: returns(Optional(Number), Optional(Number))
	local top, bottom, off, one = 0, node.h, 0, node
	while not above_of(one.el) do
		local around = one.parent
		if not around then break end
		if one.y == -huge or one.y == huge then return nil, nil end
		off = off + one.y
		local high, is_root = around.h, around.parent == nil
		if is_root or clips(around.el) then top, bottom = max(top, -off), min(bottom, high - off) end
		one = around
	end
	if bottom <= top then return nil, nil end
	return top, bottom
end

-- Long texts are only laid out where they are visible, which can change their height and which part is visible. Returns whether that happened.
local function show_longs(hub)
	--: is(hub, Hub)
	--: returns(Boolean)
	local is_other, longs = false, {} --: is(longs, List(Node))
	-- The loop can add more of them by scrolling.
	for node in pairs(hub.longs) do longs[#longs + 1] = node end
	for _, node in ipairs(longs) do
		local on = hub.by_path[node.path] == node and node.parent and long_editor(node.el)
		local top, bottom = visible_part(node)
		if not on then hub.longs[node] = nil
		elseif top and bottom then
			local before = on:height()
			local by = on:set_visible_range(top, bottom)
			follow_across(node, on)
			local item, view = node, node.parent
			while view and not view.seen and not above_of(view.el) do item, view = view, view.parent end
			local seen = view and view.seen
			if by == 0 and on:height() == before then
				if seen then seen.past_end = false end
			else
				is_other, node.list = true, nil
				unfit(node)
				-- If the view keeps a different item in place, this one's position doesn't need correction.
				if view and seen and seen.past_end then
					go_to(view, seen, seen.at.item_key, seen.at.item_index, -huge)
					seen.past_end = true
				elseif view and seen and by ~= 0 and (seen.at.item_key == item.key or seen.count == 1) then
					go_to(view, seen, seen.at.item_key, seen.at.item_index, seen.at.item_offset_px - by)
				end
			end
		end
	end
	return is_other
end

-- The position of a node in the UI, even if it hasn't been drawn there yet; nil if it isn't visible.
local function box_of(node)
	--: is(node, Node)
	--: returns(Optional(controls.Box))
	local x, y, one = 0, 0, node
	--: is(one, Optional(Node))
	while one do
		if one.y == -huge then return nil end
		x, y = x + one.x, y + one.y
		one = not above_of(one.el) and one.parent or nil
	end
	return { x = x, y = y, width = node.w, height = node.h }
end
M.laid = box_of

local function place_tops(self)
	--: is(self, UI)
	--: returns()
	local hub = self.hub
	for _, top in ipairs(hub.tops) do
		local above, owner = above_of(top.el), top.parent
		while owner and not owner.el.control and owner.parent do owner = owner.parent end
		local box, x, y, w, h = owner and box_of(owner), top.x, top.y, top.w, top.h
		if box and above then
			local room = { width = self.w, height = self.h, is_right_to_left = hub.person.is_right_to_left }
			--: is(room, elements.AvailableSpace)
			above.measure_and_place(hub.child(top), box, room)
		else top.y = -huge end
		if x ~= top.x or y ~= top.y or w ~= top.w or h ~= top.h then hub.stale = true end
	end
end

-- The focusable elements in node, in the order of the description, except for those in groups above the others.
-- Adds the elements where Tab stops, and in any case the one with the path focus.
local function stops(node, found, focus)
	--: is(node, Node)
	--: is(found, List(String))
	--: is(focus, Optional(String))
	--: returns()
	local is = node.el.control
	if is and is.is_focusable and (not is.is_disabled or node.path == focus) then found[#found + 1] = node.path end
	for _, child in ipairs(node.nodes) do
		if not above_of(child.el) then stops(child, found, focus) end
	end
end

local function blocks(top)
	--: is(top, Node)
	--: returns(Boolean)
	local above, is = above_of(top.el), top.el.control
	return above ~= nil and above.on_outside_press ~= nil or is ~= nil and is.is_modal == true
end

-- The newest group above the others that blocks everything outside of it.
function UI:blocking()
	--: returns(Optional(Node))
	local tops = self.hub.tops
	for i = #tops, 1, -1 do
		local top = tops[i]
		if top and top.y ~= -huge and blocks(top) then return top end
	end
	return nil
end

-- Whether the user can currently interact with it.
function UI:in_reach(node)
	--: is(node, Node)
	--: returns(Boolean)
	local top = self:blocking()
	return not top or lies_inside(node, top)
end

-- The first focusable element in the group with `begins`, or else in the whole UI.
local function first_stop(root)
	--: is(root, Node)
	--: returns(Optional(String))
	local function beginner(node)
		--: is(node, Node)
		--: returns(Optional(Node))
		if node.el.discriminator == "group" and node.el.has_initial_focus then return node end
		for _, child in ipairs(node.nodes) do
			local found = beginner(child)
			if found then return found end
		end
		return nil
	end
	local found, begins = {}, beginner(root)
	--: is(found, List(String))
	if begins then stops(begins, found, nil) end
	if not found[1] then stops(root, found, nil) end
	return found[1]
end

-- The maximum number of update rounds, because parts can invalidate others while they're being made.
local ROUNDS = 10

-- Processes requests that were made while handling an event (ui.item_queries). For ui.input, and other code that dispatches presses.
function UI:answer()
	self.hub.kept:get_item_query_queue():process_queries()
	for _, guest in pairs(self.hub.guests) do guest.item_query_queue:process_queries() end
end

-- As ui.timer's run, for all timers in this UI.
function UI:run_timers(now)
	--: is(now, Number)
	--: returns(Optional(Number))
	local least, all = self.hub.kept:get_timer_queue():run_due_timers(now), {} --: is(all, List(elements.NestedUiContext))
	for _, guest in pairs(self.hub.guests) do all[#all + 1] = guest end
	for _, guest in ipairs(all) do
		local next_ms = guest.timer_queue:run_due_timers(now)
		if next_ms and (not least or next_ms < least) then least = next_ms end
	end
	return least
end

-- What the page and the guests know of their size, and what guests want of the focus.
local function ask_guests(hub)
	--: is(hub, Hub)
	--: returns()
	local page = hub.page and hub.by_path[hub.page]
	if page and page.w ~= hub.state.width then hub.state:set_width(page.w) end
	for at, guest in pairs(hub.guests) do
		local node, state = hub.by_path[at], guest.interaction_state
		if node and state.width ~= node.w then state:set_width(node.w) end
		local wants = state.requested_focus_path
		state.requested_focus_path = nil
		-- "": the first element in the guest that can have the focus.
		if wants == "" then
			local inside = {} --: is(inside, List(String))
			if node then stops(node, inside, nil) end
			local first = inside[1]
			wants = first and first:sub(#at + 1) or nil
		end
		if wants and may_ask(hub, at .. wants) then hub.wants = at .. wants end
	end
end

function UI:update()
	local hub, root = self.hub, self.root
	for _ = 1, ROUNDS do
		while #hub.waiting > 0 do
			local waiting = hub.waiting
			hub.waiting = {}
			-- From the outside in, because rebuilding a part can remove or rebuild those inside it.
			table.sort(waiting, function(a, b)
				--: is(a, Node)
				--: is(b, Node)
				return #a.path < #b.path
			end)
			for _, node in ipairs(waiting) do
				local reader = node.reader
				if reader and reader.is_invalidated and (node.parent or node == root) then make(node) end
			end
		end
		root:measure(self.w, self.h)
		place_tops(self)
		-- Views that weren't filled by the layout above.
		local unfilled = hub.unfilled
		if #unfilled > 0 then hub.unfilled = {} end
		for _, node in ipairs(unfilled) do
			local seen = node.seen
			if seen and node.parent and node.given_w >= 0 then
				local el = node.el
				local bar = el.discriminator == "view" and el.scroll_bar_state or nil
				local from = bar and bar.requested_visible_start
				if bar then bar.requested_visible_start = nil end
				if from then
					seen.count = el.discriminator == "view" and el.item_source.count_items() or 0
					begin_at(node, from)
				elseif seen.due then fill(node) end
				local wanted = seen.reveal
				seen.reveal = nil
				if wanted then reveal(node, wanted) end
			end
		end
		ask_guests(hub)
		local wants, focus = hub.wants or hub.state.requested_focus_path, hub.focus
		hub.wants, hub.state.requested_focus_path = nil, nil
		if wants and hub.by_path[wants] then
			self:set_focus(wants, hub.by_key)
		elseif focus and not hub.by_path[focus] then
			local back = hub.came_from[focus]
			self:set_focus(back and hub.by_path[back] and back or focusable_above(hub, focus), hub.by_key)
		end
		if hub.opens then
			hub.opens = false
			local first = not hub.focus and first_stop(self.root)
			if first then self:set_focus(first, true) end
		end
		local opened = hub.opened
		hub.opened = nil
		if opened and opened.parent and not lies_inside(hub.focus and hub.by_path[hub.focus], opened) then
			local inside = {}
			--: is(inside, List(String))
			stops(opened, inside, nil)
			if inside[1] then self:set_focus(inside[1], hub.by_key) end
		end
		show_focus(hub)
		tell_focus(hub)
		local is_other = show_longs(hub)
		if not is_other and #hub.waiting == 0 and #hub.unfilled == 0 then break end
	end
	hub.is_anew = false
	find_twins(hub)
end

-- Drawing -----------------------------------------------------------------------------

-- Whether owner is the active item of the focused view.
local function acts(hub, owner)
	--: is(hub, Hub)
	--: is(owner, Node)
	--: returns(Boolean)
	local item, view = owner, owner.parent
	while view and not view.seen and not view.el.control do item, view = view, view.parent end
	local is = view and view.seen and view.el.control
	return is and view and hub.focus == view.path and is.active_item_key == item.key or false
end

local function status_of(hub, owner)
	--: is(hub, Hub)
	--: is(owner, Optional(Node))
	--: returns(elements.DrawingStatus)
	local path = owner and owner.path or "\1"
	local focused = hub.focus == path or owner ~= nil and acts(hub, owner)
	local status = { is_focused = focused, is_focused_by_keyboard = focused and hub.by_key, is_hovered = hub.hovered == path, is_pressed = hub.pressed == path }
	--: is(status, elements.DrawingStatus)
	return status
end

local function draw_caret(list, el, x, y, h, color)
	--: is(list, display.DisplayList); is(el, elements.TextElement); is(x, Number); is(y, Number); is(h, Number); is(color, Number)
	--: returns()
	if el.text_halo then list:fill(x - 1, y - 1, CARET + 2, h + 2, el.text_halo.color) end
	list:fill(x, y, CARET, h, color)
end
local function draw_drop(list, node, el, on, left)
	--: is(list, display.DisplayList); is(node, Node); is(el, elements.TextElement); is(on, editor.Editor); is(left, Number)
	--: returns()
	local at = typing_of(node).drop
	if not at or at > on.edited_text:length() then return end
	local x, y, h = on:find_caret_position(at)
	if x and y and h then draw_caret(list, el, x + left, y, h, el.caret_color or el.color) end
end

-- The layouts of signs for whole lines: for added and removed ones, and the number of folded ones.
local signs = weak_map()
--: is(signs, Map(layouts.TextStyle, Map(String, layouts.Layout)))
local function sign_layout(style, text)
	--: is(style, layouts.TextStyle); is(text, String)
	--: returns(layouts.Layout)
	local known = signs[style] or {} --: is(known, Map(String, layouts.Layout))
	local layout = known[text] or layouts.new(text, { fonts = style.fonts, size = style.size })
	known[text] = layout
	signs[style] = known
	return layout
end

-- dx: how far to the right of where they say they are.
local function fill_selected(list, el, rects, dx)
	--: is(list, display.DisplayList); is(el, elements.TextElement); is(rects, List(layouts.Rect)); is(dx, Number)
	--: returns()
	local edge = el.selection_outline_color
	-- All of it first, so that nothing is between the lines of one selection.
	if edge then for _, r in ipairs(rects) do list:fill(r.x + dx - 1, r.y - 1, r.w + 2, r.h + 2, edge) end end
	for _, r in ipairs(rects) do list:fill(r.x + dx, r.y, r.w, r.h, el.selection_color or el.color) end
end

-- In the middle of the gap beside the text.
local function sign_x(el, sign, left)
	--: is(el, elements.TextElement); is(sign, layouts.Layout); is(left, Number)
	--: returns(Number)
	return left - (gap_of(el.style) + sign.width) / 2
end

-- top, ascent: of the line that it belongs to.
local function draw_number(list, el, number, left, top, ascent, color)
	--: is(list, display.DisplayList); is(el, elements.TextElement); is(number, Number); is(left, Number); is(top, Number); is(ascent, Number)
	--: is(color, Number)
	--: returns()
	local digits = number_layout(el.style, number)
	local line = digits.lines[1]
	list:text(digits, left - gap_of(el.style) - digits.width, top + ascent - (line and line.ascent or 0), color, nil, el.text_halo)
end

-- Draws the background of a removed row.
local function fill_row(list, node, row, left, mild)
	--: is(list, display.DisplayList); is(node, Node); is(row, editor.ShownRow); is(left, Number); is(mild, code_colors.Changed)
	--: returns()
	if row.discriminator == "fold" then return end
	local aside = typing_of(node).aside
	list:fill(0, row.y, aside and aside.finish or node.w, row.h, mild.removed)
	for _, r in ipairs(row.removed_word_rects) do list:fill(r.x + (aside and aside.left or left), row.y + r.y, r.w, r.h, mild.removed_words) end
end

local function draw_row(list, node, el, row, left)
	--: is(list, display.DisplayList); is(node, Node); is(el, elements.TextElement); is(row, editor.ShownRow); is(left, Number)
	--: returns()
	if row.discriminator == "fold" then
		local label = layouts.new(row.lines == 1 and "1 unchanged line" or ("%d unchanged lines"):format(row.lines), { fonts = el.style.fonts, size = el.style.size })
		local color = el.line_number_color or el.color
		local y, aside = row.y + row.h / 2, typing_of(node).aside
		if aside then left = aside.left end
		list:fill(0, y, max(0, left - 4), 1, color)
		list:fill(left + label.width + 4, y, max(0, node.w - left - label.width - 4), 1, color)
		list:text(label, left, row.y + (row.h - label.height) / 2, color, nil, el.text_halo)
		return
	end
	local aside, quiet = typing_of(node).aside, el.line_number_color
	if aside then left = aside.left end
	local minus, layout, wanted = sign_layout(el.style, "−"), row.removed_text_layout.viewport_layout, el.highlight_colors
	local colors = wanted and el.editor and el.editor:row_colors(row, wanted) or {}
	for i = row.first_line_index, row.last_line_index do
		local line = layout.lines[i]
		if line and aside and quiet and line.rstart == 0 and not line.par.is_continued then
			draw_number(list, el, row.number + row.removed_text_layout:line_number(line.start) - 1, left, row.y + line.top, line.ascent, quiet)
		end
		if line then
			list:text_line(layout, line, line.x + left, row.y + line.top, el.color, nil, colors[i], el.text_halo)
			list:text(minus, sign_x(el, minus, left), row.y + line.top, el.color, nil, el.text_halo)
		end
	end
end

-- The kinds of problems differ in the line below them and not only in color: a wave for a mistake, dashes for a doubt, dots for a hint.
local function draw_problem(list, kind, x, y, w, color)
	--: is(list, display.DisplayList); is(kind, String); is(x, Number); is(y, Number); is(w, Number); is(color, Number)
	--: returns()
	-- Something without a width, such as the end of a line, is still seen.
	w = max(w, 6)
	local at = 0
	if kind == "mistake" then
		local points = {} --: is(points, List(Number))
		local is_up = false
		while at < w do
			points[#points + 1], points[#points + 2] = x + at, y + (is_up and 0 or 2.5)
			at, is_up = at + 2.5, not is_up
		end
		points[#points + 1], points[#points + 2] = x + w, y + (is_up and 0 or 2.5)
		return list:stroke(points, 1.25, color)
	end
	local long, step = 5, 8
	if kind == "hint" then long, step = 2, 5 end
	while at < w do
		list:fill(x + at, y, min(long, w - at), 2, color)
		at = at + step
	end
end

-- What is folded, and, while the pointer is over the text, what can be. inside: for what is within the lines; list: for the signs beside them.
local function draw_folds(list, inside, node, el, on, first, last, left, gutter)
	--: is(inside, display.DisplayList); is(gutter, Number)
	--: is(list, display.DisplayList); is(node, Node); is(el, elements.TextElement); is(on, editor.Editor); is(first, Number); is(last, Number)
	--: is(left, Number)
	--: returns()
	local folding, is_over = on.folding, node.hub.hovered == node.path
	if not folding or not is_over and #folding.folded == 0 then return end
	local quiet = el.line_number_color or el.color
	local top, height = on:foldable(first, last)
	if is_over and top and height then inside:fill(left, top, node.w - left, height, el.color % 0x1000000 + 0x18000000) end
	for _, fold_mark in ipairs(on:fold_marks(first, last)) do
		if fold_mark.is_folded then
			local dots = sign_layout(el.style, "⋯")
			-- An eighth of the text's color, so that it's seen on any background.
			inside:round_rect(fold_mark.x + left, fold_mark.y + 1, fold_mark.w, fold_mark.h - 2, 3, el.color % 0x1000000 + 0x20000000)
			inside:text(dots, fold_mark.x + left + (fold_mark.w - dots.width) / 2, fold_mark.y, el.color, nil, el.text_halo)
		end
		if fold_mark.is_folded or is_over then
			local sign = sign_layout(el.style, fold_mark.is_folded and "▸" or "▾")
			list:text(sign, sign_x(el, sign, gutter), fold_mark.top, quiet, nil, el.text_halo)
		end
	end
end

-- Beside the lines that differ from an earlier version. Their shapes differ as well as their colors: a line for what was added, one with gaps for what was changed, and one across where something was removed.
local MARK, MARK_LINE, MARK_GAP = 3, 5, 3
local function draw_changes(list, el, on, first, last, gutter)
	--: is(list, display.DisplayList); is(el, elements.TextElement); is(on, editor.Editor); is(first, Number); is(last, Number); is(gutter, Number)
	--: returns()
	local by_kind = code_colors.marks(el.color)
	-- Between the numbers and the signs for folding; without these, in the space beside the text.
	local x = gutter > 0 and gutter - gap_of(el.style) + 1 or -2 * MARK
	for _, change_mark in ipairs(on:change_marks(first, last)) do
		if change_mark.change_category == "removed" then list:fill(x, max(0, change_mark.y - 1), 3 * MARK, 2, by_kind.removed)
		elseif change_mark.change_category == "added" then list:fill(x, change_mark.y, MARK, change_mark.h, by_kind.added)
		else
			local at = 0
			while at < change_mark.h do
				list:fill(x, change_mark.y + at, MARK, min(MARK_LINE, change_mark.h - at), by_kind.changed)
				at = at + MARK_LINE + MARK_GAP
			end
		end
	end
end

-- For signs that stand for something in the text, such as a space.
local function dimmed(color)
	--: is(color, Number)
	--: returns(Number)
	return color % 0x1000000 + 0x70000000
end

-- How far the plate of a token reaches beyond its letters at each side, which is within the blank beside it, and how round its corners are (logical pixels).
local TOKEN_OUT, TOKEN_ROUND = 1, 4

local function fill_tokens(list, el, on, first, last, left)
	--: is(list, display.DisplayList); is(el, elements.TextElement); is(on, editor.Editor); is(first, Number); is(last, Number); is(left, Number)
	--: returns()
	if not on.tokens then return end
	local fill, line = code_colors.token(el.color)
	local whole, names = on:token_boxes(first, last)
	for _, r in ipairs(whole) do list:round_rect(r.x + left - TOKEN_OUT, r.y + 1, r.w + 2 * TOKEN_OUT, r.h - 2, TOKEN_ROUND, fill, 1, line) end
	for _, r in ipairs(names) do list:round_rect(r.x + left - TOKEN_OUT, r.y + 1, r.w + TOKEN_OUT, r.h - 2, TOKEN_ROUND, fill) end
end

-- Only draws the lines from node.top to node.bottom, because texts can have any length.
local function draw_lines(list, node, el, on)
	--: is(list, display.DisplayList)
	--: is(node, Node)
	--: is(el, elements.TextElement)
	--: is(on, editor.Editor)
	--: returns()
	local layout, typing = on.layout, typing_of(node)
	local shown = on:visible(max(0, typing.top), max(0, typing.bottom))
	local left = -typing.slide
	-- Where the text begins if it isn't scrolled sideways. Then the lines are cut off there.
	local gutter, beside = left + (typing.across or 0), list
	if typing.across then list = display.new() end
	local shows = el.display_options
	local changes, aside = shown.changes, typing.aside
	local other = aside and aside.other or 0
	if changes then
		local mild = code_colors.get_diff_background_colors(el.color)
		for _, r in ipairs(changes.added) do list:fill(other, r.y, node.w - other, r.h, mild.added) end
		for _, r in ipairs(changes.added_word_rects) do list:fill(r.x + left, r.y, r.w, r.h, mild.added_words) end
		for _, row in ipairs(changes.rows) do fill_row(list, node, row, left, mild) end
		fill_selected(list, el, changes.base_selection, aside and aside.left or 0)
		for _, row in ipairs(changes.rows) do draw_row(list, node, el, row, left) end
	end
	fill_tokens(list, el, on, shown.first, shown.last, left)
	if on.search_match_provider then
		local found = code_colors.get_search_match_background_color(el.color)
		for _, r in ipairs(on:found_boxes(shown.first, shown.last)) do list:fill(r.x + left, r.y, r.w, r.h, found) end
	end
	if shows and shows.has_selection_match_highlights then
		local same = code_colors.get_selection_match_background_color(el.color)
		for _, r in ipairs(on:same_boxes(shown.first, shown.last)) do list:fill(r.x + left, r.y, r.w, r.h, same) end
	end
	if shows and shows.has_indentation_guides and not aside then
		local faint = code_colors.faint(el.color)
		for _, r in ipairs(on:guides(shown.first, shown.last)) do list:fill(floor(r.x + left), r.y, r.w, r.h, faint) end
	end
	fill_selected(list, el, shown.pair, left)
	fill_selected(list, el, shown.selection, left)
	local wanted = el.highlight_colors
	local colors = wanted and on:colors(shown.first, shown.last, wanted) or nil
	for i = shown.first, shown.last do
		local line = layout.lines[i]
		if line then list:text_line(layout, line, line.x + left, line.top, el.color, nil, colors and colors[i], el.text_halo) end
		local same = changes and changes.unchanged_lines_by_index and changes.unchanged_lines_by_index[i]
		if line and aside and same then
			list:text_line(layout, line, line.x + aside.left, line.top, el.color, nil, wanted and on:same_colors(i, same.base_byte_delta, wanted) or nil, el.text_halo)
			if el.line_number_color and line.rstart == 0 and not line.par.is_continued then draw_number(list, el, same.number, aside.left, line.top, line.ascent, el.line_number_color) end
		end
	end
	if shows and shows.has_visible_whitespace then
		local quiet = dimmed(el.color)
		for _, r in ipairs(on:blanks(shown.first, shown.last)) do
			local y = r.y + r.h / 2
			if r.is_tab then
				local to = r.x + left + max(4, r.w - 3)
				list:stroke({ r.x + left + 2, y, to, y }, 1, quiet)
				list:stroke({ to - 3, y - 3, to, y, to - 3, y + 3 }, 1, quiet)
			else list:round_rect(r.x + left + r.w / 2 - 1, y - 1, 2, 2, 1, quiet) end
		end
	end
	for _, r in ipairs(shown.underline) do list:fill(r.x + left, r.y + r.h - 2, r.w, 1, el.color) end
	for _, r in ipairs(shown.highlight) do list:fill(r.x + left, r.y + r.h - 3, r.w, 2, el.color) end
	local color = el.caret_color
	if color and node.hub.active and node.hub.focus == node.path then
		for _, one in ipairs(on:carets()) do draw_caret(list, el, one.x + left, one.y, one.h, color) end
	end
	draw_drop(list, node, el, on, left)
	if changes then
		local plus = sign_layout(el.style, "+")
		for _, r in ipairs(changes.added) do list:text(plus, sign_x(el, plus, left), r.y, el.color, nil, el.text_halo) end
	end
	draw_folds(beside, list, node, el, on, shown.first, shown.last, left, gutter)
	if on.differs then draw_changes(beside, el, on, shown.first, shown.last, gutter) end
	if on.help then
		local by_kind = code_colors.problems(el.color)
		for _, one in ipairs(on:problem_marks(shown.first, shown.last)) do
			for _, r in ipairs(one.text_rects) do draw_problem(list, one.problem_severity, r.x + left, r.y + r.h - 3, r.w, by_kind[one.problem_severity] or el.color) end
		end
		for _, folded_problem in ipairs(on:folded_problems(shown.first, shown.last)) do draw_problem(list, folded_problem.problem_severity, folded_problem.fold_mark.x + left, folded_problem.fold_mark.y + folded_problem.fold_mark.h - 3, folded_problem.fold_mark.w, by_kind[folded_problem.problem_severity] or el.color) end
	end
	if beside ~= list then beside:group(list, { clip_shape = { x = gutter - CARET, y = max(0, typing.top), width = max(0, node.w - gutter + CARET), height = max(0, typing.bottom - max(0, typing.top)), corner_radius = 0 } }) end
	local quiet, parts = el.line_number_color, on.virtualized_layout
	if not quiet or not parts then return end
	local first, own = layout.lines[shown.first], el.caret_color and parts:line_number(on.edited_text.caret) or 0
	local number = first and parts:line_number(first.start) or 1
	for i = shown.first, shown.last do
		local line, before = layout.lines[i], layout.lines[i - 1]
		if line and not line.par.is_continued and (not before or before.par ~= line.par) and line.rstart == 0 then
			local is_own = number == own and node.hub.focus == node.path
			draw_number(beside, el, number, gutter, line.top, line.ascent, is_own and el.color or quiet)
		end
		local below = layout.lines[i + 1]
		if below and not below.par.is_continued and line and below.par ~= line.par then number = below.par.skipped > 0 and parts:line_number(below.start) or number + 1 end
	end
end

local function draw_text(list, node, el)
	--: is(list, display.DisplayList)
	--: is(node, Node)
	--: is(el, elements.TextElement)
	--: returns()
	local layout, on = text_layout(node, el), el.editor
	if not on then
		local marks, colors = el.highlighted_ranges, el.highlight_colors
		if marks and colors and #marks > 0 then
			local by_line = editor.color_lines(layout.lines, 1, #layout.lines, marks, 0, colors)
			for i, line in ipairs(layout.lines) do list:text_line(layout, line, line.x, line.top, el.color, nil, by_line[i], el.text_halo) end
		elseif #layout.lines > 0 then list:text(layout, 0, 0, el.color, nil, el.text_halo) end
		return
	end
	if on.edited_text.multiline then return draw_lines(list, node, el, on) end
	local x, y, h = on:caret_rect()
	local room, typing = max(0, node.w - CARET), typing_of(node)
	local slide = typing.slide
	if layout.width <= room then
		-- All of it fits, so it's aligned to the side where reading starts.
		slide = node.hub.person.is_right_to_left and layout.width - room or 0
	else
		slide = max(0, min(slide, layout.width - room))
		if x then slide = max(x - room, min(slide, x)) end
	end
	typing.slide = slide
	local shown = on:visible(0, huge)
	fill_tokens(list, el, on, shown.first, shown.last, -slide)
	fill_selected(list, el, shown.selection, -slide)
	list:text(layout, -slide, 0, el.color, nil, el.text_halo)
	for _, r in ipairs(shown.underline) do list:fill(r.x - slide, r.y + r.h - 2, r.w, 1, el.color) end
	for _, r in ipairs(shown.highlight) do list:fill(r.x - slide, r.y + r.h - 3, r.w, 2, el.color) end
	if x and y and h and el.caret_color and node.hub.active and node.hub.focus == node.path then
		draw_caret(list, el, x - slide, y, h, el.caret_color)
	end
	draw_drop(list, node, el, on, -slide)
end

-- list: its content, which can extend beyond its box, for example with shadows.
local function drawn_at(hub, node, x, y, fresh, list)
	--: is(hub, Hub)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(fresh, Boolean)
	--: is(list, Optional(display.DisplayList))
	--: returns()
	local at, w, h = node.drawn, node.w, node.h
	if list and list.x0 < list.x1 then
		local x0, y0 = min(0, list.x0), min(0, list.y0)
		x, y, w, h = x + x0, y + y0, max(w, list.x1) - x0, max(h, list.y1) - y0
	end
	if at then
		if not fresh and at.x == x and at.y == y and at.w == w and at.h == h then return end
		spoil(hub, at)
		at.x, at.y, at.w, at.h = x, y, w, h
	else
		at = { x = x, y = y, w = w, h = h }
		--: is(at, Drawn)
		node.drawn = at
	end
	spoil(hub, at)
end

-- For an item that exists but isn't visible any more.
local function hide(hub, node)
	--: is(hub, Hub)
	--: is(node, Node)
	--: returns()
	if node.drawn then
		spoil(hub, node.drawn)
		node.drawn = nil
	end
	for _, child in ipairs(node.nodes) do hide(hub, child) end
end

-- Something that is drawn after its siblings.
--: Later = {
--:   node = Node, owner = Optional(Node), corners = Optional(Corners), x = Number, y = Number, x0 = Number, y0 = Number, x1 = Number,
--:   y1 = Number,
--: }
-- Collects the drawings (leaves). later: groups with `as`, and those with `last`. whole: they are all combined into one picture, so
-- they don't mark areas to draw again themselves.
-- corners: the rounded corners that currently clip.
--: Canvas = { leaves = List(Leaf), later = List(Later), last = List(Later), whole = Boolean, corners = Optional(Corners) }

local function canvas(leaves, whole)
	--: is(leaves, List(Leaf))
	--: is(whole, Boolean)
	--: returns(Canvas)
	local later, last = {}, {}
	--: is(later, List(Later))
	--: is(last, List(Later))
	return { leaves = leaves, later = later, last = last, whole = whole, corners = nil }
end

-- The content of node at x, y, clipped by the rounded corners around it. Most drawings aren't near any.
local function without_corners(node, list, corners, x, y)
	--: is(node, Node)
	--: is(list, display.DisplayList)
	--: is(corners, Optional(Corners))
	--: is(x, Number)
	--: is(y, Number)
	--: returns(display.DisplayList)
	local display_list, cuts, n = list, node.cuts, 0
	while corners do
		local left, top, w, h, round = corners.x - x, corners.y - y, corners.w, corners.h, min(corners.round, corners.w / 2, corners.h / 2)
		if (display_list.x0 < left + round or display_list.x1 > left + w - round) and (display_list.y0 < top + round or display_list.y1 > top + h - round) then
			n, cuts = n + 1, cuts or {}
			--: is(cuts, List(CutOut))
			local cut = cuts[n]
			if not cut or cut.of ~= display_list or cut.x ~= left or cut.y ~= top or cut.w ~= w or cut.h ~= h or cut.round ~= round then
				local made = display.new()
				made:group(display_list, { clip_shape = { x = left, y = top, width = w, height = h, corner_radius = round } })
				cut = { of = display_list, x = left, y = top, w = w, h = h, round = round, list = made }
				--: is(cut, CutOut)
				cuts[n] = cut
				if node.drawn then spoil(node.hub, node.drawn) end
			end
			display_list = cut.list
		end
		corners = corners.around
	end
	if cuts then
		if #cuts > n and node.drawn then spoil(node.hub, node.drawn) end
		for i = #cuts, n + 1, -1 do cuts[i] = nil end
	end
	node.cuts = n > 0 and cuts or nil
	return display_list
end

-- Adds the drawings of node to on.leaves, in order. x, y: the origin of the parent on the screen, or in the picture that it's part of; x0 to
-- y1: the visible area, in device pixels. owner: the nearest element with an `is`, including node itself. now: it was
-- deferred, and is drawn now.
local function walk(hub, on, node, owner, x, y, x0, y0, x1, y1, now)
	--: is(hub, Hub)
	--: is(on, Canvas)
	--: is(node, Node)
	--: is(owner, Optional(Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(x0, Number)
	--: is(y0, Number)
	--: is(x1, Number)
	--: is(y1, Number)
	--: is(now, Boolean)
	--: returns()
	if node.y == -huge then return hide(hub, node) end
	local el, scale = node.el, hub.scale
	if not now and el.discriminator == "group" and (el.effects or el.is_drawn_last) then
		local later = el.is_drawn_last and on.last or on.later
		later[#later + 1] = { node = node, owner = owner, corners = on.corners, x = x, y = y, x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
		return
	end
	if el.control then owner = node elseif is_one(el) then owner = speaker(node) or owner end
	x, y = x + node.x, y + node.y
	node.sx, node.sy = x, y
	local a, b, c, d = x0, y0, x1, y1
	if clips(el) then
		local border = el.discriminator == "group" and el.clip_border and el.clip_border.border_width_px or 0
		local left, w, around = x + border, node.w - 2 * border, node.seen and node.parent

		-- What extends beyond the sides of a view, such as the shadows of its items, is visible up to the edge of its parent.
		if around then
			local off = node.x
			while around.el.discriminator == "part" and around.parent do around, off = around.parent, off + around.x end
			left, w = x - off, around.w
		end

		x0, y0 = max(x0, floor(left * scale + 0.5)), max(y0, floor((y + border) * scale + 0.5))
		x1, y1 = min(x1, floor((left + w) * scale + 0.5)), min(y1, floor((y + node.h - border) * scale + 0.5))
	end
	if el.discriminator == "text" or el.discriminator == "drawing" then
		if long_editor(el) then
			local top, bottom, typing = max(0, y0 / scale - y), min(node.h, y1 / scale - y), typing_of(node)
			if not node.list or top < typing.top or bottom > typing.bottom then
				-- Draws one more visible height above and below, so that it isn't needed for each scroll step.
				node.list, typing.top, typing.bottom = nil, top - (bottom - top), 2 * bottom - top
			end
		end
		local part = nil
		--: is(part, Optional(controls.Box))
		local is_parted = el.discriminator == "drawing" and el.needs_visible_box == true
		if is_parted then
			local left, top = max(0, x0 / scale - x), max(0, y0 / scale - y)
			local before = node.part
			part = { x = left, y = top, width = max(0, min(node.w, x1 / scale - x) - left), height = max(0, min(node.h, y1 / scale - y) - top) }
			if not before or before.x ~= part.x or before.y ~= part.y or before.width ~= part.width or before.height ~= part.height then node.list = nil end
			node.part = part
		end
		local list = node.list
		local fresh = not list
		if not list then
			list = display.new()
			if el.discriminator == "text" then draw_text(list, node, el) else
				local status = status_of(hub, owner)
				if part then status.visible_box, status.pixels_per_unit = part, scale end
				el.draw(list, node.w, node.h, el.draw_arguments, status)
			end
			node.list = list
		end
		if not on.whole then drawn_at(hub, node, x, y, fresh, list) end
		-- The marks beside changed lines (draw_changes) are in the space around the text, unless something else hides its edge.
		local has_marks = el.discriminator == "text" and el.editor ~= nil and el.editor.differs ~= nil
		if has_marks and x0 == floor(x * scale + 0.5) then x0 = x0 - ceil(2 * MARK * scale) end
		local leaves = on.leaves
		leaves[#leaves + 1] = { x = x, y = y, list = without_corners(node, list, on.corners, x, y), x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
	else
		-- The view itself can newly become visible, which its unchanged content wouldn't report.
		if node.seen and not on.whole then drawn_at(hub, node, x, y, false) end
		local clip, corners = el.discriminator == "group" and el.clip_border, on.corners
		local inside = corners
		if clip and clip.corner_radius_px > 0 then
			local made = { x = x + clip.border_width_px, y = y + clip.border_width_px, w = node.w - 2 * clip.border_width_px, h = node.h - 2 * clip.border_width_px, round = clip.corner_radius_px, around = corners }
			--: is(made, Corners)
			inside = made
		end
		for _, child in ipairs(node.nodes) do
			if child.el.discriminator == "drawing" then on.corners = corners else on.corners = inside end
			if above_of(child.el) then
				-- Groups above the others are drawn at the end.
			elseif clip and child.el.discriminator == "drawing" then walk(hub, on, child, owner, x, y, a, b, c, d, false)
			else walk(hub, on, child, owner, x, y, x0, y0, x1, y1, false) end
		end
		local framed = node.seen and node.seen.framed
		if framed then on.leaves[#on.leaves + 1] = { x = x, y = y, list = framed.list, x0 = x0, y0 = y0, x1 = x1, y1 = y1 } end
		on.corners = corners
	end
end

-- The transformation for the rotation and scale in `as`, around the center of a box of that size; nil if there is none.
local function map_of(as, w, h)
	--: is(as, elements.GroupEffects)
	--: is(w, Number)
	--: is(h, Number)
	if not as.rotation_radians and not as.scale then return nil end
	return display.create_rotation_scale_affine(w / 2, h / 2, as.rotation_radians or 0, as.scale or 1, as.scale or 1)
end

local function cut_of(cut, w, h)
	--: is(cut, looks.ClipShape)
	--: is(w, Number)
	--: is(h, Number)
	--: returns(shapes.Shape)
	if cut.discriminator == "round" then return { x = 0, y = 0, width = w, height = h, corner_radius = cut.corner_radius_rem }
	elseif cut.discriminator == "ellipse" then return { x = 0, y = 0, width = w, height = h, corners = { w / 2, h / 2, w / 2, h / 2, w / 2, h / 2, w / 2, h / 2 } } end
	local contour = {}
	--: is(contour, harfbuzz.Contour)
	for i, p in ipairs(cut.points) do
		local point = { p[1] * w, p[2] * h, 1 }
		--: is(point, harfbuzz.Point)
		contour[i] = point
	end
	return { path = { contour } }
end

local function same_leaves(a, b)
	--: is(a, List(Leaf))
	--: is(b, List(Leaf))
	--: returns(Boolean)
	if #a ~= #b then return false end
	for i, one in ipairs(a) do
		local two = b[i]
		if not two or one.list ~= two.list or one.x ~= two.x or one.y ~= two.y or one.x0 ~= two.x0 or one.y0 ~= two.y0 or one.x1 ~= two.x1
			or one.y1 ~= two.y1 then return false end
	end
	return true
end

-- The maximum extent of a picture in each direction, device pixels.
local FAR = 1e6

local finish

-- Draws node as one picture, with positions relative to it, so that it doesn't have to be drawn again when its surroundings move.
local function walk_whole(hub, on, l, as)
	--: is(hub, Hub)
	--: is(on, Canvas)
	--: is(l, Later)
	--: is(as, elements.GroupEffects)
	--: returns()
	local node, scale, leaves = l.node, hub.scale, {}
	--: is(leaves, List(Leaf))
	local x, y, w, h = l.x + node.x, l.y + node.y, node.w, node.h
	local inner = canvas(leaves, true)
	walk(hub, inner, node, l.owner, -node.x, -node.y, -FAR, -FAR, FAR, FAR, true)
	finish(hub, inner)
	node.sx, node.sy = x, y
	local before, list = node.whole, node.list
	local under, root = as.backdrop, node
	while under and root.parent do root = root.parent end
	local fresh = not before or not list or not same_leaves(before.leaves, leaves) or before.w ~= w or before.h ~= h or before.high ~= root.h
	if fresh or not list then
		local inside = display.new()
		if under then
			local all, moved = display.new(), display.new()
			under.draw(all, root.w, root.h, under.draw_arguments, status_of(hub, nil))
			moved:group(all, { translation_x = -x, translation_y = -y })
			inside:group(moved, { clip_shape = { x = 0, y = 0, width = w, height = h } })
		end
		for _, leaf in ipairs(leaves) do
			local into, some = inside, leaf.x0 > -FAR or leaf.y0 > -FAR or leaf.x1 < FAR or leaf.y1 < FAR
			if some then into = display.new() end
			into:group(leaf.list, { translation_x = leaf.x, translation_y = leaf.y })
			if some then
				inside:group(into, { clip_shape = { x = leaf.x0 / scale, y = leaf.y0 / scale, width = (leaf.x1 - leaf.x0) / scale, height = (leaf.y1 - leaf.y0) / scale } })
			end
		end
		list = display.new()
		list:group(inside, { transform = map_of(as, w, h), opacity = as.opacity, blend_mode = as.blend_mode, clip_shape = as.clip_shape and cut_of(as.clip_shape, w, h) })
		node.list, node.whole = list, { leaves = leaves, w = w, h = h, high = root.h }
	end
	if not on.whole then drawn_at(hub, node, x, y, fresh, list) end
	local out = on.leaves
	out[#out + 1] = { x = x, y = y, list = without_corners(node, list, l.corners, x, y), x0 = l.x0, y0 = l.y0, x1 = l.x1, y1 = l.y1 }
end

-- Draws the deferred nodes.
function finish(hub, on)
	--: is(hub, Hub)
	--: is(on, Canvas)
	--: returns()
	for _, l in ipairs(on.later) do
		local as = as_of(l.node.el)
		if as then walk_whole(hub, on, l, as) end
	end
	for _, l in ipairs(on.last) do
		local alone, as = canvas(on.leaves, on.whole), as_of(l.node.el)
		alone.corners = l.corners
		if as then walk_whole(hub, alone, l, as) else walk(hub, alone, l.node, l.owner, l.x, l.y, l.x0, l.y0, l.x1, l.y1, true) end
		finish(hub, alone)
	end
end

-- The current content as one list, and the areas that differ from the previous one, in device pixels; nil if nothing has changed.
function UI:frame()
	--: returns(Optional(display.DisplayList), List(region.PixelBounds))
	self:update()
	place_tops(self)
	local hub, rects, leaves = self.hub, {}, {}
	--: is(rects, List(region.PixelBounds))
	--: is(leaves, List(Leaf))
	if not hub.stale then return nil, rects end
	local w, h, scale = ceil(self.w * hub.scale), ceil(self.h * hub.scale), hub.scale
	local on = canvas(leaves, false)
	walk(hub, on, self.root, nil, 0, 0, 0, 0, w, h, false)
	finish(hub, on)
	for _, top in ipairs(hub.tops) do
		local owner, over = top.parent, canvas(leaves, false)
		while owner and not owner.el.control do owner = owner.parent end
		walk(hub, over, top, owner, 0, 0, 0, 0, w, h, false)
		finish(hub, over)
	end
	for _, r in ipairs(region.clip_to_size(hub.damage, w, h)) do rects[#rects + 1] = r end
	local all = display.new()
	for _, leaf in ipairs(leaves) do
		local x, y = leaf.x, leaf.y
		all:group(leaf.list, { translation_x = x, translation_y = y, clip_rect = { x = leaf.x0 / scale - x, y = leaf.y0 / scale - y, width = (leaf.x1 - leaf.x0) / scale, height = (leaf.y1 - leaf.y0) / scale } })
	end
	hub.damage, hub.spoiled, hub.stale = {}, 0, false
	return all, rects
end

-- Scrolling -----------------------------------------------------------------------------

function UI:scroll(path, dy, dx)
	--: is(path, String)
	--: is(dy, Number)
	--: is(dx, Optional(Number))
	--: returns(Boolean)
	local node = self.hub.by_path[path]
	local seen = node and node.seen
	if not node or not seen then return false end
	local key, offset, x = seen.at.item_key, seen.at.item_offset_px, seen.at.horizontal_offset_px
	go_to(node, seen, key, seen.at.item_index, offset - dy, x and x - (dx or 0) * (self.hub.person.is_right_to_left and -1 or 1))
	seen.past_end = dy > 0 and node.el.discriminator == "view" and node.el.single_element ~= nil and seen.at.item_offset_px > offset - dy + 0.5
	if dx and dx ~= 0 then
		for long in pairs(self.hub.longs) do
			local on = self.hub.by_path[long.path] == long and lies_inside(long, node) and long_editor(long.el)
			if on and slide_to(long, on, (typing_of(long).across or 0) + dx) then return true end
		end
	end
	return seen.at.item_key ~= key or seen.at.item_offset_px ~= offset or seen.at.horizontal_offset_px ~= x
end

function UI:show(path)
	--: is(path, String)
	--: returns(Boolean)
	local by_path = self.hub.by_path
	local node = by_path[path]
	if node then
		show(node, 0, node.h)
		return true
	end
	local above, last = path:match("^(.*)/([^/]*)$")
	local view = above and by_path[above]
	local el = view and view.el
	if not view or not el or not last or el.discriminator ~= "view" then return false end
	local key = key_of(last)
	local _, there = el.item_source.find_index_of(key)
	if there then reveal(view, key) end
	return there
end

-- For tests --------------------------------------------------------------------------------

local function is_differs(a, b)
	--: is(a, Optional(controls.ControlProperties))
	--: is(b, Optional(controls.ControlProperties))
	--: returns(Boolean)
	if not a or not b then return a ~= b end
	return a.role ~= b.role or a.name ~= b.name or a.value_text ~= b.value_text or a.is_selected ~= b.is_selected or a.checked_state ~= b.checked_state
		or a.is_disabled ~= b.is_disabled or a.active_item_key ~= b.active_item_key or a.scroll_request_id ~= b.scroll_request_id or a.is_focusable ~= b.is_focusable
		or a.is_expanded ~= b.is_expanded or a.popup_role ~= b.popup_role or a.is_modal ~= b.is_modal
end

-- What is different between el, which was just created, and the current state of node; nil: nothing.
local function differs(node, el)
	--: is(node, Node)
	--: is(el, elements.Element)
	--: returns(Optional(String))
	local old, path = node.el, node.path
	if old.key ~= el.key then return path .. ": another key" end
	if is_differs(old.control, el.control) then return path .. ": what it is" end
	if old.discriminator == "text" and el.discriminator == "text" then
		if old.text ~= el.text or old.color ~= el.color or old.editor_revision ~= el.editor_revision or old.highlight_revision ~= el.highlight_revision or old.highlight_colors ~= el.highlight_colors or old.style ~= el.style or old.editor ~= el.editor then
			return path .. ": the text " .. el.text
		end
	elseif old.discriminator == "drawing" and el.discriminator == "drawing" then
		if old.draw ~= el.draw then return path .. ": its draw function is made in the part, so it is drawn each time" end
		if not same_args(old.draw_arguments, el.draw_arguments) or old.width ~= el.width or old.height ~= el.height then return path .. ": the drawing" end
	elseif old.discriminator == "group" and el.discriminator == "group" then
		if old.layout_manager ~= el.layout_manager then return path .. ": its arrangement is made in the part, so it is placed each time" end
		if #old.children ~= #el.children then return path .. ": the children" end
		for i, child in ipairs(el.children) do
			local at = node.nodes[i]
			local what = at and differs(at, child)
			if what then return what end
		end
	elseif old.discriminator == "view" and el.discriminator == "view" then
		if old.item_source ~= el.item_source or old.create_item_element ~= el.create_item_element or old.scrolling_layout ~= el.scrolling_layout or old.scroll_position ~= el.scroll_position or old.create_placeholder ~= el.create_placeholder
			or old.scroll_bar_state ~= el.scroll_bar_state or old.should_fit_content ~= el.should_fit_content or old.reports_content_height ~= el.reports_content_height then
			return path .. ": what the view shows, or it is made in the part"
		end
		local only, at = el.single_element, node.nodes[1]
		if only and at then return differs(at, only) end
	elseif old.discriminator == "part" and el.discriminator == "part" then
		if old.argument ~= el.argument or old.create_element ~= el.create_element then return path .. ": the part" end
	else
		return path .. ": " .. old.discriminator .. " is now " .. el.discriminator
	end
	return nil
end

local function view_differs(node, el)
	--: is(node, Node)
	--: is(el, elements.ViewElement)
	--: returns(Optional(String))
	local seen = node.seen
	if not seen then return nil end
	if el.item_source.count_items() ~= seen.count then return node.path .. ": how many there are" end
	for i, child in ipairs(node.nodes) do
		if (el.item_source.find_key_at(seen.first + i - 1) or ABSENT .. seen.first + i - 1) ~= child.key then return node.path .. ": the order" end
	end
	return nil
end

function UI:missed()
	local found = {}
	--: is(found, List(String))
	for _, node in pairs(self.hub.by_path) do
		local el, child = node.el, node.nodes[1]
		local worked, what = pcall(function()
			return changes.run_untracked(function()
				if el.discriminator == "part" and child then return differs(child, el.create_element(el.argument)) or "" end
				if el.discriminator == "view" then return view_differs(node, el) or "" end
				return ""
			end)
		end)
		if not worked then found[#found + 1] = node.path .. ": " .. what elseif what ~= "" then found[#found + 1] = what end
	end
	return found
end

-- Coordinates in pictures ------------------------------------------------------------------

-- The nearest enclosing group that is drawn as one picture; the node's sx and sy are relative to it.
local function picture_of(node)
	--: is(node, Node)
	--: returns(Optional(Node))
	if node.hub.wholes == 0 or above_of(node.el) then return nil end
	local around = node.parent
	while around do
		if as_of(around.el) then return around end
		if above_of(around.el) then return nil end
		around = around.parent
	end
	return nil
end

-- Converts coordinates from those around whole to those inside of it, undoing its transformation.
local function inward(whole, x, y)
	--: is(whole, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number)
	local as = as_of(whole.el)
	x, y = x - whole.sx, y - whole.sy
	local map = as and map_of(as, whole.w, whole.h)
	if not map then return x, y end
	local a, b, c, d, e, f = map.a, map.b, map.c, map.d, map.e, map.f
	local det = a * d - b * c
	if det == 0 then return huge, huge end
	x, y = x - e, y - f
	return (d * x - c * y) / det, (a * y - b * x) / det
end

-- Converts a point of the UI to the coordinates of node.sx and node.sy.
function M.place_in(node, x, y)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number)
	local whole = picture_of(node)
	if not whole then return x, y end
	x, y = M.place_in(whole, x, y)
	return inward(whole, x, y)
end

-- The bounding box in the UI of a box in the coordinates of node.sx and node.sy.
function M.box_around(node, x, y, w, h)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(w, Number)
	--: is(h, Number)
	--: returns(Number, Number, Number, Number)
	local whole = picture_of(node)
	while whole do
		local as = as_of(whole.el)
		local map = as and map_of(as, whole.w, whole.h)
		if map then
			local a, b, c, d, e, f = map.a, map.b, map.c, map.d, map.e, map.f
			local x0, y0 = a * x + c * y + e, b * x + d * y + f
			local x1, y1 = x0 + min(0, a * w) + min(0, c * h), y0 + min(0, b * w) + min(0, d * h)
			x, y, w, h = x1, y1, abs(a * w) + abs(c * h), abs(b * w) + abs(d * h)
		end
		x, y = x + whole.sx, y + whole.sy
		whole = picture_of(whole)
	end
	return x, y, w, h
end

--: Ground = { x = Number, y = Number, w = Number, h = Number, round = Number }

-- Where the backgrounds in it lie (elements' ground), from back to front. Without those that are transformed.
function UI:grounds()
	--: returns(List(Ground))
	local out = {} --: is(out, List(Ground))
	local function walk(node)
		--: is(node, Node)
		--: returns()
		local el = node.el
		local round = el.discriminator == "drawing" and el.background_corner_radius or nil
		local box = round and box_of(node)
		if round and box then out[#out + 1] = { x = box.x, y = box.y, w = box.width, h = box.height, round = round } end
		for _, one in ipairs(node.nodes) do walk(one) end
	end
	walk(self.root)
	return out
end

-- The bounding box of its visible form.
function M.box_of(node)
	--: is(node, Node)
	--: returns(Number, Number, Number, Number)
	local as = as_of(node.el)
	local x, y, w, h = node.sx, node.sy, node.w, node.h
	if as and (as.rotation_radians or as.scale) then
		-- Uses a child, because its coordinates include the node's own transformation.
		local child = node.nodes[1]
		if child then return M.box_around(child, 0, 0, w, h) end
	end
	return M.box_around(node, x, y, w, h)
end

-- Whether a point in whole, from inward, is inside its cut shape.
local function in_cut(whole, x, y)
	--: is(whole, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local as, w, h = as_of(whole.el), whole.w, whole.h
	local cut = as and as.clip_shape
	if not cut then return true end
	if x < 0 or y < 0 or x >= w or y >= h then return false end
	if cut.discriminator == "round" then
		local r = min(cut.corner_radius_rem, w / 2, h / 2)
		local dx, dy = max(0, r - x, x - w + r), max(0, r - y, y - h + r)
		return dx * dx + dy * dy <= r * r
	elseif cut.discriminator == "ellipse" then
		return (2 * x / w - 1) ^ 2 + (2 * y / h - 1) ^ 2 <= 1
	end
	local inside, before = false, cut.points[#cut.points]
	for _, p in ipairs(cut.points) do
		if before then
			local ax, ay, bx, by = before[1] * w, before[2] * h, p[1] * w, p[2] * h
			if (ay > y) ~= (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax then inside = not inside end
		end
		before = p
	end
	return inside
end

local function add_wholes(node, nodes, last)
	--: is(node, Node)
	--: is(nodes, List(Node))
	--: is(last, List(Node))
	--: returns()
	for _, child in ipairs(node.nodes) do
		local el = child.el
		if child.sx ~= -huge and child.y ~= -huge and not above_of(el) then
			if not as_of(el) then add_wholes(child, nodes, last)
			elseif el.discriminator == "group" and el.is_drawn_last then last[#last + 1] = child
			else nodes[#nodes + 1] = child end
		end
	end
end

-- The nodes in node that are drawn as one picture, without nested ones, in drawing order.
local function wholes_in(node)
	--: is(node, Node)
	--: returns(List(Node))
	local nodes, last = {}, {}
	--: is(nodes, List(Node))
	--: is(last, List(Node))
	add_wholes(node, nodes, last)
	for _, one in ipairs(last) do nodes[#nodes + 1] = one end
	return nodes
end

M.as_of, M.clips = as_of, clips
M.inward = inward
M.in_cut = in_cut
M.wholes_in = wholes_in
M.Node = Node
M.above_of = above_of
M.speaker = speaker
M.is_one = is_one
M.is_felt = is_felt
-- Shows in a text where something that is held over it would be inserted; at: nil: nowhere any more.
function M.show_drop(node, at)
	--: is(node, Node); is(at, Optional(Number))
	--: returns()
	local typing = typing_of(node)
	if typing.drop == at then return end
	typing.drop, node.list, node.hub.stale = at, nil, true
end

-- Draws a frame over a view (controls.Frame), from one corner to the other, in coordinates of the UI; nil: none any more.
function M.show_frame(node, frame, from_x, from_y, to_x, to_y)
	--: is(node, Node); is(frame, Optional(controls.SelectionFrame)); is(from_x, Number); is(from_y, Number); is(to_x, Number); is(to_y, Number)
	--: returns()
	local seen, hub, x, y = node.seen, node.hub, node.sx, node.sy
	if not seen then return end
	local before = seen.framed
	if before then spoil(hub, { x = x + before.at.x, y = y + before.at.y, w = before.at.w, h = before.at.h }) end
	seen.framed = nil
	if not frame then return end
	local left, top = max(0, min(from_x, to_x) - x), max(0, min(from_y, to_y) - y)
	local at = { x = left, y = top, w = min(node.w, max(from_x, to_x) - x) - left, h = min(node.h, max(from_y, to_y) - y) - top } --: is(at, Drawn)
	if at.w <= 0 or at.h <= 0 then return end
	local list = display.new()
	list:fill(at.x, at.y, at.w, at.h, frame.fill_color)
	local function outline(by, color)
		--: is(by, Number); is(color, Number)
		--: returns()
		local w, h = at.w - 2 * by, at.h - 2 * by
		if w <= 2 or h <= 2 then return end
		list:fill(at.x + by, at.y + by, w, 1, color)
		list:fill(at.x + by, at.y + by + h - 1, w, 1, color)
		list:fill(at.x + by, at.y + by + 1, 1, h - 2, color)
		list:fill(at.x + by + w - 1, at.y + by + 1, 1, h - 2, color)
	end
	outline(0, frame.line_color)
	if frame.inner_line_color then outline(1, frame.inner_line_color) end
	seen.framed = { at = at, list = list }
	spoil(hub, { x = x + at.x, y = y + at.y, w = at.w, h = at.h })
end

-- Whether something that is in an element is drawn at this x (in the UI, from M.place_in), at whatever height: a line of a text, a field, a view, or what something in it draws.
-- What the element draws itself, such as its background, isn't.
function M.has_at(node, x)
	--: is(node, Node); is(x, Number)
	--: returns(Boolean)
	local function has(one)
		--: is(one, Node)
		--: returns(Boolean)
		if one.sx == -huge or x < one.sx or x >= one.sx + one.w then return false end
		local el = one.el
		if el.discriminator == "view" then return true end
		if el.discriminator == "drawing" then return one.parent ~= node end
		if el.discriminator == "text" then
			if el.editor then return true end
			for _, line in ipairs(text_layout(one, el).lines) do
				if x >= one.sx + line.x and x < one.sx + line.x + line.width then return true end
			end
			return false
		end
		for _, child in ipairs(one.nodes) do if has(child) then return true end end
		return false
	end
	return has(node)
end

-- How far the text of a field is scrolled to the left to show its caret; less than 0 if there are line numbers beside it.
function M.slide_of(node)
	--: is(node, Node)
	--: returns(Number)
	return node.typing and node.typing.slide or 0
end
M.blocks = blocks
M.lies_inside = lies_inside
M.collect_tab_stops = stops
M.path_component_from_key = step
M.key_from_path_component = key_of
M.UI = UI

return M
