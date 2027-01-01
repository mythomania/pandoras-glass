-- A document as a web engine draws it (pages.web_engine), as an element of our UI: what pages.document_element shows instead of our own, if
-- whoever shows it wants that.
--
--   borrowed.new(viewing, options) -> Borrowed. options.engine, options.load, options.runs_scripts: pages.web_engine's. options.when:
--   "always", or "if needed": only for a page with something that we don't do.
--     options.name, options.screen: pages.document_element's. options.dark(): the look
--   borrowed:element(w) -> the element, or nil: it isn't wanted, or not there yet, and our own way is to be shown. It says `changes`
--   borrowed:why() -> why it isn't there although it's wanted, or nil
--   borrowed:is_shown() -> whether it is what is seen. borrowed.searchable_content: for ui.search, while it is
--   borrowed:close(): ends its process
-- What :hover does isn't seen, as nobody tells an element here where the pointer is over it.
local arrange = require("ui.layout_functions")
local bars = require("ui.bar")
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local elements = require("ui.elements")
local engines = require("pages.web_engine")
local html = require("pages.html")
local lists = require("draw.display_list")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local searching = require("ui.search")
local viewings = require("pages.document_view")

local M = {}

-- How much of a bar its thumb takes, as engines only say how far it is scrolled.
local THUMB = 0.15

--: Screen = { w = Number, h = Number, density = Number }
--: Options = { engine = engines.Engine, when = OneOf("if needed", "always"), load = Optional(engines.Load), runs_scripts = Boolean, name = Function({}, { String }), screen = Function({}, { Screen }), is_dark = Function({}, { Boolean }), text_px = Number, follow = Function({ String }, {}) }

local Borrowed = {}
Borrowed.__index = Borrowed

local function searched(self)
	--: is(self, Borrowed)
	--: returns(searching.SearchableContent)
	local wanted = ""
	local now, next_by, asked = nil, nil, nil
	-- next_by: what is still to be asked; asked: the view that hasn't answered yet.
	--: is(now, Optional(engines.Found)); is(next_by, Optional(Number)); is(asked, Optional(engines.View))
	-- A search goes through the whole page, so there is only one at a time, and what was typed in between counts once.
	local function ask()
		--: returns()
		local view, by = self.view, next_by
		if not view or not by or asked == view then return end
		next_by, asked = nil, view
		view.find(wanted, by, function(result)
			--: is(result, results.Result(engines.Found))
			if asked ~= view then return end
			asked = nil
			if next_by then return ask() end
			local none = { count = 0, at = 0, said = "" }
			--: is(none, engines.Found)
			now = none
			if result.discriminator == "done" then now = result.value else end
			self.changes:record_change("found")
		end)
	end
	return { set_search_text = function(text)
		wanted, next_by, now = text, 0, nil
		ask()
	end, move_by_matches = function(by)
		next_by = (next_by or 0) + by
		ask()
	end, get_state = function()
		self.changes:record_read("found")
		local found = now
		if not found then return { match_count = 0, current_match_index = nil, is_complete = false, current_match_text = "" } end
		return { match_count = found.count, current_match_index = found.at > 0 and found.at or nil, is_complete = true, current_match_text = found.said }
	end }
end

function M.new(viewing, options)
	--: is(viewing, viewings.ViewedDocument); is(options, Options)
	--: returns(Borrowed)
	local spoken = {}
	--: is(spoken, List(engines.Spoken))
	local self = setmetatable({ viewing = viewing, options = options, changes = changes.create_change_log(), scroll_bar_state = bars.new(), view = nil, image = nil, running = nil, shown = nil, trouble = nil, copied = "", spoken = spoken, list = nil, arranged = nil, fill = nil, stamp = 0, w = 0, h = 0, density = 1, dark = false, searchable_content = nil }, Borrowed)
	--: is(self.arranged, Optional(elements.LayoutManager)); is(self.fill, Optional(elements.ScrollingLayout)); is(self.list, Optional(elements.DrawFunction)); is(self.view, Optional(engines.View)); is(self.image, Optional(pixel_images.PixelImage)); is(self.running, Optional(results.Operation)); is(self.shown, Optional(viewings.Source)); is(self.trouble, Optional(String)); is(self.searchable_content, Optional(searching.SearchableContent))
	self.searchable_content = searched(self)
	return self
end

function Borrowed:close()
	local view, running = self.view, self.running
	self.view, self.running, self.image, self.shown, self.copied, self.spoken = nil, nil, nil, nil, "", {}
	if running then running.cancel() end
	if view then view.close() end
end

local function size_of(self)
	--: is(self, Borrowed)
	--: returns(engines.Size)
	return { w = math.max(1, math.floor(self.w)), h = math.max(1, math.floor(self.h)), scale = self.density, is_dark = self.dark }
end

