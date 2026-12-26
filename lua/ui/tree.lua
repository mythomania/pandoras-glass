-- Keeps what a description stands for from one time to the next: who is who, sizes, what is drawn, and which parts have to
-- be made again. It draws. input.lua turns events into calls of what the elements take.
--
--   tree.new(options) -> ui
--   ui:update(now): makes again what has to be. ui:draw(surface) -> the device rectangles it has drawn; the surface holds
--     what the last call left there
--   ui:resize(w, h, scale); ui:set_active(active): whether the window has the keyboard
--   ui:set_focus(path, by_key); ui:point(hovered, pressed): paths of what the pointer is over, and what it holds down
--   ui:scroll(path, dy, dx) -> whether the view there moved, down and to the right
--   ui:show(path) -> whether there is such an element or item, which is brought into view
--   tree.step(key), tree.key_of(step): a key as a part of a path, and back
--   ui:take_errors() -> what went wrong since the last call, as text: a part that failed (it still shows what it showed
--     before), or two elements of one name
--   ui:missed() -> what a part or a view should show by now and doesn't, as something was read or written without saying
--     so. It makes everything once more, so it is for tests; ui/trial.lua asks each time.
local changes = require("things.changes")
local display = require("draw.list")
local editor = require("text.editor")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local elements = require("ui.elements")
local harfbuzz = require("text.harfbuzz")
local keeping = require("ui.kept")
local looks = require("ui.looks")
local layouts = require("text.layout")
local percent = require("web.percent")
local pieces = require("text.pieces")
local place = require("ui.place")
local states = require("ui.state")
local region = require("draw.region")
local shapes = require("draw.shape")

--: extends(layouts.Layout, display.Layout)

local M = {}

local floor, ceil, max, min, abs, huge = math.floor, math.ceil, math.max, math.min, math.abs, math.huge

local Node = {}
Node.__index = Node

-- kept: where the UI keeps focus and scroll positions; one of its own for each window. w, h: logical pixels; scale: device
-- pixels in one of them.
-- opens: it is a window that has just been opened, so somebody in it has the focus from the start, as if they had come there by a key.
-- clear: what is behind the window shows where nothing is drawn.
--: Options = { opens = Optional(Boolean), person = elements.Person, kept = keeping.Kept, root = Function({ String }, { elements.Element }), w = Number, h = Number, scale = Number }

--: Twins = { one = Node, other = Node }
-- What all elements of one UI share.
--   waiting: parts that have to be made again; unfilled: views to fill again. by_path: the newest node of each path.
--   damage: what has to be drawn again, device pixels; spoiled: how many places that is. stale: whether anything may look
--   different. came_from: who had the focus before the one that has it. twins: who may share a path.
--   wants: who asked for the focus; show: who got it by keyboard and has to be brought into view. child(node): the node as arrangements see it.
--   tops: the groups above the others, by age. opened: a modal one that is new.
--   wholes: how many there are that are drawn as one picture.
--   is_anew: the root was made since the last update. sized: how often the UI got another size.
--: Hub = { opens = Boolean, is_anew = Boolean, sized = Number, wholes = Number, tops = List(Node), opened = Optional(Node), person = elements.Person, kept = keeping.Kept, waiting = List(Node), unfilled = List(Node), by_path = Map(String, Node), damage = List(region.Rect), spoiled = Number, stale = Boolean, scale = Number, focus = Optional(String), by_key = Boolean, active = Boolean, hovered = Optional(String), pressed = Optional(String), came_from = Map(String, String), errors = List(String), twins = List(Twins), wants = Optional(String), show = Optional(String), made = Number, longs = Set(Node), child = Function({ Node }, { elements.Child }), state = states.State }

-- What only views have.
--   items: those that are made, by key. at: where it stands; place: the same for others to see. version: of the place's
--   changes, up to which it went along. first, last: indices of the items seen; was_first: the first that began in sight when `reveal` was set.
--   pass: how often it was filled. due: it has to be filled again; filling: it is just making what is in it. reveal: the key of an item to bring into view.
--   sheet, sized: elements.View's holds, and hub.sized, when it got its height. over, under: as in elements.Room. is_moved: it is placed where nothing moves, however far that is from its beginning or end. has_gone: it is filled because it goes somewhere.
--: Seen = { sheet = Optional(looks.Sheet), sized = Number, over = Number, under = Number, is_moved = Boolean, has_gone = Boolean, items = Map(String, Node), at = place.At, place = place.Place, version = Number, first = Number, last = Number, was_first = Optional(Number), count = Number, pass = Number, due = Boolean, filling = Boolean, reveal = Optional(String) }

-- Paths and names --------------------------------------------------------------

-- Without a name, an element counts as nobody: it can be put around others, or taken away, and they are still who they
-- were. Its key says its place among its siblings.
local UNNAMED = "\1"
-- The key of what stands for an item that isn't here yet, before its index.
local ABSENT = "\2"

local function step(key)
	--: is(key, String)
	return (key:gsub("[%%/#%c]", function(c) return ("%%%02X"):format(c:byte() or 0) end))
end

local key_of = percent.decoded

