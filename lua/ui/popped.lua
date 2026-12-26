-- The menu of a whole window, in a popup of its own: a window can be smaller than its menu, which would be cut off inside of it.
--
--   popped.open(options) -> popped, or nil and why there is none
--   popped:event(e) -> whether it was for the menu: each event of the window, before anybody else gets it
--   popped:show(): draws if there is something to draw; popped:is_drawn(); popped:next_ms() -> in how many ms it has something to do, or nil
--   popped.gone: something was chosen, or it was closed; popped:close()
local controls = require("ui.control")
local images = require("text.glyphs")
local elements = require("ui.elements")
local inputs = require("ui.input")
local keeping = require("ui.kept")
local looks = require("ui.looks")
local popups = require("window.popup")
local shown = require("ui.shown")
local things = require("ui.things")
local tree = require("ui.tree")
local windows = require("window.window")

local ceil = math.ceil

-- More than any menu needs, to find out how large it is (logical pixels).
local ROOM = 4000

--: local Popup = popups.Popup
-- place: where it opens in the window, in device pixels.
--: Options = { win = windows.Window, person = elements.Person, glyphs = images.M, now_ms = Function({}, { Number }), look = looks.Sheet, name = String, items = Function({}, { List(things.Item) }), place = popups.Rect }

local Popped = {}
Popped.__index = Popped

-- The menu's own node.
local function menu_in(node)
	--: is(node, tree.Node)
	local is = node.el.is
	if is and is.role == "menu" then return node end
	for _, child in ipairs(node.nodes) do
		local found = menu_in(child)
		if found then return found end
	end
	return nil
end
--: is_function(menu_in, { tree.Node }, { Optional(tree.Node) })

-- The same look, but nothing is behind the menu.
local function bare(sheet)
	--: is(sheet, looks.Sheet)
	local out = {}
	--: is(out, looks.Sheet)
	for name, rule in pairs(sheet) do out[name] = rule end
	out.page = looks.over(sheet.page, { fill = looks.NONE, across = 0, down = 0 })
	out.top, out.group = {}, {}
	return looks.sheet(out)
end
--: is_function(bare, { looks.Sheet }, { looks.Sheet })
local bared = weak_map()
--: is(bared, Map(looks.Sheet, looks.Sheet))

local function open(o)
	--: is(o, Options)
	local kept, win = keeping.new(nil), o.win
	local look = bared[o.look] or bare(o.look)
	bared[o.look] = look
	local page = { title = o.name, look = look, top = {}, main = { kind = "group", key = "all", label = o.name, menu = o.items, children = {
		{ kind = "text", key = "room", text = " " } } } }
	--: is(page, things.Page)
	local ui = tree.new({ opens = true, person = o.person, glyphs = o.glyphs, kept = kept, clear = true,
		root = shown.new({ person = o.person, kept = kept, page = function() return page end }), w = ROOM, h = ROOM, scale = win.scale })
	ui:update()
	local input = inputs.new(ui, o.now_ms, { set = function() end, get = function(_, fn) fn(nil) end })
	-- Its place follows from the popup's, so it's asked for where nothing has to give way to it.
	input:key({ key = "menu", text = nil, shift = false, ctrl = false, alt = false, super = false, again = false, time = o.now_ms() })
	ui:update()
	local menu = menu_in(ui.root)
	if not menu then return nil, "there is nothing in the menu" end
	local _, _, w, h = tree.box_of(menu)
	local popup, why = win:open_popup({ rect = o.place, w = ceil(w * win.scale), h = ceil(h * win.scale), anchor = "top_left",
		gravity = "bottom_right", adjust = { "flip_x", "flip_y", "slide_x", "slide_y" }, grab = true, translucent = true })
	if not popup then return nil, why end
	ui:resize(ceil(w), ceil(h), win.scale)
	return setmetatable({ ui = ui, input = input, popup = popup, win = win, kept = kept, now_ms = o.now_ms, gone = false }, Popped)
end

function Popped:event(e)
	--: is(e, windows.Event)
	local popup, input = self.popup, self.input
	if self.gone then return false end
	if e.type == "popup_done" and e.popup == popup then
		self.gone = true
	elseif e.type == "key" then
		local key = { key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super, again = e["repeat"] or false, time = e.time }
		--: is(key, controls.Key)
		input:key(key)
	elseif e.type == "resize" and e.popup == popup then
		self.ui:resize(popup.w / popup.scale, popup.h / popup.scale, popup.scale)
	elseif e.type == "pointer_move" and e.popup == popup then
		input:move(e.x / popup.scale, e.y / popup.scale)
	elseif e.type == "pointer_leave" and e.popup == popup then
		input:leave()
	elseif e.type == "pointer_button" then
		if e.popup ~= popup then
			-- Beside it, which only closes it.
			self.gone = self.gone or e.down
		elseif e.button == 1 and e.down then
			local how = { device = "mouse", shift = e.shift, ctrl = e.ctrl, time = e.time }
			--: is(how, inputs.How)
			input:down(e.x / popup.scale, e.y / popup.scale, "left", how)
		elseif e.button == 1 then
			input:up(e.x / popup.scale, e.y / popup.scale)
		end
	else
		return (e.type == "scale" or e.type == "frame") and e.popup == popup
	end
	self.ui:update()
	if not menu_in(self.ui.root) then self.gone = true end
	return true
end

function Popped:show()
	local popup, ui = self.popup, self.ui
	if self.gone or not popup:ready() then return end
	ui:update()
	if not ui.hub.stale then return end
	local surface = popup:buffer()
	if not surface then return end
	popup:present(ui:draw(surface))
	self.input:hover()
end

function Popped:is_drawn() return self.gone or not (self.ui.hub.stale and self.popup:ready()) end

function Popped:next_ms() return self.kept:timers():run(self.now_ms()) end

function Popped:close() self.popup:close() end

return { open = open, Popped = Popped }