-- What it says is asked for again when it may be something else.
local function read(self, view)
	--: is(self, Borrowed); is(view, engines.View)
	--: returns()
	view.copy(function(result)
		--: is(result, results.Result(String))
		if result.discriminator == "done" then if self.view == view then self.copied = result.value end else end
	end)
	view.read(function(result)
		--: is(result, results.Result(engines.Spoken))
		if result.discriminator == "done" then
			if self.view ~= view then return end
			local found = {}
			--: is(found, List(engines.Spoken))
			local function add(one)
				--: is(one, engines.Spoken)
				--: returns()
				local is_whole = #one.nodes == 0 or one.role == "link" or one.role == "heading" or one.role == "button"
				if is_whole then if one.name ~= "" and one.box then found[#found + 1] = one end
				else for _, inner in ipairs(one.nodes) do add(inner) end end
			end
			add(result.value)
			self.spoken = found
			self.changes:record_change("")
		else end
	end)
end

local function start(self, source)
	--: is(self, Borrowed); is(source, viewings.Source)
	--: returns()
	self:close()
	self.shown, self.trouble = source, nil
	local options = self.options
	local text = nil
	--: is(text, Optional(String))
	if source.discriminator == "page" then text = source.html else text = "<!DOCTYPE html>" .. html.serialize(self.viewing:create_page().root) end
	local view = nil
	--: is(view, Optional(engines.View))
	local function is_over() return self.shown ~= source end
	local hearing = {
		drew = function(image)
			--: is(image, pixel_images.PixelImage)
			if is_over() then return end
			self.image, self.stamp = image, self.stamp + 1
			local own = self.view
			if own then self.scroll_bar_state:set_visible_range("", own.place() * (1 - THUMB), own.place() * (1 - THUMB) + THUMB) end
			self.changes:record_change("")
		end,
		asked_for = function(wish)
			--: is(wish, engines.Wish)
			if not is_over() and wish.is_link then options.follow(wish.address) end
		end,
		changed = function()
			local own = self.view
			if own and not is_over() then read(self, own) end
		end,
		ended = function(why)
			--: is(why, String)
			if is_over() then return end
			-- Our own way is there instead, and the engine isn't started again for the same page.
			self.view, self.image, self.trouble = nil, nil, why
			self.changes:record_change("")
		end,
	}
	--: is(hearing, engines.Hearing)
	local whole = { html = text, size = size_of(self), text_px = options.text_px, load = options.load, runs_scripts = options.runs_scripts }
	--: is(whole, engines.Source)
	self.running = options.engine.open(whole, hearing, function(result)
		--: is(result, results.Result(engines.View))
		if result.discriminator == "done" then
			view = result.value
			if is_over() then return result.value.close() end
			self.view, self.running = result.value, nil
			result.value.resize(size_of(self))
			read(self, result.value)
		else
			if is_over() then return end
			self.trouble = results.error_message_from_result(result)
		end
		self.changes:record_change("")
	end)
end

function Borrowed:why()
	self.changes:record_read("")
	return self.trouble
end

function Borrowed:is_shown() return self.view ~= nil and self.image ~= nil end

function Borrowed:is_wanted() return self.options.when == "always" or #self.viewing:find_unsupported_features().features > 0 end

-- Whoever shows it says how large.
function Borrowed:fit(w, h, density)
	--: is(w, Number); is(h, Number); is(density, Number)
	--: returns()
	local dark = self.options.is_dark()
	if w == self.w and h == self.h and density == self.density and dark == self.dark then return end
	self.w, self.h, self.density, self.dark = w, h, density, dark
	local view, source = self.view, self.viewing:get_source()
	if view then view.resize(size_of(self))
	elseif source and self.shown ~= source and w > 0 and h > 0 and self:is_wanted() then start(self, source) end
end

local function point(self, does, x, y, count, how)
	--: is(self, Borrowed); is(does, OneOf("down", "up", "move")); is(x, Number); is(y, Number); is(count, Number); is(how, Optional(controls.PressEvent))
	--: returns()
	local view = self.view
	if view then view.point({ does = does, x = x, y = y, button = "left", count = count, by_x = 0, by_y = 0, shift = how ~= nil and how.is_shift_pressed, ctrl = how ~= nil and how.is_ctrl_pressed, alt = false }) end
end

local function press(self, x, y, p)
	--: is(self, Borrowed); is(x, Number); is(y, Number); is(p, controls.PressEvent)
	--: returns()
	point(self, "move", x, y, 0, p)
	-- A second press counts on from the first, which was told already.
	point(self, "down", x, y, p.press_count, p)
	point(self, "up", x, y, p.press_count, p)
end

local function drag(self, x, y, d)
	--: is(self, Borrowed); is(x, Number); is(y, Number); is(d, controls.DragEvent)
	--: returns()
	point(self, d.is_start and "down" or d.is_end and "up" or "move", x, y, 1, nil)
end

local function nothing() end
--: is(nothing, elements.DrawFunction)

local BEHIND = arrange.create_padded_layout(0, 0)
local function nobody()
	--: returns(elements.Element)
	return { discriminator = "drawing", width = 0, height = 0, draw = nothing, draw_arguments = {} }
end
local ONE = { count_items = function() return 1 end, find_key_at = function() return "all" end, find_index_of = function() return 1, true end, get_name = function() return "" end }
--: is(ONE, controls.ItemSource)

function Borrowed:element()
	--: returns(Optional(elements.Element))
	self.changes:record_read("")
	self.scroll_bar_state.changes:record_read("wanted")
	local source = self.viewing:get_source()
	if not source or not self:is_wanted() then
		if self.shown then self:close() end
		return nil
	end
	-- Until somebody has said how large, there is nothing to be drawn; :fit starts it then.
	if self.shown ~= source and self.w > 0 and self.h > 0 then start(self, source) end
	local view, image = self.view, self.image
	if not view or not image then return nil end
	local from = self.scroll_bar_state.requested_visible_start
	if from then
		self.scroll_bar_state.requested_visible_start = nil
		view.go(math.min(1, from / (1 - THUMB)))
	end
	local children = {}
	--: is(children, List(elements.Element))
	local drawer = self.list
	if not drawer then
		drawer = function(list, w, h)
			--: is(list, lists.DisplayList); is(w, Number); is(h, Number)
			local now = self.image
			if now then list:image(now, 0, 0, w, h) end
		end
		--: is(drawer, elements.DrawFunction)
		self.list = drawer
	end
	children[1] = { discriminator = "drawing", width = 0, height = 0, draw = drawer, draw_arguments = { self.stamp } }
	local spoken = self.spoken
	for i, one in ipairs(spoken) do
		local box = one.box
		children[i + 1] = { discriminator = "drawing", width = 0, height = 0, draw = nothing, draw_arguments = {}, control = { role = one.role, name = one.name, press = function(p)
			--: is(p, controls.PressEvent)
			if p.device == "reader" then return view.press(one) end
			if box then press(self, box.x + p.x, box.y + p.y, p) end
		end, on_drag = function(d)
			--: is(d, controls.DragEvent)
			if box then drag(self, box.x + d.x, box.y + d.y, d) end
		end } }
	end
	local arranged, fill = self.arranged, self.fill
	if not arranged or not fill then
		-- One over the other, each where it is in the picture.
		arranged = { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(items, room)
			--: is(items, elements.LayoutChildren); is(room, elements.AvailableSpace)
			for k = 1, items.count do
				local child, one = items.get_child(k), self.spoken[k - 1]
				local box = one and one.box
				child:measure(box and box.w or room.width, box and box.h or room.height)
				child:set_position(box and box.x or 0, box and box.y or 0)
			end
			return room.width, room.height or 0
		end }
		--: is(arranged, elements.LayoutManager)
		-- A view that never goes anywhere: how far somebody wants it to is told to the engine, which scrolls what is in the middle.
		fill = { place_visible_items = function(items, room, _, offset)
			--: is(items, elements.LayoutChildren); is(room, elements.AvailableSpace); is(offset, Number)
			local child, x, h, now = items.get_child(1), room.horizontal_scroll_position or 0, room.height or 0, self.view
			child:measure(room.width, h)
			child:set_position(0, 0)
			room.horizontal_scroll_position = 0
			if now and (offset ~= 0 or x ~= 0) and math.abs(offset) < math.huge then
				now.point({ does = "wheel", x = room.width / 2, y = h / 2, button = "none", count = 0, by_x = -x, by_y = -offset, shift = false, ctrl = false, alt = false })
			end
			return 1, 0
		end, find_item_delta_for_key = function() return nil end }
		--: is(fill, elements.ScrollingLayout)
		self.arranged, self.fill = arranged, fill
	end
	local inside = { discriminator = "group", children = children, layout_manager = arranged }
	--: is(inside, elements.GroupElement)
	local surface = { discriminator = "view", key = "engine", single_element = inside, item_source = ONE, create_item_element = nobody, scrolling_layout = fill }
	--: is(surface, elements.ViewElement)
	return { discriminator = "group", children = { surface }, layout_manager = BEHIND, control = {role = "document", name = self.options.name(), is_focusable = true,
		press = function(p) press(self, p.x, p.y, p) end, on_drag = function(d) drag(self, d.x, d.y, d) end,
		get_copied_text = function() return self.copied ~= "" and self.copied or nil end,
		on_key = function(e)
			--: is(e, controls.Key)
			local key = e.key_name
			-- Tab goes on to what is beside the document.
			if not key or key == "tab" or e.is_super_pressed or e.is_alt_pressed then return false end
			if e.is_ctrl_pressed then
				if key ~= "a" then return false end
				view.select_all()
				return true
			end
			view.key({ key = key, text = e.text, shift = e.is_shift_pressed, ctrl = e.is_ctrl_pressed, alt = e.is_alt_pressed })
			return true
		end } }
end

M.Borrowed = Borrowed

return M