local function is_in(path, outer)
	--: is(path, String)
	--: is(outer, String)
	return path:sub(1, #outer + 1) == outer .. "/"
end

-- Nodes --------------------------------------------------------------------------

-- Where something is drawn at the moment.
--: Drawn = { x = Number, y = Number, w = Number, h = Number }
-- What only a text that is typed in has. slide: how far it is moved to the left, to show the caret or less than 0 for line numbers; top, bottom: which part of one of
-- several lines is in the node's list. stamp: of the field when its caret was brought into view last.
-- aside: the column of the base if it is shown beside this text (text.comparison): where its text begins, where it ends, and where the column of this one begins.
--: Aside = { left = Number, finish = Number, other = Number }
--: Typing = { slide = Number, aside = Optional(Aside), top = Number, bottom = Number, stamp = Optional(Number) }

local function typing_of(node)
	--: is(node, Node)
	local typing = node.typing
	if not typing then
		typing = { slide = 0, aside = nil, top = 0, bottom = 0, stamp = nil }
		--: is(typing, Typing)
		node.typing = typing
	end
	return typing
end
--: is_function(typing_of, { Node }, { Typing })

local function above_of(el)
	--: is(el, elements.Element)
	if el.kind == "group" then return el.above end
	return nil
end
--: is_function(above_of, { elements.Element }, { Optional(elements.Above) })

-- Whether an arrangement has nothing to do with node.
local function is_above(node)
	--: is(node, Node)
	local child = node.nodes[1]
	return above_of(node.el) ~= nil or node.el.kind == "part" and child ~= nil and is_above(child)
end
--: is_function(is_above, { Node }, { Boolean })

-- The first with an `is`, from the outside in.
local function speaker(node)
	--: is(node, Node)
	if node.el.is then return node end
	for _, child in ipairs(node.nodes) do
		local found = speaker(child)
		if found then return found end
	end
	return nil
end
--: is_function(speaker, { Node }, { Optional(Node) })

local function is_one(el)
	--: is(el, elements.Element)
	return el.kind == "group" and el.one == true
end

local function is_felt(el)
	--: is(el, elements.Element)
	return el.kind == "group" and el.felt == true
end

local function lies_inside(node, outer)
	--: is(node, Optional(Node))
	--: is(outer, Node)
	while node do
		if node == outer then return true end
		node = node.parent
	end
	return false
end

local function rect_of(at, scale)
	--: is(at, Drawn)
	--: is(scale, Number)
	-- What is drawn can go over the edge by a pixel, where it lies between two.
	return { floor(at.x * scale) - 2, floor(at.y * scale) - 2, ceil((at.x + at.w) * scale) + 2, ceil((at.y + at.h) * scale) + 2 }
end
--: is_function(rect_of, { Drawn, Number }, { region.Rect })

-- As many places are drawn again each for itself; of more, all that lies between them.
local APART = 64

-- What is there has to be drawn again.
local function spoil(hub, at)
	--: is(hub, Hub)
	--: is(at, Drawn)
	local damage, r = hub.damage, rect_of(at, hub.scale)
	hub.spoiled, hub.stale = hub.spoiled + 1, true
	local all = damage[1]
	if hub.spoiled < APART or not all then return region.add(damage, r) end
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

-- path: who it is. name: that of the nearest named element, itself included.
local function new_node(hub, parent, key, el)
	--: is(hub, Hub)
	--: is(parent, Optional(Node))
	--: is(key, String)
	--: is(el, elements.Element)
	local above, path, name = parent and parent.name or "", "", ""
	if key:sub(1, 1) == UNNAMED then
		path, name = (parent and parent.path or "") .. "/#" .. key:sub(2), above
	elseif parent then
		path = above .. "/" .. step(key)
		name = path
	end
	-- x, y: in the parent's coordinates; y is -huge for an item that is made but not seen. given_w, given_h: the room that
	-- w and h answer to, -1 for none; fits: whether they still do. narrow, wide: -1 if not known. sx, sy: where it was last
	-- placed on the screen. back: who had the focus when a group above the others was opened. part: which one of a drawing was seen.
	-- There are thousands of these while one scrolls, and a table of more than 32 fields takes twice as much.
	local node = setmetatable({ hub = hub, parent = parent, key = key, path = path, name = name, el = el, nodes = no_nodes(),
		x = 0, y = 0, w = 0, h = 0, given_w = -1, given_h = -1, fits = false, narrow = -1, wide = -1, layout = nil, list = nil,
		reader = nil, seen = nil, typing = nil, drawn = nil, whole = nil, cuts = nil, pass = 0, back = nil, sx = -huge, sy = 0, part = nil }, Node)
	--: is(node.part, Optional(controls.Box))
	local before = hub.by_path[path]
	-- Usually the old one goes right after this; update() looks.
	if before then hub.twins[#hub.twins + 1] = { one = before, other = node } end
	hub.by_path[path] = node
	hub.made = hub.made + 1
	return node
end

local function as_of(el)
	--: is(el, elements.Element)
	if el.kind == "group" then return el.as end
	return nil
end
--: is_function(as_of, { elements.Element }, { Optional(elements.As) })

local function clip_of(el)
	--: is(el, elements.Element)
	if el.kind == "group" then return el.clip end
	return nil
end
--: is_function(clip_of, { elements.Element }, { Optional(elements.Clip) })

local function grows(el)
	--: is(el, elements.Element)
	return el.kind == "view" and el.grows == true
end

-- Whether how high its items are is of any concern to what is around it.
local function tells(el)
	--: is(el, elements.Element)
	return el.kind == "view" and (el.grows or el.ends) == true
end

-- The view has to be filled again, once, however many say so.
local function refill(node)
	--: is(node, Node)
	local seen = node.seen
	if not seen or seen.due then return end
	seen.due = true
	node.hub.unfilled[#node.hub.unfilled + 1] = node
end

-- Its size may be another now, and so that of all around it, up to the next view whose size has nothing to do with what it
-- shows.
local function unfit(node)
	--: is(node, Node)
	node.narrow, node.fits = -1, false
	if above_of(node.el) then return end
	-- One that has to be measured already doesn't mean that those around it know, as it may be so since a view stopped this below.
	local above = node.parent
	while above do
		local seen = above.seen
		-- What it makes while it is measured is new to those around it anyway, and they have to stay as they are measured.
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

-- node is above the others now, or isn't any more.
local function raise(node, up)
	--: is(node, Node)
	--: is(up, Boolean)
	local hub, tops = node.hub, {}
	--: is(tops, List(Node))
	for _, top in ipairs(hub.tops) do
		if top ~= node then tops[#tops + 1] = top end
	end
	hub.tops = tops
	local focus, is = hub.focus, node.el.is
	if up then
		tops[#tops + 1] = node
		node.back = focus
		if is and is.modal then hub.opened = node end
	-- With all that a submenu was in gone as well, the outermost has said it already.
	elseif focus and node.back and hub.by_path[node.back] and lies_inside(hub.by_path[focus], node) then
		hub.came_from[focus] = node.back
	end
end

local function drop(node)
	--: is(node, Node)
	local hub, seen = node.hub, node.seen
	if above_of(node.el) then raise(node, false) end
	if as_of(node.el) then hub.wholes = hub.wholes - 1 end
	if node.reader then changes.forget(node.reader) end
	if node.drawn then spoil(hub, node.drawn) end
	if hub.by_path[node.path] == node then
		hub.by_path[node.path] = nil
		if seen then hub.kept:let_go(node.path) end
	end
	hub.made = hub.made - 1
	node.parent = nil
	if seen then
		for _, child in pairs(seen.items) do drop(child) end
	else
		for _, child in ipairs(node.nodes) do drop(child) end
	end
end

local function same_args(a, b)
	--: is(a, List(Number))
	--: is(b, List(Number))
	if #a ~= #b then return false end
	for i, v in ipairs(a) do
		if b[i] ~= v then return false end
	end
	return true
end

local settle

-- The node for el at this place: the old one if it is of the same kind and name.
local function node_for(hub, parent, old, key, el)
	--: is(hub, Hub)
	--: is(parent, Optional(Node))
	--: is(old, Optional(Node))
	--: is(key, String)
	--: is(el, elements.Element)
	if old and old.el.kind == el.kind and old.key == key then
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
--: is_function(node_for, { Hub, Optional(Node), Optional(Node), String, elements.Element }, { Node })

local function set_children(node, children)
	--: is(node, Node)
	--: is(children, List(elements.Element))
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
		if before and before.el.kind ~= el.kind then changed = true end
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
--: is(nothing, elements.Draw)

-- Makes a part again.
local function make(node)
	--: is(node, Node)
	local el, hub, reader = node.el, node.hub, node.reader
	if el.kind ~= "part" then return end
	hub.stale = true
	if not reader then
		reader = changes.reader(function() hub.waiting[#hub.waiting + 1] = node end)
		node.reader = reader
	end
	if not node.parent then hub.is_anew = true end
	local result, why = changes.reading(reader, function() return el.make(el.given) end)
	if not result then
		hub.errors[#hub.errors + 1] = node.path .. ": " .. (why or "")
		if node.nodes[1] then return end
		result = { kind = "drawing", draw = nothing, args = {}, w = 0, h = 0 }
		--: is(result, elements.Element)
	end
	set_children(node, { result })
end

-- before: what the view had while it stood at another place.
local function new_seen(node, at, before)
	--: is(node, Node)
	--: is(at, place.Place)
	--: is(before, Optional(Seen))
	local items = before and before.items or {}
	--: is(items, Map(String, Node))
	local seen = { sheet = nil, sized = 0, over = 0, under = 0, is_moved = false, has_gone = false, items = items, at = at:out(), place = at, version = at.changes.version, first = 1, last = 0, was_first = nil,
		count = 0, pass = before and before.pass or 0, due = before ~= nil and before.due, filling = false, reveal = nil }
	--: is(seen, Seen)
	node.seen = seen
	node.reader = node.reader or changes.reader(function()
		refill(node)
		if tells(node.el) then unfit(node) end
	end)
end

-- Whether what is drawn for it depends on the state of what it belongs to: drawings are told, and fields show a caret.
local function shows_state(el)
	--: is(el, elements.Element)
	return el.kind == "drawing" or el.kind == "text" and el.editor ~= nil
end

-- What shows the state of the element at path has to be drawn again.
-- active: only of the item of that key in the view there.
local function restate(hub, path, active)
	--: is(hub, Hub)
	--: is(path, Optional(String))
	--: is(active, Optional(String))
	local node = path and hub.by_path[path]
	if not node then return end
	hub.stale = true
	local function again(one)
		--: is(one, Node)
		if shows_state(one.el) then one.list = nil end
		for _, child in ipairs(one.nodes) do
			if not child.el.is then again(child) end
		end
	end
	--: is_function(again, { Node }, {})
	local items, is = node.seen and node.seen.items, node.el.is
	local key = active or is and is.active
	local item = items and key and items[key]
	if item then
		local owner = item
		while not owner.el.is and #owner.nodes == 1 do owner = owner.nodes[1] or owner end
		again(owner)
	end
	if active then return end
	again(node)
	local around = node.parent
	while around and not around.el.is do
		if is_one(around.el) then again(around) end
		around = around.parent
	end
end
--: is_function(restate, { Hub, Optional(String), Optional(String) }, {})

local function settle_text(node, el, old)
	--: is(node, Node)
	--: is(el, elements.Text)
	--: is(old, Optional(elements.Element))
	if not old or old.kind ~= "text" then return end
	local other = el.text ~= old.text or el.style ~= old.style or el.editor ~= old.editor
	if other or el.color ~= old.color or el.colored ~= old.colored or el.colors ~= old.colors or el.halo ~= old.halo then node.list = nil end
	if other or el.numbers ~= old.numbers or el.stamp ~= old.stamp or el.caret ~= old.caret or el.selection ~= old.selection or el.selection_line ~= old.selection_line then
		node.list = nil
		if el.editor and el.editor.on.multiline then unfit(node) end
	end
	if not other then return end
	node.layout = nil
	-- The size of a field of one line doesn't depend on its text.
	if not el.editor or el.editor ~= old.editor or el.style ~= old.style then unfit(node) end
end

local function settle_drawing(node, el, old)
	--: is(node, Node)
	--: is(el, elements.Drawing)
	--: is(old, Optional(elements.Element))
	if not old or old.kind ~= "drawing" then return end
	if el.w ~= old.w or el.h ~= old.h then unfit(node) end
	if el.draw ~= old.draw or not same_args(el.args, old.args) then node.list = nil end
end

-- Whether a group places its children as before, a part is made as before, and a view shows the same.
local function same_way(el, old)
	--: is(el, elements.Element)
	--: is(old, Optional(elements.Element))
	if not old then return false end
	if el.kind == "group" and old.kind == "group" then return el.arrange == old.arrange and el.least == old.least and el.bare == old.bare end
	if el.kind == "part" and old.kind == "part" then return el.make == old.make and el.given == old.given end
	if el.kind == "view" and old.kind == "view" then
		return el.item == old.item and el.source == old.source and el.fill == old.fill and el.grows == old.grows and el.ends == old.ends
	end
	return false
end

local function settle_view(node, el, old)
	--: is(node, Node)
	--: is(el, elements.View)
	--: is(old, Optional(elements.Element))
	local spot, is, seen, was = el.place or node.hub.kept:place(node.path), el.is, node.seen, old and old.is
	if old and (tells(el) or tells(old)) and not same_way(el, old) then unfit(node) end
	local item = seen and seen.items.all
	if el.only and seen and item then
		local child = node_for(node.hub, node, item, "all", el.only)
		if child ~= item then seen.items.all, child.y, child.pass = child, huge, seen.pass end
	end
	if not seen or seen.place ~= spot then new_seen(node, spot, seen) end
	seen = node.seen
	if seen and is and was and was.active ~= is.active then
		-- The active item counts as having the focus, so two are to be drawn again.
		restate(node.hub, node.path, was.active)
		restate(node.hub, node.path, is.active)
	end
	if seen and is and is.active and was and (was.active ~= is.active or was.asked ~= is.asked) then
		-- What has changed may have filled it anew by the time that it's brought into view.
		seen.reveal, seen.was_first = is.active, seen.first
		for n, child in ipairs(node.nodes) do
			if child.y > -1 then
				seen.was_first = seen.first + n - 1
				break
			end
		end
	end
	-- One that is there already, and may stand elsewhere, is as the person left it; one that opens shows where it begins.
	if seen and is and is.active and not was and (is.asks or is.reveals) then seen.reveal = is.active end
	refill(node)
end

local function same_under(a, b)
	--: is(a, Optional(elements.Under))
	--: is(b, Optional(elements.Under))
	if not a or not b then return a == b end
	if a.draw ~= b.draw or #a.args ~= #b.args then return false end
	for i, arg in ipairs(a.args) do
		if arg ~= b.args[i] then return false end
	end
	return true
end
--: is_function(same_under, { Optional(elements.Under), Optional(elements.Under) }, { Boolean })

local function same_as(a, b)
	--: is(a, Optional(elements.As))
	--: is(b, Optional(elements.As))
	if not a or not b then return a == b end
	return same_under(a.under, b.under) and a.solid == b.solid and a.turned == b.turned and a.scaled == b.scaled and a.blend == b.blend and a.cut == b.cut
end



-- What follows from node.el, which took the place of old, of the same kind; nil: node is new.
function settle(node, old)
	--: is(node, Node)
	--: is(old, Optional(elements.Element))
	local el, hub = node.el, node.hub
	local is = el.is
	if el.kind == "text" then
		settle_text(node, el, old)
	elseif el.kind == "drawing" then
		settle_drawing(node, el, old)
	elseif el.kind == "group" then
		if old and not same_way(el, old) then unfit(node) end
		if old and clip_of(old) ~= el.clip then hub.stale = true end
		if (el.above ~= nil) ~= (old ~= nil and above_of(old) ~= nil) then raise(node, el.above ~= nil) end
		local before = old and as_of(old)
		if not same_as(el.as, before) then
			hub.wholes, hub.stale = hub.wholes + (el.as and 1 or 0) - (before and 1 or 0), true
			if node.drawn then spoil(hub, node.drawn) end
			-- It isn't drawn itself any more, or in another way.
			node.drawn, node.list = nil, nil
		end
		set_children(node, el.children)
	elseif el.kind == "view" then
		settle_view(node, el, old)
	else
		if not same_way(el, old) then make(node) end
	end
	if is and is.asks and hub.focus ~= node.path then hub.wants = node.path end
end

-- The editor of a text element, and that only if it is of several lines.
local function editor_of(el)
	--: is(el, elements.Element)
	if el.kind == "text" then return el.editor end
	return nil
end
--: is_function(editor_of, { elements.Element }, { Optional(editor.Editor) })
local function long_editor(el)
	--: is(el, elements.Element)
	local on = editor_of(el)
	if on and on.on.multiline then return on end
	return nil
end
--: is_function(long_editor, { elements.Element }, { Optional(editor.Editor) })

-- How wide a caret is.
local CARET = 2

-- The layouts of line numbers, by style; forgotten once there are many.
local numbered = weak_map()
--: Numbered = { count = Number, layouts = Map(Number, layouts.Layout) }
--: is(numbered, Map(layouts.Wanted, Numbered))
local function number_layout(style, number)
	--: is(style, layouts.Wanted)
	--: is(number, Number)
	local known = numbered[style]
	if not known or known.count > 2000 then
		known = { count = 0, layouts = {} }
		--: is(known, Numbered)
		numbered[style] = known
	end
	local layout = known.layouts[number]
	if not layout then
		layout = layouts.new(("%d"):format(number), { fonts = style.fonts, size = style.size })
		known.layouts[number], known.count = layout, known.count + 1
	end
	return layout
end
--: is_function(number_layout, { layouts.Wanted, Number }, { layouts.Layout })

-- Between the line numbers and the text.
local function gap_of(style)
	--: is(style, layouts.Wanted)
	return ceil(style.size)
end
--: is_function(gap_of, { layouts.Wanted }, { Number })

-- How wide the line numbers beside a text are, with the gap.
local function gutter_of(el, on)
	--: is(el, elements.Text)
	--: is(on, editor.Editor)
	local comparison = on.comparison
	if not el.numbers then return comparison and gap_of(el.style) or 0 end
	local lines = (pieces.measured(on.on.content, pieces.lines)[1] or 0) + 1
	if comparison then lines = max(lines, (pieces.measured(comparison.base, pieces.lines)[1] or 0) + 1) end
	-- In a font whose digits differ in width, 8 is a wide one. At least three, so that a short text doesn't move with every tenth line.
	return ceil(number_layout(el.style, tonumber(("8"):rep(max(3, #("%d"):format(lines)))) or 0).width) + gap_of(el.style)
end
--: is_function(gutter_of, { elements.Text, editor.Editor }, { Number })

-- A text and its base are side by side where both have room for lines of so many letters.
local BESIDE = 80

-- Gives a long text its place in the width w: beside its line numbers, and beside its base if there is room.
local function place_long(node, el, on, w)
	--: is(node, Node); is(el, elements.Text); is(on, editor.Editor); is(w, Number)
	local gutter, gap, typing, parts = gutter_of(el, on), gap_of(el.style), typing_of(node), on.parts
	local half = floor((w - CARET - gap) / 2)
	local is_beside = on.comparison ~= nil and parts ~= nil and half - gutter >= BESIDE * parts.letter
	on:set_beside(is_beside, half + gap, gutter)
	local aside = { left = gutter, finish = half, other = half + gap } --: is(aside, Aside)
	typing.aside = is_beside and aside or nil
	typing.slide = is_beside and -(half + gap + gutter) or -gutter
	on:set_width(max(1, is_beside and half - gutter or w - CARET - gutter))
end
--: is_function(place_long, { Node, elements.Text, editor.Editor, Number }, {})

-- Sizes ---------------------------------------------------------------------------

-- How much less than it would like a text can be given before it breaks: sums of lengths aren't exact.
local NEARLY = 0.01

local function text_layout(node, el)
	--: is(node, Node)
	--: is(el, elements.Text)
	if el.editor then return el.editor.layout end
	local layout = node.layout or layouts.new(el.text, el.style)
	node.layout = layout
	return layout
end
--: is_function(text_layout, { Node, elements.Text }, { layouts.Layout })

-- The children of a node, for an arrangement.
local function items_of(node)
	--: is(node, Node)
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
	local items = { count = #nodes, at = function(i) return child(nodes[i] or error("no child " .. i, 0)) end }
	--: is(items, elements.Items)
	return items
end

-- The first item of a view, made if it isn't there.
local function first_item(node)
	--: is(node, Node)
	local el, seen = node.el, node.seen
	if el.kind ~= "view" or not seen then return nil end
	local key = el.source.key_at(1)
	if not key then return nil end
	local filling = seen.filling
	seen.filling = true
	local child = node_for(node.hub, node, seen.items[key], key, el.only or elements.part(key, el.item, key))
	seen.filling = filling
	if not seen.items[key] then
		-- Until it is placed.
		seen.items[key], child.y, child.pass = child, huge, seen.pass
	end
	return child
end
--: is_function(first_item, { Node }, { Optional(Node) })

-- How narrow it can be, and how wide it would be with all the room there is.
function Node:widths()
	if self.narrow >= 0 then return self.narrow, self.wide end
	local el, narrow, wide = self.el, 0, 0
	if el.kind == "text" then
		if el.editor then
			narrow, wide = el.style.size * 3, el.style.size * 12
		else
			local layout = text_layout(self, el)
			narrow, wide = layout:min_width(), layout:intrinsic_width()
			if not el.wide then narrow, wide = ceil(narrow), ceil(wide) end
		end
	elseif el.kind == "drawing" then
		narrow, wide = el.w, el.w
	elseif el.kind == "group" then
		narrow, wide = el.arrange.widths(items_of(self))
	elseif el.kind == "part" then
		local child = self.nodes[1]
		if child and not above_of(child.el) then narrow, wide = child:widths() end
	else
		local first = grows(el) and first_item(self) or nil
		if first then narrow, wide = first:widths() end
	end
	self.narrow, self.wide = narrow, wide
	return narrow, wide
end
--: is_function(Node.widths, { Node }, { Number, Number })

function Node:least()
	local el = self.el
	if el.kind == "part" then
		local child = self.nodes[1]
		if child then return child:least() end
	elseif el.kind == "group" then return el.least, el.bare or 0
	else return nil, 0 end
	return nil, 0
end
--: is_function(Node.least, { Node }, { Optional(Number), Number })

-- The key of the item that has the focus, or has it inside.
local function focused_item(node)
	--: is(node, Node)
	local focus = node.hub.focus
	if not focus or not is_in(focus, node.path) then return nil end
	return key_of(focus:sub(#node.path + 2):match("^[^/]*") or "")
end

-- Whether that has the focus only by a menu of it, or something else that lies above it. It can be another than the active one.
local function in_a_menu(node)
	--: is(node, Node)
	local at = node.hub.by_path[node.hub.focus or ""]
	while at and at ~= node do
		if above_of(at.el) then return true end
		at = at.parent
	end
	return false
end
--: is_function(in_a_menu, { Node }, { Boolean })

-- From where to where of the whole the items shown go, 0 to 1. Those at the same height are a row, of which each stands for
-- an equal part, so this works for any arrangement that goes down.
local function extent(shown, first, count, h)
	--: is(shown, List(Node))
	--: is(first, Number)
	--: is(count, Number)
	--: is(h, Number)
	local top, bottom = shown[1], shown[#shown]
	if not top or not bottom then return 0, 1 end
	local before, after, next_y, row = 0, 0, nil, 0
	for _, child in ipairs(shown) do
		if child.y == top.y then before = before + 1 elseif not next_y then next_y = child.y end
		if child.y == bottom.y then after, row = after + 1, max(row, child.h) end
	end
	local high = max(1e-9, next_y and next_y - top.y or top.h)
	local hidden, seen = max(0, -top.y) / high, min(1, max(0, h - bottom.y) / max(1e-9, row))
	local last = first + #shown - 1
	return (first - 1 + before * hidden) / count, last == count and seen >= 1 and 1 or (last - after + after * seen) / count
end
--: is_function(extent, { List(Node), Number, Number, Number }, { Number, Number })

-- Places what the view shows now, and lets go of what it doesn't show any more, except for what has the focus: that stays,
-- so that it still gets the keys.
local function fill_items(node, seen, el)
	--: is(node, Node)
	--: is(seen, Seen)
	--: is(el, elements.View)
	local hub, source, item, spot = node.hub, el.source, el.item, seen.place
	spot.changes:read("")
	if seen.version ~= spot.changes.version then seen.at, seen.version = spot:out(), spot.changes.version end
	seen.pass = seen.pass + 1
	local nodes, pass, count, at = {}, seen.pass, source.count(), seen.at
	--: is(nodes, Map(Number, Node))
	local function node_of(key)
		--: is(key, String)
		local child = node_for(hub, node, seen.items[key], key, el.only or elements.part(key, item, key))
		-- Seen only if it is placed from here on.
		seen.items[key], child.y = child, huge
		return child
	end
	--: is_function(node_of, { String }, { Node })
	local function at_index(i)
		local child = nodes[i]
		if child then return child end
		local key, waiting = source.key_at(i), el.waiting
		if key then child = node_of(key)
		elseif waiting then
			local name = ABSENT .. i
			child = node_for(hub, node, seen.items[name], name, elements.part(name, waiting, tostring(i)))
			seen.items[name], child.y = child, huge
		else error("item " .. i .. " isn't here, and the view has no `waiting`", 0) end
		nodes[i] = child
		return child
	end
	--: is_function(at_index, { Number }, { Node })
	local items = { count = count, at = function(i) return hub.child(at_index(i)) end }
	--: is(items, elements.Items)
	local room = { w = node.w, h = node.h, rtl = hub.person.rtl, x = at.x, over = seen.is_moved and huge or seen.over, under = seen.is_moved and huge or seen.under }
	--: is(room, elements.Room)
	-- If the item it stood at is gone, the one that took its place stands where that was.
	local index, stays = at.index, source.stays
	if stays then
		local other, is_start = stays(at.key or "")
		local there = other and seen.items[other]
		if is_start then at = { key = nil, index = 1, offset = huge, x = at.x }
		elseif other then at = { key = other, index = index, offset = there and there.y > -huge and there.y < huge and there.y or at.offset, x = at.x } end
		index = at.index
	end
	-- As long as that isn't known, it's where it was.
	if at.key then index = source.index_of(at.key) or index end
	local first, offset = el.fill.fill(items, room, max(1, min(index, count)), at.offset)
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
	if el.holds then
		-- Once somebody has scrolled past such room, it is gone. What only gets higher for a while, as a line whose title is typed in,
		-- doesn't take it, or the lines would move when that is over.
		local bottom, over = 0, first == 1 and offset - (el.fill.lead or 0) or -huge
		for _, child in ipairs(shown) do bottom = max(bottom, child.y + child.h) end
		local under = over < 0 and seen.last == count and max(0, node.h - bottom - (el.fill.tail or 0)) or 0
		seen.over, seen.under = max(0, over), (seen.has_gone or seen.is_moved) and under or max(seen.under, under)
	end
	seen.has_gone = false
	local focused, is = focused_item(node), el.is
	local on_it = not in_a_menu(node) and focused or nil
	-- What it holds on to: the active item, while that is seen, or the one that has the focus, or else the first whose start
	-- is seen. One that begins above may still grow, which mustn't move what is below it. A part of a pixel, which a page
	-- can't scroll by, doesn't count.
	local hold, is_active = 1, false
	for n, child in ipairs(shown) do
		if child.y > -1 then
			hold = n
			break
		end
	end
	local line = shown[hold]
	for n, child in ipairs(shown) do
		-- Of several side by side, the one it already held on to, so that one that shows fewer of them stands there again.
		local is_whole = child.y > -1 and child.y + child.h < node.h + 1
		if is_whole and is and is.active == child.key then hold, is_active = n, true
		elseif not is_active and (is_whole and on_it == child.key or line and child.key == at.key and child.y == line.y) then hold = n end
	end
	local held = shown[hold]
	-- Without a key it holds on to the index.
	seen.at = { key = held and held.key:sub(1, 1) ~= ABSENT and held.key or nil, index = first + hold - 1, offset = held and held.y or offset, x = room.x }
	spot:set(seen.at)
	if focused then
		local other = seen.items[focused]
		if not other or other.pass ~= pass then
			local _, there = source.index_of(focused)
			if there then
				other = node_of(focused)
				other.y, other.pass = -huge, pass
			end
		end
	end
	local bar = el.bar
	if bar then
		bar.changes:read("wanted")
		bar:set(node.path, extent(shown, first, count, node.h))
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
	local el, seen, reader, hub = node.el, node.seen, node.reader, node.hub
	if el.kind ~= "view" or not seen or not reader then return end
	-- What is made below is new to it anyway.
	seen.due, seen.filling, hub.stale = true, true, true
	local filled, why = changes.reading(reader, function()
		fill_items(node, seen, el)
		return true
	end)
	if not filled then hub.errors[#hub.errors + 1] = node.path .. ": " .. (why or "") end
	seen.due, seen.filling = false, false
end

-- Has the item key start at offset, and tells the others that show the same place. x: nil for where it is.
local function go_to(node, seen, key, index, offset, x)
	--: is(node, Node)
	--: is(seen, Seen)
	--: is(key, Optional(String))
	--: is(index, Number)
	--: is(offset, Number)
	--: is(x, Optional(Number))
	local at = { key = key, index = index, offset = offset, x = x or seen.at.x }
	--: is(at, place.At)
	local spot = seen.place
	-- It is filled right here, so what it is told itself need not fill it again.
	seen.at, seen.due, seen.has_gone = at, true, true
	spot:set(at)
	spot.changes:wrote("")
	seen.version = spot.changes.version
	fill(node)
end

-- Scrolls as little as it takes to show the item called key.
local function reveal(node, key)
	--: is(node, Node)
	--: is(key, String)
	local el, seen = node.el, node.seen
	if el.kind ~= "view" or not seen then return end
	local index, there = el.source.index_of(key)
	if not index or not there then return end
	local child = seen.items[key]
	if child and child.y >= 0 and child.y + child.h <= node.h then return end
	local first = seen.was_first or seen.first
	seen.was_first = nil
	if index <= first or child and child.y > -huge and child.y < 0 then
		-- With the room above it, if it is the first.
		return go_to(node, seen, key, index, index == 1 and huge or 0)
	end
	-- Its height is only known once it is made: that of another is right most of the time, and put right if it isn't.
	local other = node.nodes[#node.nodes]
	go_to(node, seen, key, index, node.h - (other and other.h or 1))
	local found = seen.items[key]
	if found and found.y + found.h ~= node.h then
		-- One that is higher than the view shows its start.
		go_to(node, seen, key, index, max(0, node.h - found.h))
	end
end

-- Begins at this part of the whole (extent). The heights there are only known once it is filled.
local function begin_at(node, from)
	--: is(node, Node)
	--: is(from, Number)
	local el, seen = node.el, node.seen
	if el.kind ~= "view" or not seen or seen.count == 0 then return end
	local index = min(seen.count, floor(from * seen.count) + 1)
	go_to(node, seen, el.source.key_at(index), index, from == 0 and huge or 0)
	if from == 0 then return end
	local top = node.nodes[1]
	-- If it couldn't get there, this is the end.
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

function Node:measure(w, h)
	--: is(w, Number)
	--: is(h, Optional(Number))
	local el, old_w, old_h, seen = self.el, self.w, self.h, self.seen
	local holds = seen and el.kind == "view" and el.holds or nil
	if self.fits and self.given_w == w and self.given_h == (h or -1) then
		if seen then seen.sized = self.hub.sized end
		return self.w, self.h
	end
	self.given_w, self.given_h, self.fits = w, h or -1, true
	if el.kind == "text" then
		local long = long_editor(el)
		if long then
			place_long(self, el, long, w)
		end
		local layout = text_layout(self, el)
		if el.editor then
			self.w, self.h = w, long and max(long:height(), h or 0) or layout.height
			if long then self.hub.longs[self] = true end
		elseif el.wide then
			local _, wide = self:widths()
			layout:set_width(not el.whole and w < wide - NEARLY and w or nil, w)
			self.w, self.h = w, layout.height
		else
			local _, wide = self:widths()
			layout:set_width(w < wide and w or nil)
			self.w, self.h = min(w, ceil(layout.width)), layout.height
		end
	elseif el.kind == "drawing" then
		self.w, self.h = el.w > 0 and min(w, el.w) or w, el.h > 0 and el.h or h or 0
	elseif el.kind == "group" then
		local room = { w = w, h = h, rtl = self.hub.person.rtl }
		--: is(room, elements.Room)
		self.w, self.h = el.arrange.place(items_of(self), room)
	elseif el.kind == "view" then
		local new_h = h or grows(el) and huge or 0
		if seen and holds then
			local by = old_h - new_h
			if by ~= 0 and self.hub.is_anew and seen.sheet == holds and seen.sized == self.hub.sized and w == old_w then
				-- First what has changed in it, as if it was as high as before.
				fill(self)
				self.h, seen.is_moved = new_h, true
				local at = seen.at
				go_to(self, seen, at.key, at.index, at.offset - by)
				seen.is_moved = false
			elseif seen.sheet ~= holds or seen.sized ~= self.hub.sized then seen.over, seen.under = 0, 0 end
			seen.sheet, seen.sized = holds, self.hub.sized
		end
		self.w, self.h = w, new_h
		fill(self)
		if grows(el) then self.h = self:content() or self.h end
	else
		local child = self.nodes[1]
		if child and above_of(child.el) then self.w, self.h = 0, 0 elseif child then
			self.w, self.h = child:measure(w, h)
			child:put(0, 0)
		end
	end
	if self.w ~= old_w or self.h ~= old_h then self.list = nil end
	return self.w, self.h
end
--: is_function(Node.measure, { Node, Number, Optional(Number) }, { Number, Number })

function Node:content()
	local el, seen, last = self.el, self.seen, self.nodes[#self.nodes]
	if el.kind == "part" then return last and last:content() end
	if el.kind ~= "view" or not seen or seen.first > 1 or seen.last < seen.count then return nil end
	local tail = el.fill.tail or 0
	local high = last and last.y + last.h + tail or tail
	return high < self.h and high or nil
end
--: is_function(Node.content, { Node }, { Optional(Number) })

function Node:put(x, y)
	--: is(x, Number)
	--: is(y, Number)
	self.x, self.y = x, y
end
--: extends(Node, elements.Child)
local function as_child(node) return node end
--: is_function(as_child, { Node }, { elements.Child })

-- One UI --------------------------------------------------------------------------

-- What is drawn, and its part of the window in device pixels.
-- What lies beyond round corners around something isn't seen of what is in it. around: the next of that kind around it.
--: Corners = { x = Number, y = Number, w = Number, h = Number, round = Number, around = Optional(Corners) }
-- list: what is left of `of`. x, y: from where that is drawn.
--: CutOut = { of = display.DisplayList, x = Number, y = Number, w = Number, h = Number, round = Number, list = display.DisplayList }
--: Leaf = { x = Number, y = Number, list = display.DisplayList, x0 = Number, y0 = Number, x1 = Number, y1 = Number }

local UI = {}
UI.__index = UI

function M.new(o)
	--: is(o, Options)
	local kept = o.kept
	local focus = kept:focus()
	local hub = { opens = o.opens == true, is_anew = false, sized = 0, wholes = 0, tops = {}, opened = nil, person = o.person, kept = kept, waiting = {}, unfilled = {}, by_path = {}, damage = {}, spoiled = 0, stale = true,
		scale = o.scale, focus = focus and focus.path, by_key = focus ~= nil and focus.by_key, active = true, hovered = nil, pressed = nil, came_from = {},
		errors = {}, twins = {}, wants = nil, show = nil, made = 0, longs = {}, child = as_child, state = kept:state() }
	--: is(hub, Hub)
	hub.state:resize(o.w)
	local root = node_for(hub, nil, nil, "", elements.part("", o.root))
	return setmetatable({ hub = hub, root = root, w = o.w, h = o.h }, UI)
end

function UI:resize(w, h, scale)
	--: is(scale, Number)
	local hub = self.hub
	self.w, self.h, hub.scale, hub.stale = w, h, scale, true
	hub.sized = hub.sized + 1
	hub.state:resize(w)
	hub.damage = { { 0, 0, ceil(w * scale), ceil(h * scale) } }
end

function UI:take_errors()
	local errors, none = self.hub.errors, {}
	--: is(none, List(String))
	self.hub.errors = none
	return errors
end

-- Whether nothing of what is in it is drawn outside of it.
local function clips(el)
	--: is(el, elements.Element)
	if el.kind == "text" then return el.editor ~= nil or el.whole == true end
	return el.kind == "view" or el.kind == "group" and el.clip ~= nil
end

function UI:set_active(active)
	--: is(active, Boolean)
	self.hub.active = active
	restate(self.hub, self.hub.focus)
end

-- The names of all around path, itself included, up to what is above the others.
local function around(hub, path)
	--: is(hub, Hub)
	--: is(path, Optional(String))
	local names, node = {}, path and hub.by_path[path]
	--: is(names, states.Names)
	while node do
		names[node.name] = true
		if above_of(node.el) then break end
		node = node.parent
	end
	return names
end
--: is_function(around, { Hub, Optional(String) }, { states.Names })

-- over, held: the innermost under the pointer and the innermost that it holds down, whether anything happens there or not.
function UI:point(hovered, pressed, over, held)
	--: is(hovered, Optional(String))
	--: is(pressed, Optional(String))
	--: is(over, Optional(String))
	--: is(held, Optional(String))
	local hub = self.hub
	hub.state:point(around(hub, over), around(hub, held))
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

-- The nearest around path that can have the focus.
local function focusable_above(hub, path)
	--: is(hub, Hub)
	--: is(path, String)
	local above = path:match("^(.*)/[^/]*$")
	while above do
		local node = hub.by_path[above]
		local is = node and node.el.is
		if is and is.focusable and not is.disabled then return above end
		above = above:match("^(.*)/[^/]*$")
	end
	return nil
end

-- Tells ui.state where the keys go.
local function tell_focus(hub)
	--: is(hub, Hub)
	local node = hub.focus and hub.by_path[hub.focus]
	local is = node and node.el.is
	local name = node and node.name
	if name and node and node.seen and is and is.active then name = name .. "/" .. step(is.active) end
	hub.state:go(name, hub.by_key)
end

-- A list holds on to the item that has the focus, so where the focus was, the list has to look for another.
local function let_go_of(hub, old)
	--: is(hub, Hub)
	--: is(old, String)
	for at in old:gmatch("()/") do
		local around = hub.by_path[old:sub(1, at - 1)]
		if around and around.seen then refill(around) end
	end
end

function UI:set_focus(path, by_key)
	--: is(path, Optional(String))
	--: is(by_key, Boolean)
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
	local lost = before and before.el.is and before.el.is.focused
	if lost then lost(false, by_key) end
	local got = node and node.el.is and node.el.is.focused
	if got then got(true, by_key) end
end

local function find_twins(hub)
	--: is(hub, Hub)
	if #hub.twins == 0 then return end
	local twins = hub.twins
	hub.twins = {}
	for _, two in ipairs(twins) do
		if two.one.parent and two.other.parent then
			hub.errors[#hub.errors + 1] = "two elements are called " .. two.one.path
		end
	end
end

-- Scrolls the views around node as little as it takes to show what lies in it from y on, h high.
local function show(node, y, h)
	--: is(node, Node)
	--: is(y, Number)
	--: is(h, Number)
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
			if by ~= 0 then
				go_to(above, seen, seen.at.key, seen.at.index, seen.at.offset + by)
				y = y + by
			end
		end
		node = above
	end
end

local function on_stamp(el)
	--: is(el, elements.Element)
	if el.kind == "text" then return el.stamp end
	return nil
end
--: is_function(on_stamp, { elements.Element }, { Optional(Number) })

-- The caret after it has moved, and what has got the focus by keyboard.
local function show_focus(hub)
	--: is(hub, Hub)
	local node = hub.focus and hub.by_path[hub.focus]
	local wanted = hub.show
	hub.show = nil
	if not node then return end
	local on = editor_of(node.el)
	if on then
		local stamp, typing = on_stamp(node.el), typing_of(node)
		local moved = typing.stamp and typing.stamp ~= stamp
		typing.stamp = stamp
		if not moved and wanted ~= node.path then return end
		local _, y, h = on:caret_rect()
		if y and h then show(node, y, h) end
	elseif wanted == node.path then
		show(node, 0, node.h)
	end
end

-- Which part of a node is visible, from top to bottom; nil if none is.
local function visible_part(node)
	--: is(node, Node)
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
--: is_function(visible_part, { Node }, { Optional(Number), Optional(Number) })

-- Long texts are laid out only where they are visible, which can change how high they are and where that part is in them. Whether anything did.
local function show_longs(hub)
	--: is(hub, Hub)
	local is_other, longs = false, {} --: is(longs, List(Node))
	-- Scrolling below can add others.
	for node in pairs(hub.longs) do longs[#longs + 1] = node end
	for _, node in ipairs(longs) do
		local on = hub.by_path[node.path] == node and node.parent and long_editor(node.el)
		local top, bottom = visible_part(node)
		if not on then hub.longs[node] = nil
		elseif top and bottom then
			local before = on:height()
			local by = on:show(top, bottom)
			if by ~= 0 or on:height() ~= before then
				is_other, node.list = true, nil
				unfit(node)
				local item, view = node, node.parent
				while view and not view.seen and not above_of(view.el) do item, view = view, view.parent end
				local seen = view and view.seen
				-- If the view holds on to another item, that one stays where it is anyway.
				if view and seen and by ~= 0 and (seen.at.key == item.key or seen.count == 1) then
					go_to(view, seen, seen.at.key, seen.at.index, seen.at.offset - by)
				end
			end
		end
	end
	return is_other
end
--: is_function(show_longs, { Hub }, { Boolean })

-- Where node is in the UI, also if it wasn't drawn there yet; nil if it isn't seen.
local function box_of(node)
	--: is(node, Node)
	local x, y, one = 0, 0, node
	--: is(one, Optional(Node))
	while one do
		if one.y == -huge then return nil end
		x, y = x + one.x, y + one.y
		one = not above_of(one.el) and one.parent or nil
	end
	return { x = x, y = y, w = node.w, h = node.h }
end
--: is_function(box_of, { Node }, { Optional(controls.Box) })
M.laid = box_of

local function place_tops(self)
	--: is(self, UI)
	local hub = self.hub
	for _, top in ipairs(hub.tops) do
		local above, owner = above_of(top.el), top.parent
		while owner and not owner.el.is and owner.parent do owner = owner.parent end
		local box, x, y, w, h = owner and box_of(owner), top.x, top.y, top.w, top.h
		if box and above then
			local room = { w = self.w, h = self.h, rtl = hub.person.rtl }
			--: is(room, elements.Room)
			above.put(hub.child(top), box, room)
		else top.y = -huge end
		if x ~= top.x or y ~= top.y or w ~= top.w or h ~= top.h then hub.stale = true end
	end
end

-- What takes the focus in node, in the order of the description; not what is above the others in it.
-- Where Tab stops in node, and focus, the path of what has it, in any case.
local function stops(node, found, focus)
	--: is(node, Node)
	--: is(found, List(String))
	--: is(focus, Optional(String))
	local is = node.el.is
	if is and is.focusable and (not is.disabled or node.path == focus) then found[#found + 1] = node.path end
	for _, child in ipairs(node.nodes) do
		if not above_of(child.el) then stops(child, found, focus) end
	end
end
--: is_function(stops, { Node, List(String), Optional(String) }, {})

local function blocks(top)
	--: is(top, Node)
	local above, is = above_of(top.el), top.el.is
	return above ~= nil and above.away ~= nil or is ~= nil and is.modal == true
end

-- The newest above the others that keeps everything outside of it from being used.
function UI:blocking()
	local tops = self.hub.tops
	for i = #tops, 1, -1 do
		local top = tops[i]
		if top and top.y ~= -huge and blocks(top) then return top end
	end
	return nil
end
--: is_function(UI.blocking, { UI }, { Optional(Node) })

-- Whether a person can get at it.
function UI:in_reach(node)
	--: is(node, Node)
	local top = self:blocking()
	return not top or lies_inside(node, top)
end

-- The first stop of who begins, or else of all.
local function first_stop(root)
	--: is(root, Node)
	local function beginner(node)
		--: is(node, Node)
		if node.el.kind == "group" and node.el.begins then return node end
		for _, child in ipairs(node.nodes) do
			local found = beginner(child)
			if found then return found end
		end
		return nil
	end
	--: is_function(beginner, { Node }, { Optional(Node) })
	local found, begins = {}, beginner(root)
	--: is(found, List(String))
	if begins then stops(begins, found, nil) end
	if not found[1] then stops(root, found, nil) end
	return found[1]
end
--: is_function(first_stop, { Node }, { Optional(String) })

-- Whatever a part does while it is made can make others wait, but not for ever.
local ROUNDS = 10

-- Goes on with what was asked while an event was dealt with (ui.asking). For ui.input, and whoever else hands on presses.
function UI:answer() self.hub.kept:asking():answer() end

function UI:update()
	local hub, root = self.hub, self.root
	for _ = 1, ROUNDS do
		while #hub.waiting > 0 do
			local waiting = hub.waiting
			hub.waiting = {}
			-- From the outside in, as those inside may be gone or made again after that.
			table.sort(waiting, function(a, b)
				--: is(a, Node)
				--: is(b, Node)
				return #a.path < #b.path
			end)
			for _, node in ipairs(waiting) do
				local reader = node.reader
				if reader and reader.changed and (node.parent or node == root) then make(node) end
			end
		end
		root:measure(self.w, self.h)
		place_tops(self)
		-- Views whose surroundings stayed as they were
		local unfilled = hub.unfilled
		if #unfilled > 0 then hub.unfilled = {} end
		for _, node in ipairs(unfilled) do
			local seen = node.seen
			if seen and node.parent and node.given_w >= 0 then
				local el = node.el
				local bar = el.kind == "view" and el.bar or nil
				local from = bar and bar.wanted
				if bar then bar.wanted = nil end
				if from then
					seen.count = el.kind == "view" and el.source.count() or 0
					begin_at(node, from)
				elseif seen.due then fill(node) end
				local wanted = seen.reveal
				seen.reveal = nil
				if wanted then reveal(node, wanted) end
			end
		end
		local wants, focus = hub.wants or hub.state.wanted, hub.focus
		hub.wants, hub.state.wanted = nil, nil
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

-- Whether owner is the active item of the view that has the focus.
local function acts(hub, owner)
	--: is(hub, Hub)
	--: is(owner, Node)
	local item, view = owner, owner.parent
	while view and not view.seen and not view.el.is do item, view = view, view.parent end
	local is = view and view.seen and view.el.is
	return is and view and hub.focus == view.path and is.active == item.key or false
end

local function status_of(hub, owner)
	--: is(hub, Hub)
	--: is(owner, Optional(Node))
	local path = owner and owner.path or "\1"
	local focused = hub.focus == path or owner ~= nil and acts(hub, owner)
	local status = { focused = focused, by_key = focused and hub.by_key, hovered = hub.hovered == path, pressed = hub.pressed == path }
	--: is(status, elements.Status)
	return status
end

local function draw_caret(list, el, x, y, h, color)
	--: is(list, display.DisplayList); is(el, elements.Text); is(x, Number); is(y, Number); is(h, Number); is(color, Number)
	if el.halo then list:fill(x - 1, y - 1, CARET + 2, h + 2, el.halo.color) end
	list:fill(x, y, CARET, h, color)
end
--: is_function(draw_caret, { display.DisplayList, elements.Text, Number, Number, Number, Number }, {})

-- What stands for a line as a whole: the signs of added and removed ones, and how many are folded.
local signs = weak_map()
--: is(signs, Map(layouts.Wanted, Map(String, layouts.Layout)))
local function sign_layout(style, text)
	--: is(style, layouts.Wanted); is(text, String)
	local known = signs[style] or {} --: is(known, Map(String, layouts.Layout))
	signs[style] = known
	local layout = known[text] or layouts.new(text, { fonts = style.fonts, size = style.size })
	known[text] = layout
	return layout
end
--: is_function(sign_layout, { layouts.Wanted, String }, { layouts.Layout })

-- dx: how far to the right of where they say they are.
local function fill_selected(list, el, rects, dx)
	--: is(list, display.DisplayList); is(el, elements.Text); is(rects, List(layouts.Rect)); is(dx, Number)
	local edge = el.selection_line
	-- All of it first, so that nothing is between the lines of one selection.
	if edge then for _, r in ipairs(rects) do list:fill(r.x + dx - 1, r.y - 1, r.w + 2, r.h + 2, edge) end end
	for _, r in ipairs(rects) do list:fill(r.x + dx, r.y, r.w, r.h, el.selection or el.color) end
end
--: is_function(fill_selected, { display.DisplayList, elements.Text, List(layouts.Rect), Number }, {})

-- In the middle of the gap beside the text.
local function sign_x(el, sign, left)
	--: is(el, elements.Text); is(sign, layouts.Layout); is(left, Number)
	return left - (gap_of(el.style) + sign.width) / 2
end
--: is_function(sign_x, { elements.Text, layouts.Layout, Number }, { Number })

-- top, ascent: of the line that it belongs to.
local function draw_number(list, el, number, left, top, ascent, color)
	--: is(list, display.DisplayList); is(el, elements.Text); is(number, Number); is(left, Number); is(top, Number); is(ascent, Number); is(color, Number)
	local digits = number_layout(el.style, number)
	local there = digits.lines[1]
	list:text(digits, left - gap_of(el.style) - digits.width, top + ascent - (there and there.ascent or 0), color, nil, el.halo)
end
--: is_function(draw_number, { display.DisplayList, elements.Text, Number, Number, Number, Number, Number }, {})

-- What is behind the text of a removed row.
local function fill_row(list, node, row, left, mild)
	--: is(list, display.DisplayList); is(node, Node); is(row, editor.ShownRow); is(left, Number); is(mild, code_colors.Changed)
	if row.is == "fold" then return end
	local aside = typing_of(node).aside
	list:fill(0, row.y, aside and aside.finish or node.w, row.h, mild.removed)
	for _, r in ipairs(row.words) do list:fill(r.x + (aside and aside.left or left), row.y + r.y, r.w, r.h, mild.removed_words) end
end
--: is_function(fill_row, { display.DisplayList, Node, editor.ShownRow, Number, code_colors.Changed }, {})

local function draw_row(list, node, el, row, left)
	--: is(list, display.DisplayList); is(node, Node); is(el, elements.Text); is(row, editor.ShownRow); is(left, Number)
	if row.is == "fold" then
		local label = layouts.new(row.lines == 1 and "1 unchanged line" or ("%d unchanged lines"):format(row.lines), { fonts = el.style.fonts, size = el.style.size })
		local color = el.numbers or el.color
		local y, aside = row.y + row.h / 2, typing_of(node).aside
		if aside then left = aside.left end
		list:fill(0, y, max(0, left - 4), 1, color)
		list:fill(left + label.width + 4, y, max(0, node.w - left - label.width - 4), 1, color)
		list:text(label, left, row.y + (row.h - label.height) / 2, color, nil, el.halo)
		return
	end
	local aside, quiet = typing_of(node).aside, el.numbers
	if aside then left = aside.left end
	local minus, seen, wanted = sign_layout(el.style, "−"), row.sub.seen, el.colors
	local colors = wanted and el.editor and el.editor:row_colors(row, wanted) or {}
	for i = row.first, row.last do
		local line = seen.lines[i]
		if line and aside and quiet and line.rstart == 0 and not line.par.is_continued then
			draw_number(list, el, row.number + row.sub:line_number(line.start) - 1, left, row.y + line.top, line.ascent, quiet)
		end
		if line then
			list:text_line(seen, line, line.x + left, row.y + line.top, el.color, nil, colors[i], el.halo)
			list:text(minus, sign_x(el, minus, left), row.y + line.top, el.color, nil, el.halo)
		end
	end
end
--: is_function(draw_row, { display.DisplayList, Node, elements.Text, editor.ShownRow, Number }, {})

-- Only the lines from node.top to node.bottom, as a text can be as long as it likes.
local function draw_lines(list, node, el, on)
	--: is(list, display.DisplayList)
	--: is(node, Node)
	--: is(el, elements.Text)
	--: is(on, editor.Editor)
	local layout, typing = on.layout, typing_of(node)
	local shown = on:visible(max(0, typing.top), max(0, typing.bottom))
	local left = -typing.slide
	local changes, aside = shown.changes, typing.aside
	local other = aside and aside.other or 0
	if changes then
		local mild = code_colors.changed(el.color)
		for _, r in ipairs(changes.added) do list:fill(other, r.y, node.w - other, r.h, mild.added) end
		for _, r in ipairs(changes.words) do list:fill(r.x + left, r.y, r.w, r.h, mild.added_words) end
		for _, row in ipairs(changes.rows) do fill_row(list, node, row, left, mild) end
		fill_selected(list, el, changes.base_selection, aside and aside.left or 0)
		for _, row in ipairs(changes.rows) do draw_row(list, node, el, row, left) end
	end
	fill_selected(list, el, shown.pair, left)
	fill_selected(list, el, shown.selection, left)
	local wanted = el.colors
	local colors = wanted and on:colors(shown.first, shown.last, wanted) or nil
	for i = shown.first, shown.last do
		local line = layout.lines[i]
		if line then list:text_line(layout, line, line.x + left, line.top, el.color, nil, colors and colors[i], el.halo) end
		local same = changes and changes.same and changes.same[i]
		if line and aside and same then
			list:text_line(layout, line, line.x + aside.left, line.top, el.color, nil, wanted and on:same_colors(i, same.by, wanted) or nil, el.halo)
			if el.numbers and line.rstart == 0 and not line.par.is_continued then draw_number(list, el, same.number, aside.left, line.top, line.ascent, el.numbers) end
		end
	end
	for _, r in ipairs(shown.underline) do list:fill(r.x + left, r.y + r.h - 2, r.w, 1, el.color) end
	for _, r in ipairs(shown.highlight) do list:fill(r.x + left, r.y + r.h - 3, r.w, 2, el.color) end
	local color = el.caret
	if color and node.hub.active and node.hub.focus == node.path then
		for _, one in ipairs(on:carets()) do draw_caret(list, el, one.x + left, one.y, one.h, color) end
	end
	if changes then
		local plus = sign_layout(el.style, "+")
		for _, r in ipairs(changes.added) do list:text(plus, sign_x(el, plus, left), r.y, el.color, nil, el.halo) end
	end
	local quiet, parts = el.numbers, on.parts
	if not quiet or not parts then return end
	local first, own = layout.lines[shown.first], parts:line_number(on.on.caret)
	local number = first and parts:line_number(first.start) or 1
	for i = shown.first, shown.last do
		local line, before = layout.lines[i], layout.lines[i - 1]
		if line and not line.par.is_continued and (not before or before.par ~= line.par) and line.rstart == 0 then
			local is_own = number == own and node.hub.focus == node.path
			draw_number(list, el, number, left, line.top, line.ascent, is_own and el.color or quiet)
		end
		local below = layout.lines[i + 1]
		if below and not below.par.is_continued and line and below.par ~= line.par then number = below.par.skipped > 0 and parts:line_number(below.start) or number + 1 end
	end
end

local function draw_text(list, node, el)
	--: is(list, display.DisplayList)
	--: is(node, Node)
	--: is(el, elements.Text)
	local layout, on = text_layout(node, el), el.editor
	if not on then
		if #layout.lines > 0 then list:text(layout, 0, 0, el.color, nil, el.halo) end
		return
	end
	if on.on.multiline then return draw_lines(list, node, el, on) end
	local x, y, h = on:caret_rect()
	local room, typing = max(0, node.w - CARET), typing_of(node)
	local slide = typing.slide
	if layout.width <= room then
		-- It all fits, and begins where the person begins to read.
		slide = node.hub.person.rtl and layout.width - room or 0
	else
		slide = max(0, min(slide, layout.width - room))
		if x then slide = max(x - room, min(slide, x)) end
	end
	typing.slide = slide
	local shown = on:visible(0, huge)
	fill_selected(list, el, shown.selection, -slide)
	list:text(layout, -slide, 0, el.color, nil, el.halo)
	for _, r in ipairs(shown.underline) do list:fill(r.x - slide, r.y + r.h - 2, r.w, 1, el.color) end
	for _, r in ipairs(shown.highlight) do list:fill(r.x - slide, r.y + r.h - 3, r.w, 2, el.color) end
	if x and y and h and el.caret and node.hub.active and node.hub.focus == node.path then
		draw_caret(list, el, x - slide, y, h, el.caret)
	end
end

-- list: what it draws, which can go beyond its box, as shadows do.
local function drawn_at(hub, node, x, y, fresh, list)
	--: is(hub, Hub)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(fresh, Boolean)
	--: is(list, Optional(display.DisplayList))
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

-- An item that is made but not seen any more.
local function hide(hub, node)
	--: is(hub, Hub)
	--: is(node, Node)
	if node.drawn then
		spoil(hub, node.drawn)
		node.drawn = nil
	end
	for _, child in ipairs(node.nodes) do hide(hub, child) end
end
--: is_function(hide, { Hub, Node }, {})

-- What is drawn over the others beside it, once those are.
--: Later = { node = Node, owner = Optional(Node), corners = Optional(Corners), x = Number, y = Number, x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- Where leaves come to. later: those with `as`, and those that are last. whole: it is all one picture, so that its parts
-- don't say themselves what has to be drawn again.
-- corners: beyond which nothing that comes now is seen.
--: Canvas = { leaves = List(Leaf), later = List(Later), last = List(Later), whole = Boolean, corners = Optional(Corners) }

local function canvas(leaves, whole)
	--: is(leaves, List(Leaf))
	--: is(whole, Boolean)
	local later, last = {}, {}
	--: is(later, List(Later))
	--: is(last, List(Later))
	return { leaves = leaves, later = later, last = last, whole = whole, corners = nil }
end
--: is_function(canvas, { List(Leaf), Boolean }, { Canvas })

-- What node draws at x, y, without what lies beyond round corners around it. Most of what is drawn is nowhere near one.
local function without_corners(node, list, corners, x, y)
	--: is(node, Node)
	--: is(list, display.DisplayList)
	--: is(corners, Optional(Corners))
	--: is(x, Number)
	--: is(y, Number)
	local out, cuts, n = list, node.cuts, 0
	while corners do
		local left, top, w, h, round = corners.x - x, corners.y - y, corners.w, corners.h, min(corners.round, corners.w / 2, corners.h / 2)
		if (out.x0 < left + round or out.x1 > left + w - round) and (out.y0 < top + round or out.y1 > top + h - round) then
			n, cuts = n + 1, cuts or {}
			--: is(cuts, List(CutOut))
			local cut = cuts[n]
			if not cut or cut.of ~= out or cut.x ~= left or cut.y ~= top or cut.w ~= w or cut.h ~= h or cut.round ~= round then
				local made = display.new()
				made:group(out, { cut = { x = left, y = top, w = w, h = h, round = round } })
				cut = { of = out, x = left, y = top, w = w, h = h, round = round, list = made }
				--: is(cut, CutOut)
				cuts[n] = cut
				if node.drawn then spoil(node.hub, node.drawn) end
			end
			out = cut.list
		end
		corners = corners.around
	end
	if cuts then
		if #cuts > n and node.drawn then spoil(node.hub, node.drawn) end
		for i = #cuts, n + 1, -1 do cuts[i] = nil end
	end
	node.cuts = n > 0 and cuts or nil
	return out
end
--: is_function(without_corners, { Node, display.DisplayList, Optional(Corners), Number, Number }, { display.DisplayList })

-- on.leaves: what is drawn, in order. x, y: the origin of the parent on the screen, or in the picture that it is part of; x0 to
-- y1: what is seen of it, in device pixels. owner: the nearest around node, itself included, that has an `is`. now: it was
-- kept for later, and is drawn now.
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
	if node.y == -huge then return hide(hub, node) end
	local el, scale = node.el, hub.scale
	if not now and el.kind == "group" and (el.as or el.last) then
		local later = el.last and on.last or on.later
		later[#later + 1] = { node = node, owner = owner, corners = on.corners, x = x, y = y, x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
		return
	end
	if el.is then owner = node elseif is_one(el) then owner = speaker(node) or owner end
	x, y = x + node.x, y + node.y
	node.sx, node.sy = x, y
	local a, b, c, d = x0, y0, x1, y1
	if clips(el) then
		local border = el.kind == "group" and el.clip and el.clip.border or 0
		local left, w, around = x + border, node.w - 2 * border, node.seen and node.parent
		-- What lies beside a view, such as the shadows of its items, is seen as far as what is around it goes.
		if around then
			local off = node.x
			while around.el.kind == "part" and around.parent do around, off = around.parent, off + around.x end
			left, w = x - off, around.w
		end
		x0, y0 = max(x0, floor(left * scale + 0.5)), max(y0, floor((y + border) * scale + 0.5))
		x1, y1 = min(x1, floor((left + w) * scale + 0.5)), min(y1, floor((y + node.h - border) * scale + 0.5))
	end
	if el.kind == "text" or el.kind == "drawing" then
		if long_editor(el) then
			local top, bottom, typing = max(0, y0 / scale - y), min(node.h, y1 / scale - y), typing_of(node)
			if not node.list or top < typing.top or bottom > typing.bottom then
				-- As much again on both sides, so that not each step of scrolling draws it anew.
				node.list, typing.top, typing.bottom = nil, top - (bottom - top), 2 * bottom - top
			end
		end
		local part = nil
		--: is(part, Optional(controls.Box))
		local is_parted = el.kind == "drawing" and el.parted == true
		if is_parted then
			local left, top = max(0, x0 / scale - x), max(0, y0 / scale - y)
			local before = node.part
			part = { x = left, y = top, w = max(0, min(node.w, x1 / scale - x) - left), h = max(0, min(node.h, y1 / scale - y) - top) }
			if not before or before.x ~= part.x or before.y ~= part.y or before.w ~= part.w or before.h ~= part.h then node.list = nil end
			node.part = part
		end
		local list = node.list
		local fresh = not list
		if not list then
			list = display.new()
			if el.kind == "text" then draw_text(list, node, el) else
				local status = status_of(hub, owner)
				if part then status.seen, status.scale = part, scale end
				el.draw(list, node.w, node.h, el.args, status)
			end
			node.list = list
		end
		if not on.whole then drawn_at(hub, node, x, y, fresh, list) end
		local leaves = on.leaves
		leaves[#leaves + 1] = { x = x, y = y, list = without_corners(node, list, on.corners, x, y), x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
	else
		-- Where a view begins to show something that was there all along, nothing else says so.
		if node.seen and not on.whole then drawn_at(hub, node, x, y, false) end
		local clip, corners = el.kind == "group" and el.clip, on.corners
		local inside = corners
		if clip and clip.round > 0 then
			local made = { x = x + clip.border, y = y + clip.border, w = node.w - 2 * clip.border, h = node.h - 2 * clip.border, round = clip.round, around = corners }
			--: is(made, Corners)
			inside = made
		end
		for _, child in ipairs(node.nodes) do
			if child.el.kind == "drawing" then on.corners = corners else on.corners = inside end
			if above_of(child.el) then
				-- It is drawn at the end.
			elseif clip and child.el.kind == "drawing" then walk(hub, on, child, owner, x, y, a, b, c, d, false)
			else walk(hub, on, child, owner, x, y, x0, y0, x1, y1, false) end
		end
		on.corners = corners
	end
end
--: is_function(walk, { Hub, Canvas, Node, Optional(Node), Number, Number, Number, Number, Number, Number, Boolean }, {})

-- The map that turns and scales what as says around the middle of a box of that size, if it does.
local function map_of(as, w, h)
	--: is(as, elements.As)
	--: is(w, Number)
	--: is(h, Number)
	if not as.turned and not as.scaled then return nil end
	return display.turned(w / 2, h / 2, as.turned or 0, as.scaled or 1, as.scaled or 1)
end

local function cut_of(cut, w, h)
	--: is(cut, looks.Cut)
	--: is(w, Number)
	--: is(h, Number)
	if cut.kind == "round" then return { x = 0, y = 0, w = w, h = h, round = cut.round }
	elseif cut.kind == "ellipse" then return { x = 0, y = 0, w = w, h = h, corners = { w / 2, h / 2, w / 2, h / 2, w / 2, h / 2, w / 2, h / 2 } } end
	local contour = {}
	--: is(contour, harfbuzz.Contour)
	for i, p in ipairs(cut.points) do
		local point = { p[1] * w, p[2] * h, 1 }
		--: is(point, harfbuzz.Point)
		contour[i] = point
	end
	return { path = { contour } }
end
--: is_function(cut_of, { looks.Cut, Number, Number }, { shapes.Shape })

local function same_leaves(a, b)
	--: is(a, List(Leaf))
	--: is(b, List(Leaf))
	if #a ~= #b then return false end
	for i, one in ipairs(a) do
		local two = b[i]
		if not two or one.list ~= two.list or one.x ~= two.x or one.y ~= two.y or one.x0 ~= two.x0 or one.y0 ~= two.y0 or one.x1 ~= two.x1
			or one.y1 ~= two.y1 then return false end
	end
	return true
end

-- How far a picture can go in each direction, device pixels.
local FAR = 1e6

local finish

-- node as one picture, with all that is in it at places of its own: what is around it can move without drawing it anew.
local function walk_whole(hub, on, l, as)
	--: is(hub, Hub)
	--: is(on, Canvas)
	--: is(l, Later)
	--: is(as, elements.As)
	local node, scale, leaves = l.node, hub.scale, {}
	--: is(leaves, List(Leaf))
	local x, y, w, h = l.x + node.x, l.y + node.y, node.w, node.h
	local inner = canvas(leaves, true)
	walk(hub, inner, node, l.owner, -node.x, -node.y, -FAR, -FAR, FAR, FAR, true)
	finish(hub, inner)
	node.sx, node.sy = x, y
	local before, list = node.whole, node.list
	local under, root = as.under, node
	while under and root.parent do root = root.parent end
	local fresh = not before or not list or not same_leaves(before.leaves, leaves) or before.w ~= w or before.h ~= h or before.high ~= root.h
	if fresh or not list then
		local inside = display.new()
		if under then
			local all, moved = display.new(), display.new()
			under.draw(all, root.w, root.h, under.args, status_of(hub, nil))
			moved:group(all, { at = { -x, -y } })
			inside:group(moved, { cut = { x = 0, y = 0, w = w, h = h } })
		end
		for _, leaf in ipairs(leaves) do
			local into, some = inside, leaf.x0 > -FAR or leaf.y0 > -FAR or leaf.x1 < FAR or leaf.y1 < FAR
			if some then into = display.new() end
			into:group(leaf.list, { at = { leaf.x, leaf.y } })
			if some then
				inside:group(into, { cut = { x = leaf.x0 / scale, y = leaf.y0 / scale, w = (leaf.x1 - leaf.x0) / scale, h = (leaf.y1 - leaf.y0) / scale } })
			end
		end
		list = display.new()
		list:group(inside, { map = map_of(as, w, h), solid = as.solid, blend = as.blend, cut = as.cut and cut_of(as.cut, w, h) })
		node.list, node.whole = list, { leaves = leaves, w = w, h = h, high = root.h }
	end
	if not on.whole then drawn_at(hub, node, x, y, fresh, list) end
	local out = on.leaves
	out[#out + 1] = { x = x, y = y, list = without_corners(node, list, l.corners, x, y), x0 = l.x0, y0 = l.y0, x1 = l.x1, y1 = l.y1 }
end

-- Draws what was kept for later.
function finish(hub, on)
	--: is(hub, Hub)
	--: is(on, Canvas)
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
--: is_function(finish, { Hub, Canvas }, {})

-- What it shows now, as one list, and where that is other than what the last one showed, in device pixels; nil if nothing is.
function UI:frame()
	self:update()
	place_tops(self)
	local hub, rects, leaves = self.hub, {}, {}
	--: is(rects, List(region.Rect))
	--: is(leaves, List(Leaf))
	if not hub.stale then return nil, rects end
	local w, h, scale = ceil(self.w * hub.scale), ceil(self.h * hub.scale), hub.scale
	local on = canvas(leaves, false)
	walk(hub, on, self.root, nil, 0, 0, 0, 0, w, h, false)
	finish(hub, on)
	for _, top in ipairs(hub.tops) do
		local owner, over = top.parent, canvas(leaves, false)
		while owner and not owner.el.is do owner = owner.parent end
		walk(hub, over, top, owner, 0, 0, 0, 0, w, h, false)
		finish(hub, over)
	end
	for _, r in ipairs(region.within(hub.damage, w, h)) do rects[#rects + 1] = r end
	local all = display.new()
	for _, leaf in ipairs(leaves) do
		local x, y = leaf.x, leaf.y
		all:group(leaf.list, { at = { x, y }, within = { x = leaf.x0 / scale - x, y = leaf.y0 / scale - y, w = (leaf.x1 - leaf.x0) / scale, h = (leaf.y1 - leaf.y0) / scale } })
	end
	hub.damage, hub.spoiled, hub.stale = {}, 0, false
	return all, rects
end
--: is_function(UI.frame, { UI }, { Optional(display.DisplayList), List(region.Rect) })

-- Scrolling -----------------------------------------------------------------------------

function UI:scroll(path, dy, dx)
	--: is(path, String)
	--: is(dy, Number)
	--: is(dx, Optional(Number))
	local node = self.hub.by_path[path]
	local seen = node and node.seen
	if not node or not seen then return false end
	local key, offset, x = seen.at.key, seen.at.offset, seen.at.x
	go_to(node, seen, key, seen.at.index, offset - dy, x and x - (dx or 0) * (self.hub.person.rtl and -1 or 1))
	return seen.at.key ~= key or seen.at.offset ~= offset or seen.at.x ~= x
end

function UI:show(path)
	--: is(path, String)
	local by_path = self.hub.by_path
	local node = by_path[path]
	if node then
		show(node, 0, node.h)
		return true
	end
	local above, last = path:match("^(.*)/([^/]*)$")
	local view = above and by_path[above]
	local el = view and view.el
	if not view or not el or not last or el.kind ~= "view" then return false end
	local key = key_of(last)
	local _, there = el.source.index_of(key)
	if there then reveal(view, key) end
	return there
end

-- For tests --------------------------------------------------------------------------------

local function is_differs(a, b)
	--: is(a, Optional(controls.Is))
	--: is(b, Optional(controls.Is))
	if not a or not b then return a ~= b end
	return a.role ~= b.role or a.name ~= b.name or a.value ~= b.value or a.selected ~= b.selected or a.checked ~= b.checked
		or a.disabled ~= b.disabled or a.active ~= b.active or a.asked ~= b.asked or a.focusable ~= b.focusable
		or a.expanded ~= b.expanded or a.popup ~= b.popup or a.modal ~= b.modal
end

-- What is different if el, made just now, took the place of what node stands for; nil: nothing.
local function differs(node, el)
	--: is(node, Node)
	--: is(el, elements.Element)
	local old, path = node.el, node.path
	if old.key ~= el.key then return path .. ": another key" end
	if is_differs(old.is, el.is) then return path .. ": what it is" end
	if old.kind == "text" and el.kind == "text" then
		if old.text ~= el.text or old.color ~= el.color or old.stamp ~= el.stamp or old.colored ~= el.colored or old.colors ~= el.colors or old.style ~= el.style or old.editor ~= el.editor then
			return path .. ": the text " .. el.text
		end
	elseif old.kind == "drawing" and el.kind == "drawing" then
		if old.draw ~= el.draw then return path .. ": its draw function is made in the part, so it is drawn each time" end
		if not same_args(old.args, el.args) or old.w ~= el.w or old.h ~= el.h then return path .. ": the drawing" end
	elseif old.kind == "group" and el.kind == "group" then
		if old.arrange ~= el.arrange then return path .. ": its arrangement is made in the part, so it is placed each time" end
		if #old.children ~= #el.children then return path .. ": the children" end
		for i, child in ipairs(el.children) do
			local at = node.nodes[i]
			local what = at and differs(at, child)
			if what then return what end
		end
	elseif old.kind == "view" and el.kind == "view" then
		if old.source ~= el.source or old.item ~= el.item or old.fill ~= el.fill or old.place ~= el.place or old.waiting ~= el.waiting
			or old.bar ~= el.bar or old.grows ~= el.grows or old.ends ~= el.ends then
			return path .. ": what the view shows, or it is made in the part"
		end
		local only, at = el.only, node.nodes[1]
		if only and at then return differs(at, only) end
	elseif old.kind == "part" and el.kind == "part" then
		if old.given ~= el.given or old.make ~= el.make then return path .. ": the part" end
	else
		return path .. ": " .. old.kind .. " is now " .. el.kind
	end
	return nil
end
--: is_function(differs, { Node, elements.Element }, { Optional(String) })

local function view_differs(node, el)
	--: is(node, Node)
	--: is(el, elements.View)
	local seen = node.seen
	if not seen then return nil end
	if el.source.count() ~= seen.count then return node.path .. ": how many there are" end
	for i, child in ipairs(node.nodes) do
		if (el.source.key_at(seen.first + i - 1) or ABSENT .. seen.first + i - 1) ~= child.key then return node.path .. ": the order" end
	end
	return nil
end

function UI:missed()
	local found = {}
	--: is(found, List(String))
	for _, node in pairs(self.hub.by_path) do
		local el, child = node.el, node.nodes[1]
		local what, why = attempt(function()
			return changes.aside(function()
				if el.kind == "part" and child then return differs(child, el.make(el.given)) or "" end
				if el.kind == "view" then return view_differs(node, el) or "" end
				return ""
			end)
		end)
		if why then found[#found + 1] = node.path .. ": " .. why elseif what and what ~= "" then found[#found + 1] = what end
	end
	return found
end

-- Places in pictures ------------------------------------------------------------------------

-- The nearest that is drawn as one picture and has node in it; sx and sy of node are places in that.
local function picture_of(node)
	--: is(node, Node)
	if node.hub.wholes == 0 or above_of(node.el) then return nil end
	local around = node.parent
	while around do
		if as_of(around.el) then return around end
		if above_of(around.el) then return nil end
		around = around.parent
	end
	return nil
end
--: is_function(picture_of, { Node }, { Optional(Node) })

-- A place in what whole is in as a place in whole, as if it weren't turned.
local function inward(whole, x, y)
	--: is(whole, Node)
	--: is(x, Number)
	--: is(y, Number)
	local as = as_of(whole.el)
	x, y = x - whole.sx, y - whole.sy
	local map = as and map_of(as, whole.w, whole.h)
	if not map then return x, y end
	local a, b, c, d, e, f = map[1] or 1, map[2] or 0, map[3] or 0, map[4] or 1, map[5] or 0, map[6] or 0
	local det = a * d - b * c
	if det == 0 then return huge, huge end
	x, y = x - e, y - f
	return (d * x - c * y) / det, (a * y - b * x) / det
end
--: is_function(inward, { Node, Number, Number }, { Number, Number })

-- A place in the UI where node.sx and node.sy are counted from.
function M.place_in(node, x, y)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	local whole = picture_of(node)
	if not whole then return x, y end
	x, y = M.place_in(whole, x, y)
	return inward(whole, x, y)
end
--: is_function(M.place_in, { Node, Number, Number }, { Number, Number })

-- The box in the UI around a box where node.sx and node.sy are counted from.
function M.box_around(node, x, y, w, h)
	--: is(node, Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(w, Number)
	--: is(h, Number)
	local whole = picture_of(node)
	while whole do
		local as = as_of(whole.el)
		local map = as and map_of(as, whole.w, whole.h)
		if map then
			local a, b, c, d, e, f = map[1] or 1, map[2] or 0, map[3] or 0, map[4] or 1, map[5] or 0, map[6] or 0
			local x0, y0 = a * x + c * y + e, b * x + d * y + f
			local x1, y1 = x0 + min(0, a * w) + min(0, c * h), y0 + min(0, b * w) + min(0, d * h)
			x, y, w, h = x1, y1, abs(a * w) + abs(c * h), abs(b * w) + abs(d * h)
		end
		x, y = x + whole.sx, y + whole.sy
		whole = picture_of(whole)
	end
	return x, y, w, h
end
--: is_function(M.box_around, { Node, Number, Number, Number, Number }, { Number, Number, Number, Number })

-- Where it is seen: the box around it.
function M.box_of(node)
	--: is(node, Node)
	local as = as_of(node.el)
	local x, y, w, h = node.sx, node.sy, node.w, node.h
	if as and (as.turned or as.scaled) then
		-- As if there were one more in it.
		local child = node.nodes[1]
		if child then return M.box_around(child, 0, 0, w, h) end
	end
	return M.box_around(node, x, y, w, h)
end
--: is_function(M.box_of, { Node }, { Number, Number, Number, Number })

-- Whether a place in whole, from inward, is in what is left of it.
local function in_cut(whole, x, y)
	--: is(whole, Node)
	--: is(x, Number)
	--: is(y, Number)
	local as, w, h = as_of(whole.el), whole.w, whole.h
	local cut = as and as.cut
	if not cut then return true end
	if x < 0 or y < 0 or x >= w or y >= h then return false end
	if cut.kind == "round" then
		local r = min(cut.round, w / 2, h / 2)
		local dx, dy = max(0, r - x, x - w + r), max(0, r - y, y - h + r)
		return dx * dx + dy * dy <= r * r
	elseif cut.kind == "ellipse" then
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
--: is_function(in_cut, { Node, Number, Number }, { Boolean })

local function add_wholes(node, found, last)
	--: is(node, Node)
	--: is(found, List(Node))
	--: is(last, List(Node))
	for _, child in ipairs(node.nodes) do
		local el = child.el
		if child.sx ~= -huge and child.y ~= -huge and not above_of(el) then
			if not as_of(el) then add_wholes(child, found, last)
			elseif el.kind == "group" and el.last then last[#last + 1] = child
			else found[#found + 1] = child end
		end
	end
end
--: is_function(add_wholes, { Node, List(Node), List(Node) }, {})

-- Those in node that are drawn as one picture, but not in one that is itself in such, in the order in which they are drawn.
local function wholes_in(node)
	--: is(node, Node)
	local found, last = {}, {}
	--: is(found, List(Node))
	--: is(last, List(Node))
	add_wholes(node, found, last)
	for _, one in ipairs(last) do found[#found + 1] = one end
	return found
end
--: is_function(wholes_in, { Node }, { List(Node) })

M.as_of, M.clips = as_of, clips
M.inward = inward
M.in_cut = in_cut
M.wholes_in = wholes_in
M.Node = Node
M.above_of = above_of
M.speaker = speaker
M.is_one = is_one
M.is_felt = is_felt
-- How far the text of a field is moved to the left to show its caret; less than 0 if line numbers are beside it.
function M.slide_of(node)
	--: is(node, Node)
	return node.typing and node.typing.slide or 0
end
M.blocks = blocks
M.lies_inside = lies_inside
M.stops = stops
M.step = step
M.key_of = key_of
M.UI = UI

return M
